# MUSE 2026-12-18 iPhone 18 最新包安装与抽检回执

## 构建（当前完整工作树重建）

- 构建：2026-12-18 19:56:51–20:02:16，GUI Terminal 执行 `scripts/xcodebuild_nastart.sh build -scheme Nastart -configuration Debug -destination generic/platform=iOS -allowProvisioningUpdates`，RC=0。
- 源码指纹：HEAD `840cbbfa85097fcba68008309717a32892939b79` + 88 项未提交改动；改动清单指纹 `a69e804686455087afc07e6c7a4e11161458a7a5b7d693dec09481c7942b6889`，构建前 mtime 静默确认、构建后复核清单不变。
- 包：`DerivedData/Nastart-gkhgwmnbjjwztqefkovauifohula/Build/Products/Debug-iphoneos/Nastart.app`，主程序 SHA-256 `9d439ae99a7bdcc17d121b25f5243c6ff899f31d1286553fd25cf4d27f6a5c2f`，`codesign --verify --deep --strict` 通过，TeamIdentifier `5436TB5498`。
- 内嵌描述文件 `b3ec9d48`（iOS Team Provisioning Profile: com.changliwen.nastart），到期 2026-12-20 10:03 CST。
- 构建前数据卷可用 12Gi，未触发 Tier A 清理（阈值 <10Gi）。
- 本包包含的未验批次（相对已验基线 `357bc5ec…`）：AX 清理批 `36a43d13…`、队列行高批 `b17434bf…`（二者已于本轮在 iPad/13 复验通过，见 `MUSE-2026-12-18-AX-REVERIFICATION.md`）、字号批 `734e7dfe…`、分组间距批 `bdc4176e…`、导航批 `40ecfee5…`/`19d2a582…`、Range/草稿跟进批 `479af2d2…`、Jellyfin 首播/重播/seek 调查（无播放产品代码改动）。

## 装前核查（iPhone 18 Pro Max）

- 设备：iPhone19,7，UDID `00008160-001468D401A0000A`，实测系统 iOS 27.3 (24C69)（任务简报记 27.0，以机上实测为准），440×956pt；连接方式为网络（CoreDevice localNetwork / usbmux Network），今晚未插 USB。
- 锁屏：passcodeRequired=false、unlockedSinceBoot=true（未锁屏）。
- 现装包（装前）：0.1.0(1)，Path `/private/var/containers/Bundle/Application/E308574A-85FB-44DC-81D2-684084CB99B8/Nastart.app`，SequenceNumber 2488，ProfileValidated=True，DTPlatformVersion 27.2（与 `a3d307e0…` 12-17 03:03 包一致）。house arrest 无法读取 bundle 内二进制（AFC OBJECT_NOT_FOUND），装后身份以 SequenceNumber 递增 + Path 变更 + 构建包 SHA + 安装回执为证（沿用历轮口径）。
- 偏好基线：42 键导出（`prefs_pre.plist`）；`connect.remembered.host='https://lagransun.cn:5001'`；`appearance.launchpadTheme='cleanGrid'`（清流）、`appearance.themeMode='light'`（浅色）为装前既有值（12-17 部分运行遗留），本轮待恢复流光+跟随系统。

## 保数据覆装

- 安装：2026-12-18 20:02:56–20:03:05，`xcrun devicectl device install app` 成功；新 Path `/private/var/containers/Bundle/Application/1CE8667D-BCEE-4FB8-B18D-608165480BEB/Nastart.app`，SequenceNumber 2488→2600，ProfileValidated=True。
- 装后偏好 diff（启动前导出）：42 键，差异仅 3 个运行时键（SKSubscriptionStatusUpdatesLastChecked、SKTransactionUpdatesLastChecked、diagnostics.entries.v1）；非运行时键 0 改动，host 不变。数据保留成立。
- 安装后经 devicectl 启动 App 一次成功（20:05，进程拉起）；随即用户拿起手机使用（20:08 前台为抖音 `com.ss.iphone.ugc.Aweme`，20:44 前台为京东 `com.360buy.jdmobile`），按约束停手，UI 抽检未执行（见下「已装未验」清单）。
- WDA 通路登记：USB keepalive 在网络连接下 runner 反复自终止（/status 无响应）；改用 Wi-Fi 直连路由（`wda18_keepalive_wifi2.py`，WDA 于 `http://192.168.1.7:8100`）曾于 20:08 就绪，20:08:41 心跳丢失后 runner 终止，20:44 重启后短暂就绪又失效。Wi-Fi WDA 今晚不稳定，18 的 UI 抽检建议在周六 USB 窗口执行。

