import Combine
import Foundation

@MainActor
public final class PlaylistRepository: ObservableObject {
    @Published public private(set) var playlists: [Playlist] = []

    private let defaults = UserDefaults.standard
    private let key = "petyaplayer_playlists_json"

    public init() {
        self.playlists = loadFromDisk()
    }

    @discardableResult
    public func createPlaylist(name: String, initialTrackId: Int64? = nil) -> Playlist? {
        let clean = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(40))
        guard !clean.isEmpty else { return nil }
        let created = Playlist(
            id: UUID().uuidString,
            name: clean,
            trackIds: initialTrackId.map { [$0] } ?? [],
            isBuiltInFavorites: false
        )
        mutate { $0 + [created] }
        return created
    }

    public func renamePlaylist(playlistId: String, newName: String) {
        let clean = String(newName.trimmingCharacters(in: .whitespacesAndNewlines).prefix(40))
        guard !clean.isEmpty, playlistId != Playlist.favoritesId else { return }
        mutate { list in
            list.map { $0.id == playlistId ? Playlist(id: $0.id, name: clean, trackIds: $0.trackIds, isBuiltInFavorites: $0.isBuiltInFavorites, createdAtMs: $0.createdAtMs) : $0 }
        }
    }

    public func deletePlaylist(playlistId: String) {
        guard playlistId != Playlist.favoritesId else { return }
        mutate { list in list.filter { $0.id != playlistId } }
    }

    @discardableResult
    public func toggleTrackInPlaylist(playlistId: String, trackId: Int64) -> Bool {
        var added = false
        mutate { list in
            list.map { playlist in
                guard playlist.id == playlistId else { return playlist }
                var next = playlist
                if let idx = next.trackIds.firstIndex(of: trackId) {
                    next.trackIds.remove(at: idx)
                    added = false
                } else {
                    next.trackIds.append(trackId)
                    added = true
                }
                return next
            }
        }
        return added
    }

    public func removeTrackFromPlaylist(playlistId: String, trackId: Int64) {
        mutate { list in
            list.map { playlist in
                guard playlist.id == playlistId else { return playlist }
                var next = playlist
                next.trackIds.removeAll { $0 == trackId }
                return next
            }
        }
    }

    public func removeTrackFromAllPlaylists(trackId: Int64) {
        mutate { list in
            list.map { playlist in
                guard playlist.trackIds.contains(trackId) else { return playlist }
                var next = playlist
                next.trackIds.removeAll { $0 == trackId }
                return next
            }
        }
    }

    @discardableResult
    public func toggleFavorite(trackId: Int64) -> Bool {
        toggleTrackInPlaylist(playlistId: Playlist.favoritesId, trackId: trackId)
    }

    private func mutate(_ transform: ([Playlist]) -> [Playlist]) {
        let updated = ensureFavoritesFirst(transform(playlists))
        playlists = updated
        if let data = try? JSONEncoder().encode(updated) {
            defaults.set(data, forKey: key)
        }
    }

    private func loadFromDisk() -> [Playlist] {
        guard let data = defaults.data(forKey: key),
              let decoded = try? JSONDecoder().decode([Playlist].self, from: data) else {
            return ensureFavoritesFirst([])
        }
        return ensureFavoritesFirst(decoded)
    }

    private func ensureFavoritesFirst(_ list: [Playlist]) -> [Playlist] {
        var fav = list.first { $0.id == Playlist.favoritesId }
            ?? Playlist(id: Playlist.favoritesId, name: "Избранное", isBuiltInFavorites: true, createdAtMs: 0)
        fav.name = "Избранное"
        fav.isBuiltInFavorites = true
        let others = list.filter { $0.id != Playlist.favoritesId }
        return [fav] + others
    }
}