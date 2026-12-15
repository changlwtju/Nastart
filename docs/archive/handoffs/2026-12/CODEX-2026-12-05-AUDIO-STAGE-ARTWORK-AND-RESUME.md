# 全屏海报、推荐专辑和选曲续播

起点为 `main@9f6f095c` 加完整工作树。Apple TV 本轮远程链路不可达，播放器卡在左上 × 是用户现场反馈。移动端真机反馈为推荐中心横拖误进专辑，换标题后仍显示同一张图，以及歌词页中央空白不能返回封面。Codex 使用模拟器和隔离夹具取证，本窗没有访问真实 NAS 或覆装设备。

## 三批源码

1. **界面与手势。** `TVAudioPlayerView.swift` 使用清晰封面裁切铺满四边，曲名、艺人、进度和主控集中在底部渐暗区。海报和面板共用常驻图层与播放会话。默认焦点通过 SwiftUI 焦点配置落在播放键，取消独立顶角焦点。Menu 返回触发按钮再退出。移除了固定延时抢焦点。队列和更多保持同一行可达。无图走主题背景，面板动效受降低动态效果设置控制。iOS 的 `AudioPlayerView.swift` 把歌词／封面切换移到进度上方，与曲名同高。歌词滚动内容中的空白可点按，歌词行继续只定位，宽屏布局及队列演进保持。 `AudioArtworkAppearance.swift` 的推荐中心分别识别点按和方向性滑动，横拖跟手，位移达到 56 pt 时切一张，未到阈值或取消时回原位。竖拖交给页面 ScrollView。VoiceOver 的按钮激活和上一／下一专辑动作与触摸使用同一组操作。中心点按与「专辑漫游」共用页面级专辑路由。
2. **封面数据。** 移动端和 TV 封面原先在 `.task(id: url)` 里按 `image == nil` 短路，复用视图可在 URL 变化后保留上一张图。共享 `AudioStationArtwork.swift` 使用资源种类、稳定 ID 和当前 URL 绑定解码结果，读取取消后不提交。HTTP 状态、Content-Type、体是否真图、原尺寸与解码尺寸独立记录。404／410／204、401／403、TLS、暂时失败、非图、坏图和 API 错误分别可见。日志是 Debug 的 `com.nastart.audio / AudioStationArtwork`，ID 在当次进程内盐化。请求使用原授权，日志无账号、地址和 SID。TV 播放器也能在无有效内嵌图或歌曲图时读取可信专辑图。移动端的相同路径复用本轮图片读取诊断。本窗真实缺图因果仍待取证。
3. **续播策略。** `AudioListResumePolicy.swift` 共用在 Audio Station、Navidrome 和文件浏览。普通歌曲重新从列表选中从头开始。明确的播客／有声书／录音标签或目录、M4B、以及 20 分钟以上的已知时长保留续播作为长录音回退。Audio Station 的「更多」提供「从列表选歌时允许断点续播」，默认关闭。忽略旧普通歌曲书签时保留存储中的原值。已在播会话的暂停、歌词和最小化独立于列表选择，点当前队列行不重启 TV 会话。

变更文件包括 iOS 的 `AudioArtworkAppearance.swift`、`AudioPlayerView.swift`、`AudioStationLibraryView.swift`、`LaunchpadPlaybackCore.swift`、`NavidromeStore.swift`、`DevicesView.swift` 、`NavidromeLibraryView.swift` 和中英字符串。tvOS 变更 `TVAudioPlayerView.swift`、`TVAudioStationView.swift`、`TVNavidromeView.swift`、`TVDSMClient.swift`。共享变更 `AudioStationClient.swift` 并新增 `AudioStationArtwork.swift`、`AudioListResumePolicy.swift`。回归在 `AudioStationClientTests.swift`、`OfflineMediaUITests.swift`、`TVLaunchTests.swift`、`TVClientTests.swift`。

三组改动以独立补丁交付，工作树已包含全部变更。补丁以本轮启始的完整工作树为共同基线，在私有审阅仓库按界面、封面、续播顺序形成三份提交。项目现有分支和暂存区保留。

## 验收边界

- 同一隔离 Audio Station 授权下，红、绿、蓝三张真实合成 PNG 与无图、鉴权失败、非图片、损坏图片和暂时失败的负样本分别运行。TV 从实际队列中取图并检查独立屏幕像素，移动测试同时读中心标题、像素和导航位置。真实 NAS 图片状态由 Muse 在原授权下同窗记录。
- TV 模拟器按键用于证明焦点路径，实体 Siri Remote 和系统降低动态效果须真机验证。iPhone 13 iOS 16.3.1、iPhone 18 和 iPad 真实触摸、VoiceOver 及原库请求待 Muse。

## 本机测试证据

