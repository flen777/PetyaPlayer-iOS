import SwiftUI

struct AnimatedHalftoneDotMatrixView: View {
    let isPlaying: Bool
    let audioEnergy: Double
    let beatImpulse: Double
    let beatCount: Int
    let volumeFraction: Double
    let density: Double
    let intensity: Double
    let preset: VisualizerPreset
    let dotColor: Color

    @State private var beatShock: Double = 0
    @State private var lastBeatCount: Int = 0
    @State private var musicPhase: Double = 0
    @State private var smoothReach: Double = 0.55

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
            Canvas { context, size in
                guard size.width > 0 && size.height > 0 else { return }
                let now = timeline.date.timeIntervalSinceReferenceDate
                let idlePhase = (now * (2.0 * .pi / 7.6)).truncatingRemainder(dividingBy: 2.0 * .pi)
                let targetReach = min(max(0.25 + volumeFraction * 0.65, 0.25), 0.90)
                let activeEnergy = isPlaying ? min(max(audioEnergy, 0), 1) : 0
                let activeShock = isPlaying ? beatShock : 0
                let activeBeat = isPlaying ? min(max(beatImpulse, 0), 1) : 0
                let safeDensity = min(max(density, 0.2), 1.0)
                let safeIntensity = min(max(intensity, 0.1), 1.0)

                switch preset {
                case .cornerWave:
                    drawCornerWave(
                        context: context, size: size, dotColor: dotColor,
                        isPlaying: isPlaying, smoothReach: targetReach,
                        idlePhase: idlePhase, musicPhase: musicPhase,
                        activeEnergy: activeEnergy, activeShock: activeShock,
                        activeBeat: activeBeat, safeDensity: safeDensity, safeIntensity: safeIntensity
                    )
                case .spectrumBars:
                    drawSpectrumBars(
                        context: context, size: size, dotColor: dotColor,
                        isPlaying: isPlaying, smoothReach: targetReach,
                        idlePhase: idlePhase, musicPhase: musicPhase,
                        activeEnergy: activeEnergy, activeShock: activeShock,
                        safeDensity: safeDensity, safeIntensity: safeIntensity
                    )
                case .matrixRadar:
                    drawMatrixRadar(
                        context: context, size: size, dotColor: dotColor,
                        isPlaying: isPlaying, smoothReach: targetReach,
                        idlePhase: idlePhase, musicPhase: musicPhase,
                        activeEnergy: activeEnergy, activeShock: activeShock,
                        safeDensity: safeDensity, safeIntensity: safeIntensity
                    )
                case .halftoneField:
                    drawHalftoneField(
                        context: context, size: size, dotColor: dotColor,
                        isPlaying: isPlaying, idlePhase: idlePhase, musicPhase: musicPhase,
                        activeEnergy: activeEnergy, activeShock: activeShock,
                        safeDensity: safeDensity, safeIntensity: safeIntensity
                    )
                }
            }
            .onChange(of: timeline.date) { _ in
                let dt = 1.0 / 30.0
                if isPlaying && beatCount != lastBeatCount {
                    lastBeatCount = beatCount
                    beatShock = min(max(0.65 + beatImpulse * 0.55, 0.65), 1.15)
                } else {
                    beatShock = min(max(beatShock * exp(-dt * 7.8), 0), 1.15)
                }
                if isPlaying {
                    musicPhase = (musicPhase + dt * (2.6 + audioEnergy * 4.5)).truncatingRemainder(dividingBy: 2.0 * .pi)
                }
                let targetReach = min(max(0.25 + volumeFraction * 0.65, 0.25), 0.90)
                smoothReach += (targetReach - smoothReach) * 0.14
            }
        }
        .allowsHitTesting(false)
    }

    private func drawCornerWave(
        context: GraphicsContext, size: CGSize, dotColor: Color,
        isPlaying: Bool, smoothReach: Double, idlePhase: Double, musicPhase: Double,
        activeEnergy: Double, activeShock: Double, activeBeat: Double,
        safeDensity: Double, safeIntensity: Double
    ) {
        let w = Double(size.width)
        let h = Double(size.height)
        let maxDiag = max(hypot(w, h), 1.0)
        let spacing = 16.5 - safeDensity * 6.5
        let maxRadius = spacing * 0.30
        let minRadius = spacing * 0.035

        let cols = Int(w / spacing) + 2
        let rows = Int(h / spacing) + 2
        let offsetX = w - Double(cols - 1) * spacing
        let offsetY = h - Double(rows - 1) * spacing

        let breathe = sin(idlePhase) * (isPlaying ? 0.012 : 0.020)
        let beatExp = activeShock * 0.085 + activeEnergy * 0.045
        let waveReach = min(max(smoothReach + breathe + beatExp, 0.23), 0.96)

        for row in 0..<rows {
            let y = offsetY + Double(row) * spacing
            if y < -spacing || y > h + spacing { continue }
            let dy = y - h

            for col in 0..<cols {
                let x = offsetX + Double(col) * spacing
                if x < -spacing || x > w + spacing { continue }
                let dx = x - w

                let distNorm = hypot(dx, dy) / maxDiag
                if distNorm > waveReach + 0.16 { continue }

                let angle = atan2(-dy, -dx)
                let edgeRipple: Double
                if isPlaying {
                    edgeRipple = (sin(angle * 7 + musicPhase) * 0.014 + cos(angle * 11 - musicPhase * 1.4) * 0.008)
                        * (0.4 + activeEnergy * 0.9 + activeShock * 0.8)
                } else {
                    edgeRipple = sin(angle * 3 + idlePhase) * 0.010
                }

                let localReach = waveReach + edgeRipple
                let distToCrest = distNorm - localReach

                let insideBody: Double
                if distToCrest <= 0 {
                    let depth = min(max(-distToCrest / max(localReach, 0.1), 0), 1)
                    let baseFill = min(max(0.24 + 0.50 * (1.0 - depth * 0.72), 0), 1)
                    let ripple = isPlaying
                        ? (sin(distNorm * 22 - musicPhase * 2.2) * 0.5 + 0.5) * (activeEnergy * 0.22 + activeShock * 0.28)
                        : 0
                    insideBody = min(max(baseFill + ripple, 0), 1)
                } else {
                    insideBody = 0
                }

                let crestWidth = isPlaying ? (0.0045 + activeShock * 0.003) : 0.007
                let crest = exp(-(distToCrest * distToCrest) / crestWidth)
                    * (isPlaying ? (0.80 + activeShock * 0.55 + activeBeat * 0.25) : 0.50)
                let outsideFade = distToCrest > 0 ? min(max(0.16 * exp(-distToCrest * 18), 0), 0.16) : 0

                let energy = min(max(insideBody + crest + outsideFade, 0), 1)
                let radius = minRadius + (maxRadius - minRadius) * energy * safeIntensity
                let alpha = isPlaying
                    ? min(max(0.06 + 0.62 * energy * safeIntensity, 0.03), 0.76)
                    : min(max(0.045 + 0.34 * energy * safeIntensity, 0.03), 0.44)

                if radius > 0.35 {
                    let rect = CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)
                    context.fill(Path(ellipseIn: rect), with: .color(dotColor.opacity(alpha)))
                }
            }
        }
    }

    private func drawSpectrumBars(
        context: GraphicsContext, size: CGSize, dotColor: Color,
        isPlaying: Bool, smoothReach: Double, idlePhase: Double, musicPhase: Double,
        activeEnergy: Double, activeShock: Double, safeDensity: Double, safeIntensity: Double
    ) {
        let w = Double(size.width)
        let h = Double(size.height)
        let colSpacing = 20.0 - safeDensity * 8.0
        let rowSpacing = 16.0 - safeDensity * 5.0
        let cols = max(8, Int(w / colSpacing))
        let maxRows = max(6, Int((h * 0.62) / rowSpacing))
        let startX = (w - Double(cols - 1) * colSpacing) * 0.5
        let dotMaxRadius = min(colSpacing, rowSpacing) * 0.30
        let reachBoost = 0.45 + smoothReach * 0.55

        for c in 0..<cols {
            let normX = Double(c) / Double(max(1, cols - 1))
            let centerArch = max(0, 1.0 - abs(normX - 0.5) * 1.45)
            let baseWave: Double
            if isPlaying {
                let w1 = sin(normX * 14 + musicPhase * 1.8) * 0.5 + 0.5
                let w2 = cos(normX * 23 - musicPhase * 2.5) * 0.5 + 0.5
                let peak = (w1 * 0.6 + w2 * 0.4) * (0.35 + activeEnergy * 0.85 + activeShock * 0.70)
                baseWave = (0.14 + peak * (0.45 + centerArch * 0.55)) * reachBoost
            } else {
                let idle = sin(normX * 6 + idlePhase) * 0.5 + 0.5
                baseWave = (0.08 + idle * 0.16) * reachBoost
            }

            let activeRows = max(1, Int(min(max(baseWave, 0), 1) * Double(maxRows)))
            let x = startX + Double(c) * colSpacing

            for r in 0..<activeRows {
                let y = h - rowSpacing * 0.7 - Double(r) * rowSpacing
                if y < 0 { break }
                let frac = Double(r) / Double(max(1, activeRows))
                let isCap = r == activeRows - 1
                let energy = (isCap && isPlaying) ? 1.0 : (0.35 + 0.55 * (1.0 - frac * 0.6))
                let radius = dotMaxRadius * energy * (0.6 + 0.4 * safeIntensity)
                let alpha = isPlaying
                    ? min(max((isCap ? 0.78 : 0.20 + 0.44 * frac) * safeIntensity, 0.06), 0.82)
                    : min(max((0.12 + 0.22 * frac) * safeIntensity, 0.05), 0.36)
                if radius > 0.35 {
                    let rect = CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)
                    context.fill(Path(ellipseIn: rect), with: .color(dotColor.opacity(alpha)))
                }
            }
        }
    }

    private func drawMatrixRadar(
        context: GraphicsContext, size: CGSize, dotColor: Color,
        isPlaying: Bool, smoothReach: Double, idlePhase: Double, musicPhase: Double,
        activeEnergy: Double, activeShock: Double, safeDensity: Double, safeIntensity: Double
    ) {
        let w = Double(size.width)
        let h = Double(size.height)
        let cx = w * 0.5
        let cy = h * 0.45
        let maxR = max(hypot(w * 0.55, h * 0.55), 1.0)
        let spacing = 18.0 - safeDensity * 6.5
        let maxRadius = spacing * 0.31

        let cols = Int(w / spacing) + 1
        let rows = Int(h / spacing) + 1
        let startX = (w - Double(cols - 1) * spacing) * 0.5
        let startY = (h - Double(rows - 1) * spacing) * 0.5
        let waveSpeed = isPlaying ? musicPhase * 1.9 : idlePhase
        let outerLimit = min(max(0.38 + smoothReach * 0.58 + activeShock * 0.08, 0.35), 1.0)

        for row in 0..<rows {
            let y = startY + Double(row) * spacing
            let dy = y - cy
            for col in 0..<cols {
                let x = startX + Double(col) * spacing
                let dx = x - cx
                let distNorm = hypot(dx, dy) / maxR
                if distNorm > outerLimit + 0.08 { continue }

                let angle = atan2(dy, dx)
                let rings = sin(distNorm * 24 - waveSpeed) * 0.5 + 0.5
                let sweep = sin(angle * 2 - waveSpeed * 0.7) * 0.5 + 0.5
                let ringEnergy = isPlaying
                    ? (rings * 0.72 + sweep * 0.28) * (0.45 + activeEnergy * 0.55 + activeShock * 0.65)
                    : rings * 0.42 + sweep * 0.12

                let fadeOut = min(max(1.0 - (distNorm / outerLimit), 0), 1)
                let energy = min(max(ringEnergy * (0.35 + 0.65 * fadeOut), 0), 1)
                let radius = maxRadius * (0.14 + 0.86 * energy) * safeIntensity
                let alpha = min(max(energy * (isPlaying ? 0.74 : 0.40) * safeIntensity, 0), 0.78)
                if radius > 0.35 && alpha > 0.04 {
                    let rect = CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)
                    context.fill(Path(ellipseIn: rect), with: .color(dotColor.opacity(alpha)))
                }
            }
        }
    }

    private func drawHalftoneField(
        context: GraphicsContext, size: CGSize, dotColor: Color,
        isPlaying: Bool, idlePhase: Double, musicPhase: Double,
        activeEnergy: Double, activeShock: Double, safeDensity: Double, safeIntensity: Double
    ) {
        let w = Double(size.width)
        let h = Double(size.height)
        let spacing = 20.0 - safeDensity * 7.5
        let maxRadius = spacing * 0.28
        let cols = Int(w / spacing) + 1
        let rows = Int(h / spacing) + 1
        let startX = (w - Double(cols - 1) * spacing) * 0.5
        let startY = (h - Double(rows - 1) * spacing) * 0.5
        let phase = isPlaying ? musicPhase : idlePhase

        for row in 0..<rows {
            let y = startY + Double(row) * spacing
            let ny = y / h
            for col in 0..<cols {
                let x = startX + Double(col) * spacing
                let nx = x / w
                let wave = (sin((nx * 5 + ny * 4) * .pi * 0.5 + phase) * 0.5 + 0.5)
                    * (cos((nx * 3 - ny * 6) * 1.1 - phase * 0.8) * 0.5 + 0.5)
                let energy = isPlaying
                    ? min(max(wave * (0.50 + activeEnergy * 0.60 + activeShock * 0.55), 0), 1)
                    : min(max(wave * 0.48, 0), 1)

                let radius = maxRadius * (0.12 + 0.88 * energy) * safeIntensity
                let alpha = min(max((0.03 + 0.56 * energy) * safeIntensity, 0.02), 0.62)
                if radius > 0.35 {
                    let rect = CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)
                    context.fill(Path(ellipseIn: rect), with: .color(dotColor.opacity(alpha)))
                }
            }
        }
    }
}