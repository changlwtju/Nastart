# 2026-12-08（北京时间）后台音乐与 DSM 分层诊断 · 真机回执

接续 [Gemini 实施交接](GEMINI-2026-12-07-TV-AUDIO-FOLLOWUP-AND-DSM-HARDENING.md)。实际源 main@9f6f095ceeb536ad1a2071d2000c45e148f57093 + 完整未提交改动；签名前源码快照 tracked diff SHA-256 2ce8e7d12253de954c2ba4eaec7fdbfc64f8b1ed480bc19c98b08be1ec87c419、未跟踪文件清单 86358ddbadf9fa5385834ba7a3e1895f13b51a26830cf780c814f01ebd17b04a。两端原配置 arm64 Release 及同源 TV Debug 均重新编译并验签，未回退源码或改产品文件。主程序哈希为实际安装使用的签名包内部核验，不是从设备独立读回。

| 包 | 签名 ZIP SHA-256 | 主程序 SHA-256 |
|---|---|---|
| iOS Release（3 台现装） | 99aaa53899751de98b599eef650e65e49424abd0312405376204ee925b602f63 | b77b811c413ea99282cf065470344204244135da219c60b5726f13f51520ea38 |
| tvOS Release（拒绝验收，已替换） | 50c798626420cd7f3dce5c27ce751a98dde843fbd653cee973782615ed7206b9 | 96940ef7ead39aa74c5c729fcf8b89894f72661aeadc67d81af08e5a37e6e9d3 |
| tvOS 当前源码 Debug（现装） | 4f10902ce8538fa0e1d61070e4b3f047f199b41d4396f14034cce01b2da30a28 | 281b5181809b8fe81b97834819760d4619fd23b9267a2d0a71739f5d465e8af9 |

TV 当前 Debug dylib SHA-256 479aa71d13d1fb991cd0cb7e497e8817231fb9854dbeb090952c056ff8e0717f。两份签名 TV App 的 Info.plist 均确认 UIBackgroundModes 含 audio。移动签名 profile 本轮有效且覆盖三台，到北京时间 12-08 10:12:36；TV Debug/本轮 Release 使用的设备 profile 到 12-14 10:06:33，不含 CloudKit。完整目标设备标识、偏好和包内部路径保留在本机私有证据；未卸载、改 NAS 文件、真实歌单、凭据、端点或证书。

## Apple TV：已装的是最新 Debug，不是临时旧包

Apple TV 4K 三代／AppleTV14,1／tvOS 27.2 (24K122)，局域网连通，未报 4016。03:24:40 Release 保数据覆装成功，20 键一致；但普通启动在 03:24:42、03:25:21 两次回系统屏并生成 EXC_BREAKPOINT / SIGTRAP，栈为 CloudKit → TVCloudSyncStore.forCurrentInstallation() → NastartTVApplicationContent 初始化。Release 编译启用 NASTART_TV_ICLOUD，项目要求 CloudKit 云容器／KV store，现场描述文件及临签成品没有相应授权。不是 DSM 或网络故障。下次 Release 应在安装前将目标 entitlements 与描述文件和签名成品逐项核对；原功能 Release 需要匹配含 CloudKit 且覆盖真机的 profile，禁止照抄或伪造未经授权的 entitlements。

依用户确认 03:27:57 临时恢复上一版 Debug 并看到 DSM 在线，随后依用户最新要求 03:30:34 装入本批当前源码 Debug，03:30:36 无参数启动。新装路径、20 个偏好键覆装前／后／普通启动后三份原始字节及进程核验均通过。4K 屏实见 DSM 在线、启动台焦点、「DSM 分段加载耗时已记录」及「加载耗时」按钮，这是新版实屏；没有实体遥控进展开页。未将 Info.plist、在线或模拟器通过当作 Home/Back 实声、30 秒续播、不偷播、定时、实体遥控焦点、Navidrome 跨端星标、真实 DSM 毫秒/重试通过。

## iOS Release

- **iPhone 13（iOS 16.3.1 / 20D67，USB）**：03:26:52 原位安装，03:26:54 普通启动，44 键三份字节一致。最初 ios-deploy 导出偏好文件截断，因此改由原有授权 House Arrest 完整读取后才安装。标准与辅助大字号均实见顶栏队列、底部只剩主控／模式；队列分别可点开，辅助大字号按钮 44×44，关闭后保持《夜曲》00:15 暂停。恢复原系统字号。
- **iPhone 18 Pro Max（iOS 27.0 / 24A8428，局域网）**：03:25:37 原位安装，03:25:39 普通启动，40 键三份字节一致，原 DSM 域名、端口配置不变，原授权《阳明山》播放器有时钟推进。标准及辅助大字号实屏顶栏队列（82×44 → 44×44）、底部无第二排；点按后现场脚本未稳定观察到队列 sheet，不标触控通过或确定产品故障。字号恢复。iPhone 13/18 的实人单手可达性与实际 VoiceOver 朗读本轮未验。
- **iPad A16（iPadOS 26.6 / 23G71，USB）**：03:25:30 原位安装、03:25:31 普通启动，35 键三份字节一致。《夜曲》横屏队列侧栏 → 竖屏 sheet → 横屏侧栏保持同曲及选中，时钟 00:40→00:52；顶栏歌词侧栏来回旋转，竖屏歌词选中，回横屏同曲持续播放。恢复横屏、暂停并收尾自己的测试。DSM「设备 → 资源概览」显示实际 NAS 资料，iOS 当前源码没有 TV 同名「加载耗时」七阶段面板，不能按 TV 指标验收 iOS。

## 真实起播、切歌和草图

- iPhone 13《夜曲》真实 MP3/206，gen 1，播放器 ready 185 ms、首时钟 792 ms，Wi-Fi 下 routePrivate=no。iPad《夜曲》gen 1 ready 29 ms、首时钟 412 ms；下一曲《蓝色风暴》gen 2 ready 171 ms、首时钟 543 ms；两首真实直通 FLAC/206、私网。数字从本轮 iOS 初始化时间戳计；ready 可是 buffering，首时钟不等于首 PCM、物理发声或从点按算起。未在 iPhone 13 制造公网切换；无近距录音，没有证据将延迟归给某条链路。TV 源码中的 streamOpenMs 实际记录 prepareToPlay 返回，不将它当收到网络首字节。私网切 4G、冷门真样本、真实 Navidrome 可写边界留待。
- 1920×1080 草图左封面和专辑信息、右单列曲目，层级清晰，可以进开发。上线前去掉图中说明文字，除无图回退应替换示例占位；把“焦点”外框与“正在播放”图标分开，当前行仍保留曲序，使用长曲名及 12 首以上列表验证可读、滚动及 Back 回原行。
