import Foundation
import SQLite3

actor SessionDetector {
    private let fileManager = FileManager.default
    private let claudeRecencyWindow: TimeInterval = 60 * 60 * 6
    private let codexRecencyWindow: TimeInterval = 60 * 60 * 3

    func fetchReadySessions() async -> [ReadySession] {
        async let claude = fetchClaudeReadySessions()
        async let codex = fetchCodexReadySessions()
        return await claude + codex
    }

    private func fetchClaudeReadySessions() -> [ReadySession] {
        let root = NSString(string: "~/.claude/projects").expandingTildeInPath
        guard let enumerator = fileManager.enumerator(at: URL(fileURLWithPath: root), includingPropertiesForKeys: [.contentModificationDateKey], options: [.skipsHiddenFiles]) else {
            return []
        }

        var sessions: [ReadySession] = []
        let cutoff = Date().addingTimeInterval(-claudeRecencyWindow)

        for case let fileURL as URL in enumerator {
            guard fileURL.pathExtension == "jsonl" else { continue }
            guard !fileURL.path.contains("/subagents/") else { continue }
            guard let modifiedAt = try? fileURL.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate else {
                continue
            }
            guard modifiedAt >= cutoff else { continue }

            if let session = parseClaudeSession(at: fileURL, modifiedAt: modifiedAt) {
                sessions.append(session)
            }
        }

        return sessions
    }

    private func parseClaudeSession(at url: URL, modifiedAt: Date) -> ReadySession? {
        guard let content = try? String(contentsOf: url, encoding: .utf8) else { return nil }

        let lines = content.split(separator: "\n")
        guard !lines.isEmpty else { return nil }

        var lastUserTimestamp: Date?
        var latestAssistantEvent: ClaudeReadyEvent?
        var latestStopSummaryTimestamp: Date?

        for line in lines {
            guard let data = line.data(using: .utf8),
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
            else {
                continue
            }

            guard let timestampString = json["timestamp"] as? String,
                  let timestamp = Self.parseDate(timestampString),
                  let type = json["type"] as? String
            else {
                continue
            }

            if type == "user" {
                lastUserTimestamp = timestamp
                continue
            }

            if type == "system",
               let subtype = json["subtype"] as? String,
               subtype == "stop_hook_summary" {
                latestStopSummaryTimestamp = timestamp
                continue
            }

            guard type == "assistant",
                  let message = json["message"] as? [String: Any]
            else {
                continue
            }

            let stopReason = message["stop_reason"] as? String
            let detail = Self.extractClaudeText(from: message) ?? "Ready for input"
            latestAssistantEvent = ClaudeReadyEvent(
                timestamp: timestamp,
                detail: detail,
                isReady: stopReason == "end_turn"
            )
        }

        guard let latestAssistantEvent else {
            if let lastUserTimestamp {
                return ReadySession(
                    id: "claude:\(url.path)",
                    source: .claude,
                    kind: url.path.contains("/subagents/") ? .subagent : .primary,
                    status: .inProgress,
                    title: url.deletingPathExtension().lastPathComponent,
                    subtitle: projectPathFromClaudeFile(url) ?? url.deletingLastPathComponent().lastPathComponent,
                    path: url.path,
                    projectPath: projectPathFromClaudeFile(url) ?? url.deletingLastPathComponent().lastPathComponent,
                    updatedAt: lastUserTimestamp,
                    detail: "Working on latest prompt"
                )
            }

            return nil
        }

        let isSubagent = url.path.contains("/subagents/")
        let title = isSubagent ? url.deletingPathExtension().lastPathComponent : url.deletingPathExtension().lastPathComponent
        let subtitle = projectPathFromClaudeFile(url) ?? url.deletingLastPathComponent().lastPathComponent
        let status: SessionActivityStatus
        let updatedAt: Date
        let detail: String

        if let latestStopSummaryTimestamp,
           latestStopSummaryTimestamp > latestAssistantEvent.timestamp,
           (lastUserTimestamp == nil || latestStopSummaryTimestamp > lastUserTimestamp!) {
            status = .ready
            updatedAt = latestStopSummaryTimestamp
            detail = latestAssistantEvent.detail
        } else if let lastUserTimestamp, lastUserTimestamp > latestAssistantEvent.timestamp {
            status = .inProgress
            updatedAt = lastUserTimestamp
            detail = "Working on latest prompt"
        } else {
            status = latestAssistantEvent.isReady ? .ready : .inProgress
            updatedAt = latestAssistantEvent.timestamp
            detail = latestAssistantEvent.detail
        }

        return ReadySession(
            id: "claude:\(url.path)",
            source: .claude,
            kind: isSubagent ? .subagent : .primary,
            status: status,
            title: title,
            subtitle: subtitle,
            path: url.path,
            projectPath: subtitle,
            updatedAt: updatedAt,
            detail: detail
        )
    }

    private func fetchCodexReadySessions() -> [ReadySession] {
        let databasePath = NSString(string: "~/.codex/state_5.sqlite").expandingTildeInPath
        var database: OpaquePointer?

        guard sqlite3_open_v2(databasePath, &database, SQLITE_OPEN_READONLY, nil) == SQLITE_OK, let database else {
            return []
        }

        defer { sqlite3_close(database) }

        let cutoffEpoch = Int64(Date().addingTimeInterval(-codexRecencyWindow).timeIntervalSince1970)
        let query = """
        SELECT id, rollout_path, cwd, title, updated_at, agent_nickname, agent_role
        FROM threads
        WHERE archived = 0 AND updated_at >= ?
        ORDER BY updated_at DESC
        LIMIT 100;
        """

        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(database, query, -1, &statement, nil) == SQLITE_OK, let statement else {
            return []
        }

        defer { sqlite3_finalize(statement) }
        sqlite3_bind_int64(statement, 1, cutoffEpoch)

        var sessions: [ReadySession] = []

        while sqlite3_step(statement) == SQLITE_ROW {
            guard
                let id = sqliteColumnText(statement, index: 0),
                let rolloutPath = sqliteColumnText(statement, index: 1),
                let cwd = sqliteColumnText(statement, index: 2),
                let title = sqliteColumnText(statement, index: 3)
            else {
                continue
            }

            let nickname = sqliteColumnText(statement, index: 5)
            let role = sqliteColumnText(statement, index: 6)

            guard let readyEvent = parseCodexRollout(at: rolloutPath) else { continue }

            sessions.append(
                ReadySession(
                    id: "codex:\(id)",
                    source: .codex,
                    kind: nickname == nil ? .primary : .subagent,
                    status: readyEvent.status,
                    title: nickname ?? title,
                    subtitle: role ?? cwd,
                    path: rolloutPath,
                    projectPath: cwd,
                    updatedAt: readyEvent.timestamp,
                    detail: readyEvent.detail
                )
            )
        }

        return sessions
    }

    private func parseCodexRollout(at path: String) -> CodexReadyEvent? {
        guard let content = try? String(contentsOfFile: path, encoding: .utf8) else { return nil }

        let lines = content.split(separator: "\n")
        guard !lines.isEmpty else { return nil }

        var latestTaskStarted: Date?
        var latestTaskComplete: CodexReadyEvent?
        var sawTaskStarted = false

        for line in lines {
            guard let data = line.data(using: .utf8),
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let timestampString = json["timestamp"] as? String,
                  let timestamp = Self.parseDate(timestampString)
            else {
                continue
            }

            if let type = json["type"] as? String, type == "event_msg",
                let payload = json["payload"] as? [String: Any],
               let payloadType = payload["type"] as? String {
                if payloadType == "task_started" {
                    sawTaskStarted = true
                    latestTaskStarted = timestamp
                } else if payloadType == "task_complete" {
                    let detail = (payload["last_agent_message"] as? String)?
                        .split(separator: "\n")
                        .first
                        .map(String.init) ?? "Ready for input"
                    latestTaskComplete = CodexReadyEvent(
                        timestamp: timestamp,
                        status: .ready,
                        detail: detail
                    )
                }
            }
        }

        if let latestTaskComplete {
            if let latestTaskStarted, latestTaskStarted > latestTaskComplete.timestamp {
                return CodexReadyEvent(
                    timestamp: latestTaskStarted,
                    status: .inProgress,
                    detail: "Working on latest prompt"
                )
            }

            return latestTaskComplete
        }

        if let latestTaskStarted, sawTaskStarted {
            return CodexReadyEvent(
                timestamp: latestTaskStarted,
                status: .inProgress,
                detail: "Working on latest prompt"
            )
        }

        return nil
    }

    private func projectPathFromClaudeFile(_ url: URL) -> String? {
        let parts = url.pathComponents
        guard let projectsIndex = parts.firstIndex(of: "projects"), parts.count > projectsIndex + 1 else {
            return nil
        }

        let encoded = parts[projectsIndex + 1]
        if encoded.hasPrefix("-") {
            return encoded
                .split(separator: "-")
                .dropFirst()
                .joined(separator: "/")
        }

        return encoded
    }

    private static func extractClaudeText(from message: [String: Any]) -> String? {
        guard let content = message["content"] as? [[String: Any]] else { return nil }

        for item in content {
            if let text = item["text"] as? String, !text.isEmpty {
                return text.split(separator: "\n").first.map(String.init)
            }
        }

        return nil
    }

    private static func parseDate(_ value: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.date(from: value)
    }
}

private struct ClaudeReadyEvent {
    let timestamp: Date
    let detail: String
    let isReady: Bool
}

private struct CodexReadyEvent {
    let timestamp: Date
    let status: SessionActivityStatus
    let detail: String
}

private func sqliteColumnText(_ statement: OpaquePointer?, index: Int32) -> String? {
    guard let cString = sqlite3_column_text(statement, index) else { return nil }
    return String(cString: cString)
}
