# 2026-12-17 Navidrome 端点复用与队列编辑删除真机复验回执

结论：**本轮两项修复真机复验均通过，无产品失败项。**

1. **Navidrome 端点复用：通过。** iPad 两入口均直达同一曲库、无连接表单（入口①服务详情发现端点 `192.168.1.64:4533/app/`、入口②已配置端点 `lagransun.cn:4534`，专辑同为 33、首屏 10 张同序一致）；iPhone 13 两入口均保持未登录（表单字段空、登录按钮禁用、未自动登录），Jellyfin 与 Audio Station 已有登录未受影响。
2. **队列编辑删除入口：通过。** 三处三态量测（iPad 横屏、iPad 竖屏、iPhone 13）时长列 Δ 均为 0.0pt，减号与时长列、重排手柄两两分离；减号与左滑删当前行逐字段一致，删非当前行保持当前曲目与暂停进度，iPad 逐行减号删空 183 首后队列与播放器关闭、播放停止、无崩溃。左滑首轮 p6 长行程手势作废（整行滑删邻行），已由 p6b 短行程参数重跑通过，登记见「失败/作废登记」。

包：主程序 SHA-256 `357bc5ec2bd045ae4382a991dfc56f03871915d40e26f4144d5d7a382d6883ed`，构建 2026-12-17 18:03:26–18:04:13 CST。证据目录：`~/Library/Application Support/Nastart/DebugEvidence/2026-12-17-navidrome-queue-delete/`（基线汇总 `02_baseline_summary.md`、iPad 汇总 `ipad/section_summary.md`、13 汇总 `iphone13/section_summary.md`，及各段 png+xml 配对证据）。

## 构建与包身份

- 交接：`CODEX-2026-12-17-NAVIDROME-ENDPOINT-AND-QUEUE-DELETE.md`（2026-12-17 17:42）。宣称改动摘要：
  - Navidrome：`LaunchpadMediaLibraryViews.swift` 提供 Subsonic 库端点选择，`LaunchpadLayoutViews.swift` 复用它列举媒体概览中的已知路由；`LaunchpadServiceDetailViews.swift` 在服务详情入口记录实际库端点并为 Subsonic 启用只读配置查询，当前服务主路由与 DSM 绑定备用路由可跨协议、端口与已绑定主机匹配已有登录，独立实例与显式独立端点各用自己的登录；`NavidromeLibraryView.swift` 在既有登录检查结束后才显示未登录表单。`TaskNotificationTests.swift` 覆盖同主机跨协议端口、同一服务记录域名代理、独立服务记录、未登录、显式独立端点及旧格式端点配置不迁移偏好。
  - 队列删除：`NowPlayingListView.swift` 每行前方加 44×44pt 减号按钮（AX `playback.queue.remove`，可访问名称带曲名），与行尾左滑共用 `FolderPlaybackSession.remove(id:)`；单曲队列也可编辑并删除最后一项，时长仍以列表窗坐标固定右沿；`en`/`zh-Hans` `Localizable.strings` 提供带曲名删除标签。`MediaPlaybackQueueTests.swift` 覆盖非当前项保持、当前项推进、清空停止；`OfflineMediaUITests.swift` 覆盖三态时长列、按钮与时长列分离、编辑 10 秒进度、退出编辑顺序、删非当前项及唯一项。
  - 离线宣称：Xcode 27.2 模拟器（iPad A16 与 iPhone 13 均为 iOS 26.5）定向 32 项单测 + 5 项界面测试全过，A1–A7 守卫另有 13 项界面 + 1 项对比度单测全过；三态时长字形右沿 iPad 横屏 965.5pt、竖屏 632.0pt、13 302.33pt，最大变化均为 0.00pt；长许可首段查询 iPad 1.40 秒、13 1.37 秒。
