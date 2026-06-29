import AppKit
import ApplicationServices
import Foundation
import ScreenshotToCodexCore

enum VisibleCodexMessengerError: LocalizedError {
    case accessibilityNotAllowed
    case appNotOpen(VisibleChatTarget)
    case imageNotReadable
    case keyboardEventFailed

    var errorDescription: String? {
        switch self {
        case .accessibilityNotAllowed:
            return "Accessibility is not active for this installed copy. In System Settings > Privacy & Security > Accessibility, remove old Screenshot to Codex entries, add /Applications/Screenshot to Codex.app, then quit and reopen the app."
        case .appNotOpen(let target):
            return "Open \(target.displayName) to the chat you want, then try again."
        case .imageNotReadable:
            return "Could not copy the screenshot."
        case .keyboardEventFailed:
            return "Could not send keystrokes to Codex."
        }
    }
}

@MainActor
struct VisibleCodexMessenger {
    func send(target: VisibleChatTarget, imageURL: URL, prompt: String) async throws {
        try await send(target: target, attachments: [imageURL], prompt: prompt)
    }

    func send(target: VisibleChatTarget, attachments: [URL], prompt: String) async throws {
        guard AXIsProcessTrusted() else {
            throw VisibleCodexMessengerError.accessibilityNotAllowed
        }
        guard !attachments.isEmpty,
              attachments.allSatisfy({ FileManager.default.fileExists(atPath: $0.path) }) else {
            throw VisibleCodexMessengerError.imageNotReadable
        }
        guard let app = NSWorkspace.shared.runningApplications.first(where: { $0.bundleIdentifier == target.bundleIdentifier }) else {
            throw VisibleCodexMessengerError.appNotOpen(target)
        }

        app.activate(options: [.activateAllWindows])
        try await sleep(milliseconds: 600)
        focusTextInput(in: app)
        try await sleep(milliseconds: 150)
        for attachment in attachments {
            try pasteFile(attachment)
            try await sleep(milliseconds: 700)
        }
        try pasteText(prompt)
        try await sleep(milliseconds: 250)
        try pressReturn()
    }

    private func pasteFile(_ url: URL) throws {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        if let image = NSImage(contentsOf: url), pasteboard.writeObjects([image]) {
            try pressKey(9, flags: .maskCommand)
            return
        }
        if pasteboard.writeObjects([url as NSURL]) {
            try pressKey(9, flags: .maskCommand)
            return
        }
        throw VisibleCodexMessengerError.imageNotReadable
    }

    private func pasteText(_ text: String) throws {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        try pressKey(9, flags: .maskCommand)
    }

    private func pressReturn() throws {
        try pressKey(36)
    }

    private func pressKey(_ keyCode: CGKeyCode, flags: CGEventFlags = []) throws {
        guard let source = CGEventSource(stateID: .hidSystemState),
              let down = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true),
              let up = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: false) else {
            throw VisibleCodexMessengerError.keyboardEventFailed
        }
        down.flags = flags
        up.flags = flags
        down.post(tap: .cghidEventTap)
        up.post(tap: .cghidEventTap)
    }

    private func focusTextInput(in app: NSRunningApplication) {
        let appElement = AXUIElementCreateApplication(app.processIdentifier)
        guard let window = copyElementAttribute(appElement, "AXFocusedWindow") else { return }
        _ = focusTextInput(in: window, depth: 0)
    }

    private func focusTextInput(in element: AXUIElement, depth: Int) -> Bool {
        guard depth < 10 else { return false }
        if let role = copyAttribute(element, "AXRole") as? String,
           ["AXTextArea", "AXTextField", "AXComboBox"].contains(role) {
            AXUIElementSetAttributeValue(element, "AXFocused" as CFString, kCFBooleanTrue)
            return true
        }
        guard let children = copyAttribute(element, "AXChildren") as? [AXUIElement] else { return false }
        for child in children.reversed() {
            if focusTextInput(in: child, depth: depth + 1) {
                return true
            }
        }
        return false
    }

    private func copyAttribute(_ element: AXUIElement, _ name: String) -> Any? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else {
            return nil
        }
        return value
    }

    private func copyElementAttribute(_ element: AXUIElement, _ name: String) -> AXUIElement? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success,
              let value,
              CFGetTypeID(value) == AXUIElementGetTypeID() else {
            return nil
        }
        return (value as! AXUIElement)
    }

    private func sleep(milliseconds: UInt64) async throws {
        try await Task.sleep(nanoseconds: milliseconds * 1_000_000)
    }
}
