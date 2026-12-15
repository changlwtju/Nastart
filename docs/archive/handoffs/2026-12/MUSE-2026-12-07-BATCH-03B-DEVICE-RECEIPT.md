# 2026-12-07 统一音频 3B 真机回执

前置：[第 3B 批开发与隔离验证](GEMINI-2026-12-07-BATCH-03B-TVOS-AND-FORMAT-EVIDENCE.md)。未复跑已通过的 iPad 队列、输出和 3 批全曲库项目。

## 窗口核查（北京时间 13:49–13:50）

- Apple TV 4K 第 3 代：CoreDevice 列出真机但为 unavailable，目标 App 只读查询报 4016（电源断言、可信开发连接、开发服务状态不能满足）。未覆装、未启动；没有修改网络、配对或电视状态。第 1–3B 批 tvOS 真机项仍待验。
- iPhone 18 Pro Max：有既有配对记录，无 USB；只读 CoreDevice App 查询 4016，既有配对原生 RSD 有界检查未连通。不重配、不安装、不改设置。
- 授权样本目录只读复查为两份 60 秒 FLAC（另有歌词与图片），没有确认长无损或 APE/WMA/DSF/DFF/DTS/非 faststart M4A 真样本，未向 NAS 写入替代文件。

## iPhone 13 · iOS 16.3.1 (20D67)

- 工作树 main@9f6f095ceeb536ad1a2071d2000c45e148f57093 + 全部未提交改动；tracked diff SHA-256 04d3b87e963e88d3a9b4b6530a078dd8ed0be13dbbc7813bd0cb52e2d8729814，untracked 文件哈希清单 SHA-256 588ad711743982957af68f24047a4471fb5d8ca1042d4e5ab23678296d95f249，构建前后无改动。iOS arm64 Debug，最低版本 iOS 16.0。13:49:55–13:50:51 构建，验签和拆包二进制校验通过；原描述文件覆盖目标并有效至 12 月 8 日 10:12:36。
- 签名 ZIP SHA-256 9988f3df96e78641c1adb19cf783e36db415331cbe4a2a46378674fea4d40bfa；实际主程序 SHA-256 72902c67ea71dcf1651836c21f8c5ae7d4b36cbb4763f3939401114df58fa893；安装所用 legacy IPA SHA-256 73352e756e5bec01b7b84c37871c00fb7d91fc961ef5e80e2287041aedbb5e93。
- 13:51 保数据安装 Complete，现装包路径变更，无参数启动读取前台；覆装前、后与首次普通启动后的偏好字节一致。未改端点、凭据或证书策略。
- Wi-Fi 上 Audio Station →《十一月的肖邦》→《夜曲》→播放「更多」。实屏与 AX 确认区分：请求 MP3 (320k 策略)；实测解码 mp3 / 44.1 kHz / 2 ch / 320 kbps；HTTP 206 audio/mpeg；源文件标注 FLAC / 44.1 kHz。同窗的实际字段来自 VLC decoderTrack，不是请求策略推算。实屏时钟离开 00:00，未采物理实声。
- Wi-Fi 诊断仍为 routePrivate=no，目录与媒体脱敏来源一致，未切 4G、未改变原 Wi-Fi 或证书策略；本窗没有验证真机 route-kept / route-reselection / route-reselection-failed 或失信证书阻断。测试曲目已暂停，己方采集与 Runner 已关闭，恢复普通启动。
- Navidrome：从启动台可进服务卡片，「打开媒体串流」实际进入通用 URL 播放入口，不等于已授权的原生 Navidrome 曲库；未证实可用的测试会话，未读改凭据、未写喜欢或歌单。服务端喜欢／歌单边界仍待验。
