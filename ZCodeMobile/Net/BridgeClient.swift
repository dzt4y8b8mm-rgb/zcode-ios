import Foundation

enum BridgeEvent {
    case state([String: Any])
    case session(sessionId: String, type: String, payload: [String: Any])
    case permission([String: Any])
    case question([String: Any])
    case pair(String)
    case closed(String)
}

/// 手机 ↔ 电脑桥接的 WebSocket 客户端。
/// 报文：请求 {id, method, params}；应答 {id, result|error}；事件 {event, params}。
@MainActor
final class BridgeClient {
    private var socket: URLSessionWebSocketTask?
    private let session: URLSession
    private var pending: [Int: CheckedContinuation<Any, Error>] = [:]
    private var nextId = 1
    private var closedByUs = false

    var onEvent: ((BridgeEvent) -> Void)?

    init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 20
        config.waitsForConnectivity = false
        session = URLSession(configuration: config)
    }

    var isConnected: Bool { socket != nil }

    func connect(url: URL, token: String, clientName: String) {
        closeSocket()
        closedByUs = false
        let task = session.webSocketTask(with: url)
        socket = task
        task.resume()
        send(["v": 1, "type": "hello", "token": token, "client": clientName, "platform": "ios"])
        receiveLoop()
    }

    func disconnect() {
        closedByUs = true
        closeSocket()
        failAll(BridgeError(message: "已断开"))
    }

    private func closeSocket() {
        socket?.cancel(with: .goingAway, reason: nil)
        socket = nil
    }

    private func failAll(_ error: Error) {
        for (_, cont) in pending { cont.resume(throwing: error) }
        pending.removeAll()
    }

    private func send(_ object: [String: Any]) {
        guard let socket else { return }
        guard let data = try? JSONSerialization.data(withJSONObject: object),
              let text = String(data: data, encoding: .utf8) else { return }
        socket.send(.string(text)) { _ in }
    }

    private func receiveLoop() {
        guard let socket else { return }
        socket.receive { [weak self] result in
            Task { @MainActor in
                guard let self else { return }
                switch result {
                case .success(let message):
                    self.handle(message)
                    self.receiveLoop()
                case .failure(let error):
                    self.handleDrop(error.localizedDescription)
                }
            }
        }
    }

    private func handle(_ message: URLSessionWebSocketTask.Message) {
        let data: Data?
        switch message {
        case .string(let text): data = text.data(using: .utf8)
        case .data(let raw): data = raw
        @unknown default: data = nil
        }
        guard let data, let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return }

        if let id = object["id"] as? Int {
            guard let cont = pending.removeValue(forKey: id) else { return }
            if let error = object["error"] as? [String: Any] {
                cont.resume(throwing: BridgeError(
                    code: error["code"] as? Int,
                    message: error["message"] as? String ?? "请求失败"
                ))
            } else {
                cont.resume(returning: object["result"] ?? [:])
            }
            return
        }

        guard let name = object["event"] as? String else { return }
        let params = object["params"] as? [String: Any] ?? [:]
        switch name {
        case "state":
            onEvent?(.state(params))
        case "session":
            onEvent?(.session(
                sessionId: params["sessionId"] as? String ?? "",
                type: params["type"] as? String ?? "",
                payload: params["payload"] as? [String: Any] ?? [:]
            ))
        case "permission":
            onEvent?(.permission(params))
        case "question":
            onEvent?(.question(params))
        case "pair":
            onEvent?(.pair(params["state"] as? String ?? ""))
        default:
            break
        }
    }

    private func handleDrop(_ reason: String) {
        let wasUs = closedByUs
        closeSocket()
        failAll(BridgeError(message: "连接已断开"))
        if !wasUs { onEvent?(.closed(reason)) }
    }

    func request(_ method: String, _ params: [String: Any] = [:]) async throws -> Any {
        guard let socket else { throw BridgeError(message: "未连接电脑") }
        let id = nextId
        nextId += 1
        let payload: [String: Any] = ["id": id, "method": method, "params": params]
        guard let data = try? JSONSerialization.data(withJSONObject: payload),
              let text = String(data: data, encoding: .utf8) else {
            throw BridgeError(message: "报文编码失败")
        }
        return try await withCheckedThrowingContinuation { continuation in
            pending[id] = continuation
            socket.send(.string(text)) { [weak self] error in
                guard let error else { return }
                Task { @MainActor in
                    guard let self else { return }
                    if let cont = self.pending.removeValue(forKey: id) {
                        cont.resume(throwing: error)
                    }
                }
            }
        }
    }
}
