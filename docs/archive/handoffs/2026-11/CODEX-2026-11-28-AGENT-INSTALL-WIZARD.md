# 2026-11-28 Agent 一行安装与品牌向导交接

## 交付

- [install_agent.sh](../../../../scripts/install_agent.sh) 检测本机 Docker、DSM 和 systemd。Docker 用版本镜像、独立过滤代理、持久卷和 `unless-stopped`。原生 systemd 用内置源码、服务专用状态目录和 `enable --now`。两个路径检查 HTTPS `/healthz` 的当前版本并输出 `show-config` 命令。重复执行同版本复用部署。版本冲突交还原部署流程处理。
- [GitHub Pages 工作流](../../../../.github/workflows/deploy-website.yml) 从同一 `AGENT_VERSION` 组装 [自包含脚本](../../../../scripts/build_agent_installer.py) 和 SPK。发布目标为 `https://nastart.lagransun.cn/install.sh` 与 `https://nastart.lagransun.cn/nastart-agent.spk`。本机脚本组装和 SPK `0.5.1-0010` 结构校验通过。当前 GitHub SSH 与官网均报 DNS 解析失败，尚无发布运行记录或公网 HTTP 200。
- [App 品牌向导](../../../../ios/Nastart/Nastart/Features/Launchpad/AgentInstallWizard.swift) 包含群晖、QNAP、TrueNAS、Unraid、通用 Linux。每个品牌三步，群晖提供 SPK 链接，其他品牌提供复制命令。点「我装好了，去配对」回到原配对页。已注册 Xcode 源文件和中英文翻译。

## 验证

- 安装脚本的语法和本地 Pages 产物生成通过。模拟命令接口覆盖 Docker 首装和重复执行、挂载与重启策略、原生 systemd 首装与启用单元、模拟证书和 token 文件原样保留、复用已有 DSM SPK 以及版本冲突保留原实例。模拟的 healthz、Docker 和 systemctl 结果仅用于检查脚本分支。
- iOS Simulator arm64 源码编译链接通过，最低系统为 iOS 16。当前 macOS 会话没有可访问的 Docker daemon 或 Linux systemd，没有进行真实干净主机安装及重启验收。
- 用同一份 SwiftUI 源码在 Mac 渲染五个中文品牌预览。实际打开品牌列表核对五个选项，再选择 QNAP 验证对应 SSH 文案、复制按钮和配对按钮可见。预览包含在本轮交付包中。iPhone 上的导航和剪贴板仍需按下节验收。

## Muse 接续

在 `/Users/lagransun/workspace/Nastart` 核对网站工作流、安装脚本和同版本 Agent/SPK 源文件，合并相关修改并部署 Pages，确认现场下载的脚本及 SPK 均返回 HTTPS 200。Docker 与原生 systemd 至少各用一台干净 Linux 主机，核对当前版本、TCP 8787、启动、自启和重复安装。先配对，记录证书指纹与已有 token 的 HTTPS 握手，再重复执行及重启，确认身份和配对保留。

按项目约定核对签名及最新包身份，保留数据覆盖安装 App。打开「设备 → Nastart Agent → 安装 Nastart Agent」，切换全部五种品牌截图，并验证 SPK 链接、复制命令和「我装好了，去配对」。回传部署运行页面、两台测试环境与版本、healthz、自启、证书与 token 验收结果、五个品牌画面，失败附原文。配对码和 token 留在本机。未经这一轮验收，不切换在用 NAS 的 Agent。
