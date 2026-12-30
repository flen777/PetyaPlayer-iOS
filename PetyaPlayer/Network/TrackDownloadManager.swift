import Combine
import Foundation

@MainActor
public final class TrackDownloadManager: NSObject, ObservableObject {
    @Published public private(set) var tasks: [DownloadTask] = []

    private let onDownloadCompleted: () -> Void
    private var session: URLSession!
    private var activeTaskMap: [Int: (taskId: String, title: String, artist: String, ext: String)] = [:]
    private var lastEmitTime: [String: TimeInterval] = [:]

    public nonisolated static var musicDirectory: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = docs.appendingPathComponent("Music", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    public init(onDownloadCompleted: @escaping () -> Void) {
        self.onDownloadCompleted = onDownloadCompleted
        super.init()
        let config = URLSessionConfiguration.default
        config.httpAdditionalHeaders = ["User-Agent": "DotDeck-iOS/1.1"]
        self.session = URLSession(configuration: config, delegate: self, delegateQueue: nil)
    }

    public func enqueueDownload(title: String, artist: String, urlString: String) {
        let cleanUrl = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: cleanUrl) else { return }

        let taskId = UUID().uuidString
        let safeTitle = title.isEmpty ? "Track" : title
        let safeArtist = artist.isEmpty ? "DotDeck" : artist
        let task = DownloadTask(
            id: taskId,
            title: safeTitle,
            artist: safeArtist,
            url: cleanUrl,
            status: .queued
        )
        tasks.insert(task, at: 0)

        let ext = Self.guessExtension(cleanUrl)
        let request = URLRequest(url: url)
        let downloadTask = session.downloadTask(with: request)
        activeTaskMap[downloadTask.taskIdentifier] = (taskId, safeTitle, safeArtist, ext)
        updateTask(taskId) { $0.status = .downloading }
        downloadTask.resume()
    }

    public func removeTask(id: String) {
        tasks.removeAll { $0.id == id }
    }

    private func updateTask(_ id: String, mutate: (inout DownloadTask) -> Void) {
        guard let idx = tasks.firstIndex(where: { $0.id == id }) else { return }
        var copy = tasks[idx]
        mutate(&copy)
        tasks[idx] = copy
    }

    private static func guessExtension(_ url: String) -> String {
        let clean = url.components(separatedBy: "?").first?.lowercased() ?? url.lowercased()
        if clean.hasSuffix(".m4a") { return "m4a" }
        if clean.hasSuffix(".flac") { return "flac" }
        if clean.hasSuffix(".wav") { return "wav" }
        if clean.hasSuffix(".ogg") { return "ogg" }
        return "mp3"
    }

    private static func sanitizeFilename(_ raw: String) -> String {
        let forbidden = CharacterSet(charactersIn: "\\/:*?\"<>|")
        let cleaned = raw.components(separatedBy: forbidden).joined(separator: "_")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let truncated = String(cleaned.prefix(72))
        return truncated.isEmpty ? "track" : truncated
    }
}

extension TrackDownloadManager: URLSessionDownloadDelegate {
    nonisolated public func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didWriteData bytesWritten: Int64,
        totalBytesWritten: Int64,
        totalBytesExpectedToWrite: Int64
    ) {
        let sessionTaskId = downloadTask.taskIdentifier
        Task { @MainActor [weak self] in
            guard let self = self, let info = self.activeTaskMap[sessionTaskId] else { return }
            let now = Date().timeIntervalSince1970
            let last = self.lastEmitTime[info.taskId] ?? 0
            if now - last > 0.12 || totalBytesWritten == totalBytesExpectedToWrite {
                self.lastEmitTime[info.taskId] = now
                let progress = totalBytesExpectedToWrite > 0
                    ? min(max(Double(totalBytesWritten) / Double(totalBytesExpectedToWrite), 0), 1)
                    : 0.35
                self.updateTask(info.taskId) {
                    $0.progress = progress
                    $0.bytesRead = totalBytesWritten
                    $0.totalBytes = totalBytesExpectedToWrite
                    $0.status = .downloading
                }
            }
        }
    }

    nonisolated public func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didFinishDownloadingTo location: URL
    ) {
        let tempCopy = FileManager.default.temporaryDirectory
            .appendingPathComponent("dl_\(UUID().uuidString).tmp")
        let copied = (try? FileManager.default.copyItem(at: location, to: tempCopy)) != nil
        let sessionTaskId = downloadTask.taskIdentifier
        let statusCode = (downloadTask.response as? HTTPURLResponse)?.statusCode ?? 200

        Task { @MainActor [weak self] in
            guard let self = self, let info = self.activeTaskMap.removeValue(forKey: sessionTaskId) else {
                try? FileManager.default.removeItem(at: tempCopy)
                return
            }
            defer { try? FileManager.default.removeItem(at: tempCopy) }

            guard (200...299).contains(statusCode), copied else {
                self.updateTask(info.taskId) {
                    $0.status = .failed
                    $0.errorMessage = "HTTP \(statusCode)"
                }
                return
            }

            let safeName = Self.sanitizeFilename("\(info.artist) - \(info.title)") + ".\(info.ext)"
            let destURL = Self.musicDirectory.appendingPathComponent(safeName)
            do {
                if FileManager.default.fileExists(atPath: destURL.path) {
                    try FileManager.default.removeItem(at: destURL)
                }
                try FileManager.default.moveItem(at: tempCopy, to: destURL)
                self.updateTask(info.taskId) {
                    $0.status = .completed
                    $0.progress = 1.0
                    $0.savedPath = destURL.path
                }
                self.onDownloadCompleted()
            } catch {
                self.updateTask(info.taskId) {
                    $0.status = .failed
                    $0.errorMessage = error.localizedDescription
                }
            }
        }
    }

    nonisolated public func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        didCompleteWithError error: Error?
    ) {
        guard let error = error else { return }
        let sessionTaskId = task.taskIdentifier
        Task { @MainActor [weak self] in
            guard let self = self, let info = self.activeTaskMap.removeValue(forKey: sessionTaskId) else { return }
            self.updateTask(info.taskId) {
                $0.status = .failed
                $0.errorMessage = error.localizedDescription
            }
        }
    }
}