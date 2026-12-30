import Foundation

public struct EmbedArtworkResult {
    public let newArtworkURL: URL
    public let version: Int
    public let embeddedIntoId3: Bool
    public let statusMessage: String
}

public final class Id3ArtworkEmbedder {
    public static var coversDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("covers", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    public init() {}

    public func saveAndEmbedArtwork(track: Track, imageBytes: Data) async throws -> EmbedArtworkResult {
        try await Task.detached(priority: .userInitiated) {
            let cachedCover = Self.coversDirectory.appendingPathComponent("cover_\(track.id).jpg")
            try imageBytes.write(to: cachedCover, options: .atomic)
            let version = Int(Date().timeIntervalSince1970 * 1000)

            let rawPath = track.filePath
            let isMp3 = (rawPath?.lowercased().hasSuffix(".mp3") == true) ||
                track.mimeType.caseInsensitiveCompare("audio/mpeg") == .orderedSame

            guard let filePath = rawPath, !filePath.isEmpty, isMp3 else {
                return EmbedArtworkResult(
                    newArtworkURL: cachedCover,
                    version: version,
                    embeddedIntoId3: false,
                    statusMessage: track.isBuiltInSample
                        ? "Обложка применена к демо-треку (для MP3 вшивается в ID3)"
                        : "Обложка сохранена в PetyaPlayer (ID3-вшивание доступно для MP3)"
                )
            }

            let fileURL = URL(fileURLWithPath: filePath)
            guard FileManager.default.isWritableFile(atPath: filePath) else {
                return EmbedArtworkResult(
                    newArtworkURL: cachedCover,
                    version: version,
                    embeddedIntoId3: false,
                    statusMessage: "Обложка применена в приложении (файл защищён от записи)"
                )
            }

            let embeddedOk = Self.embedApicIntoMp3(
                fileURL: fileURL,
                imageData: imageBytes,
                title: track.title,
                artist: track.artist,
                album: track.album
            )

            return EmbedArtworkResult(
                newArtworkURL: cachedCover,
                version: version,
                embeddedIntoId3: embeddedOk,
                statusMessage: embeddedOk
                    ? "Обложка вшита прямо в ID3-теги MP3!"
                    : "Обложка сохранена в PetyaPlayer (ошибка записи ID3-тега)"
            )
        }.value
    }

    private static func embedApicIntoMp3(
        fileURL: URL,
        imageData: Data,
        title: String,
        artist: String,
        album: String
    ) -> Bool {
        guard let original = try? Data(contentsOf: fileURL), !original.isEmpty else { return false }

        let audioOffset = detectExistingId3v2Size(in: original)
        guard audioOffset < original.count else { return false }
        let audioBody = original.subdata(in: audioOffset..<original.count)

        var framesData = Data()
        if !title.isEmpty { framesData.append(makeTextFrame(id: "TIT2", value: title)) }
        if !artist.isEmpty { framesData.append(makeTextFrame(id: "TPE1", value: artist)) }
        if !album.isEmpty { framesData.append(makeTextFrame(id: "TALB", value: album)) }
        framesData.append(makeApicFrame(imageData: imageData))

        var tag = Data()
        tag.append(contentsOf: [0x49, 0x44, 0x33])
        tag.append(contentsOf: [0x03, 0x00])
        tag.append(0x00)
        tag.append(encodeSyncsafe(framesData.count))
        tag.append(framesData)
        tag.append(audioBody)

        do {
            try tag.write(to: fileURL, options: .atomic)
            return true
        } catch {
            return false
        }
    }

    private static func detectExistingId3v2Size(in data: Data) -> Int {
        guard data.count >= 10 else { return 0 }
        let bytes = [UInt8](data.prefix(10))
        guard bytes[0] == 0x49, bytes[1] == 0x44, bytes[2] == 0x33 else { return 0 }
        let size = (Int(bytes[6] & 0x7F) << 21)
            | (Int(bytes[7] & 0x7F) << 14)
            | (Int(bytes[8] & 0x7F) << 7)
            | Int(bytes[9] & 0x7F)
        let hasFooter = (bytes[5] & 0x10) != 0
        return min(data.count, 10 + size + (hasFooter ? 10 : 0))
    }

    private static func makeTextFrame(id: String, value: String) -> Data {
        var payload = Data([0x01])
        payload.append(contentsOf: [0xFF, 0xFE])
        if let encoded = value.data(using: .utf16LittleEndian) {
            payload.append(encoded)
        }
        var frame = Data(id.utf8.prefix(4))
        frame.append(encodeUInt32BE(UInt32(payload.count)))
        frame.append(contentsOf: [0x00, 0x00])
        frame.append(payload)
        return frame
    }

    private static func makeApicFrame(imageData: Data) -> Data {
        let mime = detectImageMime(imageData)
        var payload = Data([0x00])
        payload.append(Data(mime.utf8))
        payload.append(0x00)
        payload.append(0x03)
        payload.append(0x00)
        payload.append(imageData)

        var frame = Data("APIC".utf8)
        frame.append(encodeUInt32BE(UInt32(payload.count)))
        frame.append(contentsOf: [0x00, 0x00])
        frame.append(payload)
        return frame
    }

    private static func detectImageMime(_ data: Data) -> String {
        if data.count >= 4 {
            let prefix = [UInt8](data.prefix(4))
            if prefix[0] == 0x89 && prefix[1] == 0x50 && prefix[2] == 0x4E && prefix[3] == 0x47 {
                return "image/png"
            }
        }
        return "image/jpeg"
    }

    private static func encodeSyncsafe(_ value: Int) -> Data {
        Data([
            UInt8((value >> 21) & 0x7F),
            UInt8((value >> 14) & 0x7F),
            UInt8((value >> 7) & 0x7F),
            UInt8(value & 0x7F)
        ])
    }

    private static func encodeUInt32BE(_ value: UInt32) -> Data {
        Data([
            UInt8((value >> 24) & 0xFF),
            UInt8((value >> 16) & 0xFF),
            UInt8((value >> 8) & 0xFF),
            UInt8(value & 0xFF)
        ])
    }
}