import SwiftUI

struct ManualColorPickerSection: View {
    @Environment(\.dotDeckColors) private var colors

    let currentColorArgb: Int
    let onPickArgb: (Int) -> Void
    let onApplyHex: (String) -> Bool

    @State private var hexInput: String = ""
    @State private var hue: Double = 0

    private let gridColumns = [
        GridItem(.adaptive(minimum: 112), spacing: 8)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("ГОТОВЫЕ ПРЕСЕТЫ")
                .font(DotDeckTypography.labelLarge)
                .foregroundColor(colors.textSecondary)

            LazyVGrid(columns: gridColumns, spacing: 8) {
                ForEach(DotDeckColorPalette.presets) { preset in
                    let isSelected = (currentColorArgb & 0xFFFFFF) == (preset.argb & 0xFFFFFF)
                    Button { onPickArgb(preset.argb) } label: {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(preset.color)
                                .frame(width: 14, height: 14)
                            Text(preset.name)
                                .font(DotDeckTypography.labelSmall)
                                .foregroundColor(colors.textPrimary)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 10)
                        .background(isSelected ? preset.color.opacity(0.2) : colors.surfaceElevated)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .stroke(isSelected ? preset.color : colors.borderSubtle, lineWidth: isSelected ? 1.5 : 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            Text("СПЕКТР ОТТЕНКА")
                .font(DotDeckTypography.labelLarge)
                .foregroundColor(colors.textSecondary)

            ZStack {
                LinearGradient(
                    colors: [
                        Color(hue: 0, saturation: 0.9, brightness: 1),
                        Color(hue: 1/6, saturation: 0.9, brightness: 1),
                        Color(hue: 2/6, saturation: 0.9, brightness: 1),
                        Color(hue: 3/6, saturation: 0.9, brightness: 1),
                        Color(hue: 4/6, saturation: 0.9, brightness: 1),
                        Color(hue: 5/6, saturation: 0.9, brightness: 1),
                        Color(hue: 1, saturation: 0.9, brightness: 1)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .frame(height: 10)
                .clipShape(Capsule())

                Slider(
                    value: Binding(
                        get: { hue },
                        set: { newHue in
                            hue = newHue
                            onPickArgb(Int.fromHSV(hue: newHue, saturation: 0.88, brightness: 1.0))
                        }
                    ),
                    in: 0...360
                )
                .tint(.clear)
            }

            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color(argb: currentColorArgb))
                    .frame(width: 44, height: 44)
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(colors.borderSubtle, lineWidth: 1))

                TextField("#FF3B30", text: $hexInput)
                    .font(DotDeckTypography.mono(14))
                    .foregroundColor(colors.textPrimary)
                    .autocapitalization(.allCharacters)
                    .disableAutocorrection(true)
                    .padding(.horizontal, 12)
                    .frame(height: 44)
                    .background(colors.surfaceElevated)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(colors.borderSubtle, lineWidth: 1))
                    .onChange(of: hexInput) { val in
                        if val.count > 9 { hexInput = String(val.prefix(9)) }
                    }

                Button("OK") {
                    _ = onApplyHex(hexInput)
                }
                .font(DotDeckTypography.labelLarge)
                .foregroundColor(colors.onAccent)
                .frame(width: 58, height: 44)
                .background(colors.accent)
                .clipShape(RoundedRectangle(cornerRadius: 10))
            }
        }
        .onAppear {
            hexInput = currentColorArgb.toHexRgb()
            hue = currentColorArgb.toHSV().hue
        }
        .onChange(of: currentColorArgb) { argb in
            hexInput = argb.toHexRgb()
        }
    }
}