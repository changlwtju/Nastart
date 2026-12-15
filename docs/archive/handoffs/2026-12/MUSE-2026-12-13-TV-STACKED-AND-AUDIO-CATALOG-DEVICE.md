# Apple TV 栈列启动台与 Audio Station 分页真机回执

同包接续 [栈列启动台](CODEX-2026-12-13-TV-STACKED-LAUNCHPAD-PARITY.md) 与 [目录分页](CODEX-2026-12-13-TV-AUDIO-STATION-CATALOG-PAGING.md)。北京时间 2026-12-13 19:40–19:43，基于 HEAD `9f6f095c` 加完整工作树重新构建同一份 arm64 tvOS Debug；跟踪差异 SHA-256 `70895e40f69ad4236e876d243ea1892030006db919f6c09345262b6f334b292c`，未跟踪文件也在构建前后逐项复核。未改产品源码。

- Apple TV 4K 第三代（AppleTV14,1），tvOS 27.2，原配对。现装路径由 `430AC3A9…` 换至 `185DAEC8…`，沿用覆盖目标的 Debug 描述文件（有效至北京时间 12-14 10:06:33），签名前核架构与签名身份，签后严格核签及内嵌库检查。保数据覆装、覆装前后偏好字节一致、无参数启动。TV Release CloudKit 门槛及原 DSM、证书、超时不动。
- 签名 ZIP SHA-256 `a9f7460ffff4268e2509b79fb3756347d6beed3c52151928e22ec77abdb1e7e0`；主程序 `cb5119f89e43d1e735685d2622f40c84a40e8e5ceb8eb6849eb6f231783b0e12`；Debug dylib `faae626ca8880a8f134788c34ca5b8c4ea817a531d41e72ff6f27c2beb466223`。是本轮重建签名产物，不沿用 Codex 的无签名产物哈希。
- 首次启动实屏 F01-9668：既有 Debug Plus 开关为开启，保存主题为栈列。已连接 DSM 名称与在线同行、型号版本及运行时长在次行，三项细条可见，左分类右服务。初始实屏未见「需关注」；不人为停服务。
- 发出一次实体遥控清流→栈列现场操作邀请，原栈列抓屏已留。尚未收到操作完成确认，清流对照、左右栏实体遥控与真实 Audio Station 后页待验，不以模拟器计为真机通过。已有 DSM 诊断证据沿用；本窗未遇自然部分超时。
