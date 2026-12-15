# Audio Station 播放后专辑封面回填

## iPad 实机回执

同一原授权下，《十一月的肖邦》和《哎呦，不错哦》的详情仅按专辑名请求封面，均走网络并返回 404。目录缺专辑艺人，原有严格曲图候选未发起。播放《夜曲》和《阳明山》时，曲内嵌图均已解码并上屏。正例《七里香》详情 HTTP 200，JPEG 源图和解码均为 480×480。这些记录来自既有真机包。新实现的三案还需使用当前候选复验。

## 回填条件

- iPhone 与 iPad 只从专辑详情选曲触发。现有目录请求同时保留未补齐的原始歌曲标签。完整同名范围内要有一致的原始专辑艺人、有效年份和明确曲目成员。目录提供的专辑艺人和年份也要一致。混版、缺标签、截断、重复 ID、曲号冲突或目录最终响应与授权请求不一致时维持占位。
- 封面复用需要当前曲目的正向播放时钟与成功解码的内嵌图，两个事件可先后抵达。图片预探测、只解码或旧曲回调无法写入。没有批量发起额外音频请求；旧目录无总数时，只在有望验证的专辑检查末尾是否存在下一行。
- iOS 专辑详情、首页、曲库和发现单元观察同一张已验证图片。现有专辑图及严格匹配的曲图优先。确认无资源时才显示播放回填，401／403、TLS 与其他请求或解码失败维持相关诊断。
- App 私有缓存绑定确切服务、账号、授权及原始专辑成员，不写任何凭据或原目录索引。重新打开详情时先重新验证该专辑，验证一致后读回缓存并同步曲库。刷新目录会重新要求身份校验。授权变更以及曲目成员或版本变了均无法读旧图。
- `AudioStationArtwork` 日志使用盐化专辑标识。回填日志记录 `source=played-embedded`、源像素、解码像素、显示面的实际布局尺寸以及缓存阶段。原封面继续记录 HTTP 与源／解码像素。

## 修改文件

- `ios/Nastart/Nastart/Features/Launchpad/AudioStationLibraryView.swift` 连接目录证明、按授权缓存、详情与各处专辑卡。
- `ios/Nastart/Nastart/Features/Launchpad/AudioPlayerView.swift` 与 `LaunchpadPlaybackCore.swift` 将现有内嵌图和播放时钟接到该回填入口。
- `ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/AudioStationClient.swift` 与 `AudioStationArtwork.swift` 保留目录原始标签并区分无资源与不可用。
- `ios/Nastart/NastartTests/AudioLyricsTests.swift` 增加同版、混版、跨授权、200 原图优先、缓存读回与合成实流回归。

## 本机验证

- iOS 与 tvOS 通用设备 arm64 Debug 均编译通过。本轮未制作签名包或操作真机。
- iPad A16 形态模拟器 `AudioLyricsTests` 33 项全过，其中新增 4 项。合成带 APIC 的 MP3 驱动 VLC 实际播放时钟，内嵌图随后写入已验证专辑。其它用例分别验证同版磁盘读回、同名异版、未知专辑艺人、目录不完整、曲目成员变更、跨源／账号／授权隔离、目录重定向不参与证明，以及 200、404、401、403 的出图优先级。
- 同一 iPad 模拟器的正在播放与队列回归通过。首轮附带的 iPhone 窄屏发现架用例在 iPad 断言固定首张时失败；该首张随宽屏列数而改变。后来在 iPhone 13 形态复跑该用例通过。最终源码在 iPad 上通过正在播放与队列、横屏及侧栏回归，UI 2/2。
- 最终完整结果包位于 `/tmp/nastart-audio-embedded.KKfchy/ipad-current.xcresult`。macOS `NetworkMediaTests/AudioStationClientTests` 12 项通过。`git diff --check` 和 Markdown 链接检查通过。

## Muse 复验

以本工作树的 iOS 候选保数据覆装 iPad，从普通入口启动。保留原授权，在《十一月的肖邦》和《哎呦，不错哦》详情观察初次缺图；分别播放《夜曲》《阳明山》，看到时钟推进及内嵌图后返回。核对详情、曲库卡以及重开详情后的缓存。对照《七里香》仍以原 JPEG 480×480 显示。若仍占位，回传包身份、整屏、脱敏的原始目录核验结果及图片 HTTP／源像素／解码／渲染日志。沿用原连接与证书策略，回执省略账号、端点、SID 和正文。Apple TV 已装包的实体 Siri Remote、AudioSeek、实际电视出声仍待其各自验收。
