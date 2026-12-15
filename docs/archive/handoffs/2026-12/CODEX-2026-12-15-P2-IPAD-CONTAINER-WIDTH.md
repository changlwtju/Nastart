# P2 iPad 容器详情随窗口宽度切换

接续 [P1 iPad 样板](../../../testing/results/2026-12/2026-12-15-P1-IPAD-SAMPLES.md) 和 [三端界面审计](../../../design/CLAUDE-THREE-PLATFORM-P1-AUDIT.md)。基于 `/Users/lagransun/workspace/Nastart` 当前完整工作树和 `9f6f095c`，使用离线 37 项容器夹具及中段 `jellyfin`。使用 iPad A16／iOS 26.5 模拟器，在同一应用进程内从 1180 × 820 pt 横屏切到 820 × 1180 pt 竖屏再切回。这个动作复现视口跨过 900 pt 列断点，系统双 App 分屏留给真机。

## 基线与源码

- 修复前右栏打开 `jellyfin` 后，820 pt 竖屏会显示同一容器的单列详情。转回 1180 pt 时导航标题仍为 `jellyfin`，画面仍显示整页详情，左栏和右栏关闭入口未恢复。基线测试在这一步失败，保留原图。
- [DeviceStatusViews.swift](../../../../ios/Nastart/Nastart/Features/Devices/DeviceStatusViews.swift) 区分宽度变化和用户 Back。布局变化时在内嵌详情与窄窗原生详情之间切换，沿用当前容器 ID。用户主动关闭或返回时才清理当前详情，并沿用选中项的回焦请求。继续使用原列表实例。
- [OfflineMediaUITests.swift](../../../../ios/Nastart/NastartUITests/OfflineMediaUITests.swift) 覆盖不关闭详情即可横竖屏往返，以及回到两栏后主动关闭详情。记录容器、选中、相对列表上沿的行坐标。

## 原机待验

待 Muse 获准开窗后，用最新完整工作树与可验签包核对 iPad 现装身份。已有授权容器列表任选一个已滚过首屏的项目并开详情，让系统双 App 分屏跨过两栏断点，再恢复原窗宽。分别记录原容器、详情、左列选中及原行坐标。需要核原生 VoiceOver 时，独立记录详情随换宽和返回原项时实际朗读与焦点。若失败，回传设备、系统、包哈希、窗口宽度、容器名、操作步骤和脱敏原图。
