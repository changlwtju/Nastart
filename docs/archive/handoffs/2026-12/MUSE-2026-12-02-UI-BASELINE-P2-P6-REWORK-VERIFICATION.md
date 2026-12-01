# 2026-12-02 P2 #6 返工真机复验报告（iPhone 13）

- **执行方**：Muse（真机验收；实现方 Gemini）
- **输入**：[Gemini P0–P3 交接 §四](GEMINI-2026-12-01-UI-BASELINE-P0-P3-FIXES.md)（P2 #6 返工根因与修复补录）
- **设备**：iPhone 13（iPhone14,5），iOS 16.3.1，UDID `00008110-001E543122E0401E`，USB
- **结论**：**3 项全部通过**。Jellyfin 回到「媒体」分组，刷新后稳定不退回。

## 一、包身份

- **主二进制** Nastart SHA-256 `5f5fa8f5f9e402a1b986074daaba5cd956bed7eee2e5a06960b049d16eedc8cc`（首 8 位 `5f5fa8f5`），126,097,360 字节，Xcode **27.2** Debug，GUI Terminal 构建 2026-12-02 05:35，BUILD SUCCEEDED，EXIT:0
- **源码**：HEAD `aa35948e`，`git diff -- ios` SHA-256 `205918b983951833d2f359006e282b1c3fa0b5d0a6a940ac605a7089696be946`（含 P2 #6 返工修复）；ENABLE_DEBUG_DYLIB=NO（project.pbxproj 1029、1070 行已核）
- KSPlayer `5cfe50a6…`、MobileVLCKit `b693c7cf…`（与 caa3a787 相同，未变）；`codesign --verify --deep --strict` 通过；描述文件 a2e036c3 至 2026-12-08 02:12:36
- **安装**：ios-deploy `--no-wifi --nostart` 保留数据覆盖安装，`[100%] InstallComplete`，EXIT:0；HouseArrest 备份前后偏好非诊断项 35 键、0 改动、全部一致；`connect.remembered.host` 未变

## 二、逐项结论

### 1. ✅ 管理页「已手动隐藏」置顶
打开「管理启动页服务」，顶部「已手动隐藏」分区第一屏直接显示 Jellyfin，Switch label 为「Jellyfin, Docker 端口直连, ·, 已识别 Web UI, ·, 已手动隐藏」，开关 value=0（AX 可见）。证据 `shot13_p2p6_01_manage.png` / `.xml`。

### 2. ✅ 抽屉副标题与排序
启动台底部「其他已发现服务与容器」副标题为「含 1 项已手动隐藏及 33 项未识别/后端/已停止项目」；展开后 Jellyfin 排首位，行内标注「已手动隐藏」，带「置顶显示」按钮。证据 `shot13_p2p6_04_drawer.png` / `.xml`。

### 3. ✅ 取消隐藏后媒体组稳定 3 项
在管理页打开 Jellyfin 开关（value 0→1，「已手动隐藏」分区随即消失），回启动台下拉刷新 DSM 一次，「媒体」分组显示 **Jellyfin（在线）、Radarr、Sonarr（3 项）**，刷新后不再退回「其他」；抽屉回落至 33 项、副标题恢复通用文案。证据 `shot13_p2p6_08_after_unhide.png` / `shot13_p2p6_09_after_refresh.png` / `.xml`。

## 三、补充核实

- 偏好中的隐藏覆盖已随开关清除：`nastart.launchpadServiceVisibility.v1` 由 `{"container|jellyfin|jellyfin/jellyfin:latest":false}` 变为 `{}`（空），`connect.remembered.host` 仍为 `https://lagransun.cn:5001`。
- **libzvbi 说明**：逐库 `codesign --verify`（含 `--strict`）仍报「sealed resource 缺失」，与 caa3a787 相同；但顶层 deep `--strict` 通过，且本次 ios-deploy USB 安装成功（InstallComplete），未触发签名问题，故未换 Xcode 版本重建。

## 四、两处注意

- **WDA 操作备注（非产品缺陷）**：抽屉首项的「置顶显示」按钮与底部「我的」标签栏重叠，点按误触到「我的」页，改走管理页开关完成；另开关的坐标点按两次未生效，改用 WDA 元素 click 才切换成功。建议后续复验优先用元素 click 点开关。
- **DSM 地址与任务描述不一致**：任务写 13 的 DSM 是内网 `http://192.168.1.64:5000`，但实测安装前后 `connect.remembered.host` 均为 `https://lagransun.cn:5001`（remote）。未改动它（保留数据原样），请确认 13 的 DSM 是否已改为域名+端口。

## 五、收尾

- 页面回到启动台（`shot13_p2p6_10_final.png`），DS918+ 在线，CPU 11%、内存 21%、硬盘 5%；无测试脏状态；WDA 会话已干净释放（DELETE 返回 null，复查「Session does not exist」）。
- 证据目录 Mac `/Users/lagransun/Library/Application Support/Nastart/DebugEvidence/2026-12-02-p2p6-13/`：截图 `shot13_p2p6_00`–`10`（含 01/04/06/07/08/09 的 AX `.xml`）、`install.log`、安装前/后/验证后三份偏好备份（`*preferences-private.plist`）。
