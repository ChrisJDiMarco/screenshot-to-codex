import Foundation
import Testing
@testable import ScreenshotToCodexCore

@Test func screenshotNameRecognitionIsNarrow() {
    #expect(ScreenshotCandidate.isScreenshotName("Screenshot 2026-06-29 at 9.03.10 PM.png"))
    #expect(ScreenshotCandidate.isScreenshotName("Screen Shot 2026-06-29 at 9.03.10 PM.heic"))
    #expect(!ScreenshotCandidate.isScreenshotName("vacation.png"))
    #expect(!ScreenshotCandidate.isScreenshotName("Screenshot notes.txt"))
}

@Test func sendRequiresPromptImageAndThread() {
    let image = URL(fileURLWithPath: "/tmp/shot.png")

    #expect(CodexMessageBuilder.canSend(prompt: " fix this", imageURL: image, threadID: "abc"))
    #expect(!CodexMessageBuilder.canSend(prompt: "   ", imageURL: image, threadID: "abc"))
    #expect(!CodexMessageBuilder.canSend(prompt: "fix", imageURL: nil, threadID: "abc"))
    #expect(!CodexMessageBuilder.canSend(prompt: "fix", imageURL: image, threadID: nil))
}

@Test func visibleSendRequiresPromptAndImageOnly() {
    let image = URL(fileURLWithPath: "/tmp/shot.png")

    #expect(CodexMessageBuilder.canSendVisible(prompt: " fix this", imageURL: image))
    #expect(!CodexMessageBuilder.canSendVisible(prompt: "   ", imageURL: image))
    #expect(!CodexMessageBuilder.canSendVisible(prompt: "fix", imageURL: nil))
}

@Test func visibleChatTargetsKnowTheirBundleIdentifiers() {
    #expect(VisibleChatTarget.codex.bundleIdentifier == "com.openai.codex")
    #expect(VisibleChatTarget.claude.bundleIdentifier == "com.anthropic.claudefordesktop")
    #expect(VisibleChatTarget.allCases.map(\.displayName) == ["Codex", "Claude Code"])
}

@Test func visibleChatDestinationIsStablePerTarget() {
    let codex = ChatDestination.visible(for: .codex)
    let claude = ChatDestination.visible(for: .claude)

    #expect(codex.id == "visible:codex")
    #expect(claude.id == "visible:claude")
    #expect(codex.title == "Current visible chat")
    #expect(codex.isVisibleChat)
}

@Test func awardPromptIncludesPresetContextAndAttachments() {
    let prompt = CodexMessageBuilder.awardPrompt(
        userPrompt: "make this cleaner",
        preset: .designCritic,
        context: CaptureContext(activeApp: "Safari", windowTitle: "Checkout", gitBranch: "main"),
        attachments: [AttachmentContext(label: "Current screenshot", path: "/tmp/shot.png")],
        redactionCount: 2
    )

    #expect(prompt.contains("Critique this design"))
    #expect(prompt.contains("make this cleaner"))
    #expect(prompt.contains("Active app: Safari"))
    #expect(prompt.contains("Current screenshot: /tmp/shot.png"))
    #expect(prompt.contains("Redactions applied: 2"))
}

@Test func normalizedRedactionClampsToUnitSpace() {
    let rect = NormalizedRedaction(x: -1, y: 2, width: 1.5, height: -0.2)

    #expect(rect.x == 0)
    #expect(rect.y == 1)
    #expect(rect.width == 1)
    #expect(rect.height == 0)
}

@Test func hotkeyMatchesOnlyShiftCommand4() {
    #expect(ScreenshotHotkey.matchesShiftCommand4(keyCode: 21, modifiers: [.command, .shift]))
    #expect(!ScreenshotHotkey.matchesShiftCommand4(keyCode: 20, modifiers: [.command, .shift]))
    #expect(!ScreenshotHotkey.matchesShiftCommand4(keyCode: 21, modifiers: [.command]))
    #expect(!ScreenshotHotkey.matchesShiftCommand4(keyCode: 21, modifiers: [.command, .shift, .option]))
}
