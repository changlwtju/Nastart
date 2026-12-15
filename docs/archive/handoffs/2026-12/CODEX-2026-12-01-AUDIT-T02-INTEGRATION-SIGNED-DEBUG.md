# T01 与 T02 合入签名 Debug 交接

2026-12-01 · Nastart 主工作区 /Users/lagransun/workspace/Nastart · 源码 HEAD `aa35948e` 含当轮 627 项输入清单及未提交源码

## 下载与签名身份

- 构建于 2026-12-01 08:06:05 +08:00，Xcode 26.6（17F113），Debug／iPhoneOS，`com.changliwen.nastart` 0.1.0（1），最低 iOS 16.0。有效签名及嵌入框架通过 `codesign --verify --deep --strict`。
- 包在 `/Users/lagransun/Library/Logs/Nastart-T02-20261201-l7vfd8ed/DerivedData/Build/Products/Debug-iphoneos/Nastart.app`。
- `Nastart` SHA-256 为 `3176c5821b7c7ded34aee70edcb366deee6c49fc0e0c2eef28ec4cacf495a78c`。
- `Nastart.debug.dylib` SHA-256 为 `a936234ca108c8340ed55f43b66ff72342a69e1c182f0ff61c07bc5fa7363e80`。
- `signed-source-manifest.json` SHA-256 为 `a55ab64471f5fd07230c6170bea1378e6ec26fbdfb95366be7c9b60423a4c740`。个人开发描述文件覆盖已登记 iPhone 13 与 iPad A16，到期为 2026-12-02 10:15:16 +08:00。当轮仍需重新核实际设备和有效期。
- 包含 T01、T02。T03 的候选修改在独立工作树。真机安装和验收交 Muse。

## 代码审查及测试

Gemini 补丁 SHA-256 为 `933fde88888062b69b23108d626061b2a6389c933e8ada2c1144343c97fedf20`。已做正向检查、合入、反向检查，两个合入文件的哈希与交接一致。TMDB 先用 `SecItemUpdate`，只有 `errSecItemNotFound` 才走 `SecItemAdd`，遇到 `errSecDuplicateItem` 只重试一次更新。删除仅由明确的删除入口执行，写入失败保留旧项。宿主测试加入以随机测试 service 验真实 Keychain，退出清理该 fixture。 [Gemini 原始交接](GEMINI-2026-12-01-T02-TMDB-CREDENTIAL-VAULT.md) · [T01 交接](CODEX-2026-12-01-AUDIT-T01-DSM-REMEMBERED-LOGIN.md)

| 验证 | 结果 |
|---|---|
| macOS NetworkMedia 基础回归 | 执行 393 项，6 跳过、0 失败。含 TMDB 凭据 2 项、元数据 16 项。 |
| 两个曾挂起的 WebDAV 传输测试 | 分别独立执行，重定向和取消 2/2 通过。NetworkMedia 合计执行 395 项，6 跳过、0 失败。 |
| iOS 26.5 隔离模拟器、NastartTests 宿主 | 5/5 通过。T01 4 项，加 T02 `.live` 首次保存、替换、读取及删除 1 项。 |
| iPhoneOS Debug | 签名构建通过，校验包内二进制及描述文件。 |

原始构建、测试、签名与清单均在包所在私有证据目录。宿主测试的临时模拟器已清理。

## Muse 验收步骤

1. 先读取 [项目规则](../../../../AGENTS.md)、[当前接续](../../../handoffs/CURRENT-PLAYBACK-HANDOFF.md)和[真机手册](../../../development/PHYSICAL-DEVICE-REMOTE-CONTROL.md)。先核 iPhone 13，再独立核 iPad。新包以签名及上述 SHA-256 为准，保留数据覆盖并正常启动，默认使用普通启动条件。
2. **T01** 分别改「记住密码」与「记住填写内容」，验证取消、返回、受控失败后原配置回填及原连接可恢复。成功关闭记忆只在无真实 DSM 凭据的隔离环境执行。
3. **T02** 在独立测试凭据环境确认首次保存、替换、重开读取、显式移除。写入失败保留旧项已有离线注入证据，真机安全隔离条件具备时再额外验证。
4. **顺带验证** B-01 在 iPhone 13 用手指点音频「更多 → 睡眠定时」，记录是否展开及「播完当前后停止」是否阻止下一曲。有相同片源及播放窗口再复核 T11 的片尾 1:39:26「从头播放」，区分手指与 WDA，记录按钮命中、时钟位置、是否回到开头及真实首帧。
5. 回传设备、系统、实际包 SHA-256、安装启动证据和逐项结果。失败附复现步骤、实际与预期、脱敏截图或日志，播放另记片源、入口、引擎和路线。旧包 `0761620a` 的 B-02／B-03 证据单列。 [Muse 原始验收](MUSE-TO-CODEX-2026-12-01-B02-B03-IPHONE13-ACCEPTANCE.md)
