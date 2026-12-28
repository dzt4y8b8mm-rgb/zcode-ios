import Foundation

struct Machine: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var platform: String
    var online: Bool
    var version: String?
    var endpoint: String?

    static let empty = Machine(id: "", name: "", platform: "", online: false)
}

struct Workspace: Codable, Identifiable, Hashable {
    var id: String          // workspaceKey
    var path: String
    var label: String
    var kind: String        // local | remote
    var connectionState: String?
}

struct SessionSummary: Codable, Identifiable, Hashable {
    var id: String
    var title: String
    var workspaceKey: String
    var workspaceLabel: String
    var updatedAt: Double
    var status: String?
    var unread: Bool?

    var displayTitle: String {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? "新对话" : t
    }

    var updatedDate: Date { Date(timeIntervalSince1970: updatedAt) }
}

enum MessageRole: String, Codable {
    case user, assistant, system, tool
}

struct ChatMessage: Codable, Identifiable, Hashable {
    var id: String
    var role: MessageRole
    var text: String
    var reasoning: String?
    var createdAt: Double?
    var streaming: Bool?

    var isUser: Bool { role == .user }
}

enum ToolState: String, Codable {
    case scheduled, started, progress, result, error, batch

    var isRunning: Bool { self == .scheduled || self == .started || self == .progress }
}

struct ToolCall: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var summary: String
    var state: ToolState
    var output: String?
    var at: Double

    var iconName: String {
        switch name.lowercased() {
        case "bash", "shell", "terminal": return "terminal"
        case "read", "readfile": return "doc.text"
        case "write", "edit", "multiedit", "apply_patch": return "square.and.pencil"
        case "grep", "search": return "magnifyingglass"
        case "glob", "list": return "folder"
        case "webfetch", "websearch", "fetch": return "globe"
        case "task", "agent": return "person.2"
        default: return "wrench.and.screwdriver"
        }
    }
}

struct PermissionOption: Codable, Hashable, Identifiable {
    var id: String
    var kind: String
    var name: String

    var isAllow: Bool { kind.hasPrefix("allow") }
}

struct PermissionRequest: Codable, Identifiable, Hashable {
    var id: String
    var sessionId: String
    var toolName: String
    var reason: String?
    var detail: String?
    var options: [PermissionOption]
    var at: Double

    var primaryAllow: PermissionOption? { options.first(where: { $0.isAllow }) }
    var primaryDeny: PermissionOption? { options.first(where: { !$0.isAllow }) }
}

struct FileNode: Codable, Identifiable, Hashable {
    var id: String { path }
    var path: String
    var name: String
    var isDirectory: Bool
    var depth: Int
    var size: Int?
}

struct FileContent: Codable, Hashable {
    var path: String
    var text: String
    var truncated: Bool
    var language: String?
}

struct DiffFile: Codable, Identifiable, Hashable {
    var id: String { path }
    var path: String
    var status: String
    var added: Int
    var removed: Int
    var patch: String
}

enum LinkState: Equatable {
    case idle
    case connecting
    case online
    case offline(String)

    var isOnline: Bool { self == .online }
    var label: String {
        switch self {
        case .idle: return "未连接"
        case .connecting: return "连接中"
        case .online: return "在线"
        case .offline(let reason): return reason.isEmpty ? "离线" : reason
        }
    }
}

struct BridgeError: Error, LocalizedError {
    var code: Int?
    var message: String
    var errorDescription: String? { message }
}
