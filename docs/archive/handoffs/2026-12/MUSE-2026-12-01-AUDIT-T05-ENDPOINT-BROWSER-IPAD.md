# T05 真机验收（iPad A16）— DSM 端点、探活与文件浏览

- 验收日期：2026-12-01 15:35–16:13 +08:00
- 验收人：Muse（真机验收）
- 交接来源：`GEMINI-2026-12-01-AUDIT-T05-ENDPOINT-BROWSER.md`（T05 离线/模拟器 33/33 通过）

## 设备与包身份

| 项 | 值 |
|---|---|
| 设备 | iPad A16（iPad15,7），iPadOS 26.6，UDID `设备尾号 920032`，USB 连接 |
| WDA | 16.1.5，iproxy 8170，SID `B60BAD71-F576-430E-9356-5680788E21A0`（会话极不稳定，单脚本内连续执行；开关须 200 ms 按住点按） |
| 新包路径 | `/Users/lagransun/Library/Logs/Nastart-T05-20261201-t153140/DerivedData/Build/Products/Debug-iphoneos/Nastart.app` |
| 构建 | Xcode 26.6 Debug，2026-12-01 15:31:58–15:32:53 +08:00，`BUILD SUCCEEDED` |
| Nastart SHA-256 | `e5b520b5d35305c8702850c8f6dd33fa891d52d9c9ed3cb191295abcecc8fe13` |
| dylib SHA-256 | `39521cb728a99c9d94b16860de236d8b39ccf1a0d606fcdda704c71df17eeea4` |
| 描述文件 | `a2e036c3-11a9-445b-b4a1-8cf8d2baddfe`，到期 2026-12-08 10:12:16 +08:00 |
| 旧包 | 返工包 `2550c2e2`（T04 返工回归已验） |

## 步骤 1：核设备与安装 — 通过

- fresh 核 iPad 型号/系统/UDID/USB 连接一致；已装包核为 `2550c2e2`。
- 保留数据覆盖安装新包成功 15:35:16（`devicectl device install app`，未卸载、未清容器），新容器 `C50BA6FD-F45C-4D4F-9FA8-32525F232D24`，进程 PID 6495 路径即新容器，双哈希与任务一致已核。
- 普通启动到启动台：DS918+ 在线、NAS 状态正常、CPU 21%、内存 21%、硬盘 5%、DSM 在线、Homepage/Jellyfin/qBittorrent/MetaCubeXD/code-server 在线，Radarr/Sonarr/Prowlarr/Home Assistant 为警告（真实服务状态），Agent 未配对（预期）。
- 证据：`shot_ipad_t05_01_launchpad.png`。

## 步骤 2：连接与端点隔离/探活

### 2a 访问位置分段选择器 — 通过（附 1 处文案缺失 + 1 次 2FA 弹框）

- DSM 详情页确认：访问地址 `https://nas.example.invalid:5001`（域名+端口原配置保持）、状态 在线、响应耗时 177 ms（后 167 ms）、最近检查 1 秒；头部绿点与状态文案与启动台卡片一致。证据 `shot_ipad_t05_04_dsm.png`。
- 「添加 NAS」表单（启动台右上「添加」→「添加 NAS」）确认内网/外网分段选择器存在：初始选中外网（AX 树外网按钮 `value="1"`、traits `Selected`），主机预填 `nas.example.invalid`、端口 `5001`、协议 HTTPS、「始终使用此地址」开关开。点内网后选择器切换为内网选中，协议行变橙色可交互，主机/端口值未被重置（修复点成立：改端口/路径不再重置手工所选 `.local`/`.remote`）。证据 `shot_ipad_t05_11_conn.png`、`shot_ipad_t05_12_lan.png`。
- **文案缺失（小）**：AX 树与可见界面中均无字面「访问位置」标题文本，分段控件独立存在、无标题。建议补标题或确认设计如此。
- **异常（15:44，仅 1 次）**：点「连接协议」行后弹出模态「连接失败／DSM 需要双重验证代码，或验证码已失效，请重新输入 2FA 验证码后再连接。」（`shot_ipad_t05_13_proto.png`）。内网切换或协议行点按其一触发了一次真实连接尝试，遇 DSM 2FA 失效；与 T01 iPad 轮同类事件一致，属 2FA 码过期而非密码错误。已点「好」关闭弹框、点「取消」关闭添加 NAS 表单，未保存、未点连接；15:46:01 核启动台 DS918+ 在线、DSM 在线，原保存连接未受影响。
- Tailscale/单标签域名协议解锁：**未测**。表单交互会触发真实连接尝试且 iPad WDA 文本输入不可靠（本轮元素 `/value` 端点实测可用，见 2b，但协议行点按即触发连接尝试，无法安全构造单标签域名场景），按任务约定记未测。

