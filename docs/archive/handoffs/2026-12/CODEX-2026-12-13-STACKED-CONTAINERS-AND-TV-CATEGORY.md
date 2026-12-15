# 栈列容器目录与电视启动台分类

接 [首批真机回执](MUSE-2026-12-13-STACKED-APP-LAYOUT-BATCH-1-DEVICE.md) 和 [全 App 布局评审](../../../design/STACKED-APP-LAYOUT-REVIEW.md)。iPhone 13、iPad A16 与 Apple TV 已保数据装首批同源 Debug。iPhone 13 窄屏文件、真实 Audio Station 专辑和外观这三条实机证据沿用。iPad 的真实窄窗、辅助大字号、原生 VoiceOver 以及 Apple TV 的实体遥控待独立窗口。

## 电视启动台短分类

真机 tvOS 27.2 深色、现有 Debug Plus、栈列的「收藏」两字被分成两行。固定左栏内，原行的图标、水平边距、组内间距、计数和选中勾同时占宽，选中时标签更容易变窄。本批收紧行内空隙，为图标和勾选明确列宽，计数按文字宽度保留，标签优先占剩余列并允许长文字自然换行。勾选槽在未选中时保持同宽。类别按钮、选中语义、进入详情和返回焦点继续走原路径，样式作用于栈列。

## 第二批先迁移一条路径

| 入口 | 目录 | 详情及返回 |
| --- | --- | --- |
| iPhone／iPad「设备 → 容器」 | 共用栈列外沿、分组行及稳定容器标识 | 窄窗沿原路径进入详情，宽窗在同屏展示原容器信息、CPU／内存、端口和既有操作说明。关闭回原行，收窄时已选容器交给单列导航 |
| Apple TV「设备 → Docker 容器」 | 保留原读取、筛选、计数、刷新和空态。栈列按类别排列容器行，文字展示状态，勾选标出当前对象 | 左侧目录留在原位，右侧重用既有详情的状态、镜像、公开端口、脱敏指纹和合格动作。信息与动作分组，详情末尾的指纹可通过遥控聚焦。按返回先关详情并回原容器，再回设备的 Docker 容器入口 |

本批迁移状态只覆盖容器目录与容器详情。服务资源和套件目录、网络与证书、Agent、事项详情及表单、其他来源目录、影视与播放器附属面板仍按评审分批。清流和流光继续走原分支。

## 本机证据

从 `9f6f095ceeb5` 加完整未提交工作树构建。日志、无签名产物、隔离夹具用例和脱敏抓屏保存在本机 `/Users/lagransun/Library/Logs/nastart-stacked-containers.8rSJaW`。真实 NAS 与播放沿用首批回执。

| 通用设备构建 | 产物（相对于本机证据目录） | 二进制 SHA-256 |
| --- | --- | --- |
| iOS arm64 无签名 Debug，21:27:19 北京时间，最低 iOS 16.0 | `iOS-unsigned/Nastart.app` | 主程序 `b5754ea26c6d4c2641d1acc7182e344e698e301c2aff444b2a7c20b8ed4118c4` |
| tvOS arm64 无签名 Debug，21:28:30 北京时间，内嵌依赖核对通过 | `TV-unsigned/NastartTV.app` | 主程序 `a9ca0ae58cbea5a56c9db3002682253088365472d30d7cd31b967513195ab195`；Debug dylib `eef3148ba14b2ddbf0e76f59fac3b87b49cf0ea6127af35060d75f2d6a477026` |

| 定向用例 | 结果与证据 |
| --- | --- |
| Apple TV 4K 三代模拟器，tvOS 27.2 深色 | `testStackedLaunchpadFavoritesFitsWithCountAndSelection` 通过。选中栏内「收藏」、两位数 12 和勾选同排，控件保留选中语义。`screens/tv-favorites.png` |
| iPhone 13 模拟器，iOS 26.5 | `testStackedContainerDirectoryReturnsToOriginalRow` 通过。窄屏逐级进详情、原生返回回到原容器。`screens/iphone-container.png` |
| iPad A16 模拟器，iPadOS 27.0 | 同一容器目录用例通过。宽窗同时显示目录、选中项与详情，关闭后原行可点。`screens/ipad-container.png` |
| Apple TV 4K 三代模拟器，tvOS 27.2 | `testStackedContainersOpensDetailsAndReturnsToSourceRow` 通过。打开非首行，核容器信息、端口和紧凑媒体入口，左右切栏，向下聚焦指纹正文，再两次返回到原容器、设备入口。`screens/tv-container.png` |

## Muse 真机接续

从当前工作树核对目标及现装身份，验两端新签 Debug 后按需保数据覆盖与普通启动。先在 Apple TV 27.2 深色、原 Debug Plus、栈列核「收藏」单行与实际计数及勾选。随后用原配对和实体 Siri Remote 打开设备的 Docker 容器，确认左右切栏、末尾指纹可读、按返回回到原容器，再返回设备根页。iPhone 窄屏用原入口逐级打开一个容器，iPad 宽窗取同屏目录和详情，实测前台窄窗收放后回原行。另补辅助大字号、原生 VoiceOver 和主题对照。已有 iPhone 13 窄屏三条路径沿用。

异常回传设备系统、签名包哈希、实际窗宽或输出、主题与权益、容器行或分类、操作路径和前后脱敏实屏。现场沿用原端点、账号、配对、证书、签名和用户数据。
