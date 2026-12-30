import Combine
import Foundation
import MediaPlayer
import SwiftUI

public enum SearchSourceMode: String, CaseIterable {
    case builtinPreviews
    case customDonorSite
}

public struct CoverPickerState: Equatable {
    public var isOpen = false
    public var targetTrack: Track?
    public var query = ""
    public var isLoading = false
    public var isApplying = false
    public var results: [CoverArtResult] = []
    public var error: String?
}

public struct PendingCoverProposal: Identifiable, Equatable {
    public let id = UUID()
    public let track: Track
    public let cover: CoverArtResult
    public let imageBytes: Data
}

public struct BatchCoverState: Equatable {
    public var isRunning = false
    public var processed = 0
    public var total = 0
    public var updated = 0
    public var currentTitle = ""
    public var pendingProposal: PendingCoverProposal?
}

public struct DownloaderState: Equatable {
    public var query = ""
    public var sourceMode: SearchSourceMode = .builtinPreviews
    public var donorBaseUrl = ""
    public var directUrl = ""
    public var isSearching = false
    public var results: [RemoteTrackResult] = []
    public var error: String?
}

@MainActor
public final class DotDeckViewModel: ObservableObject {
    public let container: AppContainer

    @Published public var selectedTab: AppTab = .library
    @Published public var tracks: [Track] = []
    @Published public var libraryFilter: String = ""
    @Published public var sortMode: TrackSortMode = .dateAdded
    @Published public var groupByLetter: Bool = true
    @Published public var selectedPlaylistId: String = Playlist.allTracksFilter
    @Published public var hasAudioPermission: Bool = false
    @Published public var isScanning: Bool = false

    @Published public var appearance: AppearanceSettings = .init()
    @Published public var colors: DotDeckColors = .default
    @Published public var playback: PlaybackUiState = .init()
    @Published public var eqState: EqualizerState = .init()
    @Published public var playlists: [Playlist] = []
    @Published public var stats: ListeningStatsSnapshot = .init()
    @Published public var downloadTasks: [DownloadTask] = []

    @Published public var isQueueSheetOpen = false
    @Published public var isEqualizerSheetOpen = false
    @Published public var isStatsSheetOpen = false
    @Published public var isCreatePlaylistDialogOpen = false
    @Published public var renamePlaylistTarget: Playlist?
    @Published public var playlistTrackDialogTarget: Track?
    @Published public var deleteConfirmTrack: Track?
    @Published public var isFileImporterPresented = false

    @Published public var coverPicker = CoverPickerState()
    @Published public var batchCover = BatchCoverState()
    @Published public var downloader = DownloaderState()
    @Published public var uiMessage: UiMessage?

    private var batchTask: Task<Void, Never>?
    private var batchContinuation: CheckedContinuation<Bool, Never>?
    private var cancellables = Set<AnyCancellable>()

    public init(container: AppContainer) {
        self.container = container
        self.sortMode = container.themePreferences.loadTrackSortMode()
        self.groupByLetter = container.themePreferences.loadGroupByLetter()
        self.downloader.donorBaseUrl = container.themePreferences.loadDonorSiteUrl()
        self.hasAudioPermission = MPMediaLibrary.authorizationStatus() == .authorized

        let savedEq = container.themePreferences.loadEq()
        AudioEffectsBus.shared.restoreFromPreferences(savedEq)

        bindPublishers()
        container.onLibraryRefreshRequested = { [weak self] in
            Task { @MainActor in self?.refreshLibrary() }
        }
        refreshLibrary()
    }

    private func bindPublishers() {
        container.themeManager.$settings
            .receive(on: DispatchQueue.main)
            .sink { [weak self] s in
                self?.appearance = s
                self?.container.audioPlayerController.setFadeDurationSec(s.fadeDurationSec)
            }
            .store(in: &cancellables)

        container.themeManager.$colors
            .receive(on: DispatchQueue.main)
            .assign(to: &$colors)

        container.audioPlayerController.$state
            .receive(on: DispatchQueue.main)
            .sink { [weak self] p in
                self?.playback = p
                self?.container.themeManager.onCurrentTrackArtworkChanged(
                    url: p.currentTrack?.artworkURL,
                    version: p.currentTrack?.artworkVersion ?? 0
                )
            }
            .store(in: &cancellables)

        AudioEffectsBus.shared.$state
            .receive(on: DispatchQueue.main)
            .assign(to: &$eqState)

        container.playlistRepository.$playlists
            .receive(on: DispatchQueue.main)
            .assign(to: &$playlists)

        container.statsRepository.$snapshot
            .receive(on: DispatchQueue.main)
            .assign(to: &$stats)

        container.downloadManager.$tasks
            .receive(on: DispatchQueue.main)
            .assign(to: &$downloadTasks)
    }

