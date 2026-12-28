import SwiftUI
import UIKit

struct SessionGroup: Identifiable {
    var id: String { name }
    var name: String
    var sessions: [SessionSummary]
}

struct DrawerOverlay: View {
    @EnvironmentObject var model: AppModel
    @State private var query = ""

    private var groups: [SessionGroup] {
        let filtered = model.sessions.filter {
            query.isEmpty || $0.displayTitle.localizedCaseInsensitiveContains(query)
        }
        var order: [String] = []
        var map: [String: [SessionSummary]] = [:]
        for session in filtered {
            let key = session.workspaceKey.isEmpty ? session.workspaceLabel : session.workspaceKey
            if map[key] == nil { order.append(key) }
            map[key, default: []].append(session)
        }
        return order.map { key in
            SessionGroup(name: key, sessions: map[key] ?? [])
        }
    }

    var body: some View {
        ZStack(alignment: .leading) {
            Color.black.opacity(0.45)
                .ignoresSafeArea()
                .onTapGesture { close() }

            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("会话")
                        .font(.system(size: 19, weight: .bold))
                        .foregroundStyle(Palette.textPrimary)
                    Spacer()
                    Button {
                        close()
                        Task { await model.newSession() }
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(Palette.ink)
                            .frame(width: 30, height: 30)
                            .background(Circle().fill(Palette.accent))
                    }
                    .disabled(!model.link.isOnline)
                }
                .padding(.horizontal, 18)
                .padding(.top, 18)
                .padding(.bottom, 12)

                HStack(spacing: 7) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Palette.textTertiary)
                    TextField("搜索", text: $query)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13))
                        .foregroundStyle(Palette.textPrimary)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(.white.opacity(0.06))
                )
                .padding(.horizontal, 14)

                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 4) {
                        if model.sessions.isEmpty {
                            Text(model.link.isOnline ? "还没有会话" : "未连接电脑")
                                .font(.system(size: 12.5))
                                .foregroundStyle(Palette.textTertiary)
                                .padding(.horizontal, 18)
                                .padding(.top, 26)
                        }

                        ForEach(groups) { group in
                            Text(group.name.isEmpty ? "未命名工作区" : group.name)
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(Palette.textTertiary)
                                .textCase(.uppercase)
                                .padding(.horizontal, 18)
                                .padding(.top, 14)
                                .padding(.bottom, 4)

                            ForEach(group.sessions) { session in
                                Button {
                                    UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                                    Task { await model.open(session) }
                                    close()
                                } label: {
                                    row(session)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(.bottom, 30)
                }
                .padding(.top, 10)
            }
            .frame(width: 296)
            .frame(maxHeight: .infinity)
            .background {
                ZStack {
                    Palette.inkSoft.opacity(0.94)
                    Rectangle().fill(.ultraThinMaterial)
                }
                .ignoresSafeArea()
            }
        }
    }

    private func row(_ session: SessionSummary) -> some View {
        HStack(spacing: 10) {
            RoundedRectangle(cornerRadius: 2)
                .fill(session.id == model.activeSession?.id ? Palette.accent : Color.white.opacity(0.18))
                .frame(width: 3, height: 26)

            VStack(alignment: .leading, spacing: 2) {
                Text(session.displayTitle)
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(Palette.textPrimary)
                    .lineLimit(1)
                Text(session.relativeLabel)
                    .font(.system(size: 10.5))
                    .foregroundStyle(Palette.textTertiary)
            }
            Spacer(minLength: 0)
            if session.status == "running" {
                ProgressView().controlSize(.mini).tint(Palette.amber)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 9)
        .contentShape(Rectangle())
    }

    private func close() {
        withAnimation(.snappy(duration: 0.22)) { model.drawerOpen = false }
    }
}
