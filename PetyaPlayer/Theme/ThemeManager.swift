import Combine
import CoreGraphics
import Foundation
import SwiftUI
import UIKit
import WidgetKit

@MainActor
public final class ThemeManager: ObservableObject {
    public static let sampleWallpaperUri = "sample://default"
    private static let wallpaperFilename = "custom_wallpaper.jpg"
    private nonisolated static let defaultAccent = 0xFFFF3B30
    private nonisolated static let defaultDominant = 0xFF1A1A1A
    private nonisolated static let defaultMuted = 0xFF8C8C8C

    @Published public private(set) var settings: AppearanceSettings
    @Published public private(set) var colors: DotDeckColors

    private let preferences: ThemePreferences
    private var wallpaperDominant = ThemeManager.defaultDominant
    private var wallpaperVibrant = ThemeManager.defaultAccent
    private var wallpaperMuted = ThemeManager.defaultMuted
    private var coverDominant = ThemeManager.defaultDominant
    private var coverVibrant = ThemeManager.defaultAccent
    private var coverMuted = ThemeManager.defaultMuted
    private var lastAnalyzedCoverKey: String?

    public init(preferences: ThemePreferences) {
        self.preferences = preferences
        let initial = preferences.loadAppearance()
        self.settings = initial
        self.colors = Self.buildColors(settings: initial, dominant: Self.defaultDominant, vibrant: Self.defaultAccent, muted: Self.defaultMuted, fromCover: false)
        analyzeWallpaperIfNeeded(initial.wallpaperUri)
    }

