# 2026-12-14 Nastart UX 一致性 P0（「连接 NAS／恢复连接」与「设备 → 文件 → 详情 → 返回」）实施与离线验收交接

- **工作树**：`/Users/lagransun/workspace/Nastart`（保留全部未提交修改，未执行 `reset`/`clean`/`revert`，未改动真机、签名、NAS、凭据、证书、配对、Plus 门控或播放状态机）
- **参考规范**：[全站体验优化总任务单](../../../design/CLAUDE-INSPIRED-NASTART-UX-BACKLOG.md)、[UI 一致性页面矩阵](../../../testing/UI-CONSISTENCY-MATRIX.md)、[Claude 双端真机对标](./MUSE-2026-12-14-CLAUDE-UI-DESIGN-REVIEW.md)、[首批界面与导航细节](./MUSE-2026-12-14-UI-CONSISTENCY-DETAILS.md)

## 一、P0 两条路径改动说明

### P0-a：「连接 NAS／恢复连接」（`Launchpad` + `DSMConnectionFlowView`）
1. **统一入口与命名，避免把 Agent 配对伪装成 DSM 登录**：
   - 在 [Localizable.strings](../../../../ios/Nastart/Nastart/zh-Hans.lproj/Localizable.strings) 与 [Localizable.strings](../../../../ios/Nastart/Nastart/en.lproj/Localizable.strings) 中，将 `connect.nav`、`connect.welcome.action` 统一为 `"连接 NAS"` / `"Connect NAS"`，补充 `connect.repair.nav`（`"修复连接"`）、`connect.repair.action`（`"测试并修复连接"`）、`connect.agent.optional_entry`（`"Nastart Agent 独立配对（非 DSM 登录）"`）、`connect.agent.optional_hint` 与 `connect.inline.preserved_hint`；`LaunchpadView.swift` 与 `LaunchpadLayoutViews.swift` 依据连接/恢复状态统一传递 `isRecovery` 与标题文案，`LaunchpadMediaShortcuts.fileDestination` 推入连接表单时不再用 `"取消"` 覆盖原生返回键。
   - 在 [LaunchpadConnectionViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadConnectionViews.swift) 中将 `"快速导入"` 收敛为 `"查找 NAS"`（`connect.section.quick_import`），移出原先与 `"局域网发现"` 并列的 `AgentSetupGuideView()`（`"扫描 Agent 配对二维码"`），仅保留 `LANDiscoveryView`（`connect.lan.discovery`）；同时将高级选项中的 Agent 主机监控入口改为清晰可点整行展开（`connect.section.advanced.toggle`），明确标注 `"独立配对（非 DSM 登录）"`。
2. **键盘不遮挡、失败留表单与就地重试、辅助字号兼容**：
   - 将主提交按钮与行内错误卡片（`inlineConnectionErrorCard` / `connect.inline.error`）固定在 `.safeAreaInset(edge: .bottom)`，移除打断上下文的阻塞式 `.alert`；连接失败（如触发公网/DNS/VPN 或登录报错）时保留主机、端口、账号与密码输入及已保存凭据/端点，支持就地点击重试。
   - `DSMConnectionFlowView` 表单限制 `560 pt` 最大宽度以匹配 iPad 阅读列，`dynamicTypeSize.isAccessibilitySize` 时将表单标签与控件、以及 `NASConnectionRecoveryView`（`nas.connection.recovery` + `.accessibilityElement(children: .contain)`）的操作按钮（通过 `ViewThatFits(in: .horizontal)`）自动改为纵向堆叠。
   - 测试隔离：在 `LaunchpadConnectionViews.swift`、`NASConnectionStore.swift`、`AppStateStores.swift` 与 `AppTheme.swift` 中仅于 `#if DEBUG` 且显式测试参数（`--offline-ui-unconnected`、`--offline-ui-recovery-failed`、`--offline-ui-connection-fail`）下注入无写 Keychain、无真实发包的离线故障场景。

### P0-b：「设备 → 文件 → 详情 → 返回」（`FileBrowserView` + `FileBrowserReturnResolver`）
1. **目录、搜索/筛选、选中与原列表锚点保持 + 相邻回退**：
   - 在 [DevicesView.swift](../../../../ios/Nastart/Nastart/Features/Devices/DevicesView.swift) 新增纯值类型定位解析器 `FileBrowserReturnResolution`（`.exact` / `.adjacent` / `.groupRoot`）及 `FileBrowserReturnResolver.resolve(targetPath:wasFolder:previousItems:updatedItems:)`。
   - 为 `listBody` 与 `gridBody` 包裹 `ScrollViewReader` 并给每条文件/文件夹绑定 `.id(item.path)`；统一 `openFile` / `openFolder` 与 `.navigationDestination(isPresented: $showingFolderDestination)`，在子页/预览返回、列表网格视图切换（`onChange(of: viewMode)`）与列表项变更（`.onChange(of: loader.items.map(\.path))` / `.onChange(of: dataStore.folderSourceID)`）时调用 `restoreReturnAnchor()` 与 `reconcileSelectionAndAnchor()`：若原文件/目录仍在则保留选中与滚动锚点，不再无条件清空 `detailFile`；若原条目在刷新后消失，则先退至同组相邻条目并展示回退提示（`devices.files.item_missing_fallback`），整组清空再落回组入口（`devices.files.item_missing_group_root`）。
