# 2026-12-20 真机视频测试矩阵实跑与问题记录（iPhone 13 + iPad A16）

## 1. 环境与被测构建

| 项目 | 实测值 |
| --- | --- |
| 日期 / 时区 | 2026-12-20（Asia/Shanghai，对应本地回环执行窗 12:40–13:16） |
| 仓库路径 | `/Users/lagransun/workspace/Nastart`（未回滚任何无关未提交改动） |
| 被测包（iPhone 13 / iPad A16） | 同源 Debug `Nastart.app`，SHA-256 `5b8013984a952ef50fb60cde4b6bc85888425456934c8b2ffc598bc14579e020` |
| **iPhone 13** | `iPhone14,5` / iOS 16.3.1，UDID `00008110-001E543122E0401E`，USB 已连，WDA 16.1.5（`127.0.0.1:8168` `ready=true`，session `4D0F8CD7-1F05-4D60-B28E-690909FFC34B`），Jellyfin 端点 `https://lagransun.cn:8097` |
| **iPad (A16)** | `iPad15,7` / iPadOS 27.2.1，UDID `00008120-000865400C920032`，USB 已连，原 Runner 中断（`ConnectionResetError` / `** BUILD INTERRUPTED **`）；本轮重拉后台 `xcodebuild test-without-building`（日志 `/tmp/nastart-matrix-20261220/wdaipad_restart.log`）后 WDA 16.1.5（`127.0.0.1:8170`）恢复 `ready=true`（session `62605472-D4AE-4524-9502-66F0824710AC`），Jellyfin 端点 `http://192.168.1.64:8096` |
| **Apple TV 4K** | `AppleTV14,1` / tvOS 27.2，Wi-Fi 在线待机 AirPlay 画面，无实体遥控，本轮未操作 |
| **iPhone 18 Pro Max** | 不在现场，按约束零触碰 |
| 安全红线核查 | 未使用 `video/downloads/interesting`，未退出 Tailscale，未删除 `~/Downloads` 或离线 SPM 缓存 |

## 2. 本轮实测结果汇总（严格实证口径）

> **口径说明**：未物理听音的 `AUD` 一律记 `U`；未完整核实的控制/退出项记 `U`；未见画面或工具阻塞项绝不标 `P`。

### 2.1 iPhone 13 · S19《指环王1：护戒使者》（`IP-J` / Jellyfin `https://lagransun.cn:8097`）

- 媒体规格：`4K · H.265 · HDR`、`TRUEHD · 7.1`、`MKV`、`128.8 GB`（`3:48:18`），初始断点 `00:52:13`；已选音轨 `English (compatibility track) - Dolby Digital - 5.1`，已选字幕 `Chinese (Simplified) - PGSSUB`。
- 实测项与结论：
  - `LIB = P`：Jellyfin 在线，继续观看与详情页正常加载。
  - `FF = P`：点「从头播放」后 `t=3s`（`00:01`）即见真实片头画面与 CMCT 压制中文字幕，状态栏 `6.1 MB/s`（`02_t3s.png`）。
  - `ST = F/PART`：**发现缓冲问题**——`t=10s` 实屏出现转圈缓冲（`1.7 MB/s`，`02_t10s.png`），至 `t=30s` 恢复到 `00:19`（`2.0 MB/s`，`02_t30s.png`）；后续连续推进至 `10:42+`（`03_current.png`）。
  - `PA = P`：横屏唤出控栏（`10:41`，`04_controls.png`），点 `暂停` 后停留 `11:25` 保持 3 秒不推进（`05_paused_t0.png` / `05_paused_t3.xml`，`0 KB/s`），再点 `播放` 恢复推进至 `11:32`（XML）/ `11:35`（截图）（`08_resumed_t5.png`）。
  - `SK = P`：暂停态点 `前进 15 秒` → 精确落点 `11:40`（`2.7 MB/s`，保持暂停，画面变化，`06_seek_fwd15.png`）；点 `后退 15 秒` → 精确回到 `11:25`（`0 KB/s`，保持暂停，实屏与 `05_paused_t0.png` 帧一致，`07_seek_back15.png`）。
  - `EX = P`：点 `完成` 正常退出回竖屏详情页（`390×844`），断点由 `00:52:13` 更新为 `00:13:19 / 03:48:18`（`10_exit_detail.png`）。
  - `V-AP-05 = P`（MKV 子项）：播放页点 `playback.airplay` 弹出准确提示文案：`此路线无法直接投送。请在 Jellyfin 或设备文件中选择可定位、大小已知的 MP4、M4V 或 MOV 原片。转码 HLS 和其他格式可在控制中心手动选择屏幕镜像。` 点 `完成` 正常关闭且不崩溃（`09_airplay_mkv.png`）。
  - `SUB = PART`：`02_t3s.png`、`02_t10s.png` 片头中文字幕及 `04_controls.png` 对白字幕 `眼前道路无止尽` 均清晰无乱码；字幕菜单切换与正片长时核验未做。
  - `AUD = U`（未现场听音）；`AT / SU / Q / PP / MEM = U`（本轮未测）。
- 证据路径：`/tmp/nastart-matrix-20261220/s19_ip_j/`（`01_detail.{png,xml}`、`02_t3s.png`、`02_t10s.{png,xml}`、`02_t30s.{png,xml}`、`03_current.{png,xml}`、`04_controls.{png,xml}`、`05_paused_t0.{png,xml}`、`05_paused_t3.xml`、`06_seek_fwd15.{png,xml}`、`07_seek_back15.{png,xml}`、`08_resumed_t5.{png,xml}`、`09_airplay_mkv.{png,xml}`、`10_exit_detail.{png,xml}`）。

### 2.2 iPhone 13 · Jellyfin 样本可用性核查

通过 Jellyfin 搜索页依次查询矩阵代表样本（证据：`/tmp/nastart-matrix-20261220/jf_search/`）：

| 样本 | 搜索词 | Jellyfin 当前状态 |
| --- | --- | --- |
| S01 | `哈尔的移动城堡` | **样本缺失**（`没有找到匹配内容`） |
| S03 | `碟中谍3` | **可用**（`碟中谍3, 2006 · 2h 5m`） |
| S08 | `黑豹` | **样本缺失**（`没有找到匹配内容`） |
| S11 | `神奇动物` | **样本缺失**（`没有找到匹配内容`） |
| S18 | `方世玉` | **样本缺失**（`没有找到匹配内容`） |
| 扩展对照 | `变形金刚`（2007） | **可用**（见 2.4；实为 **TS** 容器，非 ISO 原盘） |
| S02 | `杀死比尔` | **可用**（`杀死比尔, 2003 · 1h 50m`、`杀死比尔2, 2004 · 2h 16m`；见 2.6） |
| S13 | `非诚勿扰` | **误匹配**（仅返回剧集 `Ipartment 2011 · S4E8`，无同名电影） |
| S14 / S15 / S09 / S04 / S06 / S07 / TV04 | `无间道` / `奥本海默` / `天空之城` / `好东西` / `爱情神话` / `白日焰火` / `白夜追凶` | **样本缺失**（均返回 `没有找到匹配内容`） |
| TV05 | `繁花` | **可见剧集但 `分集 0`**（`2023 · 46m`，详情页无播放入口） |
| TV07 | `绝命毒师` | **可用**（`2008` 剧集条目） |
| TV08 | `辅佐官` | **可用**（`辅佐官：改变世界的人们, 2019 · 45m`，详情页显示 `分集 10`） |

### 2.3 iPhone 13 · S03《碟中谍3》（`IP-J` / Jellyfin `https://lagransun.cn:8097`）

- 媒体规格：`1080p · H.265 · HDR`、`TRUEHD · 5.1`、`MKV`、`43.34 GB`（`02:05:24`），初始断点 `00:22:06`；默认音轨 `English Dolby TrueHD Audio 5.1 @ 4177 kbps - 默认`，默认字幕 `Chs/SUP 简体中英特效 by pqzm777 - Chinese - 默认 - PGSSUB`。
- 实测项与结论：
  - `LIB = P`：搜索与详情页正常打开（`01_detail.png`）。
  - `FF = PART`：点「继续观看」后 `t=3s`（`22:06`）处于起播转圈缓冲（`4.3 MB/s`，`02_t3s.png`）；`t=10s` 出画（清晰 HDR 色调映射实屏，`02_t10s.png`）。
  - `ST = F/PART`：`t=30s` 清晰播放且出双语字幕（`02_t30s.png`），但至 `23:58` 再次出现**转圈缓冲（`1.0 MB/s`）**（`04b_paused_t3.png`）。
  - `SUB = PART`：`02_t30s.png` 可见清晰中英双语 PGSSUB 字幕（`- 狗娘养的 - 不！` / `- Son of a bitch. - No!`），`04b_paused_t3.png` 可见 `- 你记得吗？ - 不 定时...` / `- Do you remember that? - No. Time-release...`，无乱码或重叠。
  - `PA / SK = U`：本轮脚本在缓冲期间调用 `element/click` 点击 `暂停` / `前进 15 秒` / `后退 15 秒` 未见时钟暂停或回退（`23:45 → 23:58 → 24:15 → 24:29`），暂不判通过亦不直接归因为产品 Bug（需在无缓冲稳态下复测控栏响应）。
  - `EX = P`：点 `完成` 正常退出回竖屏详情页，断点由 `00:22:06` 更新为 `00:24:47 / 02:05:24`（`08b_exit_detail.png`）。
  - `AUD = U`（未听音）；`AT / SU / Q / PP / MEM = U`。
