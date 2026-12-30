import SwiftUI

struct QueueBottomSheetView: View {
    @Environment(\.dotDeckColors) private var colors

    let queue: [QueueItem]
    let currentIndex: Int
    let onDismiss: () -> Void
    let onMove: (IndexSet, Int) -> Void
    let onRemoveAt: (Int) -> Void
    let onSkipTo: (Int) -> Void
    let onClearQueue: () -> Void

    var body: some View {
        NavigationView {
            ZStack {
                colors.surfaceElevated.ignoresSafeArea()

                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("ОЧЕРЕДЬ // \(String(format: "%02d", queue.count))")
                                .font(DotDeckTypography.titleLarge)
                                .foregroundColor(colors.textPrimary)
                            Text("Тяните за ручку ≡ для сортировки")
                                .font(DotDeckTypography.bodyMedium)
                                .foregroundColor(colors.textSecondary)
                        }
                        Spacer()
                        if !queue.isEmpty {
                            Button(action: onClearQueue) {
                                Label("Очистить", systemImage: "trash")
                                    .font(DotDeckTypography.labelLarge)
                                    .foregroundColor(colors.accent)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 12)

                    if queue.isEmpty {
                        Spacer()
                        Text("Очередь пуста — добавьте треки кнопкой «Играть далее»")
                            .font(DotDeckTypography.bodyMedium)
                            .foregroundColor(colors.textSecondary)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                            .padding(.horizontal, 24)
                        Spacer()
                    } else {
                        List {
                            ForEach(Array(queue.enumerated()), id: \.element.queueId) { idx, item in
                                let isCurrent = idx == currentIndex
                                HStack(spacing: 10) {
                                    if isCurrent {
                                        Image(systemName: "waveform")
                                            .font(.system(size: 14, weight: .bold))
                                            .foregroundColor(colors.accent)
                                    } else {
                                        Text(String(format: "%02d", idx + 1))
                                            .font(DotDeckTypography.labelSmall)
                                            .foregroundColor(colors.textSecondary)
                                    }

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(item.track.title)
                                            .font(DotDeckTypography.titleMedium)
                                            .foregroundColor(isCurrent ? colors.accent : colors.textPrimary)
                                            .lineLimit(1)
                                        Text(item.track.artist)
                                            .font(DotDeckTypography.bodyMedium)
                                            .foregroundColor(colors.textSecondary)
                                            .lineLimit(1)
                                    }
                                    Spacer()
                                    Button {
                                        onRemoveAt(idx)
                                    } label: {
                                        Image(systemName: "xmark")
                                            .font(.system(size: 13, weight: .semibold))
                                            .foregroundColor(colors.iconInactive)
                                            .frame(width: 28, height: 28)
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(.vertical, 6)
                                .listRowBackground(
                                    RoundedRectangle(cornerRadius: 12)
                                        .fill(isCurrent ? colors.accentMuted.opacity(0.32) : colors.surface)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 12)
                                                .stroke(isCurrent ? colors.accent : colors.borderSubtle, lineWidth: 1)
                                        )
                                        .padding(.vertical, 3)
                                )
                                .listRowSeparator(.hidden)
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    onSkipTo(idx)
                                }
                            }
                            .onMove(perform: onMove)
                        }
                        .listStyle(.plain)
                        .environment(\.editMode, .constant(.active))
                        .scrollContentBackground(.hidden)
                    }
                }
            }
            .navigationBarHidden(true)
        }
    }
}