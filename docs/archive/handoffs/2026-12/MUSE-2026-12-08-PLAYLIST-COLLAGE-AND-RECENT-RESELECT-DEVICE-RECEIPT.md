# 歌单四图与最近播放重选真机回执（2026-12-08，北京时间）

依据 [本批交接](GEMINI-2026-12-08-PLAYLIST-COLLAGE-AND-RECENT-RESELECT-FIX.md)、[上轮真机回执](MUSE-2026-12-08-AUDIO-FAVORITES-PLAYLIST-DEVICE-RECEIPT.md) 及 [音频验收矩阵](../../../testing/AUDIO-ACCEPTANCE-MATRIX.md)。未重置、清理或回退工作树；未改产品代码、真实 NAS 文件、正式歌单、评分、账号、端点或证书策略。既有已过项不重做；只新增独立 Navidrome 个人测试歌单。

## 安装身份与偏好

- HEAD `9f6f095ceeb536ad1a2071d2000c45e148f57093` + 完整工作树。签名前重验已跟踪 diff SHA-256 `119df0bb59320921ecfd8e7c865755564e726d96296146dd1c565f183c4cc73b`、未跟踪文件哈希清单 SHA-256 `4cabd702ed656274d863b98b338dae7f4d5fade990eeeb6a2db43efa1e8ab772`。
- iOS arm64 **Debug**（05:59:45–06:01:26）：因 `stage=playlist-collage` 在 Release 被编译掉，签装的是带诊断的原 Debug 构建配置。签名 ZIP SHA-256 `4c56f358bbcbad0e4bd53824f87c9e688a0d19836fc0bc5d4ac01bb1e93bb633`，主程序 `afee86836875474dc402faccd13e29251db7ed64572b7aa0ec2af2e349af9a84`。有效开发描述文件覆盖三台，于 12-08 10:12:36 北京时间到期。
- tvOS arm64 **Debug**（05:59:19–06:00:46）：签名 ZIP SHA-256 `8c0fdf3de105874e59904ac23a318c97c6dda287324b6070a0a6dd446c25393c`，主程序 `b1ef30393f41babe2850779c78cf45567ee0d0d166b9a60911fd49f3bbf44e4b`，Debug dylib `86e5af0eb0b97335a73bef0180e397b0224981fe4b3aa9f227840f36315cddfd`。TV Release 仍缺使 CloudKit 可运行的描述文件，本轮未装；TV Debug 含音频后台声明，不以此推断实声。
- 签包严格校验、ZIP 内可执行内容复算一致、安装 URL 换代。未从系统沙箱反向导出已安装的二进制。下表核对点为安装前、覆装后、无参数普通启动后，早于功能操作。

| 目标 | 系统 | UDID | 覆装／无参数启动 | 偏好比较 |
|---|---|---|---|---|
| iPhone 13 (iPhone14,5) | iOS 16.3.1 (20D67) | 00008110-001E543122E0401E | 06:01:53／06:01:55 | 45 键保持，仅 `diagnostics.entries.v1` 内容变化，其余一致 |
| iPhone 18 Pro Max (iPhone19,7) | iOS 27.0 (24A8428) | 00008160-001468D401A0000A | 06:01:39／06:01:40 | 41 键字节一致，保存的 DSM 域名＋原显式端口仍在 |
| iPad A16 (iPad15,7) | iPadOS 26.6 (23G71) | 00008120-000865400C920032 | 06:01:46／06:01:48 | 35 键字节一致 |
| Apple TV 4K 3 代 (AppleTV14,1) | tvOS 27.2 (24K122) | 00008110-000235903E99801E | 06:01:24／06:01:25 | 21 键字节一致，普通启动有实屏，无 4016 |

## iPhone 13：Audio Station 拼图通过

`Muse UAT 1208 0445` 原测试单只读复验。首页「我的歌单」进详情前（06:03:35）和返回后（06:04:00），以及完整「播放列表」进详情前（06:04:05）和返回后，均见 2×2 四张不同封面。详情 4 首未变。「共享歌曲」全程 0 首、音符占位、不借图。同期台本安全摘录：

```
06:03:09 stage=playlist-collage songs=0 candidates=0 filteredMissingAlbumArtist=0 validImages=0
06:03:10 stage=playlist-collage songs=4 candidates=4 filteredMissingAlbumArtist=3 validImages=4
```

`filteredMissingAlbumArtist=3` 是标签缺失计数，不等于丢弃三首；四个候选均解析成用图。未再写该歌单。

## 独立现场证据不足

iPad 已无线更新但现有 WDA 无可用 iPad 无线远程配对记录，未硬重配；需要 USB 触控窗口。AirPlay 接收器近距 ≥30 秒、外部耳机/蓝牙断连与 `audio_route_change`、来电与 `audio_interruption`、实体 Siri Remote Home/Back ≥30 秒和焦点、真人 VoiceOver 均未完成，内部时钟与 SDK 日志不冒充真实出声。CarPlay 仍关闭、描述文件不授予 CarPlay Audio，未试车。未发现需将签名阻塞误归为产品回归的情况。

## iPhone 13：最近播放重选的屏幕状态与时钟通过，物理实声仍待取证

同曲《爱的飞行日记》先正常起播，推进到 00:05 后暂停。移动端屏幕取证时间为 Mac 采集视角，北京时间：
- 06:05:04.528：主播放器 00:05，「播放」；最小化后，06:05:07.141 迷你条「播放」。
- 06:05:07.400：从「最近播放」点同一首。06:05:08.990 首个已核 AX 快照为 00:00、「暂停」，无续播弹窗；06:05:11.253 时钟自动推进至 00:01，未点播放。
- 06:05:13.937 最小化，迷你条仍是「暂停」；收尾暂停、关闭了本轮启动的迷你条。第一次 00:04 独立复测也从 00:00 自动推进至 00:02。
- `audio_first_clock` 自初始化计时，重选 `generation=4 sinceInitMs=957 speakerAudio=manualRecordingRequired`；设备日志时钟与 Mac 未做校时，不能减去触屏时间当延迟。无外置近距离录音；未做播客样本。

## iPhone 18：Navidrome 验证

原授权原生库中新建个人测试单 `Muse Nav UAT 1208 0602`，首次创建并加入显示 1 首。另从《惊叹号》《哎呦，不错哦》《周杰伦的床边故事》各加一首；在歌单列表见 4 首、10:39 与 2×2 四图，重开详情见「曲目（4）」。保留该个人测试歌单供跨端验收。未重跑星标 0→1→0，未写正式歌单或评分。

跨端读取：iPhone 13 在现有「存储与媒体」页面及其滚动范围未找到可用的原生 Navidrome 曲库入口，不新建连接、不改账号；iPad 触控链路未恢复，因此跨端同步待验。iPhone 18 本端新建、刷新、详情与四图均已取证。
