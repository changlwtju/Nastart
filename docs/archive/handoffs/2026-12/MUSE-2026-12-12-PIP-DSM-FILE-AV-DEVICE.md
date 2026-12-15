# iPhone 13 蜂窝 DSM 设备文件 AVPlayer 画中画真机回执

2026-12-12，北京时间。仅操作 iPhone 13（iPhone14,5，iOS 16.3.1，USB）。HEAD `9f6f095ceeb536ad1a2071d2000c45e148f57093`，本次对构建快照逐项比对已跟踪非文档差异及未跟踪非文档内容，均一致；全树哈希变化含交接文档更新。严格深验签及签名产物 SHA-256 清单通过，并核对 iPhone 13 当前安装路径 UUID `D7F140A7-4853-4A80-8059-B02CE3BBBA47` 与上一轮覆装回执相同，未重新安装。沿用 arm64 Debug，签名描述文件有效至 12-14 10:29:16。

- 签名 ZIP SHA-256：`cfc44179db54eb17095ff0e28d36fdca2582cbde30c9eb8830a9d4f821a20620`
- 主程序 SHA-256：`b01c18eac6a1f50b77a999d7682fb7bc87969c8ad5ca23850e90626c1823e712`

## 路线与实屏

设备 → 文件 → 已有 DSM 影视来源 → 同一目录下《指环王1：护戒使者》加长版 MKV（文件列表约 120 GB，文件名与既有 S19 同版回执一致）→ 普通「继续观看」。无启动参数、无注入限速。19:18:05 关闭 Wi-Fi，状态栏 4G，媒体请求实际标注 `cellular=yes`。准备 trace `B378BB68` 匹配成功；播放 trace `F280DE0C` 同时见 `preview_stream_started transport=verifiedJellyfinHLS`、`route_selected localHLS/localRemux`、AVPlayer 运行诊断、文件续播保存边界 `sourceKind=dsmFile`；plan `10592AC1`、route `C6486147`。匹配 10 Mbps，起点 114.932 秒，19:18:15.773 AVPlayerLayer readyForDisplay，19:18:17.840 内部首帧信号类型为 playbackClock；19:18:25 实屏已见片中画面，后续实屏变化。内部信号并非实屏首帧计时。

## 系统小窗

同一 trace `F280DE0C`：
- 第 1 代：161.362 秒进入系统小窗。系统暂停后状态为 paused / rate 0，时钟 187.373 秒，实屏暂停。一次恢复回原文件全屏成功，恢复与退出小窗均为 187.373 秒且 `wantsPlayback=false`。
- 第 2 代：187.373 秒暂停态进入。系统继续后小窗出画推进；播放态回原文件全屏 197.445 秒，退出小窗 198.078 秒且 `wantsPlayback=true`，两张实屏显示继续推进。
- 第 3 代：210.582 秒在播进入。系统 × 独立关闭，`restoring=false`、223.4861 秒，回原文件详情。点同一原文件的「继续观看」后新 trace `BA2E60F6` 回读目标 223.4861 秒，实际仍走 AVPlayer/localHLS（本次协商 2 Mbps），19:21:00 实屏出画。

## 收尾与范围

已停止本轮播放器，再恢复测试前同一 Wi-Fi。首次自动恢复遇 WDA 400，重建仅绑定系统设置的会话补做连接检查。19:21:31 看到原网络蓝色勾与状态栏 Wi-Fi 图标。无参数普通启动 Nastart 并停止本轮 Runner/USB 转发。未修改源文件、账号、端点、签名或证书策略，未操作其它设备。实体 Home 手势、HDR／Dolby、字幕专项、物理实声、PX-17 保持独立。PX-14 及既有通过项沿用。
