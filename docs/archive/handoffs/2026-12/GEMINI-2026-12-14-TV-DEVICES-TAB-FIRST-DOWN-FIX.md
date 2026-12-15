# Apple TV「设备」Tab 首步直达「文件」焦点修复与顶栏回归（2026-12-14）

## 依据与真机核对

- 承接 [MUSE-2026-12-14-TV-DEOPS-FOCUS-DEVICE.md](MUSE-2026-12-14-TV-DEOPS-FOCUS-DEVICE.md)：Apple TV 4K（`tvOS 27.2`，清流深色＋Debug Plus）已保数据覆盖 Debug（ZIP `3e274765…`、主程序 `5fa32d6b…`、dylib `966fa4a6…`，22 键偏好整文件字节一致）。Mac 软件遥控实屏已证设备 7 格与去运维移除、「网络 / 容器 / 播放器 / 连接管理（Emby / Plex / Navidrome）」Back 回原卡片、「关注 / 待办 / 历史」切签。
- **真机发现的唯一焦点偏差**：从顶部导航栏「设备」（居中对齐）首次按 `Down` 进入「设备」页面时，实际落在了中间列「网络」而非首排左列「文件」（容器等原行回焦正常）。

## 根因与修复

- **根因**：[TVViews.swift](../../../../tvos/NastartTV/Sources/TVViews.swift) 的 `TVRootTabBar` 居中排布，`tv.tab.devices` 在横向上正对三列网格的中列（`tv.device.network`）。此前 [TVNASViews.swift](../../../../tvos/NastartTV/Sources/TVNASViews.swift) 的 `TVDevicesView` 仅靠外层 `.defaultFocus` 而未给「媒体与网络」`.focusSection()` 绑定独立的 `.focusScope` 与 `.prefersDefaultFocus`，导致从顶栏 `Down` 切入该 section 时按几何最近原则落在中列「网络」。
- **最小修复**（仅改 `tvos/NastartTV/`，不改启动台布局及播放器）：
  - 在 `TVDevicesView` 新增 `@Namespace private var mediaFocusScope`，为「媒体与网络」分栏绑定 `.focusScope(mediaFocusScope)`，并对非维护项首卡 `.files` 设置 `.prefersDefaultFocus(!maintenance && feature == .files && focusedFeature == nil, in: mediaFocusScope)`；同时将外层 `.defaultFocus` 设为 `.defaultFocus($focusedFeature, rememberedFeature ?? .files, priority: .userInitiated)`。
  - 既保证顶栏 `tv.tab.devices` 下移一步直接落焦「文件」（`tv.device.files`），又保持子页（网络／容器／文件等）Back 返回原行焦点不受影响。
- **回归补全**（[TVLaunchTests.swift](../../../../tvos/NastartTV/UITests/TVLaunchTests.swift)）：
  - 在 `#if DEBUG` 的 `TVOfflineRootHost` 增加测试参数 `--offline-connected-devices-tab`，用于挂载带真实顶部 `TVRootNavigationShell` 的已连接「设备」Tab（无未连接横幅）。
  - 新增 `testDevicesTabFirstDownLandsOnFilesAndKeepsRowReturnFocus`：覆盖「顶栏右移至 `tv.tab.devices` → 按一次 `Down` 直达 `tv.device.files` → 右移进出 `tv.device.network` Back 回 `network` → 下移进出 `tv.device.containers` Back 回 `containers`」完整顶栏路径；同步修正 `testStreamlinedTVDevicesPrioritizesMediaAndRestoresFocus` 按首卡「文件 → 服务资源 → 容器」路径进入并保留原行回焦断言。

## 最终验证（末次编辑后执行）

- **`NastartTVTests`**（Apple TV 模拟器 `8AC459A5-42DE-48F5-8003-C26B19B4E969`、`ARCHS=arm64 ONLY_ACTIVE_ARCH=YES`）：**138/138 通过**（0 失败）。
- **`TVLaunchTests`**（同模拟器）：定向 **13/13 通过**（含 `testDevicesTabFirstDownLandsOnFilesAndKeepsRowReturnFocus` 及原设备/容器/文件/设置/事项/音乐/剧集回归，0 失败）。
- **`generic/platform=tvOS`**（`ARCHS=arm64 CODE_SIGNING_ALLOWED=NO`）：`Debug` 与 `Release` **均 BUILD SUCCEEDED**（正式真机签名发布维持 CloudKit 描述文件门槛）。

## 交 Muse 的真机复验边界

- 当前包 `3e274765…` / `5fa32d6b…` 早于本修复，须基于当前完整工作树重新签名保数据覆盖安装 `tvOS Debug`（保持原 DSM 配置、证书校验、CarPlay 禁用及启动台首页布局不变）。
- **重点复验**：从顶部「设备」Tab 第一次按 `Down` 是否直接聚焦「文件」；随后抽查进出「网络」「容器」按 Back 是否仍精确回到原卡片。
- **继续保留独立待验**：实体 **Siri Remote** 操作、**带已有真实待办行的「待办详情」Back 回原行**、剧集/音乐实体遥控、Home/Back 实声、以及移动端 AirPlay 三轮近距录音窗口。
