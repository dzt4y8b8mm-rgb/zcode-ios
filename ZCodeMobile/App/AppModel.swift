import Foundation
import SwiftUI
import UIKit

@MainActor
final class AppModel: ObservableObject {
    // 连接
    @Published var link: LinkState = .idle
    @Published var machine: Machine = .empty
    @Published var workspaces: [Workspace] = []
    @Published var sessions: [SessionSummary] = []

    // 对话
    @Published var activeSession: SessionSummary?
    @Published var messages: [ChatMessage] = []
    @Published var tools: [ToolCall] = []
    @Published var permissionRequests: [PermissionRequest] = []
    @Published var isTurnRunning = false
    @Published var draft: String = ""

    // 面板
    @Published var files: [FileNode] = []
    @Published var openFile: FileContent?
    @Published var diffs: [DiffFile] = []
    @Published var terminalLines: [String] = []

    // 界面
    @Published var drawerOpen = false
    @Published var showConnect = false
    @Published var toast: String?
    @Published var alertMessage: String?

    let client = BridgeClient()
    private var endpoint: String = ""
    private var pairToken: String = ""
    private var retryCount = 0
    private var retryTask: Task<Void, Never>?

    private let defaults = UserDefaults.standard
    private let account = "default"

    init() {
        client.onEvent = { [weak self] event in
            Task { @MainActor in self?.handle(event) }
        }
        ZLog.info("app", "启动，已配对=" + String(hasPairing))
    }

    // MARK: - 配置

    var savedEndpoint: String { defaults.string(forKey: "endpoint") ?? "" }
    var hasPairing: Bool { !savedEndpoint.isEmpty && Vault.token(account: account) != nil }
    var endpointLabel: String { endpoint.isEmpty ? savedEndpoint : endpoint }
    var workspaceLabel: String { workspaces.first?.label ?? "" }

    func clearPairing() {
        retryTask?.cancel()
        client.disconnect()
        Vault.delete(account: account)
        defaults.removeObject(forKey: "endpoint")
        endpoint = ""
        pairToken = ""
        link = .idle
        machine = .empty
        sessions = []
        messages = []
        tools = []
        activeSession = nil
        ZLog.info("pair", "已清除配对")
    }

    /// 接受 ws://、wss://、http(s):// 或 zcode://pair?endpoint=...&token=...
    func applyPairing(link raw: String) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        ZLog.info("pair", "收到配对输入 " + String(trimmed.count) + " 字符")

        if isOfficialRemote(trimmed) {
            ZLog.warn("pair", "识别为官方远控码，已拒绝")
            alertMessage = "扫到的是 ZCode 官方的远控二维码。\n\n本版连的是电脑上桥接服务，需要扫桥接窗口里显示的那张二维码（或者手动填地址和令牌）。"
            return
        }

        var host = trimmed
        var token = ""

        if trimmed.lowercased().hasPrefix("zcode://") {
            let replaced = trimmed.replacingOccurrences(of: "zcode://", with: "https://")
            if let comps = URLComponents(string: replaced) {
                let items = comps.queryItems ?? []
                token = items.first(where: { $0.name == "token" })?.value ?? ""
                if let ep = items.first(where: { $0.name == "endpoint" })?.value {
                    host = ep
                } else {
                    host = (comps.host ?? "") + ":" + String(comps.port ?? 8787)
                }
            }
        } else if let comps = URLComponents(string: trimmed) {
            token = comps.queryItems?.first(where: { $0.name == "token" })?.value ?? ""
            var rebuilt = comps.host ?? ""
            if let port = comps.port { rebuilt += ":" + String(port) }
            host = rebuilt.isEmpty ? trimmed : rebuilt
        }

        guard !host.isEmpty else {
            ZLog.error("pair", "链接解析失败")
            alertMessage = "这个链接解析不出来。请粘贴桥接窗口里那条完整的 ws:// 地址。"
            return
        }

