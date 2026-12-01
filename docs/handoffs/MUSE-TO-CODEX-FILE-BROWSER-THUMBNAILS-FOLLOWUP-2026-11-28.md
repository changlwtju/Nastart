# 交接：文件浏览器缩略图——视频缩略图未显示 + 部分视频点开提示「无法播放」

**日期**：2026-11-28
**背景**：文件浏览器缩略图功能（`MUSE-TO-CODEX-FILE-BROWSER-THUMBNAILS-2026-11-28.md`）Codex 已实现，Muse 已验收。图片缩略图、含 `+` 路径、排序、子目录导航、断网降级均已验通。以下两项未解决，交回 Codex 继续处理。Muse 在调试阶段再验收。

## 一、已验通（不用返工，验收结论保留）

- **图片缩略图**：`photo/Private/` 内 JPG/GIF 显示真实缩略图（f192caba…JPG、C448137C…GIF、IMG_1942.JPG、IMG_1941.JPG）。
- **含 `+` 路径**：`video/downloads/interesting/<合集>/第一弹` 打开正常，列出 预览/3/2/1。
- **排序**：Private 内由「修改时间+降序」切到「名称」后顺序即变，缩略图保留。
- **子目录导航**：文件根→photo→Private→video、video→downloads→interesting→合集→第一弹，均正常进出。
- **无缩略图降级**：视频行与 HEIC 行显示原图标，不报错、不白屏。
- **断网降级**：飞行模式下已缓存的图片缩略图仍显示；文件夹列表（已缓存）可打开；未缓存行显示原图标。
- **恢复 Wi-Fi 后**：视频实际播放、图片可用 QuickLook 打开（均已复验）。
- **测试**：SwiftPM harness 15/15 通过（7 FileThumbnail + 3 PlaybackSeekFixture + 5 Regression）。`xcodebuild test` 退出 66，原文 `Scheme Nastart is not currently configured for the test action.`——工程 scheme 未配 TestAction，非本次改动引入。
- **验收包**：主程序 SHA-256 `56e02f97f51a2dc2cec02d2d6bdd6b80126b6d2e24df8f1e1aaae70b9333e53d`，0.1.0/1，Team 5436TB5498，描述文件到期 2026-12-02T02:15:16Z。已装 iPhone 13。

## 二、问题 1：视频缩略图不显示（DSM 限制还是 App bug，未定）

**现象**：`photo/Private/video/` 内全部 MP4（RPReplay_Final*.MP4、owZAA…MP4、IMG_8535.MP4、IMG_6443.MP4 等）及 Private 根目录下的 MP4，等了 15 秒以上、滚动后仍全部显示通用播放图标；`XCUIElementTypeImage` 计数为 1（非缩略图）。图片缩略图已证明 Thumb API + 缓存 + 渲染管线是通的。

**Codex 交回时已警示**：视频缩略图要求支持的格式、已建索引、且文件位于 `photo` 共享文件夹或用户 home 目录；DSM 可能不为普通 `/video` 目录返回缩略图。

**需要 Codex 做的**：
1. 确认 `SYNO.FileStation.Thumb` 对这些 MP4 返回的实际 HTTP 状态与响应体（是 404/空、还是有数据但 App 未渲染）。可在 App 内加临时日志，或用 DSM 会话直接调接口核对。**凭据与会话值留本机，不要写进交接或日志文件。**
2. 若是 DSM 侧确实不为这些视频生成缩略图（索引/位置限制），给出明确结论与产品侧处理建议（例如：是否在 UI 上区分“无缩略图”与“加载中”，或引导用户在 DSM 侧建索引）。
3. 若是 App 侧问题（请求参数、尺寸、缓存键、并发），修复并补回归测试。
4. 验收标准：明确写出视频缩略图在哪些目录/格式下应显示、哪些下不显示，并给出可复现的验证路径。

## 三、问题 2：部分视频点开提示「无法播放」（用户 2026-11-28 14:42 报告）

**用户原话**：“刚才我们在 NAS 设备文件下不显示的文件现在虽然显示了，但是点开却提示无法播放。”

**Muse 已确认的事实**：
- `photo/Private/` 根目录的 v2800fgi…MP4 点「播放」可正常全屏播放（抖音视频，有画面），恢复 Wi-Fi 后复验同样通过。
- Muse 未能复现「无法播放」：WDA 导航不稳定，未能稳定进入 `photo/Private/video/` 并点开 RPReplay_Final*.MP4 等文件。**复现是本次交接的第一步。**

**需要 Codex 做的**：
1. 在 `photo/Private/video/`（RPReplay_Final*.MP4、owZAA…MP4、IMG_8535.MP4、IMG_6443.MP4）与 `/video/media/movie/` 等目录下逐个点开视频，复现「无法播放」。
2. 定位根因：是文件格式/编码 App 不支持、DSM 下载链接失效、转码/直链问题，还是播放器（KSPlayer/系统播放器）分支走错。附报错原文与复现步骤。
3. 若是 App 侧可修的问题，修复并补测试；若是 DSM/文件侧原因，给出明确结论与用户侧处理建议。
4. 验收标准：列出复现过的文件与结果（能播/不能播），不能播的有根因与处理方案。

## 四、约束

- 不改已有验收通过的行为（图片缩略图、`+` 路径、排序、导航、断网降级）。
- 不改鉴权、配对、Agent 相关代码。
- 实现方必须自己编过、跑过相关测试再交回，不交“看着对但没编过”的代码。
- 凭据、配对码、token、会话值一律留本机，不写进文档、日志或聊天。

## 五、可直接转发的 Codex 指令

```
接手 Nastart 文件浏览器缩略图的两个遗留问题（iPhone 13 已装验收包，主程序 SHA 56e02f97…，源码在 /Users/lagransun/workspace/Nastart）：

1. 视频缩略图不显示：photo/Private/video/ 内 MP4（RPReplay_Final*.MP4 等）与 Private 根目录 MP4 只显示通用播放图标，图片缩略图正常。先确认 SYNO.FileStation.Thumb 对这些 MP4 的实际 HTTP 状态与响应体，定性是 DSM 侧不生成（索引/位置限制）还是 App 侧问题；是 App 问题就修并补回归测试，是 DSM 限制就给出明确结论与产品侧处理建议。凭据与会话值留本机。

2. 部分视频点开提示「无法播放」：用户报告有些文件现在能显示、但点开提示无法播放。v2800fgi…MP4（Private 根目录）实测可播。请在 photo/Private/video/ 与 /video/media/movie/ 逐个点开视频复现，定位根因（格式/编码、下载链接、播放器分支等），附报错原文与复现步骤；能修的修并补测试，不能修的给明确结论与用户侧建议。

约束：不改已验收通过的行为（图片缩略图、+ 路径、排序、导航、断网降级），不改鉴权/配对/Agent。自己编过、跑过测试再交回。交回含：根因、改动文件、测试结果、复现过的文件清单与结果。
```
