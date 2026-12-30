import SwiftUI

struct DownloaderScreenView: View {
    @Environment(\.dotDeckColors) private var colors
    @ObservedObject var viewModel: DotDeckViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("ПОИСК & ЗАГРУЗКА").font(DotDeckTypography.displayMedium).foregroundColor(colors.textPrimary)
                    Text("URLSESSION + SWIFTSOUP // СОХРАНЕНИЕ В DOCUMENTS/MUSIC").font(DotDeckTypography.labelSmall).foregroundColor(colors.textSecondary)
                }

                HStack(spacing: 8) {
                    sourceChip(title: "iTunes превью", selected: viewModel.downloader.sourceMode == .builtinPreviews) {
                        viewModel.downloader.sourceMode = .builtinPreviews; viewModel.downloader.error = nil
                    }
                    sourceChip(title: "Свой сайт (Soup)", selected: viewModel.downloader.sourceMode == .customDonorSite) {
                        viewModel.downloader.sourceMode = .customDonorSite; viewModel.downloader.error = nil
                    }
                }

                if viewModel.downloader.sourceMode == .customDonorSite {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("URL САЙТА-ДОНОРА").font(DotDeckTypography.labelLarge).foregroundColor(colors.accent)
                        TextField("https://example-music.site", text: Binding(get: { viewModel.downloader.donorBaseUrl }, set: { viewModel.updateDonorBaseUrl($0) }))
                            .font(DotDeckTypography.bodyMedium).foregroundColor(colors.textPrimary)
                            .autocapitalization(.none).disableAutocorrection(true)
                            .padding(.horizontal, 12).frame(height: 44)
                            .background(colors.surfaceElevated).clipShape(RoundedRectangle(cornerRadius: 10))
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(colors.borderSubtle, lineWidth: 1))
                        Text("CSS-селекторы настраиваются в SiteScraperRepository.swift.").font(DotDeckTypography.bodyMedium).foregroundColor(colors.textSecondary)
                    }
                    .padding(12).background(colors.surface).clipShape(RoundedRectangle(cornerRadius: 14))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(colors.borderSubtle, lineWidth: 1))
                }

                HStack(spacing: 8) {
                    TextField("Исполнитель или трек...", text: $viewModel.downloader.query)
                        .font(DotDeckTypography.bodyLarge).foregroundColor(colors.textPrimary)
                        .padding(.horizontal, 12).frame(height: 50)
                        .background(colors.surface).clipShape(RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(colors.borderSubtle, lineWidth: 1))
                        .onSubmit { viewModel.searchRemoteTracks() }

                    Button { viewModel.searchRemoteTracks() } label: {
                        if viewModel.downloader.isSearching {
                            ProgressView().tint(colors.onAccent).frame(width: 52, height: 50).background(colors.accent).clipShape(RoundedRectangle(cornerRadius: 12))
                        } else {
                            Image(systemName: "magnifyingglass").font(.system(size: 18, weight: .semibold)).foregroundColor(colors.onAccent)
                                .frame(width: 52, height: 50).background(colors.accent).clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                    }.disabled(viewModel.downloader.isSearching)
                }

                HStack(spacing: 8) {
                    HStack(spacing: 8) {
                        Image(systemName: "link").foregroundColor(colors.iconInactive)
                        TextField("Прямая ссылка на .mp3", text: $viewModel.downloader.directUrl)
                            .font(DotDeckTypography.bodyMedium).foregroundColor(colors.textPrimary)
                            .autocapitalization(.none).disableAutocorrection(true)
                    }
                    .padding(.horizontal, 12).frame(height: 46)
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(colors.borderSubtle, lineWidth: 1))

                    Button { viewModel.downloadDirectUrl() } label: {
                        Image(systemName: "arrow.down.to.line").font(.system(size: 18, weight: .semibold)).foregroundColor(colors.accent)
                            .frame(width: 46, height: 46).background(colors.accentMuted).clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                }
                .padding(10).background(colors.surface).clipShape(RoundedRectangle(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(colors.borderSubtle, lineWidth: 1))

                if !viewModel.downloadTasks.isEmpty {
                    Text("ЗАГРУЗКИ // \(String(format: "%02d", viewModel.downloadTasks.count))").font(DotDeckTypography.labelLarge).foregroundColor(colors.accent).padding(.top, 4)
                    ForEach(viewModel.downloadTasks) { task in downloadTaskCard(task) }
                }

                if let error = viewModel.downloader.error {
                    Text(error).font(DotDeckTypography.bodyMedium).foregroundColor(colors.textPrimary)
                        .padding(14).frame(maxWidth: .infinity, alignment: .leading)
                        .background(colors.surfaceElevated).clipShape(RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(colors.accent.opacity(0.5), lineWidth: 1))
                }

                if !viewModel.downloader.results.isEmpty {
                    Text("РЕЗУЛЬТАТЫ // \(String(format: "%02d", viewModel.downloader.results.count))").font(DotDeckTypography.labelLarge).foregroundColor(colors.textSecondary).padding(.top, 4)
                    ForEach(viewModel.downloader.results) { item in
                        HStack(spacing: 12) {
                            Group {
                                if let coverStr = item.coverUrl, let url = URL(string: coverStr) {
                                    AsyncImage(url: url) { phase in
                                        if let image = phase.image { image.resizable().scaledToFill() } else { colors.surfaceElevated }
                                    }
                                } else { colors.surfaceElevated }
                            }.frame(width: 46, height: 46).clipShape(RoundedRectangle(cornerRadius: 8))

                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.title).font(DotDeckTypography.titleMedium).foregroundColor(colors.textPrimary).lineLimit(1)
                                Text("\(item.artist) · \(item.durationText)").font(DotDeckTypography.labelSmall).foregroundColor(colors.textSecondary).lineLimit(1)
                            }
                            Spacer()
                            Button { viewModel.downloadRemoteTrack(item) } label: {
                                Image(systemName: "arrow.down.circle.fill").font(.system(size: 24)).foregroundColor(colors.accent).frame(width: 40, height: 40)
                            }
                        }
                        .padding(10).background(colors.surface).clipShape(RoundedRectangle(cornerRadius: 14))
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(colors.borderSubtle, lineWidth: 1))
                    }
                }
            }
            .padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 120)
        }
    }

    private func sourceChip(title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(DotDeckTypography.labelLarge)
                .foregroundColor(selected ? colors.accent : colors.textSecondary)
                .frame(maxWidth: .infinity).padding(.vertical, 12)
                .background(selected ? colors.accentMuted : colors.surface).clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(selected ? colors.accent : colors.borderSubtle, lineWidth: 1))
        }.buttonStyle(.plain)
    }

    private func downloadTaskCard(_ task: DownloadTask) -> some View {
        VStack(spacing: 6) {
            HStack(spacing: 10) {
                Image(systemName: task.status == .completed ? "checkmark.circle.fill" : (task.status == .failed ? "exclamationmark.circle" : "arrow.down.circle"))
                    .foregroundColor(task.status == .failed ? colors.textSecondary : colors.accent)
                VStack(alignment: .leading, spacing: 2) {
                    Text(task.title).font(DotDeckTypography.titleMedium).foregroundColor(colors.textPrimary).lineLimit(1)
                    Text(statusText(for: task)).font(DotDeckTypography.labelSmall)
                        .foregroundColor(task.status == .completed ? colors.accent : colors.textSecondary)
                }
                Spacer()
                Button { viewModel.removeDownloadTask(id: task.id) } label: {
                    Image(systemName: "xmark").font(.system(size: 13)).foregroundColor(colors.iconInactive).frame(width: 28, height: 28)
                }
            }
            if task.status == .downloading || task.status == .queued {
                ProgressView(value: min(max(task.progress, 0), 1)).tint(colors.accent)
            }
        }
        .padding(12).background(colors.surfaceElevated).clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(colors.accent.opacity(0.35), lineWidth: 1))
    }

    private func statusText(for task: DownloadTask) -> String {
        switch task.status {
        case .queued: return "В очереди..."
        case .downloading: return "Загрузка \(Int(task.progress * 100))%"
        case .completed: return "Сохранено в медиатеку"
        case .failed: return task.errorMessage ?? "Ошибка загрузки"
        }
    }
}