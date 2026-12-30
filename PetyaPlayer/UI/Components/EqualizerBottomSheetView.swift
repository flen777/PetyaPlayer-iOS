import SwiftUI

struct EqualizerBottomSheetView: View {
    @Environment(\.dotDeckColors) private var colors

    let eqState: EqualizerState
    let fadeDurationSec: Double
    let sleepTimerRemainingSec: Int
    let onToggleEnabled: (Bool) -> Void
    let onSelectPreset: (EqPreset) -> Void
    let onBandChange: (Int, Float) -> Void
    let onBassBoostChange: (Float) -> Void
    let onFadeDurationChange: (Double) -> Void
    let onSetSleepTimerMinutes: (Int) -> Void

    var body: some View {
        ZStack {
            colors.surfaceElevated.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        HStack(spacing: 8) {
                            Image(systemName: "waveform.path.ecg")
                                .font(.system(size: 20))
                                .foregroundColor(eqState.enabled ? colors.accent : colors.iconInactive)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("ЭКВАЛАЙЗЕР // DSP")
                                    .font(DotDeckTypography.titleLarge)
                                    .foregroundColor(colors.textPrimary)
                                Text(eqState.isHardwareAttached ? "Активен · \(eqState.bands.count) полос" : "Будет применён при старте трека")
                                    .font(DotDeckTypography.bodyMedium)
                                    .foregroundColor(colors.textSecondary)
                            }
                        }
                        Spacer()
                        Toggle("", isOn: Binding(get: { eqState.enabled }, set: onToggleEnabled))
                            .labelsHidden()
                            .tint(colors.accent)
                    }

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(EqPreset.allCases.filter { $0 != .custom }) { preset in
                                let selected = eqState.activePreset == preset && eqState.enabled
                                Button { onSelectPreset(preset) } label: {
                                    Text(preset.label)
                                        .font(DotDeckTypography.labelSmall)
                                        .foregroundColor(selected ? colors.accent : colors.textSecondary)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 9)
                                        .background(selected ? colors.accentMuted : colors.surface)
                                        .clipShape(RoundedRectangle(cornerRadius: 10))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 10)
                                                .stroke(selected ? colors.accent : colors.borderSubtle, lineWidth: 1)
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    VStack(spacing: 10) {
                        HStack {
                            Text(eqState.maxDbLabel)
                            Spacer()
                            Text("0 dB")
                            Spacer()
                            Text(eqState.minDbLabel)
                        }
                        .font(DotDeckTypography.labelSmall)
                        .foregroundColor(colors.textSecondary)

                        HStack(spacing: 6) {
                            ForEach(eqState.bands) { band in
                                DotMatrixEqBandView(
                                    band: band,
                                    enabled: eqState.enabled,
                                    onChange: { onBandChange(band.index, $0) }
                                )
                                .frame(maxWidth: .infinity)
                            }
                        }
                    }
                    .padding(14)
                    .background(colors.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(colors.borderSubtle, lineWidth: 1))

                    VStack(spacing: 4) {
                        HStack {
                            Text("Усиление баса (Bass Boost)")
                                .font(DotDeckTypography.bodyMedium)
                                .foregroundColor(colors.textPrimary)
                            Spacer()
                            Text("\(Int(eqState.bassBoost * 100))%")
                                .font(DotDeckTypography.labelSmall)
                                .foregroundColor(colors.accent)
                        }
                        Slider(
                            value: Binding(get: { Double(eqState.bassBoost) }, set: { onBassBoostChange(Float($0)) }),
                            in: 0...1
                        )
                        .tint(colors.accent)
                        .disabled(!eqState.enabled)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("ПЛАВНОЕ ЗАТУХАНИЕ (FADE)")
                                .font(DotDeckTypography.labelLarge)
                                .foregroundColor(colors.accent)
                            Spacer()
                            Text(fadeDurationSec <= 0.1 ? "ВЫКЛ" : String(format: "%.1f сек", fadeDurationSec))
                                .font(DotDeckTypography.labelSmall)
                                .foregroundColor(colors.textPrimary)
                        }
                        Text("Мягкий вход/затухание при паузе, запуске и в конце каждого трека.")
                            .font(DotDeckTypography.bodyMedium)
                            .foregroundColor(colors.textSecondary)
                        Slider(
                            value: Binding(get: { fadeDurationSec }, set: onFadeDurationChange),
                            in: 0...5
                        )
                        .tint(colors.accent)

                        HStack {
                            Label("ТАЙМЕР СНА", systemImage: "moon.fill")
                                .font(DotDeckTypography.labelLarge)
                                .foregroundColor(colors.textPrimary)
                            Spacer()
                            if sleepTimerRemainingSec > 0 {
                                Text(String(format: "%02d:%02d", sleepTimerRemainingSec / 60, sleepTimerRemainingSec % 60))
                                    .font(DotDeckTypography.labelSmall)
                                    .foregroundColor(colors.accent)
                            }
                        }

                        HStack(spacing: 8) {
                            ForEach([(0, "ВЫКЛ"), (5, "5м"), (15, "15м"), (30, "30м"), (60, "60м")], id: \.0) { mins, label in
                                let isActive = mins == 0
                                    ? sleepTimerRemainingSec == 0
                                    : (sleepTimerRemainingSec > 0 && abs(sleepTimerRemainingSec - mins * 60) < 60)
                                Button { onSetSleepTimerMinutes(mins) } label: {
                                    Text(label)
                                        .font(DotDeckTypography.labelSmall)
                                        .foregroundColor(isActive ? colors.accent : colors.textSecondary)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 10)
                                        .background(isActive ? colors.accentMuted : colors.surfaceElevated)
                                        .clipShape(RoundedRectangle(cornerRadius: 10))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 10)
                                                .stroke(isActive ? colors.accent : colors.borderSubtle, lineWidth: 1)
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(14)
                    .background(colors.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(colors.borderSubtle, lineWidth: 1))
                }
                .padding(18)
            }
        }
    }
}

private struct DotMatrixEqBandView: View {
    @Environment(\.dotDeckColors) private var colors
    let band: EqBandInfo
    let enabled: Bool
    let onChange: (Float) -> Void

    private let dotsCount = 11
    private let trackHeight: CGFloat = 148

    var body: some View {
        let fraction = min(max((band.levelNormalized + 1) / 2, 0), 1)
        let activeDots = Int(fraction * Float(dotsCount))

        VStack(spacing: 6) {
            VStack(spacing: 5) {
                ForEach((0..<dotsCount).reversed(), id: \.self) { row in
                    let isLit = row < activeDots
                    let isCenter = row == dotsCount / 2
                    Capsule()
                        .fill(
                            isLit && enabled
                                ? colors.accent.opacity(0.55 + Double(row) / Double(dotsCount) * 0.45)
                                : (isLit ? colors.textSecondary.opacity(0.35) : colors.borderSubtle)
                        )
                        .frame(width: isCenter ? 18 : 12, height: 8)
                }
            }
            .frame(width: 46, height: trackHeight)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        guard enabled else { return }
                        let norm = 1.0 - min(max(value.location.y / trackHeight, 0), 1)
                        onChange(Float(norm * 2.0 - 1.0))
                    }
            )

            Text(band.label)
                .font(DotDeckTypography.labelSmall)
                .foregroundColor(enabled ? colors.textPrimary : colors.textSecondary)
        }
    }
}