    public var isCurrentFavorite: Bool {
        guard let tid = playback.currentTrack?.id else { return false }
        return playlists.first(where: { $0.isBuiltInFavorites })?.trackIds.contains(tid) ?? false
    }

    public func handleDeepLink(_ url: URL) {
        guard url.scheme == "petyaplayer" else { return }
        switch url.host {
        case "playpause": togglePlayPause()
        case "next": skipNext()
        case "prev": skipPrevious()
        default: break
        }
    }

    public func requestAudioPermission() {
        MPMediaLibrary.requestAuthorization { [weak self] status in
            Task { @MainActor in
                self?.hasAudioPermission = (status == .authorized)
                self?.refreshLibrary()
            }
        }
    }

    public func importFiles(result: Result<[URL], Error>) {
        Task {
            switch result {
            case .success(let urls):
                let count = await container.localAudioRepository.importAudioFiles(urls: urls)
                if count > 0 {
                    refreshLibrary()
                    showMessage("Импортировано треков: \(count)")
                } else {
                    showMessage("Не найдено поддерживаемых аудиофайлов", isError: true)
                }
            case .failure(let error):
                showMessage("Ошибка импорта: \(error.localizedDescription)", isError: true)
            }
        }
    }

    public func refreshLibrary() {
        Task {
            isScanning = true
            let deviceTracks = await container.localAudioRepository.loadDeviceTracks()
            tracks = deviceTracks.isEmpty
                ? await container.localAudioRepository.ensureBuiltInSynthSamples()
                : deviceTracks
            isScanning = false
        }
    }

    public func setTrackSortMode(_ mode: TrackSortMode) {
        sortMode = mode
        container.themePreferences.setTrackSortMode(mode)
        showMessage("Сортировка: \(mode.label)")
    }

    public func setGroupByLetter(_ enabled: Bool) {
        groupByLetter = enabled
        container.themePreferences.setGroupByLetter(enabled)
    }

    public func createPlaylist(name: String, initialTrackId: Int64? = nil, autoSelect: Bool = true) {
        isCreatePlaylistDialogOpen = false
        if let created = container.playlistRepository.createPlaylist(name: name, initialTrackId: initialTrackId) {
            if autoSelect && initialTrackId == nil { selectedPlaylistId = created.id }
            showMessage("Плейлист «\(created.name)» создан")
        }
    }

    public func renamePlaylist(playlistId: String, newName: String) {
        container.playlistRepository.renamePlaylist(playlistId: playlistId, newName: newName)
        renamePlaylistTarget = nil
        showMessage("Плейлист переименован")
    }

    public func deletePlaylist(_ playlist: Playlist) {
        container.playlistRepository.deletePlaylist(playlistId: playlist.id)
        if selectedPlaylistId == playlist.id { selectedPlaylistId = Playlist.allTracksFilter }
        showMessage("Плейлист «\(playlist.name)» удалён")
    }

    public func toggleTrackInPlaylist(playlistId: String, track: Track) {
        let added = container.playlistRepository.toggleTrackInPlaylist(playlistId: playlistId, trackId: track.id)
        let name = playlists.first(where: { $0.id == playlistId })?.name ?? "плейлист"
        showMessage(added ? "Добавлено в «\(name)»" : "Убрано из «\(name)»")
    }

    public func toggleFavorite(_ track: Track) {
        let added = container.playlistRepository.toggleFavorite(trackId: track.id)
        showMessage(added ? "«\(track.title)» в избранном" : "Убрано из избранного")
    }

    public func removeTrackFromCurrentPlaylist(_ track: Track) {
        guard selectedPlaylistId != Playlist.allTracksFilter else { return }
        container.playlistRepository.removeTrackFromPlaylist(playlistId: selectedPlaylistId, trackId: track.id)
        showMessage("Трек убран из плейлиста")
    }

    public func playPlaylist(_ list: [Track], shuffle: Bool) {
        guard !list.isEmpty else { return }
        let ordered = shuffle ? list.shuffled() : list
        container.audioPlayerController.playTrack(ordered[0], contextTracks: ordered)
        selectedTab = .player
    }

