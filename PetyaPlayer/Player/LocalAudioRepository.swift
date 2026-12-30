import AVFoundation
import CoreMedia
import Foundation
import MediaPlayer

public final class LocalAudioRepository {
    private let supportedExtensions: Set<String> = ["mp3", "m4a", "wav", "flac", "aac", "aiff", "caf"]

    private var demoDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("demo_samples", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private var musicDirectory: URL {
        TrackDownloadManager.musicDirectory
    }

    public init() {}

    public func getCachedCoverURL(trackId: Int64) -> URL {
        Id3ArtworkEmbedder.coversDirectory.appendingPathComponent("cover_\(trackId).jpg")
    }

    public func deleteCachedCover(trackId: Int64) {
        let url = getCachedCoverURL(trackId: trackId)
        try? FileManager.default.removeItem(at: url)
    }

    public func loadDeviceTracks() async -> [Track] {
        var result: [Track] = []
        var seenPaths = Set<String>()

        let folderFiles = (try? FileManager.default.contentsOfDirectory(
            at: musicDirectory,
            includingPropertiesForKeys: [.creationDateKey, .contentModificationDateKey],
            options: [.skipsHiddenFiles]
        )) ?? []

        let sortedFiles = folderFiles.filter { supportedExtensions.contains($0.pathExtension.lowercased()) }
            .sorted { a, b in
                let d1 = (try? a.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? .distantPast
                let d2 = (try? b.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? .distantPast
                return d1 > d2
            }

        for fileURL in sortedFiles {
            seenPaths.insert(fileURL.path)
            let track = await buildTrackFromFile(fileURL: fileURL)
            result.append(track)
        }

        if MPMediaLibrary.authorizationStatus() == .authorized {
            let query = MPMediaQuery.songs()
            if let items = query.items {
                for item in items {
                    guard let assetURL = item.assetURL, !seenPaths.contains(assetURL.path) else { continue }
                    let id = Int64(bitPattern: item.persistentID)
                    let title = (item.title?.isEmpty == false ? item.title : nil) ?? "Без названия"
                    let artist = (item.artist?.isEmpty == false ? item.artist : nil) ?? "Неизвестный"
                    let album = (item.albumTitle?.isEmpty == false ? item.albumTitle : nil) ?? "Local"
                    let durationMs = Int64(item.playbackDuration * 1000)

                    let cachedCover = getCachedCoverURL(trackId: id)
                    let hasCached = Self.nonEmptyFileExists(cachedCover)
                    let artworkVersion = hasCached ? Self.fileModTimestamp(cachedCover) : 0

                    result.append(
                        Track(
                            id: id,
                            title: title,
                            artist: artist,
                            album: album,
                            durationMs: durationMs,
                            contentURL: assetURL,
                            filePath: nil,
                            artworkURL: hasCached ? cachedCover : nil,
                            artworkVersion: artworkVersion,
                            mimeType: "audio/mpeg",
                            isBuiltInSample: false
                        )
                    )
                }
            }
        }

        return result
    }

    public func importAudioFiles(urls: [URL]) async -> Int {
        var imported = 0
        for url in urls {
            let accessed = url.startAccessingSecurityScopedResource()
            defer {
                if accessed { url.stopAccessingSecurityScopedResource() }
            }
            guard supportedExtensions.contains(url.pathExtension.lowercased()) else { continue }
            let destURL = musicDirectory.appendingPathComponent(url.lastPathComponent)
            do {
                if FileManager.default.fileExists(atPath: destURL.path) {
                    try FileManager.default.removeItem(at: destURL)
                }
                try FileManager.default.copyItem(at: url, to: destURL)
                imported += 1
            } catch {
                continue
            }
        }
        return imported
    }

    public func ensureBuiltInSynthSamples() async -> [Track] {
        await Task.detached(priority: .userInitiated) { [weak self] () -> [Track] in
            guard let self = self else { return [] }
            let specs: [(id: Int64, title: String, artist: String, album: String, freq: Double, bpm: Int, sec: Int)] = [
                (-101, "Pulse Matrix 01", "DotDeck Synth", "DEMO_01", 110.0, 120, 12),
                (-102, "Sub Zero Drift", "DotDeck Synth", "DEMO_02", 92.5, 95, 12),
                (-103, "Obsidian Signal", "DotDeck Synth", "DEMO_03", 130.8, 128, 12)
            ]

            return specs.map { spec in
                let fileURL = self.demoDirectory.appendingPathComponent("sample_\(abs(spec.id)).wav")
                if !Self.nonEmptyFileExists(fileURL) {
                    Self.writeAmbientWav(to: fileURL, baseFreq: spec.freq, bpm: spec.bpm, durationSec: spec.sec)
                }
                let cover = self.getCachedCoverURL(trackId: spec.id)
                let hasCover = Self.nonEmptyFileExists(cover)
                return Track(
                    id: spec.id,
                    title: spec.title,
                    artist: spec.artist,
                    album: spec.album,
                    durationMs: Int64(spec.sec * 1000),
                    contentURL: fileURL,
                    filePath: fileURL.path,
                    artworkURL: hasCover ? cover : nil,
                    artworkVersion: hasCover ? Self.fileModTimestamp(cover) : 0,
                    bitrateKbps: 352,
                    sampleRateHz: 22050,
                    mimeType: "audio/wav",
                    isBuiltInSample: true
                )
            }
        }.value
    }

    public func deleteTrack(_ track: Track) -> Bool {
        guard let path = track.filePath else { return false }
        let url = URL(fileURLWithPath: path)
        if !FileManager.default.fileExists(atPath: path) { return true }
        do {
            try FileManager.default.removeItem(at: url)
            deleteCachedCover(trackId: track.id)
            return true
        } catch {
            return false
        }
    }

    public func hasRealArtwork(track: Track) async -> Bool {
        let cached = getCachedCoverURL(trackId: track.id)
        if Self.nonEmptyFileExists(cached) { return true }
        if track.isBuiltInSample { return false }

        let asset = AVURLAsset(url: track.contentURL)
        if let items = try? await asset.load(.commonMetadata) {
            for item in items where item.commonKey == .commonKeyArtwork {
                if let data = try? await item.load(.dataValue), data.count > 100 {
                    return true
                }
            }
        }
        return false
    }

    private func buildTrackFromFile(fileURL: URL) async -> Track {
        let stableId = Self.stableTrackId(for: fileURL.lastPathComponent)
        let asset = AVURLAsset(url: fileURL)

        let rawBaseName = fileURL.deletingPathExtension().lastPathComponent
        let splitParts = rawBaseName.components(separatedBy: " - ")
        var title = splitParts.count >= 2 ? splitParts.dropFirst().joined(separator: " - ").trimmingCharacters(in: .whitespaces) : rawBaseName
        var artist = splitParts.count >= 2 ? splitParts[0].trimmingCharacters(in: .whitespaces) : "Неизвестный"
        var album = "Local"
        var embeddedArtData: Data?

        if let metadata = try? await asset.load(.commonMetadata) {
            for item in metadata {
                switch item.commonKey {
                case .commonKeyTitle?:
                    if let s = try? await item.load(.stringValue), !s.isEmpty { title = s }
                case .commonKeyArtist?:
                    if let s = try? await item.load(.stringValue), !s.isEmpty { artist = s }
                case .commonKeyAlbumName?:
                    if let s = try? await item.load(.stringValue), !s.isEmpty { album = s }
                case .commonKeyArtwork?:
                    if let d = try? await item.load(.dataValue), d.count > 100 { embeddedArtData = d }
                default:
                    break
                }
            }
        }

        let duration = (try? await asset.load(.duration)).map { CMTimeGetSeconds($0) } ?? 0
        let durationMs = duration.isFinite && duration > 0 ? Int64(duration * 1000) : 0

        let coverURL = getCachedCoverURL(trackId: stableId)
        if !Self.nonEmptyFileExists(coverURL), let artData = embeddedArtData {
            try? artData.write(to: coverURL, options: .atomic)
        }
        let hasCover = Self.nonEmptyFileExists(coverURL)
        let ext = fileURL.pathExtension.lowercased()
        let mime: String
        switch ext {
        case "flac": mime = "audio/flac"
        case "m4a", "aac": mime = "audio/mp4"
        case "wav": mime = "audio/wav"
        default: mime = "audio/mpeg"
        }

        return Track(
            id: stableId,
            title: title.isEmpty ? "Без названия" : title,
            artist: artist.isEmpty ? "Неизвестный" : artist,
            album: album,
            durationMs: durationMs,
            contentURL: fileURL,
            filePath: fileURL.path,
            artworkURL: hasCover ? coverURL : nil,
            artworkVersion: hasCover ? Self.fileModTimestamp(coverURL) : 0,
            mimeType: mime,
            isBuiltInSample: false
        )
    }

    private static func stableTrackId(for filename: String) -> Int64 {
        var hash: UInt64 = 5381
        for byte in filename.utf8 {
            hash = ((hash << 5) &+ hash) &+ UInt64(byte)
        }
        return Int64(hash & 0x7FFF_FFFF_FFFF) + 1000
    }

    private static func nonEmptyFileExists(_ url: URL) -> Bool {
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
              let size = attrs[.size] as? NSNumber else { return false }
        return size.int64Value > 100
    }

    private static func fileModTimestamp(_ url: URL) -> Int {
        let attrs = try? FileManager.default.attributesOfItem(atPath: url.path)
        let date = attrs?[.modificationDate] as? Date ?? Date()
        return Int(date.timeIntervalSince1970 * 1000)
    }

    private static func writeAmbientWav(to fileURL: URL, baseFreq: Double, bpm: Int, durationSec: Int) {
        let sampleRate = 22050
        let totalSamples = sampleRate * durationSec
        let dataSize = totalSamples * 2
        var data = Data(capacity: 44 + dataSize)

        func appendUInt32LE(_ v: UInt32) {
            var le = v.littleEndian
            withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
        }
        func appendUInt16LE(_ v: UInt16) {
            var le = v.littleEndian
            withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
        }

        data.append(contentsOf: "RIFF".utf8)
        appendUInt32LE(UInt32(36 + dataSize))
        data.append(contentsOf: "WAVEfmt ".utf8)
        appendUInt32LE(16)
        appendUInt16LE(1)
        appendUInt16LE(1)
        appendUInt32LE(UInt32(sampleRate))
        appendUInt32LE(UInt32(sampleRate * 2))
        appendUInt16LE(2)
        appendUInt16LE(16)
        data.append(contentsOf: "data".utf8)
        appendUInt32LE(UInt32(dataSize))

        let beatLen = 60.0 / Double(bpm)
        let ratios = [1.0, 1.2, 1.5, 1.8]

        for i in 0..<totalSamples {
            let t = Double(i) / Double(sampleRate)
            let beatIdx = Int(t / beatLen)
            let beatPos = t - Double(beatIdx) * beatLen

            let kickEnv = exp(-beatPos * 14.0)
            let kickFreq = 48.0 + 75.0 * exp(-beatPos * 28.0)
            let kick = sin(2.0 * .pi * kickFreq * beatPos) * kickEnv * 0.42

            let stepLen = beatLen / 2.0
            let step = Int(t / stepLen) % ratios.count
            let stepPos = t.truncatingRemainder(dividingBy: stepLen)
            let noteEnv = exp(-stepPos * 6.5) * 0.24
            let noteFreq = baseFreq * 2.0 * ratios[step]
            let note = (sin(2.0 * .pi * noteFreq * t) + 0.3 * sin(4.0 * .pi * noteFreq * t)) * noteEnv

            let fadeIn = min(max(t / 0.4, 0), 1)
            let fadeOut = min(max((Double(durationSec) - t) / 0.6, 0), 1)
            let sample = min(max((kick + note) * fadeIn * fadeOut, -0.98), 0.98)
            appendUInt16LE(UInt16(bitPattern: Int16(sample * 32767.0)))
        }

        try? data.write(to: fileURL, options: .atomic)
    }
}