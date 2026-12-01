# 2026-11-29 NAS 服务自动嗅探与防遗漏展示

## 实现内容

1. **共享嗅探与隐私安全核心（`NetworkMedia`）**：
   - 新增 [ServiceWebUIProber.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/ServiceWebUIProber.swift) 及单测 [ServiceWebUIProberTests.swift](../../../../ios/Nastart/Packages/NetworkMedia/Tests/NetworkMediaTests/ServiceWebUIProberTests.swift)：
     - **纯基础设施过滤（`isInfrastructureImage`）**：精准识别 `postgres`/`mariadb`/`mysql`/`redis`/`valkey`/`memcached`/`mongodb`/`rabbitmq`/`kafka`/`watchtower`/`cloudflared`/`docker-socket-proxy` 等非交互后台容器，避免把数据库/消息队列/侧车当成网页应用；保留如 `wg-easy` 等带 WebUI 的网络服务。
     - **安全 Docker 标签解析（`sanitizeDockerLabels` / `parseDockerLabels`）**：仅提取 `nastart.*`、`homepage.*`、`org.opencontainers.image.*`、`net.unraid.docker.*`、`com.docker.compose.*` 与 `io.portainer.*` 展示白名单，支持 Unraid `[IP]:[PORT:NNNN]` 地址模板归一、自定义名称/分类与显式显示/隐藏覆写，自动过滤密码/密钥/Cookie。
     - **受控只读 HTTP WebUI 探测（`probeWebUI`）**：无 Cookie/凭据发起 1.5s–1.8s 短超时 `GET` 探测，上限 32 KB，识别 HTML `text/html`/`<!doctype html>`/`<title>` 与 401 Web 认证响应，拒绝纯 JSON API/通用错误页（如 `502 Bad Gateway`），提取 `<title>` 并根据标题/镜像/标签推断分类（媒体/下载/网络/工具）。
     - **脱敏指纹生成器（`redactedFingerprint`）**：仅输出服务来源、容器镜像/套件标识（剥离私有仓库域名及摘要）、端口形状、`endpointShape`（域名/IP 与凭据全脱敏为 `<host>`）、网页 `<title>` 及安全标签。
2. **NAS Agent 与客户端 Docker 标签采集（`agent/` + `iOS` + `tvOS`）**：
   - [nastart_agent.py](../../../../agent/nastart_agent.py) 在读取 Docker 容器时同步采集白名单 `Labels`（剔除 URL userinfo/query），[test_agent.py](../../../../agent/test_agent.py) 新增标签脱敏与容器采集回归测试。
   - [AgentClient.swift](../../../../ios/Nastart/Nastart/Core/Stores/AgentClient.swift) 解码可选 `labels`，保留不暴露公网未知容器端口的边界，新增 `AgentSnapshotMerger.sniffUnknownServices` 并发嗅探内网未知运行容器并由 [AppStateStores.swift](../../../../ios/Nastart/Nastart/Core/Stores/AppStateStores.swift) 在 `Agent` 刷新合并时接入。
3. **DSM 与 Apple TV 自动嗅探集成**：
   - 保持 [NASModels.swift](../../../../ios/Nastart/Nastart/Core/Models/NASModels.swift) 原 `LaunchpadDefaultVisibilityPolicy.shouldShowContainer(name:image:hasEndpoint:)` 静态合约不变，扩展 `verifiedWebUI` 与 `dockerLabels` 重载及 [LaunchpadServiceIdentity.swift](../../../../ios/Nastart/Nastart/Core/Models/LaunchpadServiceIdentity.swift) `.sniffedWebUI` 原因（同步更新 [ServiceHealthProbe.swift](../../../../ios/Nastart/Nastart/Core/Stores/ServiceHealthProbe.swift)）。
   - [DSMClient.swift](../../../../ios/Nastart/Nastart/Core/Stores/DSMClient.swift) 在 `resolvedContainerEndpoints` 中为未命中的非基础设施运行容器并发探测 Web UI 与 `<title>`（覆盖内网端与反向代理端），并恢复此前工作区未提交的 `SYNO.AudioStation.Info`、`DSMURLBuilder.formEncodedQuery`、`fileThumbnail` 与 `thumbnailDiagnosticFields`。
   - [TVDSMClient.swift](../../../../tvos/NastartTV/Sources/TVDSMClient.swift) 为 tvOS 服务发现加入 Docker 标签解析与非 Jellyfin 运行容器 HTTP Web UI 嗅探。
