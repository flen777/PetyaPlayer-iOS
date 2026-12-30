import AVFoundation
import Combine
import Foundation

public enum EqPreset: String, CaseIterable, Identifiable {
    case flat = "FLAT"
    case bass = "BASS"
    case vocal = "VOCAL"
    case electro = "ELECTRO"
    case night = "NIGHT"
    case custom = "CUSTOM"

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .flat: return "FLAT"
        case .bass: return "BASS+"
        case .vocal: return "VOCAL"
        case .electro: return "ELECTRO"
        case .night: return "NIGHT"
        case .custom: return "CUSTOM"
        }
    }

    public var normalizedBands: [Float] {
        switch self {
        case .flat: return [0, 0, 0, 0, 0]
        case .bass: return [0.72, 0.45, 0.05, 0.12, 0.25]
        case .vocal: return [-0.20, 0.15, 0.65, 0.45, 0.05]
        case .electro: return [0.60, 0.25, -0.15, 0.35, 0.62]
        case .night: return [0.32, 0.12, -0.25, 0.05, -0.18]
        case .custom: return [0, 0, 0, 0, 0]
        }
    }

    public var bassStrength: Float {
        switch self {
        case .flat: return 0
        case .bass: return 0.72
        case .vocal: return 0.10
        case .electro: return 0.52
        case .night: return 0.38
        case .custom: return 0
        }
    }
}

public struct EqBandInfo: Identifiable, Equatable {
    public var id: Int { index }
    public let index: Int
    public let label: String
    public let frequencyHz: Float
    public var levelNormalized: Float
}

public struct EqualizerState: Equatable {
    public var enabled: Bool = false
    public var activePreset: EqPreset = .flat
    public var bands: [EqBandInfo] = EqBandInfo.defaults
    public var bassBoost: Float = 0
    public var minDbLabel: String = "-15 dB"
    public var maxDbLabel: String = "+15 dB"
    public var isHardwareAttached: Bool = false
}

private extension EqBandInfo {
    static let defaults: [EqBandInfo] = [
        EqBandInfo(index: 0, label: "60", frequencyHz: 60, levelNormalized: 0),
        EqBandInfo(index: 1, label: "230", frequencyHz: 230, levelNormalized: 0),
        EqBandInfo(index: 2, label: "910", frequencyHz: 910, levelNormalized: 0),
        EqBandInfo(index: 3, label: "3.6k", frequencyHz: 3600, levelNormalized: 0),
        EqBandInfo(index: 4, label: "14k", frequencyHz: 14000, levelNormalized: 0)
    ]
}

@MainActor
public final class AudioEffectsBus: ObservableObject {
    public static let shared = AudioEffectsBus()

    @Published public private(set) var state = EqualizerState()

    private weak var eqNode: AVAudioUnitEQ?
    private let maxGainDb: Float = 15.0

    private init() {}

    public func attach(eqNode: AVAudioUnitEQ) {
        self.eqNode = eqNode
        guard eqNode.bands.count >= 6 else { return }

        for (idx, bandInfo) in state.bands.enumerated() {
            let b = eqNode.bands[idx]
            b.filterType = .parametric
            b.frequency = bandInfo.frequencyHz
            b.bandwidth = 1.0
            b.bypass = false
            b.gain = bandInfo.levelNormalized * maxGainDb
        }

        let bassBand = eqNode.bands[5]
        bassBand.filterType = .lowShelf
        bassBand.frequency = 100
        bassBand.bandwidth = 0.8
        bassBand.bypass = false
        bassBand.gain = state.bassBoost * 12.0

        eqNode.bypass = !state.enabled
        state.isHardwareAttached = true
    }

    public func setEnabled(_ enabled: Bool) {
        state.enabled = enabled
        eqNode?.bypass = !enabled
    }

    public func setBandLevel(index: Int, normalized: Float) {
        let clamped = min(max(normalized, -1), 1)
        guard let idx = state.bands.firstIndex(where: { $0.index == index }) else { return }
        state.bands[idx].levelNormalized = clamped
        state.activePreset = .custom
        eqNode?.bands[index].gain = clamped * maxGainDb
    }

    public func applyPreset(_ preset: EqPreset) {
        state.activePreset = preset
        state.enabled = true
        state.bassBoost = preset.bassStrength
        for i in state.bands.indices {
            let val = preset.normalizedBands[min(i, preset.normalizedBands.count - 1)]
            state.bands[i].levelNormalized = val
            eqNode?.bands[i].gain = val * maxGainDb
        }
        eqNode?.bands[5].gain = preset.bassStrength * 12.0
        eqNode?.bypass = false
    }

    public func setBassBoost(_ strength: Float) {
        let clamped = min(max(strength, 0), 1)
        state.bassBoost = clamped
        state.activePreset = .custom
        eqNode?.bands[5].gain = clamped * 12.0
    }

    public func restoreFromPreferences(_ saved: EqSavedPreferences) {
        let preset = EqPreset(rawValue: saved.presetName) ?? .flat
        let parsed = saved.bandsCsv.split(separator: ",").compactMap { Float($0.trimmingCharacters(in: .whitespaces)) }
        for i in state.bands.indices {
            let v = i < parsed.count ? min(max(parsed[i], -1), 1) : 0
            state.bands[i].levelNormalized = v
            eqNode?.bands[i].gain = v * maxGainDb
        }
        state.enabled = saved.enabled
        state.activePreset = preset
        state.bassBoost = min(max(saved.bassBoost, 0), 1)
        eqNode?.bands[5].gain = state.bassBoost * 12.0
        eqNode?.bypass = !saved.enabled
    }

    public func exportBandsCsv() -> String {
        state.bands.map { String(format: "%.2f", $0.levelNormalized) }.joined(separator: ",")
    }
}