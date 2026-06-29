import Foundation
import ScreenshotToCodexCore

struct ChatDestinationProvider {
    func destinations(for target: VisibleChatTarget) -> [ChatDestination] {
        let visible = ChatDestination.visible(for: target)
        let sessions: [ChatDestination]

        switch target {
        case .codex:
            sessions = codexSessions()
        case .claude:
            sessions = claudeCodeSessions()
        }

        return [visible] + sessions
    }

    private func codexSessions() -> [ChatDestination] {
        let databaseURL = homeDirectory
            .appendingPathComponent(".codex")
            .appendingPathComponent("state_5.sqlite")
        guard fileManager.fileExists(atPath: databaseURL.path) else { return [] }

        let query = """
        select id, title, cwd
        from threads
        where archived = 0
        order by recency_at_ms desc, updated_at_ms desc
        limit 12;
        """

        let output = runAndCapture(
            executable: URL(fileURLWithPath: "/usr/bin/sqlite3"),
            arguments: ["-tabs", databaseURL.path, query]
        )

        return output
            .split(separator: "\n")
            .compactMap { line in
                let parts = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
                guard let id = parts.first, !id.isEmpty else { return nil }
                let title = cleanTitle(parts.dropFirst().first ?? "")
                let cwd = parts.count > 2 ? parts[2] : ""
                return ChatDestination(
                    id: "codex:\(id)",
                    target: .codex,
                    title: title.isEmpty ? fallbackTitle(from: cwd, id: id) : title,
                    sessionID: id,
                    kind: .codexSession
                )
            }
    }

    private func claudeCodeSessions() -> [ChatDestination] {
        let projectsURL = homeDirectory
            .appendingPathComponent(".claude")
            .appendingPathComponent("projects")
        guard let projectDirectories = try? fileManager.contentsOfDirectory(
            at: projectsURL,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        let files = projectDirectories.flatMap { directory -> [URL] in
            guard (try? directory.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true else {
                return []
            }
            return (try? fileManager.contentsOfDirectory(
                at: directory,
                includingPropertiesForKeys: [.contentModificationDateKey],
                options: [.skipsHiddenFiles]
            ))?
                .filter { $0.pathExtension == "jsonl" } ?? []
        }
        .sorted { lhs, rhs in
            modificationDate(for: lhs) > modificationDate(for: rhs)
        }
        .prefix(12)

        return files.map { fileURL in
            let id = fileURL.deletingPathExtension().lastPathComponent
            let title = latestUserText(in: fileURL)
            return ChatDestination(
                id: "claude:\(id)",
                target: .claude,
                title: title.isEmpty ? "Claude Code session \(id.prefix(8))" : title,
                sessionID: id,
                kind: .claudeSession
            )
        }
    }

    private var homeDirectory: URL {
        fileManager.homeDirectoryForCurrentUser
    }

    private var fileManager: FileManager {
        FileManager.default
    }

    private func modificationDate(for url: URL) -> Date {
        (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
    }

    private func latestUserText(in url: URL) -> String {
        guard let data = try? tailData(url, limit: 128 * 1024),
              let text = String(data: data, encoding: .utf8) else {
            return ""
        }

        for line in text.split(separator: "\n").reversed() {
            guard let data = line.data(using: .utf8),
                  let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  object["type"] as? String == "user",
                  let content = extractContent(from: object) else {
                continue
            }

            let title = cleanTitle(content)
            if !title.isEmpty {
                return title
            }
        }

        return ""
    }

    private func tailData(_ url: URL, limit: UInt64) throws -> Data {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        let size = try fileManager.attributesOfItem(atPath: url.path)[.size] as? UInt64 ?? 0
        if size > limit {
            try handle.seek(toOffset: size - limit)
        }
        return handle.readDataToEndOfFile()
    }

    private func extractContent(from object: [String: Any]) -> String? {
        if let message = object["message"] as? [String: Any] {
            return stringify(message["content"])
        }
        return stringify(object["content"])
    }

    private func stringify(_ value: Any?) -> String? {
        if let text = value as? String {
            return text
        }
        if let parts = value as? [[String: Any]] {
            return parts.compactMap { part in
                part["text"] as? String ?? part["content"] as? String
            }
            .joined(separator: " ")
        }
        return nil
    }

    private func cleanTitle(_ title: String) -> String {
        let collapsed = title
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard collapsed.count > 72 else { return collapsed }
        return String(collapsed.prefix(69)) + "..."
    }

    private func fallbackTitle(from cwd: String, id: String) -> String {
        let name = URL(fileURLWithPath: cwd).lastPathComponent
        return name.isEmpty ? "Codex chat \(id.prefix(8))" : name
    }

    private func runAndCapture(executable: URL, arguments: [String]) -> String {
        let process = Process()
        process.executableURL = executable
        process.arguments = arguments

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = Pipe()

        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            return ""
        }

        guard process.terminationStatus == 0 else { return "" }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        return String(data: data, encoding: .utf8) ?? ""
    }
}
