# Muse 真机验收：T04 返工（发现 d 既存告警清理）— iPad A16 回归（2026-12-01）

## 包身份

- 路径：`/Users/lagransun/Library/Logs/Nastart-T04-Rework-20261201-t130207/DerivedData/Build/Products/Debug-iphoneos/Nastart.app`
- 源码：`/Users/lagransun/workspace/Nastart` 当前最新（含 T04 返工：AppStateStores.swift SHA-256 54ed917678d81886e2bf09193e7c87f07261f9f94766e4aa15ff79a677ff1796、TaskNotificationTests.swift SHA-256 38c2248267c24da8ec3bdc5b3a4f3492da940277189d53d702b928fd9b487488），Xcode 26.6 Debug，构建 2026-12-01 13:02:15–13:03:09 +08:00，`BUILD SUCCEEDED`
- Nastart SHA-256：`2550c2e2d7c48e427bc09a6cf9165717a7b64294d48e0a8317b03e37892dea73`
- Nastart.debug.dylib SHA-256：`751271747c1700192faf8da8ea1c397e499649cadd524dce2a214f182270f33b`
- codesign --verify --deep --strict 通过；描述文件 a2e036c3-11a9-445b-b4a1-8cf8d2baddfe，到期 2026-12-08 10:12:16 +08:00
- 旧包：合并包 37381f11

## 设备

- iPad A16（iPad15,7），iPadOS 26.6，UDID 00008120-000865400C920032，USB

## 结果汇总

| 验收项 | 结论 |
|---|---|
| 安装（保留数据覆盖）+ 普通启动 | 通过（devicectl 安装，13:05:30，容器 802DDA4D-C906-44AF-9528-0B4A2C6AE223；启动 PID 6429，进程路径与新包安装容器一致；启动台 DS918+ 在线、DSM 在线、Homepage 在线、Jellyfin 在线、qBittorrent 在线、MetaCubeXD 在线、code-server 在线、硬盘 5%；Radarr/Sonarr/Prowlarr/Home Assistant 为警告，真实服务状态；Agent 未配对，预期） |
| 回归无新误报 | 通过（检测前监测项与待处理页均无「服务不可达」/「nastart-agent」；手动运行自动检测 13:08，等 45 秒后两页仍无；待处理页仍只有 2 条既有逾期项，真实条目「检查 NAS 证书」「测试本地通知送达」未被误删；AX 树 `服务不可达=False`、`nastart-agent=False`） |
| 前后台收敛 | 通过（WDA `/wda/homescreen` 报 `unknown command`，改用 devicectl 重启动拉起，同一 PID 6429 回到检测前待处理页，无崩溃、无状态翻转；回启动台后各服务状态与启动时一致） |

## 恢复原状

- DSM 连接完好（在线），原 DSM 凭据、TMDB 凭据均未读明文、未修改、未删除。
- App 正常在启动台，无崩溃；iPad 仍为未配对状态（与本轮开始时一致，无新增回归）。
- 未点「配对 Agent」、未填任何配对码、未动套件中心、未改 NAS/VPN。

## 证据

Mac：`/Users/lagransun/Library/Application Support/Nastart/DebugEvidence/2026-12-01-audit/`，前缀 `shot_ipad_t34r_`（本轮共 8 张，`shot_ipad_t34r_01` 至 `shot_ipad_t34r_08`）。

## 说明

- iPad 本轮 WDA 会话全程稳定，未出现上一轮的 404 失效。
- 本轮只验证返工包在 iPad 上无新误报；既存告警清理本身须由 13 上的既存告警复验确认（iPad 上无既存告警可清）。
