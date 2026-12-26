# 2026-12-20 冷启 4 点打点包编译安装与真机采样结果（iPhone 13 / Wi-Fi）

## 构建与安装身份

| 项目 | 值 |
| --- | --- |
| 工具链 | Xcode 26.6 (`DEVELOPER_DIR=/Applications/Xcode-26.6.app/Contents/Developer`) |
| 构建配置 | `Debug` / `generic/platform=iOS`（正常签名，未加 `CODE_SIGNING_ALLOWED=NO`） |
| 签名校验 | `CODESIGN_STRICT_OK` |
| 二进制 SHA-256 | `5a156bcbe7c64b4bfc3b983103771a2d4d26bc3409c18b65fd754943dff40fe6` |
| 二进制大小 / 时间 | `171,782,496` bytes / `2026-12-20 22:08` |
| iPhone 13 (`00008110-001E543122E0401E`, iOS 16.3.1) | 保留数据覆盖安装成功（`ideviceinstaller upgrade` 100%） |
| iPad (A16) (`00008120-000865400C920032`, iPadOS 27.2.1) | 保留数据覆盖安装成功（`devicectl`, `databaseSequenceNumber: 2144`） |
| 测试网络 | Wi-Fi（私有 IP 内网直连）；未切蜂窝 |
| 禁区核对 | 未使用 `video/downloads/interesting`；未改动任何播放源码 |

## 采样汇总（均已脱敏）

原始 syslog 保存在仓库外私有证据目录：`~/Library/Application Support/Nastart/DebugEvidence/2026-12-20-coldstart-4pt/`。

| 样本 | `traceID` | 容器 / 码率 | `entrySource` / 起点 | `route` / 代理 | `t1 - t0` | `t2` 类型 / 状态 / `t2 - t1` | 引擎 / `t3 - t2` | **`t3 - t0`** |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 指环王1（首段直连） | `C69DE973` | `mkv` / `75.22 Mbps` | `jellyfin.detail.restart` / `0.000s` | `direct` / `viaLocalProxy=yes` | `280 ms` | `direct_range_206` / `206` / `588 ms` | `KSPlayer` / `1232 ms` | **`2100 ms`** (`pos=0.308s`) |
| 指环王1（触发自动降档） | `CB2A662C` | `mkv` / `75.22 Mbps` | `bitrateFallback` / `4.084s` (`isResume=yes`) | `transcode` / `viaLocalProxy=yes` | `663 ms` (`playbackInfoMs=639`) | `hls_master` `200` `828 ms`<br>`hls_playlist` `200` `1252 ms`<br>**`hls_segment` `200` `14342 ms`** | 采样窗口内未达 `t3`（+23.4s 前） | 未出画 |
| 百变星君 | `10680962` | `mkv` / `8.31 Mbps` | `jellyfin.detail.play` / `0.000s` | `direct` / `viaLocalProxy=yes` | `288 ms` | `direct_range_206` / `206` / `716 ms` | `KSPlayer` / `712 ms` | **`1716 ms`** (`pos=0.073s`) |
| 变形金刚（BD ISO） | `16F2A721` | `ts` (实为 `iso`/`m2ts`) / `26.25 Mbps` | `jellyfin.detail.restart` / `0.000s` | `direct` / `viaLocalProxy=yes` (`proxyKind=iso`) | `1548 ms` | **未上报 (`none`)** | `KSPlayer` / `-` | **`3213 ms`** (`pos=0.051s`) |

## 关键发现

1. **4 点打点已在真机 `idevicesyslog` 完整落盘**：`DiagnosticLogStore` 在 `DEBUG` 构建下使用 `Logger` `privacy: .public` 输出，`t0/t1/t2/t3` 字段均已脱敏。
2. **指环王1（`C69DE973` → `CB2A662C`）直接证实「激进自动降档 + 转码首分片长等待」**：
   - 首段 `direct` 仅 **`2.10s`** 出画（`t1=280ms`, `t2=588ms`, `t3=1232ms`）。
   - 仅播放到 `4.084s`（`stallCount=0`, `stallActive=no`, `bufferedAheadSeconds=0.708`），因 `bodyWindow` 测得 `deliveryCapacity=37.24 Mbps` 略低于 `runtimeDemand=39.58 Mbps`（`reason=deliveryBelowSourceBitrate`），触发 `automatic_downshift_requested` → `bitrateFallback`。
   - 切入 `transcode` 后，`hls_master` 与 `hls_playlist` 在 `1.25s` 内返回，但**首个 `hls_segment` 阻塞了 `14,342 ms`**，导致 23.4s 窗口内仍未触发 `t3_first_frame`。
3. **蓝光 ISO 路径（`16F2A721`）的两个打点特征**：
   - `t1MinusT0Ms=1548 ms` 主要来自 `iso_prepared`（`indexElapsedMs=1115`, `preparationElapsedMs=1120`）。
   - `proxyKind=iso` 路径未触发 `recordFirstByte`，导致 `t2ReferenceKind=none`。后续如需覆盖 ISO 样本，需在该代理响应路径补挂 `t2_first_byte`。

## 后续清理

- 采样结束后已通过 WDA 正常终止 `com.changliwen.nastart`。
- 未修改任何源码；未执行 git commit/reset/clean/revert。
