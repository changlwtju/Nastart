# Muse → Codex：Agent 接入体验改进（三件）

日期：2026-11-28
背景：Nastart Agent 0.5.0 已部署并验收通过（多设备配对、双机连接、重启后 token 保留、旧码拒绝均已验证）。但 Agent 的安装与配对流程对 App Store 普通用户仍不友好（需手动装 SPK/Docker、去 Container Manager 日志翻 6 位配对码、手输 IP:端口、开“跳过 SSL 验证”、路由器端口转发）。

参考对象：MyServers App（`cn.codeloverme.myServer` 3.27，已在 iPhone 13 上实测走通引导流程）。MyServers 的做法是：服务端一行命令安装 → `show_config` 命令直接显示二维码/密钥/6 位配对码 → 手机端扫码自动填地址端口密钥，或局域网发现服务端后输 6 位码本地解密导入。本交接把其中可落地的三点拆成三件，一件一件做，不一次全给。

总约束（适用于三件）：
- 不改 Agent 现有 API（`/healthz`、`/v1/handshake`、`/v1/snapshot`、`/v1/diagnostics`、`/v1/pair`）与 0.5.0 多 token 行为（`pairing-tokens.json`、迁移、单条吊销、重启换新码且旧码全部作废）。
- 不改配对码机制本身（仍 6 位数字、每次启动换新、旧码作废）；只改“码怎么展示、怎么填入”。
- 不建自定义云后端、不做云中继（V1 坚持本地优先）。
- Agent 保持依赖-free Python + Docker，不引入重型新依赖。
- 实现方必须自己编过、跑过相关测试再交回，附改动文件清单、测试结果、已知局限；不交“看着对但没编过”的代码。

---

## 第 1 件：Agent `show_config`（配对码 + 二维码展示）

目标：用户不再去 Container Manager 日志里翻配对码；Agent 自己提供一个办法，一眼看到当前配对码和二维码。

范围：
- 新增一个展示配对信息的途径，二选一实现（优先做 Web 页；若 Web 页有困难，可先做 CLI 命令）：
  - （a）Web 页：Agent 在现有 HTTPS 服务上加一个只读页面（例如 `GET /` 或 `GET /v1/pairing-info`），打开后显示当前配对码、Agent 地址（`https://<host>:8787`）、以及一个二维码。二维码内容编码 Agent 地址 + 配对码（或等价配置串），手机扫码后可直接解析。页面只在局域网可达时展示完整信息；不对外暴露除配对码与地址外的敏感信息。
  - （b）CLI 命令：`nastart_agent.py show-config`（或等价子命令），在终端打印当前配对码、Agent 地址，并用 ASCII 方式打印二维码（或输出二维码图片文件路径）。同时支持 Docker 用法：`docker exec <容器名> python3 /app/nastart_agent.py show-config`。
- 配对码仍以现有方式生成与轮换；展示的必须是当前有效的码（与日志里最新一行一致），重启后自动更新。
- 二维码内容格式自定，但须写清格式并保证 App 侧（第 2 件）能解析；若 App 侧尚未实现扫码，至少保证二维码可被通用扫码工具解出地址与配对码。
- 文档：更新 `agent/README.md`，写明查看配对码的两种办法（Web 页 / CLI），以及 SPK（DSM）与 Docker/systemd 下各自的操作路径。

验收标准：
- 启动 Agent 后，打开 Web 页（或跑 CLI 命令）能看到当前配对码，与容器日志最新一行一致。
- 二维码可扫，解出 Agent 地址与配对码；用该码在 App 上配对成功。
- 重启容器后展示的码自动更新为新码，旧码不再展示。
- 不改动配对鉴权逻辑；旧码拒绝行为不变（用旧码配对仍返回 401 `invalid-or-used-pairing-code`）。

### 第 1 件可直接转发的 Codex 指令

> 任务：给 Nastart Agent 加 `show_config`（配对码 + 二维码展示），让用户不再去容器日志里翻配对码。
>
> 现状：Agent 0.5.0（`agent/nastart_agent.py`）每次启动生成一个 6 位配对码并打印到日志；用户要去 DSM Container Manager 的日志里找最新一行才能配对。参考 MyServers 的 `show_config`：一条命令或一个页面直接显示二维码、密钥与 6 位配对码。
>
> 要求：
> 1. 优先做 Web 页：在 Agent 现有 HTTPS 服务上加一个只读页面（例如 `GET /` 或 `GET /v1/pairing-info`），显示当前配对码、Agent 地址（`https://<host>:8787`）和一个二维码；二维码编码 Agent 地址 + 配对码，格式自定但须写清并保证可被通用扫码工具解出。若 Web 页有困难，可先做 CLI 命令 `nastart_agent.py show-config`，打印配对码、地址与 ASCII 二维码，并支持 `docker exec <容器名> ... show-config` 用法。
> 2. 展示的必须是当前有效的码（与日志最新一行一致）；重启后自动更新，旧码不再展示。
> 3. 不改配对鉴权逻辑与 0.5.0 多 token 行为；不改现有 API；不建云后端；不引入重型依赖。
> 4. 更新 `agent/README.md`，写清两种查看办法及 SPK（DSM）与 Docker/systemd 下的操作路径。
>
> 交付：改动文件清单；Web 页或 CLI 的实测结果（配对码与日志一致、二维码可扫且解出地址与配对码、用展示的码配对成功、重启后更新、旧码仍 401）；已知局限。

