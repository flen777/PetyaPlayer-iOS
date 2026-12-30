import SwiftUI

struct LibraryScreenView: View {
    @Environment(\.dotDeckColors) private var colors
    @ObservedObject var viewModel: DotDeckViewModel

    @State private var pendingDeletePlaylist: Playlist?

    private var selectedPlaylist: Playlist? {
        viewModel.playlists.first { $0.id == viewModel.selectedPlaylistId }
    }

    private var favoriteIds: Set<Int64> {
        Set(viewModel.playlists.first(where: { $0.isBuiltInFavorites })?.trackIds ?? [])
    }

    private var trackIdSet: Set<Int64> {
        Set(viewModel.tracks.map(\.id))
    }

    private var playlistTracks: [Track] {
        guard let pl = selectedPlaylist else { return viewModel.tracks }
        let ids = Set(pl.trackIds)
        return viewModel.tracks.filter { ids.contains($0.id) }
    }

    private var filteredTracks: [Track] {
        let q = viewModel.libraryFilter.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let searched = q.isEmpty ? playlistTracks : playlistTracks.filter {
            $0.title.lowercased().contains(q) ||
            $0.artist.lowercased().contains(q) ||
            $0.album.lowercased().contains(q)
        }
        return sortTracks(searched, sortMode: viewModel.sortMode)
    }

    private var showLetterGroups: Bool {
        viewModel.groupByLetter && viewModel.sortMode != .dateAdded
    }

    private var groupedByLetter: [(letter: String, items: [(index: Int, track: Track)])] {
        guard showLetterGroups else { return [] }
        var order: [String] = []
        var map: [String: [(Int, Track)]] = [:]
        for (idx, track) in filteredTracks.enumerated() {
            let letter = trackGroupLetter(track, sortMode: viewModel.sortMode)
            if map[letter] == nil { order.append(letter); map[letter] = [] }
            map[letter]?.append((idx, track))
        }
        return order.map { ($0, map[$0] ?? []) }
    }

    private var showingOnlyDemo: Bool {
        !viewModel.tracks.isEmpty && viewModel.tracks.allSatisfy(\.isBuiltInSample)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Circle().fill(colors.accent).frame(width: 10, height: 10)
                VStack(alignment: .leading, spacing: 1) {
                    Text("PetyaPlayer")
                        .font(DotDeckTypography.dot(20))
                        .foregroundColor(colors.textPrimary)
                        .lineLimit(1)
                    let subtitle = selectedPlaylist.map {
                        "\(String(format: "%02d", filteredTracks.count)) ТРЕКОВ // \($0.name.uppercased())"
                    } ?? "\(String(format: "%02d", filteredTracks.count)) ТРЕКОВ // МЕДИАТЕКА"
                    Text(subtitle)
                        .font(DotDeckTypography.labelSmall)
                        .foregroundColor(colors.textSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)

                HStack(spacing: 2) {
                    headerIcon("folder.badge.plus", tint: colors.iconInactive) { viewModel.isFileImporterPresented = true }
                    headerIcon("chart.bar", tint: colors.iconInactive) { viewModel.isStatsSheetOpen = true }
                    headerIcon("photo", tint: viewModel.batchCover.isRunning ? colors.accent : colors.iconInactive) { viewModel.startBatchCoverSearch() }
                        .disabled(viewModel.batchCover.isRunning)
                    headerIcon("arrow.clockwise", tint: colors.iconInactive) { viewModel.refreshLibrary() }
                    headerIcon("list.bullet", tint: colors.iconPrimary) { viewModel.isQueueSheetOpen = true }
                }
            }
            .padding(.top, 10)
            .padding(.bottom, 12)

            HStack(spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundColor(colors.iconInactive)
                    TextField("Поиск по трекам...", text: $viewModel.libraryFilter)
                        .font(DotDeckTypography.bodyLarge)
                        .foregroundColor(colors.textPrimary)
                    if !viewModel.libraryFilter.isEmpty {
                        Button { viewModel.libraryFilter = "" } label: {
                            Image(systemName: "xmark.circle.fill").foregroundColor(colors.iconInactive)
                        }
                    }
                }
                .padding(.horizontal, 12)
                .frame(height: 48)
                .background(colors.surface)
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(colors.borderSubtle, lineWidth: 1))