- UI 细节发现：竖屏详情页左上角 `< 搜索 Jellyfin` 返回按钮叠在海报亮部人脸区域，对比度偏低（`08b_exit_detail.png`；`变形金刚` 2007 详情页亦同，`tf07_ip_j/01_detail.png`）。
- 证据路径：`/tmp/nastart-matrix-20261220/s03_ip_j/`。

### 2.4 iPhone 13 · 扩展样本《变形金刚》（2007）（`IP-J` / `TS` 容器）

- 媒体规格：`1080p · H.264`、`TRUEHD · 5.1`、容器徽章 **`TS`**、`28.25 GB`、`Jellyfin`，音轨 `Dolby Digital - 5.1`，字幕 `Chinese - PGSSUB`，无初始断点（确认该 Jellyfin 条目并非 ISO 原盘）。
- 第二轮实测与第三轮清理复核结论：
  - `LIB = P`：搜索与详情页正常加载（`01_detail.png`）。
  - `FF = PART`：点 `在 Nastart 中播放 1080p · H.264` 后，`t=3s`（`00:00 / 2:23:27`）处于起播转圈缓冲（`2.0 MB/s`，`02_t3s.png`）；`t=10s` 清晰出画（DreamWorks 星空云层片头，`02_t10s.png`）。
  - `ST = PART`：`t=30s` 仍清晰连续出画、无转圈（`02_t30s.png`）；未做 10 分钟长稳采样，记 `PART`。
  - `PA = P`：唤出控栏（`00:31`，`4.1 MB/s`），点 `暂停` 后停留 **`00:34 / 2:23:27`**，`0 KB/s`（`04_paused_t3.png`）。
  - `SK = P`：暂停态点 `前进 15 秒` → 精确落点 **`00:49 / 2:23:27`**（`IN ASSOCIATION WITH HASBRO` 片头字卡，短时转圈 `5.0 MB/s`，XML `1.4 MB/s`，`05_seek_fwd15.png`）；点 `后退 15 秒` → 精确回到 **`00:34 / 2:23:27`**（与暂停帧一致 `EAM` 字样，短时转圈 `3.6 MB/s`，XML `1.9 MB/s`，`06_seek_back15.png`）。
  - `V-AP-05 = P`（TS 子项）：点 `playback.airplay` 弹出准确不支持文案：`此路线无法直接投送。请在 Jellyfin 或设备文件中选择可定位、大小已知的 MP4、M4V 或 MOV 原片。转码 HLS 和其他格式可在控制中心手动选择屏幕镜像。`（`07_airplay_ts.png`）。
  - `EX = P`：第三轮清理关闭 AirPlay 弹窗并正常退出回竖屏详情页，目视确认 **`继续观看 00:00:34 / 02:23:27`** 断点准确保存（`round3_discover/ip_03_jf_home.png`）。
  - `AUD = U`（未听音）；`SUB / AT / SU / Q / PP / MEM = U`。
- 证据路径：`/tmp/nastart-matrix-20261220/tf07_ip_j/` 及 `/tmp/nastart-matrix-20261220/round3_discover/ip_03_jf_home.png`。

### 2.5 iPad (A16) · S19《指环王1：护戒使者》（`P11-J` / Jellyfin `http://192.168.1.64:8096`）

- WDA 恢复：后台重启 Runner 后 `127.0.0.1:8170` 正常响应 HTTP 200，成功创建 session 并进入 Nastart 窗口。
- **跨端断点同步核实**：iPad 详情页直接读到 iPhone 13 刚才退出写入的断点 **`00:13:19 / 03:48:18`**（`04_s19_detail.png`）；默认字幕在 iPad 上显示为 `关闭字幕`（与 iPhone 13 上的 `Chinese (Simplified) - PGSSUB` 不同，记录为两端各自偏好/状态差异）。
- 实测项与结论：
  - `LIB = P`：详情页正常加载（`04_s19_detail.png`）。
  - `FF = P`：内网 LAN 直连下 `t=5s`（`13:22 / 3:48:18`）即见清晰 4K H.265 HDR 画面，状态栏 **`30.8 MB/s`**，无转圈缓冲（`05_s19_t5s.png`）。
  - `ST = P`（连续画面切片）：首轮 `t=13s` / `06_s19_exit.png` 及第二轮 `07_controls.png` → `08_paused_t3.png` → `09_seek_fwd15.png` → `10_seek_back15.png`（13:23–13:26，跨越比尔博生日宴多组镜头）全程清晰流畅、无转圈缓冲；但未做精确 10 分钟长稳与实声核验。
  - `EX / PA / SK = U`（**工具/控制栏阻塞**）：iPadOS 27 竖屏窗口模式下，控制栏自动隐藏后 WDA 对 `playback.controls.toggle` / `显示或隐藏播放控制` 执行 `element/click` 与 `tap_center` 均保持 `控制栏已隐藏`，无法触发暂停、±15s 与完成退出（第三轮探测 `win_size={'width': 820, 'height': 882}` 已回到分栏侧边栏）。
  - `AT / SU / Q / PP / MEM = U`；`AUD = U`（未听音）；`SUB = U`（iPad 端为 `关闭字幕`）。
- 证据路径：`/tmp/nastart-matrix-20261220/ipad_a16/`。

### 2.6 iPhone 13 · S02《杀死比尔》（`IP-J` / `TS` + `LPCM 5.1`）

- 媒体规格：`1080p · H.264`、**`LPCM · 5.1`**、容器徽章 **`TS`**、`31.61 GB`（`01:50:43`），初始断点 `00:28:16`；音轨 `English - LPCM - 5.1`，字幕 `Chinese - PGSSUB`。
- 第三轮实测项与结论：
  - `LIB = P`：搜索（`响应耗时, 209 ms`）与详情页正常加载（`01_detail.png`）。
  - `FF = PART`：点「继续观看」后 `t=3s`（`28:16 / 1:50:43`）处于起播转圈缓冲（`— KB/s`，`02_t3s.png`）；`t=10s`（`28:17`）清晰出画（`8.8 MB/s`，`02_t10s.png`）。
  - `ST = PART`：`t=30s` 清晰连续播放且自动隐藏控制栏、无转圈（`02_t30s.png`）；未做 10 分钟长稳采样，记 `PART`。
  - `SUB = PART`：`02_t10s.png` 可见中文字幕 `第一：不准打她`，`02_t30s.png` 可见 `第二條：不准用力錫、啜 / 不准留下任何印`（无方框/乱码；注：繁简混排为片源 PGSSUB 位图自带）；`05_seek_fwd15_real.png` 可见 `炮車`。
  - `PA = P`：通过 `Button:显示或隐藏播放控制` 稳定唤出控栏（`31:46 / 1:50:43`），点 `暂停` 后停留 **`31:49 / 1:50:43`**，`0 KB/s`（`04_paused_t3_real.png`）。
  - `SK = P`：暂停态点 `前进 15 秒` → 精确落点 **`32:04 / 1:50:43`**（`871 KB/s` 截图 / `5.0 MB/s` XML，钥匙特写画面一致，`05_seek_fwd15_real.png`）；点 `后退 15 秒` → 精确回到 **`31:49 / 1:50:43`**（`0 KB/s`）。
  - `V-AP-05 = P`（TS / LPCM 5.1 子项）：点击 `playback.airplay` 弹出准确不支持文案（`07_airplay_real.png`），单次点击关闭弹窗且不崩溃。
  - `EX = P`：点击 `完成` 正常退出回竖屏详情页，断点由 `00:28:16` 更新为 **`00:31:49 / 01:50:43`**（`08_exit_detail_real.png`）。
  - `AUD = U`（未听音）；`AT / SU / Q / PP / MEM = U`。
- 证据路径：`/tmp/nastart-matrix-20261220/r3_s02_killbill/`（`01_detail.png`、`02_t3s.png`、`02_t10s.png`、`02_t30s.png`、`04_paused_t3_real.png`、`05_seek_fwd15_real.png`、`07_airplay_real.png`、`08_exit_detail_real.png`）。

### 2.7 iPhone 13 · 剧集样本《辅佐官：改变世界的人们》S2E6《迷宫》（`IP-J` / `MKV` + `H.264` + `E-AC3 2.0`）

- 媒体规格：`1080p · H.264`、`E-AC3 · 2.0`、容器徽章 **`MKV`**、`1.17 GB`（`1:05:14`），默认字幕 `Korean [Forced] - 强制的 - SUBRIP`。
- 第四轮实测项与结论：
  - `LIB = P`：搜索与剧集页（10 集，`响应耗时, 109 ms`）正常进入 S2E6 单集详情页（`01_detail.png`）。
  - `FF = P`：点「在 Nastart 中播放 第 6 集 · 1080p · H.264」后 `t=3s` 即在 **`00:02 / 1:05:14`** 清晰出画（`3.3 MB/s`，`02_t3s.png`），控制栏完整显示。
  - `ST = PART`：`t=10s`（`02_t10s.png`）与 `t=25s`（`02_t25s.png`）画面连续清晰推进且自动隐藏控制栏，无转圈缓冲；未做 10 分钟长稳采样，记 `PART`。
  - `PA = PART`：唤出控栏（`00:29`，`0 KB/s`）点 `暂停`，下一帧停在 **`00:32 / 1:05:14`**，`0 KB/s`，按钮切为 `播放`（`04_paused_t3.png`）。
  - `V-AP-05 = P`（MKV / E-AC3 2.0 子项）：点击 `playback.airplay` 弹出准确不支持文案（`07_airplay.png`）。
  - `SK / EX / SUB / AUD = U`：`pause=True` 后控栏自动隐藏导致脚本的 `fwd15`/`back15`/`exit` 未命中按钮，后续转为清晰度切换专项观察。