    public func confirmDeleteTrack() {
        guard let target = deleteConfirmTrack else { return }
        deleteConfirmTrack = nil
        let ok = container.localAudioRepository.deleteTrack(target)
        if ok || target.filePath == nil {
            container.playlistRepository.removeTrackFromAllPlaylists(trackId: target.id)
            container.audioPlayerController.removeTrackById(target.id)
            tracks.removeAll { $0.id == target.id }
            showMessage("Трек «\(target.title)» удалён")
        } else {
            showMessage("Не удалось удалить файл", isError: true)
        }
    }

    public func playTrackAndOpenPlayer(_ track: Track) {
        container.audioPlayerController.playTrack(track, contextTracks: filteredTracksSnapshot())
        selectedTab = .player
    }

    public func playNext(_ track: Track) {
        container.audioPlayerController.playNext(track)
        showMessage("«\(track.title)» сыграет следующим")
    }

    public func addToQueue(_ track: Track) {
        container.audioPlayerController.addToQueue(track)
        showMessage("«\(track.title)» добавлен в конец очереди")
    }

    public func moveQueueItem(from: IndexSet, to: Int) {
        guard let src = from.first else { return }
        container.audioPlayerController.moveQueueItem(fromIndex: src, toIndex: to)
    }

    public func removeQueueItem(at index: Int) { container.audioPlayerController.removeQueueItem(at: index) }
    public func skipToQueueItem(index: Int) { container.audioPlayerController.skipToQueueItem(index: index) }
    public func clearQueue() { container.audioPlayerController.clearQueue(); showMessage("Очередь очищена") }
    public func togglePlayPause() { container.audioPlayerController.togglePlayPause() }
    public func seekTo(ms: Int64) { container.audioPlayerController.seekTo(ms: ms) }
    public func skipNext() { container.audioPlayerController.skipNext() }
    public func skipPrevious() { container.audioPlayerController.skipPrevious() }
    public func toggleShuffle() { container.audioPlayerController.toggleShuffle() }
    public func cycleRepeatMode() { container.audioPlayerController.cycleRepeatMode() }

    public func setFadeDurationSec(_ seconds: Double) {
        container.themeManager.setFadeDurationSec(seconds)
        container.audioPlayerController.setFadeDurationSec(seconds)
    }

    public func setSleepTimerMinutes(_ minutes: Int) {
        container.audioPlayerController.setSleepTimerMinutes(minutes)
        showMessage(minutes > 0 ? "Таймер сна: \(minutes) мин (с плавным затуханием)" : "Таймер сна выключен")
    }

    public func clearStats() {
        container.statsRepository.clearStats()
        showMessage("Статистика прослушиваний сброшена")
    }

    public func playTrackByIdFromStats(_ trackId: Int64) {
        if let found = tracks.first(where: { $0.id == trackId }) {
            isStatsSheetOpen = false
            playTrackAndOpenPlayer(found)
        } else {
            showMessage("Этот трек уже удалён из медиатеки", isError: true)
        }
    }

    public func setEqEnabled(_ enabled: Bool) { AudioEffectsBus.shared.setEnabled(enabled); persistEq() }
    public func selectEqPreset(_ preset: EqPreset) { AudioEffectsBus.shared.applyPreset(preset); persistEq() }
    public func setEqBand(index: Int, value: Float) { AudioEffectsBus.shared.setBandLevel(index: index, normalized: value); persistEq() }
    public func setBassBoost(_ strength: Float) { AudioEffectsBus.shared.setBassBoost(strength); persistEq() }

    private func persistEq() {
        let cur = AudioEffectsBus.shared.state
        container.themePreferences.saveEq(
            enabled: cur.enabled,
            presetName: cur.activePreset.rawValue,
            bandsCsv: AudioEffectsBus.shared.exportBandsCsv(),
            bassBoost: cur.bassBoost
        )
    }

    public func toggleCoverDynamicColor() {
        container.themeManager.toggleCoverDynamicColor()
        let enabled = container.themeManager.settings.colorMode == .autoCover
        showMessage(enabled ? "Цвет фона и акцентов подстраивается под обложку" : "Динамический цвет от обложки выключен")
    }

    public func onWallpaperPickedData(_ data: Data) {
        Task {
            let ok = await container.themeManager.saveCustomWallpaperData(data)
            showMessage(ok ? "Обои установлены — цвета обновлены" : "Не удалось загрузить изображение", isError: !ok)
        }
    }

