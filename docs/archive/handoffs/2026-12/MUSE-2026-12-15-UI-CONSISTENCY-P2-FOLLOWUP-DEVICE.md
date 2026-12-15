# 2026-12-15 P2 终版：现装核对与媒体空态补验

承接 [P2 终版真机回执](MUSE-2026-12-15-UI-CONSISTENCY-P2-FINAL-CONTRAST-DEVICE.md)。13:47 再核对：HEAD、已跟踪构建输入和未跟踪构建输入与 13:22 终版快照相同；新增差异仅为之前的回执、截图及 PROGRESS.md。原签名仍在有效期，重验签名与 ZIP／二进制校验，三个目标当前安装路径均与终版装机回执吻合，**未重复覆装同包**。iPhone 18 不可达，不动。未改代码、NAS 或用户配置。

| 设备、系统 | 本轮现装路径前缀 | 主程序 SHA-256 | 空态取证前／恢复无参数启动后偏好 |
|---|---|---|---|
| iPhone 13、iOS 16.3.1 | A3E149DA | `09edf29456fb48a70351e5022cdb45e790d0c63655c07140c82dde7034377194` | 比对仅见诊断日志键变化。 |
| iPad A16、iPadOS 27.2.1 | 3977F345 | 同 iPhone 13 | 仅 StoreKit 检查时间戳及诊断日志键变化，无用户配置变化。 |
| Apple TV 4K 3 代、tvOS 27.2 | 2E17F4FF | `a2760a13fcae503d0b70f62d3aae1426239001321e667fc5950a8daf460d1b1a` | 整文件字节一致。 |

## 新取证：共用视频媒体库空态

使用现装 Debug 的隔离 `media-empty-library`，没有访问服务器或写媒体记录。iPhone 13 竖屏 390×844 pt、iPad 横屏 1180×820 pt，均用 APP 进程 AccessibilityXL；不是系统字号设置或原生读屏。Apple TV 4K 3840×2160 实际输出，截图不是十尺观察。浅／暗两色分别取实屏，采证后皆普通启动。

| 端 | 空态说明「已整理的作品会显示在这里。」 | 脱敏实屏 |
|---|---|---|
| iPhone 13 | 字符完整。浅色约 **3.34:1**（`#88878A` / `#F9F7F5`）；暗色约 **6.27:1**（`#949399` / `#110F0F`）。 | [浅](p2-followup-empty-evidence/phone13-video-empty-light.png)／[暗](p2-followup-empty-evidence/phone13-video-empty-dark.png) |
| iPad A16 | 字符完整。浅色约 **3.4:1**；暗色约 **6.3:1**（邻近渐变背景抽样）。 | [浅](p2-followup-empty-evidence/ipad-video-empty-light.png)／[暗](p2-followup-empty-evidence/ipad-video-empty-dark.png) |
| Apple TV | 浅色典型像素约 **5.45:1**；暗色在渐变较亮区域代表像素组合约 **3.61:1**，只属屏幕像素估值。 | [浅](p2-followup-empty-evidence/tv-video-empty-light.png)／[暗](p2-followup-empty-evidence/tv-video-empty-dark.png) |

移动端浅色与电视暗色的这条说明仍偏淡，低于项目对普通功能文案采用的 4.5:1 抽样目标。辅助字号放大后的单张截图不用于判定整页 WCAG，也不外推到所有 Emby/Plex 原生页面。建议开发核对 [共用空态入口](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/OfflineMediaScene.swift) 的预览与生产共用展示是否同用静态说明颜色，并在最终画布上逐局部测色；不要靠加粗或放大代替颜色修正。

## 沿用／现场留待

- 同包 Navidrome 进程 AX10 浅暗无标题叠压；真实 iPad Navidrome 艺术家及歌单返回原项；说明和文件错误正文较高对比。iPhone 13 文件错误横幅约 630 pt、首个缓存文件被挤出首屏的窄屏排版失败仍未修复，见前回执。
- 按用户此前指示先不开展现场动作：系统字号 10 的双机检查、iPad 容器／媒体库双 App 分屏换宽与选中／回程、两台移动端原生 VoiceOver，Apple TV 实体 Siri Remote 两级 Back 与原卡、信息卡键名十尺可读性均未结案。Emby／Plex 授权目录与外置播放器末行未核；不用品质截图代替回焦或真实距离。
