# Apple TV 去运维精简与遥控焦点优化交接（2026-12-14）

## 本批范围与边界

- 承接 [Apple TV 启动台「看与听优先」低保真评审](../../../design/APPLE-TV-LAUNCHPAD-MEDIA-FIRST-REVIEW.md) 的去运维方向，在不改播放器主控、剧集详情焦点链路、`cleanGrid` / `glassDeck` 原卡片风格、`tv.services.manageVisibility` 显示管理开关以及 iOS / AirPlay / TLS / CarPlay / CloudKit 签名门槛的前提下，先行收敛 Apple TV 非影音运维入口并补齐跨页遥控焦点恢复。
- **未动项目**：启动台首页按低保真完全重组（待确认信息架构后单独实施）及 `tv.settings.appearance` 中服务详情开关均保持原样，避免影响既有真机验收链路。
- 仅修改 `tvos/NastartTV/` 下文件，未修改 `NetworkMedia` 或 iOS 端代码，未自行覆装真机或触发任何 NAS / 网络写操作。

## 具体改动

### 1. 去运维与非电视适配项收敛（[TVNASViews.swift](../../../../tvos/NastartTV/Sources/TVNASViews.swift)）

- **`TVPlayerSettingsView`**：移除 TV 端无实际能力的空白占位分区「已安装的外部播放器 —— 电视端暂未提供外部播放器发现与跳转」，保留「HDR 与动态范围输出」「服务集成」「音乐播放队列范围」等真实有效设置项。
- **`TVDeviceFeature` / `TVDevicesView`**：
  - 将原 9 格设备入口精简为 7 项：移除重复于启动台栏内的 `.rediscover`（重新发现服务）及偏移动端管理的 `.agent`（Nastart Agent）。
  - 重新分组并调整焦点优先级：顶排「媒体与网络」收敛为 `files`、`network`、`overview`（默认初始聚焦 `tv.device.files`，从顶部标签下移一步即达影音文件），次排「服务与维护」保留 `services`、`containers`、`packages`、`security`。
  - 增加 `@FocusState focusedFeature` 与 `rememberedFeature`（配合 `.defaultFocus` 与 `.focusSection()`），确保打开文件／容器等子页并用遥控 Back / Menu 返回时焦点回到原瓷砖。
- **`TVTasksView`**：
  - 移除 TV 遥控器文本录入成本过高的「添加事项」（`tv.tasks.add` / `TVTaskEditor` `fullScreenCover`）及「点击新建」模板卡片。
  - 将「关注」页签改为只读实时监测状态列表（`tv.tasks.monitor.certificate` / `tv.tasks.monitor.domain` / `tv.tasks.monitor.service`），并统一加上 `.accessibilityElement(children: .combine)`、`.focusable()` 与 `.focusSection()`，避免图标与文字拆分成散碎无障碍节点并保持栈列单列垂直对齐。
  - 更新「待办／历史」空状态及证书提示文案（引导前往 iPhone / iPad 新建或管理、经 iCloud 同步状态），新增 `@FocusState focusedTaskID` 与 `rememberedTaskID`，关闭 `TVTaskDetail` 时恢复原任务行焦点。
- **`TVConnectionsView` & `TVSettingsView`**：
  - `TVSettingsView` 扩展全主题共用的 `SettingsFocus` 枚举（`debugPlus`、`destination`、`connections`、`storage`、`disconnectNAS`）并按区块补 `.focusSection()`，统一保留进入子页再 Back 返回后的原入口焦点。
  - `TVConnectionsView` 增加 `ConnectionFocus` `@FocusState`、`rememberedFocus` 与分组 `.focusSection()`，覆盖主连接卡片、`storage` 与 `emby` / `plex` / `navidrome` 三列入口。

### 2. 定向 UI 回归（[TVLaunchTests.swift](../../../../tvos/NastartTV/UITests/TVLaunchTests.swift)）

- 更新 `testStackedTasksUsesOneColumnAndKeepsFilterEntry` 与 `testOfflineTasksFocusSwitchingAndHeaderButtons`：断言 `tv.tasks.add` 已移除、只读监测行（`tv.tasks.monitor.certificate` / `tv.tasks.monitor.domain`）在栈列保持单列垂直对齐且可在 `关注 → 待办 → 历史` 间无确认键切换焦点。
- 新增 `testStreamlinedTVDevicesPrioritizesMediaAndRestoresFocus`：验证设备页无 `tv.device.rediscover` 与 `tv.device.agent`，`tv.device.files` 位于 `tv.device.containers` 上方，进入容器详情后按 Menu 返回原 `tv.device.containers` 焦点。
- 新增 `testStreamlinedTVPlayerSettingsOmitsExternalPlaceholder`：验证自「我的 → `tv.settings.player`」进入后，保留「HDR 与动态范围输出」「服务集成」，不再展示「已安装的外部播放器」「电视端暂未提供外部播放器发现与跳转」，按 Menu 返回并回焦 `tv.settings.player`。

## 最终验证结果（均于末次编辑后执行）

1. **tvOS 单元测试（Apple TV 模拟器 `8AC459A5-42DE-48F5-8003-C26B19B4E969`、`ARCHS=arm64 ONLY_ACTIVE_ARCH=YES`）**：
   - `NastartTVTests`：`138/138` 通过（`0` 失败）。
2. **tvOS 离线遥控 UI 回归（同模拟器）**：
   - `TVLaunchTests` 定向 `12/12` 全过（含新增与更新 4 项、启动台／设置／文件／容器 4 项、音乐专辑／歌单／艺术家与电视剧集 4 项，`0` 失败）。
3. **tvOS 通用真机构建（`ARCHS=arm64 CODE_SIGNING_ALLOWED=NO`）**：
   - `generic/platform=tvOS` `Debug`：**BUILD SUCCEEDED**。
   - `generic/platform=tvOS` `Release`：**BUILD SUCCEEDED**（正式真机签名发布仍须有效 CloudKit 描述文件）。
4. **文档规范检查**：见本批 `scripts/check_documentation.py` 与 `git diff --check`。

## 交 Muse 的真机验收要点（Apple TV 4K）

- 使用当前完整工作树重新签名并在 Apple TV 4K 保数据覆盖安装 **Debug** 构建（保留现有 DSM 配置、证书校验、CarPlay 禁用与 TV Release CloudKit 描述文件门槛）。
- 用**实体 Siri Remote** 实屏复核：
  1. 「设备」Tab 仅保留 7 格且「媒体与网络（文件／网络／概览）」居顶，进入「容器」或「文件」后按 Back 返回原卡片焦框。
  2. 「事项」Tab「关注」页显示只读监测状态且无「添加事项」按钮，「关注 / 待办 / 历史」左右移动及进出事项详情回焦正常。
  3. 「我的 → 播放器与服务」无空白「已安装的外部播放器」提示，且进出子页返回焦点回到原瓷砖。
  4. 其余已交办待 Muse 现场取证项（剧集／音乐实体遥控操作、Audio Station 后页、Home/Back 实声及移动端 AirPlay A/B 三轮近距录音）保持独立分窗验证。
