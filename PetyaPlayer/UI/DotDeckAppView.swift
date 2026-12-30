import SwiftUI
import UniformTypeIdentifiers

struct DotDeckAppView: View {
    @ObservedObject var viewModel: DotDeckViewModel

    var body: some View {
        GeometryReader { geo in
            let useRail = geo.size.width >= 600

            WallpaperBackdropView(
                settings: viewModel.appearance,
                isPlaying: viewModel.playback.isPlaying,
                audioEnergy: viewModel.playback.audioEnergy,
                beatImpulse: viewModel.playback.beatImpulse,
                beatCount: viewModel.playback.beatCount
            ) {
                ZStack {
                    if useRail {
                        HStack(spacing: 0) {
                            navigationRail
                            screenContent.frame(maxWidth: 640).frame(maxWidth: .infinity, maxHeight: .infinity)
                        }
                    } else {
                        VStack(spacing: 0) {
                            screenContent.frame(maxWidth: .infinity, maxHeight: .infinity)
                            if viewModel.selectedTab != .player, let current = viewModel.playback.currentTrack {
                                MiniPlayerBarView(
                                    track: current, isPlaying: viewModel.playback.isPlaying,
                                    positionMs: viewModel.playback.positionMs, durationMs: viewModel.playback.durationMs,
                                    onOpenPlayer: { viewModel.selectedTab = .player },
                                    onTogglePlayPause: { viewModel.togglePlayPause() },
                                    onNext: { viewModel.skipNext() },
                                    onOpenQueue: { viewModel.isQueueSheetOpen = true }
                                ).transition(.opacity)
                            }
                            bottomNavBar
                        }
                    }

                    if viewModel.coverPicker.isOpen {
                        CoverArtPickerDialog(
                            state: viewModel.coverPicker,
                            onQueryChange: { viewModel.coverPicker.query = $0 },
                            onSearch: { viewModel.searchCovers() },
                            onSelectCover: { viewModel.applyCoverArt($0) },
                            onDismiss: { viewModel.closeCoverPicker() }
                        )
                    }

                    if let proposal = viewModel.batchCover.pendingProposal {
                        BatchCoverConfirmDialog(
                            proposal: proposal, processed: viewModel.batchCover.processed, total: viewModel.batchCover.total,
                            onConfirmApply: { viewModel.confirmBatchCoverProposal() },
                            onSkip: { viewModel.skipBatchCoverProposal() },
                            onStopAll: { viewModel.cancelBatchCoverSearch() }
                        )
                    }

                    if viewModel.isCreatePlaylistDialogOpen {
                        CreatePlaylistDialog(
                            onConfirm: { viewModel.createPlaylist(name: $0) },
                            onDismiss: { viewModel.isCreatePlaylistDialogOpen = false }
                        )
                    }

                    if let renameTarget = viewModel.renamePlaylistTarget {
                        CreatePlaylistDialog(
                            titleText: "ПЕРЕИМЕНОВАТЬ", initialName: renameTarget.name, confirmLabel: "Сохранить",
                            onConfirm: { viewModel.renamePlaylist(playlistId: renameTarget.id, newName: $0) },
                            onDismiss: { viewModel.renamePlaylistTarget = nil }
                        )
                    }

                    if let targetTrack = viewModel.playlistTrackDialogTarget {
                        AddToPlaylistDialog(
                            track: targetTrack, playlists: viewModel.playlists,
                            onTogglePlaylist: { viewModel.toggleTrackInPlaylist(playlistId: $0, track: targetTrack) },
                            onCreateAndAdd: { viewModel.createPlaylist(name: $0, initialTrackId: targetTrack.id, autoSelect: false) },
                            onDismiss: { viewModel.playlistTrackDialogTarget = nil }
                        )
                    }

                    if let msg = viewModel.uiMessage {
                        VStack {
                            Spacer()
                            Text(msg.text).font(DotDeckTypography.bodyMedium).foregroundColor(viewModel.colors.textPrimary)
                                .padding(.horizontal, 16).padding(.vertical, 12)
                                .background(viewModel.colors.surfaceElevated).clipShape(RoundedRectangle(cornerRadius: 12))
                                .overlay(RoundedRectangle(cornerRadius: 12).stroke(msg.isError ? viewModel.colors.accent : viewModel.colors.borderSubtle, lineWidth: 1))
                                .padding(.horizontal, 16).padding(.bottom, useRail ? 24 : 92)
                        }.transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                }
            }
            .environment(\.dotDeckColors, viewModel.colors)
        }
        .sheet(isPresented: $viewModel.isQueueSheetOpen) {
            QueueBottomSheetView(
                queue: viewModel.playback.queue, currentIndex: viewModel.playback.currentIndex,
                onDismiss: { viewModel.isQueueSheetOpen = false },
                onMove: { viewModel.moveQueueItem(from: $0, to: $1) },
                onRemoveAt: { viewModel.removeQueueItem(at: $0) },
                onSkipTo: { viewModel.skipToQueueItem(index: $0) },
                onClearQueue: { viewModel.clearQueue() }
            ).environment(\.dotDeckColors, viewModel.colors)
        }
        .sheet(isPresented: $viewModel.isEqualizerSheetOpen) {
            EqualizerBottomSheetView(
                eqState: viewModel.eqState, fadeDurationSec: viewModel.appearance.fadeDurationSec,
                sleepTimerRemainingSec: viewModel.playback.sleepTimerRemainingSec,
                onToggleEnabled: { viewModel.setEqEnabled($0) },
                onSelectPreset: { viewModel.selectEqPreset($0) },
                onBandChange: { viewModel.setEqBand(index: $0, value: $1) },
                onBassBoostChange: { viewModel.setBassBoost($0) },
                onFadeDurationChange: { viewModel.setFadeDurationSec($0) },
                onSetSleepTimerMinutes: { viewModel.setSleepTimerMinutes($0) }
            ).environment(\.dotDeckColors, viewModel.colors)
        }
        .sheet(isPresented: $viewModel.isStatsSheetOpen) {
            StatsBottomSheetView(
                stats: viewModel.stats,
                onPlayTrackById: { viewModel.playTrackByIdFromStats($0) },
                onClearStats: { viewModel.clearStats() }
            ).environment(\.dotDeckColors, viewModel.colors)
        }
        .fileImporter(
            isPresented: $viewModel.isFileImporterPresented,
            allowedContentTypes: [.audio],
            allowsMultipleSelection: true,
            onCompletion: { viewModel.importFiles(result: $0) }
        )
        .alert("Удалить трек?", isPresented: Binding(get: { viewModel.deleteConfirmTrack != nil }, set: { if !$0 { viewModel.deleteConfirmTrack = nil } }), presenting: viewModel.deleteConfirmTrack) { _ in
            Button("Отмена", role: .cancel) {}
            Button("Удалить", role: .destructive) { viewModel.confirmDeleteTrack() }
        } message: { track in
            Text(track.isBuiltInSample
                 ? "Демо-трек «\(track.title)» будет удалён из списка и плейлистов."
                 : "Файл «\(track.title)» (\(track.artist)) будет навсегда удалён с устройства, а также убран из очереди и плейлистов.")
        }
    }

    @ViewBuilder
    private var screenContent: some View {
        switch viewModel.selectedTab {
        case .library: LibraryScreenView(viewModel: viewModel)
        case .player: PlayerScreenView(viewModel: viewModel)
        case .download: DownloaderScreenView(viewModel: viewModel)
        case .settings: SettingsScreenView(viewModel: viewModel)
        }
    }

    private var bottomNavBar: some View {
        HStack(spacing: 0) {
            ForEach(AppTab.allCases) { tab in
                let selected = viewModel.selectedTab == tab
                Button { viewModel.selectedTab = tab } label: {
                    VStack(spacing: 4) {
                        Image(systemName: selected ? tab.selectedSystemIcon : tab.systemIcon)
                            .font(.system(size: 19))
                            .foregroundColor(selected ? viewModel.colors.accent : viewModel.colors.iconInactive)
                            .padding(.horizontal, 16).padding(.vertical, 5)
                            .background(selected ? viewModel.colors.accentMuted : .clear)
                            .clipShape(Capsule())
                        Text(tab.label).font(DotDeckTypography.labelSmall)
                            .foregroundColor(selected ? viewModel.colors.accent : viewModel.colors.textSecondary)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 8)
                }.buttonStyle(.plain)
            }
        }
        .background(viewModel.colors.surfaceGlass)
    }

    private var navigationRail: some View {
        VStack(spacing: 16) {
            ForEach(AppTab.allCases) { tab in
                let selected = viewModel.selectedTab == tab
                Button { viewModel.selectedTab = tab } label: {
                    VStack(spacing: 4) {
                        Image(systemName: selected ? tab.selectedSystemIcon : tab.systemIcon)
                            .font(.system(size: 20))
                            .foregroundColor(selected ? viewModel.colors.accent : viewModel.colors.iconInactive)
                            .frame(width: 48, height: 32)
                            .background(selected ? viewModel.colors.accentMuted : .clear)
                            .clipShape(Capsule())
                        Text(tab.label).font(DotDeckTypography.labelSmall)
                            .foregroundColor(selected ? viewModel.colors.accent : viewModel.colors.textSecondary)
                    }
                }.buttonStyle(.plain)
            }
            Spacer()
        }
        .padding(.top, 20).frame(width: 78).background(viewModel.colors.surfaceGlass)
    }
}