## 已装未验清单（解锁/空闲后自动续验项）

安装结论：**已装未验**（安装与数据保留已证，UI 抽检待续）。用户放下手机（前台回到 Nastart/主屏幕）或周六插 USB 后，按序续验：

1. 强退重开普通启动：启动台加载、DS918+ 在线、分组完整（截图+AX）。
2. 显示模式恢复跟随系统并回读确认（系统设置开关按名匹配）；应用内主题设流光、模式设跟随系统（装前值为 cleanGrid/light，恢复后回读偏好）。
3. Jellyfin：记录登录态（不改变）；S19《指环王1》首播/同片重播计时、前后 seek 落点、时间轴拖动（测前记续播点约 8945 秒，测后 seek 回原续播点附近再退出，恢复服务端续播）。
4. 导航：Tab 保栈与重点按回根、服务搜索取消/Back、媒体库关闭回详情、主题逐级返回保位、边缘右滑返回。
5. 串流表单草稿：空表单下拉关闭、有草稿下拉保留、显式取消退出（不提交地址）。
6. 网页容器：关闭回详情与历史前进/后退（无安全链接则登记未覆盖）。
7. 队列：小队列三态时长 Δ + 逐行 visible 抽查 + 行框与截图分隔线抽查 + 暂停 10 秒不走字 + 删非当前/删当前。
8. 字形量测：设备 Section 0 量 frame gap 与字形净空分解，与上轮 18.33–18.67pt 对照（字号批分区标题仍 16pt）。
9. 终局：暂停播放、回启动台根、终局偏好核对（流光+跟随系统+默认字号）。

## 同轮其他设备（摘要，详见 AX 回执）

- iPad：同包覆装完成（Seq 1884→1892），AX 复验横竖屏三态 Δ=0.0、完全可见行 visible/displayed 双证全过、删除语义一致；终局横屏启动台根、暂停。
- iPhone 13：同包覆装完成（Seq 20820→20828），字号恢复默认（滑杆 50%），编辑态 Cell 帧顶部差 0.00pt、行高差 1.0pt 逐行通过；终局启动台根、暂停。
- Apple TV 4K（AppleTV14,1，tvOS 27.2）：tvOS 包构建 20:23:18–20:24:16 RC=0，主程序 SHA-256 `d0e724ef7bf59a13df9150547af1868aab2f07902de199a2ab151b68e1d21f8a`，验签与嵌入库门禁通过，描述文件 `a6920b78` 到期 2026-12-20 10:03 CST；20:24:32–20:24:38 devicectl 保数据覆装成功（SequenceNumber 2912，Path `C437CDB6-…`），启动成功、进程 2789 运行于新包路径。数据保留以同 bundle 升级安装语义+启动成功为据；视觉/偏好级确认需 RSD 配对（本机无电视配对记录）。页内导航与回焦验收按用户 20:28 定夺移至周六续签轮（遥控器+配对 PIN 窗口），今晚不强行操作。

证据：`DebugEvidence/2026-12-18-iphone18-latest/`（prefs_pre/post_install 等）；AX 证据 `DebugEvidence/2026-12-18-ax-reverify/`。本回执仅新增未提交，git HEAD 保持 `840cbbfa`。18 抽检续验完成后本回执将增补抽检结果。
