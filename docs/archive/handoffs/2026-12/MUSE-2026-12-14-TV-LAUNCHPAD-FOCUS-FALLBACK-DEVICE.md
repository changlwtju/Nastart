# Apple TV 续播回焦修复：装机回执

- [开发交接](CODEX-2026-12-14-TV-LAUNCHPAD-FOCUS-FALLBACK.md)。从完整工作树 HEAD `9f6f095ceeb536ad1a2071d2000c45e148f57093` 重建 arm64 tvOS Debug，构建输入与签名前的 tracked 差异及未跟踪清单一致。
- 现有配对 Apple TV 4K 第三代，tvOS 27.2 (24K122)。保数据覆装 2026-12-14T12:59:58+08:00，安装身份 3CFAA2C9… → 47AF7DAD…；无参数启动 2026-12-14T13:00:00+08:00。覆装后及启动后，22 键偏好文件字节一致。
- ZIP SHA-256 `0e4aa9607624cf3c0a91af94d2f11ef002d8c30e4302efdfdca606209329955b`；主程序 `bfc018cb30c6f4e0486347158d845e80d5c71628cac771e8316bb8488757db84`；Debug dylib `13bbe89902a6872c7b2501f8ad38258758b24721fa7e495c613cdd30bfe0e1b6`。严格签名及 ZIP 内校验通过，描述文件有效至北京时间 12-20 10:03:04。
- 清流深色：真机首页仍有两条带既有进度的真实 Jellyfin 继续观看卡。未播放、未改库、未人为移除原卡；实体 Back 回原卡与自然移除后的同组相邻回焦均待验。现场验证前后截图从 Mac 采集。AirPlay 不在本批。