- **清晰度切换（`Q`）专项真机观察结论（`Q = F` / 体验缺陷）**：
  - 菜单档位错误：`LaunchpadView.swift:10412–10448` 的 `videoQualityOptions(sourceBitrate:)` 硬编码 7 档码率（`30M / 20M / 12M / 10M / 8M / 4M / 2M`），未按片源码率/分辨率过滤。导致 **`1080p · 2 Mbps`** 的《迷宫》直接显示 **`4K (30 Mbps)`、`1080p (20/12/10 Mbps)`、`720p (8 Mbps)`、`480p (4/2 Mbps)`** 等高于原画码率的误导选项（`r4_tv08_quality_v3/02_quality_menu.png`）。
  - 切换行为实测（暂停态 `00:32 / 1:05:14`）：
    - `自动 → 720p, 8 Mbps`：点击后 `t=2s` 顶部速率闪现 **`2.1 MB/s`**（XML `— KB/s`），随后 `t=6s / 15s / 25s` 均跌至 **`0 KB/s`**，进度停在 `00:32`、按钮仍为 `播放`（`r4_tv08_quality_v4/01_720p_t2s.png`、`01_720p_t25s.png`）。重开菜单确认勾选已变为 `720p, 8 Mbps=1`（`02_quality_after_720p.png`）。
    - `720p → 480p, 2 Mbps`：点击后 `t=4s` 与 `t=10s` 均为 `0 KB/s`、进度停在 `00:32`（`03_480p_t10s.png`）。
  - 根因与问题表现：(1) 选了高于或等于原画码率的档位（如 `720p 8 Mbps` vs 原片 `2 Mbps`）时，服务端按 `maxStreamingBitrate` 会直接返回 DirectPlay 原片，体感“切了没变化”；(2) 全程无切换中/已切换提示，且工具栏图标固定为 `4k.tv` 静态图标，无当前清晰度/直连/转码标识。
- 证据路径：`/tmp/nastart-matrix-20261220/r4_tv08_ep/`、`/tmp/nastart-matrix-20261220/r4_tv08_quality_v3/`、`/tmp/nastart-matrix-20261220/r4_tv08_quality_v4/`。

## 3. 发现的问题与开放项

1. **公网 Jellyfin（`https://lagransun.cn:8097`）大文件播放中途缓冲**：iPhone 13 上 S19（`t=10s / 1.7 MB/s`）与 S03（`23:58 / 1.0 MB/s`）均复现转圈缓冲；《变形金刚》（TS，`28.25 GB`）在 `t=3s`（`2.0 MB/s`）及 `±15s` seek 后也出现短时转圈（`5.0 MB/s` / `3.6 MB/s`）；《杀死比尔》（TS，`31.61 GB`）在 `t=3s` 亦见起播转圈（`— KB/s`），`t=10s`（`8.8 MB/s`）恢复。对比同片 S19 在 iPad 内网 LAN（`http://192.168.1.64:8096`）达 `30.8 MB/s` 无缓冲，当前瓶颈明显与公网链路吞吐波动相关。
2. **矩阵代表样本缺失与剧集异常（按用户指示跳过缺失项）**：Jellyfin 当前搜不到 S01《哈尔的移动城堡》、S08《黑豹》、S11《神奇动物》、S18《方世玉》、《无间道》、《奥本海默》、《天空之城》、《好东西》、《爱情神话》、《白日焰火》、《白夜追凶》；`非诚勿扰` 误匹配为剧集 `Ipartment 2011 · S4E8`；`繁花` 详情页显示 **`分集 0`** 无可播集数（`r3_tv05_fanhua/01_detail.png`）。
3. **详情页状态栏/导航栏深色文字低对比度（已修复源码，待装机复核）**：《变形金刚》（`round3_discover/ip_03_jf_home.png`）、《杀死比尔》（`r3_s02_killbill/01_detail.png`）、《繁花》（`r3_tv05_fanhua/01_detail.png`）与《辅佐官》（`r3_tv08_fuzuoguan/01_detail.png`）顶部状态栏时间/信号/Wi-Fi 图标均渲染为**黑色**叠在深色海报上，几乎不可见；`辅佐官` 导航栏标题与 `S03/变形金刚` 左上 `< 搜索 Jellyfin` 同样对比度偏低。建议详情页顶部统一强制 `.preferredColorScheme(.dark)` 或浅色状态栏样式并加深顶部渐变遮罩。
4. **白色 Home Indicator 重叠详情页底部 `简介` 正文（已修复源码，待装机复核）**：退出播放器回到详情页及进入电影详情页时，底部白色 Home Indicator 横条横压在 `简介` 文字行中间（`round3_discover/ip_03_jf_home.png`、`r3_s02_killbill/01_detail.png`、`r3_s02_killbill/08_exit_detail_real.png`）。建议检查底部安全区留白或隐藏/避让策略。
5. **S03 缓冲态控栏点击未生效（待复测）**：`element/click` 在 `1.0 MB/s` 转圈窗点击 `暂停`/`±15s` 后时钟仍推进，需在无缓冲稳态下人工或 WDA 复测区分工具命中问题与交互缺陷。
6. **AirPlay 不支持弹窗存在重复无障碍 `完成` 按钮**：iPhone 13 `tf07` 打开 `airplay.unsupported` 弹窗时，WDA 无障碍树同时暴露弹窗与底层播放器的两个 `Button:完成`，建议给弹窗关闭按钮补充唯一 `accessibilityIdentifier`。
7. **iPadOS 27 竖屏窗口模式播放控制栏无法被 WDA 唤醒（TOOL）**：`playback.controls.toggle` / `显示或隐藏播放控制` 经 `click` 与 `tap_center` 后仍为 `控制栏已隐藏`，后续需人工确认轻点屏幕是否正常唤出或排查无障碍层命中区域。
8. **iPhone 13 Jellyfin 与 iPad 字幕默认状态不一致**：同片 S19 在 iPhone 13 为 `Chinese (Simplified) - PGSSUB`，iPad 为 `关闭字幕`（断点 `00:13:19` 则正常同步）。
9. **待用户回到真机面前执行**：
   - AirPlay 音频切换（外放 → MacBook AirPlay）及诊断日志复核；
   - `AUD` 物理听音核查、合格 MP4/M4V/MOV 的 `V-AP-01–04 / V-AP-06` 投屏实测；
   - `dsmFile` / SMB / WebDAV / FTP / SFTP / Emby / Plex 与 Apple TV 4K 实体遥控窗口。

## 4. 修改项说明

- `ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/MediaDetailPresentation.swift`：新增 `View.mediaCinemaDetailChrome()` 及 `MediaCinemaDetailAppearanceBridge`（强制深色状态栏/导航栏与白色返回按钮，并在离开页面时恢复原值；叠加 `.persistentSystemOverlays(.hidden)` 与底部 24pt 渐变安全区遮罩）。
- `ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift`：
  - `JellyfinSeriesView` 与 `JellyfinMediaDetailView` 改用 `.mediaCinemaDetailChrome()`，后者底部留白由 `36` 增至 `56`。
  - 修复清晰度选项过滤与反馈：`videoQualityOptions(sourceBitrate:sourceVideoDescription:)` 解析片源分辨率与码率，过滤掉高于原画分辨率或码率的误导档位，并在原画副标题显示实际分辨率与码率（如 `1080p · 2.4 Mbps`、`1080p · 38 Mbps`）；工具栏由静态 `4k.tv` 改为动态当前清晰度文本胶囊徽章（`accessibilityValue` 含 `直连/转码`）；菜单顶部增加 `当前：<档位> · <直连/转码>` 状态行；补充 `playback.quality.banner` 切换提示胶囊（`正在切换到…` / `已切换到…`）。
- 为减少用户端 `RequiresNetworkAccess` 审批弹窗，每轮 WDA SSH 回环均已合并为单次批处理脚本执行。

## 5. 第五轮：详情页 UI 复核与清晰度修复装机实测（2026-12-20）

### 5.1 详情页 UI 修复复核（iPhone 13 · 构建 SHA-256 `21938df301377259ec30a3bdff43b85acccf65baf56f96e77d80a7d2212fa02e`）

- 证据目录：`/tmp/nastart-matrix-20261220/r5_verify/`（已覆盖安装并通过 WDA session `CCB1C5FD-2C73-416D-B0B9-ABAE232D97C1` 采屏目视复核）：
  - `03_fuzuoguan_series.png`（《辅佐官：改变世界的人们》剧集详情页）：顶部状态栏（`14:33`/信号/Wi-Fi/`100%`）纯白清晰；`< 返回` 与标题在深色渐变遮罩上高对比；底部 Home Indicator 位于 24pt 深色渐变安全区遮罩内、未压住 `分集 10`。
  - `04_fuzuoguan_ep.png`（《辅佐官》S2E6《迷宫》单集详情页）：顶部状态栏与 `< 辅佐官：改变世界的人们` 纯白清晰；底部演职员缩略图行与 Home Indicator 分离清晰。
  - `05_killbill_movie.png`（《杀死比尔》电影详情页）：即便海报上部为亮黄色，顶部状态栏与 `< 搜索 Jellyfin` 仍保持纯白高对比；底部 `简介` 正文与 Home Indicator 区域分离清晰。