4. **防遗漏展示与脱敏指纹导出（`iPhone / iPad / Apple TV`）**：
   - [LaunchpadView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift)、[LaunchpadLayoutViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadLayoutViews.swift)、[ServiceCardView.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/ServiceCardView.swift) 与 [Localizable.strings](../../../../ios/Nastart/Nastart/zh-Hans.lproj/Localizable.strings) / [English](../../../../ios/Nastart/Nastart/en.lproj/Localizable.strings)：三套主题底部均新增默认折叠的「其他已发现服务与容器」抽屉，展示未置顶项与隐藏原因（无可访问入口 / 系统或未知服务 / 已停止等），支持一键置顶与进入详情；自动嗅探卡片展示「自动嗅探」徽标与网页标题。
   - [LaunchpadServiceDetailViews.swift](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadServiceDetailViews.swift)：显示网页标题并新增「复制脱敏适配指纹」按钮（写入剪贴板）。
   - [TVNASViews.swift](../../../../tvos/NastartTV/Sources/TVNASViews.swift)：收紧 tvOS 主页默认策略（过滤纯基础设施和未运行容器，保留已识别或自动嗅探 Web UI），主页下方新增可折叠「其他已发现服务与容器」区，服务详情页支持直接切换「显示到启动台 / 从启动台隐藏」并展示可读的脱敏适配指纹卡片。

## 验证结果

1. **Python Agent 测试**：`python3 -m unittest discover -s agent -p "test_*.py"` **35/35 通过**。
2. **`NetworkMediaTests`（SwiftPM macOS）**：全量运行 **369 项执行（6 项既跳过，0 失败）**，包含新增 `ServiceWebUIProberTests` 6/6 全过。
3. **iOS `NastartTests`（`iPhone 17e` Simulator，`Xcode 26.6`，`arm64`）**：运行 `NonPlaybackPolicyTests`（198 项）+ `ServiceVisibilityIdentityTests`（2 项）+ `AudioLyricsTests` + `MediaPlaybackQueueTests` + `MiniPlayerTests`（46 项），合计 **246 项执行：245 通过（含全部服务嗅探、标签、可见性、缩略图、加号编码与音频测试）、1 项既跳过、1 项与本批无关的既有 `MediaRangePolicy` 用例失败**（`NonPlaybackPolicyTests.testMediaRangePolicyDoesNotTurnMalformedRangesIntoAnOpenResponse`）。
4. **tvOS `NastartTVTests`（临时 `Apple TV 4K 3rd gen` Simulator，`tvOS 27.2`，`arm64`）**：**77/77 通过，0 失败**（`** TEST SUCCEEDED **`；测毕已关停删除临时模拟器）。
5. **真机签名与四台设备安装**：
   - `Nastart.app`（`com.changliwen.nastart`，主二进制 SHA-256 `98065b818246b340b12f095f79d6e66cf8cef98894d1bd20d41bd5846f0254e5`，`Nastart.debug.dylib` `c2717f6f89d72642ed0eb6ab143ac3d87113513b09a5be9a5b40f6726bc2d0d6`）通过 `codesign --verify --deep --strict`。
   - `NastartTV.app`（`com.changliwen.nastart.tv`，主二进制 SHA-256 `c7ab0351372218d2359377a56399f801b59c106b8509b8fb6d15c80323d1e5d1`，`NastartTV.debug.dylib` `9f444a09f9e0a2865f398274af6958dc4870e6ee01756e4426cdfaeab4facf38`）通过 `codesign --verify --deep --strict`。
   - **Apple TV**（`00008110-000235903E99801E`，Wi-Fi `devicectl`）：保留数据覆盖成功（`beforeKeys=18 afterKeys=18 equal=True`）并正常拉起。
   - **iPad A16**（`00008120-000865400C920032`，USB `devicectl`）：保留数据覆盖成功（`beforeKeys=28 afterKeys=28 equal=True`）并正常拉起。
   - **iPhone 18 Pro Max**（`00008160-001468D401A0000A`，Wi-Fi `devicectl`）：保留数据覆盖成功（`beforeKeys=31 afterKeys=31 equal=True`）；设备处于锁屏状态未拉起（`FBSOpenApplicationErrorDomain error 7 Locked`）。
   - **iPhone 13**（`00008110-001E543122E0401E`，USB `ios-deploy`）：保留数据覆盖成功（`beforeKeys=32 afterKeys=32 equal=True`）；因锁屏未自动前台拉起。

## 待现场复核与后续建议

- 请解锁 **iPhone 18 Pro Max** 与 **iPhone 13** 手动点开验证，并与 **Apple TV / iPad** 一同观察真实 NAS 上未在静态列表中的 Docker Web 应用是否被自动嗅探置顶、底部「其他已发现服务与容器」抽屉及详情页「复制脱敏适配指纹」是否符合预期。
- 若 NAS 侧 `nastart-agent` 容器希望启用 Docker 标签与增强识别，同步将最新 [nastart_agent.py](../../../../agent/nastart_agent.py) 纳入下个 Agent 镜像发布。
