# Sshairy 0.4.3

<!-- zh -->
新增「积云」和「凝露」两套界面风格。Windows 轻量模式降低了多终端切换与打开设置时的内存占用。Airy 和 MCP 新增可选的无人值守模式，手机端也能调整桌面 Airy 的模型和审批方式。

## 外观与性能

- 在「设置 → 外观」中实时预览晴空、积云和凝露。三种风格都能搭配原有六套配色和浅色、深色模式，切换风格会保留你的配色。
- 积云通过分层卡片和凹入式控件区分层次。凝露采用玻璃圆角高光和半透明表面，浅色模式下的边缘更清晰。
- Windows 轻量模式减少终端切换时的整屏快照。大型设置窗口保留玻璃边缘，省去背景模糊，降低打开设置时的内存峰值。高性能模式仍可能占用较多内存。

## Airy 与文件传输

- 新增需要明确确认的无人值守模式。MCP 可按主机限定范围。启用前请核对授权，文件传输冲突可成批交给智能体处理（#13）。
- 隐私过滤可在发送文件内容前遮盖敏感值。终端内联 AI 改用原生工具调用，并提供兼容选项。连续追问会保留上下文。
- AI 设置会标出具体出错字段，关闭时保护未填写完整的配置（#15）。文件列表会区分空文件夹和筛选后无匹配项（#14）。

## 手机与桌面连接

- 手机端可切换桌面 Airy 的模型与审批模式，并查看上下文用量。滑动终端可浏览历史输出，摇杆支持四向方向键。
- 改进已保存主机的搜索提示、可选同步和手机配对说明（#16）。

## 下载

- Windows x64 与 ARM64 均提供安装版、无版本号的便携版 EXE，以及供应用内更新使用的 ZIP
- macOS 提供适用于 Apple 芯片和 Intel 的通用 DMG 与 ZIP，使用自签名证书签名
- Linux x64 提供 AppImage 和 deb
- Android 8.0 及以上可选择 `arm64-v8a`、`armeabi-v7a` 或 `x86_64` APK，沿用预览版签名，可直接覆盖安装
- iOS 提供未签名 IPA，需要自行签名后安装

[查看自 v0.4.0 起的全部提交](https://github.com/Marchen-orz/sshairy/compare/v0.4.0...v0.4.3)
<!-- /zh -->

<!-- en -->
Two new interface styles join Clear. Windows Light mode uses less memory when switching terminals and opening Settings. Airy and MCP gain optional unattended access, and you can adjust desktop Airy from your phone.

## Appearance and performance

- Preview Clear, Cumulus and Dew in Settings → Appearance. All three work with the six existing palettes in light and dark mode. Changing styles keeps your palette.
- Cumulus adds layered cards and inset controls. Dew uses translucent surfaces with highlights that follow rounded corners, with clearer edges in light mode.
- Windows Light mode avoids full-screen terminal snapshots during transitions. Large settings dialogs keep their glass edges without blurring the background. Performance mode can still use considerably more memory.

## Airy and file transfers

- Unattended access requires explicit confirmation. MCP access can be scoped to selected hosts. Check the scope before enabling it. Transfer conflicts can be grouped for agent review (#13).
- Privacy filtering can mask sensitive values in file contents before sharing. Inline AI uses native tool calls with an optional compatibility mode and keeps context across follow-up questions.
- AI settings identify individual field errors and protect incomplete edits on close (#15). File lists distinguish empty folders from filters with no matches (#14).

## Mobile and desktop

- Change the desktop Airy model and approval mode from your phone and see context usage. Swipe to scroll terminal history or use the joystick for four-way arrow input.
- Clarified saved-host search, optional sync and phone pairing (#16).

## Downloads

- Windows x64 and ARM64 each have an installer, a versionless portable EXE, and a ZIP used by in-app updates
- macOS has a universal DMG and ZIP for Apple silicon and Intel, signed with a self-signed certificate
- Linux x64 has an AppImage and a deb
- Android 8.0 and later has separate `arm64-v8a`, `armeabi-v7a`, and `x86_64` APKs signed with the existing preview certificate, so they install over earlier versions
- iOS has an unsigned IPA that you sign yourself before installing

[View all commits since v0.4.0](https://github.com/Marchen-orz/sshairy/compare/v0.4.0...v0.4.3)
<!-- /en -->