- 源码：HEAD `840cbbfa85097fcba68008309717a32892939b79` + 全部未提交工作树（git status 67 项：43 修改 + 26 未跟踪含目录展开；diff 43 files，3659 insertions(+)，2064 deletions(-)）。源码指纹（347 个 Swift，`find ios tvos -name '*.swift' | sort | xargs shasum -a 256 | shasum -a 256`）= `e32b9bee8002a01cd0e07091078b8b5eed1ed2a570a81c541a3afe529619f18a`，构建前后一致；最新 Swift mtime 2026-12-17 15:03:29（`OfflineMediaUITests.swift`、`MediaPlaybackQueueTests.swift`），构建时源码静默约 180 分钟。
- 构建：2026-12-17 18:03:26–18:04:13 CST，GUI Terminal 执行 `scripts/xcodebuild_nastart.sh build -scheme Nastart -configuration Debug -destination generic/platform=iOS -allowProvisioningUpdates`，BUILD SUCCEEDED，rc=0。包 `~/Library/Developer/Xcode/DerivedData/Nastart-gkhgwmnbjjwztqefkovauifohula/Build/Products/Debug-iphoneos/Nastart.app`（0.1.0/1，`com.changliwen.nastart`）；主程序 SHA-256 `357bc5ec2bd045ae4382a991dfc56f03871915d40e26f4144d5d7a382d6883ed`（164,726,080 字节）；CDHash `435cad020d5759af70c719541151951a6e22435e`。
- 签名：`codesign --verify --deep --strict` rc=0；Identifier `com.changliwen.nastart`，Format=app bundle with Mach-O thin (arm64)，TeamIdentifier `5436TB5498`。描述文件 `b3ec9d48-1232-4b02-bc24-883f376a6022`（iOS Team Provisioning Profile: com.changliwen.nastart），至 2026-12-20 10:03:29 CST，含 iPhone 18 / iPhone 13 / iPad 三台 UDID。
- 磁盘：构建前 Data 卷可用 69Gi、容器可用 74.3GB、DerivedData 7.8G（高于 25Gi 阈值，未触发 Tier A 清理）；终局可用 69Gi、容器可用 74.3GB。A1 监控全程存活（18:12 第 2791 次，Out of capacity），Tailscale 未动。tvOS 本轮未构建未安装；iPhone 18 本轮未安装。

## 逐台覆装

已装身份沿用既有验证链：非越狱 iOS 不开放已装 Mach-O 字节回读，以构建包 SHA + codesign 封印预检 → installd 封印校验完成 → installation_proxy SequenceNumber 递增 + bundle Path 变更为据。两台现装均为上轮 `cc1cefd9…` 包，新包 SHA 不同，均保数据覆装。

- **iPad A16**（iPad15,7，iPadOS 27.2.1 (24B156)，UDID `00008120-000865400C920032`，USB）：现装 Seq 预检 1868 = 上轮覆装后 Seq；`devicectl install` 18:06:23–18:06:29 rc=0；Seq 1868→1876，bundle Path `A84E00C4…`→`E0638BAB…`，数据容器迁移。安装终止旧进程后普通无参数启动（pid 6702，args []），启动台加载、DS918+ 在线（`launchpad.nas.status`=在线），截图+AX 已存并目视复核（横屏）。偏好 41 键装前/装后键集不变，仅 3 个运行时键变化（`SKSubscriptionStatusUpdatesLastChecked`、`SKTransactionUpdatesLastChecked`、`diagnostics.entries.v1`），非运行时键 0 改动（pre→post 与 pre→final 均通过，final 与 post 哈希一致，只读查看未改偏好）。DSM 会话只读确认：host `http://192.168.1.64:5000`（http/local/fixed_address=true/self_signed=false）未变，账号哈希一致（未读明文）；连接详情实读 DSM 7.4.1-90080 Update 1、连接方式 DSM + Agent、证书剩余 48 天/状态正常，AX 含 Agent 配对、已连接。装前状态登记：装前 iPad 正在播放（《借口》04:15→《外婆》自动推进，观察确认无人工操作迹象）；覆装中断该播放会话，装后无迷你播放器（`playback.localResume` 未变，续播数据保留）。
- **iPhone 13**（iPhone14,5，iOS 16.3.1 (20D67)，UDID `00008110-001E543122E0401E`，USB+Network，安装走 USB）：现装 Seq 预检 20780 = 上轮覆装后 Seq；`ios-deploy -L -W` 18:10:12–18:10:42，VerifyingApplication 70%→InstallComplete 100% + success 标记；Seq 20780→20788，bundle Path `7B2A0404…`→`5BA53DE7…`；包装进程 rc=1 为 lldb safequit 退出伪影（日志无 error/fail 行，以 InstallComplete + Seq/Path 变更判定成功）。普通无参数启动（pid 55804，args []），约 6 秒由正在刷新转在线，启动台 DS918+ 在线，截图+AX 已存并目视复核。偏好 48 键键集不变，仅 `diagnostics.entries.v1` 变化，非运行时键 0 改动（pre→post、pre→final 均通过）。DSM 会话只读确认：host `https://lagransun.cn:5001`（https/remote/fixed_address=false/self_signed=true）未变，账号哈希一致；连接详情实读 DSM 7.4.1-90080 Update 1、连接方式 DSM（13 Agent 未配对沿用既有状态）、证书剩余 48 天。启动台 Navidrome 显示警告（未登录沿用，未触碰登录）。装前状态登记：Audio Station《八度空间》专辑页、《暗号》暂停迷你播放器（上轮留存状态）；装后无迷你播放器，`localResume` 未变。
- 覆装终态（供复验段）：两台均停启动台根、DS918+ 在线、前台 `com.changliwen.nastart`，新包 `357bc5ec…` 已装；iPad 横屏、13 竖屏；两台均无迷你播放器（复验段自建验收队列）。全程未登录/登出、未输入凭据、未保存连接页、未动 NAS/证书/Agent 配对/Plus/播放状态机。

