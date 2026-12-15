# 栈列筛选入口与 Plex 长剧分页

接续 [栈列真机回执](MUSE-2026-12-13-STACKED-RESOURCE-PALETTE-DEVICE.md) 与 [媒体库补齐计划](../../../project/MASTER-OPTIMIZATION-WORK-PLAN-2026-12-02.md)。上一签名包 `1f1f59a4…` 的连续资源细条、主题预览、浅暗和 iPad 实际窄窗证据沿用。此前筛选与分组恢复已有真机证据。

- 「需关注」与「显示全部服务」改成服务分组标题右侧的陶土色文字操作，保留 44 pt 点击高度和辅助功能标识。大字号仍按可用宽度换行。过滤规则和组状态沿用。
- iOS 播放器的 Plex 全剧列表按服务端分页读取。Apple TV 的 Plex 剧集目录及同级播放队列也使用完整目录。共享客户端接受响应正文或头部的窗口和总量，用原始条目数推进偏移后按条目标识去重。空页结束未知总量的列表，服务器明确回退到旧偏移时报出无效响应。选集列表经独立任务加载，iOS 过期会话的结果不发布。认证、证书策略、播放与换流预算沿用。 [Plex 分页文档](https://developer.plex.tv/pms/#section/Pagination)

## 离线结果

- 隔离 HTTP 的 PlexClientTests 六项通过。新增三项覆盖服务端限页与跨页重复／非分集记录、仅头部给偏移且总量未知，以及明确重复偏移时报错。
- iPhone 13 模拟器上的两个定向界面用例通过，覆盖浅色切换与深色大字号；英文深色大字号实屏确认入口移到标题下方。截图与 XCTest 结果在 `~/Library/Logs/nastart-attention-plex.FGA18w/`。
- 当前完整工作树基于 `9f6f095c`，包含未提交修改。iOS 无签名 Release 09:49:16 完成，主程序 SHA-256 `3d0a2e72706b386d56a31100af7754e411b7eb78949087d919193206a310ab89`，最低系统 iOS 16.0。tvOS 无签名 Debug 09:46:38 完成，主程序 SHA-256 `be967ac89b0e38bf42b546895fd5bf72b74a91af5a9913425e21e6b75298e4b2`、Debug dylib SHA-256 `87eaefc903034f7fd20c3f21f8171aa610db942415a24fe34ece63d24a71f64f`。时间均为北京时间，包在同一私有证据目录。

## Muse 真机接续

签名 Debug `5b6a8226…` 已保数据覆盖 iPhone 13 和 iPad，普通启动、iPhone 13 浅暗文字入口及 iPad 前台窄窗辅助大字号均通过。原生 VoiceOver 聚焦和双击待现场，现装包和此前的资源展示、筛选与分组恢复证据沿用。 [Muse 回执](MUSE-2026-12-13-ATTENTION-LINK-AND-PLEX-PAGING-DEVICE.md)

Plex 取独立已授权长剧。保留旧首个响应的实际页窗口与条目标识，确认目标集在该响应之后，再取 iPhone／iPad 目标集与首帧。Apple TV 的 CoreDevice 4016 发生在读取现装身份阶段，签名候选尚未派装。待既有链路恢复，再按现装和有效签名核对执行，实测实体遥控可达后续条目及同级下一集。iPhone 18 沿用原配对及原 DSM 域名＋显式端口，签名、证书、NAS 数据和电视 Release CloudKit 边界沿用。
