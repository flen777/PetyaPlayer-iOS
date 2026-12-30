import AVFoundation
import SwiftUI
import UIKit

final class SystemVolumeObserver: ObservableObject {
    @Published var volume: Double = 0.5
    private var observation: NSKeyValueObservation?

    init() {
        let session = AVAudioSession.sharedInstance()
        self.volume = Double(session.outputVolume)
        self.observation = session.observe(\.outputVolume, options: [.new]) { [weak self] session, _ in
            DispatchQueue.main.async {
                self?.volume = Double(session.outputVolume)
            }
        }
    }
}

struct WallpaperBackdropView<Content: View>: View {
    @Environment(\.dotDeckColors) private var colors
    @StateObject private var volumeObserver = SystemVolumeObserver()

    let settings: AppearanceSettings
    let isPlaying: Bool
    let audioEnergy: Double
    let beatImpulse: Double
    let beatCount: Int
    @ViewBuilder let content: () -> Content

    var body: some View {
        let hasWallpaper = settings.wallpaperUri != nil && !(settings.wallpaperUri ?? "").isEmpty
        let useCoverTint = settings.colorMode == .autoCover

        ZStack {
            colors.background.ignoresSafeArea()

            if hasWallpaper && !useCoverTint {
                Group {
                    if settings.wallpaperUri == ThemeManager.sampleWallpaperUri {
                        DefaultFlutedWallpaperView()
                    } else if let raw = settings.wallpaperUri {
                        let cleanPath = raw.components(separatedBy: "?").first ?? raw
                        if let img = UIImage(contentsOfFile: cleanPath) {
                            Image(uiImage: img)
                                .resizable()
                                .scaledToFill()
                                .id(raw)
                        } else {
                            DefaultFlutedWallpaperView()
                        }
                    }
                }
                .blur(radius: settings.wallpaperBlurDp)
                .ignoresSafeArea()

                LinearGradient(
                    colors: [
                        colors.background.opacity(min(0.96, settings.wallpaperDim * 0.85)),
                        colors.background.opacity(settings.wallpaperDim),
                        colors.background.opacity(min(0.98, settings.wallpaperDim + 0.14))
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()
            } else {
                LinearGradient(
                    colors: [
                        colors.ambientBackdropTint,
                        colors.background.opacity(useCoverTint ? 0.92 : 1.0),
                        colors.background
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .animation(.easeInOut(duration: 0.7), value: colors.accentArgb)
                .ignoresSafeArea()

                if useCoverTint {
                    RadialGradient(
                        colors: [colors.dotColor.opacity(0.20), .clear],
                        center: .center,
                        startRadius: 20,
                        endRadius: 480
                    )
                    .animation(.easeInOut(duration: 0.55), value: colors.accentArgb)
                    .ignoresSafeArea()
                }
            }

            if settings.dotMatrixEnabled {
                AnimatedHalftoneDotMatrixView(
                    isPlaying: isPlaying,
                    audioEnergy: settings.dotMatrixReactToMusic ? audioEnergy : 0,
                    beatImpulse: settings.dotMatrixReactToMusic ? beatImpulse : 0,
                    beatCount: settings.dotMatrixReactToMusic ? beatCount : 0,
                    volumeFraction: volumeObserver.volume,
                    density: settings.dotMatrixDensity,
                    intensity: settings.dotMatrixIntensity,
                    preset: settings.visualizerPreset,
                    dotColor: colors.dotColor
                )
                .ignoresSafeArea()
            }

            content()
        }
    }
}