import Foundation

public enum VisualizerPreset: String, CaseIterable, Identifiable, Codable {
    case cornerWave = "CORNER_WAVE"
    case spectrumBars = "SPECTRUM_BARS"
    case matrixRadar = "MATRIX_RADAR"
    case halftoneField = "HALFTONE_FIELD"

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .cornerWave: return "Волна из угла"
        case .spectrumBars: return "Спектр-эквалайзер"
        case .matrixRadar: return "Радар / Кольцо"
        case .halftoneField: return "Поле точек"
        }
    }

    public var shortLabel: String {
        switch self {
        case .cornerWave: return "Волна"
        case .spectrumBars: return "Спектр"
        case .matrixRadar: return "Кольцо"
        case .halftoneField: return "Поле"
        }
    }
}

public struct WidgetSnapshot: Codable {
    public var title: String
    public var artist: String
    public var isPlaying: Bool
    public var artworkPath: String?
    public var accentArgb: Int
    public var presetRaw: String

    public var preset: VisualizerPreset {
        VisualizerPreset(rawValue: presetRaw) ?? .cornerWave
    }

    public static let empty = WidgetSnapshot(
        title: "",
        artist: "",
        isPlaying: false,
        artworkPath: nil,
        accentArgb: 0xFFFF3B30,
        presetRaw: VisualizerPreset.cornerWave.rawValue
    )
}

public enum WidgetSharedStore {
    public static let appGroupId = "group.com.aistudio.dotdeck.petyaplayer"
    public static let snapshotKey = "petyaplayer_widget_snapshot"

    private static var defaults: UserDefaults {
        UserDefaults(suiteName: appGroupId) ?? .standard
    }

    public static func load() -> WidgetSnapshot {
        guard let data = defaults.data(forKey: snapshotKey),
              let decoded = try? JSONDecoder().decode(WidgetSnapshot.self, from: data) else {
            return .empty
        }
        return decoded
    }

    public static func save(_ snapshot: WidgetSnapshot) {
        if let data = try? JSONEncoder().encode(snapshot) {
            defaults.set(data, forKey: snapshotKey)
        }
    }
}