# 四端同源 Debug 构建与更新

用户要求把 iPhone 18 和 Apple TV 纳入本轮，和 iPhone 13、iPad A16 同步到同一份源码。接续 [Emby 下拉及启动台两批](CODEX-2026-12-13-EMBY-REFRESH-AND-LAUNCHPAD-ROOTS.md)。iPhone 和 iPad 使用 iOS 工程，Apple TV 使用独立的 NastartTV 工程。

## 上次记录与设备窗口

| 设备 | 既有回执 | 本轮接续 |
| --- | --- | --- |
| iPhone 13／iPad A16 | 同签 Debug `bb44d90d…` 已保数据部署并普通启动 | 签装本轮 iOS Debug，执行两批界面验收 |
| iPhone 18 Pro Max | 上次可核覆装 Debug `e3c66682…` 并普通启动 | 签装本轮 iOS Debug，保留现有配对、账号和原 DSM 域名＋显式端口；分别核对保存地址与实际 DSM 会话端点 |
| Apple TV 4K 三代 | 上次实查 Debug `7af960a2…`，外接屏背光关闭 | 电视亮屏且既有开发连接可用时签装 tvOS Debug，核内嵌库与普通启动；F/R/D 和实体遥控／HDMI 分窗 |

各条为历史设备证据。开窗先刷新身份、系统、连接状态、现装身份和签名覆盖情况。 [iPhone 13／iPad 回执](MUSE-2026-12-12-EMBY-DEBUG-AND-SIMULATOR.md) · [iPhone 18 回执](MUSE-2026-12-09-PX03-PX12-PX15-DEVICE-RECEIPT.md) · [Apple TV 最近实查](MUSE-2026-12-11-IPAD-PX12-DEVICE-OVERLAP.md)

## 构建输入

基底 `9f6f095ceeb536ad1a2071d2000c45e148f57093` 加当前完整工作树。iOS 与 tvOS 工程及共享包的跟踪差异 SHA-256 为 `dc2dc8e5b6f2a6c5995daf7c9b78bfb3298fb1811dc62e263016dd79f9b38de5`，19 个未跟踪应用输入的内容清单 SHA-256 为 `6d43dd6ea163e347c9f6c33e24148000a824531342c202ea4b3ac6de6795acc7`。私有证据目录为 `~/Library/Logs/nastart-four-device-sync.LhIG65/`。

- tvOS arm64 无签名 Debug 在北京时间 2026-12-13 02:09:28 通过构建及内嵌库检查。产物 `TV-unsigned/NastartTV.app`，主程序 `4b3e8eecc16a602a207eeb59b71a16fbdcdc1f70bb720cc8bfb1529caaafe041`，Debug dylib `f4cf9c6041979d5c301adf8d86bc8a1e0a881e1f9716c54b580b88b60649ebb5`。
- iOS arm64 无签名 Debug 在北京时间 2026-12-13 02:10:52 通过构建。产物 `iOS-unsigned/Nastart.app`，主程序 `e42f99dd34cb67a60fc6ce6ad5191a60a14598bc3ea9fec7dc32fb9277c6d0ca`。iOS 和 tvOS 两个产物的 Mach-O 均确认最低系统 16.0。
- iOS 通用 Release 与启动台及 Emby 的既有离线验证见[实现交接](CODEX-2026-12-13-EMBY-REFRESH-AND-LAUNCHPAD-ROOTS.md)。

## 电视模拟器结果

- tvOS 27.2 空白 Apple TV 4K 模拟器的普通启动通过，DSM 登录控件可聚焦，未输入真实账号。
- 无签名测试出现 Navidrome 夹具会话未保存，导致一个用例五条断言失败。用系统仅供模拟器的临时签名复跑，该用例通过。临时签名不用于任何真机包。
- 同一模拟器签名配置下，全量 129 项中 128 项通过。ISO 播放中换轨的延迟供包用例观测 0.470 秒，高于原 0.450 秒上限；同配置单项复跑通过。普通启动 UI 测试再次通过。保留全量原始结果和原阈值，ISO 时序留待既有现场验收。

## Muse 同步清单

1. 从当前完整工作树签装 iOS Debug，覆盖 iPhone 13、iPad A16、iPhone 18。按现有描述文件覆盖范围签名，分别核验安装身份和 SHA-256，保留数据并无参数启动。iPhone 18 使用既有配对，只在授权的设备窗口核对原保存域名＋端口、实际 DSM 会话端点、偏好和普通启动。原始地址与凭据保存在私有证据目录。
2. 用相同源码输入构建独立的 tvOS arm64 Debug。核对有效 tvOS 签名与内嵌库，电视亮屏且既有开发连接可用后保数据覆装，无参数启动到实屏首页。保留 Release CloudKit 门槛。
3. 逐台记录型号、系统、当前连接、构建输入、签名配置、包和可执行文件哈希、覆盖及启动实证。设备不可达或签名受阻时记录对应关口和脱敏错误码。电视 F/R/D、遥控／HDMI 与 AirPlay 收音出画各自沿用原验收窗。