### 2b 自定义覆盖端点 — 通过（已删除恢复）

- 对象：Prowlarr（原访问地址 `https://nas.example.invalid:9697`，状态 警告，响应耗时 15 ms）。
- 详情页「设置访问地址」打开表单，字段预填原地址；经 WDA 元素 `/value` 端点清空并写入 `http://192.0.2.10:9696`（读回确认），点「保存」。Mac 侧预先核实：局域网 9696 返 302（Prowlarr 正常响应）、9697 返 400、公网 9697 返 302（与 9696 同源）。
- 保存后立即探活刷新：详情页访问地址变为 `http://192.0.2.10:9696`，响应耗时 17 ms（后 8 ms，内网延迟符合预期），最近检查 5 秒（保存前为 14 秒、若无新探活应累计至 100 秒以上），按钮由「设置访问地址」变为「修改访问地址」。证据 `shot_ipad_t05_16_saved.png`。
- 状态保持 警告：内网端点与公网端点均返 302 登录重定向，警告源于探活结果内容而非可达性，覆盖前后一致，非覆盖失效。
- 删除恢复：点「修改访问地址」→ 表单出现红色「恢复自动识别地址」→ 点按后访问地址恢复 `https://nas.example.invalid:9697`，按钮恢复「设置访问地址」，响应耗时 26 ms、最近检查 10 秒（恢复后重新探活）。证据 `shot_ipad_t05_17_edit.png`、`shot_ipad_t05_18_reverted.png`。16:12:57 启动台复核 Prowlarr 仍为 警告（原始状态）。

### 2c 三页状态一致 — 通过

- Prowlarr：启动台主卡 ● 警告（`shot_ipad_t05_01/09/19/40`）＝ 详情页头部橙点 ＋ 状态：警告（`shot_ipad_t05_02/16/18`），一致。
- 抽屉项：Prowlarr/Radarr/Sonarr/Home Assistant 各在 AX 树中仅出现一次（主卡），不在「其他已发现服务与容器 (33)」抽屉内；抽屉内为 33 个未识别/后端组件/已停止项目。改用抽屉项 Nastart Agent 验证同源 wiring：抽屉行「Nastart Agent、警告」＝ 点入详情页头部橙点 ＋ 状态：警告（访问地址「暂无可访问地址」，CPU/内存 `-`）。证据 `shot_ipad_t05_19_drawer.png`、`shot_ipad_t05_20_agentdrawer.png`。
- 抽屉其余项状态词均为真实值：`nastart-agent-discovery`/`nastart-agent-spk-agent-1`/`nastart-agent-spk-proxy-1` 为 未知，Node.js v20/v22、OAuth Service、Python2、QuickConnect、SMB Service 等为 在线。

## 步骤 3：文件浏览与设备诊断

### 3a 空子目录不触发全量快照刷新 — 通过

- 路径 `/rescue/recycle_bins/homes/changlwtju/Photos` 为空子目录，打开后原地显示「暂无文件」空态，无加载指示、无强制跳回、无全局刷新 UI（AX 树仅 `Photos`/`文件`/`暂无文件`）。证据 `shot_ipad_t05_29_empty3.png`。
- 沿途非空目录均正常列出：`/home`（code-server、DS Player、Nastart-DebugEvidence、Nastart-Lyrics-Test、Photos、working、backup_nas.sh 922 B）、`/rescue`（eaDir_original、recycle_bins、restore_work、video_damaged）。

### 3b 子目录搜索不误命中父路径 — 通过

- 在 `/home` 打开搜索（「搜索文件」），输入父路径关键字 `home`（元素 `/value` 端点写入，读回确认）：结果「没有符合搜索条件的文件。」——7 个子项均未被误命中。证据 `shot_ipad_t05_32_search.png`。
- 正向对照：搜 `Photos` 仅返回 Photos 文件夹 1 项，搜索按名称匹配正常。

### 3c 加载中断后重进不误显示空文件夹 — 通过

