import SwiftUI

struct CoverArtPickerDialog: View {
    @Environment(\.dotDeckColors) private var colors

    let state: CoverPickerState
    let onQueryChange: (String) -> Void
    let onSearch: () -> Void
    let onSelectCover: (CoverArtResult) -> Void
    let onDismiss: () -> Void

    @State private var pendingCover: CoverArtResult?

    private let columns = [
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8)
    ]

    var body: some View {
        ZStack {
            colors.background.opacity(0.75).ignoresSafeArea()
                .onTapGesture(perform: onDismiss)

            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("ПОИСК ОБЛОЖЕК // iTunes")
                            .font(DotDeckTypography.titleLarge)
                            .foregroundColor(colors.textPrimary)
                        Text(state.targetTrack?.title ?? "")
                            .font(DotDeckTypography.bodyMedium)
                            .foregroundColor(colors.accent)
                            .lineLimit(1)
                    }
                    Spacer()
                    Button(action: onDismiss) {
                        Image(systemName: "xmark")
                            .foregroundColor(colors.iconInactive)
                            .frame(width: 36, height: 36)
                    }
                }

                HStack(spacing: 8) {
                    TextField(
                        "Трек или исполнитель",
                        text: Binding(get: { state.query }, set: onQueryChange)
                    )
                    .font(DotDeckTypography.bodyMedium)
                    .foregroundColor(colors.textPrimary)
                    .padding(.horizontal, 12)
                    .frame(height: 46)
                    .background(colors.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(colors.borderSubtle, lineWidth: 1))
                    .onSubmit(onSearch)

                    Button(action: onSearch) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(colors.onAccent)
                            .frame(width: 48, height: 46)
                            .background(colors.accent)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    .disabled(state.isLoading || state.isApplying)
                }

                Group {
                    if state.isLoading || state.isApplying {
                        VStack(spacing: 12) {
                            ProgressView().tint(colors.accent)
                            let statusText: String = state.isApplying ? "Скачивание и запись в ID3-теги..." : "Поиск обложек..."
                            Text(statusText)
                                .font(DotDeckTypography.bodyMedium)
                                .foregroundColor(colors.textSecondary)
                        }
                        .frame(maxWidth: .infinity).frame(height: 320)
                    } else if let error = state.error {
                        Text(error)
                            .font(DotDeckTypography.bodyMedium)
                            .foregroundColor(colors.accent)
                            .frame(maxWidth: .infinity).frame(height: 320)
                    } else if state.results.isEmpty {
                        Text("Ничего не найдено. Измените запрос.")
                            .font(DotDeckTypography.bodyMedium)
                            .foregroundColor(colors.textSecondary)
                            .frame(maxWidth: .infinity).frame(height: 320)
                    } else if let candidate = pendingCover {
                        VStack(spacing: 12) {
                            AsyncImage(url: URL(string: candidate.highResUrl)) { phase in
                                if let image = phase.image {
                                    image.resizable().scaledToFill()
                                } else {
                                    Color.black.opacity(0.4)
                                }
                            }
                            .frame(width: 196, height: 196)
                            .clipShape(RoundedRectangle(cornerRadius: 16))

                            Text("Поставить эту обложку?")
                                .font(DotDeckTypography.titleMedium)
                                .foregroundColor(colors.textPrimary)
                            Text("\(candidate.trackName) · \(candidate.artistName)")
                                .font(DotDeckTypography.bodyMedium)
                                .foregroundColor(colors.textSecondary)
                                .lineLimit(1)

                            HStack(spacing: 10) {
                                Button("Назад") { pendingCover = nil }
                                    .font(DotDeckTypography.labelLarge)
                                    .foregroundColor(colors.textPrimary)
                                    .frame(maxWidth: .infinity).frame(height: 44)
                                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(colors.borderSubtle, lineWidth: 1))

                                Button("Поставить") {
                                    pendingCover = nil
                                    onSelectCover(candidate)
                                }
                                .font(DotDeckTypography.labelLarge)
                                .foregroundColor(colors.onAccent)
                                .frame(maxWidth: .infinity).frame(height: 44)
                                .background(colors.accent)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                            }
                        }
                        .frame(maxWidth: .infinity).frame(height: 320)
                    } else {
                        ScrollView {
                            LazyVGrid(columns: columns, spacing: 8) {
                                ForEach(state.results) { cover in
                                    Button { pendingCover = cover } label: {
                                        VStack(alignment: .leading, spacing: 4) {
                                            AsyncImage(url: URL(string: cover.previewUrl)) { phase in
                                                if let image = phase.image {
                                                    image.resizable().scaledToFill()
                                                } else {
                                                    colors.surfaceElevated
                                                }
                                            }
                                            .aspectRatio(1, contentMode: .fit)
                                            .clipShape(RoundedRectangle(cornerRadius: 8))

                                            Text(cover.trackName)
                                                .font(DotDeckTypography.labelSmall)
                                                .foregroundColor(colors.textPrimary)
                                                .lineLimit(1)
                                        }
                                        .padding(4)
                                        .background(colors.surface)
                                        .clipShape(RoundedRectangle(cornerRadius: 10))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .frame(height: 320)
                    }
                }

                Text(pendingCover != nil
                     ? "Обложка 600×600 будет сохранена и вшита в ID3-тег MP3."
                     : "Нажмите на вариант, чтобы посмотреть обложку крупно и подтвердить установку.")
                    .font(DotDeckTypography.bodyMedium)
                    .foregroundColor(colors.textSecondary)
            }
            .padding(16)
            .background(colors.surfaceElevated)
            .clipShape(RoundedRectangle(cornerRadius: 22))
            .overlay(RoundedRectangle(cornerRadius: 22).stroke(colors.accent.opacity(0.4), lineWidth: 1))
            .padding(.horizontal, 16)
        }
        .onChange(of: state.targetTrack?.id) { _ in pendingCover = nil }
    }
}