import Combine
import Foundation

public struct TrackListeningStat: Identifiable, Codable, Equatable {
    public var id: Int64 { trackId }
    public let trackId: Int64
    public var title: String
    public var artist: String
    public var playCount: Int
    public var listeningMs: Int64
    public var lastPlayedMs: Int64
}

public struct ArtistListeningStat: Identifiable, Equatable {
    public var id: String { artist }
    public let artist: String
    public let playCount: Int
    public let listeningMs: Int64
}

public struct ListeningStatsSnapshot: Equatable {
    public var totalListeningMs: Int64 = 0
    public var totalPlays: Int = 0
    public var streakDays: Int = 0
    public var lastSessionDate: String = ""
    public var topTracks: [TrackListeningStat] = []
    public var topArtists: [ArtistListeningStat] = []
    public var uniqueTracksCount: Int = 0
}

@MainActor
public final class ListeningStatsRepository: ObservableObject {
    @Published public private(set) var snapshot = ListeningStatsSnapshot()

    private struct RawStats: Codable {
        var totalListeningMs: Int64 = 0
        var totalPlays: Int = 0
        var streakDays: Int = 0
        var lastSessionDate: String = ""
        var tracks: [TrackListeningStat] = []
    }

    private let defaults = UserDefaults.standard
    private let key = "petyaplayer_stats_json"
    private let maxStoredTracks = 150
    private var raw: RawStats

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()

    public init() {
        if let data = defaults.data(forKey: key),
           let decoded = try? JSONDecoder().decode(RawStats.self, from: data) {
            self.raw = decoded
        } else {
            self.raw = RawStats()
        }
        self.snapshot = buildSnapshot(from: self.raw)
    }

    public func recordTrackStarted(trackId: Int64, title: String, artist: String) {
        guard !title.isEmpty else { return }
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        let today = Self.dateFormatter.string(from: Date())
        let cleanArtist = artist.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Неизвестный" : artist

        raw.streakDays = computeNextStreak(lastDate: raw.lastSessionDate, currentStreak: raw.streakDays, today: today)
        raw.lastSessionDate = today
        raw.totalPlays += 1

        if let idx = raw.tracks.firstIndex(where: { $0.trackId == trackId }) {
            raw.tracks[idx].title = title
            raw.tracks[idx].artist = cleanArtist
            raw.tracks[idx].playCount += 1
            raw.tracks[idx].lastPlayedMs = nowMs
        } else {
            raw.tracks.append(TrackListeningStat(trackId: trackId, title: title, artist: cleanArtist, playCount: 1, listeningMs: 0, lastPlayedMs: nowMs))
        }
        trimTracks()
        persist()
    }

    public func recordListeningDelta(trackId: Int64, title: String, artist: String, deltaMs: Int64) {
        guard deltaMs > 0, !title.isEmpty else { return }
        let safeDelta = min(deltaMs, 30_000)
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        let today = Self.dateFormatter.string(from: Date())
        let cleanArtist = artist.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Неизвестный" : artist

        raw.streakDays = computeNextStreak(lastDate: raw.lastSessionDate, currentStreak: raw.streakDays, today: today)
        raw.lastSessionDate = today
        raw.totalListeningMs += safeDelta

        if let idx = raw.tracks.firstIndex(where: { $0.trackId == trackId }) {
            raw.tracks[idx].title = title
            raw.tracks[idx].artist = cleanArtist
            raw.tracks[idx].listeningMs += safeDelta
            raw.tracks[idx].lastPlayedMs = nowMs
        } else {
            raw.tracks.append(TrackListeningStat(trackId: trackId, title: title, artist: cleanArtist, playCount: 1, listeningMs: safeDelta, lastPlayedMs: nowMs))
        }
        trimTracks()
        persist()
    }

    public func clearStats() {
        raw = RawStats()
        defaults.removeObject(forKey: key)
        snapshot = ListeningStatsSnapshot()
    }

    private func trimTracks() {
        guard raw.tracks.count > maxStoredTracks else { return }
        raw.tracks.sort {
            if $0.playCount != $1.playCount { return $0.playCount > $1.playCount }
            return $0.lastPlayedMs > $1.lastPlayedMs
        }
        raw.tracks = Array(raw.tracks.prefix(maxStoredTracks))
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(raw) {
            defaults.set(data, forKey: key)
        }
        snapshot = buildSnapshot(from: raw)
    }

    private func computeNextStreak(lastDate: String, currentStreak: Int, today: String) -> Int {
        if lastDate == today { return max(currentStreak, 1) }
        guard !lastDate.isEmpty,
              let prev = Self.dateFormatter.date(from: lastDate),
              let cur = Self.dateFormatter.date(from: today) else {
            return 1
        }
        let days = Int(round(cur.timeIntervalSince(prev) / 86_400))
        if days == 1 { return max(currentStreak, 1) + 1 }
        if days == 0 { return max(currentStreak, 1) }
        return 1
    }

    private func buildSnapshot(from r: RawStats) -> ListeningStatsSnapshot {
        let topTracks = r.tracks.sorted {
            if $0.playCount != $1.playCount { return $0.playCount > $1.playCount }
            return $0.listeningMs > $1.listeningMs
        }.prefix(15)

        var agg: [String: (Int, Int64)] = [:]
        for t in r.tracks {
            let cur = agg[t.artist] ?? (0, 0)
            agg[t.artist] = (cur.0 + t.playCount, cur.1 + t.listeningMs)
        }
        let topArtists = agg.map { ArtistListeningStat(artist: $0.key, playCount: $0.value.0, listeningMs: $0.value.1) }
            .sorted {
                if $0.listeningMs != $1.listeningMs { return $0.listeningMs > $1.listeningMs }
                return $0.playCount > $1.playCount
            }
            .prefix(8)

        return ListeningStatsSnapshot(
            totalListeningMs: r.totalListeningMs,
            totalPlays: r.totalPlays,
            streakDays: r.streakDays,
            lastSessionDate: r.lastSessionDate,
            topTracks: Array(topTracks),
            topArtists: Array(topArtists),
            uniqueTracksCount: r.tracks.count
        )
    }
}