import SwiftUI
import UIKit

public enum DotDeckTypography {
    private static let dotFontName: String? = {
        ["DotGothic16-Regular", "DotGothic16"].first { UIFont(name: $0, size: 14) != nil }
    }()

    private static let monoFontName: String? = {
        ["JetBrainsMono-Regular", "JetBrainsMonoRoman-Regular", "JetBrains Mono"].first {
            UIFont(name: $0, size: 14) != nil
        }
    }()

    private static let bodyFontName: String? = {
        ["Inter-Regular", "Inter"].first { UIFont(name: $0, size: 14) != nil }
    }()

    public static func dot(_ size: CGFloat) -> Font {
        if let name = dotFontName {
            return .custom(name, size: size)
        }
        return .system(size: size, weight: .bold, design: .monospaced)
    }

    public static func mono(_ size: CGFloat, weight: Font.Weight = .medium) -> Font {
        if let name = monoFontName {
            return .custom(name, size: size).weight(weight)
        }
        return .system(size: size, weight: weight, design: .monospaced)
    }

    public static func body(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        if let name = bodyFontName {
            return .custom(name, size: size).weight(weight)
        }
        return .system(size: size, weight: weight, design: .default)
    }

    public static let displayLarge = dot(42)
    public static let displayMedium = dot(26)
    public static let headlineMedium = mono(22, weight: .bold)
    public static let titleLarge = mono(18, weight: .semibold)
    public static let titleMedium = mono(15, weight: .medium)
    public static let bodyLarge = body(15)
    public static let bodyMedium = body(13)
    public static let labelLarge = mono(12, weight: .semibold)
    public static let labelMedium = mono(11, weight: .medium)
    public static let labelSmall = dot(11)
}