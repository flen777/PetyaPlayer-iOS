import SwiftUI

struct StatsBottomSheetView: View {
    @Environment(\.dotDeckColors) private var colors

    let stats: ListeningStatsSnapshot
    let onPlayTrackById: (Int64) -> Void
    let onClearStats: () -> Void

    @State private var confirmReset = false

    var body: some View {
        ZStack {
            colors.surfaceElevated.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("СВОДКА")
                                .font(DotDeckTypography.displayMedium)
                                .foregroundColor(colors.textPrimary)
                            Text("ЛОКАЛЬНАЯ СТАТИСТИКА // ТОЛЬКО НА УСТРОЙСТВЕ")
                                .font(DotDeckTypography.labelSmall)
                                .foregroundColor(colors.textSecondary)
                        }
                        Spacer()
                        if stats.totalPlays > 0 || stats.totalListeningMs > 0 {
                            Button { confirmReset = true } label: {
                                Image(systemName: "trash")
                                    .foregroundColor(colors.accent)
                                    .frame(width: 36, height: 36)
                            }
                        }
                    }

                    HStack(spacing: 10) {
                        kpiCard(label: "ВРЕМЯ", value: formatTotalListening(stats.totalListeningMs), icon: "clock")
                        kpiCard(label: "ЗАПУСКОВ", value: "\(stats.totalPlays)", icon: "play.fill")
                    }
                    HStack(spacing: 10) {
                        kpiCard(label: "ТРЕКОВ", value: "\(stats.uniqueTracksCount)", icon: "music.note")
                        kpiCard(label: "СЕРИЯ", value: "\(stats.streakDays) дн.", icon: "flame.fill")
                    }

                    if stats.topTracks.isEmpty && stats.topArtists.isEmpty {
                        VStack(spacing: 8) {
                            Image(systemName: "chart.bar")
                                .font(.system(size: 32))
                                .foregroundColor(colors.iconInactive)
                            Text("Пока нет записей")
                                .font(DotDeckTypography.titleMedium)
                                .foregroundColor(colors.textPrimary)
                            Text("Послушайте пару треков — здесь появятся ваши любимые артисты, хиты и счётчик времени.")
                                .font(DotDeckTypography.bodyMedium)
                                .foregroundColor(colors.textSecondary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(22)
                        .background(colors.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .overlay(RoundedRectangle(cornerRadius: 16).stroke(colors.borderSubtle, lineWidth: 1))
                    } else {
                        if !stats.topArtists.isEmpty {
                            Text("ТОП АРТИСТОВ")
                                .font(DotDeckTypography.labelLarge)
                                .foregroundColor(colors.accent)

                            let maxMs = Double(max(1, stats.topArtists.map(\.listeningMs).max() ?? 1))
                            let maxPlays = Double(max(1, stats.topArtists.map(\.playCount).max() ?? 1))

                            ForEach(Array(stats.topArtists.enumerated()), id: \.element.id) { idx, artist in
                                let frac = maxMs > 1000
                                    ? min(max(Double(artist.listeningMs) / maxMs, 0.08), 1)
                                    : min(max(Double(artist.playCount) / maxPlays, 0.08), 1)
                                VStack(spacing: 6) {
                                    HStack {
                                        Text("\(String(format: "%02d", idx + 1))  \(artist.artist)")
                                            .font(DotDeckTypography.titleMedium)
                                            .foregroundColor(colors.textPrimary)
                                            .lineLimit(1)
                                        Spacer()
                                        Text("\(artist.playCount)× · \(formatTotalListening(artist.listeningMs))")
                                            .font(DotDeckTypography.labelSmall)
                                            .foregroundColor(colors.textSecondary)
                                    }
                                    ProgressView(value: frac).tint(colors.accent)
                                }
                                .padding(12)
                                .background(colors.surface)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                                .overlay(RoundedRectangle(cornerRadius: 12).stroke(colors.borderSubtle, lineWidth: 1))
                            }
                        }

                        if !stats.topTracks.isEmpty {
                            Text("ТОП ТРЕКОВ")
                                .font(DotDeckTypography.labelLarge)
                                .foregroundColor(colors.accent)
                                .padding(.top, 6)

                            ForEach(Array(stats.topTracks.enumerated()), id: \.element.id) { idx, stat in
                                Button { onPlayTrackById(stat.trackId) } label: {
                                    HStack(spacing: 12) {
                                        Text(String(format: "%02d", idx + 1))
                                            .font(DotDeckTypography.labelLarge)
                                            .foregroundColor(idx < 3 ? colors.accent : colors.textSecondary)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(stat.title)
                                                .font(DotDeckTypography.titleMedium)
                                                .foregroundColor(colors.textPrimary)
                                                .lineLimit(1)
                                            Text(stat.artist)
                                                .font(DotDeckTypography.bodyMedium)
                                                .foregroundColor(colors.textSecondary)
                                                .lineLimit(1)
                                        }
                                        Spacer()
                                        VStack(alignment: .trailing, spacing: 2) {
                                            Text("\(stat.playCount)×")
                                                .font(DotDeckTypography.labelLarge)
                                                .foregroundColor(colors.accent)
                                            if stat.listeningMs > 0 {
                                                Text(formatTotalListening(stat.listeningMs))
                                                    .font(DotDeckTypography.labelSmall)
                                                    .foregroundColor(colors.textSecondary)
                                            }
                                        }
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 10)
                                    .background(colors.surface)
                                    .clipShape(RoundedRectangle(cornerRadius: 12))
                                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(colors.borderSubtle, lineWidth: 1))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding(18)
            }
        }
        .alert("Сбросить статистику?", isPresented: $confirmReset) {
            Button("Отмена", role: .cancel) {}
            Button("Сбросить", role: .destructive, action: onClearStats)
        } message: {
            Text("Все счётчики времени, прослушиваний и серия дней будут очищены.")
        }
    }

    private func kpiCard(label: String, value: String, icon: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 13))
                    .foregroundColor(colors.accent)
                Text(label)
                    .font(DotDeckTypography.labelSmall)
                    .foregroundColor(colors.textSecondary)
            }
            Text(value)
                .font(DotDeckTypography.headlineMedium)
                .foregroundColor(colors.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(colors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(colors.borderSubtle, lineWidth: 1))
    }
}