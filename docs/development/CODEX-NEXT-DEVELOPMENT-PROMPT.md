# Codex 协同开发与代码复查推进指令（2026-12-03）

> 适用场景：Codex 额度已恢复；近期由 **Codex 负责源码深度复查、重构与新功能/优化编码 + 离线/模拟器单测**，由 **Antigravity (Gemini) 负责真机签名构建、保留数据装机、真机交互/网络/播放取证及对 Codex 产出的逐项复验**。

---

## 1. 当前工作区基线与已完成归档

- **主工作区**：`/Users/lagransun/workspace/Nastart`（当前 `HEAD` 为 `9f6f095ceeb536ad1a2071d2000c45e148f57093`，含多批已验证通过但尚未 `git commit` 的本地修改；**请保留现有未提交修改，不要随意 `reset`/`checkout` 丢弃改动**）。
- **磁盘空间与证据归档**：已将本地旧调试证据与嵌套编译缓存整理迁移至 `/Volumes/home/Nastart-DebugEvidence`（共 496 项），MacBook 系统盘可用空间已从 `10 GiB` 恢复至 **199 GiB**。
- **近期已完成并同步文档的 3 批主要改造**（开篇先读摘要，不必重搜已记录历史）：
  1. **批 A（主题/图标/致谢/WebDAV 扫库加速）**：[主题图标致谢与WebDAV扫库交接](../archive/handoffs/2026-12/GEMINI-2026-12-03-THEME-ICONS-LICENSES-AND-WEBDAV-SCAN.md)
  2. **批 B（WebDAV/FTP/SMB/SFTP Cinema Hero、演职员头像、海报并发修复与全端 `.iso` 直放）**：[网络媒体库与四端部署交接](../archive/handoffs/2026-12/GEMINI-2026-12-03-NETWORK-MEDIA-CINEMA-ISO-AND-DEPLOY.md)
  3. **批 C（DS One P1 Audio Station/Navidrome 主屏 + tvOS 对齐，P2 `FileBrowserView` 缩略图网格与三端上机）**：[音频主屏与相册网格交接](../archive/handoffs/2026-12/GEMINI-2026-12-03-AUDIO-HOME-AND-PHOTO-GRID.md)
- **当前真机已装版本**：`常立文的iPad`（PID `8022`）、`Appletv`（PID `6924`）、`iPhone 13`（PID `31831`）已运行含上述 A+B+C 全部改动的最新签名 Debug 包；`iPhone 18 Pro Max` 因休眠 `CoreDeviceError 4016` 待 Antigravity 后续唤醒补装。

---

## 2. 本轮分工与协作约定

| 角色 | 核心职责 | 资源与并行边界 |
|---|---|---|
| **Codex**（额度恢复） | 1. 静态复查 A/B/C 三批已交付改动并收敛潜在竞态/内存/架构债<br>2. 主力推进代码优化、网络媒体库深层打磨与详情页二轮微调<br>3. 编写对应单元测试并跑通 `NetworkMedia` / iOS 或 tvOS 模拟器回归 | **不占用真机**（真机打包/WDA/日志取证交由 Antigravity）；不在同一时间并发启动两个 Xcode DerivedData 测算；禁止将改动直接覆盖未核验文档 |
| **Antigravity (Gemini)** | 1. 复验 Codex 提交的代码差异与测试输出<br>2. 统一执行真机签名构建（iOS + tvOS）、偏好对比与保留数据部署（含补装 `iPhone 18 Pro Max`）<br>3. 实测真机 NAS/WebDAV/FTP/SMB 扫库、`ISO`/剧集播放与视觉表现，回传日志、截图与精确问题清单 | 不擅自大改 Codex 负责批次的源码结构，发现真机问题优先精准定位并回传 Codex；保持 `AGENTS.md` 全部设备与 `iPhone 18` 域名保护规则 |

---

## 3. Codex 本批任务清单（按优先级依次推进）

### 第一步：代码复查与隐患收敛（审查近期 A / B / C 批改动）

