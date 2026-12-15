# 2026-12-15 P2 终版高对比度真机回执

承接 [P2 终版源码／离线证据](GEMINI-2026-12-15-UI-CONSISTENCY-P2-SHARED-TEMPLATES-AND-GUARDRAILS.md)；[前一版真机](MUSE-2026-12-15-UI-CONSISTENCY-P2-DEVICE.md) 不计为本轮证据。只更新签名包并复验、写回文档；未改源码、NAS／账号／端点／证书／配对、Plus、CarPlay 或播放状态机。时间为北京时间。

## 签名产物和装机

- 13:22:35 构建输入：HEAD `9f6f095ceeb536ad1a2071d2000c45e148f57093` 加完整工作树。tracked diff SHA-256 `058700b752c3ead6ff7752da4c008c51b04168128f7c2343cf9186304bd9dc49`，untracked 校验清单 SHA-256 `d3e5f970f8742f8d15c43bcd06834e7525f8670d1f57b63001720d45f9c41e3c`；签名前再比对。两端 arm64 通用 Debug 编译、描述文件覆盖核对、严格签名校验、ZIP 解出后主程序哈希比对均通过。没有改动 TV Release CloudKit 签名边界。
- iOS：ZIP `c071e52a1259b97a3c7eb712c324c20f3f0db454d975b2cbd1cdc7657e528e5f`；主程序 `09edf29456fb48a70351e5022cdb45e790d0c63655c07140c82dde7034377194`；描述文件有效至 12-15 18:57:45。
- tvOS：ZIP `5857bd3302ea1ed6e681152607857be3a26b3cd46a5c8f7eb060246a22343a10`；主程序 `a2760a13fcae503d0b70f62d3aae1426239001321e667fc5950a8daf460d1b1a`；Debug dylib `abc7c888596527ab842eccf8fd26bb511390b6e3abd64e0e4c479fa7be9dc32e`；描述文件有效至 12-20 10:03:04。

| 设备／系统（UDID 后缀） | 前包路径 → 本包路径（首段） | 保数据覆装／无参数启动 | 偏好比对 |
|---|---|---|---|
| iPhone 13／iOS 16.3.1（E0401E） | EB6EB7B2 → A3E149DA | 13:23:42／13:23:44 | 48 键；覆装后、普通启动及采集后，仅 `diagnostics.entries.v1` 与前不同，不能记整文件字节一致。 |
| iPad A16／iPadOS 27.2.1（920032） | 30E7C9F9 → 3977F345 | 13:23:35／13:23:36 | 覆装前后、首次无参数启动的全 39 键字节一致；测试后出现 StoreKit 两个检查时间戳、诊断及 iCloud 观测键变化，未动用户设置。 |
| Apple TV 4K 3 代／tvOS 27.2（99801E） | 0152F1A0 → 2E17F4FF | 13:23:30／13:23:32 | 覆装前后和首次普通启动的 22 键字节一致。 |
| iPhone 18 Pro Max | 本窗不可达 | 未动 | 沿用原配对与地址边界。 |

三台覆装前路径对上前一版回执。新包和现装的对应通过验签产物、装机回执和新路径核对，不以版本号推断。全部设备采证后均恢复无参数启动，任务启动的 WDA 已停止。

## 移动端：真机浅／暗、栈列、AccessibilityXL

字号 10 用 UIKit **进程级** AccessibilityXL 覆盖；未变更设备通用系统字号。WDA 只用于取实屏、查几何和触发现有流程，不是原生 VoiceOver 或系统双 App Split View 证据。

