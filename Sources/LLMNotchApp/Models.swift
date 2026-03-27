import Foundation

enum AgentSource: String, Codable, CaseIterable {
    case claude
    case codex

    var label: String {
        switch self {
        case .claude:
            return "Claude"
        case .codex:
            return "Codex"
        }
    }
}

enum ReadinessKind: String, Codable {
    case primary
    case subagent

    var label: String {
        switch self {
        case .primary:
            return "Session"
        case .subagent:
            return "Agent"
        }
    }
}

enum SessionActivityStatus: String, Codable {
    case ready
    case inProgress

    var label: String {
        switch self {
        case .ready:
            return "Ready"
        case .inProgress:
            return "Working"
        }
    }
}

struct ReadySession: Identifiable, Hashable {
    let id: String
    let source: AgentSource
    let kind: ReadinessKind
    let status: SessionActivityStatus
    let title: String
    let subtitle: String
    let path: String
    let projectPath: String
    let updatedAt: Date
    let detail: String

    var relativeTime: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .short
        return formatter.localizedString(for: updatedAt, relativeTo: Date())
    }
}
