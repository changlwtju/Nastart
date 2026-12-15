# 2026-12-15 P2 三端 UI 一致性真机回执

承接 [GEMINI P2 交接](GEMINI-2026-12-15-UI-CONSISTENCY-P2-SHARED-TEMPLATES-AND-GUARDRAILS.md) 与 [Batch 3 真机回执](MUSE-2026-12-15-UI-CONSISTENCY-BATCH3-DEVICE.md)。未重跑 P0／已通过 Batch 3 路径，未改动源码、NAS、账号、端点、凭据、证书、配对、Plus、CarPlay 或播放状态机。表内时间均为北京时间。

## 构建与覆盖安装

- 12:07:45 记录构建输入：HEAD `9f6f095ceeb536ad1a2071d2000c45e148f57093`，包含全部本地未提交修改。tracked diff SHA-256 `7c8a42e0a88eafc57d206043b5282e66ce1d77a0ae6e43bbbeb6196077b882f9`；untracked 文件校验清单 SHA-256 `230cb950f26000e26668d330278016767ec46b6efe3f8ad29b893369143c85e5`。签名前再次比对这两项。
- 两端通用 arm64 Debug 重建成功。核现有签名身份、描述文件有效期与目标设备覆盖、嵌入库和严格签名；校验 ZIP 与从 ZIP 解出的主程序 SHA-256。tvOS 仅使用现有 Debug 签名，Release CloudKit 门槛不变。
- iOS ZIP `32dc50915db1240879dabc0872e9f47d6e4918120ea89f4c8011a0dace318eed`；主程序 `8ebaac0e7315e33df0a2a4cfe2e1bd0ec4a37ebf97bc15eff307ca1fa703c55b`；描述文件有效至 12-15 18:57:45。
- tvOS ZIP `78de15cbaac55c57368e347d8bd821c03a72c3b3e4c393c68061dbeea3457187`；主程序 `3d2593751c30efea271aaded7119a02ad4c413bae12a96f41296f384488235b3`、Debug dylib `801b63ab7894143c5372097e57eaf099d34aa7940ebb9259af48d1a392e7135a`；描述文件有效至 12-20 10:03:04。

| 设备 / 系统（UDID 后缀） | 现装路径标识，旧 → 新（前缀） | 覆装 / 无参数启动 | 偏好核对 |
|---|---|---|---|
| iPhone 13 / iOS 16.3.1（E0401E） | 4438B94B → EB6EB7B2 | 12:10:07 / 12:10:09 | 48 键，仅 `diagnostics.entries.v1` 改变，非整文件字节一致。 |
| iPad A16 / iPadOS 27.2.1（920032） | C3428742 → 30E7C9F9 | 12:10:04 / 12:10:05 | 覆装前、覆装后及首次普通启动后的 39 键均字节一致。 |
| Apple TV 4K 第三代 / tvOS 27.2（99801E） | 4276920A → 0152F1A0 | 12:09:57 / 12:09:59 | 覆装前、覆装后及首次普通启动后的 22 键均字节一致。启动台实屏正常，DSM 显示在线。 |
| iPhone 18 Pro Max | 本窗不可达，不动 | — | 原配对、DSM 原域名与显式端口不变更。 |

三台旧安装路径与 Batch 3 对应。新包身份由已验签产物、安装回执及新路径关联确认，不将同版本号当作二进制校验。

## Navidrome 大字号叠压专项

在两台物理设备使用 Debug 内置 Navidrome 合成曲库，仅本次进程配置栈列、深色、AccessibilityXL（辅助字号 10），无模拟器、无改系统字号、无改账号。WDA 点进「歌手」，确认「艺术家」分段已选中。以导航栏下缘到「歌曲」按钮上缘的垂直差检验与原缺陷相同的冲突。

| 真机视口 | 顶栏下缘 /「歌曲」上缘（pt） | 结果与脱敏实屏 |
|---|---|---|
| iPhone 13 竖屏 390 × 844 pt | 91 / 132，间隔 **41 pt** | 「艺术家」标题内联居中，无叠压。[实屏](p2-ui-device-evidence/phone13-navidrome-artists-dark-ax10.png) |
| iPad A16 横屏 1180 × 820 pt | 145 / 175，间隔 **30 pt** | 「艺术家」标题内联居中，无叠压。[实屏](p2-ui-device-evidence/pad-navidrome-artists-dark-ax10.png) |

iPad 从「启动台 → 存储与媒体 → Navidrome」只读进入原生授权曲库，首页加载实际分类与数量。另用相同 AccessibilityXL／深色进程配置、**不启用夹具**复验：顶栏至「歌曲」仍为 **30 pt**，[真实库脱敏顶部实屏](p2-ui-device-evidence/pad-live-navidrome-header-ax10.png)。艺术家和歌单各打开一个条目再返回：两次均命中原条目标识，回程前后行框都为 `(50, 298, 1080, 102) pt`。两端补验首尝试遇 WDA HTTP 连接关闭，非产品异常；重启 iPad 测试通道后真实库闭环完成，iPhone 13 真实库回程不计通过。没有写歌单、评分、播放记录或连接配置。两台移动端结束后再次无参数启动，本轮测试通道已停止。

## 挂起的现场项

- iPad：系统双 App Split View 动态换宽与选中保留，以及原生 VoiceOver 焦点顺序／回焦。WDA 元素树与进程级字号不替代上述验收。
- Apple TV：**尚无**实体 Siri Remote 与十尺距离取证。Batch 2 帮助／隐私两级 Back、Batch 3 Emby／Plex 与 Navidrome 歌单进出焦点仍待验，不用普通启动截图判通过。
- Emby／Plex 可读目录、外置播放器选择器末行未取得真机结果；没有修改账号、连接或启动额外播放。未把缺少样本视作产品失败。
- 工具产生的原始日志、偏好与含私人内容实屏不入库。无需重测 Batch 3 已验的启动台搜索、管理服务及 Audio Station 列表。