2. **部分失败横幅可见、空态分流、刷新入口与辅助字号行布局**：
   - 将部分加载失败与条目消失回退横幅放入共用 `.safeAreaInset(edge: .top)` 并设置 `.accessibilityElement(children: .contain)`，避免被 `scrollTo` 滚出视区或吞掉子按钮标识；将 `"action.refresh"`（`devices.files.options.refresh`）置于菜单顶部确保快捷/无障碍直达。
   - 明确区分搜索无结果（`devices.files.search.clear`）、媒体筛选无结果（`devices.files.filter.empty` / `devices.files.filter.reset`）与目录真空。
   - `FileItemRow` 在 `dynamicTypeSize.isAccessibilitySize` 时将文件类型与 `.monospacedDigit()` 大小移至文件名下方堆叠，防止长文件名在辅助字号 10 下与右侧体积挤截。
   - 测试隔离：在 `AppStateStores.swift` 仅当 `isOfflineFixture == true` 时识别 `--offline-ui-long-files`、`--offline-ui-vanish-target`、`--offline-ui-files-error`、`--offline-ui-files-error-on-refresh`，不触碰生产 SMB/WebDAV、索引或写入接口。

## 二、同数据、同窗宽、同字号前后点击数与截图对照（iPad A16 离线测试）

- **测试条件**：iPad A16 模拟器、`zh-Hans`、离线隔离夹具、动态字号对比见对照表（不改任何真机偏好或生产端点）。

| 路径 | 改前（Before） | 改后（After） |
|---|---|---|
| **P0-a 未连接 → 连接 NAS 表单 → 键盘 → 失败就地重试** | 未连接进入表单需经过含 Agent 配对的混合「快速导入」区，标题为「添加 NAS」（`1` 步打开表单 + 混合入口误导，失败弹 modal `.alert` 需再点关闭并脱离错误上下文；键盘/大字号下表单行横排挤压）。对比图：`p0_before_connect_form_top.png`、`p0_before_connect_keyboard.png`。 | 欢迎页点击「+ 连接 NAS」（`1` 步）直接打开「连接 NAS」表单，「查找 NAS」仅保留「局域网发现」；输入 `nas.example.com` 时键盘不遮挡底部固定「连接」主按钮；触发失败后表单内容原样保留并在主按钮上方行内显示 `connect.inline.error`，就地点击 `1` 下即可重试，无需新增步骤；恢复页提供「重试连接」与「检查连接设置」。对比图：`p0_after_connect_welcome.png`、`p0_after_connect_form_top.png`、`p0_after_connect_keyboard.png`、`p0_after_connect_inline_error.png`、`p0_after_connect_recovery.png`。 |
| **P0-b 设备 → 文件（长列表 + 辅助字号 10）→ 详情 → 返回** | 打开第 19 项并返回后列表缺乏 `ScrollViewReader` 锚点恢复且刷新会清空详情；在辅助字号 10 下，长文件名行右侧 `18.4 GB >` 与超长标题横向竞争，导致截断或视觉拥挤。对比图：`p0_before_files_longlist_size10.png`、`p0_before_files_return.png`。 | 辅助字号 10 下长文件名 `Long Filename Media Archive 18 Very Long Title...` 正常折行且类型/大小纵向排在下方；从欢迎/设备到 `Backup` 并打开 `Target File 19 Focus Anchor.txt` 返回后（返回仅 `1` 步），视口稳定停留在第 19/20 项无需重新查找；刷新消失触发 `Target File 20 Adjacent Fallback.txt` 相邻回退，失败刷新保留旧列表并在顶部安全区提示。对比图：`p0_after_files_longlist_size10.png`、`p0_after_files_return.png`。 |

## 三、改动文件清单

