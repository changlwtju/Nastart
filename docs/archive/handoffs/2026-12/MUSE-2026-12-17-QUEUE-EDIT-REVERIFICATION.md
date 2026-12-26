# 2026-12-17 多曲目队列编辑真机复验回执

结论：**全部通过，无失败项。** iPad 横屏主验、iPad 竖屏抽查、iPhone 13 抽查三处，队列时长列在进入编辑前/编辑中/退出编辑后三态位置一致（AX 与像素右沿差均为 0.0pt，判定带 ≤1pt），当前曲目、暂停进度、队列顺序全程保持。交接口径见 `CODEX-2026-12-17-IPAD-OFFLINE-SUITE-FOLLOWUP.md`（队列时长列窗口坐标修正，定点测试编辑前后右沿误差 ≤1pt）。

## 构建与包身份

- 源码：HEAD `840cbbfa85097fcba68008309717a32892939b79` + 全部未提交改动（git status 62 项）；源码指纹 `find ios tvos -name '*.swift' | sort | xargs shasum | shasum`（347 文件）= `7d32221beebe22b69b325ed3492067845996de3fe5a0d575d59ca340bafd80cb`；构建前最新 Swift mtime（`NowPlayingListView.swift`）距构建约 74 分钟，源码静默。
- 队列改动：`NowPlayingListView.swift` 时长列两边缘改用窗口坐标（`viewport.frame(in: .global).maxX - 66` 与 `row.frame(in: .global).minX`），为本轮唯一发布版布局改动；另含 `AppTheme.swift`、`OfflineMediaScene.swift` 的 Debug 夹具与 `OfflineMediaUITests.swift`。
- 构建：2026-12-17 13:49:09–13:50:31 CST，Debug，BUILD SUCCEEDED（rc=0）；包 `~/Library/Developer/Xcode/DerivedData/Nastart-gkhgwmnbjjwztqefkovauifohula/Build/Products/Debug-iphoneos/Nastart.app`（0.1.0/1，`com.changliwen.nastart`）；主程序 SHA-256 `cc1cefd998472f56f19327c6f036a68f8e6e32c8870fe1b36472da79becac800`；CDHash `7fd10eade720a9f0aec83b4d10b415cc1f22684c`；`codesign --verify --deep --strict` rc=0；描述文件 `b3ec9d48` 至 2026-12-20 10:03，含 iPhone 13 / iPad / iPhone 18 三台 UDID。tvOS 本轮未构建未安装。
- 磁盘：构建前可用仅 678MB，按既定 Tier A 清理 DerivedData 并删除本项目已关停模拟器设备 21 台，容器可用回升至 24.3GB 后构建；终局可用 79Gi。A1 监控全程存活（第 2676 次尝试，Out of capacity）。DebugEvidence 与源码未动。

## 逐台覆装与会话核对

已装身份口径沿用上轮验证链：非越狱 iOS 不开放已装 Mach-O 字节回读，以构建包 SHA + codesign 封印预检 → installd 封印校验完成 → installation_proxy SequenceNumber 递增 + bundle Path 变更为据。新包 SHA 与现装 `9f9f526b…` 不同，两台均保数据覆装。

- **iPad A16**（iPad15,7，iPadOS 27.2.1 (24B156)，UDID `00008120-000865400C920032`，USB wired）：devicectl install 13:53:02–13:53:08 rc=0；Seq 1860→1868，bundle Path 变更；强退重开前台 `com.changliwen.nastart`；偏好 40 键仅 3 项运行时差异（StoreKit 时间戳、diagnostics），非运行时键 0 改动。
- **iPhone 13**（iPhone14,5，iOS 16.3.1 (20D67)，UDID `00008110-001E543122E0401E`，USB）：ios-deploy 覆装 14:08:16–14:08:44 success；Seq 20772→20780，bundle Path 变更；强退重开前台正常；偏好 48 键仅 diagnostics 差异。
- **DSM 实际会话**：两台启动台 DS918+ 均「在线」；iPad 连接详情只读实读 DSM 7.4.1-90080 Update 1 与 DSM + Agent 数据（未保存任何改动）；端点沿用原值——iPad `http://192.168.1.64:5000`、13 `https://lagransun.cn:5001`（偏好 `connect.remembered.host` 两台均未变）；账号、Agent 配对、证书策略相关键无变更。

