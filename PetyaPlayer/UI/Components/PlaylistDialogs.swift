import SwiftUI

struct CreatePlaylistDialog: View {
    @Environment(\.dotDeckColors) private var colors

    var titleText: String = "НОВЫЙ ПЛЕЙЛИСТ"
    var initialName: String = ""
    var confirmLabel: String = "Создать"
    let onConfirm: (String) -> Void
    let onDismiss: () -> Void

    @State private var name: String = ""

    var body: some View {
        ZStack {
            colors.background.opacity(0.7).ignoresSafeArea()
                .onTapGesture(perform: onDismiss)

            VStack(alignment: .leading, spacing: 14) {
                Text(titleText)
                    .font(DotDeckTypography.titleLarge)
                    .foregroundColor(colors.textPrimary)

                TextField("Например: Ночная дорога", text: $name)
                    .font(DotDeckTypography.bodyLarge)
                    .foregroundColor(colors.textPrimary)
                    .padding(.horizontal, 12)
                    .frame(height: 48)
                    .background(colors.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(colors.accent.opacity(0.45), lineWidth: 1))
                    .onChange(of: name) { newVal in
                        if newVal.count > 40 { name = String(newVal.prefix(40)) }
                    }

                HStack(spacing: 10) {
                    Button("Отмена", action: onDismiss)
                        .font(DotDeckTypography.labelLarge)
                        .foregroundColor(colors.textPrimary)
                        .frame(maxWidth: .infinity).frame(height: 44)
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(colors.borderSubtle, lineWidth: 1))

                    Button(confirmLabel) {
                        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !clean.isEmpty { onConfirm(clean) }
                    }
                    .font(DotDeckTypography.labelLarge)
                    .foregroundColor(colors.onAccent)
                    .frame(maxWidth: .infinity).frame(height: 44)
                    .background(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? colors.borderSubtle : colors.accent)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .padding(18)
            .background(colors.surfaceElevated)
            .clipShape(RoundedRectangle(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(colors.accent.opacity(0.45), lineWidth: 1))
            .padding(.horizontal, 24)
        }
        .onAppear { name = initialName }
    }
}

struct AddToPlaylistDialog: View {
    @Environment(\.dotDeckColors) private var colors

    let track: Track
    let playlists: [Playlist]
    let onTogglePlaylist: (String) -> Void
    let onCreateAndAdd: (String) -> Void
    let onDismiss: () -> Void

    @State private var newName = ""

    var body: some View {
        ZStack {
            colors.background.opacity(0.7).ignoresSafeArea()
                .onTapGesture(perform: onDismiss)

            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("В ПЛЕЙЛИСТ")
                            .font(DotDeckTypography.titleLarge)
                            .foregroundColor(colors.textPrimary)
                        Text(track.title)
                            .font(DotDeckTypography.bodyMedium)
                            .foregroundColor(colors.accent)
                            .lineLimit(1)
                    }
                    Spacer()
                    Button(action: onDismiss) {
                        Image(systemName: "xmark")
                            .foregroundColor(colors.iconInactive)
                            .frame(width: 34, height: 34)
                    }
                }

                ScrollView {
                    VStack(spacing: 6) {
                        ForEach(playlists) { playlist in
                            let contains = playlist.trackIds.contains(track.id)
                            Button { onTogglePlaylist(playlist.id) } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: playlist.isBuiltInFavorites ? "heart.fill" : "music.note.list")
                                        .foregroundColor(contains || playlist.isBuiltInFavorites ? colors.accent : colors.iconInactive)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(playlist.name)
                                            .font(DotDeckTypography.titleMedium)
                                            .foregroundColor(colors.textPrimary)
                                            .lineLimit(1)
                                        Text("\(playlist.trackIds.count) треков")
                                            .font(DotDeckTypography.labelSmall)
                                            .foregroundColor(colors.textSecondary)
                                    }
                                    Spacer()
                                    Image(systemName: contains ? "checkmark.circle.fill" : "circle")
                                        .font(.system(size: 20))
                                        .foregroundColor(contains ? colors.accent : colors.iconInactive)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 10)
                                .background(contains ? colors.accentMuted.opacity(0.35) : colors.surface)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                                .overlay(RoundedRectangle(cornerRadius: 12).stroke(contains ? colors.accent : colors.borderSubtle, lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .frame(maxHeight: 240)

                HStack(spacing: 8) {
                    TextField("Новый плейлист…", text: $newName)
                        .font(DotDeckTypography.bodyMedium)
                        .foregroundColor(colors.textPrimary)
                        .padding(.horizontal, 12)
                        .frame(height: 46)
                        .background(colors.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(colors.borderSubtle, lineWidth: 1))

                    Button {
                        let clean = newName.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !clean.isEmpty {
                            onCreateAndAdd(clean)
                            newName = ""
                        }
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundColor(colors.onAccent)
                            .frame(width: 48, height: 46)
                            .background(colors.accent)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                    .disabled(newName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .padding(18)
            .background(colors.surfaceElevated)
            .clipShape(RoundedRectangle(cornerRadius: 22))
            .overlay(RoundedRectangle(cornerRadius: 22).stroke(colors.accent.opacity(0.45), lineWidth: 1))
            .padding(.horizontal, 20)
        }
    }
}