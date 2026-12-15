# Apple TV Audio Station 大库分页

接续 [T09／T10 媒体库规划](../../../project/MASTER-OPTIMIZATION-WORK-PLAN-2026-12-02.md)。此前 Apple TV 的专辑、歌曲、艺术家和歌单各取一次目录响应，无法继续到后一页。

## 改动

- 电视在四类目录底部提供「加载更多」。[AudioStationClient.swift](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/AudioStationClient.swift) 保留旧数组接口，并给电视提供实际返回行数及总数。下一页按服务端原始页长计算偏移，先推进游标再按现有条目 ID 合并。服务端未返回总数时可继续读到空页。
- [TVAudioStationView.swift](../../../../tvos/NastartTV/Sources/TVAudioStationView.swift) 按目录、筛选词和当前会话管理游标。切回同一目录可继续浏览已载入条目。新搜索或会话变化后的迟到结果丢弃。已知仍有记录时，服务端若提前给出空页或完全重复的页，保留列表及游标供显式重试。
- 选中后页歌曲沿用现有播放队列及起播索引。歌单选择器仍独立回读可写项，其结果不会覆盖已展开的浏览目录。文件夹树和专辑／艺术家／歌单内部的曲目读取继续走各自原入口。

## 构建与离线验证

从 `9f6f095ceeb5` 上的当前完整工作树构建。无签名通用 tvOS Debug 及嵌入库核对通过。iOS 无签名通用 Release 通过，用于核实共享客户端接口兼容性。两端最低系统均为 16.0。安装产物和测试报告保存在本机证据目录 `/Users/lagransun/Library/Logs/nastart-tv-audio-catalog.fsLxPg`。

| 二进制 | 本地构建时间（UTC+8） | SHA-256 |
| --- | --- | --- |
| `TV-unsigned/NastartTV.app/NastartTV` | 2026-12-13 19:34:03 | `656eb613bffc6572f52040ac544837531d1cffa505256f3f999ddda27b8ed346` |
| `TV-unsigned/NastartTV.app/NastartTV.debug.dylib` | 2026-12-13 19:34:03 | `3921af5a8654c6b8e5f5815b8544c672e37ca9451e16e5e6fba542ffb302208b` |
| `iOS-unsigned/Nastart.app/Nastart` | 2026-12-13 19:30:34 | `b002fd97277386fe1c0335d9dbc3811580cc36eff89f36512b01dfd4422f933c` |

- `AudioStationClientTests` 20 项通过。tvOS 两项目录单测通过，覆盖四类目录真实页长游标、异常行与重复项、目录恢复、后页歌曲索引和迟到搜索结果隔离。
- tvOS 27.2 三项界面测试通过。专辑走模拟遥控加载第二页，焦点移到新增条目，打开曲目列表后回原条目。另两项为[同包启动台主题回归](CODEX-2026-12-13-TV-STACKED-LAUNCHPAD-PARITY.md)。首轮只有离线场景重复初始化导致返回时丢失后页，修正场景后按原断言复跑通过。

## Muse 真机接续

从 `/Users/lagransun/workspace/Nastart` 当前完整工作树签 tvOS Debug，核对现装身份及验签后按需保数据覆盖、普通启动。使用授权 Audio Station 库，优先挑一类旧首响应确实装不下的目录，用实体遥控从首批条目进入下一页。核新条目可聚焦、打开后能返回原位置，切换同一筛选的目录再返回仍能见已载入页。若歌曲样本跨页，点后页歌曲，确认当前曲目和下一首符合已加载顺序。必要时补简短搜索，核切换关键词后的列表归属。

异常回传设备系统、签名包哈希、目录类型、脱敏偏移／实际页长／总数、焦点和实屏。已有实体 Siri Remote 展开 DSM 诊断、Mac 逐行及七阶段 JSON 回读证据沿用。遇到自然的同批系统信息超时且共享成功时，再补顶部与文件入口。保留原工作树与设备、签名、证书和 NAS 边界。
