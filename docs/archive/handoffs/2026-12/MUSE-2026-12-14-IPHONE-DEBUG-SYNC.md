# iPhone 13／iPhone 18 同步 Debug 回执（2026-12-14）

基于 HEAD `9f6f095ceeb536ad1a2071d2000c45e148f57093`＋完整工作树重新构建 iOS arm64 Debug，Xcode 27.2，BUILD SUCCEEDED。构建快照 diff `d0eb2d1d6467b3c56dd4c4affa2c3141e8deaeae44f0c1a78066bfe75fcb8ff7`、未跟踪文件清单校验 `8f9fc8e082f40a4a31fd92e5a218a088b990172bce3f1a4e3dde69512ae81175`。签名前核对最新差异：并行变化仅在 tvOS 条件编译分支及 tvOS 测试，不影响本 iOS 产物。签名描述文件覆盖两台 iPhone，有效至北京时间 12-15 18:57:45。

- ZIP SHA-256 `b52333aae218b4b4cd24e9978c4c7c33e8bccb9513322bdfe4204954f4fb1093`；主程序 SHA-256 `987889d1544554e20297917de7aea8a955a5bba98db040c05a5bf299704ba848`。
- iPhone 13（iOS 16.3.1／20D67）：USB 核对现装身份、保数据覆盖成功，07:15 普通无参数启动。覆装与首次启动均保留 48 个偏好键，仅诊断记录 `diagnostics.entries.v1` 变化；未声称偏好整文件字节一致。
- iPhone 18 Pro Max：USB 发现但开发连接未获信任，`Invalid HostID (-21)`、`not paired with this host`。未安装、未重配、未碰原 DSM 域名及显式端口，等设备端信任后复验；不是签名覆盖问题。未改产品源码，未操作 iPad、Apple TV 或 NAS。

## iPhone 18 补装完成

用户在手机上解锁并完成 USB 信任；验证通过后，iPhone 18 Pro Max（iOS 27.0／24A8428）保数据覆盖同一 ZIP，App 路径 `2A3D8879→DA00DEBC`，北京时间 07:16:56 无参数启动。42 项偏好整个 plist 在覆装及启动后均逐字节一致，保存的 DSM 原域名和显式端口未变；未另测 DSM 实际联机路线。两台均已完成，未重新签名或触碰其他设备。
