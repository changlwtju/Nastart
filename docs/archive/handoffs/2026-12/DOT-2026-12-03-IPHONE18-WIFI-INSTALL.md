# iPhone 18 Pro Max：Nastart Wi-Fi 覆盖安装

- 2026-12-03 20:43（UTC+08:00）。仅操作 iPhone 18 Pro Max（iPhone19,7，iOS 27.0）。本轮 CoreDevice 重新确认已配对、真实设备和 localNetwork；未操作其他设备。
- HEAD `9f6f095ceeb536ad1a2071d2000c45e148f57093`，包含当时未提交的 iOS 工作树修改；构建前后 iOS 输入摘要一致。Xcode 27.2，Debug arm64，20:42:22 生成可执行文件，本机构建成功。
- Nastart 0.1.0（1），`com.changliwen.nastart`，iPhoneOS。包为 `Nastart.app`。严格递归验签通过，内嵌描述文件的证书、设备覆盖及有效期均已核对。
- 主程序 SHA-256：`785e7a5b94d214c1fe3e0e76f96a91e78e389c042c7ecd02e266786c4994d397`。
- CoreDevice 明确确认覆盖安装成功，随后重新查询手机安装记录。未卸载或清除数据；安装前后应用偏好 39 项完全一致，已保存 DSM 地址未变。
- 无测试参数普通启动成功，重新查询确认新安装路径上的 Nastart 进程存活（PID 53714）。未验首页实屏或播放，也未验证实际 DSM 会话地址。
