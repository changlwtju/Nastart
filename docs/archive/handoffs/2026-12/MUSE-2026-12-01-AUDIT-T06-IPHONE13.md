# Muse 真机验收：T06（自动检测与通知调度）— iPhone 13（2026-12-01）

## 包身份

- 路径：`/Users/lagransun/Library/Logs/Nastart-T06-20261201-t164700/DerivedData/Build/Products/Debug-iphoneos/Nastart.app`
- 源码：`/Users/lagransun/workspace/Nastart` 当前最新（含 T06：A-P1-03 与 A-P1-05 事项部分，及 T05 遗留「访问位置」标题小修），Xcode 26.6 Debug，构建 2026-12-01 16:46–16:47:26，`BUILD SUCCEEDED`
- Nastart SHA-256：`d92ac07a9fe96b6427b2e351b9737b3a64296f0b84841c142a90ca94ef4a1781`（盘上已核）
- Nastart.debug.dylib SHA-256：`529fffb2a7d7e044afcb70ffdd8bba8754d6b45ed530f42a664d7757664943ba`
- codesign --verify --deep --strict 通过；描述文件 a2e036c3-11a9-445b-b4a1-8cf8d2baddfe，到期 2026-12-08 10:12:36
- 旧包：T05 包 e5b520b5

## 设备

- iPhone 13（iPhone14,5），iOS 16.3.1，UDID 00008110-001E543122E0401E，序列号 J9PX6X92NK，USB

## 结果汇总

| 验收项 | 结论 |
|---|---|
| 安装（保留数据覆盖）+ 普通启动 | 通过（ios-deploy 保留数据覆盖安装，未卸载、未清容器；正常启动，启动台原连接完好） |
| 2a B-03 60 秒热态 | 通过（保存 16:58:08，横幅 16:59:08 送达，点横幅落「事项 → 待处理」） |
| 2a B-03 60 秒冷态 | 通过（保存 17:04:18，强退后 17:05:19 主屏横幅送达，点横幅冷启动落「事项 → 待处理」） |
| 2b Debug 15 秒实弹 | 功能通过；**「Debug ·」标记缺失（失败 1）**；首次送达迟到约 77 秒（时延异常，见下） |
| 2c 静音同步 | 通过（开关 0→1，返回列表再重进仍为 1，通知状态变「已静默」） |
| 2c 「下次提醒」日内时间 | **失败 2：只显示日期，无时:分/秒** |
| 2c 延后 1 天 | 通过（未来目标任务上验证：目标 12-21 不变，下次 12-07→12-08；当日目标任务因代码 cap 于目标日期，日期不变，符合 F2 单元测试的未来目标场景） |
| 3 A-P1-03 自动巡检 | 通过（17:14 运行：证书 状态正常 64 天、域名 已配置、服务 状态正常；待处理无新增、无重复；Snooze 保留，下次仍为 12-08，未被清回 nil） |
| 4 「访问位置」标题小修 | **失败 3：添加 NAS 表单中无「访问位置」标题，AX 无 connect.accessLocation** |

## 三个失败项（需向 Gemini 反馈）

### 失败 1——「Debug ·」标记未呈现（步骤 2b）

- 复现：事项 → 监测项，按钮可见文本为「测试本地通知（15 秒后送达）」，全 AX 树 `grep -c "Debug"` = 0（两次 dump 一致）。
- 源码 TasksView.swift:145 字面量确为 `Label("Debug · 测试本地通知（15 秒后送达）", systemImage: "bell.badge")`；dylib 可检出完整字面量；Debug 配置 `SWIFT_ACTIVE_COMPILATION_CONDITIONS = "DEBUG NASTART_NO_ICLOUD"`、`DEBUG=1`；内置 zh-Hans/en Localizable.strings 均无该 key 映射。初步判断为运行时文案解析问题（建议改 `Text(verbatim:)` 或查 LocalizedStringKey 解析），非构建过期。
- 证据：shot13_t06_30_after_detect.png、shot13_t06_36_banner_debug2.png（横幅与按钮均无 Debug 字样）。
- **注意：同包 iPad 轮该入口明确显示「Debug ·」标记**，两台表现不一致，须定位根因（同包、不同系统：13 为 iOS 16.3.1，iPad 为 iPadOS 26.6）。