重点静态核对以下高风险点，如有明确漏洞可出最小精确修补并附单测，若核对无误则在交接说明中标明已确认安全：
1. **WebDAV / FTP / SMB 并发与取消语义**（[WebDAV.swift](../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/WebDAV.swift)、[LibraryIndex.swift](../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/LibraryIndex.swift)、[LibraryViews.swift](../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/LibraryViews.swift)）：
   - 核查 `DAVSessionPool` 在重定向/鉴权切换/`scanTask` 取消（`URLError(.cancelled)` 与 `CancellationError`）时是否会出现缓存污染、悬挂会话或误报刷新错误提示。
   - 核查 `NetworkLibrariesModel.cachedSources` 在 FTP 连接被动模式断线、编辑媒体库路径、删除媒体库与并发加载海报/NFO 时是否正确失效重建。
2. **ISO 生命周期与后台释放**（[ISOPlaybackAdapter.swift](../../ios/Nastart/Nastart/Features/Launchpad/ISOPlaybackAdapter.swift)、[TVUnifiedPlayback.swift](../../tvos/NastartTV/Sources/TVUnifiedPlayback.swift)）：
   - 核查快速连续切换或强退/异常结束 `.iso` 播放时，本地 HTTP 代理端口/文件句柄是否绝对释放、不泄漏资源。
3. **DS One P1/P2 新界面边界**（[AudioStationLibraryView.swift](../../ios/Nastart/Nastart/Features/Launchpad/AudioStationLibraryView.swift)、[NavidromeLibraryView.swift](../../ios/Nastart/Nastart/Features/Launchpad/NavidromeLibraryView.swift)、[DevicesView.swift](../../ios/Nastart/Nastart/Features/Devices/DevicesView.swift)）：
   - 核查 iOS 16 真机（`iPhone 13`）API 兼容性、长列表滚动内存、`FileMediaThumbnailView` 快速翻页取消以及 tvOS `TVAudioStationEntry` 焦点跳转完整性。

### 第二步：代码优化与新特性推进（按 [DSONE-FULL-UI-UX-TEARDOWN-2026-12.md](../research/DSONE-FULL-UI-UX-TEARDOWN-2026-12.md) 与用户反馈）

1. **SMB / FTP / WebDAV 媒体库工程化完善**：
   - 检查 `SMBLibrarySource` 与 `FTPLibrarySource` 在大型 NAS 目录扫库、中文/特殊字符路径编码、缩略图/海报并发与错误文案精准度上的缺口并补齐。
2. **详情页细节二轮对标与剧集体验打磨**：
   - 检查 Jellyfin / Emby / Plex / WebDAV(FTP/SMB) 影片与剧集详情页在 `ClearLogo` 比例、亮图遮罩可读性、剧集分季/选集快捷切换栏与底部媒体规格卡上是否可抽取更多共享视图以消除重复逻辑。
3. **测试补强与文档验收**：
   - 为修改模块补齐隔离单测（禁止引入必须连真实 NAS 才通过的单测），跑通相关测试后在月度交接文档写清变更清单、未提交文件与待 Antigravity 真机验收的验证点（不要顺手改动真机或清工作区无关 dirty）。

---

## 4. 给 Codex 的直接启动指令（可直接复制转发给 Codex）

> 请先阅读根 `AGENTS.md`、`PROGRESS.md`、`docs/handoffs/CURRENT-PLAYBACK-HANDOFF.md` 与 `docs/development/CODEX-NEXT-DEVELOPMENT-PROMPT.md`。当前 `/Users/lagransun/workspace/Nastart` 已合入近三批 UI/网络媒体库/音频与相册网格改动（尚未 commit，请完整保留现有 dirty 修改）。从现在起采用「Codex 负责代码复查、重构优化与离线/模拟器单测；Antigravity 负责真机签名装机、真机调试取证与代码复验」的协同分工。请先执行 `CODEX-NEXT-DEVELOPMENT-PROMPT.md` 第三节的第一步（静态复查 A/B/C 三批并发、取消、ISO 释放及 iOS 16 兼容风险并修复任何确认问题），完成后直接衔接第二步中的 SMB/FTP 媒体库扫库与详情页重复逻辑收敛，交付修改清单、单测结果与待真机复验项；不要占用真机或删除本地已有改动。
