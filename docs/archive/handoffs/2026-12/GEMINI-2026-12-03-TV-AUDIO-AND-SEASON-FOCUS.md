# Apple TV 真机实屏遥控焦点复验报告（2026-12-03）

## 1. 目标设备与构建身份核对（现场确认）

- **设备名称 / 型号 / 系统**：`Appletv`（`AppleTV14,1`，Apple TV 4K 3rd gen），`tvOS 27.2`（Build `24K122`）
- **设备标识**：UDID `00008110-000235903E99801E` / CoreDevice Identifier `0319BAB6-B9CB-5FD8-B89E-993FEFEF9350`（`connected` / `paired` / `localNetwork`）
- **源码基准与签名构建**：
  - 仓库 `/Users/lagransun/workspace/Nastart`（包含 Codex `14:52` 对 `TVAudioStationView.swift` / `NastartTVApp.swift` 等提交工作树改动）
  - 构建配置：`Debug` (`appletvos`)，构建时间 `2026-12-03 15:03:52`
  - 产物路径：`/Users/lagransun/Library/Developer/Xcode/DerivedData/NastartTV-bwxeuboltzwurngdhttuhszukhdv/Build/Products/Debug-appletvos/NastartTV.app`
  - 签名与嵌入库核验：`codesign --verify --deep --strict` (`TV_CODESIGN_OK`)；`python3 scripts/check_tvos_embedded_libraries.py` 通过；Profile UUID `ff45eac4-b164-4f7d-b041-2989752d7354`（覆盖 `00008110-000235903E99801E`）
  - **二进制 SHA-256**：
    - `NastartTV`：`9e2a53a87da592588ae0bd6f4f61ad5c05452c242d75a1742a2c803f96130223`
    - `NastartTV.debug.dylib`：`66643024383406c6536846251b93e6c5161ed966478a861993cdcadc5922f11e`
    - `Frameworks/UDFRead.framework/UDFRead`：`625289d2de3c0570b2da1dcda576305845d6b512d1068a7b3c5bf867cf561862`
- **保数据覆装与前后偏好核验**：
  - 已先备份 `before-appletv.plist` 与 `appletv-libraries-v1.json`（`我的 WebDAV` `3,408` 项），结束旧进程 PID `7062`，通过 `xcrun devicectl device install app` 保留数据覆装最新签名包并拉起至 PID `7100`。
  - 全部遥控探测完成后清理 Runner 与测试进程、对比容器偏好（非诊断键 `19 -> 19`，`diff=[]`），恢复 `tvos/NastartTV/UITests/TVLaunchTests.swift` 至原始 Codex 基线（`shasum -a 256` = `6c481df7d1c4bb9ee172e9c779f55ca2ebddf0591bc42bfe23ba6c887d392c6f`），并无环境变量普通启动 `com.changliwen.nastart.tv`。

## 2. 真机实屏遥控回归路线与实测结果

### 路径一：Audio Station（「更多」与歌单返回焦点）— **通过**

- **运行标识 / 时间**：`testLiveAppleTVAudioStationFocus`（`2026-12-03 15:21:28` – `15:22:31`，耗时 `63.464s`，`0 failures`；使用已签名 `NastartTVUITests-Runner.app` 经 CoreDevice 隧道驱动真实 `XCUIRemote` 按键与 `XCUIScreen.main` 4K 截屏）
- **按键序列与焦距核对**：
  1. 启动台导航：`Launchpad` -> `.down` -> `.left` ×2 聚焦 `存储与媒体` (`tv.open.networkLibrary`) -> `.select` -> `.down` (`network.browse.audioStation`) -> `.select` 进入真实 NAS Audio Station（`150` 歌曲 / `5` 歌手 / `22` 专辑 / `2` 歌单）。
  2. 首屏焦点：`tv.audiostation.stat.songs` (`150、歌曲`) -> `.right` (`artists`) -> `.right` (`albums`) -> `.right` (`playlists`)。
  3. 顶栏与「更多」：`playlists` -> `.up` -> `tv.audiostation.refresh` -> `.right` -> `tv.audiostation.more` (`更多`，`screens_probe3/shot_05.png`) -> `.select` 打开「传输策略与媒体库」弹层 (`screens_probe2/shot_06.png`) -> `.menu` 关闭，**焦点准确恢复到 `tv.audiostation.more`（「更多」）**。
  4. 歌单返回与分类：`tv.audiostation.more` -> `.down` (`playlists`) -> `.left` ×3 (`songs`) -> `.down` (`共享歌曲`) -> `.right` (`周杰伦 - 寻找周杰伦`，`tv.audiostation.playlist.playlist_shared_normal/17`，`screens_probe3/shot_07.png`) -> `.select` 进入歌单详情 -> `.menu` 返回，**焦点准确恢复到 `周杰伦 - 寻找周杰伦`**。
  5. 歌曲分类：`.left` (`共享歌曲`) -> `.up` (`150、歌曲`) -> `.select` 顺利进入 `全部歌曲 (100)` (`screens_probe3/shot_09.png`)。
