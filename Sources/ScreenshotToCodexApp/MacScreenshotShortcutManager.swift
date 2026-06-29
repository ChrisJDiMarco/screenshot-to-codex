import Foundation

@MainActor
enum MacScreenshotShortcutManager {
    static func enableCodexMode() {
        setShiftCommand4(enabled: true)
        setFloatingThumbnail(enabled: false)
        restartSystemUIServer()
    }

    static func restoreNativeMode() {
        setShiftCommand4(enabled: true)
        setFloatingThumbnail(enabled: true)
        restartSystemUIServer()
    }

    private static func setShiftCommand4(enabled: Bool) {
        let plist = "{ enabled = \(enabled ? 1 : 0); value = { parameters = (52, 21, 1179648); type = standard; }; }"
        run("/usr/bin/defaults", [
            "write",
            "com.apple.symbolichotkeys",
            "AppleSymbolicHotKeys",
            "-dict-add",
            "30",
            plist,
        ])
    }

    private static func setFloatingThumbnail(enabled: Bool) {
        run("/usr/bin/defaults", [
            "write",
            "com.apple.screencapture",
            "show-thumbnail",
            "-bool",
            enabled ? "true" : "false",
        ])
    }

    private static func restartSystemUIServer() {
        run("/usr/bin/killall", ["cfprefsd"])
        run("/usr/bin/killall", ["SystemUIServer"])
    }

    private static func run(_ executable: String, _ arguments: [String]) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        process.standardOutput = Pipe()
        process.standardError = Pipe()
        try? process.run()
        process.waitUntilExit()
    }
}
