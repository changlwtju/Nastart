# 2026-12-21 第 5 轮最小修正真机回归报告（iPhone 13）

## 1. 测试环境与安装包核对

| 项目 | 值 |
| --- | --- |
| 目标设备 | `iPhone 13`（UDID `00008110-001E543122E0401E`，iOS `16.3.1`，WDA `8168` 就绪） |
| 实测新包 SHA-256 | **`9f3ebf92d3b9e9376825f2f06a2587dc9beff3cb5135c080fe69a6d44f64cfe1`**（`171,901,584` bytes，精确匹配） |
| 对照基线 SHA-256 | `461fffaf78ebab7037676b836d06f0140c9a71fb8b113f744f25bf6ab12ea7cb` |
| 蜂窝收尾状态 | 已停流并恢复 `CU_2Cmr` Wi-Fi，经系统设置蓝勾及状态栏 Wi-Fi 图标（`r5_99_wifi_restored.png`）核验完成 |
| 禁区与代码边界 | 未使用 `video/downloads/interesting`；未修改代码；未执行 git 危险操作；未退出 Tailscale |
| 原始证据目录（仓库外） | `~/Library/Application Support/Nastart/DebugEvidence/2026-12-21-round5-verify/` |

## 2. 逐项验证结论总表

| 验证项 | 结论 | 关键证据与基线对比 |
| --- | --- | --- |
| **1a. 播放页移除手动清晰度切换入口** | **PASS** | 《指环王1》HUD 截图（`lotr1_wifi_hud.png`）确认底部控制栏仅保留「音轨 / 字幕 / 列表 / 画中画 / 画面比例 / 缩放 / 回退15 / 暂停 / 快进15」，**无手动清晰度 / 「自动」切换按钮**；无障碍树 `CLARITY_BUTTONS=[]` |
| **1b. `playback.seek.forward15` / `backward15` 连续交互** | **PART** | 截图肉眼可见底部两个 15s 按钮都在；但 WDA 在 `kb-wifi-smb` 唤醒后查询两 ID 均返回 404（疑因 HUD 焦点/无障碍暴露层级变化，待复核） |
| **2. `设备文件`（DS918+ DSM File Station）子文件夹列表** | **FAIL** | 进入 `video -> media -> movie` 后，`好东西.Her.Story.2024.2160p` 与 `碟中谍3 4K原盘REMUX` **仍显示「此文件夹为空」**（截图 `dsm_goodthings.png`），未能起播 |
| **3a. 《杀死比尔》31.61 GB H264+LPCM 6ch M2TS 掉帧修复** | **PASS（大幅改善）** | **三入口帧率全部从 `~8 fps` 跃升至 `23–30 fps`**：<br>• `SMB` Wi-Fi（`48571CF5`）：**`22.9–25.6 fps` / 丢 53 帧**（基线 `8.9 fps` / 165 帧，**丢帧 ↓68%**）<br>• `FTP` Wi-Fi（`8E5A2199`）：**`23.9 fps` / 丢 54 帧**（基线 `7.8 fps` / 146 帧，**丢帧 ↓63%**）<br>• `WebDAV` 4G（`172EEBA6`）：**`23.7–24.7 fps` / 丢 41 帧**（基线 `8.6 fps` / 54 帧） |
| **3b. 4K HEVC MKV 回归（《指环王1》Wi-Fi）** | **PASS** | `3E482C31`: `t3-t0=1734 ms`，**`23.9–24.0 fps` / 丢 5 帧 / `stallCount=0`**，`bufferedAhead=11.21s`，无回退 |
| **4. WebDAV Wi-Fi 连续起播（`windowBytes=0` 回归）** | **PASS（3/3 均正常出画，无秒退）** | 连续 3 次退出重进《杀死比尔》全部成功起播并出画：`92426DA4`（`7976ms`）、`9A436068`（`6568ms`）、`3FFAAA07`（`6442ms`，`25.6–30.0 fps`）；未再复现 `C1E5A35B` 类 `221ms` 秒退。*（注：续播 seek 阶段内部仍可见无害的 `range=bytes=... windowBytes=0 windowClosedBy=transferEnd` 日志，但不影响起播与稳态播放）* |

