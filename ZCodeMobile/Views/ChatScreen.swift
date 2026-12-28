import SwiftUI
import UIKit

enum FeedItem: Identifiable {
    case message(ChatMessage)
    case tool(ToolCall)
    case permission(PermissionRequest)

    var id: String {
        switch self {
        case .message(let m): return "m-\(m.id)"
        case .tool(let t): return "t-\(t.id)"
        case .permission(let p): return "p-\(p.id)"
        }
    }

    var time: Double {
        switch self {
        case .message(let m): return m.createdAt ?? 0
        case .tool(let t): return t.at
        case .permission(let p): return p.at
        }
    }
}

struct ChatScreen: View {
    @EnvironmentObject var model: AppModel
    @FocusState private var inputFocused: Bool
    @State private var showMachines = false

    private var feed: [FeedItem] {
        var items: [FeedItem] = model.messages.map { .message($0) }
        items += model.tools.map { .tool($0) }
        items += model.permissionRequests.map { .permission($0) }
        return items.enumerated().sorted { lhs, rhs in
            if lhs.element.time == rhs.element.time { return lhs.offset < rhs.offset }
            return lhs.element.time < rhs.element.time
        }.map(\.element)
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            conversation
            composer
        }
        .sheet(isPresented: $showMachines) {
            MachineSheet()
                .presentationDetents([.medium])
                .presentationBackground(.clear)
        }
    }

    private var header: some View {
        HStack(spacing: 14) {
            Button {
                UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                model.drawerOpen = true
            } label: {
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Palette.textSecondary)
                    .frame(width: 38, height: 38)
            }

            Spacer(minLength: 0)

            Button { showMachines = true } label: {
                MachinePill(machine: model.machine, link: model.link)
            }
            .buttonStyle(.plain)

            Spacer(minLength: 0)

            Button {
                Task { await model.newSession() }
            } label: {
                Image(systemName: "square.and.pencil")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(model.link.isOnline ? Palette.textSecondary : Palette.textTertiary)
                    .frame(width: 38, height: 38)
            }
            .disabled(!model.link.isOnline)
        }
        .padding(.horizontal, 12)
        .padding(.top, 4)
        .padding(.bottom, 6)
    }

    private var conversation: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 16) {
                    if feed.isEmpty {
                        emptyState
                    }
                    ForEach(feed) { item in
                        Group {
                            switch item {
                            case .message(let m): MessageBubble(message: m)
                            case .tool(let t): ToolCard(tool: t)
                            case .permission(let p): PermissionCard(request: p)
                            }
                        }
                        .id(item.id)
                    }
                    Color.clear.frame(height: 1).id("tail")
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 14)
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: feed.count) { _, _ in
                withAnimation(.easeOut(duration: 0.18)) { proxy.scrollTo("tail", anchor: .bottom) }
            }
            .onChange(of: model.messages.last?.text) { _, _ in
                proxy.scrollTo("tail", anchor: .bottom)
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: model.link.isOnline ? "sparkles" : "bolt.horizontal.circle")
                .font(.system(size: 30, weight: .light))
                .foregroundStyle(Palette.textTertiary)
            if let session = model.activeSession {
                Text(session.displayTitle)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Palette.textTertiary)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 120)
    }

    private var composer: some View {
        HStack(alignment: .bottom, spacing: 10) {
            TextField("输入指令", text: $model.draft, axis: .vertical)
                .textFieldStyle(.plain)
                .font(.system(size: 15))
                .foregroundStyle(Palette.textPrimary)
                .lineLimit(1...5)
                .focused($inputFocused)
                .submitLabel(.send)
                .onSubmit { Task { await model.send() } }
                .padding(.leading, 4)

            if model.isTurnRunning {
                Button { Task { await model.stopTurn() } } label: {
                    Image(systemName: "stop.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Palette.ink)
                        .frame(width: 32, height: 32)
                        .background(Circle().fill(Palette.rose))
                }
            } else {
                Button { Task { await model.send() } } label: {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(canSend ? Palette.ink : Palette.textTertiary)
                        .frame(width: 32, height: 32)
                        .background(Circle().fill(canSend ? Palette.accent : Color.white.opacity(0.10)))
                }
                .disabled(!canSend)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .glassCard(corner: 24)
        .padding(.horizontal, 14)
        .padding(.bottom, 72)
    }

    private var canSend: Bool {
        model.link.isOnline
            && model.activeSession != nil
            && !model.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

struct MachinePill: View {
    var machine: Machine
    var link: LinkState

    private var dot: Color {
        switch link {
        case .online: return Palette.mint
        case .connecting: return Palette.amber
        case .offline: return Palette.rose
        case .idle: return Color.white.opacity(0.25)
        }
    }

    private var name: String {
        machine.name.isEmpty ? "未连接电脑" : machine.name
    }

    var body: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(dot)
                .frame(width: 7, height: 7)
                .overlay(Circle().fill(dot.opacity(0.35)).frame(width: 15, height: 15).blur(radius: 3))
            Text(name)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Palette.textPrimary)
                .lineLimit(1)
            Image(systemName: "chevron.down")
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(Palette.textTertiary)
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 8)
        .glassCard(corner: 18)
    }
}

struct MachineSheet: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            AmbientBackground()
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("电脑")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(Palette.textPrimary)
                    Spacer()
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(Palette.textSecondary)
                            .frame(width: 30, height: 30)
                            .background(Circle().fill(.white.opacity(0.08)))
                    }
                }

                HStack(spacing: 12) {
                    Circle()
                        .fill(model.link.isOnline ? Palette.mint : Palette.rose)
                        .frame(width: 8, height: 8)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(model.machine.name.isEmpty ? "未连接" : model.machine.name)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Palette.textPrimary)
                        Text(model.endpointLabel)
                            .font(.system(size: 11))
                            .foregroundStyle(Palette.textTertiary)
                    }
                    Spacer()
                    Image(systemName: "checkmark")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(model.link.isOnline ? Palette.accent : Palette.textTertiary)
                }
                .padding(14)
                .glassCard(corner: 18)

                HStack(spacing: 10) {
                    Button {
                        dismiss()
                        model.showConnect = true
                    } label: {
                        Label("换一台", systemImage: "plus.circle")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Palette.textPrimary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .glassCard(corner: 16)
                    }
                    Button {
                        dismiss()
                        model.disconnect()
                    } label: {
                        Label("断开", systemImage: "bolt.slash")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Palette.rose)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .glassCard(corner: 16)
                    }
                }

                Spacer()
            }
            .padding(20)
        }
    }
}
