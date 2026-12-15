# 剧集队列、PX-03 与 SMB 第 1 轮真机部署回执同步

**依据**：[MUSE-2026-12-09-TV-VIDEO-QUEUE-PX03-SMB-DEVICE-DEPLOYMENT.md](MUSE-2026-12-09-TV-VIDEO-QUEUE-PX03-SMB-DEVICE-DEPLOYMENT.md)  
**操作范围**：仅文档与验收矩阵同步；**未改任何产品源码，未改变播控/证书策略，保持 CarPlay 禁用及 tvOS Release CloudKit 门槛**。

## 1. 四台设备核对与部署状态（基于 `9f6f095c…` + 本批工作树）

| 设备 | 系统 / 连接 / UDID | 安装构建与签名 SHA-256 | 描述文件截止 / 启动与偏好一致性 | 状态说明 |
| --- | --- | --- | --- | --- |
| **iPhone 13** | `iOS 16.3.1` / USB / `00008110-001E543122E0401E` | Debug **`a1a43a65…`**（ZIP `c1f5ea65…`）；路径 `/private/var/containers/Bundle/Application/65AC7C1B-C3CE-4D0D-90E4-42189AC9DDC2/Nastart.app` | `12-14 10:29:16`；`07:53:31` 无参数普通启动；`44` 键字节一致，仅诊断日志滚动 | **已更新同源** |
| **iPad A16** | `iPadOS 26.6` / USB / `00008120-000865400C920032` | Debug **`a1a43a65…`**（ZIP `c1f5ea65…`）；路径 `file:///private/var/containers/Bundle/Application/AA578D71-F27B-4B3E-987D-BEA953537ED9/Nastart.app/` | `12-14 10:29:16`；`07:54:49` 无参数普通启动与截图；`35` 键整文件一致 | **已更新同源** |
| **Apple TV 4K 3 代** | `tvOS 27.2` / LAN / `00008110-000235903E99801E` | Debug **`7078b07e…`**（ZIP `3667940f…` / dylib `0280763f…`）；路径 `file:///private/var/containers/Bundle/Application/AF45F922-5E44-4BB1-9221-086B30F60C4B/NastartTV.app/` | `12-14 10:06:33`；首次 125s 超时后重试成功，`07:55:22` 普通启动与截图；`22` 键整文件一致 | **已更新同源**（截图见启动台，外接 TVOut 亮屏未确认） |
| **iPhone 18 Pro Max** | `iOS 27.0` / `00008160-001468D401A0000A` | **延后更新**（维持 `9b37c013…`）；候选已签备：`2f893998…` / ZIP `66f7299b…` | `12-15 18:57:45`；开发配对保留、未读取/未修改/未采屏 | **按用户指示延后，不动配对** |

## 2. 本轮实证与明确不关闭项

1. **SMB 隔离回环**：在临时 Python 环境中完成本机 loopback `7/7` 通过（6 项服务端集成回归 + 1 项 `SMBPathPolicy` 单测，验证 `3,000,000` 字节全读、中间范围与尾字节一致性）。**不关闭真实 NAS／真机上的中间 `symlink`/`junction` 拦截与生产大文件实测项**。
2. **PX-03 iPhone 13（受控窗卡于搜索输入，不判回归、不改策略）**：
   - 无参数普通启动可通过 Jellyfin 媒体资源库搜到《冰与火之歌S01》并进入 S1E1《凛冬将至》详情；
   - `07:56–07:59` 两次限速启动（`2.4 Mbps`，媒体开始后 `10s` 触发、持续 `45s`）均卡于搜索框（终帧仍为占位文案，未提交关键词，未进详情与起播），第 2 窗另见 Jellyfin 局域网核验（`stage=probeFinished reason=verifiedSameServerLAN`）及 `dsmClient` 证书不匹配（未放宽信任）；
   - 本轮没有任何视频播放代次、HLS 降档、恢复吞吐或升档事件，轨道保持、固定档位保护与防回荡**均维持待验**；限速进程、USB WDA 与转发均已清理并恢复无参数普通启动，**不凭本轮判定 `PX-03` 回归或调整任何播控策略**。
3. **继续待 Muse 现场**：
   - **iPhone 13 `PX-03` 下一轮**：先稳定入片（优先人工选片或核实关键词确已写入搜索框并跳转详情后再开流），采集同一 `playbackTraceID` 下的真实 HLS 降档 → 限速结束恢复后的驻留/连续健康窗口 → `automatic_upshift_requested` → 落地升档事件，并核对轨道保持、固定清晰度不越界与防回荡；
   - **Apple TV**：实体遥控逐项验收四来源（DSM 文件夹 / Jellyfin 剧集 / Emby / Plex）连续队列、3 秒规则、播放列表选集、片尾休眠定时拦截与 HDMI 画面/声音；
   - **音频既有现场项**：独立近距手机/AirPlay 实声、耳机断连、来电恢复、TV Home/Back 实声、Navidrome 双向写入与测试星标同步、4 首仅 1 图逐图负对照继续保持开放。
