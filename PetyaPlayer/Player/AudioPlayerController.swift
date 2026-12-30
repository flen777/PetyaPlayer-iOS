import AVFoundation
import Combine
import Foundation
import MediaPlayer
import UIKit
import WidgetKit

public struct PlaybackUiState: Equatable {
    public var queue: [QueueItem] = []
    public var currentIndex: Int = -1
    public var isPlaying: Bool = false
    public var positionMs: Int64 = 0
    public var durationMs: Int64 = 0
    public var shuffleEnabled: Bool = false
    public var repeatMode: RepeatMode = .off
    public var audioEnergy: Double = 0
    public var beatImpulse: Double = 0
    public var beatCount: Int = 0
    public var fadeDurationSec: Double = 1.5
    public var sleepTimerRemainingSec: Int = 0

    public var currentTrack: Track? {
        guard currentIndex >= 0, currentIndex < queue.count else { return nil }
        return queue[currentIndex].track
    }
}

@MainActor
public final class AudioPlayerController: ObservableObject {
    @Published public private(set) var state = PlaybackUiState()

    private let statsRepository: ListeningStatsRepository
    private let engine = AVAudioEngine()
    private let playerNode = AVAudioPlayerNode()
    private let eqNode = AVAudioUnitEQ(numberOfBands: 6)

    private var currentAudioFile: AVAudioFile?
    private var seekOffsetFrame: AVAudioFramePosition = 0
    private var scheduleGeneration: Int = 0
    private var isEngineConfigured = false
    private var isPausedManually = false

    private var positionTimer: Timer?
    private var statsTickCounter: Double = 0
    private var fadeTask: Task<Void, Never>?
    private var sleepTimerTask: Task<Void, Never>?
    private var cancellables = Set<AnyCancellable>()
    private var lastStartedQueueId: String?

