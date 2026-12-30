import SwiftUI

struct PlayerScreenView: View {
    @Environment(\.dotDeckColors) private var colors
    @ObservedObject var viewModel: DotDeckViewModel

    @State private var isSeeking = false
    @State private var seekFraction: Double = 0

    private var track: Track? { viewModel.playback.currentTrack }
    private var durationMs: Int64 { max(1, viewModel.playback.durationMs) }
    private var displayedFraction: Double {
        isSeeking ? seekFraction : min(max(Double(viewModel.playback.positionMs) / Double(durationMs), 0), 1)
    }
    private var displayedMs: Int64 {
        isSeeking ? Int64(seekFraction * Double(durationMs)) : viewModel.playback.positionMs
    }
    private var isCoverColorEnabled: Bool { viewModel.appearance.colorMode == .autoCover }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                HStack {
                    HStack(spacing: 8) {
                        Circle().fill(viewModel.playback.isPlaying ? colors.accent : colors.textSecondary).frame(width: 8, height: 8)
                        Text(viewModel.playback.isPlaying ? "PLAYING" : "STANDBY")
                            .font(DotDeckTypography.labelSmall)
                            .foregroundColor(viewModel.playback.isPlaying ? colors.accent : colors.textSecondary)
                    }
                    Spacer()
                    HStack(spacing: 6) {
                        Button { viewModel.cycleVisualizerPreset() } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "circle.dotted").font(.system(size: 12)).foregroundColor(colors.accent)
                                Text(viewModel.appearance.visualizerPreset.shortLabel.uppercased())
                                    .font(DotDeckTypography.labelSmall).foregroundColor(colors.textPrimary)
                            }
                            .padding(.horizontal, 9).padding(.vertical, 7)
                            .background(colors.surface).clipShape(RoundedRectangle(cornerRadius: 10))
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(colors.borderSubtle, lineWidth: 1))
                        }.buttonStyle(.plain)

                        Button { viewModel.toggleCoverDynamicColor() } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "sparkles").font(.system(size: 12))
                                    .foregroundColor(isCoverColorEnabled ? colors.accent : colors.iconInactive)
                                Text(isCoverColorEnabled ? "ОБЛОЖКА" : "ФОН")
                                    .font(DotDeckTypography.labelSmall)
                                    .foregroundColor(isCoverColorEnabled ? colors.accent : colors.textSecondary)
                            }
                            .padding(.horizontal, 9).padding(.vertical, 7)
                            .background(isCoverColorEnabled ? colors.accentMuted : colors.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(isCoverColorEnabled ? colors.accent : colors.borderSubtle, lineWidth: 1))
                        }.buttonStyle(.plain)
                    }
                }

                let scale = viewModel.playback.isPlaying ? (1.0 + viewModel.playback.audioEnergy * 0.03) : 0.96
                ZStack(alignment: .topTrailing) {
                    TrackArtworkImage(url: track?.artworkURL, version: track?.artworkVersion ?? 0)
                        .aspectRatio(1, contentMode: .fit)
                        .frame(maxWidth: 320)
                        .clipShape(RoundedRectangle(cornerRadius: 22))
                        .overlay(RoundedRectangle(cornerRadius: 22).stroke(colors.accent.opacity(viewModel.playback.isPlaying ? 0.58 : 0.22), lineWidth: 1.5))

                    Text(formatBadge)
                        .font(DotDeckTypography.labelSmall).foregroundColor(colors.accent)
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background(colors.background.opacity(0.78))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(colors.borderSubtle, lineWidth: 1))
                        .padding(12)
                }
                .scaleEffect(scale)
                .animation(.easeOut(duration: 0.14), value: scale)
                .padding(.horizontal, 8)

                HStack(spacing: 6) {
                    let barCount = 19
                    ForEach(0..<barCount, id: \.self) { i in
                        let centerWeight = 1.0 - abs(Double(i) - Double(barCount) / 2.0) / (Double(barCount) / 2.0)
                        let wave: Double = viewModel.playback.isPlaying
                            ? min(max(0.25 + viewModel.playback.audioEnergy * centerWeight * (sin(Double(i) * 0.9 + Double(viewModel.playback.positionMs) * 0.015) * 0.5 + 0.5), 0.2), 1.0)
                            : 0.16
                        Capsule()
                            .fill(viewModel.playback.isPlaying ? colors.accent.opacity(0.35 + 0.65 * wave) : colors.borderSubtle)
                            .frame(width: 4, height: CGFloat(4 + 12 * wave))
                    }
                }
                .frame(height: 18)

                if let current = track {
                    HStack {
                        Button { viewModel.playlistTrackDialogTarget = current } label: {
                            Image(systemName: "text.badge.plus").font(.system(size: 19)).foregroundColor(colors.iconInactive).frame(width: 44, height: 44)
                        }
                        VStack(spacing: 4) {
                            Text(current.title).font(DotDeckTypography.headlineMedium).foregroundColor(colors.textPrimary).multilineTextAlignment(.center).lineLimit(2)
                            Text("\(current.artist) · \(current.album)").font(DotDeckTypography.bodyMedium).foregroundColor(colors.textSecondary).lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        Button { viewModel.toggleFavorite(current) } label: {
                            Image(systemName: viewModel.isCurrentFavorite ? "heart.fill" : "heart")
                                .font(.system(size: 20))
                                .foregroundColor(viewModel.isCurrentFavorite ? colors.accent : colors.iconInactive)
                                .frame(width: 44, height: 44)
                        }
                    }

                    HStack(spacing: 8) {
                        quickActionButton(icon: "photo", title: "Обложка", highlight: true) { viewModel.openCoverPicker(current) }
                        quickActionButton(icon: "waveform.path.ecg", title: viewModel.playback.sleepTimerRemainingSec > 0 ? "EQ·СОН" : "EQ", highlight: viewModel.eqState.enabled || viewModel.playback.sleepTimerRemainingSec > 0) {
                            viewModel.isEqualizerSheetOpen = true
                        }
                        quickActionButton(icon: "list.bullet", title: "\(viewModel.playback.queue.count)", highlight: false) { viewModel.isQueueSheetOpen = true }
                    }
                } else {
                    VStack(spacing: 8) {
                        Text("Трек не выбран").font(DotDeckTypography.headlineMedium).foregroundColor(colors.textPrimary)
                        Text("Выберите композицию в медиатеке, чтобы запустить воспроизведение").font(DotDeckTypography.bodyMedium).foregroundColor(colors.textSecondary).multilineTextAlignment(.center)
                        Button("Открыть медиатеку") { viewModel.selectedTab = .library }
                            .font(DotDeckTypography.labelLarge).foregroundColor(colors.accent)
                            .padding(.horizontal, 16).padding(.vertical, 10)
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(colors.accent, lineWidth: 1))
                            .padding(.top, 6)
                    }
                }

                VStack(spacing: 4) {
                    Slider(
                        value: Binding(get: { displayedFraction }, set: { newVal in isSeeking = true; seekFraction = newVal }),
                        in: 0...1,
                        onEditingChanged: { editing in
                            if !editing && isSeeking {
                                isSeeking = false
                                if track != nil { viewModel.seekTo(ms: Int64(seekFraction * Double(durationMs))) }
                            }
                        }
                    )
                    .tint(colors.accent)
                    .disabled(track == nil)

                    HStack {
                        Text(formatDurationMs(displayedMs)).foregroundColor(colors.accent)
                        Spacer()
                        Text(track != nil ? formatDurationMs(viewModel.playback.durationMs) : "00:00").foregroundColor(colors.textSecondary)
                    }
                    .font(DotDeckTypography.labelSmall)
                }

                HStack {
                    Button { viewModel.toggleShuffle() } label: {
                        Image(systemName: "shuffle").font(.system(size: 19))
                            .foregroundColor(viewModel.playback.shuffleEnabled ? colors.accent : colors.iconInactive)
                            .frame(width: 44, height: 44)
                    }
                    Spacer()
                    Button { viewModel.skipPrevious() } label: {
                        Image(systemName: "backward.end.fill").font(.system(size: 22)).foregroundColor(colors.textPrimary)
                            .frame(width: 56, height: 56).overlay(Circle().stroke(colors.borderSubtle, lineWidth: 1))
                    }
                    Spacer()
                    Button { viewModel.togglePlayPause() } label: {
                        Image(systemName: viewModel.playback.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 30, weight: .bold)).foregroundColor(colors.onAccent)
                            .frame(width: 76, height: 76).background(colors.accent).clipShape(Circle())
                    }
                    .disabled(track == nil && viewModel.playback.queue.isEmpty)
                    Spacer()
                    Button { viewModel.skipNext() } label: {
                        Image(systemName: "forward.end.fill").font(.system(size: 22)).foregroundColor(colors.textPrimary)
                            .frame(width: 56, height: 56).overlay(Circle().stroke(colors.borderSubtle, lineWidth: 1))
                    }
                    Spacer()
                    Button { viewModel.cycleRepeatMode() } label: {
                        Image(systemName: viewModel.playback.repeatMode == .one ? "repeat.1" : "repeat").font(.system(size: 19))
                            .foregroundColor(viewModel.playback.repeatMode != .off ? colors.accent : colors.iconInactive)
                            .frame(width: 44, height: 44)
                    }
                }
                .padding(.top, 4)
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 110)
        }
    }

    private var formatBadge: String {
        guard let t = track else { return "IDLE" }
        if t.isBuiltInSample { return "WAV // DEMO" }
        if t.mimeType.localizedCaseInsensitiveContains("flac") { return "FLAC" }
        if t.mimeType.localizedCaseInsensitiveContains("mp4") { return "M4A" }
        return "MP3 // ID3"
    }

    private func quickActionButton(icon: String, title: String, highlight: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: icon).font(.system(size: 13)).foregroundColor(highlight ? colors.accent : colors.iconPrimary)
                Text(title).font(DotDeckTypography.labelLarge).foregroundColor(colors.textPrimary)
            }
            .padding(.horizontal, 12).frame(height: 40)
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(highlight ? colors.accent.opacity(0.55) : colors.borderSubtle, lineWidth: 1))
        }.buttonStyle(.plain)
    }
}