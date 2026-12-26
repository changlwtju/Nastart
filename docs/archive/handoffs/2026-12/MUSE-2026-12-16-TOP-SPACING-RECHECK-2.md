# Nastart 子页顶距双残差定点复验第二轮（2026-12-16）

范围：承接 `GEMINI-2026-12-16-TOP-SPACING-CONVERGENCE-FIX.md`（顶距桥双分支统一 16pt、首节头帧高收至约 28pt），本轮只定点验收 (e) 两条修正，13 与 iPad 同批对比，默认字号，栈列浅色；(a)(b)(c)(d)(f)(g) 已通过不重跑，13 音频长文案折行 75/101 已裁定正常折行、不计缺陷。测量口径与上一轮回执 `MUSE-2026-12-16-TOP-SPACING-RECHECK.md` 一致：量可见卡片自身 AX frame；节头字形净空 = 导航栏底边到 Section 0 节头首行字形像素顶（截图像素扫描，13 @3x、iPad @2x 换算 pt，探针与实屏冲突以实屏为准；本轮以正确缩放复算上一轮截图，逐项复现上一轮数值 29.3/29.0/29.3 与 46.5/46.0/46.0，口径可比）。导航栏底边本轮实测：13 全页 y91，iPad 全页 y86（与上一轮一致）。

## 1. 真机核对表

| 设备 | UDID | 系统（机上实测） | 主程序 SHA-256 | ZIP SHA-256（`zip -qry` 流式法） | 偏好核对 |
|---|---|---|---|---|---|
| iPhone 13（iPhone14,5，USB ios-deploy） | `00008110-001E543122E0401E` | iOS 16.3.1 (20D67)（lockdown 实测） | `d3cdeff306ef50324126f2bc213191e37b0669597b5c8d06cb13dff8ab62d425`（164,501,216 字节） | `d5cd1b57b87e61539a78290281084a7a56227876ad89485e19588e9b8adf5b2e` | 通过（见 §2） |
| iPad A16（iPad15,7，USB devicectl） | `00008120-000865400C920032` | iPadOS 27.2.1 (24B156)（devicectl/WDA 实测） | 同上 `d3cdeff3…` | 同上 `d5cd1b57…` | 通过（见 §2） |
| iPhone 18 Pro Max（iPhone19,7） | `00008160-001468D401A0000A` | iOS 27.0 (24A8428)（既有记录） | 仍为上一轮 `59ac87a4…`，本轮包未装 | — | 未核（不可达，见 §5） |

构建：2026-12-16 13:41:10–13:42:30 CST（Mac GUI Terminal 签名构建，`scripts/xcodebuild_nastart.sh build -scheme Nastart -configuration Debug -destination generic/platform=iOS -allowProvisioningUpdates`），Xcode 27.2 (27B52)，HEAD `840cbbfa85097fcba68008309717a32892939b79`（全程未动，未执行 reset/clean/revert），构建时 sourceDiff（`git diff | shasum -a 256`）`6db4d439868810c5df2dc16e2c1c793c90768c2fb7766928ad62ab858a1c55b2`，codesign `--verify --deep --strict` 通过；描述文件 iOS `b3ec9d48-1232-4b02-bc24-883f376a6022` 至 2026-12-20 10:03 CST。构建前已删 /tmp 四个旧构建目录约 15G，磁盘 6.8Gi → 17Gi（构建后 16Gi），未动 DebugEvidence 证据与未归档旧日志。注：构建后工作树 4 份文档（PROGRESS.md 等）于 14:02 被外部更新，当前 sourceDiff 为 `36ab4905…`；源码文件 mtime 均 ≤13:39（构建前），不影响本轮包指纹，包指纹以构建时值为准。13/iPad 同一 .app 保数据覆盖安装（不卸载不清凭据），强退后无参数冷启动。

证据目录：`~/Library/Application Support/Nastart/DebugEvidence/2026-12-16-top-spacing-recheck2/{iphone13,iphone18,ipad}/`，每图配同名 AX XML（13 共 21 图、iPad 共 39 图，18 为 0），量测汇总 `recheck2_measure_final.json`、`recheck2_glyph_final.json`。

## 2. 偏好核对结论