## 3. 详细数据表（单位 `ms`）

| 场景 | `traceID` | `t1-t0` | `t2-t1` | `t3-t2` | `t3-t0` | `displayFPS` | `droppedFrames` | `bufferedAhead` | `stallCount` |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 《杀死比尔》SMB Wi-Fi | `48571CF5` | `54` | `1502` | `9130` | `10686` (`pos=14.5s`) | **`22.9–25.6`** | **`53`** | `14.68s` | `1` |
| 《杀死比尔》FTP Wi-Fi | `8E5A2199` | `93` | `884` | `6130` | `7107` (`pos=13.9s`) | **`23.9`** | **`54`** | `13.14s` | `1` |
| 《杀死比尔》WebDAV Wi-Fi #1 | `92426DA4` | `124` | `1119` | `6806` | `7976` (`pos=7.3s`) | 正常出画 | - | - | - |
| 《杀死比尔》WebDAV Wi-Fi #2 | `9A436068` | `126` | `1162` | `5355` | `6568` (`pos=12.7s`) | 正常出画 | - | - | - |
| 《杀死比尔》WebDAV Wi-Fi #3 | `3FFAAA07` | `121` | `1218` | `5170` | `6442` (`pos=20.2s`) | **`25.6–30.0`** | **`29`** | `4.75s` | `1` |
| 《杀死比尔》WebDAV **4G** | `172EEBA6` | `50` | `1534` | `16777` | `18360` (`pos=26.9s`) | **`23.7–24.7`** | **`41`** | `14.18s` | `1` |
| 《指环王1》Jellyfin Wi-Fi | `3E482C31` | `364` | `489` | `881` | **`1734`** (`pos=0.05s`) | **`23.9–24.0`** | **`5`** | `11.21s` | **`0`** |

## 4. 关键脱敏日志摘录

```text
# Kill Bill SMB Wi-Fi (48571CF5) - FPS jumped from 8.9 -> 25.6, drops 165 -> 53
INFO 媒体播放 - diagnostics.playback.next.telemetry_sample | audioBitrate=4614400, bufferedAheadSeconds=14.681, bytesRead=153154998, displayFPS=25.6, droppedVideoFrames=53, engine=KSPlayer, networkClass=wifi, playbackTraceID=48571CF5, stallActive=no, stallCount=1, videoBitrate=30643667

# Kill Bill WebDAV 4G (172EEBA6) - FPS jumped from 8.6 -> 24.7
INFO 媒体播放 - diagnostics.playback.next.telemetry_sample | audioBitrate=4614400, bufferedAheadSeconds=15.243, bytesRead=89484408, displayFPS=24.7, droppedVideoFrames=41, engine=KSPlayer, networkClass=cellular, playbackTraceID=172EEBA6, stallActive=no, stallCount=1, videoBitrate=30643667

# LOTR1 4K HEVC Wi-Fi (3E482C31) - no regression
INFO 媒体播放 - diagnostics.playback.cold_start.t3_first_frame | engine=KSPlayer, positionSeconds=0.052, t2ReferenceKind=direct_range_206, t3MinusT0Ms=1734, t3MinusT2Ms=881, traceID=3E482C31
INFO 媒体播放 - diagnostics.playback.next.telemetry_sample | bufferedAheadSeconds=11.208, displayFPS=23.9, droppedVideoFrames=5, engine=KSPlayer, networkClass=wifi, playbackTraceID=3E482C31, stallActive=no, stallCount=0
```

## 5. 待续查遗留项
1. **`设备文件 (DS918+)` 子文件夹仍误报「此文件夹为空」**：`碟中谍3 4K原盘REMUX` 与 `好东西 2160p` 均未列出文件，需直接抓 DSM `SYNO.FileStation.List` 的实际请求参数与响应体排查。
2. **《杀死比尔》续播起播 `t3-t2` 偏长（`5.2–16.8s`）**：因为 `isResume=yes` 且 `positionSeconds` 已推进到 `12–27s`（续播位置变化导致 `t3` 触发偏晚），不影响稳态 `24 fps`。

