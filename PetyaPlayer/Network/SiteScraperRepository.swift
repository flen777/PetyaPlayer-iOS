import Foundation
import SwiftSoup

public struct SiteScraperConfig {
    public var sourceName: String = "DONOR_SITE"
    public var baseUrl: String = ""
    public var searchUrlTemplate: String = "{base}/search?q={query}"
    public var itemSelector: String = ".track-item, article.track, li.song"
    public var titleSelector: String = ".track-title, .title, h3"
    public var artistSelector: String = ".track-artist, .artist, .author"
    public var durationSelector: String = ".duration, .time"
    public var downloadLinkSelector: String = "a[href$=.mp3], a.download, [data-url]"
    public var coverSelector: String = "img"

    public init(baseUrl: String = "") {
        self.baseUrl = baseUrl
    }
}

public final class SiteScraperRepository {
    private let session: URLSession

    public init(session: URLSession) {
        self.session = session
    }

    public func searchOnDonorSite(query: String, config: SiteScraperConfig) async throws -> [RemoteTrackResult] {
        var cleanBase = config.baseUrl.trimmingCharacters(in: .whitespacesAndNewlines)
        while cleanBase.hasSuffix("/") { cleanBase.removeLast() }
        guard !cleanBase.isEmpty else {
            throw NSError(
                domain: "SiteScraper",
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "Укажите URL сайта-донора в поле выше или в SiteScraperRepository.swift"]
            )
        }

        let safeBase: String
        if cleanBase.hasPrefix("https://") {
            safeBase = cleanBase
        } else if cleanBase.hasPrefix("http://") {
            safeBase = "https://" + cleanBase.dropFirst("http://".count)
        } else {
            safeBase = "https://\(cleanBase)"
        }

        let encoded = query.trimmingCharacters(in: .whitespacesAndNewlines)
            .addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        let targetString = config.searchUrlTemplate
            .replacingOccurrences(of: "{base}", with: safeBase)
            .replacingOccurrences(of: "{query}", with: encoded)

        guard let targetUrl = URL(string: targetString) else {
            throw NSError(domain: "SiteScraper", code: -1, userInfo: [NSLocalizedDescriptionKey: "Некорректный URL поиска"])
        }

        var request = URLRequest(url: targetUrl)
        request.setValue(
            "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1",
            forHTTPHeaderField: "User-Agent"
        )

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? -1
            throw NSError(domain: "SiteScraper", code: code, userInfo: [NSLocalizedDescriptionKey: "Сайт вернул ошибку HTTP \(code)"])
        }

        let html = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) ?? ""
        let doc = try SwiftSoup.parse(html, safeBase)
        let elements = try doc.select(config.itemSelector)

        var results: [RemoteTrackResult] = []
        for (idx, element) in elements.array().enumerated() {
            guard let linkEl = try element.select(config.downloadLinkSelector).first() else { continue }
            var rawHref = (try? linkEl.absUrl("href")) ?? ""
            if rawHref.isEmpty { rawHref = (try? linkEl.absUrl("data-url")) ?? "" }
            if rawHref.isEmpty { rawHref = (try? linkEl.attr("data-url")) ?? "" }
            guard !rawHref.isEmpty else { continue }

            let titleText = ((try? element.select(config.titleSelector).first()?.text()) ?? "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let artistText = ((try? element.select(config.artistSelector).first()?.text()) ?? "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let durationText = ((try? element.select(config.durationSelector).first()?.text()) ?? "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let coverRaw = ((try? element.select(config.coverSelector).first()?.absUrl("src")) ?? "")
                .trimmingCharacters(in: .whitespacesAndNewlines)

            results.append(
                RemoteTrackResult(
                    id: "donor_\(idx)_\(rawHref.hashValue)",
                    title: titleText.isEmpty ? "Track \(idx + 1)" : titleText,
                    artist: artistText.isEmpty ? config.sourceName : artistText,
                    durationText: durationText.isEmpty ? "--:--" : durationText,
                    downloadUrl: rawHref,
                    coverUrl: coverRaw.isEmpty ? nil : coverRaw,
                    sourceLabel: "SOUP"
                )
            )
        }
        return results
    }

    public func searchBuiltInPreviews(query: String) async throws -> [RemoteTrackResult] {
        let clean = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return [] }

        var components = URLComponents(string: "https://itunes.apple.com/search")!
        components.queryItems = [
            URLQueryItem(name: "term", value: clean),
            URLQueryItem(name: "entity", value: "song"),
            URLQueryItem(name: "limit", value: "10")
        ]
        guard let url = components.url else { return [] }

        var request = URLRequest(url: url)
        request.setValue("DotDeck-iOS/1.1", forHTTPHeaderField: "User-Agent")

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? -1
            throw NSError(domain: "SiteScraper", code: code, userInfo: [NSLocalizedDescriptionKey: "Ошибка поиска: HTTP \(code)"])
        }

        let root = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let arr = root?["results"] as? [[String: Any]] ?? []

        var out: [RemoteTrackResult] = []
        for (idx, obj) in arr.enumerated() {
            guard let previewUrl = obj["previewUrl"] as? String, !previewUrl.isEmpty else { continue }
            let art = (obj["artworkUrl100"] as? String ?? "")
                .replacingOccurrences(of: "100x100bb", with: "300x300bb")
            let id = (obj["trackId"] as? NSNumber)?.stringValue ?? "\(idx)"
            out.append(
                RemoteTrackResult(
                    id: "preview_\(id)",
                    title: obj["trackName"] as? String ?? "Unknown",
                    artist: obj["artistName"] as? String ?? "Unknown",
                    durationText: "0:30 PREVIEW",
                    downloadUrl: previewUrl,
                    coverUrl: art.isEmpty ? nil : art,
                    sourceLabel: "PREVIEW"
                )
            )
        }
        return out
    }
}