## Navidrome 双入口判定

端点全脱敏（只记 host:port 与路径）；全程未登录/登出、未输入凭据、未打开凭据字段，连接页只读未保存。

- **iPad 入口①（服务详情）— 通过**：启动台→Navidrome 服务（服务详情「访问地址」`192.168.1.64:4533/app/`）→「媒体资源库」→ 直接打开曲库，无「连接音乐服务」表单（SecureTextField=0）。专辑分类「专辑，33」。证据 `seg_01_entry1_service`、`seg_02_entry1_result`。
- **iPad 入口②（已配置库）— 通过**：启动台→存储与媒体→媒体库→Navidrome 行（已配置端点 `lagransun.cn:4534`）→ 直接打开同一曲库，「专辑，33」，无表单。证据 `seg_03_storage_media`、`seg_04_storage_navidrome_row`、`seg_05_entry2_library`。
- **iPad 同库核对**：两入口首屏专辑同序一致（10 张）：最伟大的作品、周杰伦 (feat. 五月天阿信) / 最伟大的作品、周杰伦 (feat. 杨瑞代) / 最伟大的作品、周杰伦 / 惊叹号、周杰伦 / 哎呦，不错哦、周杰伦 / 哎呦，不错哦、周杰伦 (feat. 杨瑞代) / 哎呦，不错哦、周杰伦 (feat. 袁咏琳) / 不能说的秘密 电影原声带、周杰伦 / 黄金甲、周杰伦 / 霍元甲、周杰伦。两入口曲库首页均无可见账号标识；同库判定以专辑数 33 + 首屏 10 张同序为准。结论：服务详情入口复用已配置端点与账号，未再弹连接表单，端点复用成立（上轮队列复验登记的服务详情登录墙本轮已消除）。
- **iPhone 13 入口① — 通过（未登录保持）**：启动台→Navidrome 服务详情→「媒体资源库」→ 弹出「连接音乐服务」表单，服务地址 `lagransun.cn:4534`（https），用户名/密码为空占位，「连接并登录」禁用，未自动登录、未进入库。服务详情访问地址同为 `lagransun.cn:4534`，状态「警告」。证据 `s1_01_navidrome_service_detail`、`s1_02_navidrome_entrance1_library`。
- **iPhone 13 入口② — 通过（未登录保持）**：存储与媒体的媒体库浏览列表无 Navidrome 行（未保存连接不列入浏览列表，`s1_05_storage_media`）；经「连接管理→发现与管理媒体服务」进入 Navidrome（`s1_09_services_manage` 显示「已发现服务线索」；`s1_11` 显示「已识别 · 首次连接需单独授权」、端点 `lagransun.cn:4534`）；点「连接此媒体库」后呈现与入口①相同的「连接音乐服务」表单（`s1_12_navidrome_entrance2_library`），字段为空、登录按钮禁用，未自动登录。双入口端点一致（`lagransun.cn:4534`）。
- **其他已保存登录未受影响（13）**：Jellyfin 打开主页为已登录态（账号行 +「Jellyfin 资源库已连接」+ 片架加载，`s1_15_jellyfin_home`，只看未播）；Audio Station 专辑列表可用（专辑 29、歌曲 200+，`s1_16_audiostation_home`）。

