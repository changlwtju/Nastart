# Apple TV Audio Station 少量歌单时的焦点

2026-12-03，工作区 `/Users/lagransun/workspace/Nastart`，基线 `9f6f095c` 加已有未提交改动。Antigravity 已在 Apple TV 签名包 `9e2a53a8…` 验证「更多」和歌单返回、网络剧集第 2 季/第 2 集逐层返回，并记录仅两张歌单卡时从右侧「全部 2」继续向下会跨过歌单区。复验日期、设备与旧包身份见 [真机回执](GEMINI-2026-12-03-TV-AUDIO-AND-SEASON-FOCUS.md)。

## 修改与复现

- `tvos/NastartTV/Sources/TVAudioStationView.swift` 将 `.focusSection()` 从包含标题与卡片的外层移动到横向滚动区域。视口横跨右侧空白，因此从「全部」按下能进入卡片区，同时保留按钮位置、歌单左对齐和滚动布局。为「全部」按钮添加稳定的无障碍标识。
- `tvos/NastartTV/UITests/TVLaunchTests.swift` 使用现有两张歌单的 Audio Station 隔离夹具，新增 `testOfflineAudioStationShortPlaylistShelfIsReachableFromAll`。旧实现从「全部 2」按下直接聚焦搜索框。移动分区后从「全部 2」按下落到第二张歌单卡，向左到「共享歌曲」，可继续向下到「文件夹」分类，向上返回歌单与统计卡。

本批源代码已在工作树内。私有证据目录 `/tmp/nastart-short-shelf-20261203` 包含修补前后的日志、`.xcresult` 和 `codex-source-only.patch`。补丁以开工时的未提交工作树为基线，已通过独立 Git 索引应用检查，SHA-256 为 `6aec8f768ff27457cf77c321d916a8904dc98b3c7116449e98c227797e950498`。

## 验证

tvOS 27.2 的 Apple TV 4K（第三代）arm64 模拟器，`NastartTVTests` 84 项和定向 `NastartTVUITests` 5 项全部通过，0 失败、0 跳过。定向用例覆盖短歌单向下和返回、「更多」与歌单往返、网络剧集选季选集，以及两条网络详情焦点回归。结果包为 `acceptance.xcresult`，原始跳焦在 `baseline.xcresult`。文档链接和 `git diff --check` 通过。

## 真机复验

1. 在操作前核对 Apple TV 设备、系统、连接与当前源码签名包。记录包及 Debug 动态库哈希、配置和时间。若需要更新，保数据覆装后普通启动，核对原偏好。
2. Audio Station 保持既有歌单数据。若「我的歌单」仍有两张卡，从「歌曲」向右移到「歌单」统计卡，连续两次按下，确认第一下到「全部 2」，第二下到右边的歌单卡。向左到「共享歌曲」，向下到分类，向上返回歌单与统计卡。打开一个歌单再返回，核对焦点恢复到所点卡。
3. 回传包哈希、歌单数、按键顺序和实屏录像或截图。若仍跨区，附实际落点与时间戳。若歌单数量已变化，记录现场数量，保留原数据。

上一轮《庆余年》本地索引选季/选集已通过，同时记录 Apple TV 的「我的 WebDAV」提示 HTTP 401。实际认证和播放待用户在「连接管理」核对保存账号后另验。本批在模拟器完成。
