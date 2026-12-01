# 文件浏览器缩略图验收记录（2026-11-28）

**验收包**：主程序 SHA-256 `56e02f97f51a2dc2cec02d2d6bdd6b80126b6d2e24df8f1e1aaae70b9333e53d`，0.1.0/1，Team 5436TB5498，内嵌描述文件到期 2026-12-02T02:15:16Z。iPhone 13 保留数据覆盖安装（InstallComplete）。

**交接**：`docs/handoffs/MUSE-TO-CODEX-FILE-BROWSER-THUMBNAILS-2026-11-28.md`
**Codex 交回**：`docs/archive/handoffs/2026-11/CODEX-2026-11-28-FILE-BROWSER-THUMBNAILS.md`

## 测试

- SwiftPM harness（Mac `/tmp/nastart-file-thumbs-20261128`）：**15/15 通过**（7 FileThumbnail + 3 PlaybackSeekFixture + 5 Regression）。
- `xcodebuild test` 退出 66，原文 `Scheme Nastart is not currently configured for the test action.`——工程 scheme 未配 TestAction，非本次改动引入。完整 iOS 单元测试套件因该限制至今未跑通过一次。

## 验收结果

| 项 | 结果 |
|---|---|
| 图片缩略图 | ✅ 通过。`photo/Private/` 内 JPG/GIF 显示真实缩略图（f192caba…JPG、C448137C…GIF、IMG_1942.JPG、IMG_1941.JPG）。 |
| 视频缩略图 | ❌ 未显示。见下「遗留问题 1」。 |
| 含 `+` 路径 | ✅ 通过。`video/downloads/interesting/<合集>/第一弹` 打开正常，列出 预览/3/2/1。 |
| 排序 | ✅ 通过。Private 内由「修改时间+降序」切到「名称」后顺序即变，缩略图保留。 |
| 子目录导航 | ✅ 通过。文件根→photo→Private→video、video→downloads→interesting→合集→第一弹，均正常进出。 |
| 无缩略图降级 | ✅ 通过。视频行与 HEIC 行（IMG_1254.HEIC）显示原图标，不报错、不白屏。 |
| 断网降级 | ✅ 通过。飞行模式下已缓存的图片缩略图仍显示；文件夹列表（已缓存）可打开；未缓存行显示原图标。 |
| 恢复 Wi-Fi 后播放 | ✅ 通过。Private 根目录 v2800fgi…MP4 全屏播放有真实画面；IMG_1942.JPG 可用 QuickLook 打开（真实照片）。 |
| 快速往返滚动 | 未做专项核查。普通滚动（Private、video 列表）中缩略图与文件名未见错位。 |

## 遗留问题（已交 Codex，见 `docs/handoffs/MUSE-TO-CODEX-FILE-BROWSER-THUMBNAILS-FOLLOWUP-2026-11-28.md`）

1. **视频缩略图不显示**：`photo/Private/video/` 内全部 MP4（RPReplay_Final*.MP4、owZAA…MP4、IMG_8535.MP4、IMG_6443.MP4 等）及 Private 根目录 MP4，等 15 秒以上、滚动后仍全部显示通用播放图标。图片缩略图已证明 Thumb API + 缓存 + 渲染管线通；更像 DSM 侧未为这些视频生成缩略图（Codex 警示的索引/位置条件），但未取得 Thumb HTTP 状态直接定性。
2. **部分视频点开提示「无法播放」**（用户 2026-11-28 14:42 报告）：用户称有些文件现在能显示、但点开提示无法播放。v2800fgi…MP4 实测可播；Muse 未能复现（WDA 导航不稳定）。Codex 需先复现再定位根因。

## 结论

图片缩略图功能验收通过；视频缩略图与部分视频播放两个遗留问题已交回 Codex，待其交回后 Muse 在调试阶段再验收。
