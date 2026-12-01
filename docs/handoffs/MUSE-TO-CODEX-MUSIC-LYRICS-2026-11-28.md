# 交接：音乐播放歌词——内嵌歌词解析 + 在线歌词（lrclib.net）+ 播放页优化

**日期**：2026-11-28
**背景**：用户在 NAS `Media/Music` 文件夹下放了周杰伦各专辑，用 App 播放时发现播放界面简陋且不显示歌词。Muse 已调查现状并验证在线歌词源可用，交 Codex 实现。

## 一、现状（Muse 已核实，2026-11-28）

**歌词 UI 与解析器已经有了，不用重做**：
- `ios/Nastart/Nastart/Features/Launchpad/AudioPlayerView.swift`（592 行）已有 `AudioLyricLine`、`AudioLyricsParser`（解析两格式：Jellyfin JSON `{"Lyrics":[{"Start":秒,"Text":"…"}]}`；LRC 文本 `[mm:ss.xx]歌词`）、`DedicatedAudioPlayerView` 内含歌词视图（当前行高亮、自动滚动、歌词/封面切换按钮 `showsLyrics`）。
- `loadLyrics()`（:264）超时 5 秒/8 秒、失败静默不挡播放。

**当前歌词来源只有两条**：
1. Jellyfin：`LaunchpadView.swift:7798` 传 `audioLyricsURL`（Jellyfin `Paths.getLyrics(itemID:)`）。
2. 同名 `.lrc` 旁路文件：`DevicesView.swift:1276` 在同目录找与音频同名（去扩展名后忽略大小写相等）的 `.lrc`；`AudioPlayerView.loadLyrics` 兜底也会试同名 `.lrc`。

**缺失的三块（正是用户遇到的问题）**：
1. **不解析内嵌歌词**：全工程无 ID3/AVAsset/commonMetadata 读取。MP3 的 USLT/SYLT、FLAC 的 Vorbis comment `LYRICS`、MP4 的 `©lyr` 都没读。
2. **无在线歌词**：没有在线歌词源。File Station 本地文件既无同名 `.lrc`、又不走 Jellyfin 时，歌词一定为空。
3. **无曲目元数据**：`MediaPlaybackRequest.title` 就是文件名（`DevicesView.swift:1491` `title: item.name`），无 artist/album 字段。播放页只显示文件名。

**在线歌词源已验证可用（Muse 2026-11-28 实测，Mac 侧 curl）**：
- **lrclib.net，免费、无需 API key、无鉴权**，返回 LRC（与现有 `AudioLyricsParser` 的 LRC 分支直接兼容）：
  - 精确匹配：`GET https://lrclib.net/api/get?artist_name=周杰伦&track_name=晴天` → HTTP 200，`trackName=晴天、artistName=周杰伦、albumName=叶惠美、duration=270.0`，`syncedLyrics` 与 `plainLyrics` 均有；同步歌词首行 `[00:29.36] 故事的小黃花`。
  - 搜索兜底：`GET https://lrclib.net/api/search?artist_name=周杰伦&track_name=稻香` → HTTP 200，20 条结果，首条 `稻香 - 周杰伦、album=Capricorn、synced=true`。
- 不用网易云/QQ 音乐非官方接口（需处理加密、易失效）；Musixmatch 需申请 key 且免费档有限额。lrclib 是最干净的首选。

## 二、实现要求

### 1. 内嵌歌词（优先于在线）
- 读音频文件的内嵌歌词：MP3 ID3v2 USLT（非同步）与 SYLT（同步时间戳）、FLAC Vorbis comment `LYRICS`、MP4 `©lyr`。能用 `AVAsset.commonMetadata` / `AVMetadataItem` 就用系统接口，避免引入重型标签库；如需解析 ID3 帧，限定在歌词与封面两个字段，不做全量标签解析。
- 内嵌若是 LRC 文本（含 `[mm:ss.xx]`）直接走现有 `AudioLyricsParser`；若是纯文本（无时间戳），按行显示、不高亮、不自动滚动（仍好过无歌词）。

### 2. 在线歌词（lrclib.net，内嵌与旁路 `.lrc` 都无时才用）
- 先取曲目身份：优先读 ID3/FLAC 标签的 artist/title/album/duration；标签缺失时解析文件名，常见格式 `歌手 - 歌名.扩展名`（周杰伦专辑多为此格式），去扩展名、去序号/括号后缀后再拆。
- 查询顺序：`GET /api/get`（artist + track + album + duration 精确匹配）→ 无结果则 `GET /api/search`（artist + track），按 duration 最接近（±3 秒内优先）挑一条；仍无则放弃，不报错、不弹窗。
- 优先 `syncedLyrics`（有时间戳，可高亮滚动）；无同步歌词时用 `plainLyrics` 按行显示。
- 网络失败、超时、无匹配时静默无歌词，绝不挡播放、绝不弹错误。超时沿用现有量级（单次请求 5 秒）。
- **缓存**：在线取回的歌词按（artist + track + duration）缓存到本地（与现有缩略图缓存同一思路，设合理上限与过期），同一首歌不重复请求。缓存只存歌词文本，不存账号信息。