## 队列三态量测

验收队列：iPad 用 Navidrome 专辑《惊叹号》（11 首：惊叹号/迷魂曲/Mine Mine/公主病/你好吗/疗伤烧肉粽/琴伤/水手怕水/世界未末日/皮影戏/超跑女神），播第 3 首 Mine Mine（04:28），seek 至 00:28 暂停；13 用 Audio Station 专辑《八度空间》（10 首），播第 3 首《暗号》，seek 至 00:30 暂停（队列作用域为既有偏好 library，可见序：爱在西元前、安静、半兽人、半岛铁盒、暗号（当前）、龙拳、火车叨位去、分裂、爷爷泡的茶、回到过去，其后继续）。量测以 AX 时长 StaticText frame 为主、截图像素扫描复核；判定带 Δ ≤1pt。

队列规模更正（适用于本节与删除对照）：iPad 各跑全序捕获（full_order 滚动采集）均截断于「时光机」、得 111 首；删空跑逐行删空实测全队列为 183 首（删 160 达脚本上限 + 续删 23 至空，真实队尾 …Intro/Mojito）。下文「111→110」等为捕获口径计数，删除增量（-1/-2）与前缀顺序结论不受截断影响；真实总数为 183→182（删当前）、183→181（删非当前）。iPad 队列形态：Navidrome 播放（详情点播/播放全部/加入队列，清队列后亦然）均生成全曲库队列，专辑 11 首为其中连续段（索引 34–44，0 基），Mine Mine 索引 36（前缀内）。建队列方式：编辑态「清空」→ 专辑详情点播第 3 首 → 暂停 → 拖动进度至约 0:30（实测 00:28）→ 打开队列滚动核对。

| 设备/方向 | 窗口(pt) | 时长列 AX x 区间（三态） | 两两 Δ | 编辑态控件 AX x | 间隔(pt) | 证据 |
|---|---|---|---|---|---|---|
| iPad 横屏 | 1180×820（队列 x=588 w=446） | [911, 968] 全行一致 | Δxmin=Δxmax=0.0pt | 减号 [596, 641]（45×45）／时长 [911, 968]／手柄 [991, 1028] | 减号→时长 270／时长→手柄 23／减号→手柄 350 | `seg_11_land_s1`、`seg_12_land_s2`、`seg_13_land_s2_10s`、`seg_14_land_s3` |
| iPad 竖屏 | 820×1180（队列 x=120 w=580 y=607 h=553） | [578, 634] 三态一致 | 0.0pt | 减号 [136, 180]（44×45）／时长 [578, 634]／手柄 [650, 687] | 398／16／470 | `seg_21_port_s1`、`seg_22_port_s2`、`seg_23_port_s2_10s`、`seg_24_port_s3`、`seg_25_land_restored` |
| iPhone 13 竖屏 | 390×844 | [268, 324] 三态一致 | AX 0.0pt；像素逐行同曲 0.0pt | 减号 [16, 60]（44×44）／时长 [268, 324]／手柄 [339, 377] | 减号→时长 208／时长→手柄 15 | `s2_04_queue_state1_before_edit`、`s2_05_queue_state2_editing`、`s2_06_queue_state2_after10s`、`s2_07_queue_state3_after_edit` |

- iPad 横屏像素复核：各行时长簇右缘三态一致（963.0–966.0pt，随曲目文本），Δ=0；减号 `playback.queue.remove` 标签「删除 <曲名>」；控件两两无重叠。
- iPad 竖屏像素复核：时长簇右缘三态一致（629.5–632.5pt）；AX Δ 剔除播放器总时长标签误配行与底行裁剪行后为 0.0pt；控件两两无重叠。
- 13 像素复核：字形左沿 269.0、右沿 322.0–323.0（随末位数字字形），态2/态3 与态1 逐行相同（6 行同曲全数，编辑态按编辑行高中心扫描）；《暗号》行时长字形 [269.0, 322.67]、重排字形 [343.67, 372.33]，间隔 21.0pt。
- 保持判定（三处一致）：编辑态停留 10 秒进度不走字（iPad 横/竖 00:28→00:28，漂移 0；竖屏队列打开时 AX elapsed visible=false 但值可读，转回横屏 `seg_25` 复核 00:28、暂停；13 00:30→00:30，`s2_05`→`s2_06`）；退出编辑后当前曲目、暂停进度、队列顺序均不变。三处均通过。

