# iOS 隐私清单与官网链接

2026-11-26 · 工作区 `/Users/lagransun/workspace/Nastart` · `main/2f83dfb2` 加工作区中的第 1 件和本件源码。 [本批范围](../../../handoffs/MUSE-TO-CODEX-PLUS-RELEASE-PIECE-02-PRIVACY-2026-11-26.md)

## 清单与入口

iOS 主 target 把 `PrivacyInfo.xcprivacy` 复制到 App 根目录。追踪设为 `false`，收集类型和追踪域均为空。源码、依赖清单和构建产物核对范围内未见分析或广告 SDK、ATT 请求或 IDFA 引用。 [主清单](../../../../ios/Nastart/Nastart/PrivacyInfo.xcprivacy)

| API 类别 | 原因 | 源码用途 |
| --- | --- | --- |
| User Defaults | `CA92.1` | App 的偏好、界面状态和本地记录。 [示例](../../../../ios/Nastart/Nastart/App/NastartApp.swift) |
| File Timestamp | `C617.1` | App 容器内的海报与元数据缓存使用文件修改时间作刷新和清理。 [海报缓存](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/LocalArtworkCache.swift) · [元数据缓存](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/TMDBMetadata.swift) |
| System Boot Time | `35F9.1` | 单调时钟用于会话、播放和读取的计时、超时与事件间隔。 [计时示例](../../../../ios/Nastart/Nastart/Playback/GreenfieldVideoPlayerView.swift) |

「我的 → 隐私与安全 → 数据保存」包含「隐私政策」链接。SwiftUI `Link` 交由 iOS 的默认浏览器打开，中英文各有一条标签。官网 HTTPS 返回 200，响应正文与仓库文件逐字节一致。 [App 入口](../../../../ios/Nastart/Nastart/Core/Design/AppTheme.swift) · [官网隐私政策](https://nastart.lagransun.cn/privacy.html)

## ATS 核查

`NSAllowsArbitraryLoads` 保持 `true`。DSM、Jellyfin 和 WebDAV 使用用户填写或设备发现的地址，支持局域网 IP、主机名和自定义完整域名，包括 HTTP。域名和地址在构建时无法枚举。固定 `NSExceptionDomains` 因此无法覆盖现有连接。 `NSAllowsLocalNetworking` 的范围也无法覆盖用户填写的完整 HTTP 域名，而且在当前支持的系统版本上会覆盖全局开关。 [Info.plist](../../../../ios/Nastart/Nastart/Info.plist) · [地址解析](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/Models.swift) · [Apple 域例外规则](https://developer.apple.com/documentation/bundleresources/information-property-list/nsapptransportsecurity/nsexceptiondomains) · [Apple 本地网络例外规则](https://developer.apple.com/documentation/bundleresources/information-property-list/nsapptransportsecurity/nsallowslocalnetworking)

这些连接包含 `URLSession` API 请求，因此仅针对网页或 AVFoundation 的开关不足以覆盖。Agent 的自签 HTTPS 走现有信任逻辑，TMDB 使用固定 HTTPS 入口。维持全局配置的决定基于用户自填的既有 HTTP 连接。 [DSM 会话](../../../../ios/Nastart/Nastart/Core/Stores/DSMClient.swift) · [WebDAV 会话](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/WebDAV.swift) · [Agent 信任逻辑](../../../../ios/Nastart/Nastart/Core/Stores/AgentClient.swift)

## 发布复核项

- 现有手动诊断导出可能包含 `uptimeMs` 和 `authenticationObservedMonoMs` 原值。计时声明 `35F9.1` 对应本地计时和间隔用途。具体报告是否满足 Apple 对原值可外发的显著展示和主动提交条件，仍需单独核对。 [诊断导出](../../../../ios/Nastart/Nastart/Core/Stores/DiagnosticLogStore.swift) · [Apple 系统启动时间理由](https://developer.apple.com/documentation/bundleresources/app-privacy-configuration/nsprivacyaccessedapitypes/nsprivacyaccessedapitype)
- 内嵌的 MobileVLCKit 3.7.3 二进制在 `FileOpen` 和 `FileControl` 调用 `fstatfs`。VLC 上游对应代码用挂载类型选择文件读取策略。该证据支持 SDK 侧独立复核，主 App 没有据此填写磁盘容量用途。 [VLC 上游源码](https://github.com/videolan/vlc/blob/3.0.x/modules/access/file.c) · [Apple 第三方 SDK 清单说明](https://developer.apple.com/documentation/bundleresources/describing-use-of-required-reason-api)
- 现有可选 TMDB 刮削会向 TMDB HTTPS 发送片名查询。官网正文未单列该查询，接收方留存范围尚未核实。App Store Connect 问卷在付费计划开通后另行处理。 [查询源码](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/TMDBMetadata.swift) · [Apple 数据收集定义](https://developer.apple.com/app-store/app-privacy-details/)

## 已验证

| 构建或测试 | 结果 |
| --- | --- |
| Xcode 27.2（27B52）iOS Simulator Debug | 构建通过，`Nastart.app/PrivacyInfo.xcprivacy` 与源码逐字节一致。 |
| Xcode 27.2 无签名 iPhoneOS Release archive | 归档通过，`Products/Applications/Nastart.app/PrivacyInfo.xcprivacy` 与源码逐字节一致。 |
| App 包 | 两份均通过 `plutil`，版本为 0.1.0/1。隐私清单 SHA-256 为 `179da3a1bcd19580aacbfa5e847f08ae35074f024b28d189e394d451feb7455b`。ATS 字典及中英文链接标签均核对。 |
| iPhone 17e、iOS 27.0（24A434）模拟器 | 从正常启动页，实点「我的 → 隐私与安全 → 隐私政策」。Safari 地址栏为 `https://nastart.lagransun.cn/privacy.html`，可见政策正文。返回 App 仍在原页面。 |

本机私有证据在 `~/Library/Logs/Nastart-Privacy-EtFMaa`。`nastart-privacy.patch` 只含本件的六个产品文件，适用于已有第 1 件源码的工作区。包身份见 `app-binaries.sha256`，清单核对见 `privacy-bundle-verification.txt`，实点证据见 `privacy-link-app.png`、`privacy-link-safari.png` 和 `privacy-link-observed.txt`。本批模拟器已清理，签名覆盖与真机验证由 Muse 接续。
