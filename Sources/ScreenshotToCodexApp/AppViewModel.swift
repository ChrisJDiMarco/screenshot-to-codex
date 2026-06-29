import AppKit
import Foundation
import ScreenshotToCodexCore

@MainActor
final class AppViewModel: ObservableObject {
    private enum DefaultsKey {
        static let visibleChatTarget = "visibleChatTarget"
        static let chatDestinationPrefix = "chatDestination."
    }

    @Published var selectedTarget: VisibleChatTarget {
        didSet {
            guard oldValue != selectedTarget else { return }
            UserDefaults.standard.set(selectedTarget.rawValue, forKey: DefaultsKey.visibleChatTarget)
            refreshDestinations()
        }
    }
    @Published var chatDestinations: [ChatDestination]
    @Published var selectedDestinationID: String
    @Published var selectedPreset: PromptPreset = .custom
    @Published var prompt: String = ""
    @Published var screenshotURL: URL?
    @Published var screenshotImage: NSImage?
    @Published var beforeURL: URL?
    @Published var beforeImage: NSImage?
    @Published var redactions: [NormalizedRedaction] = []
    @Published var isRedacting = false
    @Published var captureContext = CaptureContext()
    @Published var sendEvents: [String] = []
    @Published var statusText: String = "Ready"
    @Published var isSending = false
    @Published var isListening = false

    private let visibleMessenger = VisibleCodexMessenger()
    private let sessionMessenger = SessionMessenger()
    private let contextProvider = CaptureContextProvider()
    private let speech = SpeechTranscriber()

    init() {
        let raw = UserDefaults.standard.string(forKey: DefaultsKey.visibleChatTarget)
        let target = raw.flatMap(VisibleChatTarget.init(rawValue:)) ?? .codex
        let visible = ChatDestination.visible(for: target)
        selectedTarget = target
        chatDestinations = [visible]
        selectedDestinationID = visible.id
    }

    var canSend: Bool {
        screenshotURL != nil
            && !isSending
            && (selectedPreset != .custom || !CodexMessageBuilder.normalizedPrompt(prompt).isEmpty)
    }

    var selectedDestination: ChatDestination {
        chatDestinations.first { $0.id == selectedDestinationID } ?? ChatDestination.visible(for: selectedTarget)
    }

    func prepare(imageURL: URL) {
        screenshotURL = imageURL
        screenshotImage = imageURL.isImageAttachment ? NSImage(contentsOf: imageURL) : nil
        prompt = ""
        redactions = []
        isRedacting = false
        captureContext = contextProvider.current()
        if let target = contextProvider.suggestedTarget() {
            selectedTarget = target
        }
        statusText = "Ready"
        refreshDestinations()
    }

    func send() {
        guard let screenshotURL, canSend else { return }
        let destination = selectedDestination
        let attachments: [URL]
        do {
            attachments = try materializedAttachments(currentURL: screenshotURL)
        } catch {
            statusText = error.localizedDescription
            return
        }
        let cleanPrompt = CodexMessageBuilder.awardPrompt(
            userPrompt: prompt,
            preset: selectedPreset,
            context: captureContext,
            attachments: attachmentContexts(for: attachments),
            redactionCount: redactions.count
        )
        UserDefaults.standard.set(selectedTarget.rawValue, forKey: DefaultsKey.visibleChatTarget)
        UserDefaults.standard.set(destination.id, forKey: destinationDefaultsKey(for: selectedTarget))
        isSending = true
        statusText = destination.isVisibleChat
            ? "Sending to visible \(selectedTarget.displayName) chat..."
            : "Starting send to \(destination.title)..."
        logEvent("Sending \(attachments.count) attachment\(attachments.count == 1 ? "" : "s")")

        Task {
            do {
                if destination.isVisibleChat {
                    try await visibleMessenger.send(target: selectedTarget, attachments: attachments, prompt: cleanPrompt)
                    statusText = "Pasted into \(selectedTarget.displayName) and sent."
                } else {
                    try sessionMessenger.send(destination: destination, attachments: attachments, prompt: cleanPrompt)
                    statusText = "Started sending to \(destination.title)."
                }
                logEvent(statusText)
                isSending = false
            } catch {
                isSending = false
                statusText = error.localizedDescription
                logEvent(statusText)
            }
        }
    }

    func setBeforeFromCurrent() {
        guard let screenshotURL, screenshotURL.isImageAttachment else { return }
        beforeURL = screenshotURL
        beforeImage = screenshotImage
        selectedPreset = .compare
        statusText = "Before screenshot saved. Capture the after screenshot next."
        logEvent("Before saved")
    }

    func clearBefore() {
        beforeURL = nil
        beforeImage = nil
    }

    func addRedaction(_ redaction: NormalizedRedaction) {
        guard redaction.width > 0.01, redaction.height > 0.01 else { return }
        redactions.append(redaction)
        selectedPreset = .bugReport
    }

    func clearRedactions() {
        redactions = []
    }

    func startDictation() {
        guard !isListening else { return }
        toggleDictation()
    }

    func toggleDictation() {
        if isListening {
            speech.stop()
            isListening = false
            return
        }

        Task {
            do {
                isListening = true
                try await speech.start { [weak self] transcript in
                    self?.prompt = transcript
                } onStop: { [weak self] in
                    self?.isListening = false
                }
            } catch {
                isListening = false
                statusText = error.localizedDescription
            }
        }
    }

    private func refreshDestinations() {
        let target = selectedTarget
        let savedID = UserDefaults.standard.string(forKey: destinationDefaultsKey(for: target))

        Task {
            let loaded = await Task.detached {
                ChatDestinationProvider().destinations(for: target)
            }.value

            guard selectedTarget == target else { return }
            chatDestinations = loaded
            if let savedID, loaded.contains(where: { $0.id == savedID }) {
                selectedDestinationID = savedID
            } else {
                selectedDestinationID = ChatDestination.visible(for: target).id
            }
        }
    }

    private func destinationDefaultsKey(for target: VisibleChatTarget) -> String {
        DefaultsKey.chatDestinationPrefix + target.rawValue
    }

    private func materializedAttachments(currentURL: URL) throws -> [URL] {
        let current = currentURL.isImageAttachment
            ? try ImageRedactor.redactedCopy(of: currentURL, redactions: redactions)
            : currentURL
        return [beforeURL, current].compactMap { $0 }
    }

    private func attachmentContexts(for urls: [URL]) -> [AttachmentContext] {
        urls.enumerated().map { index, url in
            let label: String
            if beforeURL == url {
                label = "Before screenshot"
            } else if url.pathExtension.lowercased() == "mov" {
                label = "Screen recording"
            } else {
                label = index == 0 && urls.count == 1 ? "Current screenshot" : "After screenshot"
            }
            return AttachmentContext(label: label, path: url.path)
        }
    }

    private func logEvent(_ text: String) {
        sendEvents.insert(text, at: 0)
        sendEvents = Array(sendEvents.prefix(3))
    }
}

private extension URL {
    var isImageAttachment: Bool {
        ["png", "jpg", "jpeg", "heic"].contains(pathExtension.lowercased())
    }
}
