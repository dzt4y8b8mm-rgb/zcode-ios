# NOTICE

ZCode Mobile（`dzt4y8b8mm-rgb/zcode-ios`）。

## 第三方参考

### zai-org/ZCode
- 地址：https://github.com/zai-org/ZCode
- 作者：Z.ai
- 许可证：Apache License 2.0
- 参考内容：
  - `docs/web-remote-control/` 下的远控架构、relay v2 配对与 token 流程、WebSocket 错误码与心跳参数，用于评估官方链路可行性；未复制 `zcode-protocol-v4` 私有二进制帧实现。
  - **App 图标**：`packages/desktop/build/icons/1024x1024.png`（ZCode 桌面端图标）在构建时由 `scripts/make_app_icon.py` 转为 1024×1024 无 alpha 的 iOS AppIcon，未做任何图形修改。图标版权归 Z.ai，遵循 Apache-2.0。

### kingsword09/zcode-cli
- 地址：https://github.com/kingsword09/zcode-cli
- 许可证：MIT
- 参考内容：会话生命周期与流式事件（`turn.started`、`model.streaming`、`turn.completed`）的语义划分。未复制代码。

### Leeeon233/acp-extension-zcode
- 地址：https://github.com/Leeeon233/ACP-extension-ZCode
- 许可证：未声明许可，仅参考接口路径，未复制代码
- 参考内容：`docs/PROTOCOL.md` 中 CLI stdio JSON-RPC 的方法名与通知名。

## 本项目

- 许可证：MIT（不含上游图标与代码）
- 编写：豆包 AI
- 声明：未签名 IPA，仅用于自用与学习，不提供任何形式的担保。
