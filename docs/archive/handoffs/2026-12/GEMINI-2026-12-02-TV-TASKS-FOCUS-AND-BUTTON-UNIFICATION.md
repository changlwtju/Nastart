# 2026-12-02 Apple TV「事项」页聚焦切换与全端同质按钮字体统一

- **完成日期**：2026-12-02
- **部署包身份**：`NastartTV.app/NastartTV`（Debug，SHA-256 `226e164472353a8c2191a98a2c59971bbb46fc8f518b0df1e5e571cdb7318094`）
- **真机部署**：`Appletv`（`AppleTV14,1`，UDID `00008110-000235903E99801E`）终止旧 PID `6706` 后经 `devicectl` 保数据覆装并拉起至 PID `6728`；偏好核对 `PRE_KEYS: 20 -> POST_KEYS: 20`（`diff_keys: []`）。

---

## 1. 修复内容

1. **「事项」页分段（关注 / 待办 / 历史）支持遥控器方向键随焦点自然切换，取消多余「确定」步骤**
   - 在 [TVViews.swift](../../../../tvos/NastartTV/Sources/TVViews.swift) 新增通用 `TVFocusSegmentedBar`（复用 `TVRootTabBar` 同款的 `@FocusState` + `.focusSection()` + `.focusScope` + `.prefersDefaultFocus` + `.defaultFocus` 机制）：
     - 左/右方向键移焦至「关注 / 待办 / 历史」时立即切换对应功能区，同时仍兼容点击确认与 VoiceOver；
     - 从下方事项列表按上键返回分段栏时，保持聚焦到当前已选分段，不会误跳回首项。
   - 在 [TVNASViews.swift](../../../../tvos/NastartTV/Sources/TVNASViews.swift) 接入 `TVTasksView`（`关注 / 待办 / 历史`）及同类本地 3 段筛选栏 `TVServiceDirectory`（`全部 / Docker / 套件`）。

2. **统一 Apple TV 同质功能按钮的字体字号、尺寸与样式基线**
   - 在 [TVViews.swift](../../../../tvos/NastartTV/Sources/TVViews.swift) 为 `TVCapsuleButtonStyle` 补充 `destructive` 支持，并新增共享组件 `TVHeaderActionButton`（统一 `TVType.body.weight(.medium)` `26pt`、`padding(.horizontal, 24)`、`frame(height: 56)` 胶囊，与影音库顶栏完全对齐）与 `TVFormActionButton`（统一 `TVType.body.weight(.semibold)` + `TVTileStyle()` + `28×18pt` 内边距）。
   - 修正 `TVTasksView` 顶栏原裸露小号系统按钮「立即检测」「添加事项」，并同步收敛 [TVNASViews.swift](../../../../tvos/NastartTV/Sources/TVNASViews.swift)（`TVTaskEditor`「取消 / 前一天 / 后一天 / 保存事项」、`TVTaskDetail`「关闭 / 恢复待办·标记完成 / 恢复通知·静默提醒 / 删除事项」、`TVNASOverview`「刷新 / 管理显示」、`TVNASFiles`「排序 / 刷新 / 重试 / 加载更多」、`TVNASFileInformation`「关闭」、`TVDeviceOverview`「刷新」、`TVServiceDirectory`「刷新 / 清除筛选」、`TVAgentStatusView`「刷新探测」、`TVCertificateSecurity`「检查证书」与二维码弹层「关闭」）、[TVEmbyView.swift](../../../../tvos/NastartTV/Sources/TVEmbyView.swift)（「刷新 / 断开」）、[TVAudioStationView.swift](../../../../tvos/NastartTV/Sources/TVAudioStationView.swift)（「刷新」）及 [TVPlexView.swift](../../../../tvos/NastartTV/Sources/TVPlexView.swift)（「刷新 / 退出」），消除同质页面按钮出现的 22pt/26pt/默认系统小字混合问题。

---

## 2. 验证结果

- **tvOS 模拟器单测与 UI 聚焦回归**（`Apple TV 4K (3rd generation)`, `tvOS 27.2`, `arm64`, 临时模拟器用后即毁）：
  - `NastartTVTests` + `NastartTVUITests` 定向（`testOfflineTasksFocusSwitchingAndHeaderButtons`、`testOfflineSettingsNASNativeConfirmCancelAndFocus`、`testOfflinePlayerServicesRemainReadableAndMenuReturns`）：**87 项全部通过（0 失败 / 0 跳过）**。
  - [TVLaunchTests.swift](../../../../tvos/NastartTV/UITests/TVLaunchTests.swift) 新增 `testOfflineTasksFocusSwitchingAndHeaderButtons` 验证：「立即检测」「添加事项」胶囊高度对齐（`>= 52pt` 且等高）、左/右方向键移至「待办」「历史」无需按 Select 即切内容、上下移焦返回保留当前已选分段。
- **真机打包与签名门禁**：
  - `codesign --verify --deep --strict` 通过，`scripts/check_tvos_embedded_libraries.py` 通过（`Embedded non-system @rpath libraries are present.`）。
  - `Apple TV 4K` 保数据覆装启动成功（PID `6728`，偏好 `20 -> 20` 零差异），实机遥控器目视手感和字体一致性待用户现场确认。
