import SwiftUI
import UIKit

public enum DotDeckColorPalette {
    public static let obsidianBlack = Color(argb: 0xFF0A0A0A)
    public static let graphiteSurface = Color(argb: 0xFF141414)
    public static let carbonElevated = Color(argb: 0xFF1E1E1E)
    public static let signalRed = Color(argb: 0xFFFF3B30)
    public static let offWhite = Color(argb: 0xFFF5F5F2)
    public static let ashGray = Color(argb: 0xFFA6A6A0)

    public static let presets: [AccentPreset] = [
        AccentPreset(name: "SIGNAL RED", hex: "#FF3B30", argb: 0xFFFF3B30),
        AccentPreset(name: "TE ORANGE", hex: "#FF6B00", argb: 0xFFFF6B00),
        AccentPreset(name: "ACID LIME", hex: "#C8FF00", argb: 0xFFC8FF00),
        AccentPreset(name: "PHOSPHOR", hex: "#00E676", argb: 0xFF00E676),
        AccentPreset(name: "ICE CYAN", hex: "#00E5FF", argb: 0xFF00E5FF),
        AccentPreset(name: "AMBER CRT", hex: "#FFB300", argb: 0xFFFFB300),
        AccentPreset(name: "ULTRA WHITE", hex: "#F5F5F2", argb: 0xFFF5F5F2),
        AccentPreset(name: "COBALT", hex: "#4F7CFF", argb: 0xFF4F7CFF)
    ]
}

public extension Color {
    init(argb: Int) {
        let a = Double((argb >> 24) & 0xFF) / 255.0
        let r = Double((argb >> 16) & 0xFF) / 255.0
        let g = Double((argb >> 8) & 0xFF) / 255.0
        let b = Double(argb & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: a)
    }

    init(argb: Int, alphaOverride: Double) {
        let r = Double((argb >> 16) & 0xFF) / 255.0
        let g = Double((argb >> 8) & 0xFF) / 255.0
        let b = Double(argb & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alphaOverride)
    }
}

public extension Int {
    func toHexRgb() -> String {
        String(format: "#%06X", 0xFFFFFF & self)
    }

    var argbLuminance: Double {
        func linearize(_ c: Double) -> Double {
            c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        let r = linearize(Double((self >> 16) & 0xFF) / 255.0)
        let g = linearize(Double((self >> 8) & 0xFF) / 255.0)
        let b = linearize(Double(self & 0xFF) / 255.0)
        return 0.2126 * r + 0.7152 * g + 0.0722 * b
    }

    static func blendARGB(_ from: Int, _ to: Int, ratio: Double) -> Int {
        let t = Swift.max(0, Swift.min(1, ratio))
        let inv = 1.0 - t
        let a = Int(Double((from >> 24) & 0xFF) * inv + Double((to >> 24) & 0xFF) * t)
        let r = Int(Double((from >> 16) & 0xFF) * inv + Double((to >> 16) & 0xFF) * t)
        let g = Int(Double((from >> 8) & 0xFF) * inv + Double((to >> 8) & 0xFF) * t)
        let b = Int(Double(from & 0xFF) * inv + Double(to & 0xFF) * t)
        return ((a & 0xFF) << 24) | ((r & 0xFF) << 16) | ((g & 0xFF) << 8) | (b & 0xFF)
    }

    static func fromHSV(hue: Double, saturation: Double, brightness: Double) -> Int {
        let uiColor = UIColor(
            hue: Swift.max(0, Swift.min(1, hue / 360.0)),
            saturation: Swift.max(0, Swift.min(1, saturation)),
            brightness: Swift.max(0, Swift.min(1, brightness)),
            alpha: 1.0
        )
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        uiColor.getRed(&r, green: &g, blue: &b, alpha: &a)
        return (0xFF << 24)
            | (Int((r * 255).rounded()) << 16)
            | (Int((g * 255).rounded()) << 8)
            | Int((b * 255).rounded())
    }

    func toHSV() -> (hue: Double, saturation: Double, brightness: Double) {
        let uiColor = UIColor(
            red: CGFloat((self >> 16) & 0xFF) / 255.0,
            green: CGFloat((self >> 8) & 0xFF) / 255.0,
            blue: CGFloat(self & 0xFF) / 255.0,
            alpha: 1.0
        )
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        uiColor.getHue(&h, saturation: &s, brightness: &b, alpha: &a)
        return (Double(h) * 360.0, Double(s), Double(b))
    }

    static func parseHexARGB(_ input: String) -> Int? {
        let cleaned = input.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")
            .uppercased()
        guard cleaned.count == 6 || cleaned.count == 8 else { return nil }
        let full = cleaned.count == 6 ? "FF\(cleaned)" : cleaned
        guard let value = UInt32(full, radix: 16) else { return nil }
        return Int(bitPattern: UInt(value))
    }
}