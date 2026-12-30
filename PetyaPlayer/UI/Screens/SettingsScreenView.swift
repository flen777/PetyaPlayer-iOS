import PhotosUI
import SwiftUI

struct SettingsScreenView: View {
    @Environment(\.dotDeckColors) private var colors
    @ObservedObject var viewModel: DotDeckViewModel

    @State private var selectedPhotoItem: PhotosPickerItem?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("СТИЛЬ & ТЕМА").font(DotDeckTypography.displayMedium).foregroundColor(colors.textPrimary)
                    Text("ОБОИ // PALETTE ENGINE // HALFTONE MATRIX").font(DotDeckTypography.labelSmall).foregroundColor(colors.textSecondary)
                }

                sectionCard(title: "ОБОИ И ФОН") {
                    HStack(spacing: 8) {
                        PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                            Label("Галерея", systemImage: "photo.on.rectangle")
                                .font(DotDeckTypography.labelLarge).foregroundColor(colors.onAccent)
                                .frame(maxWidth: .infinity).frame(height: 44)
                                .background(colors.accent).clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                        .onChange(of: selectedPhotoItem) { newItem in
                            guard let item = newItem else { return }
                            Task {
                                if let data = try? await item.loadTransferable(type: Data.self) {
                                    viewModel.onWallpaperPickedData(data)
                                }
                            }
                        }

                        Button { viewModel.applySampleWallpaper() } label: {
                            Label("Встроенные", systemImage: "photo.on.rectangle.angled")
                                .font(DotDeckTypography.labelLarge).foregroundColor(colors.textPrimary)
                                .frame(maxWidth: .infinity).frame(height: 44)
                                .overlay(RoundedRectangle(cornerRadius: 12).stroke(colors.borderSubtle, lineWidth: 1))
                        }.buttonStyle(.plain)
                    }

                    Button { viewModel.resetWallpaper() } label: {
                        Label("Чистый чёрный #0A0A0A", systemImage: "moon.fill")
                            .font(DotDeckTypography.labelLarge).foregroundColor(colors.textSecondary)
                            .frame(maxWidth: .infinity).frame(height: 42)
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(colors.borderSubtle, lineWidth: 1))
                    }.buttonStyle(.plain)

                    sliderRow(label: "Затемнение (Scrim)", valueText: "\(Int(viewModel.appearance.wallpaperDim * 100))%", value: Binding(get: { viewModel.appearance.wallpaperDim }, set: { viewModel.container.themeManager.updateDim($0) }), range: 0...0.95)
                    sliderRow(label: "Размытие (Blur)", valueText: "\(Int(viewModel.appearance.wallpaperBlurDp)) pt", value: Binding(get: { viewModel.appearance.wallpaperBlurDp }, set: { viewModel.container.themeManager.updateBlur($0) }), range: 0...30)
                }

                sectionCard(title: "ЦВЕТ ИКОНОК И ФОНА") {
                    HStack(spacing: 6) {
                        modePill("Обои", selected: viewModel.appearance.colorMode == .autoWallpaper) { viewModel.container.themeManager.setColorMode(.autoWallpaper) }
                        modePill("Обложка", selected: viewModel.appearance.colorMode == .autoCover) { viewModel.container.themeManager.setColorMode(.autoCover) }
                        modePill("Ручной", selected: viewModel.appearance.colorMode == .manual) { viewModel.container.themeManager.setColorMode(.manual) }
                    }
                    HStack(spacing: 10) {
                        Image(systemName: "wand.and.stars").foregroundColor(colors.accent)
                        Text("Палитра обоев:").font(DotDeckTypography.bodyMedium).foregroundColor(colors.textSecondary)
                        swatch(colors.dominantExtracted, "Dom")
                        swatch(colors.vibrantExtracted, "Vib")
                        swatch(colors.mutedExtracted, "Mut")
                    }
                    if viewModel.appearance.colorMode == .manual {
                        ManualColorPickerSection(
                            currentColorArgb: viewModel.appearance.manualAccentArgb,
                            onPickArgb: { viewModel.container.themeManager.setManualAccentArgb($0) },
                            onApplyHex: { viewModel.setManualAccentHex($0) }
                        )
                    }
                }

                sectionCard(title: "HALFTONE DOT MATRIX") {
                    Toggle(isOn: Binding(get: { viewModel.appearance.dotMatrixEnabled }, set: { viewModel.container.themeManager.setDotMatrixEnabled($0) })) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Сетка из точек поверх фона").font(DotDeckTypography.titleMedium).foregroundColor(colors.textPrimary)
                            Text("Автоматически берёт цвет активной темы").font(DotDeckTypography.bodyMedium).foregroundColor(colors.textSecondary)
                        }
                    }.tint(colors.accent)

                    if viewModel.appearance.dotMatrixEnabled {
                        Text("Пресет визуализации").font(DotDeckTypography.bodyMedium).foregroundColor(colors.textSecondary)
                        HStack(spacing: 8) {
                            modePill(VisualizerPreset.cornerWave.label, selected: viewModel.appearance.visualizerPreset == .cornerWave) { viewModel.container.themeManager.setVisualizerPreset(.cornerWave) }
                            modePill(VisualizerPreset.spectrumBars.label, selected: viewModel.appearance.visualizerPreset == .spectrumBars) { viewModel.container.themeManager.setVisualizerPreset(.spectrumBars) }
                        }
                        HStack(spacing: 8) {
                            modePill(VisualizerPreset.matrixRadar.label, selected: viewModel.appearance.visualizerPreset == .matrixRadar) { viewModel.container.themeManager.setVisualizerPreset(.matrixRadar) }
                            modePill(VisualizerPreset.halftoneField.label, selected: viewModel.appearance.visualizerPreset == .halftoneField) { viewModel.container.themeManager.setVisualizerPreset(.halftoneField) }
                        }
                        Toggle(isOn: Binding(get: { viewModel.appearance.dotMatrixReactToMusic }, set: { viewModel.container.themeManager.setDotMatrixReactToMusic($0) })) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Реагировать на ритм музыки").font(DotDeckTypography.titleMedium).foregroundColor(colors.textPrimary)
                                Text("Анализирует сигнал AVAudioEngine (без микрофона)").font(DotDeckTypography.bodyMedium).foregroundColor(colors.textSecondary)
                            }
                        }.tint(colors.accent)

                        sliderRow(label: "Плотность сетки", valueText: "\(Int(viewModel.appearance.dotMatrixDensity * 100))%", value: Binding(get: { viewModel.appearance.dotMatrixDensity }, set: { viewModel.container.themeManager.updateDotMatrixDensity($0) }), range: 0.2...1.0)
                        sliderRow(label: "Интенсивность волн", valueText: "\(Int(viewModel.appearance.dotMatrixIntensity * 100))%", value: Binding(get: { viewModel.appearance.dotMatrixIntensity }, set: { viewModel.container.themeManager.updateDotMatrixIntensity($0) }), range: 0.1...1.0)
                    }
                }

                sectionCard(title: "ЗВУК & ОБЛОЖКИ") {
                    sliderRow(
                        label: "Плавное затухание (Fade In/Out)",
                        valueText: viewModel.appearance.fadeDurationSec <= 0.1 ? "ВЫКЛ" : String(format: "%.1f сек", viewModel.appearance.fadeDurationSec),
                        value: Binding(get: { viewModel.appearance.fadeDurationSec }, set: { viewModel.setFadeDurationSec($0) }),
                        range: 0...5.0
                    )
                    HStack(spacing: 8) {
                        Button { viewModel.isEqualizerSheetOpen = true } label: {
                            Label(viewModel.eqState.enabled ? "EQ: ВКЛ" : "Эквалайзер", systemImage: "waveform.path.ecg")
                                .font(DotDeckTypography.labelLarge).foregroundColor(colors.onAccent)
                                .frame(maxWidth: .infinity).frame(height: 44).background(colors.accent).clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                        Button { viewModel.startBatchCoverSearch() } label: {
                            Label(viewModel.batchCover.isRunning ? "Идёт..." : "Все обложки", systemImage: "photo")
                                .font(DotDeckTypography.labelLarge).foregroundColor(colors.textPrimary)
                                .frame(maxWidth: .infinity).frame(height: 44)
                                .overlay(RoundedRectangle(cornerRadius: 12).stroke(colors.accent.opacity(0.6), lineWidth: 1))
                        }.disabled(viewModel.batchCover.isRunning)
                    }
                    Button { viewModel.isStatsSheetOpen = true } label: {
                        Label("Сводка и локальная статистика", systemImage: "chart.bar")
                            .font(DotDeckTypography.labelLarge).foregroundColor(colors.textPrimary)
                            .frame(maxWidth: .infinity).frame(height: 44)
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(colors.borderSubtle, lineWidth: 1))
                    }.buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 120)
        }
    }

    private func sectionCard<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(DotDeckTypography.labelLarge).foregroundColor(colors.accent)
            content()
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading)
        .background(colors.surface).clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(colors.borderSubtle, lineWidth: 1))
    }

    private func modePill(_ label: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label).font(DotDeckTypography.labelLarge)
                .foregroundColor(selected ? colors.accent : colors.textSecondary)
                .lineLimit(1).minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity).padding(.vertical, 11)
                .background(selected ? colors.accentMuted : colors.surfaceElevated).clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(selected ? colors.accent : colors.borderSubtle, lineWidth: 1))
        }.buttonStyle(.plain)
    }

    private func swatch(_ color: Color, _ label: String) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 18, height: 18).overlay(Circle().stroke(colors.borderSubtle, lineWidth: 1))
            Text(label).font(DotDeckTypography.labelSmall).foregroundColor(colors.textSecondary)
        }
    }

    private func sliderRow(label: String, valueText: String, value: Binding<Double>, range: ClosedRange<Double>) -> some View {
        VStack(spacing: 4) {
            HStack {
                Text(label).font(DotDeckTypography.bodyMedium).foregroundColor(colors.textPrimary)
                Spacer()
                Text(valueText).font(DotDeckTypography.labelSmall).foregroundColor(colors.accent)
            }
            Slider(value: value, in: range).tint(colors.accent)
        }
    }
}