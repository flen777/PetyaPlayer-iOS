import SwiftUI
import UIKit

struct DefaultDiscCoverView: View {
    @Environment(\.dotDeckColors) private var colors

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            ZStack {
                LinearGradient(
                    colors: [Color(argb: 0xFF1F1F1F), Color(argb: 0xFF0E0E0E)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )

                Canvas { context, size in
                    let center = CGPoint(x: size.width / 2, y: size.height / 2)
                    let innerR = side * 0.25
                    let maxR = side * 0.37
                    let rings = 6
                    for rIdx in 0..<rings {
                        let frac = Double(rIdx) / Double(rings - 1)
                        let radius = innerR + (maxR - innerR) * frac
                        let count = Int(38 + rIdx * 8)
                        let dotR = side * 0.008 * (1.0 - frac * 0.6)
                        let alpha = 0.55 * (1.0 - frac * 0.72)
                        for i in 0..<count {
                            let angle = (Double(i) / Double(count)) * 2.0 * .pi
                            let x = center.x + cos(angle) * radius
                            let y = center.y + sin(angle) * radius
                            let rect = CGRect(x: x - dotR, y: y - dotR, width: dotR * 2, height: dotR * 2)
                            context.fill(Path(ellipseIn: rect), with: .color(.white.opacity(alpha)))
                        }
                    }
                }

                Circle()
                    .fill(
                        RadialGradient(
                            colors: [Color(argb: 0xFF282828), Color(argb: 0xFF0A0A0A)],
                            center: .center,
                            startRadius: 2,
                            endRadius: side * 0.24
                        )
                    )
                    .frame(width: side * 0.46, height: side * 0.46)
                    .overlay(Circle().stroke(Color.white.opacity(0.08), lineWidth: 1))

                Circle()
                    .stroke(Color.white.opacity(0.07), lineWidth: 0.8)
                    .frame(width: side * 0.34, height: side * 0.34)

                Circle()
                    .fill(Color(argb: 0xFF141414))
                    .frame(width: side * 0.08, height: side * 0.08)

                Circle()
                    .fill(colors.accent)
                    .frame(width: max(3, side * 0.032), height: max(3, side * 0.032))
                    .shadow(color: colors.accent.opacity(0.85), radius: side * 0.03)
                    .offset(x: side * 0.33, y: 0)
            }
        }
    }
}

struct DefaultFlutedWallpaperView: View {
    var body: some View {
        ZStack {
            Color(argb: 0xFF050709)

            LinearGradient(
                colors: [
                    Color(argb: 0xFF283742).opacity(0.55),
                    Color(argb: 0xFF0A0C0F),
                    Color(argb: 0xFF030304)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [.clear, Color(argb: 0xFF8FB4CA).opacity(0.45), .clear],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(height: 110)
                .rotationEffect(.degrees(-28))
                .blur(radius: 26)
                .offset(y: -40)

            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [.clear, Color(argb: 0xFFD32F2F).opacity(0.32), .clear],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(height: 70)
                .rotationEffect(.degrees(-28))
                .blur(radius: 24)
                .offset(x: 30, y: 40)

            Canvas { context, size in
                let step: CGFloat = 10
                var x: CGFloat = 0
                while x < size.width {
                    let rect = CGRect(x: x, y: 0, width: 3, height: size.height * 0.45)
                    context.fill(
                        Path(rect),
                        with: .linearGradient(
                            Gradient(colors: [Color.white.opacity(0.11), Color.clear]),
                            startPoint: CGPoint(x: x, y: 0),
                            endPoint: CGPoint(x: x, y: size.height * 0.45)
                        )
                    )
                    x += step
                }
            }
        }
    }
}

struct TrackArtworkImage: View {
    let url: URL?
    let version: Int

    var body: some View {
        if let url = url,
           url.isFileURL,
           let uiImage = UIImage(contentsOfFile: url.path) {
            Image(uiImage: uiImage)
                .resizable()
                .scaledToFill()
                .id("\(url.path)#\(version)")
        } else {
            DefaultDiscCoverView()
        }
    }
}