---

## 第 2 件：App 扫码导入 + 局域网 mDNS 发现 Agent

目标：App 配对 Agent 时不用手输 IP:端口；局域网内能自动发现 Agent，点一下填好地址；扫第 1 件的二维码可自动填地址与配对码。

范围：
- Agent 侧：用 mDNS/Bonjour 广播自己（服务类型自定，建议 `_nastart-agent._tcp`），广播内容含 Agent 名称/主机名、端口、版本（0.5.0），不含 token 与配对码。广播只在局域网内有效；Agent 须在 Docker（SPK）与 systemd 两种部署下都能广播（注意容器网络模式对 mDNS 的影响，写清结论与局限）。
- App 侧（iOS）：
  - 配对流程（设备 → Nastart Agent → 配置 Nastart Agent / Agent 部署指引）增加“发现局域网 Agent”一步：打开配对页时扫描 `_nastart-agent._tcp`，把发现的 Agent 按名称列出来；点一个自动填入地址（`https://<host>:8787`），用户只需输 6 位配对码（或扫码）。
  - 增加扫码导入入口：调用系统扫码，解析第 1 件二维码中的地址与配对码，自动填入配对表单；扫码失败时给可读提示并回落到手动输入。
  - 保留手动输入地址与配对码作为兜底；保留“跳过 SSL 验证”开关现状（证书信任流程优化另议，不在本件）。
  - 发现不到 Agent 时给可读提示（例如“同一局域网内未发现 Agent，请确认 Agent 已启动，或手动输入地址”），不要静默空白。
- 不改配对鉴权与 token 存储；不改 Agent API。

验收标准：
- 同一局域网内，App 配对页能发现 NAS 上的 0.5.0 Agent 并列出；点选后地址自动填好；输配对码后配对成功。
- 扫第 1 件的二维码后地址与配对码自动填入；配对成功。
- 局域网内无 Agent 时有可读提示；手动输入仍可用。
- 真机验证（iPhone 13 与 iPhone 18 至少各一台），附脱敏截图或录屏。

### 第 2 件可直接转发的 Codex 指令

> 任务：给 Nastart App 加扫码导入 + 局域网 mDNS 发现 Agent，配对时不用手输 IP:端口。
>
> 现状：App 配对 Agent 要手输 `https://IP:8787` 与 6 位配对码。参考 MyServers：手机端“扫描二维码自动填地址端口密钥”，或“发现同一局域网服务端后输 6 位配对码本地解密导入”。第 1 件（Agent `show_config`）已提供二维码与配对码展示。
>
> 要求：
> 1. Agent 侧：用 mDNS/Bonjour 广播自己（建议服务类型 `_nastart-agent._tcp`），含名称/主机名、端口、版本，不含 token 与配对码；写清 Docker（SPK）与 systemd 下的广播可行性与局限。
> 2. App 侧：配对页增加“发现局域网 Agent”——扫描 `_nastart-agent._tcp` 并列出发现的 Agent，点选自动填地址；增加扫码导入入口，解析第 1 件二维码自动填地址与配对码，失败时可读提示并回落手动输入；保留手动输入兜底；发现不到时给可读提示。
> 3. 不改配对鉴权、token 存储与 Agent API；不建云后端。
>
> 交付：改动文件清单；真机验证（iPhone 13 与 iPhone 18 至少各一台，附脱敏截图或录屏）：局域网发现并列出、点选填地址、扫码填地址与码、配对成功、无 Agent 时的提示、手动输入仍可用；已知局限。

---

## 第 3 件：通用一行安装脚本 + App 内按品牌分流的安装向导

目标：用户装 Agent 不用先判断平台、不用读长文档；一行命令装好（通用 Linux/Docker/systemd），App 内向导按 NAS 品牌给对的步骤。

