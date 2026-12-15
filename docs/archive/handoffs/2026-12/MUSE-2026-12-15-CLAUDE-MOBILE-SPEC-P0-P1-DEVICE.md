# Claude 移动端规范 P0／P1：Debug 保数据装机回执

2026-12-15 北京时间。承接 [离线交接](GEMINI-2026-12-15-CLAUDE-MOBILE-SPEC-P0-P1.md) 与 [真机操作规范](../../../development/PHYSICAL-DEVICE-REMOTE-CONTROL.md)。仅构建和验收，未改产品源码、NAS、账号、端点、凭据、证书、配对、Plus、CarPlay 或播放状态机。Apple TV 仍按原 Debug 策略签名，未改 Release CloudKit 门槛。

## 构建输入与验签

HEAD `9f6f095ceeb536ad1a2071d2000c45e148f57093`，使用全部未提交输入：
- Tracked binary diff SHA-256：`d8ebc732d39cf0ac9778a5c18a20de5a7cd7099c964f1a388eae7f41de228611`。
- 未跟踪文件内容哈希清单 SHA-256：`71adbb5dab51bfe9185598d5fc890496b8580d134e0a69685af194c8917ef019`。
- 构建前取快照，签装前重核同一 diff 与未跟踪清单。此次新增回执不属于构建输入。

| 产物 | 构建与有效描述文件 | 签名主程序 SHA-256 | 签名 ZIP SHA-256 |
| --- | --- | --- | --- |
| `ios/signed/Nastart.app` / `Nastart-signed.zip` | `ios/Nastart/Nastart.xcworkspace`／`Nastart`，arm64 iPhoneOS Debug，21:32:23–21:33:15，BUILD SUCCEEDED。开发描述文件 `b3ec9d48-1232-4b02-bc24-883f376a6022`，覆盖本轮两台移动设备，至 12-20 10:03:29。 | `2036d8cb7260624c0a7a27560211c1b74113a58947a799a2ed12f7ff286a94c9` | `e714084b878dd3020d8c7c7e6e33cde692b93e814146e4a9db9ff3d304060836` |
| `tv/signed/NastartTV.app` / `NastartTV-signed.zip` | `tvos/NastartTV/NastartTV.xcodeproj`／`NastartTV`，arm64 AppleTVOS Debug，21:33:01–21:33:42，BUILD SUCCEEDED。描述文件 `a6920b78-a288-470c-8f0d-b453143b79d5`，覆盖目标 Apple TV，至 12-20 10:03:04。 | `81814714d002ad38944e7e324f3581ef1b96db03185baead82cf28fc253c5711` | `3ca314042e9fbf3d0ff810b321be68be028643427ee81b76557776cf75aa121d` |

两端严格递归 codesign 验签、归档可执行文件重算、嵌入描述文件和平台核对均过。电视另核非系统内嵌库齐备，Debug dylib SHA-256 `fff7b1f0c86c437d9657ff6ead812c71613aadd4a832b2af2bb3609135708057`。归档路径相对于本机日志目录 `~/Library/Logs/nastart-mobile-spec-device.Nki5n8/`。原始 plist、完整 UDID 与调试日志只存在本机私有目录。

## 逐台保数据覆盖