    public init(statsRepository: ListeningStatsRepository) {
        self.statsRepository = statsRepository
        configureAudioSession()
        configureEngine()
        configureRemoteCommands()
        observeSystemNotifications()

        AudioEnergyBus.shared.$pulse
            .receive(on: DispatchQueue.main)
            .sink { [weak self] pulse in
                guard let self = self else { return }
                self.state.audioEnergy = pulse.rms
                self.state.beatImpulse = pulse.beatImpulse
                self.state.beatCount = pulse.beatCount
            }
            .store(in: &cancellables)
    }

    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [])
        try? session.setActive(true)
    }

    private func configureEngine() {
        guard !isEngineConfigured else { return }
        engine.attach(playerNode)
        engine.attach(eqNode)
        engine.connect(playerNode, to: eqNode, format: nil)
        engine.connect(eqNode, to: engine.mainMixerNode, format: nil)
        AudioEffectsBus.shared.attach(eqNode: eqNode)

        let tapFormat = engine.mainMixerNode.outputFormat(forBus: 0)
        if tapFormat.sampleRate > 0 && tapFormat.channelCount > 0 {
            engine.mainMixerNode.installTap(onBus: 0, bufferSize: 1024, format: tapFormat) { buffer, _ in
                AudioEnergyBus.shared.process(buffer: buffer)
            }
        }
        isEngineConfigured = true
    }

    private func ensureEngineRunning() {
        if !engine.isRunning {
            try? AVAudioSession.sharedInstance().setActive(true)
            engine.prepare()
            try? engine.start()
        }
    }

    private func observeSystemNotifications() {
        NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let self = self,
                  let info = notification.userInfo,
                  let typeVal = info[AVAudioSessionInterruptionTypeKey] as? UInt,
                  let type = AVAudioSession.InterruptionType(rawValue: typeVal) else { return }
            Task { @MainActor in
                if type == .began {
                    self.pauseImmediate()
                } else if let optionsVal = info[AVAudioSessionInterruptionOptionKey] as? UInt,
                          AVAudioSession.InterruptionOptions(rawValue: optionsVal).contains(.shouldResume) {
                    self.resumePlayback()
                }
            }
        }

        NotificationCenter.default.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let self = self,
                  let info = notification.userInfo,
                  let reasonVal = info[AVAudioSessionRouteChangeReasonKey] as? UInt,
                  let reason = AVAudioSession.RouteChangeReason(rawValue: reasonVal),
                  reason == .oldDeviceUnavailable else { return }
            Task { @MainActor in self.pauseImmediate() }
        }
    }

    private func configureRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.isEnabled = true
        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.resumePlayback() }
            return .success
        }
        center.pauseCommand.isEnabled = true
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.pauseImmediate() }
            return .success
        }
        center.togglePlayPauseCommand.isEnabled = true
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.togglePlayPause() }
            return .success
        }
        center.nextTrackCommand.isEnabled = true
        center.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.skipNext() }
            return .success
        }
        center.previousTrackCommand.isEnabled = true
        center.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.skipPrevious() }
            return .success
        }
        center.changePlaybackPositionCommand.isEnabled = true
        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let posEvent = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            Task { @MainActor in self?.seekTo(ms: Int64(posEvent.positionTime * 1000)) }
            return .success
        }
    }

    public func setFadeDurationSec(_ seconds: Double) {
        state.fadeDurationSec = min(max(seconds, 0), 5.0)
    }

    public func setSleepTimerMinutes(_ minutes: Int) {
        sleepTimerTask?.cancel()
        if minutes <= 0 {
            state.sleepTimerRemainingSec = 0
            if fadeTask == nil { engine.mainMixerNode.outputVolume = 1.0 }
            return
        }
        let totalSec = minutes * 60
        state.sleepTimerRemainingSec = totalSec
        sleepTimerTask = Task { [weak self] in
            var remaining = totalSec
            while remaining > 0 && !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard let self = self, !Task.isCancelled else { return }
                remaining -= 1
                self.state.sleepTimerRemainingSec = remaining
                if remaining >= 1 && remaining <= 10 {
                    self.engine.mainMixerNode.outputVolume = Float(max(0.05, Double(remaining) / 10.0))
                }
            }
            if !Task.isCancelled {
                await MainActor.run {
                    self?.pauseImmediate()
                    self?.engine.mainMixerNode.outputVolume = 1.0
                    self?.state.sleepTimerRemainingSec = 0
                }
            }
        }
    }

    public func playTrack(_ track: Track, contextTracks: [Track]? = nil) {
        let source = contextTracks.flatMap { $0.contains(where: { $0.id == track.id }) ? $0 : nil } ?? [track]
        let startIndex = source.firstIndex(where: { $0.id == track.id }) ?? 0
        state.queue = source.map { QueueItem(track: $0) }
        state.currentIndex = startIndex
        loadAndPlayCurrent(startAtMs: 0, shouldFadeIn: true)
    }

    public func playNext(_ track: Track) {
        if state.queue.isEmpty { playTrack(track); return }
        let insertIdx = min(max(state.currentIndex + 1, 0), state.queue.count)
        state.queue.insert(QueueItem(track: track), at: insertIdx)
        pushWidgetUpdate()
    }

    public func addToQueue(_ track: Track) {
        if state.queue.isEmpty { playTrack(track); return }
        state.queue.append(QueueItem(track: track))
        pushWidgetUpdate()
    }

    public func moveQueueItem(fromIndex: Int, toIndex: Int) {
        guard fromIndex >= 0, fromIndex < state.queue.count,
              toIndex >= 0, toIndex <= state.queue.count,
              fromIndex != toIndex else { return }
        let currentQueueId = state.queue[safe: state.currentIndex]?.queueId
        let moved = state.queue.remove(at: fromIndex)
        let target = toIndex > fromIndex ? min(toIndex - 1, state.queue.count) : toIndex
        state.queue.insert(moved, at: max(0, min(target, state.queue.count)))
        if let cid = currentQueueId, let newIdx = state.queue.firstIndex(where: { $0.queueId == cid }) {
            state.currentIndex = newIdx
        }
    }

    public func removeQueueItem(at index: Int) {
        guard index >= 0, index < state.queue.count else { return }
        let wasCurrent = index == state.currentIndex
        state.queue.remove(at: index)
        if state.queue.isEmpty { clearQueue(); return }
        if index < state.currentIndex {
            state.currentIndex -= 1
        } else if wasCurrent {
            state.currentIndex = min(state.currentIndex, state.queue.count - 1)
            loadAndPlayCurrent(startAtMs: 0, shouldFadeIn: true)
        }
        pushWidgetUpdate()
    }

    public func removeTrackById(_ trackId: Int64) {
        let currentQueueId = state.queue[safe: state.currentIndex]?.queueId
        let currentWasDeleted = state.currentTrack?.id == trackId
        state.queue.removeAll { $0.track.id == trackId }
        if state.queue.isEmpty { clearQueue(); return }
        if currentWasDeleted {
            state.currentIndex = min(max(state.currentIndex, 0), state.queue.count - 1)
            loadAndPlayCurrent(startAtMs: 0, shouldFadeIn: false)
        } else if let cid = currentQueueId, let newIdx = state.queue.firstIndex(where: { $0.queueId == cid }) {
            state.currentIndex = newIdx
        }
    }

    public func skipToQueueItem(index: Int) {
        guard index >= 0, index < state.queue.count else { return }
        state.currentIndex = index
        loadAndPlayCurrent(startAtMs: 0, shouldFadeIn: true)
    }

    public func clearQueue() {
        fadeTask?.cancel()
        sleepTimerTask?.cancel()
        stopPositionTimer()
        scheduleGeneration += 1
        playerNode.stop()
        currentAudioFile = nil
        seekOffsetFrame = 0
        lastStartedQueueId = nil
        engine.mainMixerNode.outputVolume = 1.0
        AudioEnergyBus.shared.reset()
        state = PlaybackUiState(
            shuffleEnabled: state.shuffleEnabled,
            repeatMode: state.repeatMode,
            fadeDurationSec: state.fadeDurationSec
        )
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        pushWidgetUpdate()
    }

    public func togglePlayPause() {
        if state.isPlaying { pauseImmediate() } else { resumePlayback() }
    }

    public func pauseImmediate() {
        fadeTask?.cancel()
        fadeTask = nil
        isPausedManually = true
        playerNode.pause()
        state.isPlaying = false
        engine.mainMixerNode.outputVolume = 1.0
        stopPositionTimer()
        AudioEnergyBus.shared.reset()
        updateNowPlayingInfo()
        pushWidgetUpdate()
    }

    public func resumePlayback() {
        guard state.currentTrack != nil else {
            if !state.queue.isEmpty {
                state.currentIndex = 0
                loadAndPlayCurrent(startAtMs: 0, shouldFadeIn: true)
            }
            return
        }
        guard currentAudioFile != nil else {
            loadAndPlayCurrent(startAtMs: state.positionMs, shouldFadeIn: true)
            return
        }
        ensureEngineRunning()
        isPausedManually = false
        let fadeMs = Int64(min(state.fadeDurationSec * 550.0, 1800.0))
        if fadeMs > 120 {
            engine.mainMixerNode.outputVolume = 0.05
            playerNode.play()
            animateVolume(from: 0.05, to: 1.0, durationMs: fadeMs)
        } else {
            engine.mainMixerNode.outputVolume = 1.0
            playerNode.play()
        }
        state.isPlaying = true
        startPositionTimer()
        updateNowPlayingInfo()
        pushWidgetUpdate()
    }

    public func seekTo(ms: Int64) {
        guard let file = currentAudioFile else { return }
        let sr = file.processingFormat.sampleRate
        let clampedMs = max(0, min(ms, state.durationMs))
        let targetFrame = AVAudioFramePosition(Double(clampedMs) / 1000.0 * sr)
        let wasPlaying = state.isPlaying
        scheduleFromFrame(file: file, startFrame: targetFrame, autoPlay: wasPlaying)
        state.positionMs = clampedMs
        updateNowPlayingInfo()
    }

    public func skipNext() {
        guard !state.queue.isEmpty else { return }
        if state.shuffleEnabled && state.queue.count > 1 {
            var next = Int.random(in: 0..<state.queue.count)
            while next == state.currentIndex { next = Int.random(in: 0..<state.queue.count) }
            state.currentIndex = next
        } else if state.currentIndex + 1 < state.queue.count {
            state.currentIndex += 1
        } else {
            state.currentIndex = 0
        }
        loadAndPlayCurrent(startAtMs: 0, shouldFadeIn: true)
    }

    public func skipPrevious() {
        guard !state.queue.isEmpty else { return }
        if state.positionMs > 3500 { seekTo(ms: 0); return }
        if state.currentIndex > 0 {
            state.currentIndex -= 1
        } else {
            state.currentIndex = state.queue.count - 1
        }
        loadAndPlayCurrent(startAtMs: 0, shouldFadeIn: true)
    }

    public func toggleShuffle() { state.shuffleEnabled.toggle() }

    public func cycleRepeatMode() {
        switch state.repeatMode {
        case .off: state.repeatMode = .all
        case .all: state.repeatMode = .one
        case .one: state.repeatMode = .off
        }
    }

    public func updateTrackArtwork(trackId: Int64, newArtworkURL: URL, version: Int) {
        var changed = false
        for i in state.queue.indices where state.queue[i].track.id == trackId {
            state.queue[i].track.artworkURL = newArtworkURL
            state.queue[i].track.artworkVersion = version
            changed = true
        }
        if changed {
            updateNowPlayingInfo()
            pushWidgetUpdate()
        }
    }

    private func loadAndPlayCurrent(startAtMs: Int64, shouldFadeIn: Bool) {
        guard let item = state.queue[safe: state.currentIndex] else { return }
        let track = item.track
        do {
            let file = try AVAudioFile(forReading: track.contentURL)
            currentAudioFile = file
            let durationMs = Int64(Double(file.length) / file.processingFormat.sampleRate * 1000.0)
            state.durationMs = max(durationMs, track.durationMs)
            state.positionMs = startAtMs

            let startFrame = AVAudioFramePosition(Double(startAtMs) / 1000.0 * file.processingFormat.sampleRate)
            ensureEngineRunning()
            engine.mainMixerNode.outputVolume = (shouldFadeIn && state.fadeDurationSec > 0.1) ? 0.05 : 1.0

            isPausedManually = false
            scheduleFromFrame(file: file, startFrame: startFrame, autoPlay: true)
            state.isPlaying = true
            startPositionTimer()

            if shouldFadeIn && state.fadeDurationSec > 0.1 {
                animateVolume(from: 0.05, to: 1.0, durationMs: Int64(state.fadeDurationSec * 650.0))
            }

            if lastStartedQueueId != item.queueId {
                lastStartedQueueId = item.queueId
                statsRepository.recordTrackStarted(trackId: track.id, title: track.title, artist: track.artist)
            }
            updateNowPlayingInfo()
            pushWidgetUpdate()
        } catch {
            pauseImmediate()
        }
    }

    private func scheduleFromFrame(file: AVAudioFile, startFrame: AVAudioFramePosition, autoPlay: Bool) {
        scheduleGeneration += 1
        let gen = scheduleGeneration
        playerNode.stop()

        let safeStart = max(0, min(startFrame, max(0, file.length - 1)))
        let remaining = AVAudioFrameCount(max(0, file.length - safeStart))
        seekOffsetFrame = safeStart
        guard remaining > 0 else { return }

        let format = file.processingFormat
        engine.disconnectNodeOutput(playerNode)
        engine.disconnectNodeOutput(eqNode)
        engine.connect(playerNode, to: eqNode, format: format)
        engine.connect(eqNode, to: engine.mainMixerNode, format: format)

        playerNode.scheduleSegment(
            file,
            startingFrame: safeStart,
            frameCount: remaining,
            at: nil,
            completionCallbackType: .dataPlayedBack
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self = self, self.scheduleGeneration == gen, !self.isPausedManually else { return }
                self.handleTrackEnded()
            }
        }

        if autoPlay {
            ensureEngineRunning()
            playerNode.play()
        }
    }

    private func handleTrackEnded() {
        switch state.repeatMode {
        case .one:
            loadAndPlayCurrent(startAtMs: 0, shouldFadeIn: false)
        case .all:
            skipNext()
        case .off:
            if state.shuffleEnabled || state.currentIndex + 1 < state.queue.count {
                skipNext()
            } else {
                pauseImmediate()
                state.positionMs = 0
            }
        }
    }

    private func startPositionTimer() {
        stopPositionTimer()
        statsTickCounter = 0
        positionTimer = Timer.scheduledTimer(withTimeInterval: 0.12, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in self?.onPositionTick() }
        }
    }

    private func stopPositionTimer() {
        positionTimer?.invalidate()
        positionTimer = nil
    }

    private func onPositionTick() {
        guard state.isPlaying,
              let file = currentAudioFile,
              let nodeTime = playerNode.lastRenderTime,
              let playerTime = playerNode.playerTime(forNodeTime: nodeTime) else { return }

        let sr = file.processingFormat.sampleRate
        let currentFrame = seekOffsetFrame + playerTime.sampleTime
        let posMs = max(0, min(Int64(Double(currentFrame) / sr * 1000.0), state.durationMs))
        state.positionMs = posMs

        let fadeMs = Int64(state.fadeDurationSec * 1000.0)
        if fadeMs > 300 && state.durationMs > fadeMs * 2 && state.sleepTimerRemainingSec == 0 {
            let remaining = state.durationMs - posMs
            if remaining >= 0 && remaining <= fadeMs {
                engine.mainMixerNode.outputVolume = Float(max(0.05, min(1.0, Double(remaining) / Double(fadeMs))))
            } else if fadeTask == nil && engine.mainMixerNode.outputVolume < 0.99 && posMs > fadeMs {
                engine.mainMixerNode.outputVolume = 1.0
            }
        }

        statsTickCounter += 0.12
        if statsTickCounter >= 5.0 {
            statsTickCounter = 0
            if let track = state.currentTrack {
                statsRepository.recordListeningDelta(trackId: track.id, title: track.title, artist: track.artist, deltaMs: 5000)
            }
        }
    }

    private func animateVolume(from: Float, to: Float, durationMs: Int64) {
        fadeTask?.cancel()
        if durationMs <= 80 { engine.mainMixerNode.outputVolume = min(max(to, 0), 1); return }
        fadeTask = Task { [weak self] in
            let steps = max(4, Int(durationMs / 40))
            let stepNs = UInt64(max(16, durationMs / Int64(steps))) * 1_000_000
            for i in 0...steps {
                if Task.isCancelled { return }
                let t = Float(i) / Float(steps)
                let smooth = t * t * (3 - 2 * t)
                self?.engine.mainMixerNode.outputVolume = min(max(from + (to - from) * smooth, 0), 1)
                if i < steps { try? await Task.sleep(nanoseconds: stepNs) }
            }
            self?.fadeTask = nil
        }
    }

    private func updateNowPlayingInfo() {
        guard let track = state.currentTrack else {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            return
        }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: track.title,
            MPMediaItemPropertyArtist: track.artist,
            MPMediaItemPropertyAlbumTitle: track.album,
            MPMediaItemPropertyPlaybackDuration: Double(state.durationMs) / 1000.0,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: Double(state.positionMs) / 1000.0,
            MPNowPlayingInfoPropertyPlaybackRate: state.isPlaying ? 1.0 : 0.0
        ]
        if let artURL = track.artworkURL,
           let data = try? Data(contentsOf: URL(fileURLWithPath: artURL.path)),
           let img = UIImage(data: data) {
            info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: img.size) { _ in img }
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    private func pushWidgetUpdate() {
        var snap = WidgetSharedStore.load()
        if let track = state.currentTrack {
            snap.title = track.title
            snap.artist = track.artist
            snap.isPlaying = state.isPlaying
            snap.artworkPath = track.artworkURL?.path
        } else {
            snap.title = ""
            snap.artist = ""
            snap.isPlaying = false
            snap.artworkPath = nil
        }
        WidgetSharedStore.save(snap)
        WidgetCenter.shared.reloadAllTimelines()
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}