                let sortActive = viewModel.sortMode != .dateAdded
                Menu {
                    ForEach(TrackSortMode.allCases) { mode in
                        Button { viewModel.setTrackSortMode(mode) } label: {
                            HStack {
                                Text(mode.label)
                                if mode == viewModel.sortMode { Image(systemName: "checkmark") }
                            }
                        }
                    }
                    Divider()
                    Button { viewModel.setGroupByLetter(!viewModel.groupByLetter) } label: {
                        HStack {
                            Text("Разделять по буквам")
                            if viewModel.groupByLetter { Image(systemName: "checkmark") }
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "textformat.abc")
                            .font(.system(size: 14))
                            .foregroundColor(sortActive ? colors.accent : colors.iconInactive)
                        Text(viewModel.sortMode.shortLabel)
                            .font(DotDeckTypography.labelSmall)
                            .foregroundColor(sortActive ? colors.accent : colors.textSecondary)
                    }
                    .padding(.horizontal, 10)
                    .frame(height: 48)
                    .background(sortActive ? colors.accentMuted : colors.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(sortActive ? colors.accent : colors.borderSubtle, lineWidth: 1))
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    playlistChip(label: "Все (\(viewModel.tracks.count))", selected: viewModel.selectedPlaylistId == Playlist.allTracksFilter, icon: nil) {
                        viewModel.selectedPlaylistId = Playlist.allTracksFilter
                    }
                    ForEach(viewModel.playlists) { playlist in
                        let count = playlist.trackIds.filter { trackIdSet.contains($0) }.count
                        playlistChip(label: "\(playlist.name) (\(count))", selected: viewModel.selectedPlaylistId == playlist.id, icon: playlist.isBuiltInFavorites ? "heart.fill" : nil) {
                            viewModel.selectedPlaylistId = playlist.id
                        }
                    }
                    Button { viewModel.isCreatePlaylistDialogOpen = true } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "plus").font(.system(size: 12, weight: .bold))
                            Text("Плейлист").font(DotDeckTypography.labelMedium)
                        }
                        .foregroundColor(colors.accent)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(colors.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(colors.accent.opacity(0.55), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.vertical, 10)
            }

            if let playlist = selectedPlaylist {
                HStack(spacing: 8) {
                    Button { viewModel.playPlaylist(filteredTracks, shuffle: false) } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "play.fill")
                            Text("Играть").font(DotDeckTypography.labelLarge)
                        }
                        .foregroundColor(colors.onAccent)
                        .padding(.horizontal, 14)
                        .frame(height: 40)
                        .background(colors.accent)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                    .disabled(filteredTracks.isEmpty)

                    Button { viewModel.playPlaylist(filteredTracks, shuffle: true) } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "shuffle").foregroundColor(colors.iconPrimary)
                            Text("Микс").font(DotDeckTypography.labelLarge).foregroundColor(colors.textPrimary)
                        }
                        .padding(.horizontal, 14)
                        .frame(height: 40)
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(colors.borderSubtle, lineWidth: 1))
                    }
                    .disabled(filteredTracks.isEmpty)

                    Spacer()

                    if !playlist.isBuiltInFavorites {
                        Button { viewModel.renamePlaylistTarget = playlist } label: {
                            Image(systemName: "pencil").foregroundColor(colors.iconInactive).frame(width: 36, height: 36)
                        }
                        Button { pendingDeletePlaylist = playlist } label: {
                            Image(systemName: "trash").foregroundColor(colors.accent).frame(width: 36, height: 36)
                        }
                    }
                }
                .padding(.bottom, 8)
            }

            if viewModel.batchCover.isRunning {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("ПОИСК ОБЛОЖЕК // \(viewModel.batchCover.processed)/\(viewModel.batchCover.total)")
                                .font(DotDeckTypography.labelLarge)
                                .foregroundColor(colors.accent)
                            Text("\(viewModel.batchCover.currentTitle) (найдено: \(viewModel.batchCover.updated))")
                                .font(DotDeckTypography.bodyMedium)
                                .foregroundColor(colors.textSecondary)
                                .lineLimit(1)
                        }
                        Spacer()
                        Button("Стоп") { viewModel.cancelBatchCoverSearch() }
                            .font(DotDeckTypography.labelLarge)
                            .foregroundColor(colors.accent)
                    }
                    let frac = viewModel.batchCover.total > 0 ? Double(viewModel.batchCover.processed) / Double(viewModel.batchCover.total) : 0
                    ProgressView(value: min(max(frac, 0), 1)).tint(colors.accent)
                }
                .padding(12)
                .background(colors.surfaceElevated)
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(colors.accent.opacity(0.5), lineWidth: 1))
                .padding(.bottom, 10)
            }

            if !viewModel.hasAudioPermission && selectedPlaylist == nil {
                HStack(spacing: 12) {
                    Image(systemName: "folder").font(.system(size: 24)).foregroundColor(colors.accent)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Подключите музыку с iPhone").font(DotDeckTypography.titleMedium).foregroundColor(colors.textPrimary)
                        Text("Импортируйте MP3/FLAC из «Файлов» или разрешите доступ к медиатеке.").font(DotDeckTypography.bodyMedium).foregroundColor(colors.textSecondary)
                        HStack(spacing: 8) {
                            Button("Файлы") { viewModel.isFileImporterPresented = true }
                                .font(DotDeckTypography.labelLarge)
                                .foregroundColor(colors.onAccent)
                                .padding(.horizontal, 12).padding(.vertical, 7)
                                .background(colors.accent).clipShape(RoundedRectangle(cornerRadius: 10))
                            Button("Медиатека") { viewModel.requestAudioPermission() }
                                .font(DotDeckTypography.labelLarge)
                                .foregroundColor(colors.textPrimary)
                                .padding(.horizontal, 12).padding(.vertical, 7)
                                .overlay(RoundedRectangle(cornerRadius: 10).stroke(colors.borderSubtle, lineWidth: 1))
                        }
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(colors.surfaceElevated)
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(colors.accent.opacity(0.45), lineWidth: 1))
                .padding(.bottom, 10)
            } else if showingOnlyDemo && selectedPlaylist == nil {
                Text("В папке пока нет MP3 — добавлены 3 встроенных синтез-семпла для проверки звука, очереди и Dot Matrix. Нажмите иконку папки сверху для импорта треков.")
                    .font(DotDeckTypography.bodyMedium)
                    .foregroundColor(colors.textSecondary)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(colors.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(colors.borderSubtle, lineWidth: 1))
                    .padding(.bottom, 10)
            }

            if viewModel.isScanning && viewModel.tracks.isEmpty {
                Spacer(); ProgressView().tint(colors.accent); Spacer()
            } else if filteredTracks.isEmpty {
                Spacer()
                VStack(spacing: 10) {
                    Image(systemName: selectedPlaylist?.isBuiltInFavorites == true ? "heart" : "music.note.list")
                        .font(.system(size: 36)).foregroundColor(colors.iconInactive)
                    Text(selectedPlaylist != nil && playlistTracks.isEmpty ? "Плейлист «\(selectedPlaylist!.name)» пуст" : "Ничего не найдено")
                        .font(DotDeckTypography.titleMedium).foregroundColor(colors.textPrimary)
                    Text(selectedPlaylist != nil && playlistTracks.isEmpty ? "Нажмите ⋮ у любого трека или ♥ в плеере, чтобы добавить сюда музыку." : "Попробуйте изменить поисковый запрос.")
                        .font(DotDeckTypography.bodyMedium).foregroundColor(colors.textSecondary).multilineTextAlignment(.center)
                    if selectedPlaylist != nil && playlistTracks.isEmpty {
                        Button("Показать все треки") { viewModel.selectedPlaylistId = Playlist.allTracksFilter }
                            .font(DotDeckTypography.labelLarge).foregroundColor(colors.accent)
                            .padding(.horizontal, 14).padding(.vertical, 8)
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(colors.accent, lineWidth: 1))
                    }
                }
                .padding(.horizontal, 24)
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        if showLetterGroups {
                            ForEach(groupedByLetter, id: \.letter) { group in
                                HStack(spacing: 10) {
                                    Text(group.letter)
                                        .font(DotDeckTypography.labelLarge).foregroundColor(colors.accent)
                                        .padding(.horizontal, 10).padding(.vertical, 3)
                                        .background(colors.accentMuted).clipShape(RoundedRectangle(cornerRadius: 8))
                                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(colors.accent.opacity(0.5), lineWidth: 1))
                                    Rectangle().fill(colors.borderSubtle).frame(height: 1)
                                    Text(String(format: "%02d", group.items.count))
                                        .font(DotDeckTypography.labelSmall).foregroundColor(colors.textSecondary)
                                }
                                .padding(.top, 6)
                                ForEach(group.items, id: \.track.id) { idx, track in
                                    trackRow(index: idx, track: track)
                                }
                            }
                        } else {
                            ForEach(Array(filteredTracks.enumerated()), id: \.element.id) { idx, track in
                                trackRow(index: idx, track: track)
                            }
                        }
                    }
                    .padding(.bottom, 120)
                }
            }
        }
        .padding(.horizontal, 16)
        .alert("Удалить плейлист?", isPresented: Binding(get: { pendingDeletePlaylist != nil }, set: { if !$0 { pendingDeletePlaylist = nil } }), presenting: pendingDeletePlaylist) { target in
            Button("Отмена", role: .cancel) {}
            Button("Удалить", role: .destructive) { viewModel.deletePlaylist(target) }
        } message: { target in
            Text("Плейлист «\(target.name)» будет удалён. Сами аудиофайлы на устройстве останутся нетронутыми.")
        }
    }

    private func trackRow(index: Int, track: Track) -> some View {
        TrackRowView(
            index: index, track: track,
            isCurrent: track.id == viewModel.playback.currentTrack?.id,
            isPlaying: viewModel.playback.isPlaying && track.id == viewModel.playback.currentTrack?.id,
            isFavorite: favoriteIds.contains(track.id),
            isInsidePlaylist: selectedPlaylist != nil,
            onClick: { viewModel.playTrackAndOpenPlayer(track) },
            onPlayNext: { viewModel.playNext(track) },
            onAddToQueue: { viewModel.addToQueue(track) },
            onFindCover: { viewModel.openCoverPicker(track) },
            onToggleFavorite: { viewModel.toggleFavorite(track) },
            onAddToPlaylist: { viewModel.playlistTrackDialogTarget = track },
            onRemoveFromPlaylist: selectedPlaylist != nil ? { viewModel.removeTrackFromCurrentPlaylist(track) } : nil,
            onDeleteTrack: { viewModel.deleteConfirmTrack = track }
        )
    }

    private func headerIcon(_ name: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: name).font(.system(size: 16)).foregroundColor(tint).frame(width: 34, height: 34)
        }.buttonStyle(.plain)
    }

    private func playlistChip(label: String, selected: Bool, icon: String?, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let icon = icon {
                    Image(systemName: icon).font(.system(size: 11)).foregroundColor(selected ? colors.accent : colors.iconInactive)
                }
                Text(label).font(DotDeckTypography.labelMedium).foregroundColor(selected ? colors.accent : colors.textPrimary).lineLimit(1)
            }
            .padding(.horizontal, 12).padding(.vertical, 9)
            .background(selected ? colors.accentMuted : colors.surface)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(selected ? colors.accent : colors.borderSubtle, lineWidth: 1))
        }.buttonStyle(.plain)
    }
}