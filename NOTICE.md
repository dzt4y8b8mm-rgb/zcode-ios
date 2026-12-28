# NOTICE

ZCode Mobile（`dzt4y8b8mm-rgb/zcode-ios`）。

## 第三方参考

### zai-org/ZCode
- 地址：https://github.com/zai-org/ZCode
- 作者：Z.ai
- 许可证：Apache License 2.0
- 参考内容：`docs/web-remote-control/` 下的远控架构、relay v2 配对与 token 流程、WebSocket 错误码与心跳参数。仅用于评估官方链路的可行性；本项目未复制其 `zcode-protocol-v4` 私有二进制帧实现，也未链接其代码。

### kingsword09/zcode-cli
- 地址：https://github.com/kingsword09/zcode-cli
- 作者：kingsword09
- 许可证：MIT
- 参考内容：会话生命周期与流式事件（`turn.started`、`model.streaming`、`turn.completed`）的语义划分，用于设计桥接到手机的会话事件。未复制代码。

### Leeeon233/acp-extension-zcode
- 地址：https://github.com/Leeeon233/ACP-extension-ZCode
- 作者：Leeeon233
- 许可证：未声明许可，仅参考接口路径，未复制代码
- 参考内容：`docs/PROTOCOL.md` 中 CLI stdio JSON-RPC 的方法名（`session/create`、`session/send`、`session/subscribe` 等）与通知名，用于设计后续真多轮方案。

## 本项目

- 许可证：MIT
- 编写：豆包 AI
- 声明：未签名 IPA，仅用于自用与学习，不提供任何形式的担保。
