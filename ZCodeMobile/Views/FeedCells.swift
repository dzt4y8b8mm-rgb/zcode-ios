import SwiftUI

struct MessageBubble: View {
    var message: ChatMessage
    @State private var showReasoning = false

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            if message.isUser { Spacer(minLength: 44) }

            VStack(alignment: message.isUser ? .trailing : .leading, spacing: 7) {
                if let reasoning = message.reasoning, !reasoning.isEmpty {
                    reasoningChip(reasoning)
                }

                if message.isUser {
                    Text(message.text)
                        .font(.system(size: 15))
                        .foregroundStyle(Palette.textPrimary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .fill(Palette.accent.opacity(0.22))
                        )
                } else {
                    MarkdownLite(text: message.text, streaming: message.streaming == true)
                }
            }

            if !message.isUser { Spacer(minLength: 0) }
        }
    }

    private func reasoningChip(_ text: String) -> some View {
        Button {
            withAnimation(.snappy(duration: 0.18)) { showReasoning.toggle() }
        } label: {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 5) {
                    Image(systemName: "brain")
                        .font(.system(size: 10, weight: .semibold))
                    Text("思考")
                        .font(.system(size: 11, weight: .medium))
                    Image(systemName: showReasoning ? "chevron.up" : "chevron.down")
                        .font(.system(size: 8, weight: .bold))
                }
                .foregroundStyle(Palette.textTertiary)

                if showReasoning {
                    Text(text)
                        .font(.system(size: 12))
                        .foregroundStyle(Palette.textSecondary)
                        .lineSpacing(3)
                }
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(.white.opacity(0.04))
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 轻量 Markdown

struct MarkdownLite: View {
    var text: String
    var streaming: Bool

    private enum Block {
        case text(String)
        case code(String)
    }

    private var blocks: [Block] {
        var out: [Block] = []
        let parts = text.components(separatedBy: "```")
        for (index, part) in parts.enumerated() {
            if index % 2 == 1 {
                var lines = part.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
                if let first = lines.first, !first.isEmpty, !first.contains(" "), first.count < 16 {
                    lines.removeFirst()
                }
                out.append(.code(lines.joined(separator: "\n")))
            } else if !part.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                out.append(.text(part))
            }
        }
        return out
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                switch block {
                case .text(let raw):
                    Text(attributed(raw))
                        .font(.system(size: 15))
                        .foregroundStyle(Palette.textPrimary)
                        .lineSpacing(4)
                        .textSelection(.enabled)
                case .code(let code):
                    codeBlock(code)
                }
            }
            if streaming {
                StreamingCaret()
            }
        }
    }

    private func attributed(_ raw: String) -> AttributedString {
        var value = (try? AttributedString(
            markdown: raw,
            options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        )) ?? AttributedString(raw)
        value.font = .system(size: 15)
        value.foregroundColor = Palette.textPrimary
        return value
    }

    private func codeBlock(_ code: String) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            Text(code)
                .font(.mono(12.5))
                .foregroundStyle(Palette.textPrimary.opacity(0.9))
                .padding(12)
        }
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(.black.opacity(0.35))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(.white.opacity(0.07), lineWidth: 0.6)
                )
        )
    }
}

struct StreamingCaret: View {
    @State private var on = true

    var body: some View {
        RoundedRectangle(cornerRadius: 1.5)
            .fill(Palette.accent)
            .frame(width: 8, height: 15)
            .opacity(on ? 1 : 0.15)
            .task {
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 520_000_000)
                    withAnimation(.easeInOut(duration: 0.2)) { on.toggle() }
                }
            }
    }
}

// MARK: - 工具卡

struct ToolCard: View {
    var tool: ToolCall
    @State private var expanded = false

    private var statusColor: Color {
        switch tool.state {
        case .result: return Palette.mint
        case .error: return Palette.rose
        case .scheduled, .started, .progress: return Palette.amber
        case .batch: return Palette.violet
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.snappy(duration: 0.18)) { expanded.toggle() }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: tool.iconName)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Palette.textSecondary)
                        .frame(width: 22, height: 22)
                        .background(Circle().fill(.white.opacity(0.06)))

                    Text(tool.name)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(Palette.textPrimary)

                    Text(tool.summary)
                        .font(.system(size: 12))
                        .foregroundStyle(Palette.textTertiary)
                        .lineLimit(1)

                    Spacer(minLength: 4)

                    if tool.state.isRunning {
                        ProgressView()
                            .controlSize(.mini)
                            .tint(Palette.amber)
                    } else {
                        Circle().fill(statusColor).frame(width: 6, height: 6)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
            }
            .buttonStyle(.plain)

            if expanded, let output = tool.output, !output.isEmpty {
                ScrollView(.vertical, showsIndicators: false) {
                    Text(output)
                        .font(.mono(11.5))
                        .foregroundStyle(Palette.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .textSelection(.enabled)
                }
                .frame(maxHeight: 240)
                .background(.black.opacity(0.28))
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .glassCard(corner: 16)
    }
}

// MARK: - 审批卡

struct PermissionCard: View {
    @EnvironmentObject var model: AppModel
    var request: PermissionRequest

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 9) {
                Image(systemName: "hand.raised.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Palette.amber)
                Text(request.toolName)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Palette.textPrimary)
                Spacer()
            }

            if let detail = request.detail ?? request.reason, !detail.isEmpty {
                Text(detail)
                    .font(.mono(11.5))
                    .foregroundStyle(Palette.textSecondary)
                    .lineLimit(4)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            HStack(spacing: 9) {
                if let deny = request.primaryDeny {
                    Button {
                        Task { await model.answer(request, option: deny) }
                    } label: {
                        Text(deny.name)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Palette.textPrimary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(.white.opacity(0.08)))
                    }
                    .buttonStyle(.plain)
                }
                if let allow = request.primaryAllow {
                    Button {
                        Task { await model.answer(request, option: allow) }
                    } label: {
                        Text(allow.name)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(Palette.ink)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(Palette.accent))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(14)
        .glassCard(corner: 18)
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Palette.amber.opacity(0.28), lineWidth: 0.8)
        )
    }
}
