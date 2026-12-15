# T03 合入与 Muse 验收 · HTTPS 信任和 DSM 会话

2026-12-01 · A-P0-01、A-P0-04 的 WebDAV 子项、C-P2-01 的 DSM 子项

## 集成范围

- 主工作区 `/Users/lagransun/workspace/Nastart`，HEAD `aa35948e` 及在位未提交源码。独立候选补丁 SHA-256 校验通过。合入前核对前包的 627 个输入，唯一偏差为 T01 真机反馈后新增的宿主测试，合入时保留该用例。 [独立候选](CODEX-2026-12-01-AUDIT-T03-TRUST-START.md) · [T01 与 T02 双机反馈](MUSE-TO-CODEX-2026-12-01-AUDIT-T01-T02-DEVICE-ACCEPTANCE.md)
- `CertificatePinStore` 用同一锁保护读、写和重置。记录损坏时拒绝当成空库。已有指纹发生变化时拒绝连接并保留旧项。首次保存自签信任时先写锚再发布指纹，读取核验两者一致。现行恢复入口是「我的 → 隐私 → 重置信任证书」的全局确认。端点级换证交互留待后续。
- HTTPS WebDAV 的目录、NFO、海报、单次和池化 Range 读同源已批准锚。握手检查 host、port、叶证书与 SSL 策略，无锚时走系统校验。池化读的锚随播放 reader 创建。DSMClient 销毁时收尾自建会话，注入的会话由调用方管理。 [证书存储](../../../../ios/Nastart/Nastart/Core/Stores/AppStateStores.swift#L32) · [WebDAV 传输](../../../../ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/WebDAV.swift#L102) · [DSM 会话](../../../../ios/Nastart/Nastart/Core/Stores/DSMClient.swift#L400)

## 签名包

- Xcode 26.6（17F113）普通 Debug iPhoneOS，2026-12-01 09:54:56 开始、09:56:39 完成，时区 +08:00。Bundle ID `com.changliwen.nastart`，版本 `0.1.0 (1)`，最低 iOS 16.0。
- 包路径为 `/Users/lagransun/Library/Logs/Nastart-T03-Integration-20261201-4nek0y5k/DerivedData/Build/Products/Debug-iphoneos/Nastart.app`。
- `Nastart` SHA-256 为 `1bd0872e85e1cb451970876ee95bd8e16b698a0832c8ea9200e148000ddb160e`，`Nastart.debug.dylib` 为 `bc2f2a07c06eba658f626ec8b06e7d58877d96520911fc8fe545f234fdae8ce6`。
- 签名通过 `codesign --verify --deep --strict`。描述文件覆盖前包已登记设备，到期为 2026-12-02 10:15:16 +08:00。安装时逐机重新核验。源码输入清单 SHA-256 为 `48c6cf8468bd5fab82e9cb6ed58f4f2afb94b00244e2b28d7b8d2a0b5063ee97`，627 项构建后均一致。
- 首次复用复制的 Clang 缓存因路径绑定失败。用当轮目录重建本地模块缓存后，普通 Debug 构建与验签通过。`3176c582` 原包两份哈希复核一致。

## Muse 验收

1. 先读根目录操作约定、当前接续和真机手册。确认独占窗口，从 iPhone 13 开始，再独立验 iPad A16。逐机重新查询设备名称、型号、系统、UDID、连接状态，核签名、描述文件覆盖、当轮包的双哈希。保留数据覆盖后普通启动，核实际进程与启动台上的已保存连接状态。完整设备身份留本机私有证据。 [项目规则](../../../../AGENTS.md) · [当前接续](../../../handoffs/CURRENT-PLAYBACK-HANDOFF.md) · [真机手册](../../../development/PHYSICAL-DEVICE-REMOTE-CONTROL.md)
2. **T03 已存连接回归。** 在获准窗口用已有配置检查 DSM 正常恢复、打开设备文件目录，记录实际连接端点。隔离 WebDAV 有已批准锚时核目录、海报或 NFO、播放起播、一次 seek 及退出。FTPS 用隔离来源核目录及一次 Range。同一系统信任 HTTPS 来源可作对照。有播放器窗口再补 B-01 实点「更多 → 睡眠定时」和「播完当前后停止」，或 T11 片尾「从头播放」，分别记录实际首帧与手指／WDA 操作。
3. **T03 隔离 TLS。** 仅在没有生产信任条目的独立环境，用受控端点先连证书 A，再切至 B 并新建连接。预期拒绝且诊断出现证书变化，取消重置后依旧拒绝。切回 A 应可连。需额外验证确认重置时，仅在该隔离环境执行全局重置并重新建立 B 的可信记录。生产 DSM、WebDAV、FTPS 的证书与保存条目保持原样。隔离条件缺失时记录待测项。
4. **T01／T02 冒烟。** 关记住选项后取消并重开，原填写仍回填。TMDB 设置重开应显示已有 key 已保存。写入、替换、删除用隔离凭据。保留已有 `3176c582` 双机证据。
5. 回传每台设备的包哈希、安装与启动结果、用例结论和未测范围。失败附脱敏日志或截图、时间、步骤与实际／预期结果。换证要注明 A/B 顺序、拒绝出现在哪个阶段、是否为新连接。播放另记路线、时钟及实际首帧。
