import Foundation

// 面板与工作区数据：文件树、文件预览、代码审查、终端命令。
extension AppModel {
    func loadFiles(path: String = "") async {
        do {
            let raw = try await client.request("files.tree", [
                "workspaceKey": workspaces.first?.id ?? "",
                "path": path
            ])
            if let dict = raw as? [String: Any], let list = dict["entries"] as? [[String: Any]] {
                files = list.compactMap { d in
                    guard let p = d["path"] as? String else { return nil }
                    return FileNode(
                        path: p,
                        name: d["name"] as? String ?? (p as NSString).lastPathComponent,
                        isDirectory: d["dir"] as? Bool ?? false,
                        depth: d["depth"] as? Int ?? 0,
                        size: d["size"] as? Int
                    )
                }
            }
        } catch {
            toast = error.localizedDescription
        }
    }

    func readFile(_ node: FileNode) async {
        do {
            let raw = try await client.request("files.read", [
                "workspaceKey": workspaces.first?.id ?? "",
                "path": node.path
            ])
            if let dict = raw as? [String: Any] {
                openFile = FileContent(
                    path: dict["path"] as? String ?? node.path,
                    text: dict["text"] as? String ?? "",
                    truncated: dict["truncated"] as? Bool ?? false,
                    language: dict["language"] as? String
                )
            }
        } catch {
            toast = error.localizedDescription
        }
    }

    func loadDiff() async {
        do {
            let raw = try await client.request("review.diff", ["workspaceKey": workspaces.first?.id ?? ""])
            if let dict = raw as? [String: Any], let list = dict["files"] as? [[String: Any]] {
                diffs = list.compactMap { d in
                    guard let p = d["path"] as? String else { return nil }
                    return DiffFile(
                        path: p,
                        status: d["status"] as? String ?? "M",
                        added: d["added"] as? Int ?? 0,
                        removed: d["removed"] as? Int ?? 0,
                        patch: d["patch"] as? String ?? ""
                    )
                }
            }
        } catch {
            toast = error.localizedDescription
        }
    }

    func runCommand(_ command: String) async {
        terminalLines.append("$ \(command)")
        do {
            let raw = try await client.request("terminal.exec", [
                "workspaceKey": workspaces.first?.id ?? "",
                "command": command
            ])
            if let dict = raw as? [String: Any] {
                let out = dict["stdout"] as? String ?? ""
                let err = dict["stderr"] as? String ?? ""
                if !out.isEmpty {
                    terminalLines.append(contentsOf: out.split(separator: "\n", omittingEmptySubsequences: false).map(String.init))
                }
                if !err.isEmpty {
                    terminalLines.append(contentsOf: err.split(separator: "\n", omittingEmptySubsequences: false).map(String.init))
                }
            }
        } catch {
            terminalLines.append(error.localizedDescription)
        }
    }
}
