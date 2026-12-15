# Apple TV 影音优先启动台：装机和首屏核对

- 来源：[开发交接](CODEX-2026-12-14-TV-MEDIA-FIRST-LAUNCHPAD.md)。完整工作树 HEAD `9f6f095ceeb536ad1a2071d2000c45e148f57093`，构建签名前后差异与未跟踪文件一致，通用 arm64 tvOS Debug 编译成功。
- 签名 ZIP `0d93dd6ae5feebb3196a143bf9d69a355a8cfb66a13b2b505ce31d1e03aa3ec2`；主程序 `e8042c5edfc22731dea777d1f9f4c114d130357a6d5071bd2f052ba6ecadc88b`；Debug dylib `d8c4ffc152aed045b51fa0d7e7258463887b5259c825a5138f8b630ed175b96c`。嵌套签名及包内校验通过，沿用原 Team 和设备覆盖，描述文件至北京时间 12-20 10:03:04。
- Apple TV 4K 第三代，tvOS 27.2 (24K122)，既有配对。12:12:09 保数据覆盖（B274B128… → 3CFAA2C9…），12:12:11 无参数启动，覆装后及启动后 22 键偏好文件字节一致。
- 清流深色实屏：DSM 在线和运行时间分行，真实 Jellyfin 数据显示两项带非零已有进度的继续观看，影视有 Jellyfin、音乐有 Audio Station，另有存储与媒体。截图由 Mac 直接从电视采集，无实体遥控动作。未点播，不把卡片渲染当成真实续播；入口回焦、启动台设置、网络诊断导出尚未验收。等实体遥控窗口一并取证，AirPlay 独立。不改 DSM、登录与内容设置。
