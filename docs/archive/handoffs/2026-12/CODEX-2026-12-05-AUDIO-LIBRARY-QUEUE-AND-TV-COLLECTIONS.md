# Audio Station 首页、队列与电视曲目呈现

2026-12-05。基于 `main@9f6f095c` 与完整本地工作树。保留未提交修改，本机未安装真机，未访问真实 Audio Station 或修改连接。

## 用户实屏锚点

- iPhone 旧实屏的播放队列与更多面板透出封面和播放按钮。系统导航工具条把编辑和关闭合成一块，进入编辑时变蓝。时长跟着系统重排抓手左右移动。
- iPhone 13 iOS 16.3.1 候选 `0fef7801… / 02004463…` 的推荐中心短拖曾误进专辑。iPhone 18 的《哎呦，不错哦》专辑卡缺图，《夜曲》迷你播放器有图是不同资源的对照。
- Apple TV 用户实屏《夜曲》仍见小方图和中部控制。实拍使用的主程序、Debug dylib 与签名包尚未核对。专辑《十一月的肖邦》实屏的双列选歌路线要保留。

## 本轮实现

- `AudioStationLibraryView.swift`、`AudioArtworkAppearance.swift`。保留首页搜索，四个分类改用单排入口。「换一批」是推荐区的唯一发现动作。「我的专辑」位于播放列表前，只有一张歌单时使用一行。文件夹由全部歌曲的入口抵达。保留短拖拒绝点按、56 pt 横翻阈值、纵拖交还外层及 VoiceOver 自定义动作。
- `AudioPlayerView.swift`、`NowPlayingListView.swift`。队列和更多采用不透明暖灰面板。编辑、完成与关闭使用独立控件，播放时长对齐固定的列表坐标。保留系统列表重排、移除、随机及循环。更多保留定位、速度、定时、音频输出和格式信息。
- `TVAudioStationView.swift`、`TVAudioPlayerView.swift`。专辑信息、封面和全部播放集中在页头，曲目详列曲名、艺人、来源音频规格和时长。专辑维持原双列及队列顺序，歌单维持列表顺序。全屏播放器复用既有清晰图片舞台，歌词以同一播放会话展示，Menu 回歌词入口。
- `AudioStationClient.swift`、`AudioStationArtwork.swift`。专辑图明确无资源时，以同授权查询少量同专辑曲目，只有原始标签中的专辑名、专辑艺人和年份都匹配才可 GET 歌曲图。403、200 非图和 TLS 维持各自失败分类。缓存日志记录请求前是否已有条目，实屏与日志另验。
- `AudioListResumePolicy.swift`、`AudioStationLibraryView.swift`、`TVAudioStationView.swift`、`NavidromeStore.swift`、`TVNavidromeView.swift`。移除普通歌曲的续播开关。旧偏好和旧书签不会参与普通歌曲的新选；播客、M4B、有声书及明确分类录音继续保留进度。音乐列表中的时长不会自行把普通歌曲归为长录音。通用文件浏览保留原有时长识别。
- 回归在 `OfflineMediaUITests.swift`、`AudioLyricsTests.swift`、`AudioStationClientTests.swift` 和 `TVLaunchTests.swift`。包含合成图、HTTP 和标签对照，以及播放器与资料库的导航路径。

## 编译、签名和边界

