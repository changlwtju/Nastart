# DSM 文件管理第一批

2026-12-19，iPhone 和 iPad 的「设备 → 文件」。进入 DSM 的共享目录后，可从页头新建文件夹，从文件或目录的长按菜单重命名。删除入口限于单个文件，确认页显示文件名、所在目录和 NAS 恢复条件。现有列表和网格均提供动作。

用当前 File Station 会话提交。查询 DSM 发布的 API 路径和版本，再发送单次 POST。创建限当前目录，重命名和删除先读取当前目标信息并核类型及已知的大小、修改时间。删除明确使用非递归参数。若请求已发出但响应丢失，刷新列表并提示核对结果。DSM 端的权限检查继续生效。媒体库扫描、WebDAV、SMB、刮削和 Apple TV 的文件界面仍走原来的读取路径。 [Synology File Station API 指南](https://global.download.synology.com/download/Document/Software/DeveloperGuide/Package/FileStation/All/enu/Synology_File_Station_API_Guide.pdf)

DS One 参考来自 iPhone 13 的已有真机材料，其中已实测共享目录进入多级文件浏览及「新建」入口。此次 iPad 参考限于已有材料，尚无该设备的 DS One 文件操作实测。首批范围为目录创建、重命名和单文件删除。上传、移动／复制、批量选择、编辑文件正文和 tvOS 文件操作属后续范围。 [DS One 真机拆解](../../../research/DSONE-FULL-UI-UX-TEARDOWN-2026-12.md)

本批写入回归由本地合成 DSM 响应覆盖。真机测试应使用单独的可丢弃测试目录与样本文件，逐项核取消、权限、同名冲突、超时后实际目录内容，避免触碰已有媒体。

## 验证

iOS 模拟器 Debug `build-for-testing` 通过。`DSMFileChangeTests` 6/6 验证请求编码、修改前核对、非递归删除、过期会话、目录边界及超时后不自动重试。iPhone 13（iOS 26.5）和 iPad A16（iPadOS 27.0）模拟器各通过 2/2 项 UI，覆盖新建/重命名/单文件删除确认与取消、目录栈返回。英中文案通过 `plutil` 校验。本轮无移动端覆装或真实 DSM 写入，现装 iOS 包不包含本批。

两个测试回执在 `~/Library/Application Support/Nastart/DebugEvidence/2026-12-19-dsm-file-management/`，文件名 `iPhone.xcresult` 和 `iPad.xcresult`。
