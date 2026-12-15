# iPad A16 PX-12 真机验收
2026-12-11，北京时间。iPad (A16) iPad15,7，iPadOS 26.6 / 23G71，USB。
- HEAD 9f6f095ceeb536ad1a2071d2000c45e148f57093
- 跟踪差异 SHA-256 acb540a76c066b09a3bafb667c1a8d08e2545e73cb108c800ff3ed611d8703af
- 未跟踪输入清单 SHA-256 39a59fbe6e9b8e0081ca16647196848e5fc30bcfd0baa0ed7868007520ce68ca
- arm64 Debug 08:05:31–08:06:02。签名 ZIP SHA-256 f373fd1cb25d52e2cff34950b8fa99044621f7d452c3b3d7688a2031e0df6f08；主程序 SHA-256 b7fab678f69569da90448c199bf405f65d2e1e6d6376dc4cea54fc14892c0821。已核签且对应目标设备；描述文件有效至 2026-12-14 10:29:16。
- 08:06:16 保数据安装和无参数启动成功。安装 UUID 从 81AA8E42-6AF5-45E0-95D8-AEBA3EB2503D 换为 5F91B588-B12B-45F0-A2A0-27BEFC9964FC，与签名包部署回执对应。覆装前后 35 个偏好键全文件字节一致。普通启动后仅 StoreKit 两个检查时间戳变化。

## 输入工具对照
第一轮 W3C 单批三段触控前，S02E01 确认为在播，1180×820 pt 视口内目标依次为 S02E02 (988,588)、选集 (212,721)、S02E03 (988,644)。只记录到选集按钮 08:09:02.452 `action=close`、`episodeChangeInProgress=false`，无 S02E02/S02E03 行激活或提交；稍后标题与在播仍为 S02E01。该次没有形成产品测试所需的第一条请求，不能判成第二输入或协调器故障。

## 有效真机双请求
独立坐标触控重试，真实 Jellyfin / AVPlayer localHLS，从 S02E01（`995D0194`）在播开始。使用 12 Mbps、1.25×、锁横屏作准备条件，不重复验收已通过的跨季设置保持。三点坐标同上。下列间隔按应用单调时钟计算，不能用主机发指令时间代替。

- 08:12:34.844 选集 `open`，随后 `episode_panel_presented`（`selectionEnabled=true`）。AX 前置快照中 S02E02、S02E03 同时可点。
- 08:12:40.175 S02E02 `episode_row_activated`，协调器 `start` 尝试 3。
- 08:12:40.973 选集按钮命中，`action=keepOpen`、`episodeChangeInProgress=true`。相对首提交实测 **0.821 秒**，不是指定约 0.42 秒；只证明该时点仍在途时的重按行为。保留首次挂载，未产生第二次挂载事件。
- 08:12:43.071 S02E03 行触发，协调器 `replaces`、`inFlightAttemptID=3`，距首提交 **2.933 秒**；早于首尝试终态约 0.013 秒（单调时钟）。
- 08:12:43.078 尝试 3 **abandoned**，后继为 4。08:12:45.969 从同一来源 trace **仅一次** `replacement_committed`，`995D0194 → B10EB681`；08:12:46.066 尝试 4（S02E03）终态 `committed`。截图有实际画面与《逝者永恒》标题，AX 与重开列表均核 S02E03「在播」。08:13:14.373 新面板挂载。
- 08:13:20 停止本轮 Runner、恢复无参数普通启动。用户暂缓真人中央单击与原生 VoiceOver，未将 WDA 输入作为这两项证据。不关闭历史 `153E8DA4`；没有更新其他设备或修改产品源码。

依据 [Codex 选集重开交接](./CODEX-2026-12-11-IPAD-PX12-EPISODE-REOPEN.md)。
