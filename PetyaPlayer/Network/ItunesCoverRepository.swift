import Foundation

public final class ItunesCoverRepository {
    private let session: URLSession

    public init(session: URLSession) {
        self.session = session
    }

    public func searchCovers(query: String) async throws -> [CoverArtResult] {
        let cleanQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanQuery.isEmpty else { return [] }

        var components = URLComponents(string: "https://itunes.apple.com/search")!
        components.queryItems = [
            URLQueryItem(name: "term", value: cleanQuery),
            URLQueryItem(name: "entity", value: "song"),
            URLQueryItem(name: "limit", value: "15")
        ]
        guard let url = components.url else { return [] }

        var request = URLRequest(url: url)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("DotDeck-iOS/1.1", forHTTPHeaderField: "User-Agent")

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? -1
            throw NSError(domain: "ItunesCover", code: code, userInfo: [NSLocalizedDescriptionKey: "Ошибка iTunes API: HTTP \(code)"])
        }

        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let items = json?["results"] as? [[String: Any]] ?? []

        var results: [CoverArtResult] = []
        var seen = Set<String>()

        for (index, obj) in items.enumerated() {
            guard let art100 = obj["artworkUrl100"] as? String, !art100.isEmpty else { continue }
            let previewUrl = art100.replacingOccurrences(of: "100x100bb", with: "300x300bb")
            let highResUrl = art100.replacingOccurrences(of: "100x100bb", with: "600x600bb")
            guard seen.insert(highResUrl).inserted else { continue }

            let trackId = (obj["trackId"] as? NSNumber)?.stringValue ?? "\(index)"
            results.append(
                CoverArtResult(
                    id: trackId,
                    trackName: obj["trackName"] as? String ?? "Unknown",
                    artistName: obj["artistName"] as? String ?? "Unknown",
                    collectionName: obj["collectionName"] as? String ?? "",
                    previewUrl: previewUrl,
                    highResUrl: highResUrl
                )
            )
        }
        return results
    }

    public func downloadCoverBytes(imageUrl: String) async throws -> Data {
        guard let url = URL(string: imageUrl) else {
            throw NSError(domain: "ItunesCover", code: -1, userInfo: [NSLocalizedDescriptionKey: "Некорректный URL обложки"])
        }
        var request = URLRequest(url: url)
        request.setValue("DotDeck-iOS/1.1", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode), !data.isEmpty else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? -1
            throw NSError(domain: "ItunesCover", code: code, userInfo: [NSLocalizedDescriptionKey: "Не удалось скачать обложку: HTTP \(code)"])
        }
        return data
    }
}