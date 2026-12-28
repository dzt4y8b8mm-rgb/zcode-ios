import SwiftUI
import UIKit

enum AppTab: Hashable {
    case chat, panels, me
}

struct RootView: View {
    @EnvironmentObject var model: AppModel
    @State private var tab: AppTab = .chat

    var body: some View {
        ZStack {
            AmbientBackground()

            // 底栏用系统原生 TabView，液态玻璃与动效由系统提供。
            TabView(selection: $tab) {
                ChatScreen()
                    .tag(AppTab.chat)
                    .tabItem {
                        Label("对话", systemImage: "bubble.left.and.bubble.right.fill")
                    }

                PanelsScreen()
                    .tag(AppTab.panels)
                    .tabItem {
                        Label("面板", systemImage: "square.grid.2x2.fill")
                    }

                SettingsScreen()
                    .tag(AppTab.me)
                    .tabItem {
                        Label("我的", systemImage: "person.crop.circle.fill")
                    }
            }
            .tint(Palette.accent)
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
        .alert("出问题了", isPresented: alertBinding) {
            Button("知道了", role: .cancel) { model.alertMessage = nil }
        } message: {
            Text(model.alertMessage ?? "")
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

    private var alertBinding: Binding<Bool> {
        Binding(
            get: { model.alertMessage != nil },
            set: { newValue in if !newValue { model.alertMessage = nil } }
        )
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