## 删除对照结果

删当前项后后继自动续播（两路一致、两机一致）为现有模型语义：删除暂停中的当前项后，后继曲目成为当前并从头播放（不保持暂停）；减号与左滑、iPad 与 13 行为一致，本轮按模型语义登记，不作回归判定。

| 路径 | 设备 | 删除前 | 删除后当前/播放态/进度 | 队列计数与顺序 | 证据 |
|---|---|---|---|---|---|
| 减号删当前 | iPad | Mine Mine 暂停 00:28 | 公主病／播放／00:07（删除后约 7s 捕获，含截图耗时） | 183→182（捕获 111→110），order_ok=True（原序去 Mine Mine） | `seg_30_minus_before`、`seg_31_minus_edit`、`seg_32_minus_after`、`seg_33_minus_mini`、`seg_34_p5b_resumed`、`seg_35_p5b_fullorder`；日志 `/tmp/nq_p5.log`、`/tmp/nq_p5b.log` |
| 减号删当前 | iPhone 13 | 暗号 暂停 00:30 | 龙拳／播放中／00:02 起播 | 原序去暗号 | `s3_01`→`s3_02`、`s3_03`、`s3_04_miniplayer_after_delete_current` |
| 左滑删当前（p6b 有效跑） | iPad | Mine Mine 暂停 00:28 | 公主病／播放／00:05（删除后约 5s 捕获） | 183→182（捕获 111→110），order_ok=True（原序去 Mine Mine） | `seg_44_swipe2_before`、`seg_45_swipe2_try150`、`seg_45_swipe2_revealed`、`seg_46_swipe2_after`、`seg_47_swipe2_mini`；日志 `/tmp/nq_p6b.log`（SWIPE2_RESULT） |
| 删非当前（减号删前后行） | iPad | Mine Mine 暂停 00:28，索引 36 | Mine Mine 不变／全程暂停／00:28→00:28（两删后各 00:28，漂移 0s） | 183→181（捕获 111→109），order_ok=True（原序去迷魂曲、公主病）；索引 36→35 | `seg_50_noncur_edit`、`seg_51_noncur_after_prev`、`seg_52_noncur_after_next`、`seg_53_noncur_done`；日志 `/tmp/nq_p7_resume.log`（NONCUR_RESULT） |
| 删非当前（减号删前后行） | iPhone 13 | 暗号 暂停 00:31（重建队列） | 暗号 不变／保持暂停／00:31 不变（Δ 0s） | 原序去半岛铁盒、龙拳：爱在西元前、安静、半兽人、暗号、火车叨位去、分裂、爷爷泡的茶…… | `s3_05`/`s3_06`（重建）、`s3_07`（删半岛铁盒）、`s3_08`（删龙拳） |
| 删空（逐行减号） | iPad | 183 首全曲库队列 | 无当前／播放停止（state=None、elapsed=None） | 183 删至空；队列与播放器关闭回《惊叹号》专辑详情，无迷你播放器、无队列 UI；pid 6702 不变、无崩溃 | `seg_60_empty_edit`、`seg_60_empty_progress20/40/60/80/100/120/140`、`seg_61_empty_result`、`seg_62_empty_postexit`、`seg_64_empty_cont_result`、`seg_65_empty_cont_postexit`；日志 `/tmp/nq_p8_resume.log`、`/tmp/nq_empty_cont.log` |

