import AppKit
import SwiftUI

@MainActor
final class ScreenshotToCodexAppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private enum DefaultsKey {
        static let overrideShiftCommand4 = "overrideShiftCommand4"
    }
    private static let menuDismissalDelay: UInt64 = 300_000_000

    private let viewModel = AppViewModel()
    private let watcher = ScreenshotWatcher()
    private var statusItem: NSStatusItem?
    private var panel: NSPanel?

    func applicationDidFinishLaunching(_ notification: Notification) {
        installStatusItem()
        applyHotkeyPreference()
        watcher.start { [weak self] url in
            Task { @MainActor in
                self?.openOverlay(for: url)
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        if UserDefaults.standard.bool(forKey: DefaultsKey.overrideShiftCommand4) {
            MacScreenshotShortcutManager.restoreNativeMode()
        }
        watcher.stop()
    }

    private func installStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.image = NSImage(systemSymbolName: "camera.viewfinder", accessibilityDescription: "Screenshot to Codex")
        item.button?.title = " Codex Shot"

        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        statusItem = item
        refreshMenu()
    }

    func menuWillOpen(_ menu: NSMenu) {
        refreshMenu()
    }

    private func refreshMenu() {
        guard let menu = statusItem?.menu else { return }
        menu.removeAllItems()
        menu.addItem(disabledItem("Watching: \(watcher.directory.path)"))
        menu.addItem(.separator())
        menu.addItem(actionItem("Capture Selection", #selector(captureSelection), "s"))
        menu.addItem(actionItem("Capture + Dictate", #selector(captureAndDictate), "d"))
        menu.addItem(actionItem("Record 5s Clip", #selector(recordFiveSecondClip), "r"))
        menu.addItem(actionItem("Open Latest Screenshot", #selector(openLatestScreenshot), "o"))
        let hotkeyItem = actionItem("Use Shift+Command+4 for Codex Mode", #selector(toggleShiftCommand4Override))
        hotkeyItem.state = UserDefaults.standard.bool(forKey: DefaultsKey.overrideShiftCommand4) ? .on : .off
        menu.addItem(hotkeyItem)
        menu.addItem(actionItem("Open Accessibility Settings", #selector(openAccessibilitySettings)))
        menu.addItem(actionItem("Open Screen Recording Settings", #selector(openScreenRecordingSettings)))
        menu.addItem(.separator())
        menu.addItem(actionItem("Quit", #selector(quit), "q"))
    }

    @objc private func captureSelection() {
        startCaptureSelection(after: Self.menuDismissalDelay, dictate: false)
    }

    @objc private func captureAndDictate() {
        startCaptureSelection(after: Self.menuDismissalDelay, dictate: true)
    }

    @objc private func recordFiveSecondClip() {
        Task {
            do {
                try? await Task.sleep(nanoseconds: Self.menuDismissalDelay)
                let url = try await ScreenshotCapturer.recordSelection()
                await MainActor.run { openOverlay(for: url) }
            } catch {
                if isUserCancelledCapture(error) {
                    return
                }
                await MainActor.run { showError(error.localizedDescription) }
            }
        }
    }

    private func startCaptureSelection(after delay: UInt64, dictate: Bool) {
        Task {
            do {
                if delay > 0 {
                    try? await Task.sleep(nanoseconds: delay)
                }
                let url = try await ScreenshotCapturer.captureSelection()
                await MainActor.run { openOverlay(for: url, startDictation: dictate) }
            } catch {
                if isUserCancelledCapture(error) {
                    return
                }
                await MainActor.run { showError(error.localizedDescription) }
            }
        }
    }

    @objc private func openLatestScreenshot() {
        guard let url = watcher.latestScreenshot() else {
            showError("No recent screenshots found.")
            return
        }
        openOverlay(for: url)
    }

    @objc private func toggleShiftCommand4Override() {
        let next = !UserDefaults.standard.bool(forKey: DefaultsKey.overrideShiftCommand4)
        UserDefaults.standard.set(next, forKey: DefaultsKey.overrideShiftCommand4)
        applyHotkeyPreference()
        refreshMenu()
    }

    @objc private func openAccessibilitySettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") else {
            return
        }
        NSWorkspace.shared.open(url)
    }

    @objc private func openScreenRecordingSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") else {
            return
        }
        NSWorkspace.shared.open(url)
    }

    private func applyHotkeyPreference() {
        if UserDefaults.standard.bool(forKey: DefaultsKey.overrideShiftCommand4) {
            MacScreenshotShortcutManager.enableCodexMode()
        } else {
            MacScreenshotShortcutManager.restoreNativeMode()
        }
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }

    private func openOverlay(for url: URL, startDictation: Bool = false) {
        viewModel.prepare(imageURL: url)
        if panel == nil {
            let controller = NSHostingController(rootView: OverlayView(viewModel: viewModel) { [weak self] in
                self?.panel?.orderOut(nil)
            } onSend: { [weak self] in
                self?.panel?.orderOut(nil)
            })
            let newPanel = NSPanel(
                contentRect: NSRect(x: 0, y: 0, width: 760, height: 680),
                styleMask: [.titled, .closable],
                backing: .buffered,
                defer: false
            )
            newPanel.title = "Screenshot to Codex"
            newPanel.titlebarAppearsTransparent = false
            newPanel.isMovableByWindowBackground = true
            newPanel.isReleasedWhenClosed = false
            newPanel.level = .floating
            newPanel.isFloatingPanel = true
            newPanel.hidesOnDeactivate = false
            newPanel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            newPanel.backgroundColor = .windowBackgroundColor
            newPanel.contentViewController = controller
            panel = newPanel
        }
        NSApp.activate(ignoringOtherApps: true)
        panel?.center()
        panel?.makeKeyAndOrderFront(nil)
        panel?.orderFrontRegardless()
        if startDictation {
            viewModel.startDictation()
        }
    }

    private func showError(_ message: String) {
        let alert = NSAlert()
        alert.messageText = "Screenshot to Codex"
        alert.informativeText = message
        alert.alertStyle = .warning
        alert.runModal()
    }

    private func isUserCancelledCapture(_ error: Error) -> Bool {
        if (error as? CocoaError)?.code == .userCancelled {
            return true
        }
        let nsError = error as NSError
        return nsError.domain == NSCocoaErrorDomain && nsError.code == CocoaError.Code.userCancelled.rawValue
    }

    private func actionItem(_ title: String, _ action: Selector, _ key: String = "") -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        return item
    }

    private func disabledItem(_ title: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.isEnabled = false
        return item
    }
}
