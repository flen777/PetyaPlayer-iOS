import SwiftUI

public enum AccentColorMode: String, CaseIterable, Codable {
    case autoWallpaper = "AUTO_WALLPAPER"
    case autoCover = "AUTO_COVER"
    case manual = "MANUAL"
}

public struct AccentPreset: Identifiable, Equatable {
    public var id: String { hex }
    public let name: String
    public let hex: String
    public let argb: Int
    public let color: Color

    public init(name: String, hex: String, argb: Int) {
        self.name = name
        self.hex = hex
        self.argb = argb
        self.color = Color(argb: argb)
    }
}

public struct AppearanceSettings: Equatable {
    public var wallpaperUri: String?
    public var wallpaperDim: Double
    public var wallpaperBlurDp: Double
    public var colorMode: AccentColorMode
    public var manualAccentArgb: Int
    public var dotMatrixEnabled: Bool
    public var dotMatrixDensity: Double
    public var dotMatrixIntensity: Double
    public var dotMatrixReactToMusic: Bool
    public var visualizerPreset: VisualizerPreset
    public var fadeDurationSec: Double

    public init(
        wallpaperUri: String? = nil,
        wallpaperDim: Double = 0.55,
        wallpaperBlurDp: Double = 12,
        colorMode: AccentColorMode = .autoWallpaper,
        manualAccentArgb: Int = 0xFFFF3B30,
        dotMatrixEnabled: Bool = true,
        dotMatrixDensity: Double = 0.75,
        dotMatrixIntensity: Double = 0.75,
        dotMatrixReactToMusic: Bool = true,
        visualizerPreset: VisualizerPreset = .cornerWave,
        fadeDurationSec: Double = 1.5
    ) {
        self.wallpaperUri = wallpaperUri
        self.wallpaperDim = wallpaperDim
        self.wallpaperBlurDp = wallpaperBlurDp
        self.colorMode = colorMode
        self.manualAccentArgb = manualAccentArgb
        self.dotMatrixEnabled = dotMatrixEnabled
        self.dotMatrixDensity = dotMatrixDensity
        self.dotMatrixIntensity = dotMatrixIntensity
        self.dotMatrixReactToMusic = dotMatrixReactToMusic
        self.visualizerPreset = visualizerPreset
        self.fadeDurationSec = fadeDurationSec
    }
}

public struct DotDeckColors: Equatable {
    public let background: Color
    public let ambientBackdropTint: Color
    public let surface: Color
    public let surfaceElevated: Color
    public let surfaceGlass: Color
    public let accent: Color
    public let accentMuted: Color
    public let onAccent: Color
    public let iconPrimary: Color
    public let iconInactive: Color
    public let textPrimary: Color
    public let textSecondary: Color
    public let borderSubtle: Color
    public let dotColor: Color
    public let dominantExtracted: Color
    public let vibrantExtracted: Color
    public let mutedExtracted: Color
    public let accentArgb: Int

    public static let `default` = DotDeckColors(
        background: Color(argb: 0xFF0A0A0A),
        ambientBackdropTint: Color(argb: 0xFF1A0A0A),
        surface: Color(argb: 0xCC141414),
        surfaceElevated: Color(argb: 0xE61D1D1D),
        surfaceGlass: Color(argb: 0x99121212),
        accent: Color(argb: 0xFFFF3B30),
        accentMuted: Color(argb: 0x33FF3B30),
        onAccent: .white,
        iconPrimary: Color(argb: 0xFFFF3B30),
        iconInactive: Color(argb: 0xB3EAEAEA),
        textPrimary: Color(argb: 0xFFF4F4F2),
        textSecondary: Color(argb: 0xFFA0A09C),
        borderSubtle: Color(argb: 0x28FFFFFF),
        dotColor: Color(argb: 0xFFFF3B30),
        dominantExtracted: Color(argb: 0xFF1A1A1A),
        vibrantExtracted: Color(argb: 0xFFFF3B30),
        mutedExtracted: Color(argb: 0xFF8C8C8C),
        accentArgb: 0xFFFF3B30
    )
}

private struct DotDeckColorsKey: EnvironmentKey {
    static let defaultValue: DotDeckColors = .default
}

public extension EnvironmentValues {
    var dotDeckColors: DotDeckColors {
        get { self[DotDeckColorsKey.self] }
        set { self[DotDeckColorsKey.self] = newValue }
    }
}