# Nastart Audio Station 真机部署与验收 · 2026-12-06（北京时间）

## 源码与产物

- `/Users/lagransun/workspace/Nastart`，`main@9f6f095ceeb536ad1a2071d2000c45e148f57093` 加完整工作树。签装前 tracked diff SHA-256 `c940c60d7ce5155757f45dc59d82b74f87170cd987321c4fd4ff311528cf17f3`；未跟踪文件哈希清单 SHA-256 `fe65e54188e001963b63ee3176589b4dfbed43f8f88928a11ea58cd142e4e420`。未清理或回退源码。
- iOS、tvOS arm64 无签名 Release 直接核对交接产物（`404e933a…` 和 `f25f7adbf…`）且无更新的源码文件。iOS Release 支持 iOS 16.0。签名链、深度验证和 profile 设备覆盖通过。iOS profile 12 月 8 日 10:12:36 到期，tvOS 10:08:15 到期。
- iOS 签名 ZIP：`43cfe1ce1261c1ff90aadc46e46caeb60494f35fdb85af3ac1a3a834f1fb52a6`。
- iOS 主程序：`f966b6c5d33d271ebb2286b9751ec46f78e225addef54f762ce910782193b07e`。
- iPhone 13 实际安装 IPA：`578c3b2ebccf48437c242c84a318844cd0866b9b94c5ac909898653238be9b45`，其主程序与 ZIP 主程序逐字节一致。
- tvOS Release（安装后启动失败）ZIP：`c7b1fc1f05716e9781025d8e3d3e7cfd01b984516844568c7592c96a794005e5`；主程序：`b24d0378799e09a55288d86259d1476c34e4d5b48ff6b72cced0dc183eb49e78`。
- iOS 签名包和校验单：`/tmp/nastart-song-actions.xnvaTR/signed-ios-final/`。tvOS Release 签名包和校验单：`/tmp/nastart-song-actions.xnvaTR/signed-tv-final/`。

## 设备与数据

| 设备 | UDID | 系统 | 安装 / 无参数启动 |
|---|---|---|---|
| iPhone 13（iPhone14,5） | `00008110-001E543122E0401E` | iOS 16.3.1（20D67），USB | 17:29:56 安装成功，17:29:58 PID 37160，之后冷启动 PID 37175 |
| iPhone 18 Pro Max（iPhone19,7） | `00008160-001468D401A0000A` | iOS 27.0（24A8428），网络 | 17:30:05 安装成功，17:30:08 PID 66278，看到 Audio Station |
| iPad（A16，iPad15,7） | `00008120-000865400C920032` | iPadOS 26.6（23G71），原生调试链路 | 17:30:11 安装成功，17:30:13 PID 1081 |
| Apple TV 4K 第三代（AppleTV14,1） | `00008110-000235903E99801E` | tvOS 27.2（24K122），局域网 | 17:34:52 通过新安装路径确认 Release 已换包，启动 PID 9046、9053 均闪退 |

三台移动端及 TV 首次安装和启动前后的偏好文件均逐字节相同；未修改 iPhone 18 保存的配置，也未把 DSM 地址切换为内网 IP。未在当前会话单独抓取实际 DSM 请求路由，不把偏好对比当作实际路由的证明。无卸载、清数据或 NAS 设置修改。

## 实机功能证据