- iPhone 13：装包前 `prefs_pre` 48 键 → 装包后 `prefs_post` 48 键逐键 diff 仅 `diagnostics.entries.v1` 变化；终局 `prefs_final` 48 键，pre→final 仅 `diagnostics.entries.v1`、`sync.icloud.tasks.v2.localChangeAt`、`tasks.localState.v1`（运行时键）变化，非诊断键 0 改动。`connect.remembered.host = https://lagransun.cn:5001` 未变，主题 `commandCenter`（栈列）、`themeMode = system`、`appearance.appLanguage = system` 未变（本轮轻滑拖拽避开菜单行区域，未再误触语言菜单，测后复核语言仍为跟随系统）。
- iPad：`prefs_pre` 40 键 → `prefs_post`/`prefs_final` 40 键，仅 SK 时间戳与 `diagnostics.entries.v1` 变化，非诊断键 0 改动。`connect.remembered.host = http://192.168.1.64:5000`（局域网口径，用户已定保留）未变，主题栈列、跟随系统（iPad 无 `appLanguage` 键，系统默认）；字号已恢复默认（见 §6）。
- DSM 地址/端口、证书策略、Agent 配对、Plus 门控、播放状态机均未改动；未读/未回传任何真实密码、凭据或 token 明文（偏好导出脱敏）。

## 3. (e) 残差 1：无节头页首卡顶距 —— 已收敛

复现：包 `d3cdeff3…`，默认字号，栈列，浅色；「我的 → 外观与主题」、「启动台 → DSM 服务详情」。量可见首卡 Cell frame 与导航栏底边之差（cell.y − 栏底）。

| 页面 | 13 导航栏底 | 13 首卡 frame | 13 顶距 | iPad 导航栏底 | iPad 首卡 frame | iPad 顶距 | 跨机差 | 上一轮 | 判定 |
|---|---|---|---|---|---|---|---|---|---|
| 外观与主题 | y91 | Cell x16 y107 w358 h75 | **16.0** | y86 | Cell x304 y102 w860 h60 | **16.0** | 0.0 | 35.0 vs 16.0（差 19.0） | 收敛 |
| DSM 服务详情 | y91 | Cell x16 y107 w358 h204 | **16.0** | y86 | Cell x304 y102 w860 h203 | **16.0** | 0.0 | 35.0 vs 16.0（差 19.0） | 收敛 |

13 首卡由 y126 收至 y107（顶距 35.0 → 16.0），与 iPad 齐平，跨机差 0.0（容差 2pt 内）。截图：`shot13_appearance_stacked`、`shot13_servicedetail_stacked`、`shotipad_appearance_stacked`、`shotipad_servicedetail_stacked`（同名 XML 含 frame）。

轻滑回顶连拍（`shot13_topswipe_*`、`shotipad_topswipe_*`，每图配 XML，首卡 y 序列；拖拽起点避开外观页语言菜单行）：

| 设备/页面 | before | bounce | bounce_settled | scrolled | returned | settled |
|---|---|---|---|---|---|---|
| 13 外观 | 107 | 107 | 107 | 61 | 107 | 107 |
| 13 服务详情 | 107 | 107 | 107 | 40 | 107 | 107 |
| iPad 外观 | 102 | 102 | 102 | 43 | 102 | 102 |
| iPad 服务详情 | 102 | 102 | 102 | 44 | 102 | 102 |

判定：returned/settled 首卡 y 精确回基线（107/102），无跳变、无残留位移；scrolled 帧右侧滚动指示器像素核对可见（右缘条带暗像素 13 外观 4296 / 服务详情 3234、iPad 外观 4870 / 服务详情 3394，before/settled 均为 0）。回弹弹性手感 WDA 连拍只能证到帧级，手指实感待用户窗口确认。

## 4. (e) 残差 2：节头页顶距 —— 帧口径与跨机差已收敛，字形绝对带待裁定

复现：同上条件；「设备」（资源）、「我的」（账户、外观与播放）、「我的 → 播放器设置」（视频播放）。Section 0 节头 AX 帧、frame gap（节头.y − 栏底）与字形净空（字形像素顶 − 栏底）：