### 3. 歌词来源优先级
同名 `.lrc` 旁路文件 > 内嵌歌词 > Jellyfin API > 在线 lrclib。旁路文件是用户自己放的最准，保留第一。

### 4. 播放页优化（用户原话“界面太过简陋”）
- 有歌词时默认显示歌词视图（现在要点切换按钮才看得到，且按钮只在歌词非空时出现）；无歌词时保持现有封面占位。
- 封面：有内嵌封面（ID3 APIC / FLAC COVERART）时显示真实封面，替代现在的波形图标占位；无封面时保持现有渐变 + 波形。
- 标题区：有标签时显示 `歌名` + `歌手 · 专辑` 两行，无标签时沿用文件名（不改现有行为）。

## 三、约束

- 歌词是可选功能，任何一步失败都不挡播放、不弹错误（沿用现有 `loadLyrics` 的静默策略）。
- 不改鉴权、配对、Agent、播放核心（VLC 会话、续播、倍速）。
- 不引入需 API key 或付费的歌词服务；不内置任何账号凭据。lrclib 无需 key。
- 实现方必须自己编过、跑过相关测试再交回，不交“看着对但没编过”的代码。
- 在线歌词注明来源 lrclib.net（歌词为社区贡献内容）。

## 四、验收标准（Muse 在调试阶段按此验收）

1. 内嵌歌词：准备一个含 USLT 的 MP3 与一个含 `LYRICS` 的 FLAC（无同名 `.lrc`、不走 Jellyfin），播放时歌词正常显示、高亮跟随。
2. 在线歌词：准备一个无内嵌歌词、无同名 `.lrc` 的周杰伦 MP3（文件名含歌手与歌名），播放时自动从 lrclib 取回同步歌词并高亮滚动；断网时无歌词、不报错、不挡播放；第二次播放同一首不重复请求（缓存命中）。
3. 旁路 `.lrc` 仍优先：同目录放同名 `.lrc` 时显示旁路文件内容，不被在线结果覆盖。
4. 播放页：有封面显示真实封面；有歌词默认显示歌词；标题区有标签时显示歌手与专辑。
5. 单元测试：LRC 解析（现有用例回归）、lrclib 响应解析（synced/plain/空结果）、文件名解析（`歌手 - 歌名`、无分隔符、带序号）、缓存命中/过期。

## 五、可直接转发的 Codex 指令

```
给 Nastart 加音乐歌词：内嵌歌词解析 + 在线歌词（lrclib.net）+ 播放页优化（源码在 /Users/lagransun/workspace/Nastart）。

现状：AudioPlayerView.swift 已有歌词 UI（当前行高亮、自动滚动、歌词/封面切换）与 LRC 解析器；歌词来源目前只有 Jellyfin API 与同名 .lrc 旁路文件；不读内嵌歌词、无在线歌词、无曲目元数据（title 就是文件名）。

做三件事：
1. 内嵌歌词：读 MP3 ID3v2 USLT/SYLT、FLAC Vorbis comment LYRICS、MP4 ©lyr；优先用 AVAsset 系统接口；LRC 文本走现有解析器，纯文本按行显示。
2. 在线歌词（lrclib.net，免费无 key）：内嵌与旁路 .lrc 都无时才查。先读标签取 artist/title/album/duration，标签缺失解析文件名（“歌手 - 歌名”格式）；先 GET /api/get 精确匹配，无结果用 GET /api/search 按 duration 最接近挑一条；优先 syncedLyrics，无则 plainLyrics；失败/超时/无匹配静默无歌词，不挡播放；按 artist+track+duration 本地缓存。歌词来源优先级：同名 .lrc > 内嵌 > Jellyfin API > 在线。
3. 播放页优化：有歌词默认显示歌词；有内嵌封面显示真实封面替代波形占位；标题区有标签显示歌名 + 歌手·专辑。

约束：歌词失败不挡播放不弹错；不改鉴权/配对/Agent/播放核心；不引入需 key 或付费的歌词服务。自己编过、跑过测试再交回。交回含：改动文件、测试结果、验收用音频样本说明（内嵌/在线/旁路各一首）。
```
