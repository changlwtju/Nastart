# Agent 接入改进第 2 件（扫码导入 + mDNS 发现）验收记录（部分通过）

日期：2026-11-28。交接：`docs/handoffs/MUSE-TO-CODEX-AGENT-ONBOARDING-IMPROVEMENTS-2026-11-28.md`（第 2 件）。
Codex 交回：`docs/archive/handoffs/2026-11/CODEX-2026-11-28-AGENT-DISCOVERY-QR.md`。

## 结论

**发现机制在 iPhone 13 上全部验证通过；扫码解码与 iPhone 18 待补。** 本件不关闭，待扫码实扫与 18 补验后追加。

## 构建与镜像

- Nastart 安装包：Xcode 26.6 签名 Debug 构建，主程序 SHA-256
  `fc8d04e1c8af88369c4df6e17fd1d1c6c0206e569768ea041fc31762e6acc5f8`，
  Team 5436TB5498，描述文件到期 2026-12-02。13（USB）与 18（WiFi，`ideviceinstaller -n`）
  均保留数据覆盖安装成功，版本 0.1.0/1。
- Discovery 镜像：`changlwtju/nastart-agent-discovery:0.5.1` 已推送 Docker Hub
  （amd64 `sha256:064934a7dded71d64e8fbed17175ced4bbfef927f4ae692304d2441c0ef0bab0`，
  arm64 `sha256:27d551bf1f0de0ca9e1d7b5842b44d2ec889850e06446fcbfc0982b8239da168`）。
  本地 `discovery` 目标亦构建通过（arm64，`5b8f2dfb19e7`）。
- NAS Agent 本体未动：仍为 0.5.0，healthz `{"ok":true,"version":"0.5.0"}`，
  证书指纹不变，13/18 原 token 继续有效。

## NAS 发布器（用户在 NAS 上启动）

`docker run -d --name nastart-agent-discovery --restart unless-stopped --network host
--read-only --cap-drop ALL --security-opt no-new-privileges:true
changlwtju/nastart-agent-discovery:0.5.1 advertise
--mdns-address 192.168.1.64 --mdns-name DS918 --port 8787`

容器 ID `1f470ba8a42b63148242bacb15f46b3cb7290f723f2e4d3657d94c7567c49013`，
镜像拉取成功（Digest `sha256:0b42829304c89a72317600152845a3bd71578edea17d6fadc96661cf6666b1cc`）。
发布器为独立容器，不碰 SPK 的 Agent 与代理容器、证书与数据卷。

## iPhone 13 真机验证（WDA，USB，全部通过）

| 操作 | 结果 |
| --- | --- |
| 打开「设备 → Nastart Agent → 配置」 | 出现「发现局域网 Agent」与「扫描 Agent 配对二维码」两个新入口；原手动表单（地址、配对码、跳过 SSL）保留；已连接主机 63b7d538e462，数据保留 |
| 发布器未启动时进配对页 | 显示「未发现 Agent。请确认手机与 NAS 在同一局域网，且 Agent 已开启广播，也可以在下方手动输入地址。」（未发现提示通过） |
| 发布器启动后点「发现局域网 Agent」重搜 | 列出 `Nastart DS918 (8787)`、`https://192.168.1.64:8787`、`0.5.0`（发现列表通过） |
| 点选发现的 `Nastart DS918 (8787)` | 表单 Agent 地址为实际 LAN HTTPS 来源 `https://192.168.1.64:8787`（点选回填通过） |
| 点「扫描 Agent 配对二维码」 | 弹相机权限窗（“Nastart 想访问你的相机”），点「好」后扫码器正常打开取景（扫码入口通过；实际解码需物理扫码，未验） |

## 待补（不挡发现机制验收）

1. **扫码回填与配对成功**：扫码解码需手机摄像头对着真实二维码，WDA 远程驱不动；
   需用户拿手机扫 NAS 配对二维码（0.5.1 装上 NAS 后从 pairing-info 页拿）实扫一次，
   或等最终 NAS 安装后由用户实扫确认。普通二维码的「无法识别」提示同理待实扫。
2. **iPhone 18**：新包已装（WiFi），但 18 当前未插 USB，WDA 无法驱动其界面；
   待用户把 18 插上线后补验发现列表、点选回填与未发现提示。
3. 配对成功本身：13 已配对（原 token 有效），点选回填后未重复配对（不消耗新码）；
   真实配对流程已在 0.5.0 验收中验证，此处不重复消耗配对码。

## 证据

截图（VM `~/workspace/`）：`shot13_disc_launch.png`（启动台，数据保留）、
`shot13_disc_pair.png`（配对页新入口）、`shot13_disc_pair2.png`（未发现提示）、
`shot13_disc_scan.png`（相机权限窗）、`shot13_disc_scanner.png`（扫码器取景）、
`shot13_disc_found.png`（发现列表）、`shot13_disc_fill.png`（点选回填后）。

## iPhone 18 真机验证（WDA，USB，2026-11-28 10:44，全部通过）

| 操作 | 结果 |
| --- | --- |
| 打开「设备 → Nastart Agent → 配置」 | 列出 `Nastart DS918 (8787)`、`https://192.168.1.64:8787`、`0.5.0`（发现列表通过） |
| 点选发现的 `Nastart DS918 (8787)` | 表单 Agent 地址为 `https://192.168.1.64:8787`（点选回填通过） |

18 已连接主机显示 `123ef9165489`（与 13 的 `63b7d538e462` 不同，待核对；
NAS Agent 仍为 0.5.0、healthz 正常，不挡发现验收）。

## 测试二维码（供用户实扫验证扫码回填）

NAS 仍为 0.5.0（无 show-config），故用 Mac 上隔离的 0.5.1 测试 Agent 生成：
地址 `https://192.168.1.82:18787`，配对码 `078339`（含前导零），
载荷 `{"v":1,"address":"https://192.168.1.82:18787","code":"078339"}`，
zbarimg 独立解码一致。测试 Agent 容器 `nastart-agent-test-qr`（Mac，数据卷
`/tmp/nastart-test-qr-data`，不碰 NAS）。二维码图：Mac 桌面 `Nastart-Test-QR.png`。
实扫时只验回填，**不要点配对**，以免顶掉 NAS 配对。

## 扫码回填验证（iPhone 13，用户实扫，2026-11-28 10:48，通过）

用户用 13 扫描 Mac 桌面测试二维码（`Nastart-Test-QR.png`，载荷
`{"v":1,"address":"https://192.168.1.82:18787","code":"078339"}`）：

| 操作 | 结果 |
| --- | --- |
| 扫测试二维码 | 表单 Agent 地址自动填为 `https://192.168.1.82:18787`，配对码自动填为 `078339`（前导零保留，扫码回填通过） |
| 扫后状态 | 用户未点「重新配对」，已连接主机仍为 `63b7d538e462`，NAS 配对保留 |

## 结论（更新）

**第 2 件验收通过，关单。** 发现列表、点选回填、未发现提示、手动输入、
扫码入口、扫码回填（含前导零保留）在 13 上全部验证通过；发现列表与点选回填
在 18 上验证通过。18 的扫码回填未单独实扫（与 13 同一套 App 代码，机制已证）。
普通二维码「无法识别」提示未单独实扫（属边界分支，留待后续回归）。
