# iPad USB 与 Navidrome 测试歌单跨端验收

北京时间 2026-12-08。接续 [双口径路由真机回执](MUSE-2026-12-08-DUAL-AUDIO-ROUTE-DEVICE-RECEIPT.md) 和 [音频验收矩阵](../../../testing/AUDIO-ACCEPTANCE-MATRIX.md)，不重跑定时、已过拼图与最近播放时钟。工作树 tracked diff 与签包时一致，排除文档的 untracked 哈希清单亦一致，复用当前同源签名候选，不改源码。

- iPad A16（iPad15,7，iPadOS 26.6 / 23G71，`00008120-000865400C920032`）确认为 USB/wired，08:03:55 保数据覆装，08:03:56 无参数启动，实屏和安装路径均核对，覆装后与首次启动后各 35 键的 plist 均整文件字节一致。IPv4、账号、凭据、端点不出本机。描述文件覆盖且有效至 12 月 8 日 10:12:36（北京时间）。
- 签名 ZIP SHA-256 `f3c9760d82d782f5a2f9b819b26d5d263f35821cab6edd441b166c9d3de60d1d`；签名主程序 SHA-256 `ecd835836d72c6f0115b45a4fe37dc5a906da1ece91382152d1ddeb920d8b516`。通过归档与包内可执行文件复核、覆装与路径核对，不声称从真机独立导出主程序。保留原签名及配对；USB 复用现装触控 Runner，未重新安装 Runner，不改 CarPlay / CloudKit 门槛。
- USB 真机逐屏触控：Nastart 启动台 → 存储与媒体 → 已保存 Navidrome 行 → 原生曲库 → 歌单。读到 [前轮 iPhone 18 建的测试歌单](MUSE-2026-12-08-PLAYLIST-COLLAGE-AND-RECENT-RESELECT-DEVICE-RECEIPT.md) `Muse Nav UAT 1208 0602`，显示 4 首、10:39 及 2×2 封面；打开详情见「曲目（4）」。未新增账号或写歌单。结论仅为同一现有测试歌单在 iPhone 18 创建后可由 iPad 跨端读取，不外推双向写入/实时刷新。iPhone 18 此时不可达，未改其已保存 DSM 域名与端口。
- 「我喜欢」入口显示「0 首 · 服务端」，能打开；仅为空态读取，不算星标跨端正例，未改任何评分或正式歌单。独立近距手机/AirPlay、断连、来电、TV 实体遥控、真人 VoiceOver、合法已有播客/有声书仍待现场。没有用自动化或播放时钟替代这些证据。
