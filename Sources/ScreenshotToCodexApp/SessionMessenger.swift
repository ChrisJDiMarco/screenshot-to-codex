import Foundation
import ScreenshotToCodexCore

enum SessionMessengerError: LocalizedError {
    case missingSession
    case missingExecutable(String)
    case launchFailed(String)

    var errorDescription: String? {
        switch self {
        case .missingSession:
            return "That chat is missing its session id."
        case .missingExecutable(let name):
            return "Could not find \(name) on this Mac."
        case .launchFailed(let name):
            return "Could not start \(name)."
        }
    }
}

struct SessionMessenger {
    func send(destination: ChatDestination, imageURL: URL, prompt: String) throws {
        try send(destination: destination, attachments: [imageURL], prompt: prompt)
    }

    func send(destination: ChatDestination, attachments: [URL], prompt: String) throws {
        guard let sessionID = destination.sessionID else {
            throw SessionMessengerError.missingSession
        }

        switch destination.kind {
        case .visible:
            throw SessionMessengerError.missingSession
        case .codexSession:
            let executable = try ExecutableLocator.find("codex")
            let imageArguments = attachments
                .filter(\.isCodexImage)
                .flatMap { ["-i", $0.path] }
            try launch(
                executable: executable,
                arguments: [
                    "exec",
                    "resume",
                    "--skip-git-repo-check",
                ] + imageArguments + [
                    sessionID,
                    prompt
                ],
                name: "Codex"
            )
        case .claudeSession:
            let executable = try ExecutableLocator.find("claude")
            let promptWithImagePath = """
            \(prompt)

            Attachment paths:
            \(attachments.map(\.path).joined(separator: "\n"))
            """
            try launch(
                executable: executable,
                arguments: [
                    "-p",
                    "--resume",
                    sessionID,
                    promptWithImagePath
                ],
                name: "Claude Code"
            )
        }
    }

    private func launch(executable: URL, arguments: [String], name: String) throws {
        let process = Process()
        process.executableURL = executable
        process.arguments = arguments
        process.currentDirectoryURL = FileManager.default.homeDirectoryForCurrentUser
        process.environment = environment(for: executable)

        let output = try FileHandle(forWritingTo: URL(fileURLWithPath: "/dev/null"))
        let errorHandle = try FileHandle(forWritingTo: URL(fileURLWithPath: "/dev/null"))
        process.standardOutput = output
        process.standardError = errorHandle
        process.terminationHandler = { _ in
            try? output.close()
            try? errorHandle.close()
        }

        do {
            try process.run()
        } catch {
            try? output.close()
            try? errorHandle.close()
            throw SessionMessengerError.launchFailed(name)
        }
    }

    private func environment(for executable: URL) -> [String: String] {
        var environment = ProcessInfo.processInfo.environment
        let extraPath = [
            executable.deletingLastPathComponent().path,
            "/usr/local/bin",
            "/opt/homebrew/bin",
            "/usr/bin",
            "/bin",
            "/usr/sbin",
            "/sbin"
        ]
        environment["PATH"] = (extraPath + [(environment["PATH"] ?? "")]).joined(separator: ":")
        return environment
    }
}

private extension URL {
    var isCodexImage: Bool {
        ["png", "jpg", "jpeg", "heic"].contains(pathExtension.lowercased())
    }
}

enum ExecutableLocator {
    static func find(_ name: String) throws -> URL {
        for candidate in candidates(for: name) where FileManager.default.isExecutableFile(atPath: candidate.path) {
            return candidate
        }

        if let shellPath = shellLookup(name), FileManager.default.isExecutableFile(atPath: shellPath) {
            return URL(fileURLWithPath: shellPath)
        }

        throw SessionMessengerError.missingExecutable(name)
    }

    private static func candidates(for name: String) -> [URL] {
        let home = FileManager.default.homeDirectoryForCurrentUser
        var paths = [
            "/usr/local/bin/\(name)",
            "/opt/homebrew/bin/\(name)",
            "/usr/bin/\(name)"
        ]

        let nvmURL = home.appendingPathComponent(".nvm/versions/node")
        if let versions = try? FileManager.default.contentsOfDirectory(at: nvmURL, includingPropertiesForKeys: nil) {
            paths += versions.map { $0.appendingPathComponent("bin/\(name)").path }
        }

        return paths.map(URL.init(fileURLWithPath:))
    }

    private static func shellLookup(_ name: String) -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/zsh")
        process.arguments = ["-lc", "command -v \(name)"]

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = Pipe()

        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            return nil
        }

        guard process.terminationStatus == 0 else { return nil }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        return String(data: data, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
