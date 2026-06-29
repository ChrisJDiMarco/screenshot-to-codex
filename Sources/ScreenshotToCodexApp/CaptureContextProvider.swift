import AppKit
import Foundation
import ScreenshotToCodexCore

struct CaptureContextProvider {
    func current() -> CaptureContext {
        CaptureContext(
            activeApp: NSWorkspace.shared.frontmostApplication?.localizedName ?? "",
            windowTitle: frontmostWindowTitle(),
            gitBranch: gitBranch()
        )
    }

    func suggestedTarget() -> VisibleChatTarget? {
        guard let bundleID = NSWorkspace.shared.frontmostApplication?.bundleIdentifier else { return nil }
        return VisibleChatTarget.allCases.first { $0.bundleIdentifier == bundleID }
    }

    private func frontmostWindowTitle() -> String {
        guard let app = NSWorkspace.shared.frontmostApplication,
              let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else {
            return ""
        }

        return windows.first {
            ($0[kCGWindowOwnerPID as String] as? pid_t) == app.processIdentifier
        }?[kCGWindowName as String] as? String ?? ""
    }

    private func gitBranch() -> String {
        let process = Process()
        let output = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/git")
        process.arguments = ["-C", FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("jarvis").path, "branch", "--show-current"]
        process.standardOutput = output
        process.standardError = Pipe()

        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            return ""
        }

        guard process.terminationStatus == 0 else { return "" }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        return String(data: data, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }
}
