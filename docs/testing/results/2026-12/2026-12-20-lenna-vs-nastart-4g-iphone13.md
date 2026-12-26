# 2026-12-20 iPhone 13 真实 4G 配对对比：Lenna vs Nastart（同片源 00:00）

- **设备**：`iPhone 13`（UDID `00008110-001E543122E0401E`，iOS `16.3.1`）
- **片源**：Jellyfin《指环王1：护戒使者》（`128.8 GB` / `4K HEVC DoVi P7` / `75.22 Mbps` / `MKV`）
- **起点**：两款 App 均通过搜索精确锁定详情页，并从 **`00:00`** 从头播放
- **网络**：真实 4G 蜂窝（系统设置关闭 `无线局域网` 开关至 `0`；`Nastart` syslog 证实 `networkType=cellular`）
- **Nastart 构建**：`5a156bcbe7c64b4bfc3b983103771a2d4d26bc3409c18b65fd754943dff40fe6`（Debug，4 点打点包）
- **原始证据目录**（仓库外）：`~/Library/Application Support/Nastart/DebugEvidence/2026-12-20-lenna-vs-nastart-4g/`

## 同条件实测对比

| 指标 | **Lenna**（直连 `Dolby Vision P7`） | **Nastart**（`A3832384` 直连 → `9AF9AADF` 降档转码） |
| --- | --- | --- |
| 首段路线 | 原画直连（左下角显示 `Dolby VISION P7`） | `direct`（`KSPlayer`），`t=21.6s` 后触发 `bitrateFallback` 切 `transcode` |
| `t=6s` | `00:01`（`1.9 MB/s`，黑场渐入） | `00:02`（`3.1 MB/s`，黑场渐入） |
| `t=8s` | 渐亮过渡 | **首帧画面出现 + 转圈（`1.6 MB/s`）** |
| `t=10s` | **`00:05` 清晰画面（`5.6 MB/s`，无转圈）** | 持续缓冲 |
| `t=18s` | **转圈（`1.3 MB/s`）** | 画面恢复前缓冲 |
| `t=28s` | 过渡 | **清晰 `NEW LINE CINEMA`（无转圈）** |
| `t=40s` | **清晰 `NEW LINE CINEMA presents`（无转圈）** | 正常推进 |
| `Nastart` 4 点打点 | 不适用（竞品闭源） | `A3832384` (`direct`): `t1-t0=517 ms`, `t2-t1=699 ms`, `t3-t2=4462 ms`, **`t3-t0=5677 ms`**<br>`9AF9AADF` (`transcode`): `playbackInfoMs=241`, `t1-t0=280 ms`, `hls_master=500 ms`, `hls_playlist=1324 ms`, **`hls_segment=6522 ms`** |

## 对比结论（含上一轮 `DS One` 基线）

1. **原画直连起播速度**：三者都可以在 4G 下跑通《指环王1》直连起播；`Nastart` 本轮直连 `t3-t0=5.68s`（`t=6s` 到 `00:02`），与 `Lenna`（`t=6s` 到 `00:01`，`t=10s` 到 `00:05`）**同一量级**，不再落后于竞品。
2. **中后段稳定性差异在于策略而非解码能力**：
   - `Lenna` **全程坚持 `Dolby Vision P7` 直连**，在 `t=18s` 出现短时弱网转圈（`1.3 MB/s`）后自动恢复并保持原画播放到 `t=40s`，没有推倒重建播放器。
   - `Nastart` 则在 `t=21.6s`（播放至 `4.052s`）触发 `bitrateFallback`，重新请求转码并再等 **`6.522s`** 首个 `hls_segment`。
3. **本轮新证据再次支持「稳态优先、避免激进切换」**：相比 `75 Mbps` 大文件在 4G 下反复做 `direct → transcode` 重启，更应参考 `Lenna` / `DS One` 坚持直连 + 缓冲恢复（除非用户显式选转码或直连连续真正失败/长时间卡死）。
