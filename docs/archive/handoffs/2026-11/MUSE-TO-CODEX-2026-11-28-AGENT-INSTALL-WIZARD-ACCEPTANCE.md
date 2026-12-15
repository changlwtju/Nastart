# 2026-11-28 Agent 一行安装与品牌向导验收（第 3 件）

结论：**验收通过，关单。** 三件至此全部完成，可出最终版一次装 NAS。

## 交回与源码

- 交回：`docs/archive/handoffs/2026-11/CODEX-2026-11-28-AGENT-INSTALL-WIZARD.md`
- `scripts/install_agent.sh`（221 行）：检测 Docker / DSM / systemd；Docker 路径拉
  `changlwtju/nastart-agent:<AGENT_VERSION>`、过滤代理、持久卷、`unless-stopped`；
  systemd 路径用内置源码、服务专用状态目录、`enable --now`；两路均校验 HTTPS
  `/healthz` 当前版本并输出 `show-config` 命令；同版本重复执行复用部署。
- `scripts/build_agent_installer.py`（45 行）：把 Agent 源码打成自包含安装脚本。
- `.github/workflows/deploy-website.yml`：从同一 `AGENT_VERSION` 组装 `install.sh`
  与 SPK，发布到 `https://nastart.lagransun.cn/install.sh` 与
  `https://nastart.lagransun.cn/nastart-agent.spk`。
- App：`ios/Nastart/Nastart/Features/Launchpad/AgentInstallWizard.swift`（129 行），
  五品牌（群晖/QNAP/TrueNAS/Unraid/通用 Linux），每品牌三步；群晖给 SPK 链接，
  其余给一行命令（带复制按钮）；点「我装好了，去配对」回配对页。
- 本地预检：`build_agent_installer.py` 生成 install.sh（39782 字节），`sh -n` 通过；
  `SPK_BUILD_NUMBER=0010 bash scripts/build_spk.sh` 结构校验通过（0.5.1-0010，
  SHA-256 `a0e7c591…1d44c7`）。
- 提交：`aa35948e`（Agent 0.5.1 + 一行安装 + Pages 下载；仅提交 Agent/脚本/工作流，
  iOS 文件仍在工作区未提交，App 构建直接用工作区）。

## Pages 发布（已验证）

- 工作流：run 46106858415（#3），status=completed，conclusion=success，
  sha=aa35948e，2026-11-28T04:17:39Z–04:18:01Z。
- `https://nastart.lagransun.cn/install.sh`：**HTTPS 200，39571 字节**，
  含 `nastart_release_version='0.5.1'` 与内置载荷，`sh -n` 通过。
- `https://nastart.lagransun.cn/nastart-agent.spk`：**HTTPS 200，71680 字节**，
  SHA-256 `ecdfaaaaaf670458191fcd45f8a323c4e035b58995798dc4092f41c09c055ef8`，
  INFO version=`0.5.1-0012`（工作流 SPK_BUILD_NUMBER=GITHUB_RUN_NUMBER+9，
  本次 run #3 故为 0012）。

## 干净 Docker Linux（test-dind，Docker 29.10.1，Alpine）

用官网 live install.sh 首装，全部通过：

| 检查 | 结果 |
| --- | --- |
| 首装 | 拉 `changlwtju/nastart-agent:0.5.1`，输出「Agent 0.5.1 已通过 HTTPS 自检」 |
| healthz | `{"ok":true,"version":"0.5.1"}` |
| 容器 | `nastart-agent`（healthy）+ `nastart-agent-proxy`，RestartPolicy=unless-stopped |
| 自启 | `docker restart nastart-agent` 后 healthz 仍 0.5.1 |
| 重复安装 | 再跑 install.sh，复用部署，healthz 仍 0.5.1（幂等） |
| 配对 | show-config 取码，POST /v1/pair 取 token，handshake 200 |
| 证书指纹 | 重启前后均为 `C5:38:1E:C0:15:2E:9C:1A:E3:09:F4:86:3D:2E:92:5E:4E:3F:F4:B5:E5:A9:FC:3F:EF:A2:D9:99:02:98:AE:7E`（不变） |
| 原 token | 重启后 handshake 仍 200（保留） |

## 干净 systemd Linux（test-systemd，Ubuntu 22.04 + systemd，无 Docker）

用官网 live install.sh 首装，全部通过：

| 检查 | 结果 |
| --- | --- |
| 首装 | 建 `nastart-agent-native.service` 并 enable，输出「Agent 0.5.1 已通过 HTTPS 自检」 |
| healthz | `{"ok":true,"version":"0.5.1"}` |
| 服务 | `systemctl is-active`=active，`is-enabled`=enabled，running |
| 自启 | `docker restart test-systemd`（模拟主机重启）后服务 active，healthz 0.5.1 |
| 重复安装 | 再跑 install.sh，复用部署，healthz 仍 0.5.1（幂等） |
| 配对 | show-config 取码，POST /v1/pair 取 token，handshake 200 |
| 证书指纹 | 重启前后均为 `FC:43:78:30:1A:6D:B0:A3:C9:5A:CA:B1:46:57:A4:C4:BE:ED:CD:99:22:E7:A4:F2:97:38:2E:C9:73:DA:7F:D9`（不变） |
| 原 token | 重启后 handshake 仍 200（保留） |

注：测试容器最小化，无 sudo；show-config 直接以 root 运行（与脚本输出的 sudo
命令等价）。配对码与 token 未入记录，测试容器与镜像已清理。

## 最新 App 验证（iPhone 13，真机，WDA）

- 构建：GUI Terminal + Xcode 26.6，**BUILD SUCCEEDED**，主程序 SHA-256
  `15a2bc4bcc876b3bbb88492186bc328e35002cf6e66c9cb6d86040ee8b862700`，
  保留数据覆盖安装 InstallComplete（13）。
- 入口：设备 → Nastart Agent → 配置 Nastart Agent →「安装 Nastart Agent」。

| 品牌 | 结果 |
| --- | --- |
| 群晖 Synology | 三步（下载 SPK / 套件中心手动安装 / 确认运行中）；点「下载 Nastart Agent SPK」打开 Safari（nastart.lagransun.cn），弹「你要下载“nastart-agent.spk”吗？」 |
| QNAP | 三步（SSH 连接 / 执行安装命令 / 查看配对信息）；一行命令含 `curl -fsSL … https://nastart.lagransun.cn/install.sh -o install-agent.sh && sh install-agent.sh`；点「复制安装命令」变「已复制」 |
| TrueNAS | 三步，一行命令 + 复制按钮 +「我装好了，去配对」 |
| Unraid | 三步，一行命令 + 复制按钮 +「我装好了，去配对」 |
| 通用 Linux | 三步，一行命令 + 复制按钮 +「我装好了，去配对」 |
| 配对回跳 | 点「我装好了，去配对」回到 Agent 部署指引页（发现/扫码/配对表单齐全） |

## 遗留与下一步

- 18 未单独验向导（与 13 同一套 App 代码；18 当时未插 USB）。
- 三件全部验收通过。下一步：出最终版一次装 NAS（0.5.1 Agent + 0.5.1 discovery
  发布器是否保留/替换与用户确认），做最后真机验收。**未经该轮验收，不切换
  在用 NAS 的 Agent。**
