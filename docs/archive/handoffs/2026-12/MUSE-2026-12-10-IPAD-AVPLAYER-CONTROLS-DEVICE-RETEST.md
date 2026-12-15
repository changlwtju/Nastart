# Nastart iPad 固定档控制栏 · 2026-12-10 真机回执

依据 `CODEX-2026-12-10-IPAD-AVPLAYER-CONTROLS.md` 和 `MUSE-2026-12-10-TV-DSM-PX12-DEVICE-FOLLOWUP.md`。全部时间为北京时间。Codex 已完成 AVPlayer 呈现层命中隔离、触控和原生可访问动作共享开关、AX 显隐值与分来源日志；本轮未改产品源码。既有离线验证为 516 项 PlaybackNextCoreTests 和 iOS 通用 Release 构建，另有模拟器 AVPlayer/localHLS 实际触控。真机判定单列。

## 候选与安装

- iPad A16（iPad15,7，iPadOS 26.6 / 23G71）。HEAD `9f6f095ceeb536ad1a2071d2000c45e148f57093` ＋完整工作树。跟踪差异 SHA-256 `c097dcbd77181c956aed243a593d673ee6d1ccca824a13bed7dae0f5eb6d9c92`；未跟踪清单 `177c5d079917b08eb9c37270e1634a3bbeb42833562c3d8621aeeff4f19c9af1`。
- arm64 Debug 完整构建 14:41:50–14:42:21，目标设备描述文件覆盖，至 2026-12-14 10:29:16。严格验签、ZIP 内主程序与待安装程序哈希核对通过；无单独 Debug dylib。
- ZIP SHA-256 `021b5416066321dface1c8ec3c4d7e9026030eb14241639667b2dd935c3c4ef6`；主程序 SHA-256 `ac2f9ade147e0123f2ea83387aa2db04625b1755f39b82a4ba2339c0a65597ed`。
- 14:43:01 保数据覆装，14:43:02 无参数启动。安装 UUID `2A3B9C72-D529-4749-B861-392125552BA6`；覆装前、覆装后、启动后 35 项偏好整份逐字节相同。没有覆装 iPhone 13 或 iPhone 18，也没有重新配对。

## 真机结果

试验 A：Jellyfin《冰与火之歌S01》S1E2《国王大道》，仅改 12 Mbps。14:45:04.678 提交 `8A2899EA → 23A8F17D`，新路线是 AVPlayer/localHLS。等待控制栏隐藏后，14:45:16 和 14:45:29 分别在 1180×795 区域的 (590,382) 做坐标单击。两次均由 AVPlayer 新代记录恰好一条 `input=touch, wasVisible=false, visible=true`（14:45:17.314、14:45:30.238）；AX 值从「控制栏已隐藏」变为「控制栏已显示」，截图出现真实画面上的控制栏，`playback.episodeMenu` 在 AX 树中出现。原包的唤显故障在此场景不再复现。坐标触控不等同手持触摸或 VoiceOver 原生激活。

试验 B：同一片源先设 1.25× 和锁定横屏，再点固定 12 Mbps。14:50:24 点选，来源 trace `153E8DA4`。候选进入 `bufferedSeek`，后段 `loadedRangeCount=0`、`candidateBufferAheadSeconds=0`，14:51:05.443 记录 `replacement_warmup_failed`，耗时 40,006 ms，14:51:05.445 记录 `quality_switch_failed`。该次没有 12 Mbps 提交；14:50:49.219 唤显事件所标引擎仍为 KSPlayer，不算 AVPlayer／非默认场景通过。旧画面和时钟继续。该失败仅定位到固定档候选预热/对时，不能给控制栏补丁或选集本身定性。

独立复查 C：已回普通启动并再次通过真实 Jellyfin → 媒体资源库 → 电视剧进入，但当次未从库列表定位到《冰与火之歌S01》条目，未发起第二次 12 Mbps 请求。保留 B 为单次候选预热失败，不将 C 计为第二次切档失败或服务故障。旁白的原生 AX 激活、1.25×／锁横屏下固定档切换后的唤显、选集的非默认状态继承、跨季及真实快连点仍待验；坐标触控日志与 AX 元素读值不能替代原生活动。

Apple TV 安装 UUID `5A898697-281E-45E9-B30C-847EEF9FB969` 与已部署的 Debug `47b00ab1…` 一致，未覆装。14:53 再核 TVOut／Main 背光仍报告关闭。保留 `F01-19B7` 作为前次普通启动批次；本轮无 F/R/D 明细和实体遥控／HDMI 四来源队列数据。iPhone 13 已证双脉冲与回 Auto 后 26 次 AX 未重跑；活动 PGS 同帧 Off／恢复、真实外置 SRT、PX-15 四来源章节及配对可见首帧仍待验。不改 iPhone 18 原端点及配对；保持证书、CarPlay 和 CloudKit 签名门槛。

收尾：iPad 已结束自有 Runner，并于 14:53:36 无参数普通启动。
