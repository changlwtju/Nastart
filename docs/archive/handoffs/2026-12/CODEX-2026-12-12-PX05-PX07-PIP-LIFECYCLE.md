# PX-05～07 移动画中画往返

基于 `/Users/lagransun/workspace/Nastart` 当前完整工作树继续，基底 `9f6f095ceeb5`。已验 PX-14 及待现场 PX-17 沿用原回执。 [里程碑](MUSE-2026-12-12-PLAYBACK-NEXT-MILESTONE.md) · [PX-14 与 PX-17 回执](MUSE-2026-12-12-PX14-KS-EOF-REPLAY-DEVICE.md)

## 变更与支持范围

- Greenfield 的 AVPlayer 与 KSPlayer 共用一个系统画中画生命周期。回调按实际系统控制器、完整渲染计划、会话校验。收到恢复请求后，先等原窗口的全屏呈现结果，再释放小窗持有的渲染器。退役控制器与旧恢复请求的回调不会结束当前会话，同一会话只完成一次关闭或恢复。
- 设备文件夹队列在小窗里保留原宿主与播放项。全屏收起与恢复串行，恢复使用原窗口的可见呈现层级，校验实际挂载后才向系统确认成功。回全屏沿用原引擎、位置和收起前的方向设置。关闭时用当前活动媒体和实际时钟保存进度并清理渲染器，延后换集仍使用原队列规则。
- KSPlayer 小窗系统暂停或继续后，将原生结果同步给播放层。AVPlayer 在拥有该小窗的播放计划中同步明确的系统速率变化。缓冲、后台或中断本身不重写播放意图。播放器回全屏无需切换来源、定位或再次发播放／暂停指令。
- 点击应用内画中画按钮后，系统小窗成立时返回 Nastart 原页面。系统主屏幕由用户使用 Home 手势进入，自动进入小窗也由 iOS 和系统设置决定。 [Apple 自动画中画 API](https://developer.apple.com/documentation/avkit/avpictureinpicturecontroller/canstartpictureinpictureautomaticallyfrominline)
- PX-07 沿用既有字幕合成及兼容条件。本轮真机优先取普通 SDR 往返证据，HDR／Dolby 动态输出、活动 PGS、真实外置字幕和要求的音画另按原矩阵取证。 [生命周期实现](../../../../ios/Nastart/Nastart/Playback/GreenfieldVideoPlayerView.swift)

## 本地验证

- iPad A16 模拟器 iOS 26.5，10 项定向回归通过。覆盖恢复回调与系统停止交错、恢复失败、系统关闭、旧控制器回调、KS 播放意图同步且不重复下发指令、AV Surface 重连、KS 拆卸与同片重挂、字幕保留及源切换候选失效。
- 本地系统控制器回调测试与模型测试覆盖生命周期。系统主屏幕、小窗实际画面、系统控件、物理实声和旋转由 Muse 真机验收。
- Xcode 27.2（27B52）通用 iOS 无签名 Release 编译通过。主程序生成于 2026-12-12 18:36:21 北京时间，SHA-256 `d309a0404e91dca7ef7e3243129fa7597db25cfcd05d2cc61dcf4c0809dd773c`。构建与结果包保存在仓库外。

## Muse 真机复验

1. 基于同一完整工作树构建并验签 Debug。核对目标设备与入装包后保数据覆装 iPhone 13／iPad A16，普通启动。分别选 Jellyfin KSPlayer 原画和设备文件 AVPlayer 支持素材，非零位置进入系统小窗。记录入口、trace、当前渲染计划、实际路线、系统小窗实屏与时钟。实际路由和画面分别取证。
2. 在系统小窗上执行暂停、保持、继续；再暂停并恢复全屏，核原片、实际引擎时钟、持续暂停和此前方向选中值。另一轮连续播放中恢复并核继续推进。用系统关闭按钮另取停止、返回原页面和退出后回读位置。设备文件夹队列需确认原项恢复，重复恢复或关闭仅记一次有效结果。另用 Home 手势记录系统主屏幕的小窗体验。
3. 失败回传最小事件链 `pip_will_start`、`pip_started`、`pip_restore_requested`、`pip_restore_completed`、`pip_stopped` 及实际暂停/恢复、时钟与前后实屏。标明是否使用系统控件，真机锁屏、旋转与后台输出按现场能力各自记录。沿用 PX-11、PX-12 双请求、PX-13 Jellyfin、PX-14 片末及双脉冲已有通过项。PX-17 保留合格 MP4 两入口、准备取消或失败、同一接收器音画和暂停断开回本机窗口。