- [Localizable.strings (zh-Hans)](../../../../ios/Nastart/Nastart/zh-Hans.lproj/Localizable.strings)
- [Localizable.strings (en)](../../../../ios/Nastart/Nastart/en.lproj/Localizable.strings)
- [LaunchpadConnectionViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadConnectionViews.swift)
- [LaunchpadView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift)
- [LaunchpadLayoutViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadLayoutViews.swift)
- [DevicesView.swift](../../../../ios/Nastart/Nastart/Features/Devices/DevicesView.swift)
- [NASConnectionStore.swift](../../../../ios/Nastart/Nastart/Core/Stores/NASConnectionStore.swift)
- [AppStateStores.swift](../../../../ios/Nastart/Nastart/Core/Stores/AppStateStores.swift)
- [AppTheme.swift](../../../../ios/Nastart/Nastart/Core/Design/AppTheme.swift)
- [NonPlaybackPolicyTests.swift](../../../../ios/Nastart/NastartTests/NonPlaybackPolicyTests.swift)
- [OfflineMediaUITests.swift](../../../../ios/Nastart/NastartUITests/OfflineMediaUITests.swift)

## 四、终版编译与离线回归结果（最后一次源码修改后实跑）

1. **`iPhone 13` 模拟器 UI 回归**（`OfflineMediaUITests` 定向 3 项：`testP0DeviceFilesDetailAndReturnPath`、`testP0NASConnectionAndRecoveryFlow`、`testStackedFileRouteReturnsToTheSelectedDirectory`）：**`Executed 3 tests, with 0 failures (0 unexpected)`**（`178.515s`）。
2. **`iPhone 13` 模拟器单元测试**（`NastartTests`：`NonPlaybackPolicyTests` + `TaskNotificationTests`）：**`Executed 212 tests, with 1 test skipped (`testDeviceEnvironmentPublicEndpoints`), 0 failures (0 unexpected)`**（其中 `NonPlaybackPolicyTests` 201 项含上述 1 项环境跳过，含新增 `testFileBrowserReturnResolverPreservesExactAndAdjacentTargets`；`TaskNotificationTests` 11/11 通过）。
3. **`iPad A16` 模拟器 UI 回归**（`OfflineMediaUITests` 定向 4 项：`testP0DeviceFilesDetailAndReturnPath`、`testP0NASConnectionAndRecoveryFlow`、`testStackedContainerDirectoryReturnsToOriginalRow`、`testStackedFileRouteReturnsToTheSelectedDirectory`）：**`Executed 4 tests, with 0 failures (0 unexpected)`**（`177.666s`），并导出目视核验 7 张 `p0_after_*.png` 截图无文字截断或按键遮挡。
4. **通用 iOS 无签名构建**（`-workspace ios/Nastart/Nastart.xcworkspace -scheme Nastart -destination 'generic/platform=iOS' ARCHS=arm64 CODE_SIGNING_ALLOWED=NO`）：`Debug` 与 `Release` 均 **`** BUILD SUCCEEDED **`**。

## 五、未验项与转交 Muse 真机验收清单

- **未在本次闭环的项**（不记为已通过）：
  - 真实 iPhone / iPad 真机签名包上的「连接 NAS」（真实 LAN 扫描、HTTPS 证书拦截、已保存 Keychain 端点/密码保留下的断网重试、恢复页进连接设置后 Back）。
  - 真实 SMB / WebDAV 目录下的真实加载/权限/部分失败状态、真实文件返回锚点与大字号 10 长文件名实屏。
  - iPad 真实系统多任务 Split View 窄窗、原生 VoiceOver 真机读屏焦点顺序、Apple TV 实体 Siri Remote 与其余 P1/P2 页面。

### 可直接发给 Muse 的最小真机复验指令

> 在 `/Users/lagransun/workspace/Nastart` 当前工作树用既有签名方式保留数据覆盖安装最新 `iOS/iPadOS` Debug（勿改 NAS、账号、端点、凭据、证书策略、配对、Plus 门控或播放状态机，勿清空数据）：
> 1. **P0-a「连接 NAS / 恢复连接」**（优先在断网/错误恢复窗口或独立隔离窗核实已保存配置）：检查设置/欢迎入口打开的是统一「连接 NAS」（恢复流为「修复连接」），「查找 NAS」中仅见「局域网发现」而非「扫描 Agent 配对二维码」，Agent 配对仅在高级选项中独立列出且标明非 DSM 登录；在主机栏输入长域名弹出软键盘时，核实「连接」主按钮与输入框未被遮挡；触发一次可逆失败确认表单输入与已保存端点仍保留、错误以行内卡片紧贴「连接」上方呈现且可就地重试，取消不改写原凭据。
> 2. **P0-b「设备 → 文件 → 详情 → 返回」**（以真实 NAS 只读浏览一个多文件目录，切至辅助字号 10 + 栈列/清流各一次）：核实长文件名与文件大小纵向清晰展示、不截断或压扁；滚动至中段打开某文件详情/预览后返回，确认列表仍停在原条目且搜索/筛选与路径保留（含刷新入口与空筛选提示）；同步补测 iPad 真实 Split View 窄窗及原生 VoiceOver 对上述横幅、主按钮与文件行的朗读顺序。回传真机截图、点击步数与覆盖包哈希。