- 减号删当前（iPad）细节：重建同队列（Mine Mine 暂停 00:28）→ 编辑态点当前行减号，Mine Mine→公主病（下一首），暂停→播放；迷你播放器收起后显示「公主病」播放中（`seg_33_minus_mini`，AX `mini.expand`=「展开正在播放：公主病」、`mini.play_pause`=暂停）。全序由 p5b 补采完成（P5B_RESULT n=110，order_ok=True；补采时播放已推进至超跑女神、暂停 01:19，顺序不受播放推进影响）。
- 减号删当前（13）细节：编辑态点「删除 暗号」后暗号移出队列，后继龙拳从头播放（00:02，删除前暂停 00:30、后继未保持暂停）；迷你播放器「展开正在播放：龙拳」+ 暂停按钮（播放中），全屏播放器同步为龙拳。
- 左滑删当前（p6b）细节：重建同队列（Mine Mine 暂停 00:28）→ 非编辑态左滑当前行（W3C Actions，travel=150pt、dur=300ms，一次露出「删除」按钮 x=[973, 1024]）→ 点「删除」；迷你播放器「公主病」播放中（`seg_47_swipe2_mini`）。逐字段对照减号：当前曲目 公主病=公主病；播放态 播放=播放；进度 00:07 vs 00:05（差 2s 为捕获耗时差，均从 00:00 起播）；队列 110=110（捕获口径）、顺序同为原序去 Mine Mine；迷你播放器同为公主病/暂停钮（播放中）。结论：两种删除路径行为一致。
- 删非当前（iPad）细节：编辑态减号删前一行迷魂曲、后一行公主病；删前行后当前索引 36→35；当前曲目、进度、暂停态全程保持。
- 删空细节：「清空」按钮路径（各跑重建时多次执行）点「清空」后 queue=None、可见条目 0、track_title=None，播放器关闭回专辑详情（`seg_09_clear_confirm`、`seg_09b_after_clear`）。逐行减号路径：p8 重建 183 首队列后编辑态逐行点减号（删当前时自动续播下一首、脚本随即暂停），删 160 达脚本循环上限（EMPTY_RESULT deletes=160，剩余可见惊叹号…超跑女神，当前惊叹号暂停 00:06）；续删脚本 `/tmp/nq_empty_cont.py` 再删 23 至空（末删 Mojito→cur=None），合计 183 删。空队列呈现：AX queue=None、titles=[]、mini=[]、empty_hints=[]（无空态文案，播放器直接收起）；`seg_64_empty_cont_result` 截图核无迷你播放器、无队列 UI。

## 失败/作废登记

无产品失败项。以下为手势/过程作废登记（均已重跑通过，不计产品失败）：

- **左滑首轮 p6 手势参数作废**：设备 iPad A16；iPadOS 27.2.1 (24B156)；窗口 1180×820（横屏）；默认字号；包哈希 `357bc5ec2bd045ae4382a991dfc56f03871915d40e26f4144d5d7a382d6883ed`；端点 `lagransun.cn:4534`（已配置，脱敏）。证据：`seg_40_swipe_before`、`seg_41_swipe_try350.png/xml`、`seg_41_swipe_try600.png/xml`、`seg_41_swipe_revealed`、`seg_42_swipe_after.png/xml`、`seg_43_swipe_mini`；日志 `/tmp/nq_p6_resume.log`。复现：`/tmp/nq_ipad.py` p6 长行程参数（dur350/end_off60、dur600/end_off40）左滑当前行 Mine Mine——AX 序列证明 try350 后公主病已消失、try600 后你好吗亦消失，最终点「删除」删 Mine Mine，合计 -3（捕获 111→108，当前→疗伤烧肉粽，order_ok=False）。判定：行程过长触发整行滑删（full-swipe 删除邻行），属手势参数问题、非被测功能缺陷；未用减号替代左滑。有效跑 p6b 参数 travel=150pt、dur=300ms 一次露钮重跑通过（见删除对照）。
- **减号首跑滚动误触作废**：iPad 减号首跑因滚动手势误触曲目（当前被切至你听得到并播放）作废，已改分段拖动 + 重建后校验重跑通过（p5/p5b）。属自动化过程问题，非产品缺陷。
- 覆装侧 13 `ios-deploy` 包装进程 rc=1 为 lldb safequit 退出伪影（InstallComplete 100% + Seq 20780→20788 证实成功），不作失败登记，见「逐台覆装」。

## 观察登记

- **iPad 本包 WDA 可见性**：时长 StaticText 与部分减号按钮在 WDA 快照中 visible=false（与行按钮 frame 重叠所致），frame、标签与截图渲染均正常；本轮量测以 AX frame 为主、像素扫描复核，数值见 `seg_measure.json`。竖屏队列打开时 AX elapsed 同为 visible=false 但值可读（转回横屏复核一致）。
- **13 编辑态 AX 行高**：编辑态队列行 AX frame 高度呈累积值、时长 StaticText 的 y 未随编辑行高更新（x 正确）；像素量测按编辑行实际中心扫描后与 AX x 一致，x 量测与本项判定不受影响。登记供实现方知悉。
- **13 入口②浏览列表无 Navidrome 行**：未保存连接不列入媒体库浏览列表，需经连接管理→媒体服务进入；属未保存连接的既有呈现，端点与表单与入口①一致。
- **全序滚动捕获截断**：full_order 滚动采集在「时光机」后终止（捕获 111 首，真实 183 首，删空实测）；顺序结论限于捕获前缀，删除增量与索引结论有效。建议后续全序采集改以删空计数或服务端曲目数校准。
- **删空呈现**：删末首后队列与播放器一并关闭、无空态文案（empty_hints=[]），与「清空」按钮路径呈现一致；本轮按实测登记。
- **Navidrome 曲库首页无账号标识**：iPad 两入口首页均无可见账号标识，同库判定以专辑数与首屏顺序为准（见双入口判定）。

