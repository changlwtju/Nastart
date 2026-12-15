# Agent 0.5.0 多设备配对交接

## 实现

- 配对成功后向 `pairing-tokens.json` 追加一条记录。认证检查所有已存摘要。0.4.0 的 `pairing-token` 在首次迁移时导入并保留用于旧版本回退。迁移记录的创建时间为 `null`。0.5.0 以后以新文件为准，删除单条记录后重启即可吊销。 [文件格式与操作](../../../../agent/README.md)
- 每次启动先持久化新码摘要，再在日志打印对应的六位数。已发但未用的码也占用历史记录，后续启动不会再发。SPK 去掉固定明文码的生成逻辑。Compose 和 systemd 可保留既有环境变量，只有全新数据目录的第一次启动会采用该值。旧版迁移涵盖最后一次使用的码、旧 SPK 安装码以及仍可取得的启动配置。旧版若覆盖过更早的摘要，需要原始记录才能补回。
- 客户端协议沿用既有的配对请求与 token 响应，没有 App 源码改动。

## 改动文件

| 文件 | 变更 |
| --- | --- |
| `agent/nastart_agent.py` | 0.5.0 版本、多 token 持久化与迁移、六位码历史与轮换 |
| `agent/test_agent.py` | 迁移、撤销、重启、写入失败及 HTTP handler 回归 |
| `spk/package/compose.yaml` | 由 Agent 发码，保留 DSM 原数据目录 |
| `scripts/build_spk.sh` | 默认套件修订号升到 `0009` |
| `scripts/test_spk_lifecycle.sh` | 按容器日志取码，覆盖双 token 及多次轮换 |
| `agent/README.md` | 存储格式、吊销和升级步骤 |
| `PROGRESS.md`、`docs/project/DEVELOPMENT_STATUS.md`、`docs/handoffs/CURRENT-PLAYBACK-HANDOFF.md` | 进度及接续 |

## 验证与发布

- Python 编译、Shell 语法、SPK 构建及内部格式校验通过。SPK `0.5.0-0009` 指定的镜像为 `changlwtju/nastart-agent:0.5.0`。本地构建的 **SPK 文件** SHA-256 为 `b71a6d12d96941a89c1bc8ade295477519f232188b6494a87142158a9efb2d9a`。
- Python 全套 28 项中，17 项通过。其余 11 项在本会话绑定 TCP 回环或 Unix socket 时返回 `EPERM`。离线 HTTP handler 验证 `/healthz` 返回 0.5.0、日志新码配对返回 200、旧码及重复提交返回 401、两个 token 重启后握手均返回 200。
- 额外用仓库 0.4.0 源码创建真实旧 token 和 TLS 夹具，提取新 SPK 中的入口代码，模拟其 `execv` 跳转。验证迁移、再次启动、双 token、旧 token 文件、Agent ID 和证书均符合预期。
- 发布脚本及 SPK 容器测试均在连接 Docker API 时失败。Docker Desktop 启动也在 macOS Launch Services 失败，本会话访问 Docker Hub 注册表的 DNS 查询失败。0.5.0 推送未完成，镜像摘要待发布后确认。实际 NAS 升级与真机验证待执行。

## 可转交给 Muse 的指令

```text
在 Mac /Users/lagransun/workspace/Nastart 用当前工作区 Agent 0.5.0 源码接续。改动和已通过的 17 项离线测试见 docs/archive/handoffs/2026-11/CODEX-2026-11-27-AGENT-050-MULTI-DEVICE.md。App 沿用现装版本，按项目规则先核对两台设备的包身份。
在能够访问 Docker Desktop、Docker Hub 且已登录 changlwtju 的会话运行 python3 -m unittest discover -s agent，再用 python3 -u scripts/verify_agent_docker.py 做隔离本地镜像复测。
运行 NASTART_DOCKERHUB_NAMESPACE=changlwtju bash scripts/publish_agent_image.sh，核对 0.5.0 与 latest 的远端 OCI 摘要一致，并包含 linux/amd64 与 linux/arm64。
运行 SPK_BUILD_NUMBER=0009 bash scripts/build_spk.sh /tmp/nastart-agent-0.5.0-0009.spk 和 bash scripts/test_spk_lifecycle.sh /tmp/nastart-agent-0.5.0-0009.spk。隔离验收通过后，在 DSM 套件中心手动安装新 SPK，原地升级 0.4.0-0008，保留原套件数据目录和两台手机的 App 数据。
先用 iPhone 13 原配置刷新并核对 Agent 0.5.0、Agent ID 和证书指纹。取最新容器日志中的新码给 iPhone 18 配对，确认两台均能读取 Agent 数据；重启 Agent 后复测两个既有连接，再用旧码复测拒绝。
请回传构建/推送摘要、架构、SPK 校验、升级前后 HTTP 状态和双机结果。失败时附失败阶段的 DSM 或容器日志、健康状态、HTTP 状态与脱敏响应，配对码、Bearer token 和用户原始地址留在本机。
```