- **边界观察**：在早先 `probe2` 尝试中，`我的歌单` 仅 2 张左对齐卡片时，若从最右侧统计卡 `2、歌单` 直接按 `.down`，焦点会先落到右侧「全部 2」头部按钮并跳过仅有 2 项的歌单行直接下跳到专辑/搜索区；从左侧 `歌曲` 统计卡按 `.down` 可稳定进入 `我的歌单`。

### 路径二：网络剧集（进入非首季、非首集及逐层返回焦点）— **通过**

- **运行标识 / 时间**：`testLiveAppleTVNetworkSeasonFocus`（`2026-12-03 15:24:53` – `15:26:30`，耗时 `96.165s`，`0 failures`；目标库为已有 `我的 WebDAV` `3,408` 项缓存索引，界面顶部存在 `HTTP 401` 密码更新提示，不影响已索引剧集结构与本地浏览）
- **按键序列与焦距核对**：
  1. 进入 `我的 WebDAV` (`screens_probe4/shot_01.png`) -> `.up` -> `.right` 切换「电视剧」分类 (`screens_probe4/shot_02.png`) -> 网格行走定位 `庆余年（2 季 · 82 个视频文件）` (`screens_probe4/shot_03.png`) -> `.select`。
  2. 剧集详介初始焦点：`network.season.first` (`浏览第 1 季`，`screens_probe4/shot_04.png`)。
  3. 选季跳转：从宽胶囊 `浏览第 1 季` 按 `.down` 按水平中心直接落入 `network.season.open` (`第 2 季`，`screens_probe4/shot_05.png`)，`.right` 确认仍在 `第 2 季` (`screens_probe4/shot_06.png`) -> `.select` 进入 `庆余年 · 第 2 季`（`15` 集，默认焦点落在 `第 1 集`，`screens_probe4/shot_07.png`）。
  4. 选集与详情：`.right` 移至 `第 2 集：范闲假死冒险入宫见驾` (`screens_probe4/shot_08.png`) -> `.select` 打开第 2 集文件详情 (`screens_probe4/shot_09.png`，确认存在 `network.file.information`)。
  5. 逐层 `.menu` 返回焦点：
     - **从第 2 集详情 `.menu` 返回分集网格**：在转场 `t+1.5s` 时焦点日志短暂为 `<none>`（`screens_probe4/shot_10.png` 捕获于转场恢复前瞬间），约 `0.5–1.0s` 后焦点查询确认稳定恢复至 **第 2 集（`范闲假死冒险入宫见驾`）**（期望与实际完全一致）。
     - **从第 2 季分集网格 `.menu` 返回剧集详情**：焦点稳定恢复至 **`第 2 季`** 按钮（`network.season.open`，`screens_probe4/shot_11.png` 视觉高亮与断言完全一致）。

## 3. 脱敏证据与现场文件位置

- 全部日志、4K 实屏截图与前后偏好对比保存在仓库外私有证据区 `/Users/lagransun/DebugEvidence/20261203-tv-focus-verify/`：
  - Audio Station 实测日志与 4K 截图：`xcodebuild-tv-live3.log`、`screens_probe3/shot_01.png..shot_11.png`、`screens_probe2/shot_06.png`
  - 网络剧集选季/选集与逐层返回日志与 4K 截图：`xcodebuild-tv-live4.log`、`screens_probe4/shot_01.png..shot_11.png`
  - 偏好一致性证据：`before-appletv.plist` vs `post-test-appletv.plist`（非诊断键 `19 -> 19`, `diff=[]`）
