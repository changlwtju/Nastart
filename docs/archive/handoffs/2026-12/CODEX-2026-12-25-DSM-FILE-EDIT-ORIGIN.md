# 2026-12-25 DSM 文本编辑入口与会话取证

用户报告同一 NAS 用域名+端口时无法编辑，IP+端口时可以。Codex 核当前工作树与离线夹具，Muse 负责真机和实际回源。

## 已定位与修正

- File Station 普通列举使用会话参数。旧编辑链的写权限检查、下载与文本覆盖上传只传会话 Cookie。离线配对保持原 IP 流程可用，模拟域名前置网关移除 Cookie 后，旧版在写权限检查收到 DSM 119，未发上传。真实网关是否移除了 Cookie 待 Muse 取证。
- `DSMClient.swift` 的域名文本编辑在同一来源使用表单传递当前 File Station 会话。检查权限和下载使用普通表单，文本上传使用内存中的有限大小 multipart，文件内容仍在最后一段。复用现有 Cookie、TLS 校验、禁止跳转与会话来源检查。会话值和完整请求地址不进诊断，凭证不写入临时 multipart 文件。IP 路径与普通文件上传沿用原认证传递方式。写入响应不明确时，只发一次上传并保留草稿。Synology 指南说明会话参数支持 GET/POST，单文件下载可使用附件模式。 [File Station API 指南](https://global.download.synology.com/download/Document/Software/DeveloperGuide/Package/FileStation/All/enu/Synology_File_Station_API_Guide.pdf)
- 下载按 API 发现采用安全相对入口并保留反代路径前缀。诊断记录 API 发现、权限、编辑读取、保存前重读、上传、地址类型以及 HTTP、DSM 或网络错误码。File Station 会话缺失时，文件详情给出提示。列表仍可由 DSM 普通会话回退浏览，编辑需要 File Station 会话。
- JSON 编辑器使用附件标记区分真实文件正文与 DSM 错误响应。保存前发现远端正文已变为二进制或超限时，走冲突处理并保留草稿。File Station v2 上传仍无原子条件覆盖，上传前重读与提交之间保留协议竞态。
- `DevicesView.swift` 支持临时读取失败后原地重试。正文关闭自动大写及自动纠错，保存门槛计入 UTF-8 BOM。建议副本名适用于 `.env`、`Dockerfile` 与接近字节上限的中文名，副本沿用仅创建方式。合成 UI 数据来自 `AppStateStores.swift` 的 Debug 夹具。用例位于 `NonPlaybackPolicyTests.swift` 和 `OfflineMediaUITests.swift`。

## 离线验证

- 域名夹具模拟去掉请求 Cookie 后，旧实现收到 DSM 119。修正后，同一专用 File Station 会话完成权限检查、打开正文、重读及一次上传，包含反代前缀和不同的 Download API 相对入口。原 IP 夹具完成同一序列。域名上传回执掉线的夹具只收到一次写入。
- iPhone 13 模拟器签名运行，19 项 DSM 文件变更测试、2 项 File Station 播放地址回归和 3 项文件操作／编辑 UI 通过。iPad A16 模拟器原地重试和草稿退出确认 UI 通过。iOS arm64 无签名 Release 编译通过。产物可执行文件 112,287,224 字节，2026-12-25 07:16:18（+0800）构建，SHA-256 `0fb6900230b44f73800d08dcf69eeb5ed9fcab74f8ecd2b85fca7eb975cc578e`。
- 证据保存在 `~/Library/Application Support/Nastart/DebugEvidence/2026-12-25-codex-file-edit-followup/`。本批无真机素材、签装、NAS 登录或写入结果。

## Muse 同条件配对

1. 在 `/Users/lagransun/workspace/Nastart` 以当前工作树构建签名包。现场核设备身份、连接、可执行文件 SHA-256 和签名，保数据覆装。用 iPhone 13 或 iPad 的合法测试连接做对照。iPhone 18 保持原域名+端口。
2. 同一设备、网络、账号、目录与相同内容的两份独立测试文件，只改变认证入口。记录用户保存地址类型、实际 DSM 会话地址类型及有无 File Station 会话。无法安全配平时分别登记。保留原用户连接与文件，封锁期间停止登录尝试。
3. 两条路线逐步核是否看得到「编辑文本」、能打开 UTF-8 TXT 和 JSON、保存一次后重开核对正文、只读账户拒写、冲突后可另存。覆盖一个含加号或方括号的文件名。写入仅限已授权的专用 DSM 测试目录。
4. 如失败，回传失败阶段、按钮或错误截图、HTTP／DSM 错误码、是否被重定向、实际地址类型、有无 File Station 会话及请求数。有现成代理证据时可附当次表单是否到达服务器。原始端点、认证信息、正文和完整请求只留本机私有证据区。
