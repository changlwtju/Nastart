# 2026-12-21「第 2 步：多入口纯测量基线」报告（iPhone 13）

- **设备 / 安装包**：`iPhone 13`（UDID `00008110-001E543122E0401E`，iOS `16.3.1`），SHA-256 `6322f4926fa3a6aa3e84b125b9775f060755c212bc381a01f9e1a512c5100ba6`
- **基准同片**：《百变星君》（`1080p MKV`，`5.63 GB`，`00:00` 从头播放，无 `video/downloads/interesting`）
- **蜂窝收尾状态**：已停流并恢复 `CU_2Cmr` Wi-Fi，经系统设置蓝勾及状态栏 Wi-Fi 图标（`step2_99_wifi_restored.png`）核验完成
- **原始证据目录（仓库外）**：`~/Library/Application Support/Nastart/DebugEvidence/2026-12-21-step2-multientry/`

## 1. 四入口同片《百变星君》冷启耗时对比（单位 `ms`）

| 入口 | 网络 | `traceID` | 路线 / 地址类型 / 引擎 | `startupPreloadBytes` | `t1 - t0` | `t2 - t1` (`responseKind`) | `t3 - t2` | **`t3 - t0`** | 备注 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| **Jellyfin**（基线 `10680962`） | Wi-Fi | `10680962` | `direct` / `http` / `KSPlayer` | `-` | `288` | `716` (`direct_range_206`) | `712` | **`1716`** | 最快 |
| **SMB**（`我的 SMB`） | Wi-Fi | `FB6CAE7A` | `direct` / `privateIP` `smb` / `KSPlayer` | `4 MB` (`blocksFirstFrame=true`) | `56` | **`1271`** (`direct_range_206`) | `870` | **`2197`** | 内网入口（纯 4G 不可直达） |
| **WebDAV**（`media`） | Wi-Fi | `34884188` | `direct` / `publicDomain` `http:5005` / `KSPlayer` | `4 MB` (`blocksFirstFrame=true`) | `58` | **`1027`** (`direct_range_206`) | `1131` | **`2216`** | 可直测 4G |
| **FTP**（`我的 FTP`） | Wi-Fi | `3A34276F` | `direct` / `privateIP` `ftp` / `KSPlayer` | `4 MB` (`blocksFirstFrame=true`) | `60` | `817` (`direct_range_206`) | **`1542`** | **`2418`** | 内网入口（纯 4G 不可直达） |
| **WebDAV**（`media`） | **真实 4G** | `2C4C8401` | `direct` / `publicDomain` `http:5005` / `KSPlayer` | `512 KB` (`blocksFirstFrame=false`) | `55` | **`3100`** (`direct_range_206`) | **`8151`** | **`11305`** | **比 Wi-Fi 慢 5.1×！** 首帧前已读 `15.76 MB`，`pos=2.217s`，出画后 `bufferedAhead=12.1s` |

## 2. 跨入口 + 4G 实测汇总结论（结合第 1 步 `6322f492…` 全部样本）

现在我们已经清楚锁定了**弱蜂窝下真正的三大耗时大头**（按实测毫秒排序）：

1. **服务端 HLS 转码首分片等待（`Jellyfin` 4G）**：
   - 《碟中谍5》（`5463EFBF`）：`hls_segment = 15,883 ms`，端到端 **`21.28s`**；
   - 《指环王1》（`B9A3ECD7`）：`hls_segment = 2,937 ms` + `t1-t0 = 5,143 ms`，端到端 **`10.50s`**（稳态 `bufferAhead=94.4s`、体验极佳）。
2. **公网直连 `localRangeProxy` 首字节 + 首帧前过度读入（`WebDAV` 4G）**：
   - 《百变星君》（`2C4C8401`，仅 `5.63 GB` / `1080p MKV`）：**`t2-t1 = 3,100 ms`**，**`t3-t2 = 8,151 ms`**（首帧前累计读了 **`15.76 MB`**），端到端 **`11.31s`**（Wi-Fi 仅 `2.22s`）。
3. **蓝光 ISO UDF 索引准备（`BD ISO` 4G）**：
   - 《变形金刚2》（`ED54E706`）：**`t1-t0 = 6,577 ms`**（Wi-Fi `22B146AE` 为 `2,064 ms`），端到端 **`12.26s`**。

## 3. 小观察（打点 / 自动化）
- `hls_master` 与 `hls_playlist` 在 `5463EFBF` 与 `B9A3ECD7` 中均早于 `t1_media_url_ready` 发出，导致它们的 `t2MinusT1Ms=-`。
- 播放页 `+15s` 快进按钮在无障碍树中未匹配到 `forward/快进/15` 标签（后续若要自动化测 seek，建议顺手给快进/回退按钮补稳定 `accessibilityIdentifier`）。