| 页面 | 13 节头 frame | 13 frame gap | 13 字形净空（字形顶） | iPad 节头 frame | iPad frame gap | iPad 字形净空（字形顶） | 跨机差 | 上一轮（13 / iPad 字形） |
|---|---|---|---|---|---|---|---|---|
| 设备（资源） | x16 y107 w358 h30 | **16.0** | **19.0**（y110.0） | x304 y102 w860 h30 | **16.0** | **20.5**（y106.5） | 1.5 | 29.3 / 46.5 |
| 我的（账户、外观与播放） | x16 y107 w358 h30 | **16.0** | **18.7**（y109.7） | x304 y102 w860 h30 | **16.0** | **20.0**（y106.0） | 1.3 | 29.0 / 46.0 |
| 播放器（视频播放） | x16 y107 w358 h30 | **16.0** | **19.0**（y110.0） | x304 y102 w860 h30 | **16.0** | **20.0**（y106.0） | 1.0 | 29.3 / 46.0 |

判定：
- 节头帧高：两机均由 68 收至 **30pt**（目标 26–32pt 内，模拟器 28pt、真机 30pt）✓。
- frame gap：两机均 **16.0pt**（上一轮 13=0.0、iPad=16.0 的 16pt 分裂已消除，与无节头卡片页 16pt 统一）✓。
- 字形净空跨机差：1.0–1.5pt（目标 ≤3pt）✓；页内一致保持（13 为 18.7–19.0、iPad 为 20.0–20.5）。
- 字形净空绝对值：13 为 18.7–19.0、iPad 为 20.0–20.5，高出任务目标带 14–18pt 分别 0.7–1.0 / 2.0–2.5pt。分解：字形净空 = frame gap 16.0 + 节头内字形顶偏（13 为 2.7–3.0、iPad 为 4.0–4.5，即字形行盒固有升部留白；上一轮顶偏约 29–30.5，现已收至行盒下限）。frame gap 16 是与卡片页统一的设计令牌，在此口径下字形净空下限即 16 + 顶偏 ≈ 19–20.5；目标带 14–18 与 frame gap 16 并存时需顶偏 ≤2。是否接受「16 + 行盒顶偏」为收敛口径、或要求实现方再削顶偏（负内边距/基线偏移）严守 ≤18，待用户/实现方裁定；本轮数值与分解已齐备，不阻塞残差 1 与帧口径结项。像素行核对：节头文字带完整位于帧内（13 字形行 y110–129，帧 107–137； iPad y106.5–124，帧 102–132），无裁切。

次级节头（不粘连核对）：

| 次级节头 | 13 frame（y/h） | 13 frame 间距 | 13 视觉间隔（上一卡底→字形顶） | iPad frame（y/h） | iPad frame 间距 | iPad 视觉间隔 | 上一轮视觉（13 / iPad） |
|---|---|---|---|---|---|---|---|
| 设备「维护」 | y490 h69 | 17.0 | 46.7 | y504 h68 | 12.0 | 42.0 | 47.0 / 42.0 |
| 我的「设置」 | y472 h69 | 17.0 | 47.3 | y444 h68 | 12.0 | 42.5 | 47.7 / 42.5 |
| 播放器「音频播放」 | y380 h69 | −1.0 | 28.7 | y321 h68 | 0.0 | 30.0 | 29.0 / 30.0 |

视觉间隔与上一轮基本一致，均有明确间隔、无粘连（13 播放器 frame 间距 −1.0 为上一卡底 381 与节头帧 y380 的 1pt 帧重叠，字形视觉间隔 28.7 正常）。截图：`shot13_devices_stacked`、`shot13_mine_stacked`、`shot13_player_stacked` 及 iPad 同名图（iPad 播放器首轮导航未命中，已补采 `shotipad_mine_root_supp` 后同口径采集）。

## 5. iPhone 18

本轮共重试 5 次（13:40 装包前、13:44 13/iPad 装后、13:55 量测中段、14:07 AXL 恢复后、14:09 写回执前）：devicectl 均为 `unavailable`，8171 WDA 无响应，未能核前台 bundleId。按口径登记待补，不阻塞 13/iPad 结项：待用户窗口补装包 `d3cdeff3…`、偏好核对、栈列/流光启动台首页实屏对照、子页顶距抽检（外观/服务详情首卡顶距 + 一页节头字形净空），完成后切回流光并确认 DSM 域名+端口不变。证据目录 `iphone18/` 本轮为空。

## 6. iPad AXL（本包补采）