    public func applySampleWallpaper() {
        container.themeManager.applySampleWallpaper()
        showMessage("Включены встроенные обои и авто-цвет")
    }

    public func resetWallpaper() {
        container.themeManager.resetToPureBlack()
        showMessage("Возвращён глубокий чёрный фон #0A0A0A")
    }

    public func cycleVisualizerPreset() {
        container.themeManager.cycleVisualizerPreset()
        showMessage("Визуализация: \(container.themeManager.settings.visualizerPreset.label)")
    }

    public func setManualAccentHex(_ hex: String) -> Bool {
        let ok = container.themeManager.setManualAccentHex(hex)
        if !ok { showMessage("Некорректный HEX (пример: #FF3B30)", isError: true) }
        return ok
    }

    public func openCoverPicker(_ track: Track) {
        let query = buildCoverQuery(track)
        coverPicker = CoverPickerState(isOpen: true, targetTrack: track, query: query)
        searchCovers(explicitQuery: query)
    }

    public func closeCoverPicker() { coverPicker = CoverPickerState() }

    public func searchCovers(explicitQuery: String? = nil) {
        let q = (explicitQuery ?? coverPicker.query).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return }
        Task {
            coverPicker.isLoading = true
            coverPicker.error = nil
            do {
                coverPicker.results = try await container.itunesCoverRepository.searchCovers(query: q)
            } catch {
                coverPicker.error = error.localizedDescription
            }
            coverPicker.isLoading = false
        }
    }

    public func applyCoverArt(_ cover: CoverArtResult) {
        guard let target = coverPicker.targetTrack else { return }
        Task {
            coverPicker.isApplying = true
            coverPicker.error = nil
            do {
                let bytes = try await container.itunesCoverRepository.downloadCoverBytes(imageUrl: cover.highResUrl)
                let outcome = try await container.id3ArtworkEmbedder.saveAndEmbedArtwork(track: target, imageBytes: bytes)
                applyArtworkToTrackAndTheme(trackId: target.id, url: outcome.newArtworkURL, version: outcome.version)
                coverPicker = CoverPickerState()
                showMessage(outcome.statusMessage)
            } catch {
                coverPicker.isApplying = false
                coverPicker.error = error.localizedDescription
            }
        }
    }

    public func startBatchCoverSearch() {
        guard !batchCover.isRunning else { return }
        batchTask = Task {
            var missing: [Track] = []
            for track in tracks {
                let hasArt = await container.localAudioRepository.hasRealArtwork(track: track)
                if !hasArt { missing.append(track) }
            }
            guard !missing.isEmpty else { showMessage("У всех треков уже есть обложки"); return }

            batchCover = BatchCoverState(isRunning: true, processed: 0, total: missing.count, updated: 0)
            var updatedCount = 0

            for (idx, track) in missing.enumerated() {
                if Task.isCancelled { break }
                batchCover.processed = idx
                batchCover.currentTitle = track.title
                batchCover.pendingProposal = nil

                let query = buildCoverQuery(track)
                if let cover = try? await container.itunesCoverRepository.searchCovers(query: query).first,
                   let bytes = try? await container.itunesCoverRepository.downloadCoverBytes(imageUrl: cover.highResUrl) {
                    if Task.isCancelled { break }
                    let accepted = await withCheckedContinuation { (cont: CheckedContinuation<Bool, Never>) in
                        self.batchContinuation = cont
                        self.batchCover.pendingProposal = PendingCoverProposal(track: track, cover: cover, imageBytes: bytes)
                    }
                    batchContinuation = nil
                    batchCover.pendingProposal = nil

                    if accepted && !Task.isCancelled,
                       let embedded = try? await container.id3ArtworkEmbedder.saveAndEmbedArtwork(track: track, imageBytes: bytes) {
                        applyArtworkToTrackAndTheme(trackId: track.id, url: embedded.newArtworkURL, version: embedded.version)
                        updatedCount += 1
                    }
                }
                batchCover.processed = idx + 1
                batchCover.updated = updatedCount
                try? await Task.sleep(nanoseconds: 200_000_000)
            }

            batchCover = BatchCoverState()
            if !Task.isCancelled {
                showMessage("Пакетный поиск завершён: обновлено \(updatedCount) из \(missing.count)")
            }
        }
    }

    public func confirmBatchCoverProposal() {
        batchContinuation?.resume(returning: true)
        batchContinuation = nil
    }

    public func skipBatchCoverProposal() {
        batchContinuation?.resume(returning: false)
        batchContinuation = nil
    }

    public func cancelBatchCoverSearch() {
        batchContinuation?.resume(returning: false)
        batchContinuation = nil
        batchTask?.cancel()
        let done = batchCover.updated
        batchCover = BatchCoverState()
        showMessage("Поиск остановлен (установлено: \(done))")
    }

    private func applyArtworkToTrackAndTheme(trackId: Int64, url: URL, version: Int) {
        if let idx = tracks.firstIndex(where: { $0.id == trackId }) {
            tracks[idx].artworkURL = url
            tracks[idx].artworkVersion = version
        }
        container.audioPlayerController.updateTrackArtwork(trackId: trackId, newArtworkURL: url, version: version)
        if playback.currentTrack?.id == trackId {
            container.themeManager.onCurrentTrackArtworkChanged(url: url, version: version)
        }
    }

    private func buildCoverQuery(_ track: Track) -> String {
        if track.isBuiltInSample { return "electronic ambient minimal" }
        let artistPart = (track.artist.isEmpty || track.artist == "Неизвестный") ? "" : "\(track.artist) "
        return (artistPart + track.title).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public func updateDonorBaseUrl(_ url: String) {
        downloader.donorBaseUrl = url
        container.themePreferences.setDonorSiteUrl(url)
    }

    public func searchRemoteTracks() {
        let q = downloader.query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { showMessage("Введите название трека для поиска", isError: true); return }
        Task {
            downloader.isSearching = true
            downloader.error = nil
            do {
                let list: [RemoteTrackResult]
                switch downloader.sourceMode {
                case .builtinPreviews:
                    list = try await container.siteScraperRepository.searchBuiltInPreviews(query: q)
                case .customDonorSite:
                    list = try await container.siteScraperRepository.searchOnDonorSite(
                        query: q,
                        config: SiteScraperConfig(baseUrl: downloader.donorBaseUrl)
                    )
                }
                downloader.results = list
                downloader.error = list.isEmpty ? "Ничего не найдено по запросу «\(q)»" : nil
            } catch {
                downloader.results = []
                downloader.error = error.localizedDescription
            }
            downloader.isSearching = false
        }
    }

    public func downloadRemoteTrack(_ item: RemoteTrackResult) {
        container.downloadManager.enqueueDownload(title: item.title, artist: item.artist, urlString: item.downloadUrl)
        showMessage("Загрузка начата: \(item.title)")
    }

    public func downloadDirectUrl() {
        let url = downloader.directUrl.trimmingCharacters(in: .whitespacesAndNewlines)
        guard url.hasPrefix("https://") || url.hasPrefix("http://") else {
            showMessage("Введите корректный URL (https://...)", isError: true)
            return
        }
        let last = url.components(separatedBy: "/").last?.components(separatedBy: "?").first ?? "Track"
        let title = last.components(separatedBy: ".").dropLast().joined(separator: ".")
        container.downloadManager.enqueueDownload(title: title.isEmpty ? "Track" : title, artist: "Direct", urlString: url)
        downloader.directUrl = ""
        showMessage("Скачивание по ссылке добавлено")
    }

    public func removeDownloadTask(id: String) { container.downloadManager.removeTask(id: id) }

    public func showMessage(_ text: String, isError: Bool = false) {
        let msg = UiMessage(text: text, isError: isError)
        uiMessage = msg
        Task {
            try? await Task.sleep(nanoseconds: 2_800_000_000)
            if self.uiMessage?.id == msg.id { self.uiMessage = nil }
        }
    }

    public func filteredTracksSnapshot() -> [Track] {
        let byPlaylist: [Track]
        if selectedPlaylistId == Playlist.allTracksFilter {
            byPlaylist = tracks
        } else {
            let ids = Set(playlists.first(where: { $0.id == selectedPlaylistId })?.trackIds ?? [])
            byPlaylist = tracks.filter { ids.contains($0.id) }
        }
        let q = libraryFilter.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let matched = q.isEmpty ? byPlaylist : byPlaylist.filter {
            $0.title.lowercased().contains(q) ||
            $0.artist.lowercased().contains(q) ||
            $0.album.lowercased().contains(q)
        }
        return sortTracks(matched, sortMode: sortMode)
    }
}