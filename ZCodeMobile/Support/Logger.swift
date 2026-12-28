import Foundation
import UIKit
import SwiftUI

enum LogLevel: String {
    case info = "INFO"
    case warn = "WARN"
    case error = "ERR"
}

/// 本地诊断日志：写入 Documents/zcode.log，按保留天数自动裁剪，可拷贝、可导出。
@MainActor
final class LogStore: ObservableObject {
    static let shared = LogStore()

    @Published private(set) var lines: [String] = []

    static let retentionOptions: [Int] = [1, 7, 15, 30, 0]

    private let fileURL: URL
    private let formatter: DateFormatter
    private let maxLines = 3000

    private init() {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        fileURL = dir.appendingPathComponent("zcode.log")
        formatter = DateFormatter()
        formatter.dateFormat = "MM-dd HH:mm:ss.SSS"
        formatter.locale = Locale(identifier: "en_US_POSIX")

        if !FileManager.default.fileExists(atPath: fileURL.path) {
            FileManager.default.createFile(atPath: fileURL.path, contents: nil)
        }
        lines = LogStore.readLines(fileURL)
        trim(by: retentionDays)
    }

    var retentionDays: Int {
        if let value = UserDefaults.standard.object(forKey: "logRetentionDays") as? Int {
            return value
        }
        return 7
    }

    var retentionLabel: String {
        let days = retentionDays
        return days == 0 ? "永久" : String(days) + " 天"
    }

    func setRetention(_ days: Int) {
        UserDefaults.standard.set(days, forKey: "logRetentionDays")
        trim(by: days)
        log(.info, "log", "保留策略改为 " + (days == 0 ? "永久" : String(days) + " 天"))
    }

    func log(_ level: LogLevel, _ tag: String, _ message: String) {
        let line = formatter.string(from: Date()) + " [" + level.rawValue + "] " + tag + " | " + message
        lines.append(line)
        if lines.count > maxLines {
            lines.removeFirst(lines.count - maxLines)
            rewrite()
        } else {
            append(line)
        }
    }

    func clear() {
        lines = []
        rewrite()
        log(.info, "log", "已清空")
    }

    var fullText: String {
        lines.joined(separator: "\n")
    }

    /// 写一份带时间戳的文本文件，供系统分享导出。
    func exportFile() -> URL {
        let stamp = ISO8601DateFormatter().string(from: Date())
            .replacingOccurrences(of: ":", with: "-")
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("zcode-log-" + stamp + ".txt")
        let header = "ZCode Mobile 诊断日志\n设备: " + UIDevice.current.name
            + "\n系统: " + UIDevice.current.systemVersion
            + "\n时间: " + ISO8601DateFormatter().string(from: Date())
            + "\n\n"
        try? (header + fullText).write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    private func append(_ line: String) {
        guard let data = (line + "\n").data(using: .utf8) else { return }
        if let handle = try? FileHandle(forWritingTo: fileURL) {
            handle.seekToEndOfFile()
            handle.write(data)
            try? handle.close()
        }
    }

    private func rewrite() {
        let body = lines.isEmpty ? "" : lines.joined(separator: "\n") + "\n"
        try? body.write(to: fileURL, atomically: true, encoding: .utf8)
    }

    private func trim(by days: Int) {
        guard days > 0, !lines.isEmpty else { return }
        guard let cutoff = Calendar.current.date(byAdding: .day, value: -days, to: Date()) else { return }
        let parser = DateFormatter()
        parser.dateFormat = "MM-dd HH:mm:ss.SSS"
        parser.locale = Locale(identifier: "en_US_POSIX")
        parser.defaultDate = Calendar.current.date(bySettingHour: 0, minute: 0, second: 0, of: Date())

        let kept = lines.filter { line in
            guard line.count > 15 else { return true }
            let stamp = String(line.prefix(15))
            guard let date = parser.date(from: stamp) else { return true }
            return date >= cutoff
        }
        if kept.count != lines.count {
            lines = kept
            rewrite()
        }
    }

    private static func readLines(_ url: URL) -> [String] {
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        return text.split(separator: "\n", omittingEmptySubsequences: true).map(String.init)
    }
}

enum ZLog {
    static func info(_ tag: String, _ message: String) {
        Task { @MainActor in LogStore.shared.log(.info, tag, message) }
    }

    static func warn(_ tag: String, _ message: String) {
        Task { @MainActor in LogStore.shared.log(.warn, tag, message) }
    }

    static func error(_ tag: String, _ message: String) {
        Task { @MainActor in LogStore.shared.log(.error, tag, message) }
    }
}