- Mac 本地 `AudioStationClientTests` 8 项全通过。覆盖封面响应、尺寸和复用身份，以及普通歌曲、播客、M4B、长录音和显式开启续播。
- tvOS 27.2 模拟器 `NastartTVTests` 102 项中 101 通过、1 项为测试宿主缺 Keychain entitlement 跳过。电视遥控 UI 最终三条全通过。画面检查覆盖有图／缺图同屏和全屏两边与中心；焦点路径覆盖初始播放键、进度往返、相邻按钮、歌词、队列和两次 Menu。回放从头与显式继续均通过。最初复跑的双专辑入口测试可能默认落第二张，已修正隔离测试导航和 AX 标识。
- iPhone 13（iOS 26.5 模拟器）40 项单测和 3 条 UI 回归通过。iPad A16（iPadOS 26.5 新隔离模拟器）3 条 UI 回归通过。两端分别验证歌词跳转、纵滑和空白回封面、队列原曲与时钟，以及推荐水平正反切换、短拖回弹、纵拖、侧预览、「换一批」及真实点按。最终中心点按至详情确认含自动化交互，iPhone 13 为 4.438 秒，iPad A16 为 4.440 秒。
- iPadOS 27.0 的 UI Runner 两次在案例启动前以 SIGABRT 退出。原 iPad 横屏像素取样混用了整屏和视图坐标，最终改成元素截图取像素。iPhone 13 曾在内层推荐路由出现 SwiftUI／AttributeGraph 布局长等待并留下整屏和短栈。改用页面级路由后在最终三条 UI 回归中未复现同类长等待，真实 iOS 16.3.1 的表现仍由 Muse 复验。

## 真机候选包

两个候选均来自本轮完整源码，配置为 Debug ARM64，最低系统版本为 16.0。沿用有效的本地签名，严格代码签名及 ZIP 内可执行文件哈希核对通过。TV 已通过嵌入动态库检查。候选尚未安装。

本地证据目录为 `/tmp/nastart-codex-audio-handoff.77NTkU`。修改过的应用源码及依赖文件清单 `source-manifest.json` SHA-256 为 `8e37930f81aadd7791577bd7d45cda64c7b1601b0020b5768c9ff346c1f49143`。

### iOS / iPadOS

构建并签名完成时间为 2026-12-05 19:22:54（上海时间）。

| 文件 | SHA-256 |
| --- | --- |
| `Nastart-signed.zip` | `0fef7801ed2e1865f9c8330dffbfec8d74621801b59d67bcc3cd9d55e7fd8d9a` |
| `Nastart.app/Nastart` | `020044634faa412f4e2d9bceb1d93ce1d8e599278c4c7bb14a350d6bc763de97` |
| `Nastart-legacy.ipa` | `b7e37de7ad83ff4439514da3b584fdcfe3417add8799fe1f52128d584629d31b` |

包位置为 `/tmp/nastart-codex-audio-handoff.77NTkU/signed-ios-route`。

### tvOS

构建并签名完成时间为 2026-12-05 19:12:27（上海时间）。

| 文件 | SHA-256 |
| --- | --- |
| `NastartTV-signed.zip` | `96bc596a244745c7a9454fa956b234e69b35124e8f3b0d42ecdb44d15f2865b7` |
| `NastartTV.app/NastartTV` | `dafb1ff1471a39513a89e3e2912a6f2b7fadeefb255ba473d83649d20964ad0d` |
| `NastartTV.app/NastartTV.debug.dylib` | `7ec0f0838cbd8bfdbc603274aca6d5a0b281c7c409d7fb15ecc664a079e76990` |

包位置为 `/tmp/nastart-codex-audio-handoff.77NTkU/signed-tv`。

## Muse 触发步骤

1. 按交接的本轮构建和哈希逐台核对，保数据覆装后无测试参数启动。TV 链路恢复后单独确认目标 App，不用 Runner 代替。
2. Apple TV 在 Audio Station 选有图曲目，录全屏四边和底部主控。实体 Siri Remote 验播放键初始焦点 → 上到进度 → 下回播放键 → 左右相邻键 → 打开歌词／队列 → Menu 同曲同进度回海报和触发点 → 再按 Menu 退出。分别记录无图和降低动态效果。保留遥控焦点轨迹和整屏录像。
3. iPhone 13、18 和 iPad 从 Audio Station 推荐中心分别横拖、反拖、短拖／取消、竖拖，点旁侧与「换一批」并核对中心标题与裁切像素，最后真实点中心进详情。用同库同屏本来有图与缺图各一项对照。Debug 只回传脱敏图片阶段、HTTP 类型、返回体识别、尺寸与屏幕结果。用原授权，不变更真实 NAS。
4. 手机与 iPad 打开歌词，点空白返回封面，点歌词只跳时，纵滑继续浏览，再操作底部的封面／歌词切换和队列。核对暂停前后同曲同进度。重选带旧书签的普通歌从头且无提示；用明确长录音或打开续播偏好验证仍能继续。完成后恢复本轮测试改过的偏好。
