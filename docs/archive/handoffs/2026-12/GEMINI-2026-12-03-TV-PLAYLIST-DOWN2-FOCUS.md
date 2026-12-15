# Apple TV Audio Station 短歌单货架连按两次「下」实屏遥控复验报告（2026-12-03）

## 1. 目标设备与构建身份核对（现场确认）

- **设备名称 / 型号 / 系统**：`Appletv`（`AppleTV14,1`，Apple TV 4K 3rd gen），`tvOS 27.2`（Build `24K122`）
- **设备标识**：UDID `00008110-000235903E99801E` / CoreDevice Identifier `0319BAB6-B9CB-5FD8-B89E-993FEFEF9350`（`available (paired)` / `localNetwork`）
- **源码基准与签名构建**：
  - 仓库 `/Users/lagransun/workspace/Nastart`（包含 `TVAudioStationView.swift` 对短歌单 `ScrollView` 外层 `.focusSection()` 的最新工作树修正）
  - 构建配置：`Debug` (`appletvos`)，构建时间 `2026-12-03 18:11:03`
  - 产物路径：`/Users/lagransun/Library/Developer/Xcode/DerivedData/NastartTV-bwxeuboltzwurngdhttuhszukhdv/Build/Products/Debug-appletvos/NastartTV.app`
  - 签名与嵌入库核验：`codesign --verify --deep --strict` (`TV_CODESIGN_OK`)；`python3 scripts/check_tvos_embedded_libraries.py` 通过；Profile UUID `ff45eac4-b164-4f7d-b041-2989752d7354`
  - **二进制 SHA-256**：
    - `NastartTV`：`d316f747eb8bfa51448f624855f0aeb8ff5c31473f46d8974baafa08ecd6c81f`
    - `NastartTV.debug.dylib`：`062b39367e1188ad664c77dd72a28852837dea47027c76f3abf672d2eaf5b665`
    - `Frameworks/UDFRead.framework/UDFRead`：`625289d2de3c0570b2da1dcda576305845d6b512d1068a7b3c5bf867cf561862`
- **保数据覆装与偏好一致性**：
  - 覆装前备份 `before-appletv.plist` 并结束旧 PID `7127`；通过 `xcrun devicectl device install app` 保数据覆装，安装前后对比 `19 -> 19`（`diff=[]`）并普通拉起；
  - 实屏遥控回归完成后清理 Runner、比对 `post-test-appletv.plist`（非诊断键 `19 -> 19`，`diff=[]`），还原临时测试探针至 Codex 基线 [TVLaunchTests.swift](../../../../tvos/NastartTV/UITests/TVLaunchTests.swift)（`SHA-256` = `2b6b64797cdf0439e2e7e637bcda023c4e4b8a73ef6b8a0b8570cd1cfbb95dec`），并无环境变量普通启动 `com.changliwen.nastart.tv`。

## 2. 真实歌单数与「歌单」连按两次「下」实屏结果 — **通过**

- **运行标识 / 时间**：`testLiveAppleTVAudioShortPlaylistDownTwice`（`2026-12-03 18:15:03` – `18:15:50`，耗时 `46.761s`，`0 failures`；由已签名 `NastartTVUITests-Runner.app` 经 CoreDevice 隧道驱动真实 `XCUIRemote` 按键并采集 4K `XCUIScreen.main` 截屏）
- **真实 NAS 歌单数**：`2` 张歌单卡：
  1. 左侧：`共享歌曲`（`tv.audiostation.playlist.playlist_personal_normal/__SYNO_AUDIO_SHARED_SONGS__`）
  2. 右侧：`周杰伦 - 寻找周杰伦`（`tv.audiostation.playlist.playlist_shared_normal/17`）
- **按键顺序与实际落点**（无任何跳焦或搜索框跨跳）：
  1. 初始焦点 `150、歌曲`（`screens_live2/shot_01.png`）→ `.right` ×3 移至 **`2、歌单`**（`tv.audiostation.stat.playlists`，`screens_live2/shot_02.png`）。
  2. **第 1 次按 `.down`**：准确落到 **`全部 2`**（`tv.audiostation.playlists.all`，`screens_live2/shot_03.png`）。
  3. **第 2 次按 `.down`**：准确落到**右侧歌单卡 `周杰伦 - 寻找周杰伦`**（`tv.audiostation.playlist.playlist_shared_normal/17`，`screens_live2/shot_04.png`），不再跳过歌单行落入搜索框。
  4. **横移验证**：从 `周杰伦 - 寻找周杰伦` 按 `.left` → **`共享歌曲`**（`screens_live2/shot_05.png`）；按 `.right` → 回到 **`周杰伦 - 寻找周杰伦`**（同 `shot_04.png`）。
  5. **上下往返验证**：
     - 回到左侧 `共享歌曲` 后按 `.down` → 落入下排分类栏 **`文件夹`**（`screens_live2/shot_06.png`）；按 `.up` → 准确返回 **`共享歌曲`**；再按 `.up` → 准确返回 **`150、歌曲`**。
     - 另单独实测从右侧 `周杰伦 - 寻找周杰伦` 直接按 `.up` → 准确上归正上方统计卡 **`5、歌手`**（`tv.audiostation.stat.artists`，`screens_live2/shot_07.png`），未失焦跨跳。

## 3. 脱敏证据文件位置

- 全部日志、4K 实屏截图与偏好核验位于 `/Users/lagransun/DebugEvidence/20261203-tv-playlist-focus/`：
  - 实屏回归日志：`xcodebuild-tv-playlist-live2.log`（及初测 `xcodebuild-tv-playlist-live1.log`）
  - 4K 实屏截图：`screens_live2/shot_01.png` .. `shot_07.png`（及 `tv-playlist-live2.xcresult`）
  - 偏好一致性证据：`before-appletv.plist` / `after-install-appletv.plist` / `post-test-appletv.plist`（非诊断键均为 `19 -> 19`, `diff=[]`）
