# Apple TV 设备首步下移：真机软件遥控回执

依据 [修复交接](GEMINI-2026-12-14-TV-DEVICES-TAB-FIRST-DOWN-FIX.md)。Apple TV 4K 第三代（tvOS 27.2），清流深色、已有 Debug Plus。以 `9f6f095c` 加当前完整工作树重编 arm64 Debug，严格验签及内嵌库检查通过；未清理或回退源码，未改 NAS、原配对、证书、CarPlay 或 Release CloudKit 门槛。

- 签名 ZIP SHA-256：`4648ebfb88d52127aaceec3b6ef8035fc66da9fe8c237441e16044e37021693d`。
- 主程序：`28f5db70ad3d211b7878a5a1a8f5a002f7c23d339e844caa303519fa5f50d9c8`；实装 Debug dylib：`291f7be90355a56d5fc81584f86d298eb9a68327d43cd5a17fa843ac54801c16`。
- 既有 Team 同设备有效 Debug 描述文件至 12 月 20 日 10:03:04（北京时间）。11:03:24 保数据覆装，应用路径 UUID `20722BE6… → B274B128…`；11:03:26 无参数普通启动。安装后、启动后、操作后，22 键偏好整文件与安装前字节一致。

## 实屏结论

输入来自 Mac Device Hub 软件遥控，不是实体 Siri Remote。电视画面单独取证。

1. 普通启动后，顶栏由启动台 Right 至「设备」，先留焦点仍在顶栏的实屏。只按一次 Down，橙框直接落左列「文件」，旧包落中列「网络」的偏差未复现；七格仍正常。
2. 文件：Select 打开「设备文件」，Back 原文件卡。Right 到网络，Select 打开「网络信息」，Back 原网络卡；Down 到容器，Select 打开只读 Docker 容器页，Back 原容器卡。子页原始截图与现场信息留本机，分享只用无端点的焦点截图。
3. 事项实屏切至「待办」，仍为空，没有真实同步条目，故不测详情返回或人为造条目。播放器与连接管理沿用 [上一包软件遥控预验](MUSE-2026-12-14-TV-DEOPS-FOCUS-DEVICE.md)；本包尚未做这两项的实体遥控复核。实体操作与 AirPlay、剧集／音乐、Home/Back 实声各自保持独立窗口。