- iOS arm64 Debug 构建、严格签名与 ZIP 内主程序校验通过，23:32:34（UTC+08）签名，最低系统 iOS 16.0。ZIP `4974a75eb794738b38250433627f8ef1415fcfeefbf3cf156ca08de1fc4631f9`，主程序 `70c66da0a642ad254e3be32a35acb4fc56ab04df948ce28b3c7a3a94d6d9fb1d`，iOS 16 可用的 IPA `ae1f37baa622172a813c19d452b4ae55e8d32ebfe42864ac70b5e291eddb5644`。文件在本机私有证据目录 `/tmp/nastart-codex-audio-followthrough.qxMLsH/collection-proof/signed-ios-final/`。
- tvOS arm64 Debug 构建、严格签名、嵌入库与 ZIP 内文件校验通过，23:27:05（UTC+08）签名。ZIP `4d768b53065d33b8a5ae40743ea0f1d3cad7af216b713dbe90579542e090fd04`，主程序 `72269d0e3e35bbebfdd38aeccbb5c586fc270b2d20379416cd2e12797c1ad66d`，Debug dylib `ff9c1d02449145730399550641eae28c86face0d7bf9aac2679b7347f269c824`。文件在 `/tmp/nastart-codex-audio-followthrough.qxMLsH/collection/signed-tv-final/`。
- `NetworkMediaTests/AudioStationClientTests` 9 项通过。iPhone 13 模拟器的 `AudioLyricsTests` 和 `MediaPlaybackQueueTests` 共 45 项通过，覆盖真实解码的合成曲、保留旧书签从零起播、播客书签读回、封面诊断、短拖判定及原生无障碍动作。移动 UI 通过暂停歌词点行、队列定位与关闭恢复、音频输出文案和纵向滚动。队列专测编辑前后与退出编辑的时长字形右沿误差不超过 1 pt。
- Apple TV 27.2 模拟器四条目标用例最终分别通过。包括双列间距、右列第 2 首和节目规格／时长、已有普通歌书签从零开始、有声节目继续／从头／取消，以及歌单入口。播放回归核全屏图片像素、焦点上下、+15、歌词、队列前六首、首次 Menu 回队列入口和二次 Menu 回原专辑曲目。早期一次焦点边框侵入邻列，已用不放大样式修正。长运行中合成曲自然进入下一首，测试显式暂停技术选项检查一段再恢复；单独的模拟 Play/Pause 从暂停恢复曾未命中，改用屏幕播放按钮进入歌词对照。实体按键待现场。
- iPhone 13 26.5 模拟器首页回归包含常规导航的四入口、可见「我的专辑」、−16／−18／+18／−35／−50 pt 短拖，至少 56 pt 换页、侧封面、换一批的标题与像素、竖向滚动、点按和完整列表。队列编辑截图确认系统拖拽抓手出现。iPhone 18 Pro（iOS 27.0）模拟器另通过相同的队列时长与当前曲目回归。大字号专测使用应用夹具的 Accessibility 2，核对字号确实放大、四个入口同一行，以及推荐和我的专辑可达。
- iPad A16 26.5 模拟器三项通过。横屏侧栏开关纵拖约 89–92 pt，竖屏缩短视口纵拖约 99–101 pt，均可回到顶部。按需队列分栏、播放器旋转和暂停时钟通过。
- iOS 16.3.1 当前没有同版模拟器，iPhone 13 的触摸时长按系统 26.5 夹具复验。实际 VoiceOver、Siri Remote、真实图像及证书、真正音频输出均交 Muse。仓库外日志路径与安装身份随复验记录。

模拟器截图在 `/tmp/nastart-codex-audio-followthrough.qxMLsH/preview/`，包括 `tv-album.png`、`tv-now-playing.png`、`tv-lyrics.png`、`ios-home.png`、`ios-queue-edit.png`。构建工作区保留原有的 169 个未提交项，交接不包含真实 NAS 请求或设备安装。

## Muse 现场复验

1. 保存旧包画面并核对实际设备、系统、目标 App 主程序和 Debug dylib，先比较再覆装。本轮候选从普通入口启动，保留原数据。Runner 与普通启动单列。
2. Apple TV 普通进入《十一月的肖邦》，验标题、艺人、曲数、首行两列、时长与播放全部。实体 Siri Remote 从左列到右列第 2 首并播放，退出落原曲。已有进度的普通歌曲再次点选应从头且直接起播。录《夜曲》四边清晰、底部主控和默认播放焦点；歌词点行、暂停后歌词往返、队列及 Menu 各录一段。降低动态效果开关分别确认。
3. iPhone 18 核首页首屏及窄宽、大字号。iPhone 13 从推荐中心以约 380 ms 横拖 18 pt、再做跨 56 pt、竖拖、中心真实点按、侧封面及换一批。iPad 横竖屏和侧栏状态分别看首屏与溢出拖动。队列打开、编辑、完成、拖重排并关闭，保留同曲同时间；对照三张截图时长列和编辑按钮。
4. 同一授权定位《哎呦，不错哦》推荐、我的专辑和播放页。记录盐化专辑／歌曲标识、曲图与专辑图的 HTTP、API、类型、解码尺寸、缓存及像素，明确是否触发同一专辑严格匹配。用《夜曲》作有图对照。图片无资源、授权、TLS、坏图和旧图复用分别记录。保留重定向的阶段与结果，地址、SID、账号及正文留在私有证据之外。