## 终态与留下的状态

- **iPad**：启动台根横屏 1180×820（`seg_99_final_root` 截图核：DS918+ 在线、Navidrome 在线）；队列为空（183 首已删空）、当前曲目无、进度无、迷你播放器无（FINAL mini=[]、nas_status=在线）；非编辑态、无播放；Nastart pid 6702 全程不变。主题 `appearance.launchpadTheme`=glassDeck（流光）、`appearance.themeMode`=system（跟随系统）；字号为系统默认（本轮未改字号，偏好无字号键变化）。偏好核对（`prefs_end.plist` 22:46 导出 vs 覆装基线 `prefs_final.plist` 18:08，diff 见 `prefs_diff_final_end.json`）：键数 41→40；changed 仅 2 个运行时键（`diagnostics.entries.v1`、`nastart.audio.recentPlayback.v1`，均为 data 增长）；removed 1 键 `nastart.subsonic.queue.v1.63463f2858b0ea12955910af`（Subsonic 队列持久化 data 48511 字节，队列删空后键被移除，属运行时队列状态、非配置变更；基线 diff 工具 RUNTIME_KEYS 白名单未含此键，故工具 pass=false，nonruntime_changed=[]）；host `http://192.168.1.64:5000` 不变、self_signed=false 不变、账号哈希一致、主题/模式/Plus 覆盖/iCloud 开关均不变。结论：仅运行时键差异，host/主题/字号不变。
- **iPhone 13**：启动台根（`s4_02_final_root`/`s4_04_final_root2`），已退出编辑、暂停播放；当前曲目《暗号》暂停于 00:31，迷你播放器在启动台根呈现（暂停态）；队列 = 重建队列去掉《半岛铁盒》《龙拳》后的 library 作用域队列（可见序：爱在西元前、安静、半兽人、暗号、火车叨位去、分裂、爷爷泡的茶……）。终局偏好核对（`s4_prefs_final.json`/`s4_prefs_diff.json`，对比覆装后基线 prefs_final）：48 键无增减，仅运行时键变化（`diagnostics.entries.v1`、`nastart.audio.recentPlayback.v1`），非运行时键 0 改动；DSM host 仍 `lagransun.cn:5001`，主题 glassDeck、themeMode system、默认字号不变。终局复核：Navidrome 仍「警告」未登录（启动台行 + `s4_04`）；Jellyfin 仍已登录（`s4_03_jellyfin_final_recheck`，「Jellyfin 资源库已连接」）。
- 全程未登录/登出、未输入凭据、连接页只读未保存；NAS/证书/Agent 配对/Plus 未动；Tailscale 与 A1 监控未动。13 留下的《暗号》00:31 暂停与删后队列为本轮测试留下的状态（iPad 队列已删空、无播放留存）。

## 沿用窗口（本轮未验）

A6 的 `media.item.info/actions`（待回退片架有条目）、原生 VoiceOver 实听、iPhone 18 字形裁定与 USB 补采、Apple TV 遥控——各自窗口，登记沿用，本轮未验（18 与电视本轮未装新包）。

## 中断与续跑登记

- 2026-12-17 20:04 左右用户拿起 iPad（`seg_33` 摄于旋转动画，窗口转 820×1180 竖屏）；20:05 前台 `com.apple.mobilemail`。按约束停手：p5 减号删除后全序 after 捕获被中断，后由 p5b 补采完成（顺序结论不受影响）。中断时包哈希 `357bc5ec…`、窗口 820×1180、默认字号（方向由横转竖为用户操作），证据 `seg_33_minus_mini.png/xml`。
- 续跑代理被基础设施重启终止，但 Mac 上脚本进程续跑：21:20 巡检时 p7 进程（PID 18861）仍在 Mac 上运行，收尾段有界等待至其 21:28 自然结束（PHASE_DONE p7）后接手，未争抢设备。此后 p8 删空（PID 20374，21:30–22:31）、续删 23 首（PID 25968，22:32–22:42）、p9 终局恢复（22:43–22:45）均在前台守卫（Nastart pid=6702、1180×820）通过后执行，任一阶段前台未离开 Nastart。22:46 终局偏好导出核对，22:47 iPad 汇总终版。iPad 段全部条目已完成并恢复终局，无未完成项。

