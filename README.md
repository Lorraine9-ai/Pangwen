# 旁问 · Pangwen 1.1

在 Codex 里读到想追问的地方，按 **⌥⌘J** 呼出侧窗，直接问“原文哪一节提到了这个？”或“画图说明这一步”。主对话留在原处，侧聊会按会话保存在本机。使用当前 ChatGPT 登录，答疑模型固定为 GPT-6.3 Astra。

[使用说明](./旁问使用说明.md) · [图解示例](./旁问图解.png) · [原文引用](./旁问引用.png) · [公式与表格](./旁问示例.png)

| 在侧聊里做什么 | 怎样操作 |
| --- | --- |
| 同步 Codex | 默认跟随当前本机会话，点第二行搜索完整问答。点书本查看原文，点引号指定某一段。 |
| 追问前面的回答 | 直接提问，或指定轮次。选择含前文、全会话或仅本轮。点回答里的轮次标记可回看原文。 |
| 画图解释 | 点输入框下的“图解”。分步图解可播放、放大、逐步追问和导出 PNG。也可以选择生成插图并围绕这张图追问。 |
| 控制窗口 | 深色半透明、白字、无描边，背景深浅可调。默认按系统窗口顺序显示，手动点亮图钉才会置顶。 |
| 保存与恢复 | 关闭只隐藏。⌘K 可查找历史记录、图解、插图和草稿，⌘N 新建侧聊。 |

<img src="./旁问图解.png" alt="第九轮提问，定位第三轮的练习并逐步演示选择排序" width="380">

## 下载后，欢迎来打个招呼

如果你下载了旁问，欢迎[在 GitHub Issues 留句话](https://github.com/Lorraine9-ai/Pangwen/issues/new?title=Hello%20Pangwen)，说说你想用它解决什么问题，或者哪项功能对你最有帮助。**留言完全自愿，下载前无需联系。** 留言会公开显示，请勿贴出私人对话或密钥。

旁问目前公开源码，暂未为项目本身添加许可证。`Resources/vendor` 中的许可声明仅适用于相应的第三方组件。

## 使用前

需要 Apple 芯片 Mac、本机 Codex 和能使用 GPT-6.3 Astra 的 ChatGPT 账号。问答和插图使用相应的账号额度。侧聊与草稿以未单独加密的 JSON 保存在本机，插图单独存为 PNG。发送时才会把所选范围内的主对话文字、近期侧聊和问题交给 Codex，超长内容按相关性节选。独立侧聊不带主对话原文。仅显式选择“追问这张图”才随追问发送该插图。

同步依赖桌面端已经写入本机的文字，无法自动判断你正在阅读的段落，也不读取主对话附件。多窗口或同步延迟时请核对顶部的会话名和轮次。升级自 1.0 会保留侧聊和草稿，重置默认置顶。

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

默认测试不发送问题。窗口测试还会验证普通窗口遮挡、手动置顶、无边框缩放、背景透明度、跨轮引用与画图。以下额外测试需要联网并会使用账号额度，使用虚构课程和示例图片。

- `PANGWEN_LIVE=1 ./test.sh --ui` 验证真实文字问答、从第 9 轮定位第 3 轮并生成交互图解。
- `PANGWEN_IMAGE=1 ./test.sh --ui` 生成一张教学插图，再向模型发送该图和一个追问。
- `Tests/Live.swift` 另提供命令行检查。和 `Sources/{Context,Sync,Visual,Astra,Conversations}.swift` 一起编译，`--local` 仅输出本机会话的计数与同步状态，`--live` 和 `--image` 分别向模型发送虚构练习或图像请求。

## 实现与兼容性

- `Sources/Window.swift` 实现浮窗、拖动、隐藏、快捷键、菜单栏、文件导出以及本地 WebKit 消息桥。窗口只加载应用包内的入口页面，阻止页面导航和第三方资源加载。
- `Sources/Context.swift` 以只读方式读取桌面端当前会话、标题以及对话中可见的问答文字。依赖本机的 `.codex-global-state.sqlite`、`state_5.sqlite` 和 `thread_history_1.sqlite`。这些内部格式可能随版本变化。找不到当前会话时不会自动选择最近有更新的后台任务。
- `Sources/Sync.swift` 在当前会话中全文检索并组装按时间排列的问答。主对话文字预算约 180,000 个 UTF-8 字节，最多 400 轮。超长时优先保留焦点、明确指定的轮次、关键词附近的片段及部分前文，界面给出节选提示。模型收到轮次编号，实际对话与消息标识只用于本机映射。
- `Sources/Conversations.swift` 处理侧聊、引用、草稿、保存与中断恢复。使用用户私有目录、原子写入和 0600 文件权限。损坏的记录文件会保留，不覆盖原件。
- `Sources/Astra.swift` 经 [Codex App Server](https://learn.chatgpt.com/docs/app-server) 的标准输入输出进行 JSON-RPC 通信。确认登录类型、只读沙盒、临时线程与模型标识后才发送。每次请求使用单独的临时线程，不对桌面主线程调用 resume、fork、turn/start 或 turn/interrupt。生成时接收增量文本，检测到模型改道会中止。程序不直接读取或复制认证文件。可参考 [GPT-6.3 Astra 模型页](https://developers.openai.com/api/docs/models/gpt-6.3-astra)。
- `Resources/diagrams.js` 用受限的结构化数据在本地 Canvas 绘制分步图解。支持数组、流程、数值比较、坐标图与自由示意图。不会执行模型提供的脚本或加载外链图片。`Sources/Visual.swift` 校验内置图像生成工具返回的 PNG，图像文件仅按本地随机标识读取。
- `Resources` 提供中文界面以及离线 Markdown、数学公式渲染。随包附有 markdown-it 15.1.0 和 KaTeX 0.19.1 的 MIT 许可，见 `Resources/vendor`。渲染禁用原始 HTML，数学排版使用非信任模式。

## 相关项目

[Aside](https://github.com/vignesh07/aside) 提供多种编码助手的会话浏览和持久侧聊。[codex-side-fork](https://github.com/transcendr/codex-side-fork) 侧重找回、导出和延续侧聊。[codex-sidechat-persistence](https://github.com/itzrnvr/codex-sidechat-persistence) 采用修改桌面包的方案。旁问的窗口和会话逻辑为本地独立实现，未应用上述补丁。
