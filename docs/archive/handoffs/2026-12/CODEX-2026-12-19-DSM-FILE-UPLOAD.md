# iPhone 与 iPad 的 DSM 文件上传

在「设备 → 文件」进入共享目录后，打开右上角更多菜单，选择「上传文件」。系统文件选择器选取单个文件，确认页显示文件名和 NAS 目标目录。确认后可取消上传。若传输已发出而 NAS 未返回明确结果，先刷新目录再核对。已有同名文件时保留服务器上的原文件并显示提示。

`DevicesView.swift` 接入选择器、确认页与取消。`DSMClient.swift` 通过当前 File Station 会话查询 `SYNO.FileStation.Upload`，以 multipart POST 向已确认的 DSM 地址提交，文件为最后一段。服务器负责拒绝同名文件。用磁盘临时文件分块整理请求内容，完成或失败后清理。会话标识仅进该请求的 Cookie 请求头。上传请求拒绝重定向，沿用现有证书信任。继续使用原文件管理的单次写入互斥、会话检查及完成后刷新。 [Synology File Station API 指南](https://global.download.synology.com/download/Document/Software/DeveloperGuide/Package/FileStation/All/enu/Synology_File_Station_API_Guide.pdf) · [第一批文件管理](CODEX-2026-12-19-DSM-FILE-MANAGEMENT.md)

15:39（UTC+8）复核 iPhone 13 为 iPhone14,5／iOS 16.3.1，USB 在线，WDA 仍有会话且前台为 DS One。iPad A16 为 iPad15,7／iPadOS 27.2.1，USB 在线，WDA 就绪且该端口未报告会话，独占窗口待确认。移动端真机未覆装或写入 NAS。iPhone 13 的 Jellyfin 新实播和 Apple TV 实体遥控仍待各自窗口。 [播放窗口与已装电视包](CODEX-2026-12-19-TV-POLISH-INSTALL-AND-IPHONE13-PLAYBACK-WINDOW.md)

## 验证与产物

iOS 模拟器 Debug 编译、8 项 File Station 定向测试，以及 iPhone 13 和 iPad A16 模拟器各 3 项 UI 均通过。新增请求用例覆盖实际构造的 multipart 请求头、二进制在最后一段、原文件冲突以及临时任务正文不含会话标识。UI 通过共享根隐藏上传、进入目录打开并取消系统文件选择器、既有增删改确认和目录返回。上传写入使用合成服务响应，待真机用独立可丢弃目录核验实际文件内容、同名冲突与取消后目录状态。

签名 Debug `0.1.0 (1)` 于 15:38:34 至 15:41:47 构建，`codesign --verify --deep --strict` 通过。描述文件覆盖当前连接的两台设备，与上一签名包的应用标识和共享组相同。完整 HEAD `840cbbfa85097fcba68008309717a32892939b79`，712 个构建输入内容指纹 `3e77bfaa0e75ce1447f5e5bb7e0b35a54bcae3f00c872c5a366cfd8c9243c6ae`，构建后逐一复核。主程序 SHA-256 `6fe8c37f7de5ec925b0d80f6cbc66ac40b509a2760a8cc0740676f671cd60a5a`。

本机私有证据 `~/Library/Application Support/Nastart/DebugEvidence/2026-12-19-dsm-upload/`。包路径相对于该目录为 `SignedBuild/Build/Products/Debug-iphoneos/Nastart.app`。验证回执为 `signed-build-receipt.json`、`device-window.json`、`iphone.xcresult` 与 `ipad.xcresult`。