| 设备与现场链路 | 旧 → 新装机身份 | 三份偏好与启动 |
| --- | --- | --- |
| iPhone 13（iPhone14,5，iOS 16.3.1，UDID 尾号 E0401E），USB 实查可用 | 原路径 `49CC9AC6…` 对应 `f5d6cfc4999b69a6d61781538c16c803a3bf8d6b51a53a67036a7610fbbe7a74`；安装服务 `InstallComplete`（21:34:13）；新路径 `9037E2B9…`，对应上表 iOS 产物。 | 21:34:15 无参启动，返回 PID 52736。三份均 48 键，**整文件不等**；安装后与启动后各对照安装前，唯一变化为 `diagnostics.entries.v1`，其他用户偏好均相同。 |
| iPad A16（iPad15,7，iPadOS 27.2.1，UDID 尾号 920032），USB／CoreDevice connected，现有配对，已解锁 | 原路径 `288D2A17…` 对应 `f5d6cfc4999b69a6d61781538c16c803a3bf8d6b51a53a67036a7610fbbe7a74`；覆盖 21:34:25，新路径 `9E3FE1B9…`，对应上表 iOS 产物。 | 21:34:26 无参启动，CoreDevice 确认，进程对应新路径；39 键三份逐字节一致。 |
| Apple TV 4K 第三代（AppleTV14,1，tvOS 27.2，UDID 尾号 99801E），既有 CoreDevice 已连接 | 原路径 `2E17F4FF…` 对应 P2 旧主程序 `a2760a13fcae503d0b70f62d3aae1426239001321e667fc5950a8daf460d1b1a`；晚于该包的工作树含既有 tvOS／共享层更新，故重建覆盖，21:34:43 新路径 `D2E57D1A…`。 | 21:34:45 无参启动，CoreDevice 确认，进程对应新路径；22 键三份逐字节一致。 |
| iPhone 18 Pro Max | 用户确认不在家，按最新指示暂停。设备总表显示 unavailable；未对其发起装机、配对、启动或探测现装偏好。 | 不计通过。本轮未复核真实 DSM 会话。前轮身份见 [iPhone 18 装机回执](MUSE-2026-12-15-IPHONE18-DEBUG-SYNC.md)。 |

旧主程序哈希以 fresh 安装路径对应上一份已验签回执，[iPhone 13／iPad 旧回执](MUSE-2026-12-15-SIX-SCREENS-POLISH-DEVICE.md)；新哈希来自签名包实际二进制，并核对安装服务成功、新安装路径、运行回执。常规服务未导出设备 App 主程序，**没有声称在设备上第二次直接重算 SHA-256**。安装、启动及偏好三阶段证据分别保存在 `phone13/`、`pad/`、`tv/`；不以共同 0.1.0/1 代替身份。

## 真机冒烟、缺口与下一步

- **普通启动**：iPad 新路径启动台前台可见，能经「设备 → 文件」读取现有 NAS 共享目录列表；该入口是 DSM 文件列表，不当作指定 SMB 筛选／搜索／详情回程通过。电视在新进程运行时采到 3840×2160 首页（启动台、继续观看及在线状态），不是实体遥控或十尺验收。
- **iPad 连接表单（真机，隔离 DEBUG 故障）**：从欢迎页到「连接 NAS」，以合成域名／账号／密码测试键盘填值；连接失败后字段仍保留，有同页报错和独立重试入口（本轮未实际重试）。提交后的取消触发 iPadOS「保存密码？」原生提示，阻挡了对返回欢迎页的即时断言；未接受、未保存任何密码，不判正常流程已通过。随后独立以恢复失败夹具进入「修复连接」，取消后表单消失并回到原恢复横幅。未人为断开真实 NAS、未让夹具发出真实登录请求。需要复核系统密码提示是否只在夹具出现，以及正常环境下未成功登录就取消的行为；不要为避提示直接关闭正常密码自动填充。
- **证据与收尾**：原始隔离截图和步骤在私有目录 `pad/fixture-connect-failure.png`、`pad/fixture-repair.png`、`pad/p0-connect.log`、`pad/p0-repair.log`；电视原始首页 `tv/ordinary.png` 含媒体封面，仅私存。未传播真实账号、端点、凭据、数据或配对信息。已停止本轮 iPad 测试 Runner，恢复无参启动。隔离抽查结束后的用户偏好与安装前一致；仅诊断与 StoreKit 检查时间自动变动。
- **未验**：真实获准 SMB 筛选、搜索、详情回锚；真实 NAS 失败留表与字段校验完整组合；原生 VoiceOver、iPad 双 App Split View、电视实体 Siri Remote 首焦／Back 与十尺可读。保留现装包续测，除非源码或设备身份已变化。不把普通启动和软件截图当实体验收。