设置 → 无障碍 → 显示与文字大小 → 更大字体：开关 value=1、滑杆 value=100%（`shotipad_axl_settings_on` XML 实测：开关 h64、滑杆 100%）；Nastart 服务行探针 DSM 行高 130pt（默认 60pt），确认 AXL 真生效。采集启动台/设备/事项/我的/外观/播放器（各含底部帧）：

- 行高较默认增高：标准行 60 → 79、服务行 60 → 130/131、首节头 30 → 59、次级节头 68 → 83、外观菜单行 → 134、播放器菜单行 → 133/178。
- 状态/右值落第二行：服务行标题与状态分行（DSM 标题 y458、状态「在线」y515；Jellyfin/Navidrome/Radarr/Sonarr 于底部帧同式），菜单行右值第二行（外观「App 主题/栈列」、播放器「视频播放引擎/KSPlayer / AVFoundation」）。
- 截断标签 0：六页 AXL 可见文本无省略号标签，菜单行 label 完整（「语言、跟随系统」「显示模式、跟随系统」）。
- 无视觉叠压：文本帧重叠扫描仅启动台 NAS 状态一处 AX 重复表示（状态容器 `launchpad.nas.status` 与文本「在线」同帧，实屏为单一状态），无文字压文字。
- 末行与返回可达：底部帧含末行（我的「断开 NAS」、设备「证书与安全」、启动台 Sonarr/Radarr、外观「分组顺序」、播放器 Audio Station 区），子页 BackButton 均在树。

恢复默认字号：开关点按后 XML 复核 value=0（`shotipad_axl_settings_restored`；AXL 下开关行高 64、旋钮纵向偏移 18pt，脚本按行带重叠定位旋钮点按修正，上一轮教训已吸收），服务行探针回 60pt（`shotipad_axl_restored_probe`），竖屏（820×1180）启动台根（`shotipad_final`）。iPad AXL 本包结论：通过。

## 7. 三分类结论

**已真机验证通过**
- 残差 1 已收敛：13/iPad 外观与服务详情首卡顶距均 16.0pt、跨机差 0.0；轻滑回顶 y 精确回基线，滚动指示器可见（帧级+像素核对）。
- 残差 2 帧口径已收敛：两机节头帧高 30pt、frame gap 16.0pt、字形净空跨机差 1.0–1.5pt、页内一致；次级节头视觉间隔与上一轮一致、无粘连。
- iPad 本包 AXL 通过（100% 生效证据、六页采集、恢复默认+竖屏启动台根）；13/iPad 偏好非诊断键 0 改动、终态恢复；git HEAD `840cbbfa` 未动。

**AX 已核待手指/实听补验**
- 回弹弹性手感、边缘滑动返回、VoiceOver 原生朗读、Split View 真拖拽（见 §8）。
- 残差 2 字形净空绝对带裁定：实测 18.7–20.5（= 16 + 行盒顶偏 2.7–4.5），高出 14–18 目标带 0.7–2.5pt；接受「16+顶偏」口径或要求再削顶偏，待用户/实现方裁定（数值与分解见 §4）。

**阻塞未测**
- iPhone 18：5 次重试均不可达，待用户窗口（装包、栈列/流光对照、顶距抽检、恢复流光）。
- Apple TV：未配对需 PIN + 实体遥控器，待用户窗口（本轮未动）。

## 8. 独立现场项（待用户窗口，本轮不做不阻塞）

- iPad 真双 App Split View 拖拽分屏实操。
- 原生 VoiceOver 实听（AX label 形态上一轮已核）。
- Apple TV 遥控器+PIN 配对后十尺实拍与回焦。
- 轻滑回弹手指实感、边缘滑动返回手指补验。

## 9. 终态与证据

- iPhone 13 终态：启动台根（`shot13_final`），栈列 + 跟随系统 + 语言跟随系统 + 默认字号，Nastart 前台。
- iPad 终态：竖屏启动台根（`shotipad_final`，820×1180），栈列 + 跟随系统 + 默认字号（探针 60pt），Nastart 前台。
- iPhone 18：未触碰，仍旧包、停清流（既有状态），待补装后恢复流光。
- 证据：`~/Library/Application Support/Nastart/DebugEvidence/2026-12-16-top-spacing-recheck2/`（iphone13 21 图、ipad 39 图，每图配同名 XML；`prefs_pre/post/mid/final`、`recheck2_measure_final.json`、`recheck2_glyph_final.json`）。构建日志 `/tmp/recheck2_build.log`（Mac）。
