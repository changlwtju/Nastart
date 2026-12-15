# WebDAV 双库恢复与原封面保留真机验收收尾（已通过）

- **日期**：2026-12-04（UTC+08:00）
- **基准提交与工作树**：`HEAD 9f6f095ceeb536ad1a2071d2000c45e148f57093` + 当前完整未提交工作树
- **结论状态**：**已通过（本项真机与离线回归均已收尾；未发现生产缺陷，现有 WebDAV 恢复实现未改动，无新增缺口，无需重开本项真机验收）**

## 1. 最新 iPad A16 真机终验结果（已通过）

- **设备与系统**：iPad A16（`iPadOS 26.6`，`23G71`）
- **安装包身份与核对**：
  - 主程序二进制 SHA-256：`98f886269ab5b0804561bf7bfe0c1cca93b54dc11a7a93d8203d8d64f6652925`
  - 本次重打 ZIP SHA-256：`240f7063d4a429380f9ab32522517de3095c216ffc401b4ec5fa71529dd1fff5`
  - **覆盖策略**：签名 App 与设备已安装版本逐文件一致，本轮未再覆装。
  - **前序基线（同轮早先记录）**：ZIP SHA-256 `c4960fd945b769495d02eef6384dab8e885be07eafa9bcd14cecc9fb23e06f18` 已率先完成 iPad A16 双库 401→部分 403→双库 207 恢复验证；本次进一步补齐两张可区分原封面与零重下载实证。
- **三阶段验证结论**：
  1. **阶段一（双库 HTTP 401）**：同一独立测试连接下，`/saved/Movies` 与 `/saved/Series` 均触发 `HTTP 401`，两张可区分的旧封面与两条恢复入口均保留。
  2. **阶段二（部分 403）**：第一次提交原凭证后，`/saved/Movies` 返回 `207`、`/saved/Series` 返回 `403`，提示准确显示 `/saved/Series`；两座媒体库的原图、旧索引与恢复入口均保持。
  3. **阶段三（双库 207 恢复）**：恢复读取权限后再次提交，双库均返回 `207`，两个恢复提示消失。
  4. **全程校验与收尾**：三阶段两份旧索引逐字节不变，两份封面缓存 SHA-256 与预置原图一致，测试服务器在预置后未收到任何封面 `GET` 请求；已清理测试连接并恢复普通启动，真实媒体库与连接未改动。

## 2. 隔离夹具原海报图片保留回归（保留测试，未改生产逻辑）

- **改动文件**：[TaskNotificationTests.swift](../../../../ios/Nastart/NastartTests/TaskNotificationTests.swift#L2019-L2230)
- **源码边界**：未修改 `LibraryViews.swift` 等现有 WebDAV 恢复实现；测试全程仅连接本机回环 `LocalT05HTTPServer`（`127.0.0.1`），不访问真实 WebDAV，测试结束清理 `LocalArtworkCache.shared`、钥匙串条目与临时目录。
- **保留用例**：`NetworkLibraryCredentialRecoveryTests.testSavedCredentialRetryPreservesRecognizablePosterImagesAcross401Partial403AndRecovery()`
  1. 为关联两库（`/saved/Movies` 与 `/saved/Series`）各自生成并预置可区分的纯色 PNG 原图（`Movies`：`12x18` 深红 `RGB(220, 40, 40)`；`Series`：`16x24` 钴蓝 `RGB(30, 90, 230)`，`XCTAssertNotEqual`），随后阻断远端海报请求（返回 `401`）。
  2. 在 **阶段一（双库 401）**、**阶段二（Movies 207 / Series 403，断言提示包含 `HTTP 403` 与 `/Series` 路径）** 与 **阶段三（双库 207 恢复，断言 `scanFailure` 与 `webDAVCredentialRecovery` 均清空为 `nil`）** 全程校验：
     - 两库 `model.artwork(...)` 缓存字节与预置原图逐字节一致；
     - 独立挂载 `NetworkLocalPoster` 时通过 `onImage` 回调输出对应尺寸与 RGB 颜色的真实 `CGImage`（非占位卡）；
     - `posterRequests` 计数始终为空（包括恢复后不重新下载远端封面）。

## 3. 本轮验证记录

1. **定向 WebDAV 恢复与原封面保留回归**（`iPhone 17e` / iOS Simulator `AA9731E7-B98F-4721-914C-7BFD0337FD33`，`./scripts/xcodebuild_nastart.sh -scheme Nastart -configuration Debug ... -only-testing:NastartTests/NetworkLibraryCredentialRecoveryTests test`）：
   - **2/2 通过，0 失败，0 跳过**（覆盖两张不同原图、`/Series` 403 路径与三阶段不重下载断言）。
2. **iOS `NastartTests` 全量离线回归**（`iPhone 17e` 模拟器，`-only-testing:NastartTests`）：
   - **执行 884 项：882 项通过，2 项环境跳过，0 失败**（`NonPlaybackPolicyTests.testDeviceEnvironmentPublicEndpoints` 因未配置设备端点跳过；`PlaybackNextCoreTests.testPiPRestoreAndCloseHaveDifferentSessionLifetimes` 因模拟器不支持 PiP 控制器跳过）。
3. **`NetworkMedia` SwiftPM 离线单测**（`swift test --package-path ios/Nastart/Packages/NetworkMedia --skip HTTP --skip TransportIntegration`）：
   - **执行 385 项：379 项通过，6 项条件跳过，0 失败**（`SMBLibrarySourceTests` 6 项因未设置 `NASTART_SMB_FIXTURE_PYTHON` 跳过；命令行按约定排除 `HTTP` 与 `TransportIntegration` 组）。
4. **文档链接检查**（`python3 scripts/check_documentation.py`）：
   - 本地 Markdown 链接无断链。
5. **114 格播放矩阵与需求总账**：本项仅涉及独立 WebDAV 凭据恢复与原封面保留验收，114 格真实媒体播放矩阵与需求总账状态维持不变；本项任务无新增缺口，已关闭收尾，无需重开真机验收。
