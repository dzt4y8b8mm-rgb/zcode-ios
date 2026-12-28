# ZCode Mobile

iOS 26 原生的 ZCode 手机端：在手机上接入你的电脑，让 ZCode 在电脑上干活，你在手机上看结果、批审批、敲命令。

当前版本 0.1.1。豆包 AI 编写，完全开源免费。

## 组成

| 部分 | 跑在哪 | 作用 |
| --- | --- | --- |
| `ZCodeMobile/` | iPhone | SwiftUI 客户端，Liquid Glass 界面，三个主页面 |
| `bridge/` | 你的电脑 | Node 桥接，把会话/文件/终端/审查暴露成一条 WebSocket |
| `scripts/make_app_icon.py` | 构建时 | 把 ZCode 桌面端图标转成无 alpha 的 1024 AppIcon |
| `.github/workflows/build.yml` | GitHub Actions | 云端 macOS 出未签名 IPA 并发布 Release |

## 上手四步

1. 电脑上装 Node 18+，进 `bridge/` 跑 `npm install`。
2. 双击 `bridge/start.cmd`（或 `node server.mjs --workspace 你的项目路径`）。窗口里会打出 `ws://192.168.x.x:8787/zcode?token=...`。
3. 手机装 IPA（见下面构建），打开 App，点“连接电脑”，扫窗口里的二维码或粘贴那条地址。
4. 点“+”开新对话，直接下指令。

## 能力现状

| 能力 | 状态 |
| --- | --- |
| 扫码/粘贴配对、钥匙串记忆、断线退避重连 | 已实现 |
| 会话列表、新建、打开、流式对话、中断 | 已实现 |
| 审批卡（工具调用要权限时手机上点） | 已实现（桥接侧目前只回收应答，不阻断） |
| 文件树、文件预览、git 改动、终端命令 | 已实现 |
| 跑完本地提醒 | 已实现（免签无 APNs，只能 App 在后台时发） |
| 应用图标 | 沿用 ZCode 桌面端图标（Apache-2.0） |
| 直接用官方 `zcode.z.ai/remote` 中继 | 未做，见下方说明 |

## 更新日志

**0.1.1（2026-12-28）**
- 修：玻璃层用 `ZStack` 包内容，Shape 吃掉父级全部空间，导致首页、底栏、“连接电脑”页的玻璃背景撑成满屏、内容被盖住。改为 `background` 语义。
- 新增：AppIcon 用 ZCode 桌面端图标（构建时由脚本转成 1024 无 alpha）。

**0.1.0（2026-12-28）**
- 首个可安装包：三个主页面、会话流、面板、配对、本地提醒。

## 已知限制

1. **官方中继没接**。ZCode 官方手机远控走 `zcode.z.ai/remote/v4`，帧格式是私有的 `zcode-protocol-v4`（分片 + CRC32 二进制帧），纯原生复刻需把整条二进制协议和全部业务 RPC 重建，成本不可控且会随版本碎裂。本版走自建桥接。
2. **没有 Apple 付费开发者账号**。IPA 未签名，靠 SideStore 签名安装；没有 APNs 推送，提醒只能是本地通知。
3. **Z.ai 账号登录未接入**。桥接用一次性 token 配对；对话能力来自电脑上的 ZCode CLI。
4. **会话不是真多轮**。当前桥接用 `zcode --prompt` 单轮执行，每轮不带历史上下文。
5. **macOS runner 排队**。GitHub 免费 macOS runner 在 `macos-26` / `macos-15` 上会排 15 分钟不分派后被系统取消，目前改用 `macos-26-intel` 才能正常拿到机器。

## 构建

Actions 自动出包：push 到 `main` 会跑一次并发布 Release；打 `v*` 标签也会跑。

本地（需要 macOS + Xcode 26）：

```bash
curl -sSL -o xcodegen.zip https://github.com/yonaskolb/XcodeGen/releases/download/2.49.1/xcodegen.zip
unzip -q xcodegen.zip && ./xcodegen/bin/xcodegen generate
xcodebuild -project ZCodeMobile.xcodeproj -scheme ZCodeMobile \
  -sdk iphoneos -configuration Release -destination 'generic/platform=iOS' \
  CODE_SIGNING_ALLOWED=NO build
```

## 桥接协议（v1）

连接 `ws://host:port/zcode`，首包 `{"v":1,"type":"hello","token":"..."}`。请求 `{id, method, params}`，应答 `{id, result}` 或 `{id, error:{code,message}}`，事件 `{event, params}`。

方法：`state`、`sessions.list`、`session.create`、`session.open`、`session.send`、`session.stop`、`permission.respond`、`files.tree`、`files.read`、`review.diff`、`terminal.exec`。

## 上游项目与致谢

| 项目 | 作者 | 许可证 | 参考了什么 |
| --- | --- | --- | --- |
| [zai-org/ZCode](https://github.com/zai-org/ZCode) | Z.ai | Apache-2.0 | 远控架构与 relay v2 配对流程（`docs/web-remote-control/`），用于判断可行性；**App 图标直接使用其 `packages/desktop/build/icons/1024x1024.png`**；未复制私有二进制帧代码 |
| [kingsword09/zcode-cli](https://github.com/kingsword09/zcode-cli) | kingsword09 | MIT | 会话与流式事件的语义边界 |
| [Leeeon233/acp-extension-zcode](https://github.com/Leeeon233/ACP-extension-ZCode) | Leeeeon233 | 未声明许可 | 仅参考 CLI stdio JSON-RPC 的方法名与事件名，未复制代码 |

本项目自身：MIT。
