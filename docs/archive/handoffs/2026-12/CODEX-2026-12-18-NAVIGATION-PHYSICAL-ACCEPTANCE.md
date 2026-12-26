# 导航真机验收与签名包

2026-12-18 CST。完整工作树 HEAD 为 840cbbfa85097fcba68008309717a32892939b79。导航补丁 SHA-256 为 40ecfee5312d5b1ba5bde269197e7e696e77086d18c658729f973bc9eb69adee，反向检查及逐文件输入 SHA 校验通过。工作树已含导航，本次仅做核验。签名前后完整输入清单一致，SHA-256 为 bf454921244dd3c82ee12483704e81023165180201cb715772a29f216fa08ca5。前批模拟器见[导航交接](CODEX-2026-12-18-NAVIGATION-CONSISTENCY.md)。

| 平台 | 签名完成与主程序 SHA-256 | 本机包相对路径 |
| --- | --- | --- |
| iOS Debug | 14:17:43，19d2a5828836b185f7b8a442b40ae8f344bc150931fac2e195f18d085d501569 | cached-ios/DD/Build/Products/Debug-iphoneos/Nastart.app |
| tvOS Debug | 14:17:15，e30bc5bd7833330598318770c021fc292e65cafde6321d294a479b6c92ec82ce | cached-tvos/DD/Build/Products/Debug-appletvos/NastartTV.app |

证据根目录为 ~/Library/Application Support/Nastart/DebugEvidence/2026-12-18-navigation-device-acceptance/。两包均通过严格深度验签，原描述文件分别覆盖现场 iPhone 13、iPad A16 和 Apple TV。完整构建时间、签名身份与输入清单在两个 cached-* 目录。版本均为 0.1.0 (1)。截图、AX、原始设备标识及偏好保留在本机。

| 设备 | 安装身份与窗口 | 真机结论 |
| --- | --- | --- |
| iPhone 13，iPhone14,5，iOS 16.3.1，USB 配对 | 14:18:39–14:18:56 同签名保数据覆装。安装代理回执 Success，首次启动前 48 项偏好文件字节一致。续跑确认安装路径、签名者、标识和描述文件仍与回执一致。 | 真实入口搜索原生 Back 和根页取消通过。DSM 浏览器容器关闭返回服务详情通过。WDA 下拉尝试后保留串流草稿，显式取消退出，未提交该地址。真实设备离线合成队列中「完成」退出编辑而保留队列，「关闭」独立返回播放器。 |
| iPad A16，iPad15,7，iPadOS 27.2.1，USB 配对 | 18:06 时既有 XCTest 进程与 WDA 会话仍在。候选描述文件覆盖。未接管会话或安装。 | 真双 App 分屏待实际操作。 |
| Apple TV 4K，AppleTV14,1，tvOS 27.2，局域网开发配对 | CoreDevice 为 paired 与 connected，现装 com.changliwen.nastart.tv 为 0.1.0 (1)。只读屏幕通道未取到图，未证独占和现装可执行哈希。未安装。 | 实体遥控返回焦点待现场。 |

DSM 页面初始的页内「后退」确认为禁用。另沿原入口打开 Navidrome 的网页容器，关闭亦回到对应服务详情，补验保存在 phone-history/。两个现场页面均未见可安全触发真实历史的链接，真实历史栈内后退待验。iPhone 验证用 WDA，实体手势和 VoiceOver 实听未验。phone-navigation/ 与 phone-queue/ 含同窗 AX、步骤和实屏。媒体窗口见[Jellyfin 配对复验](CODEX-2026-12-18-IPHONE13-JELLYFIN-PAIRED-RECHECK.md)。
