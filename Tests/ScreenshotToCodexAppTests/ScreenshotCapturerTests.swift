import Testing
@testable import ScreenshotToCodexApp

@Test func captureSelectionUsesQuietRegionMode() {
    #expect(ScreenshotCapturer.selectionArguments == ["-x", "-i", "-s"])
}

@Test func videoCaptureUsesQuietRegionMode() {
    #expect(ScreenshotCapturer.videoSelectionArguments == ["-x", "-v", "-V5", "-i", "-Jvideo"])
}

@Test func screenRecordingErrorTellsUserNotToReinstall() {
    let message = ScreenshotCaptureError.screenRecordingInactive.errorDescription ?? ""

    #expect(message.contains("quit and reopen"))
    #expect(message.contains("Do not remove or reinstall"))
}
