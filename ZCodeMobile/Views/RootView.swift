import SwiftUI
import UIKit

enum AppTab {
    case chat, panels, me
}

struct RootView: View {
    @EnvironmentObject var model: AppModel
    @State private var tab: AppTab = .chat

    var body: some View {
        ZStack(alignment: .bottom) {
            AmbientBackground()

            Group {
                switch tab {
                case .chat: ChatScreen()
                case .panels: PanelsScreen()
                case .me: SettingsScreen()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            TabBar(selection: $tab)
        }
        .overlay(alignment: .top) {
            ToastView(text: model.toast) { model.toast = nil }
        }
        .overlay {
            if model.drawerOpen {
                DrawerOverlay()
                    .transition(.opacity)
                    .zIndex(2)
            }
        }
        .animation(.snappy(duration: 0.22), value: model.drawerOpen)
        .sheet(isPresented: $model.showConnect) {
            ConnectSheet()
                .presentationDetents([.large])
                .presentationBackground(.clear)
        }
        .onChange(of: model.isTurnRunning) { previous, current in
            if previous && !current, UserDefaults.standard.bool(forKey: "notifyOnFinish") {
                Notifier.turnFinished(title: model.activeSession?.displayTitle ?? "ZCode")
            }
        }
        .task {
            if model.hasPairing {
                model.connect()
            } else {
                model.showConnect = true
            }
        }
    }
}

struct TabBar: View {
    @Binding var selection: AppTab

    var body: some View {
        HStack(spacing: 6) {
            item(.chat, icon: "bubble.left.and.bubble.right.fill", label: "对话")
            item(.panels, icon: "square.grid.2x2.fill", label: "面板")
            item(.me, icon: "person.crop.circle.fill", label: "我的")
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 7)
        .glassCard(corner: 26)
        .padding(.horizontal, 44)
        .padding(.bottom, 8)
    }

    private func item(_ tab: AppTab, icon: String, label: String) -> some View {
        Button {
            withAnimation(.snappy(duration: 0.18)) { selection = tab }
            UIImpactFeedbackGenerator(style: .soft).impactOccurred()
        } label: {
            VStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .semibold))
                Text(label)
                    .font(.system(size: 10, weight: .medium))
            }
            .foregroundStyle(selection == tab ? Palette.textPrimary : Palette.textTertiary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 7)
            .background {
                if selection == tab {
                    Capsule().fill(.white.opacity(0.10))
                }
            }
        }
        .buttonStyle(.plain)
    }
}

struct ToastView: View {
    var text: String?
    var onDismiss: () -> Void

    var body: some View {
        if let text {
            HStack(spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Palette.amber)
                Text(text)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Palette.textPrimary)
                    .lineLimit(2)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .glassCard(corner: 16)
            .padding(.top, 6)
            .transition(.move(edge: .top).combined(with: .opacity))
            .task {
                try? await Task.sleep(nanoseconds: 2_600_000_000)
                onDismiss()
            }
        }
    }
}