## 证据索引

`~/Library/Application Support/Nastart/DebugEvidence/2026-12-17-navidrome-queue-delete/`：

- 基线：`00_prebuild.txt`、`01_build_summary.txt`、`02_baseline_summary.md`、`build.log`、`git_status.txt`、`handoff_codex.md`、`app_path.txt`。
- `ipad/`：`lookup_pre/post.json`、`install.json`、`install.log`、`prefs_pre/post/final/end.plist+json`、`prefs_diff_pre_post/pre_final/final_end.json`、`00_preinstall`、`01_postinstall_launch`、`02_connection_detail`、`03_final_root`；复验段 `seg_00_launchpad`、`seg_01_entry1_service`、`seg_02_entry1_result`、`seg_03_storage_media`、`seg_04_storage_navidrome_row`、`seg_05_entry2_library`、`seg_09_clear_confirm`、`seg_09b_after_clear`、`seg_11_land_s1`、`seg_12_land_s2`、`seg_13_land_s2_10s`、`seg_14_land_s3`、`seg_21_port_s1`、`seg_22_port_s2`、`seg_23_port_s2_10s`、`seg_24_port_s3`、`seg_25_land_restored`、`seg_30_minus_before`、`seg_31_minus_edit`、`seg_32_minus_after`、`seg_33_minus_mini`、`seg_34_p5b_resumed`、`seg_35_p5b_fullorder`、`seg_40_swipe_before`、`seg_41_swipe_try350`、`seg_41_swipe_try600`、`seg_41_swipe_revealed`、`seg_42_swipe_after`、`seg_43_swipe_mini`、`seg_44_swipe2_before`、`seg_45_swipe2_try150`、`seg_45_swipe2_revealed`、`seg_46_swipe2_after`、`seg_47_swipe2_mini`、`seg_50_noncur_edit`、`seg_51_noncur_after_prev`、`seg_52_noncur_after_next`、`seg_53_noncur_done`、`seg_60_empty_edit`、`seg_60_empty_progress20/40/60/80/100/120/140`、`seg_61_empty_result`、`seg_62_empty_postexit`、`seg_64_empty_cont_result`、`seg_65_empty_cont_postexit`、`seg_99_final_root`（均 .png+.xml 配对）、`seg_measure.json`、`section_summary.md`；日志 `/tmp/nq_p5.log`、`/tmp/nq_p5b.log`、`/tmp/nq_p6_resume.log`、`/tmp/nq_p6b.log`、`/tmp/nq_p7_resume.log`、`/tmp/nq_p8_resume.log`、`/tmp/nq_empty_cont.log`。
- `iphone13/`：`lookup_pre/post.json`、`install.log`、`prefs_pre/post/final.plist+json`、`prefs_diff_pre_post/pre_final.json`、`00_preinstall`、`01_postinstall_launch`、`02_connection_detail`、`03_final_root`；复验段 `s1_01_navidrome_service_detail`、`s1_02_navidrome_entrance1_library`、`s1_05_storage_media`、`s1_09_services_manage`、`s1_11_navidrome_entrance2_detail`、`s1_12_navidrome_entrance2_library`、`s1_15_jellyfin_home`、`s1_16_audiostation_home`、`s2_04_queue_state1_before_edit`、`s2_05_queue_state2_editing`、`s2_06_queue_state2_after10s`、`s2_07_queue_state3_after_edit`、`s3_01`、`s3_02`、`s3_03`、`s3_04_miniplayer_after_delete_current`、`s3_05`、`s3_06`、`s3_07`、`s3_08`、`s4_02_final_root`、`s4_03_jellyfin_final_recheck`、`s4_04_final_root2`（均 .png+.xml 配对）、`s4_prefs_final.json`、`s4_prefs_diff.json`、`section_summary.md`。
