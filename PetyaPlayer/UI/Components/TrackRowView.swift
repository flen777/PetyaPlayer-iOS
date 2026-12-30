import SwiftUI

struct TrackRowView: View {
    @Environment(\.dotDeckColors) private var colors

    let index: Int
    let track: Track
    let isCurrent: Bool
    let isPlaying: Bool
    let isFavorite: Bool
    let isInsidePlaylist: Bool
    let onClick: () -> Void
    let onPlayNext: () -> Void
    let onAddToQueue: () -> Void
    let onFindCover: () -> Void
    let onToggleFavorite: () -> Void
    let onAddToPlaylist: () -> Void
    let onRemoveFromPlaylist: (() -> Void)?
    let onDeleteTrack: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                TrackArtworkImage(url: track.artworkURL, version: track.artworkVersion)
                    .frame(width: 50, height: 50)
                    .clipShape(RoundedRectangle(cornerRadius: 10))

                if isCurrent {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(colors.background.opacity(0.55))
                        .frame(width: 50, height: 50)
                    Image(systemName: isPlaying ? "waveform" : "opticaldisc")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundColor(colors.iconPrimary)
                }
            }

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(String(format: "%02d", index + 1))
                        .font(DotDeckTypography.labelSmall)
                        .foregroundColor(isCurrent ? colors.accent : colors.textSecondary)
                    Text(track.title)
                        .font(DotDeckTypography.titleMedium)
                        .foregroundColor(isCurrent ? colors.accent : colors.textPrimary)
                        .lineLimit(1)
                }
                HStack(spacing: 8) {
                    Text(track.artist)
                        .font(DotDeckTypography.bodyMedium)
                        .foregroundColor(colors.textSecondary)
                        .lineLimit(1)
                    if track.isBuiltInSample {
                        Text("DEMO")
                            .font(DotDeckTypography.labelSmall)
                            .foregroundColor(colors.accent)
                    } else if track.durationMs > 0 {
                        Text(formatDurationMs(track.durationMs))
                            .font(DotDeckTypography.labelSmall)
                            .foregroundColor(colors.textSecondary)
                    }
                    if isFavorite {
                        Image(systemName: "heart.fill")
                            .font(.system(size: 10))
                            .foregroundColor(colors.accent)
                    }
                }
            }

            Spacer(minLength: 4)

            Button(action: onPlayNext) {
                Image(systemName: "text.line.first.and.arrowtriangle.forward")
                    .font(.system(size: 17))
                    .foregroundColor(colors.iconPrimary)
                    .frame(width: 36, height: 44)
            }
            .buttonStyle(.plain)

            Menu {
                Button(action: onPlayNext) {
                    Label("Играть далее", systemImage: "text.line.first.and.arrowtriangle.forward")
                }
                Button(action: onAddToQueue) {
                    Label("В конец очереди", systemImage: "text.badge.plus")
                }
                Button(action: onToggleFavorite) {
                    Label(isFavorite ? "Убрать из избранного" : "В избранное", systemImage: isFavorite ? "heart.fill" : "heart")
                }
                Button(action: onAddToPlaylist) {
                    Label("В плейлист…", systemImage: "music.note.list")
                }
                if isInsidePlaylist, let remove = onRemoveFromPlaylist {
                    Button(action: remove) {
                        Label("Убрать из плейлиста", systemImage: "text.badge.minus")
                    }
                }
                Button(action: onFindCover) {
                    Label("Найти обложку", systemImage: "photo")
                }
                Divider()
                Button(role: .destructive, action: onDeleteTrack) {
                    Label("Удалить трек", systemImage: "trash")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .rotationEffect(.degrees(90))
                    .font(.system(size: 16))
                    .foregroundColor(colors.iconInactive)
                    .frame(width: 32, height: 44)
            }
        }
        .padding(.leading, 10)
        .padding(.trailing, 4)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(isCurrent ? colors.accentMuted.opacity(0.28) : colors.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(isCurrent ? colors.accent.opacity(0.72) : colors.borderSubtle, lineWidth: 1)
        )
        .contentShape(Rectangle())
        .onTapGesture(perform: onClick)
    }
}