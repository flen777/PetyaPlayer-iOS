import Foundation

public struct EqSavedPreferences: Codable, Equatable {
    public var enabled: Bool
    public var presetName: String
    public var bandsCsv: String
    public var bassBoost: Float

    public static let `default` = EqSavedPreferences(
        enabled: false,
        presetName: "FLAT",
        bandsCsv: "0,0,0,0,0",
        bassBoost: 0
    )
}

public final class ThemePreferences {
    private let defaults = UserDefaults.standard

    private enum Keys {
        static let wallpaperUri = "wallpaper_uri"
        static let wallpaperDim = "wallpaper_dim"
        static let wallpaperBlur = "wallpaper_blur_dp"
        static let colorMode = "color_mode"
        static let manualAccentArgb = "manual_accent_argb"
        static let dotEnabled = "dot_matrix_enabled"
        static let dotDensity = "dot_matrix_density"
        static let dotIntensity = "dot_matrix_intensity"
        static let dotReact = "dot_matrix_react_to_music"
        static let visualizerPreset = "visualizer_preset"
        static let fadeDurationSec = "fade_duration_sec"
        static let donorSiteUrl = "donor_site_url"
        static let eqEnabled = "eq_enabled"
        static let eqPreset = "eq_preset"
        static let eqBands = "eq_bands_csv"
        static let eqBass = "eq_bass_boost"
        static let trackSortMode = "track_sort_mode"
        static let groupByLetter = "group_by_letter"
    }

    public init() {}

    public func loadAppearance() -> AppearanceSettings {
        let modeRaw = defaults.string(forKey: Keys.colorMode) ?? AccentColorMode.autoWallpaper.rawValue
        let presetRaw = defaults.string(forKey: Keys.visualizerPreset) ?? VisualizerPreset.cornerWave.rawValue
        let dim = defaults.object(forKey: Keys.wallpaperDim) as? Double ?? 0.55
        let blur = defaults.object(forKey: Keys.wallpaperBlur) as? Double ?? 12.0
        let manual = defaults.object(forKey: Keys.manualAccentArgb) as? Int ?? 0xFFFF3B30
        let dotEnabled = defaults.object(forKey: Keys.dotEnabled) as? Bool ?? true
        let density = defaults.object(forKey: Keys.dotDensity) as? Double ?? 0.75
        let intensity = defaults.object(forKey: Keys.dotIntensity) as? Double ?? 0.75
        let react = defaults.object(forKey: Keys.dotReact) as? Bool ?? true
        let fade = defaults.object(forKey: Keys.fadeDurationSec) as? Double ?? 1.5

        return AppearanceSettings(
            wallpaperUri: defaults.string(forKey: Keys.wallpaperUri)?.nilIfBlank,
            wallpaperDim: min(max(dim, 0), 0.95),
            wallpaperBlurDp: min(max(blur, 0), 30),
            colorMode: AccentColorMode(rawValue: modeRaw) ?? .autoWallpaper,
            manualAccentArgb: manual,
            dotMatrixEnabled: dotEnabled,
            dotMatrixDensity: min(max(density, 0.2), 1.0),
            dotMatrixIntensity: min(max(intensity, 0.1), 1.0),
            dotMatrixReactToMusic: react,
            visualizerPreset: VisualizerPreset(rawValue: presetRaw) ?? .cornerWave,
            fadeDurationSec: min(max(fade, 0), 5.0)
        )
    }

    public func setWallpaperUri(_ uri: String?) {
        if let uri = uri, !uri.isEmpty {
            defaults.set(uri, forKey: Keys.wallpaperUri)
        } else {
            defaults.removeObject(forKey: Keys.wallpaperUri)
        }
    }

    public func setWallpaperDim(_ value: Double) { defaults.set(min(max(value, 0), 0.95), forKey: Keys.wallpaperDim) }
    public func setWallpaperBlur(_ value: Double) { defaults.set(min(max(value, 0), 30), forKey: Keys.wallpaperBlur) }
    public func setColorMode(_ mode: AccentColorMode) { defaults.set(mode.rawValue, forKey: Keys.colorMode) }
    public func setManualAccentArgb(_ argb: Int) {
        defaults.set(argb, forKey: Keys.manualAccentArgb)
        defaults.set(AccentColorMode.manual.rawValue, forKey: Keys.colorMode)
    }
    public func setDotMatrixEnabled(_ enabled: Bool) { defaults.set(enabled, forKey: Keys.dotEnabled) }
    public func setDotMatrixDensity(_ density: Double) { defaults.set(min(max(density, 0.2), 1.0), forKey: Keys.dotDensity) }
    public func setDotMatrixIntensity(_ intensity: Double) { defaults.set(min(max(intensity, 0.1), 1.0), forKey: Keys.dotIntensity) }
    public func setDotMatrixReactToMusic(_ react: Bool) { defaults.set(react, forKey: Keys.dotReact) }
    public func setVisualizerPreset(_ preset: VisualizerPreset) { defaults.set(preset.rawValue, forKey: Keys.visualizerPreset) }
    public func setFadeDurationSec(_ seconds: Double) { defaults.set(min(max(seconds, 0), 5.0), forKey: Keys.fadeDurationSec) }

    public func loadEq() -> EqSavedPreferences {
        EqSavedPreferences(
            enabled: defaults.bool(forKey: Keys.eqEnabled),
            presetName: defaults.string(forKey: Keys.eqPreset) ?? "FLAT",
            bandsCsv: defaults.string(forKey: Keys.eqBands) ?? "0,0,0,0,0",
            bassBoost: defaults.object(forKey: Keys.eqBass) as? Float ?? 0
        )
    }

    public func saveEq(enabled: Bool, presetName: String, bandsCsv: String, bassBoost: Float) {
        defaults.set(enabled, forKey: Keys.eqEnabled)
        defaults.set(presetName, forKey: Keys.eqPreset)
        defaults.set(bandsCsv, forKey: Keys.eqBands)
        defaults.set(min(max(bassBoost, 0), 1), forKey: Keys.eqBass)
    }

    public func loadDonorSiteUrl() -> String { defaults.string(forKey: Keys.donorSiteUrl) ?? "" }
    public func setDonorSiteUrl(_ url: String) { defaults.set(url.trimmingCharacters(in: .whitespacesAndNewlines), forKey: Keys.donorSiteUrl) }

    public func loadTrackSortMode() -> TrackSortMode {
        let raw = defaults.string(forKey: Keys.trackSortMode) ?? TrackSortMode.dateAdded.rawValue
        return TrackSortMode(rawValue: raw) ?? .dateAdded
    }
    public func setTrackSortMode(_ mode: TrackSortMode) { defaults.set(mode.rawValue, forKey: Keys.trackSortMode) }
    public func loadGroupByLetter() -> Bool { defaults.object(forKey: Keys.groupByLetter) as? Bool ?? true }
    public func setGroupByLetter(_ enabled: Bool) { defaults.set(enabled, forKey: Keys.groupByLetter) }
}

private extension String {
    var nilIfBlank: String? {
        trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : self
    }
}