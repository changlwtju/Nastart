# 2026-11-28 Agent 配对码展示交接

## 交付范围

- [Agent](../../../../agent/nastart_agent.py) 提供 `GET /pairing-info` 和 `show-config`。两者读取原配对状态。HTTPS 显示页需要独立查看密码，从本机 `show-config --web-key` 获取。密码保存在 Agent 数据目录，权限 0600。外部直接来源及明文 HTTP 的显示页返回 404。
- [说明](../../../../agent/README.md) 覆盖 DSM SPK、Compose、systemd 和直接 Python。二维码是 UTF-8 JSON，字段 `v`、`address` 和 `code`。配对码是六位字符串。
- Docker 镜像和 SSH 首次安装包包含独立 QR 编码器及许可。已有设备继续通过原 API、token 和数据卷工作。本轮沿用源码版本号 `0.5.0`，已发布的 0.5.0 镜像不包含本功能。

## 本地验证

- 用 OpenSSL 测试证书和本地 TLS socket pair 驱动实际 HTTP handler。网页及 CLI 显示与 `main()` 的启动日志一致。用展示码 `POST /v1/pair` 返回 200，随后两种展示均显示暂无有效码。用同一数据目录重建 Agent 时换码，旧码返回 `401 invalid-or-used-pairing-code`。新码再次配对成功，两份 token 调 `/v1/handshake` 都返回 200。
- ZXing 独立解码网页 SVG 和 ASCII 矩阵的光栅转换，两个二维码均解出相同的地址、版本和带前导零的六位码。测试使用一次性隔离数据。网页未授权访问、公开来源、非法 Host、查看密码不能调用原 API，以及 `Cache-Control: no-store` 均已核验。
- Python 全量 30 项中 19 项通过。其余 11 项在 TCP / Unix socket 绑定时报 `PermissionError: [Errno 1] Operation not permitted`。Docker daemon 查询同样受权限限制。本轮未构建真实容器，未更新 NAS 或手机。现有 NAS 0.5.0 双机验收见 [Muse 记录](MUSE-TO-CODEX-2026-11-28-AGENT-050-ACCEPTANCE.md)。

## Muse 复验

在 `/Users/lagransun/workspace/Nastart` 用当前源码和独立本地镜像标签构建，避免覆盖已发布的 0.5.0 标签。先复跑 Agent 全量测试，在独立容器中核启动日志、HTTPS 页面与 `docker exec` CLI。分别扫码检查 JSON，随后用展示码新配对，重启核换码，旧码 POST 401，并用现有 token 核 `/v1/handshake` 200。DSM SPK 用 `/data/container-data`，Compose 或 systemd 用 `/data`。需要 NAS 更新时保留原数据卷及现有配置。报告仅给状态码、脱敏报错和部署入口，扫码正文、配对码、查看密码与 token 留本机。
