import SwiftUI

struct BatchCoverConfirmDialog: View {
    @Environment(\.dotDeckColors) private var colors

    let proposal: PendingCoverProposal
    let processed: Int
    let total: Int
    let onConfirmApply: () -> Void
    let onSkip: () -> Void
    let onStopAll: () -> Void

    var body: some View {
        ZStack {
            colors.background.opacity(0.75).ignoresSafeArea()
                .onTapGesture(perform: onSkip)

            VStack(spacing: 12) {
                HStack {
                    Text("ПОСТАВИТЬ ОБЛОЖКУ?")
                        .font(DotDeckTypography.titleLarge)
                        .foregroundColor(colors.textPrimary)
                    Spacer()
                    Text("\(processed + 1)/\(total)")
                        .font(DotDeckTypography.labelSmall)
                        .foregroundColor(colors.accent)
                }

                Text("\(proposal.track.title) — \(proposal.track.artist)")
                    .font(DotDeckTypography.bodyMedium)
                    .foregroundColor(colors.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)

                AsyncImage(url: URL(string: proposal.cover.highResUrl)) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        colors.background
                    }
                }
                .frame(width: 220, height: 220)
                .clipShape(RoundedRectangle(cornerRadius: 16))

                VStack(spacing: 2) {
                    Text("Найдено: \(proposal.cover.trackName)")
                        .font(DotDeckTypography.titleMedium)
                        .foregroundColor(colors.textPrimary)
                        .lineLimit(1)
                    Text(proposal.cover.collectionName.isEmpty
                         ? proposal.cover.artistName
                         : "\(proposal.cover.artistName) · \(proposal.cover.collectionName)")
                        .font(DotDeckTypography.bodyMedium)
                        .foregroundColor(colors.textSecondary)
                        .lineLimit(1)
                }

                HStack(spacing: 10) {
                    Button("Пропустить", action: onSkip)
                        .font(DotDeckTypography.labelLarge)
                        .foregroundColor(colors.textPrimary)
                        .frame(maxWidth: .infinity).frame(height: 46)
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(colors.borderSubtle, lineWidth: 1))

                    Button("Поставить", action: onConfirmApply)
                        .font(DotDeckTypography.labelLarge)
                        .foregroundColor(colors.onAccent)
                        .frame(maxWidth: .infinity).frame(height: 46)
                        .background(colors.accent)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }

                Button("Остановить поиск", action: onStopAll)
                    .font(DotDeckTypography.labelMedium)
                    .foregroundColor(colors.textSecondary)
                    .padding(.top, 2)
            }
            .padding(18)
            .background(colors.surfaceElevated)
            .clipShape(RoundedRectangle(cornerRadius: 22))
            .overlay(RoundedRectangle(cornerRadius: 22).stroke(colors.accent.opacity(0.55), lineWidth: 1))
            .padding(.horizontal, 20)
        }
    }
}