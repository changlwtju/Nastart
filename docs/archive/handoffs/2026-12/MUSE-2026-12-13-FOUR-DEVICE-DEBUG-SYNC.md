# 同源 Debug 四端同步回执

北京时间 2026-12-13 02:16–02:21。基底 `9f6f095ceeb536ad1a2071d2000c45e148f57093` 加当前完整工作树。与 [本地构建交接](CODEX-2026-12-13-FOUR-DEVICE-BUILD-SYNC.md) 的跟踪应用输入 `dc2dc8e5…` 及 19 个未跟踪应用输入 `6d43dd6e…` 均一致；重新核对两个既有 arm64 Debug 无签名产物的主程序及 TV Debug dylib 哈希，未重编。用同一 iOS 描述文件覆盖三台设备，独立签 tvOS Debug。签名包均严格深度验签及包内主程序哈希一致；tvOS 内嵌非系统 @rpath 库检查通过。iOS 描述文件至 12-15 18:57:45，tvOS Debug 至 12-14 10:06:33。未改源码、签名配置、证书策略或 tvOS Release CloudKit 门槛。

| 平台 | 产物 | SHA-256 |
| --- | --- | --- |
| iOS Debug | ZIP | `4be29b85be7dfa2dac1ddf1651bd9015178b81115b6c2417dfebb8e0ce138832` |
| iOS Debug | 主程序 | `c1f6567fbdfe3d57e0df2750c54c9b94392bfe69a2878a27061f97aad8573e47` |
| iOS Debug | iPhone 18 的 Wi-Fi 安装 IPA（同一签名主程序） | `0e73d4a91e538588e5c27d84ea13f3439a437b8866c2e5a5bc17408a1a08341e` |
| tvOS Debug | ZIP | `6875dab49fac3275e986222f4405b7d655048d08e17dd7aaec20989a17e0c784` |
| tvOS Debug | 主程序 | `023dfae301530d10e782dc245b6bbba3d739b5fd4214e54b1aa115b06d95b006` |
| tvOS Debug | Debug dylib | `11bf9e9cdcc00bdb8ea236a8af59ef279fbebe3138f6fe239048e824a64691c0` |

## 真机

- **iPhone 13**（iPhone14,5 / iOS 16.3.1 / 20D67，USB）：02:18:37 保数据覆盖明确 InstallComplete，安装路径标识 `6C785F71… → 494F09B2…`。02:18:39 无参数启动，实屏到新启动台。48 个偏好键仅诊断环更新。
- **iPad A16**（iPad15,7 / iPadOS 27.2.1 / 24B156，USB）：02:18:13 覆装与普通启动，安装路径标识 `B89873DE… → 154C1A6E…`，实屏到新启动台及栈列分栏。38 个偏好键，覆装和启动后整文件字节一致。
- **iPhone 18 Pro Max**（iPhone19,7 / iOS 27.0 / 24A8428，既有无线连接）：CoreDevice 预检 4016，改走 Bonjour 当前广播和原配对鉴权，未重配。安装前读偏好、确认目标、核原现装包；02:19:58 保数据 Install Complete，安装路径标识 `E7F6DA07… → 355B62C4…`，无参数/空环境 DVT 启动已确认。覆装后 42 个偏好键逐值一致；启动后仅诊断环与两项 StoreKit 自动检查时间变更。原保存 DSM 域名及显式端口均未变；新进程记录的 Nastart DSM 和 FileStation 登录目标的脱敏主机及显式端口均匹配，登录成功且会话发布。未采集该手机屏幕。
- **Apple TV 4K 三代**（AppleTV14,1）：已有配对仍在，CoreDevice 无法取得可信连接及电源断言，现装查询返回 `com.apple.dt.CoreDeviceError 4016 (0xFB0)`。外接屏亮起尚未确认，未发安装命令，未采首页实屏。签名候选及内嵌库已经核验，亮屏且现装查询恢复后只补此台；不重配、不用模拟器启动替代实屏。

### Apple TV 唤醒后复查（02:22 北京时间）

用户已唤醒电视。Mac 仍显示 AppleTV14,1 / tvOS 27.2 的既有配对记录，但现装查询继续在安装前返回 `CoreDevice 4016 (0xFB0)`，Xcode 设备清单标记离线，原生 RSD 申请按目标标识返回 DeviceNotFound。签名包及三项哈希重新核对均通过；未发安装命令、未重配。下一步在电视打开「设置 → 遥控器与设备 → 遥控器 App 与设备」以便发现后，用既有连接再核现装身份。
