import SwiftUI

struct ConnectSheet: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var linkText = ""
    @State private var endpoint = ""
    @State private var token = ""
    @State private var mode: Mode = .scan
    @State private var showScanner = false

    enum Mode { case scan, manual }

    var body: some View {
        ZStack {
            AmbientBackground()

            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Text("连接电脑")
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

                modeSwitch

                if mode == .scan {
                    scanBlock
                } else {
                    manualBlock
                }

                Spacer(minLength: 0)
            }
            .padding(20)
        }
        .fullScreenCover(isPresented: $showScanner) {
            ScanSheet { value in
                showScanner = false
                if let value, !value.isEmpty {
                    model.applyPairing(link: value)
                    dismiss()
                }
            }
        }
    }

    private var modeSwitch: some View {
        HStack(spacing: 4) {
            segment("扫码", .scan)
            segment("手动", .manual)
        }
        .padding(4)
        .glassCard(corner: 16)
    }

    private func segment(_ title: String, _ value: Mode) -> some View {
        Button {
            withAnimation(.snappy(duration: 0.18)) { mode = value }
        } label: {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(mode == value ? Palette.textPrimary : Palette.textTertiary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 7)
                .background {
                    if mode == value { Capsule().fill(.white.opacity(0.10)) }
                }
        }
        .buttonStyle(.plain)
    }

    private var scanBlock: some View {
        VStack(spacing: 14) {
            Button { showScanner = true } label: {
                VStack(spacing: 12) {
                    Image(systemName: "qrcode.viewfinder")
                        .font(.system(size: 44, weight: .ultraLight))
                        .foregroundStyle(Palette.textPrimary)
                    Text("扫描电脑上的二维码")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Palette.textSecondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 44)
                .background(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(.white.opacity(0.05))
                )
            }
            .buttonStyle(.plain)

            HStack(spacing: 8) {
                TextField("或粘贴配对链接", text: $linkText)
                    .textFieldStyle(.plain)
                    .font(.mono(11.5))
                    .foregroundStyle(Palette.textPrimary)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .fill(.white.opacity(0.06))
                    )

                Button {
                    model.applyPairing(link: linkText)
                    dismiss()
                } label: {
                    Image(systemName: "arrow.right")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(canPaste ? Palette.ink : Palette.textTertiary)
                        .frame(width: 38, height: 38)
                        .background(Circle().fill(canPaste ? Palette.accent : Color.white.opacity(0.10)))
                }
                .disabled(!canPaste)
            }
        }
    }

    private var canPaste: Bool {
        !linkText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var manualBlock: some View {
        VStack(spacing: 12) {
            field("地址", text: $endpoint, placeholder: "192.168.1.20:8787")
            field("令牌", text: $token, placeholder: "bridge token")

            Button {
                let host = endpoint.trimmingCharacters(in: .whitespacesAndNewlines)
                let key = token.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !host.isEmpty else { return }
                let base = host.contains("://") ? host : "ws://" + host
                let full = key.isEmpty ? base : "\(base)?token=\(key)"
                model.applyPairing(link: full)
                dismiss()
            } label: {
                Text("连接")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Palette.ink)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(Palette.accent)
                    )
            }
            .buttonStyle(.plain)
        }
    }

    private func field(_ title: String, text: Binding<String>, placeholder: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(Palette.textTertiary)
            TextField(placeholder, text: text)
                .textFieldStyle(.plain)
                .font(.mono(12))
                .foregroundStyle(Palette.textPrimary)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .padding(.horizontal, 12)
                .padding(.vertical, 11)
                .background(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(.white.opacity(0.06))
                )
        }
    }
}
