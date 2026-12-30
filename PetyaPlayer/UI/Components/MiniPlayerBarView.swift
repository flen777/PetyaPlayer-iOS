import SwiftUI

struct MiniPlayerBarView: View {
    @Environment(\.dotDeckColors) private var colors

    let track: Track
    let isPlaying: Bool
    let positionMs: Int64
    let durationMs: Int64
    let onOpenPlayer: () -> Void
    let onTogglePlayPause: () -> Void
    let onNext: () -> Void
    let onOpenQueue: () -> Void

    private var progress: Double {
        durationMs > 0 ? min(max(Double(positionMs) / Double(durationMs), 0), 1) : 0
    }

    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Rectangle().fill(colors.borderSubtle)
                    Rectangle().fill(colors.accent).frame(width: geo.size.width * progress)
                }
            }
            .frame(height: 2.5)

            HStack(spacing: 10) {
                TrackArtworkImage(url: track.artworkURL, version: track.artworkVersion)
                    .frame(width: 42, height: 42)
                    .clipShape(RoundedRectangle(cornerRadius: 8))

                VStack(alignment: .leading, spacing: 2) {
                    Text(track.title)
                        .font(DotDeckTypography.titleMedium)
                        .foregroundColor(colors.textPrimary)
                        .lineLimit(1)
                    Text("\(track.artist) · \(formatDurationMs(positionMs))")
                        .font(DotDeckTypography.labelSmall)
                        .foregroundColor(colors.accent)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                Button(action: onOpenQueue) {
                    Image(systemName: "list.bullet")
                        .font(.system(size: 16))
                        .foregroundColor(colors.iconInactive)
                        .frame(width: 36, height: 40)
                }
                .buttonStyle(.plain)

                Button(action: onTogglePlayPause) {
                    Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 20))
                        .foregroundColor(colors.iconPrimary)
                        .frame(width: 38, height: 40)
                }
                .buttonStyle(.plain)

                Button(action: onNext) {
                    Image(systemName: "forward.end.fill")
                        .font(.system(size: 17))
                        .foregroundColor(colors.iconInactive)
                        .frame(width: 36, height: 40)
                }
                .buttonStyle(.plain)
            }
            .padding(.leading, 10)
            .padding(.trailing, 6)
            .padding(.vertical, 6)
        }
        .background(colors.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(colors.accent.opacity(0.35), lineWidth: 1)
        )
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .contentShape(Rectangle())
        .onTapGesture(perform: onOpenPlayer)
    }
}