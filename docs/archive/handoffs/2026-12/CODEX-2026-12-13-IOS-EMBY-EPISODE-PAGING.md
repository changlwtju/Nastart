# iOS／iPadOS Emby 长剧选集分页

接续 [T09／T10 媒体库规划](../../../project/MASTER-OPTIMIZATION-WORK-PLAN-2026-12-02.md) 与 [Emby 独立夹具回执](MUSE-2026-12-12-EMBY-DEBUG-AND-SIMULATOR.md)。

## 实现

- 旧播放器的全剧选集只调用一次 `Shows/{Id}/Episodes`。夹具首个响应包含 S01E07、S01E08，旧代码返回这两集，后页的 S02E01、S02E02 都缺失。
- [EmbyClient](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/EmbyClient.swift) 通过同一账号会话按 `StartIndex` 与 `Limit` 向后读取。游标按服务端实际页长推进，重叠条目按 ID 去重。总数缺失时读到空页，重复页或总数未到就返回空页时终止并报告失败。参见 [Emby 剧集接口](https://dev.emby.media/reference/RestAPI/TvShowsService/getShowsByIdEpisodes.html)。
- [EmbyLibraryStore](../../../../ios/Nastart/Nastart/Features/Launchpad/EmbyLibraryStore.swift) 继续异步加载选集，在发布列表及按键选集前核对会话代次。选集用目标集自身断点，上一集和下一集从目标起点播放。原视频首帧路径、认证和证书策略沿用。

## 离线验证

- 定向测试在旧实现上复现缺集。修复后 `EmbyClientTests` 15/15 通过，含跨季三个响应、总数缺失与重复项、提前空页与重复页、取消后不加载下一页，及原有认证、收藏和断点回归。
- `PlaybackChapterAndEpisodePolicyTests` 4/4 通过。夹具检验网络响应与列表策略。目标集实际首帧和同一播放会话跨页切集仍待现场。
- 日志保存在仓库外的 `~/Library/Logs/nastart-emby-episodes.YIcdTg/`。

基于 `9f6f095ceeb5` 与当前完整工作树进行无签名编译。iOS Release 最低 iOS 16.0，北京时间 15:29:45 核对 `Release-unsigned/Nastart.app/Nastart` SHA-256 为 `93a5fb6a5de6a55a19718d25bb68b48016f8344313d19e24417d80b9fbed1646`。首轮 iOS 编译发现上一集／下一集闭包需要主 actor 隔离，已修正并重编通过。

共享包在通用 tvOS Debug 构建通过，最低 tvOS 16.0。北京时间 15:22:27 核对 `TV-unsigned/NastartTV.app` 主程序 SHA-256 为 `b4a4974fdb368b0be7a0f1c3cac0c704a4197f48ebd5344b522ed711864561fa`，Debug dylib 为 `fdd73a6b6ce9f2fadaf92f4105e67de18b19f112e91a9233ecddf9a989b83109`。这次电视编译用于共享包兼容性，现装身份与遥控验收仍按原接续。

## Muse 真机接续

有独立授权 Emby 长剧后，从 `/Users/lagransun/workspace/Nastart` 完整工作树签 iOS Debug，核对包哈希与各台现装身份，按需保数据覆盖并普通启动。先用脱敏响应核对目标集确实在旧首个响应之外，再在 iPhone 13／iPad A16 通过播放器选集进入后页，分别取目标集实屏及首帧，并从上一页最后一集点下一集验证跨页落点。若能使用两个独立授权账号，补一例账号变更后前一账号的在途列表不进入新会话。

异常回传设备和系统、签名包哈希、脱敏分页偏移／页长／总数、起止集、触发动作和首帧或失败实屏。用户 NAS 无 Emby，隔离夹具仍可单列作为预检。Apple TV 的既有 CoreDevice 4016 预检和实体遥控任务继续使用原窗口。保留原工作树、设备数据、签名、证书、配对和 NAS 边界。
