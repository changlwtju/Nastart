# Apple TV Emby 收藏与观看状态

接续 [iOS Emby 收藏与观看状态](CODEX-2026-12-12-EMBY-FAVORITES-AND-WATCH-STATE.md) 与 [电视功能对照计划](../../../project/APPLE-TV-FUNCTION-PARITY.md)。

- Emby 首页有「收藏」入口，目录由当前授权账号通过服务器过滤并分页读取。取消收藏后按账号重读收藏列表。从收藏列表单独开播，普通剧集目录沿用原有同级队列。
- 电影与单集详情可收藏、取消收藏、标为已看及未看，剧集目录支持收藏与取消。操作复用共享 Emby 客户端，服务端确认后才更新界面，失败显示提示。账号切换使旧请求结果失效。
- 观看状态确认后会更新「继续观看」。过期本地断点按服务器确认的位置重写，同一条目的音轨、字幕及关闭偏好继续保存。暂时读不到续播列表时保留同一账号的已知列表。

## 离线验证

- tvOS 27.2 模拟器定向四项通过，覆盖收藏第二页请求、成功和拒绝写入、两种观看状态、续播与轨道偏好、同服务器双账号晚响应隔离及端点隔离。
- 共享 EmbyClientTests 十一项通过，tvOS 空白环境普通启动的登录控件焦点冒烟通过。结果在 `~/Library/Logs/nastart-tv-emby-actions.AT356P/`。
- 基于完整工作树 `9f6f095c` 及未提交改动的 tvOS 无签名 Debug 在北京时间 11:35:35 核对完成，最低系统 tvOS 16.0。产物 `TV-unsigned/NastartTV.app` 主程序 SHA-256 `7066c25236fc240b52578ab736318de6f2296b3c590630e1f720aecb10da3dbb`，Debug dylib SHA-256 `232e083fef6b6d8bcfa2ecfa7b35f2851796482244f31fb37ab53163c3a0370f`。

## Muse 真机接续

Muse 读取现装 App 身份时仍遇 CoreDevice 4016。无签名主程序及 dylib 的 SHA-256 与离线记录一致。当前为部署前阻塞，本轮未签装或重配。 [真机前置核对](MUSE-2026-12-13-TV-EMBY-PREFLIGHT.md)

Apple TV 既有链路恢复后，先核目标及现装身份，再从当前完整工作树签 tvOS Debug，保数据覆盖并普通启动。仅用独立授权 Emby 双账号库及实体遥控取收藏第二页、电影和剧集收藏及取消、单集已看／未看、继续观看、书签隔离和焦点实屏。回传包哈希、脱敏实屏和具体落点。此前 Plex 实播、栈列 VoiceOver、电视 F/R/D 和 HDMI 仍按原窗口进行。设备原配对、证书、NAS 数据、签名及电视 Release CloudKit 边界沿用。
