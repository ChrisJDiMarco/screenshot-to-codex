import AppKit

@MainActor
private var retainedDelegate: ScreenshotToCodexAppDelegate?

@MainActor
public func runScreenshotToCodexApp() {
    let app = NSApplication.shared
    let delegate = ScreenshotToCodexAppDelegate()
    retainedDelegate = delegate
    app.delegate = delegate
    app.setActivationPolicy(.regular)
    app.run()
}