## iPad 横屏主验（窗口 1180×820，默认字号）

建队列：Navidrome 经「存储与媒体→媒体库」已配置库入口（端点 `https://lagransun.cn:4534`）沿用已有登录打开曲库（33 专辑）；《最伟大的作品》点第 3 首《还在流浪》（04:25）起播，完整库队列（当前曲目前含《稻香》《时光机》等库内前置曲目，可见窗 9 项、滚动条 15 页）；seek 约 0:30 落点 **00:27** 后暂停（滑杆拖拽落点，暂停态两读稳定）。测试前 iPad 无播放会话（启动台根、无迷你播放器）。

时长列量测（AX 时长 StaticText frame 为主、截图像素列扫描复核；像素为 @2x 折算 pt，右沿取时长字形簇最右列）：

| 设备/方向 | 窗口(pt) | 字号 | 态 | AX 时长列 x 区间(pt) | 像素右沿(pt) | 与态1差值 |
|---|---|---|---|---|---|---|
| iPad 横屏 | 1180×820 | 默认 | 1 进入编辑前 | [911.0, 968.0]（7 行全同） | 966.0 | — |
| iPad 横屏 | 1180×820 | 默认 | 2 编辑中 | [911.0, 968.0]（7 行全同） | 966.0 | 0.0pt |
| iPad 横屏 | 1180×820 | 默认 | 3 退出编辑后 | [911.0, 968.0]（7 行全同） | 966.0 | 0.0pt |

- 编辑控件：态 2 每行重排手柄 AX x=[991,1028]，与时长列右沿 968 间隔 23pt；像素手柄簇 [995.0,1023.5]，与时长簇右沿 966.0 间隔 29pt；逐行对齐、无重叠。态 2 标题文本宽 430→390（List 插入手柄改变标签提案），时长列不动，与修复机理一致。
- 保持判定：当前曲目三态均为《还在流浪》（`playback.queue.current` + 播放器标题双证）；暂停进度三态均为 00:27，编辑态停留 10 秒复读不走字；`play_pause` 三态均为「播放」（暂停态）；队列顺序三态一致（稻香/时光机/Intro/最伟大的作品/还在流浪/红颜如霜/不爱我就拉倒/Mojito/错过的烟火）。
- 渲染复核：三态截图时长列整列可见（原 bug 为横屏右栏整列缺失而 AX 有值，本轮渲染与 AX 一致）。

## iPad 竖屏抽查（窗口 820×1180，默认字号）

同队列旋转竖屏（队列保持打开、当前曲目居中可见），三态快速量测：

| 设备/方向 | 窗口(pt) | 字号 | 态 | AX 时长列 x 区间(pt) | 像素右沿(pt) | 与态1差值 |
|---|---|---|---|---|---|---|
| iPad 竖屏 | 820×1180 | 默认 | 1 进入编辑前 | [578.0, 634.0]（9 行全同） | 632.5 | — |
| iPad 竖屏 | 820×1180 | 默认 | 2 编辑中 | [578.0, 634.0]（9 行全同） | 632.5 | 0.0pt |
| iPad 竖屏 | 820×1180 | 默认 | 3 退出编辑后 | [578.0, 634.0]（9 行全同） | 632.5 | 0.0pt |

态 2 手柄 AX x=[650,687]，与时长右沿 634 间隔 16pt；编辑停留 10 秒进度 00:27 不变；当前曲目、顺序、暂停态保持。通过。

## iPhone 13 抽查（窗口 390×844，默认字号）

13 的 Navidrome 未登录（未输凭据），改用 Audio Station：专辑《八度空间》（10 首）点第 3 首《暗号》（04:28）起播，完整库队列（可见窗含《爱在西元前》《安静》等前置曲目）；seek 约 0:30 落点 **00:28** 后暂停。队列为底部表单（CollectionView 390×402）。