- 结论：**详情页状态栏/返回按钮对比度与底部 Home Indicator 安全区遮罩修复复核通过（P）**。

### 5.2 清晰度档位过滤与模式标识实测（iPhone 13 · 构建 SHA-256 `031fdb0ac715b54de1c416ab17b71bd7c38f5d70a834fbca5cd5534fa4733d3c`）

- 通过 Xcode 26.6 离线 SPM 构建并经 `gui/$(id -u)` launchd 签名成功（`BUILD_RC=0`，`Dec 20 14:38`，`171,231,184 B`），`ideviceinstaller` 覆盖安装 `INSTALL_RC=0`。
- 证据目录：`/tmp/nastart-matrix-20261220/r5_quality_fix/`。
- **样本 A：《辅佐官：改变世界的人们》S2E6《迷宫》**（`1080p · 2.4 Mbps`、`MKV`）：
  - 工具栏按钮：`playback.qualityMenu` 显示胶囊文字 **`自动`**，`accessibilityValue="自动 · 直连"`。
  - 菜单顶部状态行：**`当前：自动 · 直连`**。
  - 菜单选项（过滤后仅保留 3 项，无 `4K 30M` / `1080p 20M/12M/10M` / `720p 8M` / `480p 4M` 误导选项）：`自动（根据当前网络自动选择，已勾选）`、`原画（1080p · 2.4 Mbps）`、`480p（2 Mbps）`。
  - 截图：`r5_quality_fix/c1_quality_menu.png` / `c1_quality_menu.xml`。
- **样本 B：《杀死比尔》**（`1080p · 38 Mbps`、`TS`）：
  - 工具栏按钮：`playback.qualityMenu` `accessibilityValue="自动 · 转码"`（正确区分与《迷宫》的直连/转码状态）。
  - 菜单顶部状态行：**`当前：自动 · 转码`**。
  - 菜单全部节点（已过滤掉 `4K 30 Mbps`）：`自动（已勾选）`、`原画（1080p · 38 Mbps）`、`1080p (20 Mbps)`、`1080p (12 Mbps)`（以上可见），以及折叠区 `1080p (10 Mbps)`、`720p (8 Mbps)`、`480p (4 Mbps)`、`480p (2 Mbps)`（`visible=false`，需滚动弹窗点击）。
  - 截图：`r5_quality_fix/c2_quality_menu_before.png` / `c2_quality_menu_before.xml`。
- 结论与开放项：**`Q = PART`**——低/高码率双样本的档位过滤、原画规格副标题、工具栏动态徽章及 `直连/转码` 状态行已真机实屏通过；因《杀死比尔》`720p/480p` 选项位于滚动菜单下方，本轮自动化未命中点击，**切档瞬间 `playback.quality.banner` 提示与切后徽章更新待下次滚动弹窗补测**。

## 6. 第六轮：清晰度全链路闭环、音轨/字幕/AirPlay/退出与三系列锁定（2026-12-20 15:11–15:18）

- **被测设备与构建**：
  - **iPhone 13**（iOS 16.3.1，WDA `:8168` session `CCB1C5FD-2C73-416D-B0B9-ABAE232D97C1`，`com.changliwen.nastart` PID `60518`，运行包 `031fdb0ac715b54de1c416ab17b71bd7c38f5d70a834fbca5cd5534fa4733d3c`，未覆盖安装本轮未打包的 `MediaDetailPresentation.swift` / `VideoAirPlay.swift` 源码微调）。
  - **iPad (A16)**（iPadOS 27.2.1，WDA `:8170` session `62605472-D4AE-4524-9502-66F0824710AC`，PID `8578` / `399367c3…`）：`15:11:32` 初检唤醒正常（`xml=137746B`，`820×882`，Nastart 启动台在线）；`15:14:28` / `15:16:08` 复检时 `xml=0B`（休眠/锁屏，`TOOL`），未完成双机并发实播采样。
  - **iPhone 18 Pro Max**：外出离线，零触碰。**Apple TV 4K**：待机无实体遥控，未操作。
  - **Mac 侧网络**：`192.168.1.64:8096` 从 Mac 本机直连报 `OSError(65, 'No route to host')`；iPhone 13 侧播放与搜索均正常响应。
- **三系列片源锁定（证据 `/tmp/nastart-matrix-20261220/r6_run3/05_search_*.png`）**：
  - **碟中谍系列（7 部）**：`碟中谍` (1996, 1h 50m)、`碟中谍2` (2000, 2h 3m)、`碟中谍3` (2006, 2h 5m)、`碟中谍4：幽灵协议` (2011, 2h 12m)、`碟中谍5：神秘国度` (2015, 2h 11m)、`碟中谍6：全面瓦解` (2018, 2h 27m)、`碟中谍7：致命清算（上）` (2023, 2h 43m)。
  - **变形金刚系列（3 部）**：`变形金刚` (2007, 2h 23m)、`变形金刚2：卷土重来` (2009, 2h 30m)、`变形金刚3：月黑之时` (2011, 2h 34m)。
  - **指环王系列（1 部）**：`指环王1：护戒使者` (2001, 3h 48m)。
- **iPhone 13 《杀死比尔》（`1080p · H.264 / LPCM 5.1 / TS / 31.61 GB`）实测结论**：
  - **清晰度切换（`Q = P`）**：切前 `playback.qualityMenu` 为 `自动 · 转码`；点选 `playback.qualityOption.8000000`（`720p, 8 Mbps`）后，`t=4.90s / 7.78s` 实屏居中显示带转圈胶囊 **`正在切换到 720p (8 Mbps)...`**（`r6_run/02_killbill/06_quality_after_t4s.png`），**`t=12.28s` 胶囊消失、工具栏徽章更新为 `720p`（`accessibilityValue="720p · 转码"`）且画面连续播放于 `33:14`**（`06_quality_after_t8s.png`）。
  - **断点续播首帧（`FF = PART`）**：点击 `jellyfin.detail.continue` 后 `t=4.63s / 6.78s / 11.34s` 时钟停在 `32:08` 准备，`t=16.08s` 进入连续播放；精确从头起播首帧对照未在本轮完成。
  - **快进/回退 ±15s（`SK = PART`）**：控制栏命中 `前进 15 秒`（`t=3.95s` → `32:49`，`t=7.42s` → `32:51`）与 `后退 15 秒`（`t=3.84s` → `32:46`，`t=6.22s` → `32:49`），时间轴推进准确，HUD 速率在本轮 XML 切片中未抓到数值（需后续补测带 `MB/s` 窗口）。
  - **音轨与字幕菜单（`AT / SUB = PART`）**：通过 `playback.audioMenu`（`dt=6.9s` 含 WDA 查树耗时）正确展示 3 条音轨（`音轨 1 · English - LPCM - 5.1` 已选、`音轨 2 · English - Dolby Digital - 5.1`、`音轨 3 · French - Dolby Digital - 5.1`，`r6_run3/01_audio_menu.png`）；`playback.subtitleMenu`（`dt=6.5s`）正确展示 `轨道` / `样式与微调` 分页、`导入字幕文件`（禁用态并提示「请先关闭片源字幕，再使用本地字幕。」）与 `关闭字幕`（`02_subtitle_menu.png`）。反复切换响应耗时待单次实测。
  - **AirPlay 提示（`V-AP-05 = P`）**：点击 `playback.airplay` 弹出准确不支持文案并可点 `完成` 正常关闭不崩溃（`r6_run3/03_airplay_modal.png`）。
  - **正常退出（`EX = P`）**：点击 `完成` 返回《杀死比尔》详情页，断点由 `00:32:08` 更新为 **`00:37:36 / 01:50:43`**（`r6_run3/04_exit_detail.png`）。
  - **PiP（`PP = U`）**：脚本触发按钮后截图（`r6_run/02_killbill/08_pip_active.png`）仍为全屏视频，未见系统画中画浮窗，不判通过。
  - **长暂停续播 / 多终端并发 / 蜂窝与弱蜂窝 / 物理听音（`AUD`）**：本轮未完成实证，均保持 **`U` / `TOOL`**（蜂窝切换因缺少自动恢复校验路径未执行）。
