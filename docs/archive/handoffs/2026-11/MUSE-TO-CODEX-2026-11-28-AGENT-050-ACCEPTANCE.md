# Muse → Codex：Agent 0.5.0 多设备配对验收记录

日期：2026-11-28
结论：**通过**。0.5.0 已部署到 NAS，双机配对与重启后双机连接均已验证，旧码拒绝已验证。

## 验收结论

- 多 token 共存成立：iPhone 13 用 0.4.0 时期的原配置（原 token）直接连上 0.5.0，无需重配；iPhone 18 用最新配对码配对成功；两台同时在线、互不顶替。
- 重启后双机仍连：容器重启后，13 与 18 的 token 均保留、均仍显示已连接；证书指纹不变。
- 旧码拒绝成立：重启后旧码与随机码配对均返回 401。

## 镜像与 SPK

- 镜像 `changlwtju/nastart-agent:0.5.0` 与 `latest` 远端 manifest list 摘要一致：`sha256:da283bf6a0466994a2df69cb6835f96a4845d3d4011369075d940a9f3d0724eb`。
- linux/amd64 子 manifest：`sha256:2d427023304a343a0ac649be80b1737120383925f1ada412a3451106644ce145`。
- linux/arm64 子 manifest：`sha256:ce16e6e173adf5feac43f13ae4f2a55f6bc248b740af18bbf8e3a31d7882d1cb`。
- SPK `nastart-agent-0.5.0-0009.spk`，SHA-256 `b71a6d12d96941a89c1bc8ade295477519f232188b6494a87142158a9efb2d9a`，与 Codex 报告一致；SPK 结构校验通过（0.5.0-0009，`changlwtju/nastart-agent:0.5.0`，71680 字节）。

## 测试与验证

- Python 全套：28 项全部通过（`python3 -m unittest discover -s agent -v`），含多设备关键用例（迁移、仅吊销选中 token、重启拒绝全部已发码、token 写失败保留已有 token、升级后 HTTP 配对等）。
- 隔离 Docker 测试通过：随机 project 构建 0.5.0，容器 healthy；HTTPS `/healthz` 200 返回 0.5.0；明文 HTTP 访问 HTTPS 端口被拒；`/v1/pair` 200；`/v1/handshake` 200（证书指纹与 OpenSSL 计算一致）；数据卷权限正确；`/v1/diagnostics` 200；healthy→unhealthy 转换验证通过；结束后资源全部清理。
- SPK 生命周期测试 5 阶段全过：install / stop+restart / second pairing with both tokens / upgrade / uninstall+reinstall，每阶段均含 persistent identity、TLS、one-time pairing、filtered Docker proxy 四项断言。
- NAS 部署：经 DSM 卸载后重装 0.5.0-0009 成功（此前全新安装曾因 NAS 上无 0.5.0 镜像、`compose up` 失败；后经 Container Manager「镜像仓库」页拉下 0.5.0 镜像后安装成功）。卸载重装后数据保留：证书指纹与 0.4.0 完全一致（`E6:FC:A9:21:DC:DA:FC:BD:81:4A:21:0D:D4:3B:12:9F:65:95:AB:C7:C5:33:39:0B:7A:F7:83:37:9E:02:63:0D`，CN=`63b7d538e462`，notAfter 2036-11-21），Agent 身份与 TLS 证书不变。

## 真机验证（NAS Agent，`https://192.0.2.10:8787`）

- iPhone 13（原配置迁移）：冷启动启动台即显示「✓ Agent 已连接」，DS918+ 在线，CPU 18%、内存 24%、硬盘 4%；Agent 详情页模式「已连接」、SSH 服务「开启」、「Agent 已连接，增强数据可用。」。无需重配，多 token 迁移在真机成立。
- iPhone 18（新配对）：用户手动配对成功。配对时旧码 034315 被拒（0.5.0 每次容器启动生成新码、此前发过的所有码全部作废，须取日志里最新一行）；取新码后配对成功。18 的 Agent 地址未向 Muse 明说（局域网 `https://192.0.2.10:8787` 或域名 `https://nas.example.invalid:8788` 均可）。
- 外网接入：用户已做路由器端口转发，外部 8788 → 内部 8787；`https://nas.example.invalid:8788/healthz` 返回 `{"ok":true,"version":"0.5.0"}`。域名 Agent 地址为 `https://nas.example.invalid:8788`（端口 8788，不是 8787）；局域网地址仍为 `https://192.0.2.10:8787`。

## 重启后复测（2026-11-28，用户重启容器后）

- NAS Agent：`healthz` 仍返回 0.5.0；证书指纹与重启前完全一致（`E6:FC:A9:21…`，CN=`63b7d538e462`），数据保留。
- iPhone 13：启动台仍显示「✓ Agent 已连接」，DS918+ 在线、NAS 状态正常，CPU 23%、内存 24%、硬盘 4%（真实 NAS 指标）；Agent 详情页「已连接主机 63b7d538e462」为绿色。token 在重启后仍有效。
- iPhone 18：Agent 详情页模式「已连接」、SSH 服务「开启」，绿色文案「Agent 已连接，增强数据可用。」。token 在重启后仍有效。
- 旧码拒绝（经 API 直接验证）：`POST /v1/pair` 用旧码 034315 返回 401 `{"error":"invalid-or-used-pairing-code"}`；用随机码 000000 同样返回 401；无 token 调 `/v1/handshake` 返回 401 `{"error":"unauthorized"}`。鉴权正常。

## 已知事项

- 0.5.0 每次容器启动生成新码、此前发过的所有码（含未用的）全部作废；配对时务必取日志里最新一行。
- 镜像拉取：NAS 的 Container Manager「从 URL 添加」对话框不接受 `镜像名:标签` 格式，须走「镜像仓库」页搜索下载。
- Agent 接入体验改进（三件）已另写交接 `docs/handoffs/MUSE-TO-CODEX-AGENT-ONBOARDING-IMPROVEMENTS-2026-11-28.md`（1 `show_config`、2 扫码导入 + mDNS 发现、3 一行安装脚本 + 按品牌分流向导），按序做。
