# Gemini → Antigravity 转接文档：Nastart 项目开发与真机验收交接

日期：2026-11-29  
仓库路径：`/Users/lagransun/workspace/Nastart`（iOS/tvOS 工程：`ios/Nastart/`）  
基线：`main` HEAD `aa35948e` + 当前工作区未提交改动  
内部版本：`0.1.0/1`（Bundle ID：`com.changliwen.nastart`）

---

## 一、开发背景与协作约定

- **项目定位**：Nastart 是面向个人 NAS（DS918+）与自建媒体生态的 iOS / tvOS 客户端，整合存储浏览（SMB/FTP/File Station）、媒体库（Jellyfin / Emby / Plex / Navidrome）、NAS Agent 运维监控及 CloudKit 同步。
- **分工模式**：
  - 主控端（当前由 Antigravity 接手评估）负责需求拆分、环境调试、真机验收与文档记录。
  - 代码实现与大改动交由 Codex（或高级实现模型）；给 Codex 的可执行指令一律使用围栏代码块。
  - 用户风格直接，汇报只给结论、失败证据与实际运行结果。
- **硬性红线**：
  1. 绝不拿 `video/downloads/interesting` 文件夹下的视频做任何调试/测试。
  2. 绝不退出 Tailscale 或破坏远程访问；不要动后台定时任务（Mac `~/oci_ad1_monitor.sh`、Azure 额度监控、NAS 周日备份）。
  3. 绝不删除 `~/Library/Logs/Nastart-StoreKit-fc4HDh/DerivedData/SourcePackages`（2.4 G 离线 SwiftPM 依赖，未来构建必需）、`~/Downloads` 或用户文档。
  4. 绝不复述或保存密码、token、chat ID、私钥等凭据。
  5. 描述文件注意期限：当前 App 与 WDA Runner 描述文件均于 **2026-12-02** 到期。

---

## 二、当前开发需求与大目标进展

总纲：`docs/project/BIG-TARGETS-ROADMAP.md`

| 模块/大目标 | 当前状态 | 说明 |
|---|---|---|
| **1. Cloud 同步（本地部分）** | 已验收 | 第 1–5 件全部通过；生产 CloudKit 容器延后至开通付费开发者计划（$99/年）。 |
| **2. NAS Agent** | 已验收 | 第 1–9 件完成，Docker `0.5.1` 已装 NAS；Onboarding 第 3 件（安装脚本+品牌分流向导）已发 Codex 待交回。 |
| **3. Plus 与发布** | 进行中 | 第 1 件 StoreKit 代码完成（Sandbox 验收延后）；第 2 件隐私清单、第 3 件许可已验收；第 4 件无签名归档通过（Release 签名需付费计划）；第 5 件提交未开始。用户已决定暂缓开通 $99/年付费计划，上架前须定夺 GPL 分发取舍（KSPlayer / FFmpegKit 6.1.4 为 GPL v3，MobileVLCKit 3.7.3 为 LGPL v2.1）。 |
| **4. 其他媒体服务** | 进行中 | 第 1 件 Emby 源码已由 Codex 交回（`docs/archive/handoffs/2026-11/CODEX-2026-11-26-OTHER-MEDIA-PIECE-01-EMBY.md`），待隔离 Emby 环境真机验收；Plex/Navidrome 待排期（Audio Station 不做）。 |
| **5–7. SFTP/FTP、事项通知、Apple TV** | 待开始 | tvOS 测试包已建好（SHA `3e51d42a…`），受 devicectl/CoreDevice 4016 阻塞，用户决定放最后。 |
| **8. 播放打磨** | 已暂缓 | PX-04 清晰度入口暂缓不恢复。 |
| **独立主线：播放器基础功能（1→6）** | **第 3 件验收中** | 第 1 件（队列与上下曲）、第 2 件（循环/随机/正在播放列表，包 `79d9a4f5`）已验收；**第 3 件（迷你播放器）待修复 UI 遮挡后复验**；第 4–6 件（音频断点续播、视频手势与比例、睡眠定时）排在其后。 |