- **新发现 UI 缺陷及已落地源码修复（待真机签装复核，`r6_run3/04_exit_detail.png`）**：
  - 1) 左上 `< 搜索 Jellyfin` 返回按钮在从横屏全屏播放器返回竖屏详情页后退回**系统蓝色**（暗黄/黑海报上对比度偏低）；
  - 2) 底部白色 Home Indicator 再次横压详情页 `简介` 第二行正文。
  - **已修复源码（编译 `exit 0`）**：[MediaDetailPresentation.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/MediaDetailPresentation.swift#L356-L465) 将底部渐变安全区遮罩由 `24 pt` 增至 `44 pt`（完整覆盖 iPhone 13 的 `34 pt` Home Indicator），并在 `MediaCinemaDetailAppearanceBridge.HelperController` 补充 `viewDidAppear` 及一次主队列延迟重入（校验 `viewIfLoaded?.window != nil`）和 `setNeedsUpdateOfHomeIndicatorAutoHidden()`。`iPhone 13` 模拟器增量编译通过（`exit 0`，磁盘剩余 `9.6 Gi`），待下次签装真机复核退出回详情页实屏。
- **证据目录**：`/tmp/nastart-matrix-20261220/r6_run/`、`/tmp/nastart-matrix-20261220/r6_run2/`、`/tmp/nastart-matrix-20261220/r6_run3/`。

## 7. 第七轮：新包签装双端与退出外观修复实屏复核（2026-12-20 15:25–15:33）

- **构建与签装（`BUILD_RC=0`，`CODESIGN_STRICT_OK`）**：
  - 源码含 `MediaDetailPresentation.swift`（`44 pt` 底部遮罩 + 顶部暗衬 `0.66→0.56→clear` + `viewDidAppear` 重入）与 `VideoAirPlay.swift`（`playback.airplay.done`）。
  - 产物：`Nastart.app/Nastart`（`163M`，SHA-256 **`f7f274522189f53e2bb805495bdc0ee0e8fd83e018b2416210a5dc3eb8a8d71f`**，无独立 `.debug.dylib`）。
  - **iPad (A16)**（`00008120-000865400C920032`）：`devicectl install app` 保数据覆装（`seq: 2112`，路径 `…/227B0F6D-3A9F-4729-9F62-CC8F1094CB23/Nastart.app/`），无参数正常启动 PID **`8637`**，`xml=137827B`。
  - **iPhone 13**（`00008110-001E543122E0401E`）：`ideviceinstaller install` 保数据覆装 `InstallComplete (100%)`，WDA 启动 PID **`60587`**（启动台 `DS918+ 在线`，原生 Jellyfin `资源库已连接`）。
- **《杀死比尔》退出回详情页实屏复核（证据 `/tmp/nastart-matrix-20261220/r7_final_pass/`）**：
  - `01_kb_detail_before.png`（进片前）：状态栏纯白、`< Jellyfin` 纯白、底部无白条压字，断点 `00:37:36 / 01:50:43`。
  - `03_kb_airplay_modal.png`（播放中 `37:42`，`4.2 MB/s`）：采样瞬间右上 `playback.airplay` 图标为禁用暗态，未弹出弹窗（`playback.airplay.done` 真机弹窗校验保持 `U`）。
  - `04_kb_detail_after_exit.png`（点击 `完成` 退出回竖屏详情页，断点更新为 **`00:37:47 / 01:50:43`**）：
    - **已改善通过**：状态栏仍为纯白高对比；底部白条压 `简介` 问题消除（Home Indicator 正常降亮避让，不再压字）。
    - **残留观察（`PART`）**：`< Jellyfin` 由进片前的纯白回落为暖棕/珊瑚色（根 `TabView` 主题 `accent` 色），不再是原系统蓝但仍非纯白——`fullScreenCover` 关闭时 UIKit 导航栏 `tintColor` 晚于单次 `DispatchQueue.main.async` 重写。

## 8. 第八轮：三大指定系列真机全功能实测（《指环王1》《碟中谍3》《变形金刚》，2026-12-20 15:34–15:37）

- **设备与构建**：**iPhone 13**（iOS 16.3.1，家庭 Wi-Fi，WDA `:8168` session `CCB1C5FD-…`，新签名 Debug **`f7f274522189f53e2bb805495bdc0ee0e8fd83e018b2416210a5dc3eb8a8d71f`**）；证据目录：`/tmp/nastart-matrix-20261220/r8_three_series/`。

| 片源（系列） | 从头起播首帧 (`restart`) | ±15s 快进 / 回退 | 清晰度切换 (`Q`) | 实屏 HUD 下载速率 | AirPlay (`V-AP-05` / `playback.airplay.done`) | 字幕位置与实屏观察 |
| --- | --- | --- | --- | --- | --- | --- |
| **《指环王1：护戒使者》**（`4K · HEVC · HDR / 128.8 GB / MKV`） | `t=3.69s` → `00:01 / 3:48:18`（`自动 · 直连`） | `fwd15`: `3.01s` → `00:21`；`back15`: `2.99s` → `00:06`（`ok=True`） | `自动 · 直连 → 1080p (12 Mbps)`：`t=4.18s / 7.60s` 实屏 **`正在切换到 1080p (12 Mbps)...`**，`t=12.54s` 胶囊消失（`04_quality_after_t12s.png` 为切档黑场过渡帧，记 `PART`） | `3.6 MB/s`（`04_quality_after_t3s.png`） | 未弹（`txt=0`） | **新发现 UI 缺陷**：`02_ff_t3s.png` 横屏片头双行 PGSSUB 第二行字幕被底部**白色 Home Indicator 横穿遮挡** |
| **《碟中谍3》**（`1080p · HEVC · HDR / 43.34 GB / MKV`） | `t=3.79s` → `00:00`，`t=7.58s` → `00:03 / 2:05:24`（`自动 · 直连`） | `fwd15`: `3.38s` → `00:25`；`back15`: `2.84s` → `00:10` → `00:11`（`ok=True`） | `自动 · 直连 → 720p (8 Mbps)`：`t=4.11s / 7.68s` 实屏 **`正在切换到 720p (8 Mbps)...`**，`t=12.99s` 胶囊消失（`PART`） | `6.1 MB/s`（`02_ff_t7s.png`）、`5.5 MB/s`（`04_quality_after_t3s.png`） | 未弹（`txt=0`） | 清晰出画；`t=12.99s` 后因脚本提前切出未完成本轮 40s 长暂停 |
| **《变形金刚》(2007)**（`1080p · H.264 / 28.25 GB / TS`） | `t=3.94s` → `00:00`，`t=7.66s` → `00:03 / 2:23:27` | `fwd15`: `3.11s` → `00:25` → `00:27`；`back15`: `2.82s` → `00:13`（`ok=True`） | 本轮未重测（`U`） | `4.1 MB/s`（`05_airplay.png`） | **`P`**（`done_id_count=1`，`closed=True`，`txt=1`；`05_airplay.png` 实证 **`playback.airplay.done` 唯一 ID 真机通过**） | 弹窗文案与关闭均通过 |

- **本轮实证通过亮点**：
  1. **`playback.airplay.done` 唯一无障碍 ID**：在《变形金刚》(2007) 真机实测 `done_id_count=1` 且准确关闭弹窗，解决历史双 `完成` 按钮冲突。
  2. **三大系列清晰度切换胶囊**：《指环王1》（`1080p 12 Mbps`）与《碟中谍3》（`720p 8 Mbps`）均实屏验证弹出居中转圈切换提示胶囊。
  3. **三大系列从头起播 + ±15s**：三部均在 `3.7–3.9s` 到达 `00:00/00:01`、`7.6s` 稳定推进至 `00:03`，`±15s` 精确落点且响应约 `2.8–3.4s`（含 WDA 截图耗时），实屏下载速率 `3.6–6.1 MB/s`。
- **本轮新发现缺陷**：**《指环王1》横屏 PGSSUB 双行字幕底部行被白色 Home Indicator 压字**（`/tmp/nastart-matrix-20261220/r8_three_series/01_lotr1/02_ff_t3s.png`）。建议核查横屏全屏播放器 `persistentSystemOverlays(.hidden)` / `prefersHomeIndicatorAutoHidden` 与字幕底边距安全区。
- **诚实保留 `U` / 未完成项**：
  - 蜂窝网络 / 弱蜂窝网络（无自动 Wi-Fi 恢复验证路径，未擅自切网）；
  - 双终端（iPhone 13 + iPad A16）同窗并发实播采样；
  - 视频长时间暂停恢复播放、反复音轨/字幕切换耗时、PiP 系统浮窗及物理听音（`AUD`）。

## 9. 第九轮：横屏 PGSSUB 字幕 Home Indicator 自动隐藏修复与《指环王1》实屏闭环（2026-12-20 15:41–15:43）

- **构建与双端签装（`BUILD_RC=0`，`CODESIGN_STRICT_OK`）**：
  - 产物：`Nastart.app/Nastart`（SHA-256 **`fbdc5c1761c184f814597d192cf8324240fe901e514e9cec1eb1779dcd20f824`**）。
  - **iPad (A16)**（`00008120-000865400C920032`）：`seq: 2120` 保数据覆装，正常启动。
  - **iPhone 13**（`00008110-001E543122E0401E`）：`InstallComplete (100%)` 保数据覆装。
- **源码改动**：
  - [GreenfieldVideoPlayerView.swift](../../../../ios/Nastart/Nastart/Playback/GreenfieldVideoPlayerView.swift#L3025-L3034)：`GreenfieldPlaybackHostingController` 补充 `childForHomeIndicatorAutoHidden = nil` 与 `viewDidAppear` 调用 `setNeedsUpdateOfHomeIndicatorAutoHidden()`。
  - [MediaDetailPresentation.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/MediaDetailPresentation.swift#L406-L416)：`MediaCinemaDetailAppearanceBridge.HelperController.viewDidAppear` 增加 `0.0s / 0.35s` 延迟重入。
- **《指环王1：护戒使者》真机实屏复核（证据 `/tmp/nastart-matrix-20261220/r9_lotr1_pass/`）**：
  - **横屏 PGSSUB 双行字幕与 Home Indicator（`P`，已闭环）**：`02a_lotr1_playing_t6s.png` 与 `02b_lotr1_playing_t12s.png`（即使缓冲转圈 `1.5 MB/s` 时）底部白色 Home Indicator 均完全自动隐藏，两行字幕（`--==本影片由 CMCT 团队 荣誉出品==--` / `影片压制: 叨叨  字幕校调: 叨叨`）**100% 清晰无遮挡**。
  - **退出回详情页（`03_lotr1_detail_after_exit.png`，断点 `00:00:05 / 03:48:18`）**：状态栏纯白清晰、底部无白条压字；`< 搜索 Jellyfin` 仍为暖棕主题色（根 `TabView` `.tint(AppTheme.accent)` 覆盖，记 `PART`）。
  - **吞吐旁证**：`02b_lotr1_playing_t12s.png` 再次捕获公网 `1.5 MB/s` 缓冲转圈。

## 10. 第十轮：《指环王1》断点续播、反复音轨切换、45 秒长暂停与 iPad A16 实屏就绪（2026-12-20 15:44–15:47）

- **设备与构建**：双端 **`fbdc5c1761c184f814597d192cf8324240fe901e514e9cec1eb1779dcd20f824`**；证据目录：`/tmp/nastart-matrix-20261220/r10_lotr1_concurrent/`。
- **iPhone 13《指环王1：护戒使者》实测结果**：
  - **断点续播首帧（`FF-Resume = P`）**：点击 `jellyfin.detail.continue` 后 **`t=3.95s` 精确恢复至 `00:05 / 3:48:18`**。
  - **反复音轨切换（`AT = P`）**：`playback.audioMenu` 打开 **`2.51s`**（列出 6+ 轨含 `TrueHD + Atmos 7.1`、`DD 5.1`、`中文 DTS-HD MA 6.1` 及 3 条评论轨）；`轨 1 → 轨 2` 切换 **`ok=True` / `3.11s`**（`02_ip_audio_menu.png` 证实勾选切至 `DD 5.1`），`轨 2 → 轨 1` 切回 **`ok=True` / `2.76s`**。
  - **字幕菜单（`SUB = PART`）**：`playback.subtitleMenu` 打开 **`2.63s`**，显示 `关闭字幕` 与 `Chinese (Simplified)&English - 默认 - PGSSUB`（`03_ip_resumed_t6.png`）。
  - **45 秒长时间暂停与恢复续播（`PA = P`）**：暂停态 `c0 = 00:07 / 3:48:18` → **静置 45 秒后 `c1 = 00:07`（零偷跑）** → 点 `播放` 6 秒后 **`c2 = 00:13`（精确推进 6 秒，实屏见 `NEW LINE` 片头）**。
- **iPad (A16) 新包状态（`04_pd_init.png`、`05_conc_pd_t5s.png`）**：iPad 在新包 `fbdc5c17…` 上完全在线，流光启动台（`DS918+ / Jellyfin / Navidrome 在线`）与原生 Jellyfin 首页（`碟中谍6：全面瓦解` / `碟中谍5：神秘国度` / `变形金刚`）正常渲染。因点击时 iPad 处于 `xml=0B` 切换窗，双机同时起播采样留待下一轮直接用 `碟中谍6` 或 `碟中谍5` 执行（记 `U`）。
- **仍待专项窗口**：蜂窝/弱蜂窝网络对比（须确认安全回切 Wi-Fi）、iPhone 13 + iPad 双机同窗并发实播、PiP 系统浮窗及物理听音（`AUD`）。

## 11. 第十一轮：iPad A16《碟中谍5》实播与双机并发采样（2026-12-20 15:51–15:53）

- **设备与构建**：双端 **`fbdc5c1761c184f814597d192cf8324240fe901e514e9cec1eb1779dcd20f824`**；证据目录：`/tmp/nastart-matrix-20261220/r11_concurrent/`、`/tmp/nastart-matrix-20261220/r11_concurrent_live/`。
- **iPhone 13（《指环王1》）**：`15:51:44` 起播，`pair_t6s_iphone13.png` 见中土世界地图 + `4.2 MB/s` 缓冲，`pair_t18s_iphone13.png` 恢复清晰无转圈、无白条。
- **iPad (A16)（《碟中谍5：神秘国度》，`1080p · HEVC · HDR / TrueHD 7.1 / MKV / 55.09 GB`）**：
  - `15:52:41` 点击 `jellyfin.detail.continue`（断点 `00:59:00`）起播；
  - `live_t6s_ipad.png`（`t=6.4s`）：清晰画面 + 双语 PGSSUB（`你会被七万加仑的高压水流击中`），无转圈、无 Home Indicator；
  - `live_t16s_ipad.png`（`t=16.4s`）：画面推进 + 双语 PGSSUB（`如果检测到任何金属物体进入进水口 系统就会自动关闭`），无转圈；
  - `live_t28s_ipad.png`（`t=28.4s`）：画面推进 + 双语 PGSSUB（`两分钟 在最佳情况下`），无转圈。
  - **结论**：iPad A16 单机 `《碟中谍5》` **起播 / 连续画面 / 双语特效字幕显示均通过（`FF/ST/SUB = P`）**。
- **双机并发状态（`PART` / `TOOL`）**：在 `iPad` 起播采样 `t=6/16/28s` 期间，`iPhone 13` 的 WDA session `CCB1C5FD-…` 返回 `404 invalid session id`（会话过期未落图），未采集到同秒 `iPhone 13` 画面，因此不超前标 `P`（须重拉 session 后补同秒双图）。
- **仍待专项窗口**：重拉 `iPhone 13` WDA session 补齐同秒双机并发对照图、蜂窝/弱蜂窝网络对比（含自动恢复 Wi-Fi 核验）、PiP 系统浮窗及物理听音（`AUD`）。

## 12. 第十二轮：双机同秒并发实播闭环（`iPhone 13`《指环王1》 + `iPad A16`《碟中谍5》，2026-12-20 15:56–15:58）

- **设备与构建**：双端 **`fbdc5c1761c184f814597d192cf8324240fe901e514e9cec1eb1779dcd20f824`**（重拉 iPhone 13 WDA session `82607809-7545-4662-871D-67C6B8F8CB64`，沿用 iPad `62605472-…`）；证据目录：`/tmp/nastart-matrix-20261220/r12_both_playing/`。
- **三组同秒并发实屏对照（总片源体积 `183.9 GB` HDR MKV）**：

| 组别 / 时间 | **iPhone 13 · 《指环王1：护戒使者》**（`128.8 GB / 4K HEVC HDR / MKV`） | **iPad A16 · 《碟中谍5：神秘国度》**（`55.09 GB / 1080p HEVC HDR / MKV`） |
| --- | --- | --- |
| Pair 1（`15:57:41`） | 片头渐变出画，无 Home Indicator | 潜水镜镜头清晰出画，**零转圈** |
| Pair 2（`15:57:54`） | 湖畔镜头 + 字幕 `两千五百年来` + **短时 `4.4 MB/s` 缓冲转圈**，无白条 | 涡轮漩涡俯拍清晰推进，**零转圈** |
| Pair 3（`15:58:07`） | 水下魔戒镜头 + 字幕 `让它蛊惑一个新的持有者`，**恢复无转圈、无白条** | 保险库转盘镜头清晰推进（`15:58`），**零转圈** |

- **结论**：**多终端并发播放 `P`（附 4K 公网链路短时缓冲观察）**——iPad A16 连续播放超过 5 分钟（`15:52:41–15:58:07`）全程零转圈、无互相踢线或崩溃；iPhone 13 播放 `128.8 GB` 4K HDR Remux 在 Pair 2 出现一次 `4.4 MB/s` 短时缓冲并在 13 秒内自动恢复清晰推进。
- **仍待人工/现场条件**：蜂窝网络与弱蜂窝网络对比（须现场确认自动恢复 Wi-Fi 核验）、PiP 系统浮窗及物理实声 `AUD`。

## 13. 第十三轮：《指环王1》画中画（PiP）真机闭环与双端收尾（2026-12-20 15:59–16:00）

- **设备与构建**：双端 **`fbdc5c1761c184f814597d192cf8324240fe901e514e9cec1eb1779dcd20f824`**；证据目录：`/tmp/nastart-matrix-20261220/r13_pip_and_cleanup/`。
- **iPhone 13《指环王1：护戒使者》画中画（`PP = P`，画面与字幕实屏通过，声音 `AUD = U`）**：
  - 点击精确无障碍按钮 `画中画`（`ok=True`）后成功弹出**系统悬浮圆角 PiP 小窗**，覆盖于《指环王1》竖屏详情页之上；
  - 连续三帧实屏推进且字幕清晰可见：`01_ip_pip_active.png`（湖泊暗林 + **`人们心中产生无言的恐惧`**）→ `02_ip_pip_restored.png`（林间光束帧推进）→ `03_ip_exit_detail.png`（日落剪影 + **`它即将再度现身`**）。
  - 详情页左上 `< 搜索 Jellyfin` 仍为暖棕主题色（与前轮一致，`PART`）。
- **iPad A16《碟中谍5：神秘国度》长稳旁证**：`04_pd_cleanup.png`（`16:00`）证实该片自 `15:52:41` 起连续播放已超 **7 分钟**，双语特效 PGSSUB（`冷却系统开始运作 / Cooling systems at full power.`）清晰且零转圈。
- **测试收尾**：已结束双端本轮测试进程以停止后台串流空耗 NAS，保留全部用户数据与偏好。
- **仍待人工/现场条件（诚实保留 `U`）**：蜂窝网络与弱蜂窝网络对比（需现场确认自动恢复原 Wi-Fi 核验）、物理听音 `AUD`（含 PiP 声音与 AirPlay 音频投送对照）、iPhone 18 外地蜂窝及 Apple TV 实体遥控。

## 14. 第十四、十五轮：远程盘点非 Jellyfin 媒体库与《指环王1》关闭字幕切换（2026-12-20 16:05–16:08）

- **设备与构建**：**iPhone 13**（`fbdc5c17…`，WDA session `82607809-…`）；证据目录：`/tmp/nastart-matrix-20261220/r14_gaps_and_sources/`、`/tmp/nastart-matrix-20261220/r15_other_sources/`。
- **《指环王1：护戒使者》关闭字幕切换（`SUB-Toggle-Off = P`）**：`playback.subtitleMenu` 打开 `2.66s`，点击 `关闭字幕` **`ok=True`（`2.71s`）**，实屏 `02b_lotr1_sub_off.png`（`06:45`，`2.2 MB/s`）确认橙色勾选已切至 `关闭字幕`。因弹窗未自动收起，重开字幕 `Sub ON` 未命中（记 `PART`）。
- **「存储与媒体」已配置非 Jellyfin 来源盘点（`01_storage_media_top.png`）**：
  - `浏览文件, DS918+`（`dsmFile`）
  - `Audio Station, 兼容转码（MP3 320k） · 音乐库`
  - `我的 FTP`（`2,304` 个视频文件）
  - `我的 SMB`（`2,410` 个视频文件）— **`opened=True`**，`smb_01_home.png` 海报墙（`电影 / 电视剧 / 动漫`，`百变星君 1995` / `玻璃樽 1999`）正常渲染。
  - `media`（`2,292` 个视频文件）— **`opened=True`**，`media_01_home.png` 海报墙正常渲染。
- **安全与收尾**：严格避开 `interesting` / `downloads`；结束后已停止 `com.changliwen.nastart`。`我的 FTP` 首轮点击未命中、`我的 SMB` 单片起播（`r16` 启动加载窗未命中入口）待下轮延长启动等待后继续实播。

## 15. 第十七轮：非 Jellyfin **`我的 SMB`** 真机全链路实播闭环（2026-12-20 16:10–16:11）

- **设备与构建**：**iPhone 13**（`fbdc5c17…`，WDA session `82607809-…`）；证据目录：`/tmp/nastart-matrix-20261220/r17_smb_media_ftp/`。
- **`我的 SMB` · 《百变星君》(1995)（`HEVC · 1080p / AC3 5.1 / MKV / 5.63 GB`）**：
  - **`LIB / FF / ST / SK / EX = P`**（实声 `AUD = U`）：
    - `smb_02_detail.png`：详情页规格徽章与 `< 我的 SMB` 纯白返回按钮清晰。
    - `smb_03_play_t5s.png`（`t=5s`、`03:24 / 1:30:23`、**`4.0 MB/s`**）：清晰起播无转圈。
    - `smb_03_play_t16s.png`（`t=16s`）：冲浪镜头流畅无转圈、**无白色 Home Indicator**。
    - `smb_04_after_fwd15.png`（`03:58 / 1:30:23`、**`6.0 MB/s`**）：`前进 15 秒` 准确跳帧出画（直升机镜头）且零转圈。
    - `exit_ok = True`：正常退出并停止测试进程。
- **未执行项**：本轮重启间隔下 `media` 与 `我的 FTP` 未进入「存储与媒体」，待下轮单独直达补测（均记 `U`）。

## 16. 第十八轮：非 Jellyfin **`media`** 与 **`我的 FTP`** 真机全链路实播闭环（2026-12-20 16:14–16:15）

- **设备与构建**：**iPhone 13**（`fbdc5c17…`，WDA session `82607809-…`）；证据目录：`/tmp/nastart-matrix-20261220/r18_media_and_ftp/`。
- **同片对照样本**：《玻璃樽 (未删减版)》(1999)（`HEVC · 1080p / AC3 5.1 / MKV / 6.26 GB`）。

| 来源 | `LIB` | `FF` | `SK`（`前进 15 秒`） | `EX` | 实屏速率与观察 |
| --- | --- | --- | --- | --- | --- |
| **`media`**（`2,292` 视频） | **`P`** | **`P`**（`t=6s` 清晰出画 `splendid film`） | **`P`**（`00:35 / 1:59:51`，麦穗镜头） | **`P`** | **`4.0 MB/s`** 短时定位转圈，Home Indicator 自动降亮 |
| **`我的 FTP`**（`2,304` 视频） | **`P`** | **`PART`**（`t=6s` 黑场片头过渡） | **`P`**（`00:36 / 1:59:51`，麦穗镜头） | **`P`** | **`5.8 MB/s`** 短时定位转圈，Home Indicator 自动降亮 |

- **收尾**：已停止 `com.changliwen.nastart` 串流进程，保留全部用户数据。实声 `AUD` 仍记 `U`。

## 17. 第十九轮：**iPhone 13 真实蜂窝网络（`4G` / 用户报告弱蜂窝）大文件实测与 Wi-Fi 恢复核验**（2026-12-20 16:24–16:28）

- **网络与信号**：用户明确授权切换蜂窝。测试前原生 Wi-Fi 为 **`CU_2Cmr`**；通过「设置 → 无线局域网」开关关闭 Wi-Fi（未关蜂窝数据、未改 VPN）。`01_cellular_active.png` 证实处于真实 **`4G`**（**3/4 格**；RSRP/RSRQ/SINR 未测填未知）。单列为**“用户报告弱蜂窝”**场景。
- **设备与构建**：**iPhone 13**（`fbdc5c17…`，WDA session `82607809-…`）；证据目录：`/tmp/nastart-matrix-20261220/r19_cellular_v2/`。

| 片源（总库 `200.4 GB`） | 实际路线徽章 | 首帧与连续播放采样 | `前进 15 秒` (`SK`) | 实屏观察 |
| --- | --- | --- | --- | --- |
| **《指环王1：护戒使者》**（`128.8 GB / 4K HEVC HDR / MKV`） | **`自动 · 转码`**（右上显 `蜂窝`） | `t=6.51s` 缓冲（`06:45`，`— KB/s`）→ **`t=15.45s` 日落镜头清晰出画，零转圈** | `fwd15` 已触发（`03_after_fwd15` 未读到时钟） | **亮点**：蜂窝下 4K remux 自动从 Wi-Fi `直连` 切入 `转码`，无白条遮挡 |
| **《碟中谍3》**（`43.34 GB / 1080p HEVC HDR / MKV`） | **`自动 · 直连`** | `t=7.16s` 处 `00:33` → **`t=16.05s` 清晰出画，零转圈** | `fwd15` 已触发 | 无转圈、无白条遮挡 |
| **《变形金刚》(2007)**（`28.25 GB / 1080p H.264 / TS`） | 自动 | `t=6.50s` 处 `00:33` → **`t=15.74s` DreamWorks 蓝云清晰出画，零转圈** | **`P`**（`00:33 → 01:03`） | 无转圈、无白条遮挡 |

- **蜂窝收尾与原 Wi-Fi 恢复核验（严格遵守 `AGENTS.md`）**：
  - 最外层 `finally` 已立即 `terminate` `com.changliwen.nastart` 停止后台蜂窝流量；
  - 自动重新打开「设置 → 无线局域网」开关（`ok=True, val=True`）；
  - **`99b_wifi_icon_confirm.png`（`16:28`）双确认**：原生列表 **`CU_2Cmr` 已重新打勾连接**，且右上角状态栏已恢复显示 **Wi-Fi 图标**。
- **未测/待补**：物理实声 `AUD`、蜂窝下 `我的 SMB` / `media` / `我的 FTP` 外网可达性及 `iPhone 18` 外地蜂窝原场景仍记 `U`。

## 18. 第二十轮：**iPhone 13 真实 `4G` 弱蜂窝全功能矩阵闭环**（2026-12-20 16:30–16:34）

- **网络与收尾核验**：`4G` 蜂窝（**3/4 格**，无 VPN，单列“用户报告弱蜂窝”，RSRP/RSRQ/SINR 未知）。最外层 `finally` 已立即 `terminate` `com.changliwen.nastart` 停止蜂窝流量、自动开启 Wi-Fi；**`99_wifi_restored_final.png`（`16:34`）双确认**：原生列表 **`CU_2Cmr` 已重新打勾连接**，状态栏右上角已恢复 **Wi-Fi 图标**。
- **设备与构建**：**iPhone 13**（`fbdc5c17…`，WDA session `82607809-…`）；证据目录：`/tmp/nastart-matrix-20261220/r20_cellular_full_matrix/`。

| 功能项（真实 `4G` 弱蜂窝） | 片源 | 结论 | 实测指标与依据 |
| --- | --- | --- | --- |
| **从头起播 (`restart`)** | 《指环王1》（`128.8 GB` 4K MKV） | **`P`** | 自动切入 **`自动 · 转码`**，`00:00 / 3:48:18` |
| **±15s 快进 / 回退 (`SK`)** | 《指环王1》 | **`P`** | `fwd15`: **`ok=True` / `6.14s` → `00:26`**；`back15`: **`ok=True` / `5.30s` → `00:19`** |
| **清晰度切换 (`Q`)** | 《指环王1》 | **`P`** | `自动 · 转码 → 720p (8 Mbps)`：`t=4s` 居中 **`正在切换到 720p (8 Mbps)...`**（`lotr1_03_q_t4s.png`）→ **`t=12s` 徽章更新为 `720p · 转码`（`00:39`）** |
| **音轨切换 (`AT`)** | 《指环王1》 | **`P`** | `轨 1 → 轨 2` **`ok=True` / `3.07s`** |
| **关闭字幕 (`SUB`)** | 《指环王1》 | **`P`** | `关闭字幕` **`ok=True` / `3.52s`** |
| **45 秒长暂停续播 (`PA`)** | 《指环王1》 | **`P`** | `c0=00:54` → **45s 后 `c1=00:54`（零偷跑）** → 恢复 6s 后 **`c2=01:02`** |
| **蜂窝画中画 (`PP`)** | 《指环王1》 | **`P`（画面）** | `lotr1_07_pip_t3s.png`（熔火锻造）→ `lotr1_07_pip_t8s.png`（精灵女王持戒）**4G 3/4 格下悬浮窗连续推进**（注：本轮前一步已关字幕，声音 `AUD = U`） |
| **AirPlay 投屏提示 (`V-AP-05`)** | 《变形金刚》(2007，TS) | **`P`** | `tf1_02_airplay.png`（`蜂窝`，`1.7 MB/s`），**`done_id_count=1`、`closed=True`** |

- **仍需现场/物理条件项（诚实保留 `U`）**：物理实声 `AUD`（含蜂窝 PiP 声音与 AirPlay 音频 A/B 实听）、双蜂窝终端并发、`iPhone 18` 外地蜂窝原场景、Apple TV 实体遥控、iPad 真分屏与 VoiceOver、DSM 写入授权目录及 StoreKit Sandbox。

## 19. 第二十一轮：跨端补测（`iPhone 13` `dsmFile` / `Audio Station` + `iPad A16` `我的 SMB` 实播，2026-12-20 16:43–16:45）

- **设备与构建**：双端 **`fbdc5c1761c184f814597d192cf8324240fe901e514e9cec1eb1779dcd20f824`**；证据目录：`/tmp/nastart-matrix-20261220/r21_dsm_audio_ipad/`。
- **iPhone 13 · `浏览文件 DS918+`（`dsmFile`）**：`01_ip_dsm_root.png` **正常打开（`LIB = P`）**，列出根目录 `Backup / docker / douyinlive / drive / home / homes / hyperbackup / music / photo / rescue / video`（严格避开 `interesting` / `downloads`）。
- **iPhone 13 · `Audio Station`**：`02_ip_audio_station_home.png` **正常打开（UI = `P`，实声 `AUD = U`）**，显示 `专辑 29`、`歌曲 200+`、`歌手 10`、`歌单 10`、`我喜欢 0 首 · 本机`、`最近播放 3 首`、`文件夹 按目录直读 3`、`真实专辑`（`哎呦，不错哦` / `八度空间`）。
- **iPad (A16) · `我的 SMB`《百变星君》(1995)**：**`LIB / FF / ST = P`**（实声 `AUD = U`）：
  - `03b_pd_smb_home.png`：iPad 侧栏 + 海报墙正常渲染；
  - `03d_pd_smb_play_t6s.png`（`t=6s`）：清晰出画 `永盛娛樂 電影新感覺`，**零转圈、无 Home Indicator**；
  - `03e_pd_smb_play_t16s.png`（`t=16s`）：清晰推进至闹钟床头镜头，**零转圈**。
- **收尾**：双端后台测试进程已停止，保留全部数据与偏好。

## 20. 第二十二轮：`iPad A16` **`我的 FTP`** 实播通过与 `Audio Station`「最近播放」UI 核验（2026-12-20 16:50–16:52）

- **设备与构建**：双端 **`fbdc5c1761c184f814597d192cf8324240fe901e514e9cec1eb1779dcd20f824`**；证据目录：`/tmp/nastart-matrix-20261220/r22_audio_and_ipad_libs/`。
- **iPad (A16) · `我的 FTP`《玻璃樽》(1999)（`6.26 GB / HEVC 1080p / MKV`）**：**`LIB / ST = P`、`FF = PART`（`t=6s` 黑场过渡 → `t=16s` 金色麦浪清晰出画零转圈无白条）**（实声 `AUD = U`）。
- **iPhone 13 · `Audio Station`「最近播放」**：`02_ip_as_play_t4s.png` 正常展示提示文案、`全部从头播放（3 首）` 与曲目（`半岛铁盒` / `暗号` / `爱的飞行日记`）；本轮 `tap_node` 未触发起播（记 `UI = P`，起播时钟待用 `element/click` 复测）。
- **iPad A16 · `media`**：本轮未进入（`U`）。双端后台进程已停止。

## 21. 第二十三轮：`iPhone 13` `Audio Station` 起播时钟与暂停真机闭环（2026-12-20 16:55–16:56）

- **设备与构建**：**iPhone 13**（`fbdc5c17…`，WDA session `82607809-…`）；证据目录：`/tmp/nastart-matrix-20261220/r23_audio_clock_ipad_media/`。
- **`Audio Station` · 《半岛铁盒》（`周杰伦 · 八度空间`）**：
  - 通过 `element/click` 点击「全部从头播放」（`play_clicked = True`）成功进入播放器页并加载高清封面；
  - `01_ip_as_t5s.png`（`t=5s`）：**`00:04 / 05:17`**，暂停按钮态；
  - `t=12s`：**`00:12 / 05:17`**（精确推进 `+8s`）；
  - `03_ip_as_paused.png`：点击 `暂停`（`pause_clicked = True`）后 2s 仍停在 **`00:12 / 05:17`**，按钮切回播放态（零偷跑）。
  - **结论**：`Audio Station` **UI / 封面 / 起播时钟 / 暂停保进度 = `P`**（物理实声 `AUD = U`）。
- **收尾**：双端后台测试进程已停止；`iPad A16` `media` 未进入（`U`）。

## 22. 第二十四轮：`iPhone 13` `Audio Station` 歌词、切歌与正在播放队列真机闭环（2026-12-20 16:59–17:00）

- **设备与构建**：**iPhone 13**（`fbdc5c1761c184f814597d192cf8324240fe901e514e9cec1eb1779dcd20f824`，WDA session `82607809-…`）；证据目录：`/tmp/nastart-matrix-20261220/r24_as_queue_and_ipad_media/`。
- **`Audio Station` 播放控制与队列（`lyrics / next / queue = P`，物理实声 `AUD = U`）**：
  - `01_ip_as_lyrics.png`：《半岛铁盒》（`00:05 / 05:17`）实时歌词清晰呈现；
  - `02_ip_as_next.png`：点击下一首成功切换至 **`《暗号》`**（`00:02 / 04:28`），歌词同步更新；
  - `03_ip_as_queue.png`：「正在播放列表」面板正常弹出，顶部显示 **`编辑 / 清空`**，当前曲目 **`暗号 04:28`** 带橙色喇叭高亮，`半岛铁盒 05:17`、`爱的飞行日记 04:12` 时长右对齐清晰。
- **iPad (A16) · `media`**：本轮未进入（`opened=false`，仍记 `U`）。
- **收尾**：双端后台测试进程已停止，保留全部数据与偏好。

## 23. 第二十五轮：`iPad A16` **`我的 WebDAV`** 实播通过与 `iPhone 13`《变形金刚》横屏复核（2026-12-20 17:04–17:08）

- **设备与构建**：双端 **`fbdc5c1761c184f814597d192cf8324240fe901e514e9cec1eb1779dcd20f824`**；证据目录：`/tmp/nastart-matrix-20261220/r25b_ipad_media_tf1_q/`、`/tmp/nastart-matrix-20261220/r25c_ipad_webdav_tf1_q/`。
- **入口核实**：`iPad A16`「存储与媒体」（`pd_media_00_storage.png`）实际配置为 **`我的 WebDAV`（`2,304` 视频）**、`我的 SMB`（`2,304` 视频）、`我的 FTP`（`2,304` 视频），无 `media` 入口。
- **iPad (A16) · `我的 WebDAV`《玻璃樽 (未删减版)》(1999)（`6.26 GB / HEVC 1080p / MKV`）**：**`LIB / ST = P`、`FF = PART`**（物理实声 `AUD = U`）：
  - `pd_webdav_01_home.png`：侧栏 + 海报墙（`电影 / 电视剧 / 动漫`，`百变星君` / `玻璃樽` / `大话西游` / `赌侠` / `功夫`）清晰正常；
  - `pd_webdav_03_t6s.png`（`t=6s`）：片头黑场过渡；
  - `pd_webdav_04_t16s.png`（`t=16s`）：金色麦浪镜头清晰出画，**零转圈、无 Home Indicator**。
- **iPhone 13 · `变形金刚 (2007)`**：`ip_tf1_02_before_q.png` 横屏起播清晰、字幕 **`可是 如同所有强大的力量`** 无遮挡、无 Home Indicator；本轮 HUD 已自动收起未唤醒 `playback.qualityMenu`（`badge_before=null`），《变形金刚》清晰度切换仍保留 `U`。
- **收尾**：双端后台测试进程已停止，保留全部数据与偏好。
