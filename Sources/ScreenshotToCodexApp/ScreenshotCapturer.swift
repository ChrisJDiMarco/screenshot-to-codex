import ApplicationServices
import Foundation

enum ScreenshotCaptureError: LocalizedError {
    case screenRecordingInactive

    var errorDescription: String? {
        switch self {
        case .screenRecordingInactive:
            return "Screen Recording is not active for this running copy yet. If Screenshot to Codex is already checked in System Settings, quit and reopen the app. Do not remove or reinstall it."
        }
    }
}

enum ScreenshotCapturer {
    static let selectionArguments = ["-x", "-i", "-s"]
    static let videoSelectionArguments = ["-x", "-v", "-V5", "-i", "-Jvideo"]

    static func captureSelection() async throws -> URL {
        try await runScreencapture(arguments: selectionArguments, fileExtension: "png")
    }

    static func recordSelection(seconds: Int = 5) async throws -> URL {
        let arguments = seconds == 5 ? videoSelectionArguments : ["-x", "-v", "-V\(seconds)", "-i", "-Jvideo"]
        return try await runScreencapture(arguments: arguments, fileExtension: "mov")
    }

    private static func runScreencapture(arguments: [String], fileExtension: String) async throws -> URL {
        guard CGPreflightScreenCaptureAccess() else {
            throw ScreenshotCaptureError.screenRecordingInactive
        }

        return try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let url = FileManager.default.temporaryDirectory
                    .appendingPathComponent("screenshot-to-codex-\(UUID().uuidString).\(fileExtension)")
                let process = Process()
                process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
                process.arguments = arguments + [url.path]
                let errorPipe = Pipe()
                process.standardError = errorPipe

                do {
                    try process.run()
                    process.waitUntilExit()
                    guard process.terminationStatus == 0,
                          FileManager.default.fileExists(atPath: url.path) else {
                        let data = errorPipe.fileHandleForReading.readDataToEndOfFile()
                        let message = String(data: data, encoding: .utf8)?
                            .trimmingCharacters(in: .whitespacesAndNewlines)
                        if let message, !message.isEmpty {
                            throw NSError(domain: "Screenshot to Codex", code: Int(process.terminationStatus), userInfo: [
                                NSLocalizedDescriptionKey: message,
                            ])
                        }
                        throw CocoaError(.userCancelled)
                    }
                    continuation.resume(returning: url)
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }
}