---

## 三、最新进展与第 3 件（迷你播放器）真机实测结果（2026-11-29）

### 1. 环境与构建
- **Mac 磁盘清理**：已完成，`/System/Volumes/Data` 当前可用 **29 Gi**（离线 `SourcePackages` 2.4 G 保留在原位）。
- **签名构建**：通过 GUI Terminal + `/Applications/Xcode-26.6.app`（17F113）+ 离线 `SourcePackages` 成功编译签名 Debug 包（`BUILD SUCCEEDED`，`BUILD_EXIT=0`，2026-11-29 14:25:05 +0800）。
  - 产物路径：`~/Library/Logs/Nastart-Piece3-20261129/DerivedData/Build/Products/Debug-iphoneos/Nastart.app`
  - 主程序 SHA-256：`0fc2ee53514e029cae7d0fca3f1d92d7cfb6f88717f1126013c30b2d42052027`
  - 已保留数据覆盖安装至 **iPhone 13** 与 **iPad A16**。

### 2. iPhone 13（`00008110-001E543122E0401E`，iOS 16.3.1，WDA 8168）实测
使用 DS918+ 真实 NAS 样本 `home/Nastart-Lyrics-Test/`（`内嵌样本.flac`、`旁路样本.flac` + `旁路样本.lrc`）：

- **已验证通过**：
  - 全屏起播 `内嵌样本.flac`（44.1 kHz | FLAC，进度 00:05/01:00，显示内嵌歌词）→ 点「收起播放器」进入迷你条（显示红色内嵌封面、`内嵌样本`、暂停/下一曲/关闭按钮）。
  - 迷你条「暂停」→「播放」状态切换正常。
  - 全屏/迷你条切换至 `旁路样本.flac` 后，展开全屏播放器显示 `旁路样本`、进度推进（00:03→00:06）、歌词视图同步切为 `旁路第一行` / `旁路第二行`，队尾时「下一曲」置灰（`enabled=false`）。
  - 点击迷你条「停止并关闭播放器」或在「正在播放列表」点击「清空」后，声音释放、迷你条消失。

- **发现阻塞缺陷（F3：迷你条遮挡底部 Tab Bar）**：
  - **现象**：在 iPhone 13（390×844）收起全屏播放器后，迷你条位于 `y=758..802`（高 44 pt），**完全覆盖在底部 Tab Bar（`启动台` / `设备` / `事项` / `我的`，位于 `y=762..810`）之上**（实测截图 `/tmp/p3_13_mini_1.png` 与 WDA 控件坐标已确认）。
  - **影响**：点击 `设备` Tab 中心 `(146, 786)` 实际命中了迷你条的 `展开正在播放：内嵌样本` `(12, 758, 234, 44)`，直接重新拉起了全屏播放器；用户在迷你播放状态下**无法切换底部 Tab**，且页面最底部列表项（如根目录 `video` 在 `y=801`）也被遮挡点击不到。
  - **根因方向**：`CODEX-2026-11-29-PLAYER-BASICS-PIECE-03-MINI-PLAYER.md` 提到底部迷你条使用 60 pt 安全区域插入，但在 iPhone 13 `TabView` 布局下未浮在 Tab Bar 上方，而是叠在了 Tab Bar 区域上。

- **尚未完成验证项**：
  - iPhone 13：无封面音频样本显示音符占位、队尾关闭循环自然播完后迷你条自动消失、锁屏/控制中心实点、音频最小化状态下起播视频的互斥（因 `video` 行被迷你条遮挡导致上一轮导航中断）。
  - iPad A16（`00008120-000865400C920032`，iPadOS 26.6，WDA 8170）：已装包 `0fc2ee53…`，需完成全项验收（重点核对 iPadOS 26.6 顶部浮动 Tab Bar / 侧边栏下的迷你条位置与是否遮挡）。

