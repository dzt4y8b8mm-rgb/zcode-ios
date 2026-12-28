import SwiftUI
import UIKit
import UserNotifications

enum Notifier {
    static func request() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    static func turnFinished(title: String) {
        let content = UNMutableNotificationContent()
        content.title = title.isEmpty ? "ZCode" : title
        content.body = "这一轮跑完了"
        content.sound = .default
        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(request)
    }
}

struct SettingsScreen: View {
    @EnvironmentObject var model: AppModel
    @AppStorage("notifyOnFinish") private var notifyOnFinish = false
    @AppStorage("logRetentionDays") private var retentionDays = 7
    @State private var showLog = false
    @State private var showClearConfirm = false

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                machineCard

                VStack(spacing: 0) {
                    Toggle(isOn: $notifyOnFinish) {
                        Label("跑完提醒", systemImage: "bell.badge")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(Palette.textPrimary)
                    }
                    .tint(Palette.accent)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 13)
                    .onChange(of: notifyOnFinish) { _, on in
                        if on { Notifier.request() }
                    }

                    divider

                    row("arrow.triangle.2.circlepath", "重新连接") { model.connect() }
                    row("qrcode.viewfinder", "换电脑 / 重新配对") { model.showConnect = true }
                    row("trash", "清除配对", tint: Palette.rose) { model.clearPairing() }
                }
                .glassCard(corner: 20)

                VStack(spacing: 0) {
                    Button { showLog = true } label: { logRow }
                        .buttonStyle(.plain)

                    divider

                    Menu {
                        ForEach(LogStore.retentionOptions, id: \.self) { days in
                            Button(days == 0 ? "永久" : String(days) + " 天") {
                                LogStore.shared.setRetention(days)
                                retentionDays = days
                            }
                        }
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "clock.arrow.circlepath")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(Palette.textSecondary)
                                .frame(width: 20)
                            Text("日志保留")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(Palette.textPrimary)
                            Spacer()
                            Text(retentionDays == 0 ? "永久" : String(retentionDays) + " 天")
                                .font(.system(size: 12))
                                .foregroundStyle(Palette.textTertiary)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 13)
                        .contentShape(Rectangle())
                    }

                    divider

                    row("trash", "清空日志", tint: Palette.rose) { showClearConfirm = true }
                }
                .glassCard(corner: 20)

                VStack(spacing: 0) {
                    Link(destination: URL(string: "https://github.com/zai-org/ZCode")!) {
                        linkRow("shippingbox", "ZCode 上游")
                    }
                    divider
                    Link(destination: URL(string: "https://github.com/dzt4y8b8mm-rgb/zcode-ios")!) {
                        linkRow("chevron.left.forwardslash.chevron.right", "本项目")
                    }
                }
                .glassCard(corner: 20)

                Text("ZCode Mobile 0.1.2 · 豆包 AI 编写")
                    .font(.system(size: 10.5))
                    .foregroundStyle(Palette.textTertiary)
                    .padding(.top, 8)
                    .padding(.bottom, 24)
            }
            .padding(.horizontal, 14)
            .padding(.top, 8)
        }
        .sheet(isPresented: $showLog) {
            LogSheetView()
        }
        .alert("清空日志？", isPresented: $showClearConfirm) {
            Button("清空", role: .destructive) { LogStore.shared.clear() }
            Button("取消", role: .cancel) {}
        }
    }

    private var divider: some View {
        Divider().overlay(.white.opacity(0.06)).padding(.leading, 16)
    }

    private var logRow: some View {
        HStack(spacing: 12) {
            Image(systemName: "doc.text.magnifyingglass")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Palette.textSecondary)
                .frame(width: 20)
            Text("诊断日志")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Palette.textPrimary)
            Spacer()
            Text(String(LogStore.shared.lines.count))
                .font(.mono(11))
                .foregroundStyle(Palette.textTertiary)
            Image(systemName: "chevron.right")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(Palette.textTertiary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .contentShape(Rectangle())
    }

    private var machineCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: "desktopcomputer")
                    .font(.system(size: 20, weight: .light))
                    .foregroundStyle(Palette.textSecondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(model.machine.name.isEmpty ? "未连接" : model.machine.name)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Palette.textPrimary)
                    Text(model.machine.platform.isEmpty ? model.endpointLabel : model.machine.platform)
                        .font(.system(size: 10.5))
                        .foregroundStyle(Palette.textTertiary)
                        .lineLimit(1)
                }
                Spacer()
                HStack(spacing: 5) {
                    Circle()
                        .fill(model.link.isOnline ? Palette.mint : Palette.rose)
                        .frame(width: 6, height: 6)
                    Text(model.link.label)
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(Palette.textTertiary)
                }
            }

            if let workspace = model.workspaces.first {
                HStack(spacing: 7) {
                    Image(systemName: "folder")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Palette.textTertiary)
                    Text(workspace.label)
                        .font(.mono(10.5))
                        .foregroundStyle(Palette.textSecondary)
                        .lineLimit(1)
                        .truncationMode(.head)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(corner: 20)
    }

    private func row(_ icon: String, _ title: String, tint: Color = Palette.textPrimary, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(tint.opacity(0.85))
                    .frame(width: 20)
                Text(title)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(tint)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Palette.textTertiary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 13)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func linkRow(_ icon: String, _ title: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Palette.textSecondary)
                .frame(width: 20)
            Text(title)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Palette.textPrimary)
            Spacer()
            Image(systemName: "arrow.up.right")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(Palette.textTertiary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .contentShape(Rectangle())
    }
}

struct LogSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var copied = false
    @State private var exportURL: URL?

    var body: some View {
        NavigationStack {
            ScrollView {
                Text(text.isEmpty ? "暂无日志" : text)
                    .font(.mono(10))
                    .foregroundStyle(Palette.textSecondary)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
            }
            .background(AmbientBackground())
            .navigationTitle("日志")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                    }
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        UIPasteboard.general.string = text
                        copied = true
                    } label: {
                        Image(systemName: copied ? "checkmark" : "doc.on.doc")
                    }
                    if let exportURL {
                        ShareLink(item: exportURL) {
                            Image(systemName: "square.and.arrow.up")
                        }
                    }
                }
            }
        }
        .task {
            text = LogStore.shared.fullText
            exportURL = LogStore.shared.exportFile()
        }
    }
}