    public static var wallpaperFileURL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent(wallpaperFilename)
    }

    public func onCurrentTrackArtworkChanged(url: URL?, version: Int) {
        let key = url.map { "\($0.path)#\(version)" }
        guard key != lastAnalyzedCoverKey else { return }
        lastAnalyzedCoverKey = key
        Task.detached(priority: .utility) { [weak self] in
            let extracted = Self.extractPalette(from: url)
            await MainActor.run { [weak self] in
                guard let self = self else { return }
                self.coverDominant = extracted.dominant
                self.coverVibrant = extracted.vibrant
                self.coverMuted = extracted.muted
                self.rebuildColors()
            }
        }
    }

    public func saveCustomWallpaperData(_ data: Data) async -> Bool {
        let destURL = Self.wallpaperFileURL
        let saved = await Task.detached(priority: .userInitiated) { () -> Bool in
            guard let image = UIImage(data: data) else { return false }
            let resized = Self.downscaleImage(image, maxDimension: 1800)
            guard let jpeg = resized.jpegData(compressionQuality: 0.88) else { return false }
            do {
                try jpeg.write(to: destURL, options: .atomic)
                return true
            } catch { return false }
        }.value
        guard saved else { return false }
        let stored = "\(destURL.path)?t=\(Int(Date().timeIntervalSince1970 * 1000))"
        settings.wallpaperUri = stored
        settings.colorMode = .autoWallpaper
        preferences.setWallpaperUri(stored)
        preferences.setColorMode(.autoWallpaper)
        analyzeWallpaperIfNeeded(stored)
        return true
    }

    public func applySampleWallpaper() {
        settings.wallpaperUri = Self.sampleWallpaperUri
        settings.colorMode = .autoWallpaper
        preferences.setWallpaperUri(Self.sampleWallpaperUri)
        preferences.setColorMode(.autoWallpaper)
        wallpaperDominant = 0xFF101920
        wallpaperVibrant = 0xFFE53935
        wallpaperMuted = 0xFF607D8B
        rebuildColors()
    }

    public func resetToPureBlack() {
        settings.wallpaperUri = nil
        preferences.setWallpaperUri(nil)
        wallpaperDominant = Self.defaultDominant
        wallpaperVibrant = Self.defaultAccent
        wallpaperMuted = Self.defaultMuted
        rebuildColors()
    }

    public func updateDim(_ value: Double) { let v = min(max(value, 0), 0.95); settings.wallpaperDim = v; preferences.setWallpaperDim(v) }
    public func updateBlur(_ value: Double) { let v = min(max(value, 0), 30); settings.wallpaperBlurDp = v; preferences.setWallpaperBlur(v) }
    public func setColorMode(_ mode: AccentColorMode) { settings.colorMode = mode; preferences.setColorMode(mode); rebuildColors() }
    public func toggleCoverDynamicColor() { setColorMode(settings.colorMode == .autoCover ? .autoWallpaper : .autoCover) }
    public func setManualAccentArgb(_ argb: Int) { settings.manualAccentArgb = argb; settings.colorMode = .manual; preferences.setManualAccentArgb(argb); rebuildColors() }
    @discardableResult
    public func setManualAccentHex(_ hexInput: String) -> Bool { guard let argb = Int.parseHexARGB(hexInput) else { return false }; setManualAccentArgb(argb); return true }
    public func setDotMatrixEnabled(_ enabled: Bool) { settings.dotMatrixEnabled = enabled; preferences.setDotMatrixEnabled(enabled) }
    public func updateDotMatrixDensity(_ density: Double) { let v = min(max(density, 0.2), 1.0); settings.dotMatrixDensity = v; preferences.setDotMatrixDensity(v) }
    public func updateDotMatrixIntensity(_ intensity: Double) { let v = min(max(intensity, 0.1), 1.0); settings.dotMatrixIntensity = v; preferences.setDotMatrixIntensity(v) }
    public func setDotMatrixReactToMusic(_ react: Bool) { settings.dotMatrixReactToMusic = react; preferences.setDotMatrixReactToMusic(react) }
    public func setVisualizerPreset(_ preset: VisualizerPreset) { settings.visualizerPreset = preset; preferences.setVisualizerPreset(preset); syncWidgetAppearance() }
    public func cycleVisualizerPreset() { let all = VisualizerPreset.allCases; setVisualizerPreset(all[((all.firstIndex(of: settings.visualizerPreset) ?? 0) + 1) % all.count]) }
    public func setFadeDurationSec(_ seconds: Double) { let v = min(max(seconds, 0), 5.0); settings.fadeDurationSec = v; preferences.setFadeDurationSec(v) }

    private func analyzeWallpaperIfNeeded(_ rawUri: String?) {
        guard let rawUri = rawUri, !rawUri.isEmpty else { rebuildColors(); return }
        if rawUri == Self.sampleWallpaperUri {
            wallpaperDominant = 0xFF101920; wallpaperVibrant = 0xFFE53935; wallpaperMuted = 0xFF607D8B
            rebuildColors(); return
        }
        let cleanPath = rawUri.components(separatedBy: "?").first ?? rawUri
        let fileURL = URL(fileURLWithPath: cleanPath)
        Task.detached(priority: .utility) { [weak self] in
            let extracted = Self.extractPalette(from: fileURL)
            await MainActor.run { [weak self] in
                guard let self = self else { return }
                self.wallpaperDominant = extracted.dominant
                self.wallpaperVibrant = extracted.vibrant
                self.wallpaperMuted = extracted.muted
                self.rebuildColors()
            }
        }
    }

    private func rebuildColors() {
        let useCover = settings.colorMode == .autoCover
        colors = Self.buildColors(settings: settings, dominant: useCover ? coverDominant : wallpaperDominant, vibrant: useCover ? coverVibrant : wallpaperVibrant, muted: useCover ? coverMuted : wallpaperMuted, fromCover: useCover)
        syncWidgetAppearance()
    }

    private func syncWidgetAppearance() {
        var snapshot = WidgetSharedStore.load()
        snapshot.accentArgb = colors.accentArgb
        snapshot.presetRaw = settings.visualizerPreset.rawValue
        WidgetSharedStore.save(snapshot)
        WidgetCenter.shared.reloadAllTimelines()
    }

    private static func buildColors(settings: AppearanceSettings, dominant: Int, vibrant: Int, muted: Int, fromCover: Bool) -> DotDeckColors {
        let hasWallpaper = settings.wallpaperUri != nil && !(settings.wallpaperUri ?? "").isEmpty
        let chosenArgb: Int
        switch settings.colorMode {
        case .autoCover: chosenArgb = vibrant
        case .autoWallpaper: chosenArgb = hasWallpaper ? vibrant : defaultAccent
        case .manual: chosenArgb = settings.manualAccentArgb
        }
        let accent = Color(argb: chosenArgb)
        let onAccent = chosenArgb.argbLuminance > 0.52 ? Color(argb: 0xFF0A0A0A) : .white
        let ambientTint = Color(argb: Int.blendARGB(0xFF0A0A0A, fromCover ? dominant : chosenArgb, ratio: fromCover ? 0.42 : 0.14))
        return DotDeckColors(
            background: Color(argb: 0xFF0A0A0A),
            ambientBackdropTint: ambientTint,
            surface: (hasWallpaper || fromCover) ? Color(argb: 0xB8111111) : Color(argb: 0xFF131313),
            surfaceElevated: (hasWallpaper || fromCover) ? Color(argb: 0xDC191919) : Color(argb: 0xFF1B1B1B),
            surfaceGlass: (hasWallpaper || fromCover) ? Color(argb: 0x9A101010) : Color(argb: 0xE8121212),
            accent: accent,
            accentMuted: Color(argb: chosenArgb, alphaOverride: 0.22),
            onAccent: onAccent,
            iconPrimary: accent,
            iconInactive: Color(argb: 0xB8E6E6E2),
            textPrimary: Color(argb: 0xFFF5F5F2),
            textSecondary: Color(argb: 0xFFA6A6A0),
            borderSubtle: (fromCover || hasWallpaper) ? Color(argb: chosenArgb, alphaOverride: 0.20) : Color(argb: 0x22FFFFFF),
            dotColor: accent,
            dominantExtracted: Color(argb: dominant),
            vibrantExtracted: Color(argb: vibrant),
            mutedExtracted: Color(argb: muted),
            accentArgb: chosenArgb
        )
    }

    private struct ExtractedPalette { let dominant: Int; let vibrant: Int; let muted: Int }

    private nonisolated static func extractPalette(from url: URL?) -> ExtractedPalette {
        guard let url = url,
              let data = try? Data(contentsOf: URL(fileURLWithPath: url.path)),
              let uiImage = UIImage(data: data),
              let cgImage = uiImage.cgImage else {
            return ExtractedPalette(dominant: defaultDominant, vibrant: defaultAccent, muted: defaultMuted)
        }
        let size = 40
        var pixels = [UInt8](repeating: 0, count: size * size * 4)
        guard let ctx = CGContext(data: &pixels, width: size, height: size, bitsPerComponent: 8, bytesPerRow: size * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            return ExtractedPalette(dominant: defaultDominant, vibrant: defaultAccent, muted: defaultMuted)
        }
        ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: size, height: size))
        var buckets: [Int: (count: Int, r: Int, g: Int, b: Int)] = [:]
        for i in stride(from: 0, to: pixels.count, by: 4) where pixels[i + 3] > 128 {
            let r = Int(pixels[i]), g = Int(pixels[i + 1]), b = Int(pixels[i + 2])
            let key = ((r >> 4) << 8) | ((g >> 4) << 4) | (b >> 4)
            var e = buckets[key] ?? (0, 0, 0, 0)
            e.count += 1; e.r += r; e.g += g; e.b += b; buckets[key] = e
        }
        guard !buckets.isEmpty else { return ExtractedPalette(dominant: defaultDominant, vibrant: defaultAccent, muted: defaultMuted) }
        let avgColors = buckets.values.map { e -> (count: Int, argb: Int, sat: Double, bri: Double) in
            let argb = (0xFF << 24) | ((e.r / e.count) << 16) | ((e.g / e.count) << 8) | (e.b / e.count)
            let hsv = argb.toHSV()
            return (e.count, argb, hsv.saturation, hsv.brightness)
        }
        let dominant = avgColors.max(by: { $0.count < $1.count })?.argb ?? defaultDominant
        let vibrantRaw = avgColors.filter { $0.bri > 0.22 && $0.sat > 0.18 }.max(by: { ($0.sat * Double($0.count)) < ($1.sat * Double($1.count)) })?.argb ?? dominant
        let muted = avgColors.filter { $0.sat <= 0.45 && $0.bri >= 0.25 && $0.bri <= 0.78 }.max(by: { $0.count < $1.count })?.argb ?? defaultMuted
        return ExtractedPalette(dominant: dominant, vibrant: boostReadabilityOnDark(vibrantRaw), muted: muted)
    }

    private nonisolated static func boostReadabilityOnDark(_ argb: Int) -> Int {
        var hsv = argb.toHSV()
        if hsv.brightness < 0.62 { hsv.brightness = 0.72 }
        if hsv.saturation >= 0.08 && hsv.saturation <= 0.45 { hsv.saturation = 0.65 }
        return Int.fromHSV(hue: hsv.hue, saturation: hsv.saturation, brightness: hsv.brightness)
    }

    private nonisolated static func downscaleImage(_ image: UIImage, maxDimension: CGFloat) -> UIImage {
        let maxSide = max(image.size.width, image.size.height)
        guard maxSide > maxDimension else { return image }
        let ratio = maxDimension / maxSide
        let newSize = CGSize(width: image.size.width * ratio, height: image.size.height * ratio)
        return UIGraphicsImageRenderer(size: newSize).image { _ in image.draw(in: CGRect(origin: .zero, size: newSize)) }
    }
}