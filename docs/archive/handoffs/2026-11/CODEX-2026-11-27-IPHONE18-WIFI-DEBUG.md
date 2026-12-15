# 2026-11-27 iPhone 18 Pro Max 无线调试复核

- 首轮用 macOS USB 硬件清单核对目标 UDID。Xcode 27 Device Hub 的 Info 显示 iPhone 18 Pro Max、iOS 27.0 和同一个 UDID，设备在 Available 且已配对。Info 页及设备更多操作中均无 `Connect via network` 勾选项。
- 用户解锁手机、保持 Wi-Fi 并拔线。USB 硬件清单中的目标消失，Device Hub 将其移到 Unavailable，显示 `Currently Unavailable iPhone must be nearby or plugged in to connect with this Mac.`。「Pair Nearby Device…」停在 `Waiting to pair.`。
- `idevice_id -l` 返回 `ERROR: Unable to retrieve device list!`。`devicectl` 在插线阶段出现 `Timed out waiting for CoreDeviceService to fully initialize`，拔线后两版 Xcode 的查询均超时。Xcode 26.6 使用临时 `UseDestinationArtifacts` 配置尝试运行已安装 Runner，结果为 `The requested device could not be found because no available devices matched the request.`，退出码 70。WDA `/status` 请求报告 `Couldn't connect to server`，无 HTTP 响应。命令会话的路由和 ICMP 查询报 `Operation not permitted`。
- Mac Wi-Fi 的 TCP/IP 设置显示 IPv6 原为关闭。用户批准后，将当前 Wi-Fi 的 IPv6 改为「仅本地链接」。同一 Wi-Fi 仍已连接，Mac Wi-Fi 接口已出现 `fe80::` 链路本地地址。
- 启用本地 IPv6 后，设备在第一次拔线状态下仍显示 Unavailable，附近发现仍等待。用户随后将手机解锁并重新插线。USB 目标与 Device Hub 的 Available 均恢复。
- Xcode 26.6 的 Devices and Simulators 单独核对过两台同名 iPhone。iPhone 13（iOS 16.3.1）有 `Connects via Network`。核对型号和 UDID 切到 iPhone 18 Pro Max（iOS 27.0）后无该复选框。
- 用户第二次拔线后，目标从 USB 清单消失，且再次从 Device Hub 的 Available 移到 Unavailable。`devicectl` 返回 `ERROR: Command timeout of 12.0 seconds exceeded. Assuming command got stuck and aborting.`。Xcode 26.6 的已装 Runner 运行仍以无可用目标退出，`/status` 无 HTTP 响应。当前命令会话的 `DNSServiceBrowse` 报 `-65563 (Service Not Running)`，直连目标的开发服务与 WDA 端口均报 `[Errno 1] Operation not permitted`。直连错误无法判断手机上的监听状态。