### 失败 2——「下次提醒」不显示日内时间（步骤 2c）

- 复现：任意提醒详情页，「下次提醒」AX 完整 label 仅为「下次提醒, 2026年12月1日」（已触发 #1、未触发 #2、未来目标 #3 均如此）。
- 源码 TasksView.swift:560 确用 `ReminderDateSelectionHelper.formattedReminderTimestamp(nextReminderAt)`（:845 起 dateStyle=.medium，timeStyle 按秒数非零取 .medium 否则 .short，理论上必含时间）；构建日志证实 TasksView.swift 于 16:47 编译进本包。根因待 Gemini 定位。
- 证据：shot13_t06_22_snoozed.png、shot13_t06_28_detail3.png、shot13_t06_29_snoozed3.png、AX dump /tmp/wda13_src_t06_22.xml 等。
- **注意：同包 iPad 轮详情页显示具体时间含秒（16:56:27）**，两台表现不一致，须定位根因。

### 失败 3——「访问位置」标题仍缺失（步骤 4，T05 遗留小修未生效）

- 复现：启动台 → 添加 → 添加 NAS（不保存）。表单「NAS 地址」分组下只有「局域网发现」行与「内网 / 外网」分段选择器，分段上方无任何标题文本；AX 树无 "访问位置"，`grep -c "connect.accessLocation"` = 0。与 T05 iPad 轮的缺失现象相同。
- 证据：shot13_t06_43_accessloc.png、AX dump /tmp/wda13_src_t06_43.xml。表单已点取消退出，未保存、未新建连接。
- **注意：同包 iPad 轮该标题可见且 AX 可检出 `connect.accessLocation`**，两台表现不一致，须定位根因。

## 时延异常（非硬失败，供参考）

- Debug 15 秒通知：第一次点按 17:15:56，横幅约 17:17:28 才出现（约 77 秒迟到，17:16:57 截图确认当时无横幅）；第二次点按 17:17:22 的通知按时送达（通知中心 17:18 显示「1 分钟前」）。两次横幅文案均正确（标题「测试本地通知送达」/副标题「预计 15 秒后弹出 · 点击横幅应跳转「待处理」」），点横幅均正确落「事项 → 待处理」。60 秒证书提醒两次均准时（60 秒/61 秒），故通知通道本身正常，首次 Debug 迟到疑似系统侧延迟或首次调度竞态，待观察。

## 新发现（非失败，供 Gemini 确认）

- **日历周日不可选**：新建提醒的日历网格中周日均无按钮（12 月 6/13/20/27 日、2 月 7 日均缺失），只能选周一至周六。提醒 #3 因此改用目标 2026-12-21（周一）。

## 恢复原状

- 5 个测试任务全删（待处理 4 个＋历史 1 个）；待处理为空；历史仅剩 3 条真实既存条目，未动任何真实任务/连接；添加 NAS 表单点取消退出，未保存。
- 提醒 #1 曾被误点「标记完成」（17:01，坐标估算误触），后由左滑删除从历史清除。
- 通知中心仍留有一条第二次 Debug 测试通知（未点，会自然过期）；另有一条用户自己的系统通知未动。
- 未改 NAS/VPN；未动 iPhone 18；未读任何真实密码/凭据明文。

## 证据

Mac：`/Users/lagransun/Library/Application Support/Nastart/DebugEvidence/2026-12-01-audit/`，截图前缀 `shot13_t06_`：01 启动台、03–10 热态横幅与落地、14–16 冷态、19–21 静音同步、22 延后（当日目标）、23–29 提醒 #3 新建/延后（F2）、30 自动巡检后、32–38 Debug 15 秒（32 基线、33 首次无横幅、36 横幅、37 落地、38 通知中心）、39–43 访问位置、44–52 清理与最终状态。

## 测试基建备注（非产品问题）

- WDA 焦点问题：通知中心下滑/上滑后 WDA 点按失灵（标签栏与列表行均无响应），`activateApp`（POST /wda/apps/activate）后恢复。
- Mac 侧 Homebrew python 已升至 3.15，PIL 丢失，轮询脚本须改用 `/usr/bin/python3`（系统 Python 含 PIL）。scp 大文件多次因代理 BlockingIOError 截断，改传 Mac 侧转的 JPEG 后成功。
