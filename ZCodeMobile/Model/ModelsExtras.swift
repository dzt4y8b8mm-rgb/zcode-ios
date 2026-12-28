import Foundation

extension FileContent: Identifiable {
    var id: String { path }
}

extension SessionSummary {
    var workspaceName: String { workspaceLabel }

    var relativeLabel: String {
        let delta = Date().timeIntervalSince(updatedDate)
        if delta < 60 { return "刚刚" }
        if delta < 3600 { return "\(Int(delta / 60)) 分钟前" }
        if delta < 86400 { return "\(Int(delta / 3600)) 小时前" }
        if delta < 604_800 { return "\(Int(delta / 86400)) 天前" }
        let formatter = DateFormatter()
        formatter.dateFormat = "MM-dd"
        return formatter.string(from: updatedDate)
    }
}
