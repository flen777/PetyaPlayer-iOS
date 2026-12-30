import Foundation

public struct Track: Identifiable, Equatable, Hashable {
    public let id: Int64
    public let title: String
    public let artist: String
    public let album: String
    public let durationMs: Int64
    public let contentURL: URL
    public let filePath: String?
    public var artworkURL: URL?
    public var artworkVersion: Int
    public let bitrateKbps: Int?
    public let sampleRateHz: Int?
    public let mimeType: String
    public let isBuiltInSample: Bool

    public init(
        id: Int64,
        title: String,
        artist: String,
        album: String,
        durationMs: Int64,
        contentURL: URL,
        filePath: String? = nil,
        artworkURL: URL? = nil,
        artworkVersion: Int = 0,
        bitrateKbps: Int? = nil,
        sampleRateHz: Int? = nil,
        mimeType: String = "audio/mpeg",
        isBuiltInSample: Bool = false
    ) {
        self.id = id
        self.title = title
        self.artist = artist
        self.album = album
        self.durationMs = durationMs
        self.contentURL = contentURL
        self.filePath = filePath
        self.artworkURL = artworkURL
        self.artworkVersion = artworkVersion
        self.bitrateKbps = bitrateKbps
        self.sampleRateHz = sampleRateHz
        self.mimeType = mimeType
        self.isBuiltInSample = isBuiltInSample
    }
}

public struct QueueItem: Identifiable, Equatable {
    public var id: String { queueId }
    public let queueId: String
    public var track: Track

    public init(queueId: String = UUID().uuidString, track: Track) {
        self.queueId = queueId
        self.track = track
    }
}

public struct RemoteTrackResult: Identifiable, Equatable {
    public let id: String
    public let title: String
    public let artist: String
    public let durationText: String
    public let downloadUrl: String
    public let coverUrl: String?
    public let sourceLabel: String

    public init(
        id: String,
        title: String,
        artist: String,
        durationText: String,
        downloadUrl: String,
        coverUrl: String? = nil,
        sourceLabel: String = "WEB"
    ) {
        self.id = id
        self.title = title
        self.artist = artist
        self.durationText = durationText
        self.downloadUrl = downloadUrl
        self.coverUrl = coverUrl
        self.sourceLabel = sourceLabel
    }
}

public enum DownloadStatus: String, Equatable {
    case queued
    case downloading
    case completed
    case failed
}

public struct DownloadTask: Identifiable, Equatable {
    public let id: String
    public let title: String
    public let artist: String
    public let url: String
    public var progress: Double
    public var bytesRead: Int64
    public var totalBytes: Int64
    public var status: DownloadStatus
    public var savedPath: String?
    public var errorMessage: String?

    public init(
        id: String = UUID().uuidString,
        title: String,
        artist: String,
        url: String,
        progress: Double = 0,
        bytesRead: Int64 = 0,
        totalBytes: Int64 = -1,
        status: DownloadStatus = .queued,
        savedPath: String? = nil,
        errorMessage: String? = nil
    ) {
        self.id = id
        self.title = title
        self.artist = artist
        self.url = url
        self.progress = progress
        self.bytesRead = bytesRead
        self.totalBytes = totalBytes
        self.status = status
        self.savedPath = savedPath
        self.errorMessage = errorMessage
    }
}

public struct CoverArtResult: Identifiable, Equatable {
    public let id: String
    public let trackName: String
    public let artistName: String
    public let collectionName: String
    public let previewUrl: String
    public let highResUrl: String
}

public enum AppTab: String, CaseIterable, Identifiable {
    case library = "library"
    case player = "player"
    case download = "download"
    case settings = "settings"

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .library: return "Треки"
        case .player: return "Плеер"
        case .download: return "Поиск"
        case .settings: return "Стиль"
        }
    }

    public var systemIcon: String {
        switch self {
        case .library: return "music.note.list"
        case .player: return "play.circle"
        case .download: return "arrow.down.circle"
        case .settings: return "paintpalette"
        }
    }

    public var selectedSystemIcon: String {
        switch self {
        case .library: return "music.note.list"
        case .player: return "play.circle.fill"
        case .download: return "arrow.down.circle.fill"
        case .settings: return "paintpalette.fill"
        }
    }
}

public enum RepeatMode: String, Equatable {
    case off
    case all
    case one
}

