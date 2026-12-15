# Apple TV 启动台内容变化后的回焦

承接 [影音优先启动台装机回执](MUSE-2026-12-14-TV-MEDIA-FIRST-LAUNCHPAD-DEVICE.md) 与 [遥控器走向评审](../../../design/APPLE-TV-LAUNCHPAD-MEDIA-FIRST-REVIEW.md)。基线为 `9f6f095c` 加当前完整工作树。Debug `0d93dd6a…` 已由 Muse 保数据装机，实屏有真实续播条目，尚未做实体遥控回归。

现有启动台在记忆焦点失效时回退到首个候选。续播刷新插入新条目或影音入口被隐藏时，预期优先返回原组内仍可用的相邻卡。离线复现内容在详情关闭前更新的场景，检查从顶栏首次下移、按 Back 回焦，以及其余根页焦点。

## 改动与复现

- [TVNASViews.swift](../../../../tvos/NastartTV/Sources/TVNASViews.swift) 记住上一次可聚焦顺序。原卡仍在时恢复其身份。原卡消失时优先找原续播横排、影视列或音乐列内仍存在的最近相邻项，距离相同时优先顺序在后的卡。原邻居都消失时，先找同组的新卡，再按首屏默认顺序回退。
- [TVLaunchTests.swift](../../../../tvos/NastartTV/UITests/TVLaunchTests.swift) 使用离线详情触发续播从 `[A, B]` 更新到 `[C, B]` 并返回。修复前 `before.xcresult` 一项失败，实测焦点跳到新增的 C。另由 [TVClientTests.swift](../../../../tvos/NastartTV/Tests/TVClientTests.swift) 覆盖同列找邻居和整组消失后的回退。

## 离线验证

- 独立 Apple TV 4K 第三代／tvOS 27.2 模拟器 `after.xcresult` 共 12 项，全部通过。6 项单测覆盖媒体首页与相邻焦点策略，6 项遥控用例覆盖续播列表刷新、原卡仍在时返回、DSM 超时与部分可达、显示偏好及设备首下。模拟器已清理。
- 通用 arm64 tvOS Debug／Release 无签名编译通过。Debug 于北京时间 12:18:59 产出，主程序 SHA-256 `666737d9f7068a0a76ae8bd50e96e27db9ee5b1ec1f33f8567bc4659da09611c`，Debug dylib `418117b39e47e1b1020b5a8c346598236e5aa085235cc55dd2dedb35d3188533`。Release 于 12:20:52 产出，主程序 SHA-256 `7282e486cd1072c2bc5a4966f7784bcf50856fa0cd89f283af6c40ca6cb6671d`。构建和测试报告留本机私有证据区。

## 交 Muse

工作区 `/Users/lagransun/workspace/Nastart`。签名 ZIP `0d93dd6a…` 属于首屏批次。核对设备、当前源码以及现装包身份后，从完整工作树签出本批 tvOS Debug，保数据更新并普通启动。

用实体 Siri Remote 打开一条可用于验收的真实 Jellyfin 续播，Back 后确认原卡仍在时回原卡。若自然遇到原条目在返回前已完成并移出续播，记录刷新前后的卡片顺序和返回焦点，核对是否落到仍存在的相邻卡。若所有原邻居都已消失，核同组或正常首屏默认落点。无需修改正式库来构造变化。失败回传设备型号与系统、主题、签名包和实际二进制哈希、操作顺序及脱敏前后实屏。
