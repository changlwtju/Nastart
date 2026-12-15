# Apple TV「设备」页入口分工盘点与双主题离线回归（2026-12-14）

## 盘点结论（不改产品界面，仅增补双主题全路径回归）

- 依据 [CODEX-2026-12-14-TV-SETTINGS-AND-IPHONE-DUO-REVIEW.md](CODEX-2026-12-14-TV-SETTINGS-AND-IPHONE-DUO-REVIEW.md) 与 [TVNASViews.swift](../../../../tvos/NastartTV/Sources/TVNASViews.swift) 对「设备」页全 7 个入口（「媒体与网络」：文件／网络／资源概览；「服务与维护」：服务资源／容器／套件／证书与安全）逐项核对 **可见内容 / 可做操作 / 遥控步数**。
- **结论：维持现有 7 格入口分工与排序，不删减或合并生产 UI（[TVNASViews.swift](../../../../tvos/NastartTV/Sources/TVNASViews.swift) 未改动）**，理由如下：
  1. **「资源概览」与「服务资源／容器／套件」无接口与职能重叠**：`TVDeviceOverview` 调用 `client.statusSnapshot()` 展示设备本体与可达摘要；`TVServiceDirectory` 调用 `client.discoverServices()` 展示发现的容器与套件服务。
  2. **「服务资源 / 容器 / 套件」各有不可替代职责，任何合并都会增加步数或隐藏能力**：
     - 删「服务资源」(`tv.device.services`)：虽让容器 (`4→3`) / 套件 (`5→4`) 在清流网格少 1 步，但会将「证书与安全」由第 3 行第 1 列（4 步：`Down×3 + Select`）推至第 2 行第 3 列（**5 步**：`Down×2 + Right×2 + Select`），**增加常用维护路线步数**；同时失去「全部（Docker + 套件）」跨类型混合搜索与汇总视图，且直接破坏既有接受探针 `TVLaunchTests.openDockerServiceDirectory`（[TVLaunchTests.swift](../../../../tvos/NastartTV/UITests/TVLaunchTests.swift#L3151-L3157)）。
     - 将「服务资源」改为仅放摘要+跳转链接：进入总览后再看条目会拉长至 **5～6 步**（比直接进「容器」4 步或原「服务资源」3 步更深），且仍破坏 `openDockerServiceDirectory` 直接浏览。
     - 删「容器」或「套件」：直接违反“保留容器和套件各自有用入口”，将最常访问的容器／套件拉长（清流 `4→5` / `5→6` 步）；且栈列主题下**仅「容器」(`kind == "容器"`) 启用双栏主从详情**（`usesStackedContainers`），删掉「容器」将丢失栈列双栏容器交互。
- **仅改动测试文件**：在 [TVLaunchTests.swift](../../../../tvos/NastartTV/UITests/TVLaunchTests.swift#L3596-L3678) 将顶栏完整往返回归抽为共用辅助方法 `verifyDevicesTabRoundTrip(theme:stacked:extraArguments:)`，同时覆盖 **清流深色 (`cleanGrid`)** 与 **栈列 (`commandCenter`)** 两条路线：顶栏首次 `Down` 落「文件」，逐一进入并返回「文件 / 网络 / 资源概览 / 容器 / 套件」全部按 `Menu` 回原卡并留存截图。未动启动台、播放器、AirPlay 或「我的」。

---

## 「设备」页关键入口能力与遥控步数对比

### 1. 各入口可见内容与可执行操作（[TVNASViews.swift](../../../../tvos/NastartTV/Sources/TVNASViews.swift)）

| 入口（ID） | 目标视图 | 可看到什么 | 可做什么 | 角色定位 |
|---|---|---|---|---|
| **文件** (`tv.device.files`) | `TVNASFiles(client:, path: "/")` | NAS 共享目录与多级文件列表、文件大小/修改时间 | 逐级浏览、直接播放 NAS 视频/音频、查看文件信息 | 媒体与文件直达 |
| **网络** (`tv.device.network`) | `TVConnectionInfo` | 会话配置地址/协议/端口/账号、各网卡接口详情（IP/掩码/网关/MAC/MTU/速率）、地址线索与启动台迁入的诊断批次 | 核对连接参数、加载与导出脱敏 DSM 诊断（只读，不改 NAS） | 连接详情与排障 |
| **资源概览** (`tv.device.overview`) | `TVDeviceOverview` | 设备名、型号、DSM 版本、开机时长、温度、CPU/内存/硬盘占比、已用与可用容量、可达性/TLS/Agent 摘要 | 顶栏「刷新」重新拉取 `client.statusSnapshot()` | 硬件与状态总览 |
| **服务资源** (`tv.device.services`) | `TVServiceDirectory(kind: nil)` | `全部 / Docker / 套件` 分段统计与全量服务卡片（名称、自动嗅探标签、标题/详情） | 刷新、分段切换、关键字跨类搜索、直开 Jellyfin 或进 `TVServiceDetailView`（QR 码、脱敏指纹、启动台可见开关） | 跨类别汇总与全量检索 |
| **容器** (`tv.device.containers`) | `TVServiceDirectory(kind: "容器")` | 仅 Docker 容器（清流下分组网格；栈列下左列列表 + 右栏内嵌详情 `usesStackedContainers`） | 刷新、搜索、栈列右栏切入详情及关闭回原行、QR 码、启动台可见开关 | Docker 容器专项详情 |
| **套件** (`tv.device.packages`) | `TVServiceDirectory(kind: "套件")` | 仅已安装 DSM 套件（按分类分组） | 刷新、搜索、进 `TVServiceDetailView` 看套件信息/端口/QR 码/启动台可见开关 | NAS 套件专项详情 |
| **证书与安全** (`tv.device.security`) | `TVCertificateSecurity` | HTTPS/系统校验与 DSM `SYNO.Core.Certificate.CRT` 证书清单 | 顶栏「检查证书」重新拉取 | 传输安全与证书明细 |

### 2. 遥控实际步数对比（起点：顶栏 `tv.tab.devices` 已切换且焦点仍在顶栏）

| 目标入口 | 清流/流光（3 列网格）当前步数 | 栈列（单列列表）当前步数 | 按 `Back/Menu` 返回落点 | 若强行合并/删卡片后的变化与得失 |
|---|---|---|---|---|
| **文件** | `Down → Select` (**2 步**) | `Down → Select` (**2 步**) | 回到「文件」 | 保留首排首位（不可动） |
| **网络** | `Down → Right → Select` (**3 步**) | `Down×2 → Select` (**3 步**) | 回到「网络」 | 保留（与概览/连接详情职责不同） |
| **资源概览** | `Down → Right×2 → Select` (**4 步**) | `Down×3 → Select` (**4 步**) | 回到「资源概览」 | 保留（唯一硬件/容量总览） |
| **服务资源** | `Down×2 → Select` (**3 步**) | `Down×4 → Select` (**5 步**) | 回到「服务资源」 | 若删：容器/套件少 1 步，但**证书增至 5 步**、失跨类搜索且破验收链路 |
| **容器**（直达） | `Down×2 → Right → Select` (**4 步**) | `Down×5 → Select` (**6 步**) | 回到「容器」 | 若改由服务资源二级进：需 **5 步+** 且失去栈列双栏 |
| **套件**（直达） | `Down×2 → Right×2 → Select` (**5 步**) | `Down×6 → Select` (**7 步**) | 回到「套件」 | 若改由服务资源二级进：需 **6 步+**，增加常见路径步数 |
| **证书与安全** | `Down×3 → Select` (**4 步**) | `Down×7 → Select` (**8 步**) | 回到「证书与安全」 | 保留（独立安全明细入口） |

> 本批未做纯视觉调整或强行删减卡片，故所有路径**改前与改后步数保持不变**；在栈列下通过 `TVLaunchTests` 补充了单列垂直导航路径验证（`files → network → overview → [services →] containers → packages`）。

---

## 最终验证结果（末次编辑后执行）

- **tvOS 单元测试**（Apple TV 模拟器 `8AC459A5-42DE-48F5-8003-C26B19B4E969`、`ARCHS=arm64 ONLY_ACTIVE_ARCH=YES`）：
  - `NastartTVTests`：**`142/142` 通过**（`0` 失败）。
- **tvOS 离线遥控 UI 回归**（同模拟器）：
  - `TVLaunchTests` 定向 **`13/13` 通过**（含清流深色 `testDevicesTabFirstDownLandsOnFilesAndKeepsRowReturnFocus`、栈列 `testStackedDevicesTabFirstDownLandsOnFilesAndKeepsRowReturnFocus`、以及容器/文件/设置/事项/音乐/剧集回归，`0` 失败）。
  - 独立采集 4 张双主题模拟器截图（已核实焦框落位，存放在当前会话产物目录）：
    - 清流深色首次 `Down` 落「文件」：`tv_devices_cleangrid_first_down_files.png`
    - 清流深色逐项进出返回「容器」：`tv_devices_cleangrid_return_containers.png`
    - 栈列首次 `Down` 落「文件」：`tv_devices_stacked_first_down_files.png`
    - 栈列逐项进出返回「套件」：`tv_devices_stacked_return_packages.png`
- **tvOS 通用真机构建**（`ARCHS=arm64 CODE_SIGNING_ALLOWED=NO`）：
  - `generic/platform=tvOS` `Debug` 与 `Release` **均 BUILD SUCCEEDED**（正式真机签名发布维持有效 CloudKit 描述文件门槛）。
- **文档检查**：运行 `python3 scripts/check_documentation.py && git diff --check`，`0` 缺失链接。

---

## 真机验收状态与交接给 Muse 的边界

- **当前已装包（`45573ae6…`）**：已保数据装机且 DSM 在线；本批仅新增测试未改产品界面，因此无需为本盘点单独重构（若「我的」重组已上该机，可同窗顺带复核设备页）。
- **仍待 Muse 现场验证（不得记为已通过）**：
  - 「我的」页面在**清流深色与栈列**两种主题下的**实体 Siri Remote 回焦**（`播放器 / 外观 / 启动台设置`）、**两级 Back 回焦**（`播放器 → 连接管理 → 播放器`）及 **NAS 断开确认取消**；
  - 「设备」页在**栈列**及**实体 Siri Remote** 下顶栏首次 `Down` 落「文件」及进出「文件 / 网络 / 资源概览 / 容器 / 套件」按 Back 回原卡；
  - **带已有真实待办行的「待办详情」Back 回原行**；移动端 AirPlay 实声三轮录音按独立窗口继续。