public struct UiMessage: Identifiable, Equatable {
    public let id = UUID()
    public let text: String
    public let isError: Bool

    public init(text: String, isError: Bool = false) {
        self.text = text
        self.isError = isError
    }
}

public struct Playlist: Identifiable, Codable, Equatable {
    public static let favoritesId = "favorites"
    public static let allTracksFilter = "all"

    public let id: String
    public var name: String
    public var trackIds: [Int64]
    public var isBuiltInFavorites: Bool
    public var createdAtMs: Int64

    public init(
        id: String,
        name: String,
        trackIds: [Int64] = [],
        isBuiltInFavorites: Bool = false,
        createdAtMs: Int64 = Int64(Date().timeIntervalSince1970 * 1000)
    ) {
        self.id = id
        self.name = name
        self.trackIds = trackIds
        self.isBuiltInFavorites = isBuiltInFavorites
        self.createdAtMs = createdAtMs
    }
}

public enum TrackSortMode: String, CaseIterable, Identifiable, Codable {
    case dateAdded = "DATE_ADDED"
    case titleAsc = "TITLE_ASC"
    case titleDesc = "TITLE_DESC"
    case artistAsc = "ARTIST_ASC"

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .dateAdded: return "По дате добавления"
        case .titleAsc: return "По названию (А → Я)"
        case .titleDesc: return "По названию (Я → А)"
        case .artistAsc: return "По исполнителю (А → Я)"
        }
    }

    public var shortLabel: String {
        switch self {
        case .dateAdded: return "ДАТА"
        case .titleAsc: return "А–Я"
        case .titleDesc: return "Я–А"
        case .artistAsc: return "АРТ"
        }
    }
}

public func sortTracks(_ tracks: [Track], sortMode: TrackSortMode) -> [Track] {
    switch sortMode {
    case .dateAdded:
        return tracks
    case .titleAsc:
        return tracks.sorted {
            let cmp = $0.title.trimmingCharacters(in: .whitespaces)
                .localizedCaseInsensitiveCompare($1.title.trimmingCharacters(in: .whitespaces))
            if cmp != .orderedSame { return cmp == .orderedAscending }
            return $0.artist.trimmingCharacters(in: .whitespaces)
                .localizedCaseInsensitiveCompare($1.artist.trimmingCharacters(in: .whitespaces)) == .orderedAscending
        }
    case .titleDesc:
        return tracks.sorted {
            let cmp = $0.title.trimmingCharacters(in: .whitespaces)
                .localizedCaseInsensitiveCompare($1.title.trimmingCharacters(in: .whitespaces))
            if cmp != .orderedSame { return cmp == .orderedDescending }
            return $0.artist.trimmingCharacters(in: .whitespaces)
                .localizedCaseInsensitiveCompare($1.artist.trimmingCharacters(in: .whitespaces)) == .orderedDescending
        }
    case .artistAsc:
        return tracks.sorted {
            let cmp = $0.artist.trimmingCharacters(in: .whitespaces)
                .localizedCaseInsensitiveCompare($1.artist.trimmingCharacters(in: .whitespaces))
            if cmp != .orderedSame { return cmp == .orderedAscending }
            return $0.title.trimmingCharacters(in: .whitespaces)
                .localizedCaseInsensitiveCompare($1.title.trimmingCharacters(in: .whitespaces)) == .orderedAscending
        }
    }
}

public func trackGroupLetter(_ track: Track, sortMode: TrackSortMode) -> String {
    let source = sortMode == .artistAsc ? track.artist : track.title
    guard let first = source.trimmingCharacters(in: .whitespaces).first else { return "#" }
    return first.isLetter ? String(first).uppercased() : "#"
}

public func formatDurationMs(_ ms: Int64) -> String {
    let totalSec = max(0, ms / 1000)
    let min = totalSec / 60
    let sec = totalSec % 60
    return String(format: "%02d:%02d", min, sec)
}

public func formatTotalListening(_ ms: Int64) -> String {
    let totalMin = max(0, ms / 60_000)
    let hours = totalMin / 60
    let mins = totalMin % 60
    let secs = (ms / 1000) % 60
    if hours > 0 { return "\(hours)ч \(mins)м" }
    if totalMin > 0 { return "\(totalMin) мин" }
    return "\(secs) сек"
}