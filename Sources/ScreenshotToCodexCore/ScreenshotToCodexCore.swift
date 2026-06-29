import Foundation

public struct ScreenshotCandidate: Equatable, Sendable {
    public let url: URL
    public let modifiedAt: Date

    public init(url: URL, modifiedAt: Date) {
        self.url = url
        self.modifiedAt = modifiedAt
    }

    public static func isScreenshotName(_ fileName: String) -> Bool {
        let lower = fileName.lowercased()
        let imageExtension = ["png", "jpg", "jpeg", "heic"].contains((lower as NSString).pathExtension)
        guard imageExtension else { return false }
        return lower.contains("screenshot") || lower.contains("screen shot")
    }
}

public enum CodexMessageBuilder {
    public static func normalizedPrompt(_ prompt: String) -> String {
        prompt.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public static func canSend(prompt: String, imageURL: URL?, threadID: String?) -> Bool {
        !normalizedPrompt(prompt).isEmpty && imageURL != nil && !(threadID ?? "").isEmpty
    }

    public static func canSendVisible(prompt: String, imageURL: URL?) -> Bool {
        !normalizedPrompt(prompt).isEmpty && imageURL != nil
    }

    public static func awardPrompt(
        userPrompt: String,
        preset: PromptPreset,
        context: CaptureContext,
        attachments: [AttachmentContext],
        redactionCount: Int
    ) -> String {
        let clean = normalizedPrompt(userPrompt)
        var lines = [String]()

        if preset != .custom {
            lines.append(preset.instruction)
        }
        if !clean.isEmpty {
            lines.append(clean)
        }
        if !context.isEmpty {
            lines.append("")
            lines.append("Context:")
            lines += context.lines.map { "- \($0)" }
        }
        if !attachments.isEmpty {
            lines.append("")
            lines.append("Attachments:")
            lines += attachments.map { "- \($0.label): \($0.path)" }
        }
        if redactionCount > 0 {
            lines.append("- Redactions applied: \(redactionCount)")
        }

        return lines.joined(separator: "\n")
    }
}

public enum PromptPreset: String, CaseIterable, Codable, Identifiable, Sendable {
    case custom
    case fixUI
    case findBug
    case writeTicket
    case refactor
    case testThis
    case designCritic
    case bugReport
    case compare
    case projectCommand

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .custom: return "Custom"
        case .fixUI: return "Fix UI"
        case .findBug: return "Find Bug"
        case .writeTicket: return "Ticket"
        case .refactor: return "Refactor"
        case .testThis: return "Test"
        case .designCritic: return "Design Critic"
        case .bugReport: return "Bug Report"
        case .compare: return "Compare"
        case .projectCommand: return "Command Center"
        }
    }

    public var instruction: String {
        switch self {
        case .custom:
            return ""
        case .fixUI:
            return "Improve this interface. Be specific about spacing, hierarchy, copy, color, and implementation changes."
        case .findBug:
            return "Find the likely bug shown here. Explain the root cause and the smallest safe fix."
        case .writeTicket:
            return "Turn this into a clear engineering ticket with acceptance criteria and edge cases."
        case .refactor:
            return "Suggest the smallest refactor that improves this without changing behavior."
        case .testThis:
            return "Write focused tests for the behavior shown here, including the failure case."
        case .designCritic:
            return "Critique this design like a senior product designer: hierarchy, spacing, accessibility, visual polish, and what to change first."
        case .bugReport:
            return "Treat this as a bug report. Use the screenshot and context to propose a reproducible issue, likely cause, and fix plan."
        case .compare:
            return "Compare the before and after screenshots. Call out regressions, improvements, and what to fix next."
        case .projectCommand:
            return "Use this as a project command-center update. Summarize what is visible, what changed, and the best next action."
        }
    }
}

public struct CaptureContext: Equatable, Sendable {
    public let activeApp: String
    public let windowTitle: String
    public let gitBranch: String

    public init(activeApp: String = "", windowTitle: String = "", gitBranch: String = "") {
        self.activeApp = activeApp
        self.windowTitle = windowTitle
        self.gitBranch = gitBranch
    }

    public var isEmpty: Bool {
        lines.isEmpty
    }

    public var lines: [String] {
        [
            activeApp.isEmpty ? nil : "Active app: \(activeApp)",
            windowTitle.isEmpty ? nil : "Window: \(windowTitle)",
            gitBranch.isEmpty ? nil : "Git branch: \(gitBranch)",
        ].compactMap { $0 }
    }
}

public struct AttachmentContext: Equatable, Sendable {
    public let label: String
    public let path: String

    public init(label: String, path: String) {
        self.label = label
        self.path = path
    }
}

public struct NormalizedRedaction: Equatable, Identifiable, Sendable {
    public let id: UUID
    public let x: Double
    public let y: Double
    public let width: Double
    public let height: Double

    public init(id: UUID = UUID(), x: Double, y: Double, width: Double, height: Double) {
        self.id = id
        self.x = max(0, min(1, x))
        self.y = max(0, min(1, y))
        self.width = max(0, min(1, width))
        self.height = max(0, min(1, height))
    }
}

public enum VisibleChatTarget: String, CaseIterable, Codable, Identifiable, Sendable {
    case codex
    case claude

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .codex:
            return "Codex"
        case .claude:
            return "Claude Code"
        }
    }

    public var bundleIdentifier: String {
        switch self {
        case .codex:
            return "com.openai.codex"
        case .claude:
            return "com.anthropic.claudefordesktop"
        }
    }
}

public struct ChatDestination: Equatable, Identifiable, Sendable {
    public enum Kind: String, Sendable {
        case visible
        case codexSession
        case claudeSession
    }

    public let id: String
    public let target: VisibleChatTarget
    public let title: String
    public let sessionID: String?
    public let kind: Kind

    public init(id: String, target: VisibleChatTarget, title: String, sessionID: String?, kind: Kind) {
        self.id = id
        self.target = target
        self.title = title
        self.sessionID = sessionID
        self.kind = kind
    }

    public static func visible(for target: VisibleChatTarget) -> ChatDestination {
        ChatDestination(
            id: "visible:\(target.rawValue)",
            target: target,
            title: "Current visible chat",
            sessionID: nil,
            kind: .visible
        )
    }

    public var isVisibleChat: Bool {
        kind == .visible
    }
}

public struct HotkeyModifiers: OptionSet, Sendable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let command = HotkeyModifiers(rawValue: 1 << 0)
    public static let shift = HotkeyModifiers(rawValue: 1 << 1)
    public static let option = HotkeyModifiers(rawValue: 1 << 2)
    public static let control = HotkeyModifiers(rawValue: 1 << 3)
}

public enum ScreenshotHotkey {
    public static let keyCode4: UInt16 = 21

    public static func matchesShiftCommand4(keyCode: UInt16, modifiers: HotkeyModifiers) -> Bool {
        keyCode == keyCode4 && modifiers == [.command, .shift]
    }
}
