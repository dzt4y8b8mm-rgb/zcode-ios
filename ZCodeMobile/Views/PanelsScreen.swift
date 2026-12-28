import SwiftUI
import UIKit

enum PanelSegment: String, CaseIterable {
    case files = "文件"
    case terminal = "终端"
    case review = "审查"
}

struct PanelsScreen: View {
    @EnvironmentObject var model: AppModel
    @State private var segment: PanelSegment = .files
    @State private var selectedDiff: DiffFile?

    var body: some View {
        VStack(spacing: 12) {
            segmentBar

            Group {
                switch segment {
                case .files: filesPane
                case .terminal: TerminalPane()
                case .review: reviewPane
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(.horizontal, 14)
        .padding(.top, 8)
        .padding(.bottom, 76)
    }

    private var segmentBar: some View {
        HStack(spacing: 4) {
            ForEach(PanelSegment.allCases, id: \.self) { item in
                Button {
                    withAnimation(.snappy(duration: 0.18)) { segment = item }
                    UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                } label: {
                    Text(item.rawValue)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(segment == item ? Palette.textPrimary : Palette.textTertiary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background {
                            if segment == item {
                                Capsule().fill(.white.opacity(0.10))
                            }
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(5)
        .glassCard(corner: 20)
    }

    private var filesPane: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                if model.files.isEmpty {
                    placeholder("folder", model.link.isOnline ? "空工作区" : "未连接电脑")
                }
                ForEach(model.files) { node in
                    Button {
                        if node.isDirectory {
                            Task { await model.loadFiles(path: node.path) }
                        } else {
                            Task { await model.readFile(node) }
                        }
                    } label: {
                        fileRow(node)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 6)
        }
        .glassCard(corner: 20)
        .task {
            if model.files.isEmpty, model.link.isOnline { await model.loadFiles() }
        }
        .refreshable { await model.loadFiles() }
        .sheet(item: $model.openFile) { file in
            FilePreviewSheet(file: file)
                .presentationDetents([.large])
                .presentationBackground(.clear)
        }
    }

    private func fileRow(_ node: FileNode) -> some View {
        HStack(spacing: 9) {
            Image(systemName: node.isDirectory ? "folder.fill" : "doc.text")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(node.isDirectory ? Palette.amber : Palette.textTertiary)
                .frame(width: 18)
            Text(node.name)
                .font(.system(size: 13, weight: node.isDirectory ? .semibold : .regular))
                .foregroundStyle(Palette.textPrimary.opacity(node.depth > 1 ? 0.82 : 1))
                .lineLimit(1)
            Spacer(minLength: 4)
            if let size = node.size {
                Text(byteLabel(size))
                    .font(.mono(10))
                    .foregroundStyle(Palette.textTertiary)
            }
        }
        .padding(.leading, 16 + CGFloat(node.depth) * 12)
        .padding(.trailing, 16)
        .padding(.vertical, 9)
        .contentShape(Rectangle())
    }

    private func byteLabel(_ size: Int) -> String {
        if size < 1024 { return "\(size) B" }
        if size < 1024 * 1024 { return String(format: "%.1f KB", Double(size) / 1024) }
        return String(format: "%.1f MB", Double(size) / 1048576)
    }

    private var reviewPane: some View {
        ScrollView {
            LazyVStack(spacing: 9) {
                if model.diffs.isEmpty {
                    placeholder("checkmark.seal", model.link.isOnline ? "没有待审改动" : "未连接电脑")
                }
                ForEach(model.diffs) { diff in
                    Button {
                        selectedDiff = diff
                    } label: {
                        HStack(spacing: 9) {
                            Text(diff.status)
                                .font(.mono(10))
                                .foregroundStyle(statusColor(diff.status))
                                .frame(width: 16)
                            Text(diff.path)
                                .font(.mono(11.5))
                                .foregroundStyle(Palette.textPrimary)
                                .lineLimit(1)
                            Spacer(minLength: 4)
                            Text("+\(diff.added)")
                                .font(.mono(10))
                                .foregroundStyle(Palette.mint)
                            Text("-\(diff.removed)")
                                .font(.mono(10))
                                .foregroundStyle(Palette.rose)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(6)
        }
        .glassCard(corner: 20)
        .refreshable { await model.loadDiff() }
        .task {
            if model.diffs.isEmpty, model.link.isOnline { await model.loadDiff() }
        }
        .sheet(item: $selectedDiff) { diff in
            DiffSheet(diff: diff)
                .presentationDetents([.large])
                .presentationBackground(.clear)
        }
    }

    private func statusColor(_ status: String) -> Color {
        switch status.uppercased() {
        case "A", "??": return Palette.mint
        case "D": return Palette.rose
        default: return Palette.amber
        }
    }

    private func placeholder(_ icon: String, _ text: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 24, weight: .light))
                .foregroundStyle(Palette.textTertiary)
            Text(text)
                .font(.system(size: 12))
                .foregroundStyle(Palette.textTertiary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 60)
    }
}

struct TerminalPane: View {
    @EnvironmentObject var model: AppModel
    @State private var command = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 2) {
                        ForEach(Array(model.terminalLines.enumerated()), id: \.offset) { _, line in
                            Text(line)
                                .font(.mono(11.5))
                                .foregroundStyle(line.hasPrefix("$ ") ? Palette.accent : Palette.textSecondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .textSelection(.enabled)
                        }
                        Color.clear.frame(height: 1).id("end")
                    }
                    .padding(14)
                }
                .onChange(of: model.terminalLines.count) { _, _ in
                    withAnimation(.easeOut(duration: 0.15)) { proxy.scrollTo("end", anchor: .bottom) }
                }
            }

            HStack(spacing: 8) {
                Text("$")
                    .font(.mono(12))
                    .foregroundStyle(Palette.accent)
                TextField("命令", text: $command)
                    .textFieldStyle(.plain)
                    .font(.mono(12))
                    .foregroundStyle(Palette.textPrimary)
                    .focused($focused)
                    .submitLabel(.go)
                    .onSubmit(send)
                Button(action: send) {
                    Image(systemName: "return")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(canSend ? Palette.ink : Palette.textTertiary)
                        .frame(width: 26, height: 26)
                        .background(Circle().fill(canSend ? Palette.accent : Color.white.opacity(0.10)))
                }
                .disabled(!canSend)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(.black.opacity(0.25))
        }
        .glassCard(corner: 20)
    }

    private var canSend: Bool {
        model.link.isOnline && !command.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func send() {
        let value = command.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return }
        command = ""
        Task { await model.runCommand(value) }
    }
}

struct FilePreviewSheet: View {
    @Environment(\.dismiss) private var dismiss
    var file: FileContent

    var body: some View {
        ZStack {
            AmbientBackground()
            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    Text(file.path)
                        .font(.mono(11))
                        .foregroundStyle(Palette.textSecondary)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    if file.truncated {
                        Text("截断")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(Palette.amber)
                    }
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Palette.textSecondary)
                            .frame(width: 28, height: 28)
                            .background(Circle().fill(.white.opacity(0.08)))
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)

                ScrollView([.horizontal, .vertical]) {
                    Text(file.text)
                        .font(.mono(11.5))
                        .foregroundStyle(Palette.textPrimary.opacity(0.92))
                        .padding(14)
                        .textSelection(.enabled)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(.black.opacity(0.3))
            }
        }
    }
}

struct DiffSheet: View {
    @Environment(\.dismiss) private var dismiss
    var diff: DiffFile

    var body: some View {
        ZStack {
            AmbientBackground()
            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    Text(diff.path)
                        .font(.mono(11))
                        .foregroundStyle(Palette.textSecondary)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Palette.textSecondary)
                            .frame(width: 28, height: 28)
                            .background(Circle().fill(.white.opacity(0.08)))
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)

                ScrollView([.horizontal, .vertical]) {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(diff.patch.split(separator: "\n", omittingEmptySubsequences: false).enumerated()), id: \.offset) { _, raw in
                            let line = String(raw)
                            Text(line.isEmpty ? " " : line)
                                .font(.mono(11))
                                .foregroundStyle(lineColor(line))
                                .padding(.horizontal, 10)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(lineBackground(line))
                        }
                    }
                    .padding(.vertical, 6)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(.black.opacity(0.3))
            }
        }
    }

    private func lineColor(_ line: String) -> Color {
        if line.hasPrefix("+") && !line.hasPrefix("+++") { return Palette.mint }
        if line.hasPrefix("-") && !line.hasPrefix("---") { return Palette.rose }
        if line.hasPrefix("@@") { return Palette.violet }
        return Palette.textSecondary
    }

    private func lineBackground(_ line: String) -> Color {
        if line.hasPrefix("+") && !line.hasPrefix("+++") { return Palette.mint.opacity(0.08) }
        if line.hasPrefix("-") && !line.hasPrefix("---") { return Palette.rose.opacity(0.08) }
        return .clear
    }
}
