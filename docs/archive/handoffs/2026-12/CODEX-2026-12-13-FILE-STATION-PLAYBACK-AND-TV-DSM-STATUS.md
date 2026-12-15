# File Station 海报墙播放、电视 DSM 状态与双端更新

接续 [T09／T10 规划](../../../project/MASTER-OPTIMIZATION-WORK-PLAN-2026-12-02.md) 和 [电视 DSM 超时排查](MUSE-2026-12-13-TV-DSM-TIMEOUT-TRIAGE.md)。源码为 `9f6f095ceeb5` 加完整工作树。

## File Station 海报墙与移动端标题

- 「启动台 → 存储与媒体 → File Station 媒体库」的电影详情和分组成员使用现有播放按钮。只为匹配当前 NAS 地址和账号的库准备源文件，复用剧集／电影文件的版本化书签以及 iOS Greenfield 和 Apple TV 现有播放器。接入库中识别的普通视频文件，ISO 保留原入口提示。
- 播放准备重新读取索引与 DSM 的真实路径、大小和修改时间，以两字节范围请求确认分段能力。有限窗口传输前后复核文件信息与当前会话，严核 `206`、总长、窗口和完整字节。片源、会话或返回范围变化时停止读取。凭据仅保留在原 DSM 会话与内存请求中，播放器收到本机回环地址。沿用已有 DSM 信任设置及同一原点，不改默认选路。 [Synology File Station API 指南](https://global.download.synology.com/download/Document/Software/DeveloperGuide/Package/FileStation/All/enu/Synology_File_Station_API_Guide.pdf)
- iOS 四个 Tab 根页的行内导航标题统一为常规字重，保留系统导航标题、标题辅助功能语义和原工具栏操作。

## 电视 DSM 状态

- 当前全刷批次的系统信息超时、共享目录成功时显示「NAS 可达，系统信息读取超时」。文件入口可继续使用。共享目录失败而系统信息成功时单独显示共享目录问题。
- 核心双失败显示「未能确认 NAS 可达」，DSM 确认会话过期显示重新连接提示，单独的资源／存储可选项失败仍有自己的诊断。已有资源与目录缓存继续显示来源和旧值，无法作为本批成功的证据。全刷重新等待核心证据，R／D 批次只更新各自的阶段。核心系统信息失败后，未发出的资源／存储阶段标为跳过。
- `session_restore [local]` 只记录载入本地会话凭据。鉴权／可用性依据当前发送到 DSM 的请求结果。超时、重试、端点和证书规则沿用。电视此前错误页面的实际阶段仍待现场采集。

## 定向验证与安装包

- 共享包 39 项通过，含 File Station 回环 HTTP 字节探测与远处 seek、实际版本变化与已撤销会话、越根、失效索引、重定向及拒绝忽略 Range 或错误总长，以及现有 WebDAV 读取和凭据相关回归。范围测试核的是精确字节交付，实际音画待验。
- 空白 tvOS 27.2 模拟器 `TVDSMClientTests` 22 项通过，含目录成功解除系统超时误报、两项失败、会话过期、可选项单独失败，以及旧批次不能使当前状态转在线。最终 tvOS 状态文案后通用 Debug 重新编译通过。iOS 通用 Debug 编译通过。
- iOS 与 tvOS 候选使用原有有效 Debug 描述文件，已深度严格验签并核归档中的 Mach-O。tvOS 嵌入库检查通过。签装及测试私有证据位于 `~/Library/Logs/nastart-file-station-projection.X630Dm/`。

| 产物 | SHA-256 |
| --- | --- |
| iOS 签名 Debug 主程序 | `46f896b729203c87f438895b968ac9e16ab0db77e4a8a2c4da4c361b9a9ba382` |
| iOS 签名 ZIP | `f97315774dc7f007aa49b2584c21ffe6ab3da06e5610df11157902824bfbb802` |
| tvOS 签名 Debug 主程序 | `b6b584ffe90f79c6776b2d90ce408065c1e192adbcce8aeee9e60b953406ca6b` |
| tvOS 签名 Debug dylib | `5c6a9eb441e3d60b5e24c51debbeaf156a5d203df33ad046af92cd45dcb9d7a5` |
| tvOS 签名 ZIP | `d941f8ee4be888cb365ac763f86a5430bb5296b1be4e8d397fc551d60d0eb218` |

## 真机现场与 Muse 接续

- **iPhone 18 Pro Max**，iPhone19,7／iOS 27.0，既有 USB 配对。签名 Debug `46f896b7…` 保数据覆盖，CoreDevice 确认安装成功，现装路径标识 `2A34E815… → 2693F176…`。覆盖后 42 个偏好键整文件一致。无参数启动确认，未激活前台。启动后两条登录成功并发布连接，Nastart／FileStation 实际登录目标与上次已核域名和显式端口匹配。后续变化为诊断环与两项 StoreKit 检查时间。标题未在前台逐页取图。
- **Apple TV 4K 三代**，AppleTV14,1／tvOS 27.2，原配对记录可见。读取现装身份仍报 CoreDevice `4016`，尚未发安装。已备好当前 Debug 签名包，现有描述文件截至北京时间 2026-12-14 10:06:33。恢复后先核现装身份、工作树与当前包哈希及描述文件有效期，再按需保数据覆盖和普通启动。TV Release CloudKit 门槛照旧。
- Apple TV 先保留原错误页，有条件时在同窗采一次现有刷新。记录 F／R／D、脱敏错误码、旧值来源、`system_info`／`directory_shares` 的连接、首字节、总耗时及文件入口实屏。当前 NAS 状态照实采集。用离线结果继续覆盖现场未自然出现的分支。
- 从含授权视频的既有 File Station 库，以 iPhone 13／iPad A16 和恢复连接的 Apple TV 分别验证海报墙详情或成员入口出画、seek、退出再进续播、从头播放及原库回退。电视用实体遥控。异常回传签名包哈希、设备系统、来源和格式、脱敏 trace、文件版本校验／Range 阶段及首帧或失败实屏。iOS 换 Tab 对照四个根标题，补 iOS 16、当前系统与辅助字号实屏。已更新的 iPhone 18 不重复覆装同包。
- Emby 长剧仍等独立授权片源，已过项沿用。其余真机窗口照各自交接。设备数据、端点、原配对、证书和 NAS 边界照旧。
