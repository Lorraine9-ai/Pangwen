# 旁问 · Pangwen

旁问是一个 macOS 菜单栏应用。在 Codex 里读到想追问的地方，按 **⌥⌘J** 打开侧窗，直接提问。无需选中文字，主对话会留在原处。点顶部第二行可以指定较早的回答，按 **⌘K** 可以找回以前的侧聊和草稿。

[使用说明](./旁问使用说明.md) · [界面示例](./旁问示例.png)

## 下载后，欢迎来打个招呼

如果你下载了旁问，欢迎[在 GitHub Issues 留句话](https://github.com/Lorraine9-ai/Pangwen/issues/new?title=Hello%20Pangwen)，说说你想用它解决什么问题，或者哪项功能对你最有帮助。**留言完全自愿，下载前无需联系。** 留言会公开显示，请勿贴出私人对话或密钥。

旁问目前公开源码，暂未为项目本身添加许可证。`Resources/vendor` 中的许可声明仅适用于相应的第三方组件。

## 使用前

需要 Apple 芯片 Mac、本机 Codex 和能使用 GPT-6.3 Astra 的 ChatGPT 账号。发问会使用该账号的额度。侧聊与草稿以未单独加密的 JSON 文件保存在本机。发送时，旁问会把所选问答、最多两轮前文、近期侧聊和新问题交给 Codex。在顶部选择「独立侧聊」可不附带主对话原文。

## 编译

在 Apple 芯片 Mac 上安装 Xcode 或命令行工具，进入本目录后执行以下命令。目标目录不能已有同名应用。

```sh
./build.sh ./build
open ./build/旁问.app
```

生成适用于 macOS 14 以上 arm64 的本地临时签名应用，不含 Apple 开发者证书或公证。重新构建可给脚本传入一个新目录。编译无需联网。已在 macOS 27.3、Swift 6.4.4 和 ChatGPT 内置的 Codex CLI 0.178.0-alpha.5 上测试。

## 测试

```sh
./test.sh
./test.sh --ui
```

第一条命令通过 Python 3 生成模拟的 Codex 数据库，并运行离线 Swift 断言。第二条额外启动隔离的 WebKit 窗口，检查输入法、引用、历史记录、公式、长回答、深色模式和布局，截图会留在脚本打印的临时目录中。

如果需要验证已登录的真实 Codex 模型，运行 `PANGWEN_LIVE=1 ./test.sh --ui`。这会使用一次账号额度提问，内容只来自测试夹具。测试默认关闭联网提问。另一个测试入口 `Tests/Live.swift` 会读取当前本地对话的元数据和文本长度，只有指定 `--live` 才发送预置的虚构问答，可与 `Sources/Context.swift` 和 `Sources/Astra.swift` 一起编译。

## 实现与兼容性

- `Sources/Window.swift` 实现浮窗、拖动、隐藏、快捷键、菜单栏、文件导出以及本地 WebKit 消息桥。窗口只加载应用包内的入口页面，阻止页面导航和第三方资源加载。
- `Sources/Context.swift` 以只读方式读取桌面端当前会话、标题以及对话中可见的问答文字。依赖本机的 `.codex-global-state.sqlite`、`state_5.sqlite` 和 `thread_history_1.sqlite`。这些内部格式可能随版本变化。找不到当前会话时不会自动选择最近有更新的后台任务。
- `Sources/Conversations.swift` 处理按主对话组织的侧聊、草稿锚点、原文长度限制、保存与中断恢复。使用用户私有目录、原子写入和 0600 文件权限。损坏的记录文件会保留，不覆盖原件。
- `Sources/Astra.swift` 经 [Codex App Server](https://learn.chatgpt.com/docs/app-server) 的标准输入输出进行 JSON-RPC 通信。确认登录类型、只读沙盒、临时线程与模型标识后才发送。每次请求使用单独的临时线程，不对桌面主线程调用 resume、fork、turn/start 或 turn/interrupt。生成时接收增量文本，检测到模型改道会中止。程序不直接读取或复制认证文件。可参考 [GPT-6.3 Astra 模型页](https://developers.openai.com/api/docs/models/gpt-6.3-astra)。
- `Resources` 提供中文界面以及离线 Markdown、数学公式渲染。随包附有 markdown-it 15.1.0 和 KaTeX 0.19.1 的 MIT 许可，见 `Resources/vendor`。渲染禁用原始 HTML，数学排版使用非信任模式。

## 相关项目

[Aside](https://github.com/vignesh07/aside) 提供多种编码助手的会话浏览和持久侧聊。[codex-side-fork](https://github.com/transcendr/codex-side-fork) 侧重找回、导出和延续侧聊。[codex-sidechat-persistence](https://github.com/itzrnvr/codex-sidechat-persistence) 采用修改桌面包的方案。旁问的窗口和会话逻辑为本地独立实现，未应用上述补丁。