        endpoint = host
        defaults.set(host, forKey: "endpoint")
        if !token.isEmpty {
            pairToken = token
            Vault.save(token: token, account: account)
        } else {
            pairToken = Vault.token(account: account) ?? ""
        }
        ZLog.info("pair", "解析出地址 " + host + "，令牌=" + (pairToken.isEmpty ? "无" : "有"))
        retryCount = 0
        connect()
    }

    private func isOfficialRemote(_ text: String) -> Bool {
        let lower = text.lowercased()
        return lower.contains("zcode.z.ai") || lower.contains("/remote/")
    }

    // MARK: - 连接

    func connect() {
        let host = endpoint.isEmpty ? savedEndpoint : endpoint
        guard !host.isEmpty else { showConnect = true; return }
        let token = pairToken.isEmpty ? (Vault.token(account: account) ?? "") : pairToken
        endpoint = host
        pairToken = token

        guard let url = webSocketURL(host: host) else {
            link = .offline("地址无效")
            ZLog.error("net", "地址无效 " + host)
            alertMessage = "地址格式不对：" + host + "。应该是 192.168.x.x:8787 这种。"
            return
        }

        retryTask?.cancel()
        link = .connecting
        ZLog.info("net", "连接 " + host + "（第 " + String(retryCount + 1) + " 次）")
        client.connect(url: url, token: token, clientName: UIDevice.current.name)
        Task { await self.refreshState() }
    }

    private func webSocketURL(host: String) -> URL? {
        var base = host
        if base.hasPrefix("http://") { base = "ws://" + base.dropFirst(7) }
        if base.hasPrefix("https://") { base = "wss://" + base.dropFirst(8) }
        if !base.hasPrefix("ws://") && !base.hasPrefix("wss://") { base = "ws://" + base }
        guard var comps = URLComponents(string: base) else { return nil }
        comps.path = "/zcode"
        return comps.url
    }

    private func scheduleReconnect(_ reason: String) {
        link = .offline(reason)
        retryTask?.cancel()
        retryCount += 1

        if retryCount > 3 {
            let host = endpoint.isEmpty ? savedEndpoint : endpoint
            retryCount = 0
            retryTask = nil
            ZLog.error("net", "重连放弃: " + reason)
            alertMessage = "连不上电脑（" + host + "）。\n\n请确认：\n1. 电脑上桥接窗口还开着\n2. 手机和电脑在同一网络\n3. 地址里的 IP 没变"
            return
        }

        let base = min(0.5 * pow(2, Double(retryCount - 1)), 10)
        let delay = base * Double.random(in: 0.85...1.15)
        ZLog.warn("net", "第 " + String(retryCount) + " 次重连，等 " + String(format: "%.1f", delay) + "s")
        retryTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            guard !Task.isCancelled else { return }
            self?.connect()
        }
    }

    func disconnect() {
        retryTask?.cancel()
        client.disconnect()
        link = .idle
        machine = .empty
        sessions = []
        messages = []
        tools = []
        activeSession = nil
    }

    // MARK: - 状态

    func refreshState() async {
        do {
            let raw = try await client.request("state")
            applyState(raw as? [String: Any] ?? [:])
            link = .online
            retryCount = 0
            ZLog.info("net", "state 正常: " + machine.name)
        } catch {
            ZLog.warn("net", "state 失败: " + error.localizedDescription)
            if link != .online { scheduleReconnect("连接失败") }
        }
    }

    private func applyState(_ dict: [String: Any]) {
        if let m = dict["machine"] as? [String: Any] {
            machine = Machine(
                id: m["id"] as? String ?? "",
                name: m["name"] as? String ?? "电脑",
                platform: m["platform"] as? String ?? "",
                online: m["online"] as? Bool ?? true,
                version: m["version"] as? String,
                endpoint: endpoint
            )
        }
        if let list = dict["workspaces"] as? [[String: Any]] {
            workspaces = list.map {
                Workspace(
                    id: $0["id"] as? String ?? $0["path"] as? String ?? "",
                    path: $0["path"] as? String ?? "",
                    label: $0["label"] as? String ?? ($0["path"] as? String ?? ""),
                    kind: $0["kind"] as? String ?? "local",
                    connectionState: $0["connectionState"] as? String
                )
            }
        }
        if let list = dict["sessions"] as? [[String: Any]] {
            sessions = list.compactMap(parseSession)
        }
    }

    private func parseSession(_ d: [String: Any]) -> SessionSummary? {
        guard let id = d["id"] as? String else { return nil }
        let updated = (d["updatedAt"] as? Double) ?? (d["updatedAt"] as? Int).map(Double.init) ?? Date().timeIntervalSince1970
        return SessionSummary(
            id: id,
            title: d["title"] as? String ?? "",
            workspaceKey: d["workspaceKey"] as? String ?? workspaces.first?.id ?? "",
            workspaceLabel: d["workspaceLabel"] as? String ?? (d["workspacePath"] as? String ?? ""),
            updatedAt: updated,
            status: d["status"] as? String,
            unread: d["unread"] as? Bool
        )
    }

    // MARK: - 会话

    func loadSessions() async {
        do {
            let raw = try await client.request("sessions.list", ["workspaceKey": workspaces.first?.id ?? ""])
            if let dict = raw as? [String: Any], let list = dict["sessions"] as? [[String: Any]] {
                sessions = list.compactMap(parseSession)
            }
        } catch {
            ZLog.warn("session", "列表刷新失败: " + error.localizedDescription)
        }
    }

    func open(_ session: SessionSummary) async {
        drawerOpen = false
        activeSession = session
        messages = []
        tools = []
        permissionRequests = []
        do {
            let raw = try await client.request("session.open", [
                "sessionId": session.id,
                "workspaceKey": session.workspaceKey
            ])
            parseSnapshot(raw as? [String: Any] ?? [:])
            ZLog.info("session", "打开 " + session.id)
        } catch {
            ZLog.error("session", "打开失败: " + error.localizedDescription)
            alertMessage = error.localizedDescription
        }
    }

    private func parseSnapshot(_ dict: [String: Any]) {
        if let list = dict["messages"] as? [[String: Any]] {
            messages = list.compactMap(parseMessage)
        }
        if let list = dict["tools"] as? [[String: Any]] {
            tools = list.compactMap(parseTool)
        }
        if let running = dict["running"] as? Bool {
            isTurnRunning = running
        }
        if let pending = dict["permissions"] as? [[String: Any]] {
            permissionRequests = pending.compactMap(parsePermission)
        }
    }

    private func parseMessage(_ d: [String: Any]) -> ChatMessage? {
        guard let id = d["id"] as? String else { return nil }
        let role = MessageRole(rawValue: d["role"] as? String ?? "assistant") ?? .assistant
        return ChatMessage(
            id: id,
            role: role,
            text: d["text"] as? String ?? "",
            reasoning: d["reasoning"] as? String,
            createdAt: (d["createdAt"] as? Double) ?? (d["createdAt"] as? Int).map(Double.init),
            streaming: d["streaming"] as? Bool
        )
    }

    private func parseTool(_ d: [String: Any]) -> ToolCall? {
        guard let id = d["id"] as? String else { return nil }
        return ToolCall(
            id: id,
            name: d["name"] as? String ?? "tool",
            summary: d["summary"] as? String ?? "",
            state: ToolState(rawValue: d["state"] as? String ?? "scheduled") ?? .scheduled,
            output: d["output"] as? String,
            at: (d["at"] as? Double) ?? Date().timeIntervalSince1970
        )
    }

    private func parsePermission(_ d: [String: Any]) -> PermissionRequest? {
        guard let id = d["id"] as? String else { return nil }
        let opts = (d["options"] as? [[String: Any]])?.compactMap { o -> PermissionOption? in
            guard let oid = o["id"] as? String else { return nil }
            return PermissionOption(
                id: oid,
                kind: o["kind"] as? String ?? "allow_once",
                name: o["name"] as? String ?? (o["kind"] as? String ?? "")
            )
        } ?? []
        return PermissionRequest(
            id: id,
            sessionId: d["sessionId"] as? String ?? activeSession?.id ?? "",
            toolName: d["toolName"] as? String ?? "工具",
            reason: d["reason"] as? String,
            detail: d["detail"] as? String,
            options: opts,
            at: (d["at"] as? Double) ?? Date().timeIntervalSince1970
        )
    }

    // MARK: - 发送

    func send() async {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, let session = activeSession else { return }
        draft = ""
        messages.append(ChatMessage(
            id: "local-" + UUID().uuidString,
            role: .user,
            text: text,
            reasoning: nil,
            createdAt: Date().timeIntervalSince1970,
            streaming: false
        ))
        isTurnRunning = true
        ZLog.info("session", "发送 " + String(text.count) + " 字到 " + session.id)
        do {
            _ = try await client.request("session.send", ["sessionId": session.id, "text": text])
        } catch {
            isTurnRunning = false
            ZLog.error("session", "发送失败: " + error.localizedDescription)
            alertMessage = error.localizedDescription
        }
    }

    func stopTurn() async {
        guard let session = activeSession else { return }
        _ = try? await client.request("session.stop", ["sessionId": session.id])
        isTurnRunning = false
        ZLog.info("session", "中断 " + session.id)
    }

    func answer(_ request: PermissionRequest, option: PermissionOption) async {
        permissionRequests.removeAll { $0.id == request.id }
        _ = try? await client.request("permission.respond", [
            "requestId": request.id,
            "optionId": option.id
        ])
        ZLog.info("session", "审批 " + request.id + " -> " + option.id)
    }

    func newSession() async {
        do {
            let raw = try await client.request("session.create", ["workspaceKey": workspaces.first?.id ?? ""])
            if let dict = raw as? [String: Any], let s = dict["session"] as? [String: Any] {
                let summary = parseSession(s) ?? SessionSummary(
                    id: s["id"] as? String ?? UUID().uuidString,
                    title: "",
                    workspaceKey: workspaces.first?.id ?? "",
                    workspaceLabel: workspaces.first?.label ?? "",
                    updatedAt: Date().timeIntervalSince1970,
                    status: "idle",
                    unread: false
                )
                sessions.insert(summary, at: 0)
                await open(summary)
            }
        } catch {
            ZLog.error("session", "新建失败: " + error.localizedDescription)
            alertMessage = error.localizedDescription
        }
    }

    // MARK: - 事件

    private func handle(_ event: BridgeEvent) {
        switch event {
        case .pair(let state):
            if state == "online" { link = .online; retryCount = 0 }
        case .state(let dict):
            applyState(dict)
            link = .online
        case .closed(let reason):
            scheduleReconnect(reason.isEmpty ? "连接已断开" : reason)
        case .permission(let dict):
            if let req = parsePermission(dict) { permissionRequests.append(req) }
        case .question(let dict):
            if let reason = dict["question"] as? String { toast = reason }
        case .session(let sessionId, let type, let payload):
            guard sessionId == activeSession?.id else { return }
            applySessionEvent(type: type, payload: payload)
        }
    }

    private func applySessionEvent(type: String, payload: [String: Any]) {
        switch type {
        case "turn.started":
            isTurnRunning = true
            if messages.last?.role != .assistant || messages.last?.streaming != true {
                messages.append(ChatMessage(
                    id: "stream-" + UUID().uuidString,
                    role: .assistant,
                    text: "",
                    reasoning: nil,
                    createdAt: Date().timeIntervalSince1970,
                    streaming: true
                ))
            }

        case "model.streaming":
            let kind = payload["kind"] as? String ?? "text_delta"
            let delta = payload["delta"] as? String ?? ""
            switch kind {
            case "text_delta":
                appendAssistant(delta, reasoning: false)
            case "reasoning_delta":
                appendAssistant(delta, reasoning: true)
            case "tool_call":
                let id = payload["toolCallId"] as? String ?? UUID().uuidString
                let name = payload["toolName"] as? String ?? (payload["name"] as? String ?? "tool")
                let input = payload["input"].map { summarize($0) } ?? ""
                upsertTool(ToolCall(id: id, name: name, summary: input, state: .scheduled, output: nil, at: Date().timeIntervalSince1970))
            default:
                break
            }

        case "tool.updated":
            let id = payload["toolCallId"] as? String ?? UUID().uuidString
            let name = payload["toolName"] as? String ?? "tool"
            let state = ToolState(rawValue: payload["kind"] as? String ?? "started") ?? .started
            let detail = (payload["output"] as? String)
                ?? (payload["stdoutTail"] as? String)
                ?? (payload["stderrTail"] as? String)
                ?? (payload["input"].map { summarize($0) })
            if let idx = tools.firstIndex(where: { $0.id == id }) {
                tools[idx].state = state
                if let detail { tools[idx].output = detail }
            } else {
                tools.append(ToolCall(id: id, name: name, summary: detail ?? "", state: state, output: nil, at: Date().timeIntervalSince1970))
            }

        case "turn.completed":
            finishTurn()
        case "turn.failed":
            let msg = ((payload["error"] as? [String: Any])?["message"] as? String) ?? "执行失败"
            appendAssistant("\n\n" + msg, reasoning: false)
            finishTurn()

        case "session.updated":
            isTurnRunning = (payload["running"] as? Bool) ?? isTurnRunning

        default:
            break
        }
    }

    private func finishTurn() {
        isTurnRunning = false
        if let last = messages.last, last.streaming == true {
            messages[messages.count - 1].streaming = false
        }
        ZLog.info("session", "本轮结束")
        Task { await loadSessions() }
    }

    private func appendAssistant(_ delta: String, reasoning: Bool) {
        guard !delta.isEmpty else { return }
        if messages.last?.role == .assistant, messages.last?.streaming == true {
            if reasoning {
                messages[messages.count - 1].reasoning = (messages[messages.count - 1].reasoning ?? "") + delta
            } else {
                messages[messages.count - 1].text += delta
            }
        } else {
            messages.append(ChatMessage(
                id: "stream-" + UUID().uuidString,
                role: .assistant,
                text: reasoning ? "" : delta,
                reasoning: reasoning ? delta : nil,
                createdAt: Date().timeIntervalSince1970,
                streaming: true
            ))
        }
    }

    private func upsertTool(_ tool: ToolCall) {
        if let idx = tools.firstIndex(where: { $0.id == tool.id }) {
            tools[idx] = tool
        } else {
            tools.append(tool)
        }
    }

    private func summarize(_ value: Any) -> String {
        if let s = value as? String { return s }
        if let d = value as? [String: Any] {
            if let cmd = d["command"] as? String { return cmd }
            if let p = d["path"] as? String { return p }
            if let q = d["query"] as? String { return q }
            if let u = d["url"] as? String { return u }
            if JSONSerialization.isValidJSONObject(d),
               let data = try? JSONSerialization.data(withJSONObject: d, options: [.sortedKeys]),
               let text = String(data: data, encoding: .utf8) {
                return text.count > 240 ? String(text.prefix(240)) + "..." : text
            }
        }
        return String(describing: value)
    }
}