| 真机／可用视口 | Navidrome 分类页 | 文件浏览错误提示 |
|---|---|---|
| iPhone 13，390 × 844 pt 竖屏 | 合成原生曲库：「艺术家」内联居中（偏移约 0.5 pt），导航栏下缘到「歌曲」上缘 **41 pt**，浅暗均无叠压。[浅](p2-final-ui-device-evidence/iphone13-navidrome-light.png)／[暗](p2-final-ui-device-evidence/iphone13-navidrome-dark.png) | **窄屏排版失败，浅暗均复现。** 文案可辨，但横排错误文案与「重试」争宽，说明折成每行约 3–4 个字；实屏采样同色背景从 y≈97 至 727 pt，近 **630 pt**，文件区标题仍可见，首个保留文件不在首屏／可见树。[浅](p2-final-ui-device-evidence/iphone13-files-light.png)／[暗](p2-final-ui-device-evidence/iphone13-files-dark.png) |
| iPad A16，1180 × 820 pt 横屏 | 同场景标题内联居中（偏移约 0.5 pt），浅暗均 **30 pt** 无叠压。[浅](p2-final-ui-device-evidence/ipad-nav-light.png)／[暗](p2-final-ui-device-evidence/ipad-nav-dark.png) | 进入合成 Backup、点更多→刷新触发已有文件列表的局部错误；提示高 **84 pt**，重试可达，`Document 01.txt` 仍可见。浅暗均通过。[浅](p2-final-ui-device-evidence/ipad-files-light.png)／[暗](p2-final-ui-device-evidence/ipad-files-dark.png) |

- **颜色与布局分开判定**：原始带字形实心像素的截图抽样，测试的「1 张专辑」副标题和文件错误正文浅色 `#57544E / #FFFFFF`，约 **7.54:1**；暗色 `#CCC9C3 / #1C1C1E`，约 **10.30:1**。这是抽样，不替代全量审计。iPhone 13 局部错误是布局问题，不是低对比或证明缓存被删。
- **交给开发的复现与验收**：现有 DEBUG `--offline-ui devices-root --offline-ui-long-files --offline-ui-files-error-on-refresh`，390 pt 竖屏、栈列、AccessibilityXL，进入 Backup，局部错误态出现后对照附图。检查 [DevicesView.swift](../../../../ios/Nastart/Nastart/Features/Devices/DevicesView.swift) 的 `partialFailureBanner` 横排；建议窄宽／辅助字号将「重试」移至下一行，让错误说明占全宽，并保留至少首个缓存文件可见／可达。同步锁定浅暗和 iPad 宽窗对照，不改字号、错误语义或刷新逻辑。本轮未修产品代码。
- **真实授权 Navidrome**：iPad 本包普通模式走「启动台 → 存储与媒体 → Navidrome」，确认原生曲库，艺术家与歌单各开一个详情并返回原条目。只读未播放、未修改歌单；真实路径不计作系统 AX10。Emby／Plex 未出现在同一可见媒体区，本轮未找到可验证的授权目录；外置播放器选择器末行未验。

## Apple TV：输出实屏与实体窗口分开

4K Apple TV 实机 3840 × 2160 输出。两色抽样使用隔离合成「连接管理」：连接说明／未连接状态实屏可辨；Jellyfin 说明文字在抽样像素约 **5.13:1（暗）／5.74:1（浅）**，该行仍取自 `TVConnectionPanel` 的系统 secondary，并非 `TVInformationCard`。另存合成 WebDAV 表单「端口」标签及值的裁片，未提交表单。
[连接浅色](p2-final-ui-device-evidence/tv-accounts-light.png)／[连接暗色](p2-final-ui-device-evidence/tv-accounts-dark.png)／[端口暗色](p2-final-ui-device-evidence/tv-webdav-port-dark.png)。以上是实机截图，不是实际十尺观测或真实 NAS 端口测量。

**待验**：TVInformationCard 真实键名，实体 Siri Remote 按键及十尺观察，帮助／隐私两级 Back，Emby／Plex／Navidrome 实体遥控焦点；iPad 双 App Split View 换宽和原生 VoiceOver。未授权目视或软件操作不能代替上述现场证据；不改原配对来获取输入通道。