- 目录：iPhone 13 和 iPad 在「曲库 → 文件夹」各见两条真实 `music`，两个根项目分别双点（同坐标，两次接触间隔 80 ms），未滚出重复的同名路径，也未跳到「专辑」页，「全部目录」正常回根。**iPhone 13 第二项双点发生二次下钻**：x=195、y≈195，落点 `全部目录 → music → 周杰伦[2000-2022]录音室专辑+EP合集`，下方显示专辑子目录。iPad 条件相同但不同坐标，只进 `全部目录 → music`。该真子目录不是循环；待验证输入是否落到了刚替换的下一层第一行。两个服务端路径对应关系来自交接，未重复查询 NAS 标识。
- 首页：iPhone 13、iPad 均见「我的专辑 · 查看全部」，点击直达 20 张专辑；未见旧两卡、发现彩边或强制居中。18 pt / 380 ms 短拖只有轻微位置变化（两端分别约 8 pt、7 pt），不进详情；快拨和反拨均改变可见卡片且保持首页。当前内容没有纵向溢出，纵拖未改变位置，不能判定长页交接通过。未把 WDA 的无障碍树当作实际 VoiceOver 顺序或激活结果。
- 封面：iPhone 13、iPad 的《哎呦，不错哦》（含《阳明山》曲目）、《七里香》《十一月的肖邦》三张专辑详情均见真实封面。iPhone 13 真冷启动后《哎呦，不错哦》首页/详情仍见图，《阳明山》播放器从 00:02 推进到 00:05。当前 Release 的 AudioStationArtwork 取图跟踪由 `#if DEBUG` 隔离，不以显示正常推断 HTTP 码、原始像素或磁盘命中；其余专辑未单独做冷启动来源确认。
- 歌曲操作：iPad 的《阳明山》行菜单实际显示「喜欢（仅本机收藏）」与「加入歌单…」，歌单选择器显示「暂无可编辑的普通歌单（系统预设、共享或智能歌单不可写入）」。实际将本机喜欢开启再取消，回读文案恢复。未写入任何真实歌单，未切账号。iPhone 18 前台实屏只读核到「更多播放控制」的两项入口和本机作用域说明，没有接管操作。真实写入、刷新、去重、跨账号拒绝仍待隔离测试账号和可写歌单。
- TV Release 两个崩溃同一 Mach-O UUID `4e88c7fc-cead-3cd2-8638-44154f389e14`，`EXC_BREAKPOINT / SIGTRAP`，线程 0 顶层四帧 CloudKit，随后 `TVCloudSyncStore.forCurrentInstallation()` → `NastartTVApplicationContent._serviceSync`。Release 编译定义 `NASTART_TV_ICLOUD`，本机 development profile 和实签 entitlement 均没有 iCloud 权限；现有 profile 可用于不启用 CloudKit 的 Debug。未改账号或添加无授权 entitlement。TV 实体 Siri Remote、实际出声、首/中/尾和歌曲写入不算已验收。

## Apple TV 恢复与追加实机结果

- tvOS **同一完整源码**以 Debug、arm64、现有开发描述文件完成新构建和验签。17:39:36 保数据覆装成功，新路径证实更新；普通启动 PID **9064** 持续存活，17:40 以原生链路截到 Nastart「存储与媒体」实屏，偏好与本轮最初版本逐字节相同。此包是电视最终现装，Release 闪退不再影响使用。
- 当前电视 Debug ZIP：`daf3555df6a89cc144c787f702bcf01aaf0623be47c6798e5b25006b3399e311`。
- 当前电视主程序：`a4dfefff6ff529782dcb808c6dcc394cc945396b28e7b07ffe683cc049ddaab3`。
- 当前电视 Debug dylib：`9eda9c696a017458b766ac7c5ba262385ddf4350025d9134a69954eadd3f1c5c`。
- 当前电视签名包与清单：`/tmp/nastart-song-actions.xnvaTR/tv-debug/signed-tv-final/`。
- iPad 另以明确的单次导航打开第二个 `music` 的实际合集目录，点 `music` 面包屑返回上一级，再点「全部目录」复见两条根记录，返回路径通过。
- iPhone 13 已停止本轮试听并关闭更多面板。在《阳明山》播放页的「更多播放控制 → 曲目操作」实见「喜欢（仅本机收藏）」和「加入歌单…」及本机说明。本轮未对任何真实歌单执行写入、删除、账号切换，也未更改连接或证书策略。

下一窗：修复 iPhone 13 同坐标快双点造成跨目录二次落点；Release 验签流程先核实 iCloud entitlement 与 profile 相容并加入无参数首启动门槛；再用实体 Siri Remote 和同窗实声录像补齐电视播放，并用隔离测试账号/歌单验证跨端写入。
