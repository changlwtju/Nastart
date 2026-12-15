# 2026-11-28 Nastart Agent 扫码和局域网发现交接

- iOS 的 Agent 配对页由设备和启动台共用。页面进入时浏览 `_nastart-agent._tcp`，也可手动重搜。结果显示名称、HTTPS 地址和版本。选择后回填 LAN IPv4 和端口，避免已配对地址依赖发布器域名。扫描 `show-config` v1 二维码填入地址、六位字符串，保留前导零。两种入口都等用户点击配对。相机权限、无结果、发现失败及无效二维码均提供手输提示。
- Agent 镜像的 `discovery` 构建目标提供可选 `advertise` 模式，由单独的 host-network 容器在 NAS LAN 发出服务。服务实例含名称和端口，TXT 只有 `host` 与 `version`。发布器读取已有 HTTPS `/healthz`，失败时撤下服务。默认镜像、安装命令和 SPK HTTP 网络路径仍用原配置。发布步骤见 [Agent README](../../../../agent/README.md)。
- 本地 Python 定向测试 22 项通过，包含 3 项发现测试、已有配对/多 token/HTTPS 回归。全量测试的另外 11 项受当前会话 socket 绑定权限限制。Swift 解析验证覆盖 4 个有效和 14 个无效样本，包括前导零、IPv6、非 HTTPS、凭据、路径、查询、未支持版本和非 ASCII 数字。用 Xcode 27.2 的 arm64 Simulator SDK 直接编译链接当前 Nastart 目标，最低系统 16.0。当前 `xcodebuild` 启动 CoreSimulatorService 失败并报工作区识别错误，Docker daemon socket 返回 `permission denied`，Bonjour CLI 返回 `DNSServiceBrowse failed -65563 (Service Not Running)`。未取得真实广播证据、签名安装包或用户设备截图。

## Muse 真机验收

在 `/Users/lagransun/workspace/Nastart` 以当前源码构建 `discovery` 目标，使用 DSM 对应架构并按 README 在 NAS 启动发布器，保留在用 Agent 及代理容器、证书、数据卷与已配对 token。每台核已覆盖安装的最新正常 Nastart 包，记录其构建哈希、设备系统和实际安装成功，再用 iPhone 13 与 iPhone 18 各复测下表。使用隔离测试 App 数据、独立 Agent 或有明确恢复办法的既有配置。配对成功会消耗当次码，给下一次实配先生成新码。

| 操作 | 要记录的结果 |
| --- | --- |
| 在同一 Wi-Fi 打开「设备 → Nastart Agent → 配置」 | 列出 NAS 名称、端口与版本，点中后表单地址为实际 LAN HTTPS 来源 |
| 扫本机 `show-config` 提供的有效码 | 自动填地址和六位码，提交前核原自签证书偏好及表单值，点击配对成功并完成握手 |
| 暂停测试发布器后重搜 | 等待广播失效，核「未发现 Agent」提示并从手动输入路径完成配对 |
| 扫普通二维码 | 明确提示无法识别，回到原编辑表单 |

每台回传脱敏截图或录屏、设备与包身份、状态码、无结果文案和失败原文。证据中遮住配对码、二维码、token、实际地址及可识别主机信息。iPhone 18 的 DSM 实际会话沿用现有域名和端口。
