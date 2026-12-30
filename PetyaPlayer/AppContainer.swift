import Foundation

final class AppContainer {
    let urlSession: URLSession
    let themePreferences: ThemePreferences
    let themeManager: ThemeManager
    let localAudioRepository: LocalAudioRepository
    let playlistRepository: PlaylistRepository
    let statsRepository: ListeningStatsRepository
    let audioPlayerController: AudioPlayerController
    let itunesCoverRepository: ItunesCoverRepository
    let id3ArtworkEmbedder: Id3ArtworkEmbedder
    let siteScraperRepository: SiteScraperRepository
    let downloadManager: TrackDownloadManager

    var onLibraryRefreshRequested: (() -> Void)?

    @MainActor
    init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 15
        config.timeoutIntervalForResource = 60
        config.httpAdditionalHeaders = ["User-Agent": "DotDeck-iOS/1.1"]
        self.urlSession = URLSession(configuration: config)

        self.themePreferences = ThemePreferences()
        self.themeManager = ThemeManager(preferences: themePreferences)
        self.localAudioRepository = LocalAudioRepository()
        self.playlistRepository = PlaylistRepository()
        self.statsRepository = ListeningStatsRepository()
        self.audioPlayerController = AudioPlayerController(statsRepository: statsRepository)
        self.itunesCoverRepository = ItunesCoverRepository(session: urlSession)
        self.id3ArtworkEmbedder = Id3ArtworkEmbedder()
        self.siteScraperRepository = SiteScraperRepository(session: urlSession)

        var refreshBridge: (() -> Void)?
        self.downloadManager = TrackDownloadManager(
            onDownloadCompleted: { refreshBridge?() }
        )
        refreshBridge = { [weak self] in
            self?.onLibraryRefreshRequested?()
        }
    }
}