- 进 `/video` 后立即返回中断加载，再重进：正常列出 `downloads`、`media`，未出现误报的「暂无文件」。证据 `shot_ipad_t05_33_reenter.png`。

### 3d 文件详情「外部打开」— 通过（未实际外发）

- 文件：`/video/media/TV/庆余年 (2019)/Season 1/庆余年.2019.S01E01.mp4`（1.1 GB）。文件详情页「操作」区有「播放」与「外部打开」两项。证据 `shot_ipad_t05_34_file.png`。
- 点「外部打开」后顶部弹出选择器，仅含「其他 App」一项（外部打开流程可用）。未点「其他 App」，未触发下载/分享/外发；点空白处关闭选择器，回到详情页。证据 `shot_ipad_t05_35_openext.png`。
- 注：`/video/media/movie` 下试开的三个电影文件夹（A Touch of Sin、南方车站的聚会、好东西）均为空（暂无文件），属真实数据状态，非产品问题；未进入 `video/downloads/interesting`（调试禁区）。

### 3e 截断提示（25,000 条）— 未测

- 无此种目录。iPad 上「我的 FTP」为 2,292 个视频文件（存储与媒体页实测），未达 25,000 截断阈值；未为测试造 25,000 个文件。

### 3f 设备诊断行真实计算 — 通过

- 设备 → 资源概览（DS918+）：DSM 版本 DSM 7.4.1-90080 Update 1、运行时间 19天8小时、连接方式 DSM、证书 剩余 64 天、SSH 服务 开启、内存 RAM 3.4 GB / 16 GB、硬盘 375 GB / 7.0 TB、可用存储 6.6 TB。
- 诊断区：服务可达性 正常、证书监测 正常、Agent 健康度 未连接——三行均为真实计算值（Agent 未配对时正确反映未连接，非写死）。证据 `shot_ipad_t05_37_overview.png`。

### 3g Agent 状态收敛 — 部分验证

- 设备 → Nastart Agent 状态页：16:07:16 模式 未配对、SSH 服务 开启、「Agent 尚未配置／每台设备需单独配对，点击前往配对 Agent」。停留观察至 16:12:08（约 5 分钟），状态保持 未配对，无误翻为已连接/在线。证据 `shot_ipad_t05_38_agent.png`、`shot_ipad_t05_39_agent5m.png`。
- 15 分钟陈旧窗口未等满（仅观察约 5 分钟），且本机无已配对 Agent、无健康时间戳可转陈旧，记部分验证。未尝试配对（无配对码，iPad 未配对为预期状态）。

## 步骤 4：切网与 119 — 未测（无授权窗口）

- 未切出 Wi-Fi、未断网。切网剥离过期内网地址、iPhone 18 固定域名+端口、过期 SID 触发重建恢复三项记未测。

## 恢复原状确认（16:12:57 启动台复核）

- 自定义覆盖端点已删除：Prowlarr 访问地址恢复 `https://nas.example.invalid:9697`，状态 警告（原始状态）。
- DSM 仍为域名+端口（`https://nas.example.invalid:5001`），未改内网 IP；未改 NAS/VPN；未动 iPhone 18；未在套件中心点修复/重新安装 Agent。
- iPad 仍为未配对预期状态；DS918+ 在线、DSM 在线、硬盘 5%；Radarr/Sonarr/Prowlarr/Home Assistant 仍为警告（真实服务状态）。
- 未保存任何新 NAS 连接；添加 NAS 表单已取消关闭。

## 证据

Mac：`/Users/lagransun/Library/Application Support/Nastart/DebugEvidence/2026-12-01-audit/`，截图前缀 `shot_ipad_t05_`，本轮共 37 张（01–02、03、04–06、09–13、15–40，含 07/08 中间过程文件缺号说明：07、08、14 为无截图的过程步）。

## 结论

- 通过：1、2a（附文案小缺失）、2b、2c、3a、3b、3c、3d、3f。
- 部分验证：3g（观察约 5 分钟，未满 15 分钟窗口）。
- 未测：2a Tailscale/单标签域名协议解锁、3e（无 25,000 条目录）、步骤 4 三项（无授权窗口）。
- 失败：无。
- 唯一产品侧备注：添加 NAS 表单的内网/外网分段选择器缺少字面「访问位置」标题文本（控件本身存在且工作正常）；DSM 2FA 弹框 1 次为验证码过期，非产品缺陷。
