import Foundation
import ScreenshotToCodexCore

@MainActor
final class ScreenshotWatcher {
    let directory: URL
    private var timer: Timer?
    private var seenPaths = Set<String>()
    private var onNewScreenshot: ((URL) -> Void)?

    init(directory: URL = ScreenshotLocation.current()) {
        self.directory = directory
    }

    func start(onNewScreenshot: @escaping (URL) -> Void) {
        self.onNewScreenshot = onNewScreenshot
        seenPaths = Set(screenshotCandidates().map(\.url.path))
        timer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.poll()
            }
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    func latestScreenshot() -> URL? {
        screenshotCandidates().sorted { $0.modifiedAt > $1.modifiedAt }.first?.url
    }

    private func screenshotCandidates() -> [ScreenshotCandidate] {
        let keys: [URLResourceKey] = [.contentModificationDateKey, .isRegularFileKey, .fileSizeKey]
        guard let urls = try? FileManager.default.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: keys,
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        return urls.compactMap { url in
            guard ScreenshotCandidate.isScreenshotName(url.lastPathComponent),
                  let values = try? url.resourceValues(forKeys: Set(keys)),
                  values.isRegularFile == true,
                  (values.fileSize ?? 0) > 0,
                  let modified = values.contentModificationDate else {
                return nil
            }
            return ScreenshotCandidate(url: url, modifiedAt: modified)
        }
    }

    private func poll() {
        let fresh = screenshotCandidates()
            .filter { !seenPaths.contains($0.url.path) }
            .sorted { $0.modifiedAt > $1.modifiedAt }

        for item in fresh {
            seenPaths.insert(item.url.path)
        }

        guard let newest = fresh.first else { return }
        onNewScreenshot?(newest.url)
    }
}

enum ScreenshotLocation {
    static func current() -> URL {
        if let configured = defaultsScreenshotLocation() {
            return configured
        }
        return FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Desktop")
    }

    private static func defaultsScreenshotLocation() -> URL? {
        let process = Process()
        let output = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/defaults")
        process.arguments = ["read", "com.apple.screencapture", "location"]
        process.standardOutput = output
        process.standardError = Pipe()

        do {
            try process.run()
            process.waitUntilExit()
            guard process.terminationStatus == 0 else { return nil }
            let data = output.fileHandleForReading.readDataToEndOfFile()
            let raw = String(data: data, encoding: .utf8)?
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard let raw, !raw.isEmpty else { return nil }
            let expanded = (raw as NSString).expandingTildeInPath
            return URL(fileURLWithPath: expanded)
        } catch {
            return nil
        }
    }
}
