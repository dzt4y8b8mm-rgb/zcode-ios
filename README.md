# ZCode Mobile

iOS 26 原生的 ZCode 手机端：在手机上接入你的电脑，让 ZCode 在电脑上干活，你在手机上看结果、批审批、敲命令。当前版本 0.1.2。

自用项目，豆包 AI 编写。仓库只当出包机，不发布 Release，IPA 固定落在 `dist/`。

## 下载最新包

- IPA：`https://github.com/dzt4y8b8mm-rgb/zcode-ios/raw/main/dist/ZCodeMobile.ipa`
- 校验：`https://github.com/dzt4y8b8mm-rgb/zcode-ios/raw/main/dist/checksum.txt`

未签名包，用 SideStore / AltStore 签名后安装。

## 组成

| 部分 | 跑在哪 | 作用 |
| --- | --- | --- |
| `ZCodeMobile/` | iPhone | SwiftUI 客户端，官方 Liquid Glass，原生 TabView |
| `bridge/` | 你的电脑 | Node 桥接，把会话/文件/终端/审查暴露成一条 WebSocket |
| `scripts/make_app_icon.py` | 构建时 | 备用图标脚本（当前 CI 用 macOS 自带 `sips`） |
| `.github/workflows/build.yml` | GitHub Actions | 云端 macOS 出未签名 IPA，提交到 `dist/` |

## 上手

1. 电脑上装 Node 18+，进 `bridge/` 跑 `npm install`。
2. 双击 `bridge/start.cmd`（或 `node server.mjs --workspace 你的项目路径`），窗口会打出 `ws://192.168.x.x:8787/zcode?token=...` 和二维码。
3. 手机上打开 App，扫**这个**二维码，或粘贴那条地址。
4. 点右上角笔图标新建会话，直接下指令。

> 扫 ZCode 桌面 App 左下角那张官方远控二维码是不行的——那是 `zcode.z.ai/remote` 私有协议，本版走自建桥接。App 会弹窗告诉你这件事。

## 能力

| 能力 | 状态 |
| --- | --- |
| 扫码 / 粘贴配对、钥匙串记忆、断线退避重连 | 已实现（4 次失败后弹窗说明并停下） |
| 会话列表、新建、打开、流式对话、中断 | 已实现 |
| 审批卡 | 已实现（桥接侧目前只回收应答，不阻断） |
| 文件树、文件预览、git 改动、终端命令 | 已实现 |
| 跑完本地提醒 | 已实现（免签无 APNs） |
| 诊断日志 | 已实现，保留 1/7/15/30/永久，可复制、可导出 |
| 界面 | iOS 26 官方 `glassEffect` + 原生 TabView |

## 更新日志

**0.1.2（2026-12-28）**
- 界面全部换成 iOS 26 官方 Liquid Glass（`glassEffect`），删除自绘材质、高光、描边；底栏改成系统原生 TabView。
- 修：扫码后一直停在“未连接电脑”。现在识别到官方远控码会直接弹窗说明；连不上电脑重试 4 次后弹窗告知排查步骤，不再无限转圈。
- 新增诊断日志：连接、请求、事件、错误全部落盘，保留时长可选；我的 → 诊断日志里可看、可复制、可导出。
- 错误一律用弹窗，页面不再只给一行小字。

**0.1.1（2026-12-28）**
- 修：玻璃层用 `ZStack` 包内容，Shape 吃掉父级全部空间，导致首页、底栏、“连接电脑”页的玻璃背景撑成满屏。
- 新增 AppIcon，用 ZCode 桌面端图标（Apache-2.0）。

**0.1.0（2026-12-28）**
- 首个可安装包：三个主页面、会话流、面板、配对、本地提醒。

## 已知限制

1. **官方中继没接**。`zcode.z.ai/remote/v4` 的帧是私有 `zcode-protocol-v4`（分片 + CRC32），纯原生复刻成本不可控，本版走自建桥接。
2. **无付费开发者账号**。IPA 未签名，靠 SideStore 签名；无 APNs，提醒只能本地通知。
3. **会话不是真多轮**。桥接用 `zcode --prompt` 单轮执行。
4. **macOS runner**。`macos-26` / `macos-15` 在本仓库排队 15 分钟后被取消，必须用 `macos-26-intel`。

## 构建

push 到 `main` 自动编译，成功后把 IPA 提交回 `dist/`（`dist/**` 不触发新构建）。需 macOS + Xcode 26 本地构建时：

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
| [zai-org/ZCode](https://github.com/zai-org/ZCode) | Z.ai | Apache-2.0 | 远控架构与 relay v2 配对流程；**App 图标直接用其 `packages/desktop/build/icons/1024x1024.png`**；未复制私有二进制帧代码 |
| [kingsword09/zcode-cli](https://github.com/kingsword09/zcode-cli) | kingsword09 | MIT | 会话与流式事件的语义边界 |
| [Leeeon233/acp-extension-zcode](https://github.com/Leeeon233/ACP-extension-ZCode) | Leeeeon233 | 未声明许可 | 仅参考 CLI stdio JSON-RPC 的方法名与事件名，未复制代码 |

本项目自身：MIT。