范围：
- 一行安装脚本（例如 `scripts/install_agent.sh`，并托管到官网 `https://nastart.lagransun.cn/` 或 GitHub Releases，保证可 `curl -sL <url> -o install.sh && chmod +x install.sh && ./install.sh`）：
  - 自动检测环境：是否可用 Docker、是否为 Synology DSM、是否可用 systemd。
  - 安装 Agent：优先 Docker（拉取 `changlwtju/nastart-agent:<版本>` 并启动，端口 8787，数据目录持久化、开机自启）；无 Docker 时走 systemd（安装依赖-free Python 服务并设开机自启）。
  - 安装后自检：调 `/healthz` 确认 0.5.0（或当前版本）返回 200；打印配对码获取办法（指向第 1 件的 `show_config`）与下一步（打开 App 配对）。
  - 幂等：重复执行不破坏已有安装与数据（token、证书保留）；失败时给可读错误与退出码，不静默成功。
  - 版本号与镜像标签取自仓库当前 `AGENT_VERSION`，不要写死旧版。
- App 侧安装向导（设备 → Nastart Agent → Agent 部署指引内，或配对入口前）：
  - 按 NAS 品牌分流：Synology（群晖）→ SPK 下载链接 + 套件中心手动安装三步；QNAP / TrueNAS / Unraid / 通用 Linux → 一行安装命令（带复制按钮）+ SSH 执行提示；每种给 3 步以内图文步骤。
  - 装完后引导用户点“我装好了”，进入配对（第 2 件的发现/扫码/手动）。
  - 向导文案用中文，步骤可验证（每步写清“做到什么样算成功”）。
- SPK 路线保留（群晖官方包仍是推荐路线之一）；本件不替用户决定品牌取舍，不改 SPK 本身。

验收标准：
- 在一台干净的 Linux/Docker 主机上跑一行命令，Agent 装好、`healthz` 返回当前版本、重启后自启、配对码可按第 1 件办法查看。
- 重复执行不丢数据（证书指纹与已有 token 不变）。
- App 向导按品牌显示对应步骤；Synology 显示 SPK 路径，其他品牌显示一行命令；点“我装好了”能进配对。
- 附各环境的实测记录与已知局限。

### 第 3 件可直接转发的 Codex 指令

> 任务：给 Nastart Agent 做通用一行安装脚本，并在 App 内加按 NAS 品牌分流的安装向导。
>
> 现状：装 Agent 要分平台看文档（群晖 SPK、其他 Docker Compose/systemd），用户得先判断自己是什么平台。参考 MyServers 的手动安装：一行 `curl -sL https://api.myservers.plus/install -o install.sh && chmod +x install.sh && ./install.sh`，脚本自己检测、安装、验证、设自启。
>
> 要求：
> 1. 写 `scripts/install_agent.sh`（并托管到官网或 GitHub Releases，保证可一行下载执行）：自动检测 Docker / Synology DSM / systemd；优先 Docker（拉 `changlwtju/nastart-agent:<当前版本>`，端口 8787，数据持久化、开机自启），无 Docker 走 systemd；装完自检 `/healthz` 返回当前版本并打印配对码获取办法（指向第 1 件的 `show_config`）；幂等，重复执行不丢数据（证书与 token 不变）；失败给可读错误与退出码。
> 2. App 侧在 Agent 部署指引内加安装向导，按品牌分流：Synology 给 SPK 下载链接 + 套件中心手动安装三步；QNAP / TrueNAS / Unraid / 通用 Linux 给一行安装命令（带复制按钮）+ SSH 执行提示；每种 3 步以内、中文、每步写清成功标准；装完点“我装好了”进配对。
> 3. 版本号与镜像标签取自仓库当前 `AGENT_VERSION`，不写死旧版；SPK 路线保留；不改 Agent API 与配对机制；不建云后端。
>
> 交付：改动文件清单与脚本托管地址；干净环境实测（Docker 与 systemd 至少各一台，`healthz`、自启、重复执行不丢数据）；App 向导各品牌截图；已知局限。

---

## 备注（给 Muse 验收用）

- 三件按顺序做（1 → 2 → 3），一件验收通过再做下一件；第 2 件依赖第 1 件的二维码格式，第 3 件的“打印配对码获取办法”指向第 1 件。
- 每件验收沿用 0.5.0 的办法：实现方自测 + Muse 真机复验；配对码与 token 留在本机、不回传。
- MyServers 参考信息（2026-11-28 在 iPhone 13 上实测，`cn.codeloverme.myServer` 3.27）：引导共 4 页（欢迎/装服务端 → 查看服务端密钥 → 手机端导入配置 → 隐私政策）；安装命令 `curl -sL https://api.myservers.plus/install -o install.sh && chmod +x install.sh && ./install.sh`；查看配置命令二进制 `myservers -op=show_config`、Docker `docker exec myservers /app/app -op=show_config`；导入两种方式为扫码（自动填地址端口密钥）与输 6 位配对码（局域网发现后本地解密导入）。注意 MyServers 的 6 位码是本地解密密钥，Nastart 的是服务端一次性令牌，机制不同但用户侧交互一致；Nastart 不改鉴权模型。
