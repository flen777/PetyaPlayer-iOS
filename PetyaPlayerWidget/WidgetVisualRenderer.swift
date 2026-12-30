import SwiftUI

struct WidgetDotMatrixView: View {
    let accentColor: Color
    let isPlaying: Bool
    let preset: VisualizerPreset

    var body: some View {
        Canvas { context, size in
            let w = Double(size.width)
            let h = Double(size.height)
            let spacing = max(6.5, min(11.0, min(w, h) / 6.8))
            let cols = Int((w * 0.78) / spacing) + 1
            let rows = Int(h / spacing) + 1
            let phase = isPlaying ? 1.4 : 0.4

            for r in 0..<rows {
                let y = h - Double(r) * spacing
                for c in 0..<cols {
                    let x = Double(c) * spacing
                    let leftMask = min(max(1.0 - x / (w * 0.76), 0), 1)
                    guard leftMask > 0.03 else { continue }

                    let energy: Double
                    switch preset {
                    case .cornerWave:
                        let distNorm = hypot(x, y - h) / max(hypot(w, h), 1)
                        energy = min(max((1.0 - distNorm * 1.4) * (isPlaying ? 0.95 : 0.55), 0), 1)
                    case .spectrumBars:
                        let nx = Double(c) / Double(max(1, cols - 1))
                        let wave = sin(nx * 9 + phase) * 0.5 + 0.5
                        let ny = Double(r) / Double(max(1, rows - 1))
                        energy = ny <= wave * (isPlaying ? 0.9 : 0.5) ? 0.85 : 0.08
                    case .matrixRadar:
                        let distNorm = hypot(x - w * 0.14, y - h * 0.5) / max(hypot(w * 0.56, h * 0.65), 1)
                        energy = (sin(distNorm * 18 - phase) * 0.5 + 0.5) * max(0, 1 - distNorm)
                    case .halftoneField:
                        energy = (sin(x * 0.12 + y * 0.08 + phase) * 0.5 + 0.5) * 0.78
                    }

                    let radius = spacing * (0.08 + 0.25 * energy) * leftMask
                    let alpha = (isPlaying ? 0.68 : 0.36) * energy * leftMask
                    if radius > 0.45 && alpha > 0.04 {
                        let rect = CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)
                        context.fill(Path(ellipseIn: rect), with: .color(accentColor.opacity(alpha)))
                    }
                }
            }
        }
    }
}

struct WidgetBeatBarView: View {
    let accentColor: Color
    let isPlaying: Bool
    let barCount: Int

    var body: some View {
        Canvas { context, size in
            let w = Double(size.width)
            let h = Double(size.height)
            let gap = max(2.0, min(4.0, w / Double(barCount * 3)))
            let barW = max(2.0, (w - gap * Double(barCount - 1)) / Double(barCount))

            for i in 0..<barCount {
                let norm = Double(i) / Double(max(1, barCount - 1))
                let level = isPlaying
                    ? (0.28 + 0.65 * (sin(norm * 11.0) * 0.5 + 0.5))
                    : (0.18 + 0.14 * (sin(norm * 6.0) * 0.5 + 0.5))
                let barH = max(barW, h * level)
                let rect = CGRect(x: Double(i) * (barW + gap), y: (h - barH) * 0.5, width: barW, height: barH)
                let color = isPlaying ? accentColor.opacity(0.45 + 0.55 * level) : Color.white.opacity(0.24)
                context.fill(Path(roundedRect: rect, cornerRadius: barW * 0.5), with: .color(color))
            }
        }
    }
}