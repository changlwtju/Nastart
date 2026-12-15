# Apple TV Debug `6d74cd99…` 部署与四端对齐记录（2026-12-08）

依据 [MUSE-2026-12-08-TV-DUAL-ROUTE-DEBUG-DEPLOYMENT.md](MUSE-2026-12-08-TV-DUAL-ROUTE-DEBUG-DEPLOYMENT.md)，仅登记 Apple TV 同源 Debug 部署回执与四端约束，**不改产品代码、不标记 Home/Back 实声、遥控焦点或停播策略已验**。

## 1. Apple TV 4K 部署身份与边界

- **设备**：`Apple TV 4K` 三代（`AppleTV14,1`，`00008110-000235903E99801E`，`tvOS 27.2 / 24K122`），覆盖有效 Debug 描述文件至 **2026-12-14 北京时间 10:06:33**。
- **同源 Debug 产物**：于 `19:13:24–19:13:48` 基于 HEAD `9f6f095c…` + 当前完整工作树构建，签名 ZIP `65eac4a996e75753876e9b924cfa2453a01680c702727d9a463f6b16735c03`、签名主程序 `6d74cd9975a76280a13a4e04032fc6ee0f5678c4211918d1f39c0200d819e5f4`、签名 Debug dylib `b08da0f378b8df137d763e8ebd4e46816dbabc15ad447aaa1e6fe7fd7ec098b8`。
- **保数据覆装与核对**：不卸载覆盖 `b1ef3039…`，无参数普通启动捕获 `3840×2160` 启动台且 DSM 在线；覆装前、覆装后、普通启动后 `22` 键偏好 plist 整文件三方字节一致。
- **严禁误标项**：含 `UIBackgroundModes=audio` 与启动台截屏均不证明外接 HDMI 亮屏、人工操作遥控、后台实声、Home/Back 30 秒出声或停播策略已验；TV Release 继续要求有效 CloudKit 描述文件。

## 2. iOS 保持与后续联测方式

- **iOS 未重签/未覆装**：`iPhone 13` 与 `iPad A16`（仅局域网识别、本窗无 USB 触控）保持 `b7307389…`；`iPhone 18 Pro Max`（`98fd6e99…`）**保持 Device Hub 取消配对状态，不重新配对、不采集屏幕**，原 DSM 域名与显式端口未触碰。CarPlay 保持禁用。
- **Navidrome 跨端联测**：可在不重新配对 iPhone 18 的前提下，通过**手机本机手动操作配合 iPad**完成 Navidrome 双向写入、实时刷新与测试星标跨端正例验证；**4 首仅 1 张有效图**负对照继续要求逐图核验并证明四首仅一图有效，不以旧缺陷回执替代；独立近距实声、断连、来电、VoiceOver、TV 实体遥控与 Home/Back 实声继续由 Muse 现场补证。