| 设备/方向 | 窗口(pt) | 字号 | 态 | AX 时长列 x 区间(pt) | 像素右沿(pt) | 与态1差值 |
|---|---|---|---|---|---|---|
| iPhone 13 竖屏 | 390×844 | 默认 | 1 进入编辑前 | [268.0, 324.0]（9 行全同） | 320.3–322.3（逐行字形） | — |
| iPhone 13 竖屏 | 390×844 | 默认 | 2 编辑中 | [268.0, 324.0]（9 行全同） | 同态1逐行一致 | 0.0pt |
| iPhone 13 竖屏 | 390×844 | 默认 | 3 退出编辑后 | [268.0, 324.0]（9 行全同） | 同态1逐行一致 | 0.0pt |

态 2 手柄 AX x=[339,377]，与时长右沿 324 间隔 15pt；像素手柄簇 [343.7,372.3] 与时长簇分离；编辑停留 10 秒进度 00:28 不变（队列表单打开期间 AX 树内 elapsed 可读）；当前曲目、顺序、暂停态保持；关闭队列后播放器复读 00:28。通过。

## 观察登记（非失败）

- **Navidrome 服务详情路径登录墙**：启动台→Navidrome 服务→「媒体资源库」打开「连接音乐服务」表单（服务地址为 DSM 发现的 `http://192.168.1.64:4533/app/`，用户名/密码为空），而已配置库端点为 `https://lagransun.cn:4534`；端点不一致时服务路径未复用已配置账号。本轮未输凭据、未改登录状态，改经已配置库入口完成测试。是否属产品缺陷请实现方判断（发现端点与配置端点归一或复用账号）。
- **编辑态无删除按钮**：两台三态 AX 与渲染均只有重排手柄，无 minus 删除控件（删除或经行滑动，本轮未行使）；手柄与时长列不重叠已验。
- 队列为完整库队列：点专辑曲目起播后队列含库内前置曲目（与「完整队列」定夺一致），可见窗行数多于专辑曲目数，量测取可见行。

## 终态与留下的状态

- 两台均停启动台根、流光（glassDeck）+跟随系统+默认字号；iPad 已转回横屏。终局偏好与装后对比仅运行时/播放记录类差异（diagnostics、recentPlayback、subsonic 队列持久化、tasks 同步时间戳），host/主题/字号未变。
- 播放保持暂停：iPad《还在流浪》00:27/04:25（Navidrome 队列）、13《暗号》00:28/04:28（Audio Station 队列），迷你播放器在位。测试前两台均无播放会话；本轮所建队列与最近播放记录为测试留下的状态，未做删除（队列顺序未被改动，编辑仅进出未重排未删除）。

## 沿用窗口（本轮未验）

A6 的 `media.item.info/actions`（等回退片架有条目）、原生 VoiceOver 实听、iPhone 18 字形裁定与 USB 补采、Apple TV——各自窗口，登记沿用。

## 证据索引

`~/Library/Application Support/Nastart/DebugEvidence/2026-12-17-queue-edit/`（81 文件，109M）：

- `build.log`（构建起止与结果）
- `ipad/`：`00_preinstall`、`01_postinstall_launch`、`02_navidrome_home`、`03_navidrome_library`（服务路径登录墙）、`05_media_overview`、`06_navidrome_library_home`、`07_album_detail`、`08_player_playing`、`09_player_paused_30`、`10_queue_state1_preedit`、`11_queue_state2_editing`、`12_queue_state3_postedit`、`13_portrait_player`、`14_portrait_state1_preedit`、`15_portrait_state2_editing`、`16_portrait_state3_postedit`、`17_ipad_final_launchpad`、`21_ipad_connection_detail`、`22_ipad_final_root2`（均 .png+.xml 配对）；`prefs_pre/post/final.plist`；`measure_landscape.json`、`measure_portrait.json`
- `iphone13/`：`00_preinstall`、`01_postinstall_launch`、`02_audiostation_home`、`03_album_detail`、`04_player_playing`、`05_player_paused_28`、`06_queue_state1_preedit`、`07_queue_state2_editing`、`08_queue_state3_postedit`、`09_final_launchpad`（均 .png+.xml 配对）；`prefs_pre/post/final.plist`；`measure.json`