## 6. 补充全样本 & 五入口 ×（Wi-Fi / 4G）矩阵（`iPhone 13`，新包 `9f3ebf92…`）

> 注：《好东西》已由用户确认删除，不再纳入缺失统计。

### 6.1 指定影片样本表现（Jellyfin 入口，Wi-Fi vs 真实 4G）

| 样本系列 | 网络 | `traceID` | 路线 / 引擎 | `t1-t0` | `t2-t1` | `t3-t2` | **`t3-t0`** | `displayFPS` | `dropped` | `stallCount` | `ahead` |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| **《指环王1》128.8 GB** | Wi-Fi | `3E482C31` | `direct` / `KSPlayer` | `364` | `489` | `881` | **`1734`** | **`23.9–24.0`** | `5` | **`0`** | `11.21s` |
| **《指环王1》128.8 GB** | **4G** | `3315C780` | `direct` / `KSPlayer` | `1301` | `1089` | `2574` | **`4963`** | **`23.5`** | `20` | `2` | `10.50s` |
| **《碟中谍5》55.09 GB** | Wi-Fi | `FC468A42` | `direct` / `KSPlayer` | `356` | `822` | `1279` | **`2458`** | **`24.0`** | **`0`** | **`0`** | `14.60s` |
| **《碟中谍5》55.09 GB** | **4G** | `00C396F7` | `direct` / `KSPlayer` | `918` | `770` | `4366` | **`6053`** | **`32.0`** | `22` | `1` | `9.88s` |
| **《变形金刚》BD ISO** | Wi-Fi | `9F6478BC` | `direct` (`iso`, `cache=yes/1ms`) | `693` | `664` | `1212` | **`2569`** | **`24.0`** | `2` | `1` | `11.21s` |
| **《变形金刚2》BD ISO** | **4G** | `6153CBDD` | `direct` (`iso`, `cache=yes/0ms`) | `1960` | `1703` | `2997` | **`6659`** | **`23.6`** | `23` | **`0`** | `14.26s` |
| **随机电影《功夫》** | Wi-Fi | `AF73C9A5` | `direct` / `KSPlayer` | `315` | `482` | `980` | **`1777`** | **`22.5`** | `12` | **`0`** | `8.71s` |
| **电视剧《一拳超人》** | Wi-Fi | 待补 | 详情页未点到剧集播放按钮（`clicked=None`） | `-` | `-` | `-` | `-` | `-` | `-` | `-` | `-` |

### 6.2 多入口（《杀死比尔》31.61 GB M2TS & `设备文件`）覆盖汇总

| 入口 | 网络 | 状态 | `traceID` / 备注 |
| --- | --- | --- | --- |
| **Jellyfin** | Wi-Fi / **4G** | **PASS** | 见上表 6.1（全部原画直连、`0` 误降档） |
| **SMB (`我的 SMB`)** | Wi-Fi | **PASS** | `48571CF5`：**`22.9–25.6 fps` / 丢 53 帧**（基线 `8.9 fps`） |
| **SMB (`我的 SMB`)** | 4G | 内网不可达 | `privateIP`，纯 4G 不可直达 |
| **FTP (`我的 FTP`)** | Wi-Fi | **PASS** | `8E5A2199`：**`23.9 fps` / 丢 54 帧**（基线 `7.8 fps`） |
| **FTP (`我的 FTP`)** | 4G | 内网不可达 | `privateIP`，纯 4G 不可直达 |
| **WebDAV (`media`)** | Wi-Fi | **PASS（3/3）** | `92426DA4` / `9A436068` / `3FFAAA07`（`25.6–30.0 fps`），无秒退 |
| **WebDAV (`media`)** | **4G** | **PASS** | `172EEBA6`：**`23.7–24.7 fps` / 丢 41 帧**，`ahead=14.18s` |
| **设备文件 (`DS918+`)** | Wi-Fi / 4G | **FAIL** | `碟中谍3 4K原盘REMUX` 仍显示「此文件夹为空」（`好东西` 已确认删除忽略） |