---

## 四、当前开口项清单

1. **【最高优】第 3 件（迷你播放器）修复 F3 并完成双机验收**：让 Codex 修复迷你条覆盖 Tab Bar 问题 → 重新编译签名 Debug 包 → 完成 iPhone 13 剩余项 + iPad A16 全项验收。
2. **Jellyfin F1（Answer Me 1988 无法播放）**：已定性为 NAS 源文件损坏（整季 20 集 MKV 非 EBML 头），待用户更换健康片源后用 iPhone 13 复测。
3. **Emby 第 1 件验收**：待隔离 Emby 测试环境就绪后执行登录/读库/播放/续播验收。
4. **Agent Onboarding 第 3 件**：待 Codex 交回安装脚本与品牌分流向导后验证。
5. **其他待办/等用户决定**：
   - App 与 WDA 描述文件 **2026-12-02** 到期续签（或届时切换付费计划）。
   - iPhone 18 歌词补测（WDA 8171）。
   - Apple TV 更新（tvOS 包 `3e51d42a…`，等用户决定重启 Mac 后处理）。
   - `video/media` 151 个空目录清理（清单在 NAS `/tmp/empty_all.txt`，等用户只读核对）。
   - GPL 分发取舍（上架前由用户拍板）。

---

## 五、后续工作计划（建议按序推进）

1. **向 Codex 下发 F3 修复指令**（要求迷你条悬浮在 `TabView` Tab Bar 上方且不遮挡页面底部内容，iPadOS 26.6 同步适配）。
2. **回归构建与双机验收**：用下方签名构建命令重新出包并覆盖安装 iPhone 13 + iPad A16，逐项补齐第 3 件验收表，输出验收记录 `docs/archive/handoffs/2026-11/MUSE-TO-CODEX-2026-11-29-PLAYER-BASICS-PIECE-03-ACCEPTANCE.md`。
3. **开启第 4 件（音频断点续播）**：第 3 件验收通过后，按 `PLAYER-BASICS-BREAKDOWN.md` 写第 4 件交接给 Codex。
4. **穿插闭环**：用户换好 Answer Me 1988 片源后顺手关闭 Jellyfin F1；Emby 环境就绪后验收第 4 大目标第 1 件。

---

## 六、关键构建与设备速查

- **签名 Debug 构建（须在 GUI Terminal 会话执行以访问登录钥匙串）**：
```bash
cd /Users/lagransun/workspace/Nastart && \
mkdir -p ~/Library/Logs/Nastart-Piece3-20261129 && \
DEVELOPER_DIR=/Applications/Xcode-26.6.app/Contents/Developer xcodebuild \
  -workspace ios/Nastart/Nastart.xcworkspace \
  -scheme Nastart \
  -configuration Debug \
  -destination 'generic/platform=iOS' \
  -derivedDataPath ~/Library/Logs/Nastart-Piece3-20261129/DerivedData \
  -clonedSourcePackagesDirPath ~/Library/Logs/Nastart-StoreKit-fc4HDh/DerivedData/SourcePackages \
  -disableAutomaticPackageResolution \
  -allowProvisioningUpdates \
  SWIFT_ENABLE_EXPLICIT_MODULES=NO \
  build | tee ~/Library/Logs/Nastart-Piece3-20261129/build.log | tail -n 20
```
- **装包与真机通道**：
  - iPhone 13：UDID `00008110-001E543122E0401E`（iOS 16.3.1，WDA `http://localhost:8168`，`/tmp/wda13.py`）
  - iPad A16：UDID `00008120-000865400C920032`（iPadOS 26.6，WDA `http://localhost:8170`，`/tmp/wda_ipad.py`）
  - iPhone 18：UDID `00008160-001468D401A0000A`（iOS 27.0，WDA `http://localhost:8171`）
  - 装包命令：`ideviceinstaller -u <UDID> install <Nastart.app路径>`（保留数据覆盖安装）
