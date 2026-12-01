# 给 Codex：给 iPhone 18 开"通过网络连接"（网络调试），让它能走 WiFi 被驱动

日期：2026-11-27
背景：Nastart Agent 0.5.0 已上线 NAS，iPhone 13 已用原配置验证通过；剩余验收（18 配对、重启后双机复测、旧码拒绝）卡在 iPhone 18 目前够不着——既没插 USB，网络调试也从未开过。用户在 Xcode 27 的 Device Hub → Info 页没找到"Connect via network"勾选框，请 Codex 代为完成。

## 1. 目标

让 iPhone 18 能从 Mac 经 WiFi 被访问，达到以下任一可验证状态即算完成：

- `xcrun devicectl list devices` 里 iPhone 18 不再是 `unavailable`，且拔掉 USB 后仍可达；或
- WDA 能经 WiFi 直连：`curl http://192.168.1.7:8100/status` 返回 200。

完成后 Muse 接着做：18 上配对 NAS Agent、重启后双机复测、旧码拒绝验证。

## 2. 设备信息

- iPhone 18 Pro Max，UDID `00008160-001468D401A0000A`，iPhone19,7，iOS 27.0
- Wi-Fi IP：`192.168.1.7`（2026-11-26 晚实测，lockdown 62078 端口可达）
- WDA Runner 已装（2026-11-26 深夜，描述文件 UUID `1d40bdd5`，到期 2026-12-02 15:05）
- WDA 走 xcodebuild 路线：xctestrun 为 `~/Library/Application Support/Nastart/WDA/iPhone-16.3.1/WebDriverAgentRunner_iphoneos26.5-arm64.xctestrun`，Xcode 26.6（`/Applications/Xcode-26.6.app`），设备上监听 `192.168.1.7:8100`，Mac 侧用 `iproxy 8171:8100 -u 00008160-001468D401A0000A` 转发到 `http://localhost:8171`
- 注意：tidevice 路线在 iPhone 18 上是死路（缺 iOS 27 开发者镜像）；不要用 tidevice 起 WDA。

## 3. 关键前提（先确认，否则勾选框根本不会出现）

**"Connect via network"勾选框只在手机经 USB 连上 Mac 且已解锁时才会出现。**用户没找到它，最可能的原因就是当时手机没插线。这是先决条件，不是 Xcode 版本问题。

请先确认：

1. iPhone 18 用 USB 连上 Mac，手机解锁。
2. `idevice_id -l` 应出现 `00008160-001468D401A0000A`；`xcrun devicectl list devices` 里该设备应为 `connected`（不是 `unavailable`）。
3. 若手机不在身边、插不上 USB，请直接回传"手机未连 USB，无法开通"，不要硬做。

## 4. 操作（在 Xcode 里完成）

在 Xcode（27 或 26.6 均可，建议用 Xcode 27）中：

1. 打开 Window → Devices and Simulators（或 Device Hub），选中左侧 iPhone 18。
2. 切到 Info 标签页，往下翻，找到 **"Connect via network"** 勾选框并勾上。
3. 等待同步完成（设备可能短暂断开重连，属正常）。

若 GUI 操作受限（例如运行环境没有辅助功能权限），可改走等效命令行/脚本方式实现同一效果，但必须达到第 1 节的验收标准才算完成；不要只报"已执行命令"而不验证。

## 5. 验证（必须做完并回传结果）

1. 拔掉 USB 线。
2. `xcrun devicectl list devices`：iPhone 18 应仍可达（不再是 `unavailable`）。
3. `curl -s --max-time 5 http://192.168.1.7:8100/status`：若 WDA 未在跑，可先按第 2 节的 xcodebuild 路线起 WDA 再测；WDA 起来后该地址应返回 200。
4. 回传：勾选是否成功、拔线后 devicectl 状态、WDA 是否可达；失败附报错原文与当时的连接状态（USB 是否插着、手机是否解锁）。

## 6. 约束

- 只做"开网络调试"这一件事；不要改 App、Agent、Xcode 工程或任何设备设置。
- 不要动用户的 Apple ID、密码、描述文件与签名；不要重装 App 或 WDA。
- 配对码、token 留在本机，不要写入任何文档或聊天记录。
- 若发现手机根本不在 Mac 附近、无法插 USB，直接回传该结论，不要编造完成结果。

## 7. 可直接转发的 Codex 指令

> 任务：给 iPhone 18 开"通过网络连接"（网络调试），让它能走 WiFi 被 Mac 访问。
>
> 设备：iPhone 18 Pro Max，UDID `00008160-001468D401A0000A`，iOS 27.0，Wi-Fi IP `192.168.1.7`。WDA Runner 已装。背景：Agent 0.5.0 验收卡在 18 够不着（没插 USB、网络调试从未开过），用户在 Xcode 27 Device Hub → Info 页没找到勾选框。
>
> 关键前提："Connect via network"勾选框只在手机经 USB 连上 Mac 且已解锁时才会出现。先确认手机已用 USB 连上并解锁（`idevice_id -l` 应出现该 UDID，`xcrun devicectl list devices` 应为 connected）。若手机未连 USB，直接回传"手机未连 USB，无法开通"，不要硬做。
>
> 操作：在 Xcode（27 或 26.6）里打开 Window → Devices and Simulators（或 Device Hub），选中 iPhone 18，切到 Info 标签页往下翻，勾上 "Connect via network"，等同步完成。
>
> 验证：拔掉 USB；`xcrun devicectl list devices` 里 18 应仍可达；再按 WDA 的 xcodebuild 路线（xctestrun 在 `~/Library/Application Support/Nastart/WDA/iPhone-16.3.1/WebDriverAgentRunner_iphoneos26.5-arm64.xctestrun`，Xcode 26.6）起 WDA，确认 `curl http://192.168.1.7:8100/status` 返回 200。
>
> 回传：勾选是否成功、拔线后 devicectl 状态、WDA 是否可达；失败附报错原文与连接状态。约束：只做开网络调试这一件，不改 App/Agent/工程，不动 Apple ID 与密码，不重装 App 或 WDA；配对码、token 留在本机。
