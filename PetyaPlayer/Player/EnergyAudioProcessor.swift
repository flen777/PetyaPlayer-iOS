import AVFoundation
import Combine
import Foundation

public struct AudioPulse: Equatable {
    public var rms: Double = 0
    public var beatImpulse: Double = 0
    public var beatCount: Int = 0
}

public final class AudioEnergyBus: ObservableObject {
    public static let shared = AudioEnergyBus()

    @Published public private(set) var pulse = AudioPulse()

    private let lock = NSLock()
    private var currentEnergy: Double = 0
    private var avgEnergy: Double = 0.08
    private var lastBeatTimeMs: Double = 0
    private var beatCounter: Int = 0

    private init() {}

    public func process(buffer: AVAudioPCMBuffer) {
        guard let channelData = buffer.floatChannelData else { return }
        let frameLength = Int(buffer.frameLength)
        guard frameLength > 0 else { return }
        let samples = channelData[0]
        var sumSq: Double = 0
        var count = 0
        var i = 0
        while i < frameLength {
            let s = Double(samples[i])
            sumSq += s * s
            count += 1
            i += 6
        }
        guard count > 0 else { return }
        let rms = sqrt(sumSq / Double(count))
        let boosted = min(max(rms * 3.4, 0), 1)
        publish(rawRms: boosted)
    }

    public func publish(rawRms: Double) {
        lock.lock()
        let smoothed = rawRms > currentEnergy
            ? currentEnergy * 0.28 + rawRms * 0.72
            : currentEnergy * 0.80 + rawRms * 0.20
        currentEnergy = min(max(smoothed, 0), 1)
        avgEnergy = avgEnergy * 0.92 + currentEnergy * 0.08

        let nowMs = Date().timeIntervalSince1970 * 1000
        let isBeat = currentEnergy > max(avgEnergy * 1.28, 0.18) && (nowMs - lastBeatTimeMs) > 210
        let nextImpulse: Double
        if isBeat {
            lastBeatTimeMs = nowMs
            beatCounter += 1
            nextImpulse = min(max(currentEnergy * 1.25, 0.45), 1.0)
        } else {
            nextImpulse = min(max(pulse.beatImpulse * 0.86, 0), 1)
        }
        let nextPulse = AudioPulse(rms: currentEnergy, beatImpulse: nextImpulse, beatCount: beatCounter)
        lock.unlock()

        DispatchQueue.main.async {
            self.pulse = nextPulse
        }
    }

    public func reset() {
        lock.lock()
        currentEnergy = 0
        avgEnergy = 0.08
        let nextPulse = AudioPulse(rms: 0, beatImpulse: 0, beatCount: beatCounter)
        lock.unlock()

        DispatchQueue.main.async {
            self.pulse = nextPulse
        }
    }
}