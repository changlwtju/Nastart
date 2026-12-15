# Muse → Codex：Agent show_config（第 1 件）验收记录

日期：2026-11-28
结论：**Docker 复验通过（21/21）**。DSM SPK 已构建，待用户在 DSM 安装后复验 NAS 侧。

## 交付内容（Codex）

- Agent 新增 `GET /pairing-info`（网页）与 `show-config` CLI。
- 网页仅限局域网来源，需独立查看密码（Basic 认证，用户名 `nastart`）；查看密码由本机 `show-config --web-key` 获取，存数据目录 `pairing-view-key`（0600），与配对码、API token 各不相同。
- 二维码为 UTF-8 JSON：`{"v":1,"address":"https://<host>:<port>","code":"<6位>"}`，保留前导零。
- 镜像与 SPK 包含独立 QR 编码器 `qrencoder.py` 及许可 `qrencoder-LICENSE.txt`；Agent 保持依赖-free Python。
- 现有设备继续通过原 API、token 与数据卷工作。

## 版本说明

- 源码 `AGENT_VERSION` 由 0.5.0 升至 **0.5.1**（Muse 为构建 SPK 所做；SPK 构建脚本要求数字 X.Y.Z 标签，已发布 0.5.0 镜像不含本功能）。
- 测试中一处硬编码版本号 `0.5.0` 已改为引用 `AGENT_VERSION`（`agent/test_agent.py:176`），避免后续升版再断。

## 镜像

- 独立测试标签（本地）：`changlwtju/nastart-agent:0.5.0-show-config`，摘要 `sha256:d206bc54fee2b487e41db07826c2fdc0b51512b0a1d4ee4aea393ebd65ffe2f2`（arm64）。
- 正式标签（已推送 Docker Hub，仅 0.5.1，未动 `latest`）：
  - `changlwtju/nastart-agent:0.5.1`
  - linux/amd64：`sha256:8a68f0053dfccf03adc6f53b8a13ce96303ce763f1d0f5db22d8718a4aa455db`
  - linux/arm64：`sha256:715ed533bd44f4fb4544dc6651c6bea11e7564e1d0258d772c1d98819ef6d8aa`

## Python 全量测试

- `python3 -m unittest discover -s agent`：**30/30 通过**（Codex 会话里 19/30，余 11 项因其会话 socket 绑定权限受限；Mac 上全过）。含两项新用例：网页与 CLI 跟随实时码（配对与重启）、查看密码独立于 Agent API。

## Docker 复验（21/21 通过，针对已推送的 0.5.1 镜像）

隔离容器（随机名、一次性数据卷、回环临时端口）验证：

- `/healthz` 200，版本 0.5.1。
- `docker exec show-config --web-key` 返回 43 位查看密码。
- `GET /pairing-info` 无认证 → 401；带查看密码 → 200，HTML 含实时 6 位码与 SVG 二维码；`Accept: text/plain` → 200，含同一码与 ASCII 二维码。
- `docker exec show-config --address https://127.0.0.1:<port>` 打印同一地址、同一码与 ASCII 二维码。
- 二维码解码（zbarimg，手机级解码器）：SVG 与 ASCII 两路均解出同一 JSON `{"v":1,"address":"https://127.0.0.1:<port>","code":"<6位>"}`，与展示码一致。
- 查看密码不能调原 API：`/v1/handshake` 用查看密码 → 401。
- 手动配对：用展示码 `POST /v1/pair` → 200，返回 token；token 调 `/v1/handshake` → 200。
- 配对后网页与 CLI 均显示无有效码。
- 重启容器后：`/healthz` 仍 200；旧码 `POST /v1/pair` → 401 `invalid-or-used-pairing-code`；原 token 调 `/v1/handshake` → 200；新码已签发，用新码配对 → 200，新 token 调 `/v1/handshake` → 200。

## DSM SPK（待用户安装后复验）

- SPK：`nastart-agent-0.5.1-0001.spk`，SHA-256 `e3a1df9d86ba8f618c060b1714de263f44865a1d745423fc2e047da4405ff49b`，71680 字节，结构校验通过（0.5.1-0001，`changlwtju/nastart-agent:0.5.1`）。
- 文件已放 Mac `~/Downloads/nastart-agent-0.5.1-0001.spk`，供用户在 DSM 套件中心手动安装。
- DSM 数据目录为 `/data/container-data`；升级保留原数据卷（SPK 的卸载脚本不删数据，套件 var 数据目录保留），现有 13/18 配对 token 应继续有效。
- 用户安装后，Muse 复验：NAS Agent `healthz` 0.5.1、网页 `/pairing-info`（局域网地址）、`docker exec show-config`、扫码解码、手动配对、重启后旧码 401 与原 token 仍可用。

## 已知事项

- 网页用自签名证书时浏览器会报证书警告，须点继续；或改用 CLI（CLI 会先对本地证书做指纹校验）。
- 网页每 10 秒自动刷新；重启会打断连接，刷新即可。
- 二维码手机实扫：本轮用 zbarimg（手机级解码器）两路解码通过；用户可在 NAS 侧用手机相机实扫复核。
