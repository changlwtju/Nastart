# 统一音频 3C：iPhone 13 真机回执

2026-12-07 15:27–15:36（UTC+8）。同批基线见 [Gemini 交接](GEMINI-2026-12-07-BATCH-03C-SEEK-TRANSCODE-AND-COLD-FORMATS.md)，不重复 3B 流展示、全曲库和 iPad 旋转/输出。

## 签装身份
- main HEAD `9f6f095ceeb536ad1a2071d2000c45e148f57093` 加完整工作树，编译前后比对一致。tracked diff SHA-256 `20c90edaa5d6f01f160fcec44d3edd3840d527d6a478ad730439856a15568422`，未跟踪文件校验清单 SHA-256 `e092d9802ccf43acfbae04b5b9af5a1705dafd8bf2ceec8dd432eecaf3646fac`。iOS arm64 Debug 编译 15:27:21–15:28:17。
- iPhone（iPhone 13 / iPhone14,5）iOS 16.3.1 (20D67)，USB UDID `00008110-001E543122E0401E`。未签名主程序 `e305b22bb65bb1877b02a96cb674bce716ddc7f562098dfde78c89ee37ee0df4`。
- 签名、profile 目标覆盖与有效期通过；ZIP `58c4de5ed80f626f282d8a0a7d8e2e4b75c1726e3790e57c833c3baa038292a7`，实际安装 IPA `b1d3fb4004d7bf49b6f0ddc8f2e65bd09fcbe247dcdb90331d041ef36a4905ef`；ZIP、IPA 与签名 App 主程序 SHA-256 同为 `a9f281b18332c5fcc8e549408126eed3823b28e3c2be42c7b13157a29120aef7`，没有单独的 Debug dylib。设备确认新安装路径及系统 InstallComplete，未独立从设备读回主程序。私有构建目录 `/tmp/nastart-3c-device.xARpkd/signed-ios-final`。
- 15:28:38 覆装完成并无参数启动。覆装前、覆装后、普通启动后及最终收尾 44 个键一致，值只变动 `diagnostics.entries.v1`。临时选直通后恢复原 `transcodeMP3` 偏好，未动保存连接、凭据、NAS 文件、歌单及信任策略。mini 停止并关闭，仅释放本轮采集，最后无参数启动成功。

## 真实 Audio Station：《夜曲》
| 模式 | HTTP / 解码 | 实屏进度 | settle 拖条 / 歌词 |
|---|---|---|---|
| 320k | 206 audio/mpeg；MP3、44.1 kHz、双声道、320 kbps | 00:25 → 02:18 → 02:38，松手继续；歌词后 03:08 → 03:13，保持播放 | 10 / 37 ms |
| 直通 | 206 audio/x-flac；FLAC、44.1 kHz、双声道；解码码率未报告 | 00:19 → 02:16 → 02:37，松手后 02:38；暂停态歌词 02:43 → 02:32 并保持暂停 | 6 / 0 ms |
- 实屏是按住拖动过程及落地取样，样本内未见旧时钟回弹，不代表逐帧或真实声学延迟。定位指标为 `vlcClockSettleOnly`（0 是同次计时落地），未采实际扬声器。没有捕获到可操作的缓冲中暂停窗口。转码截图为占位图，直通截图有封面，不能据此断定根因。
- 两流 `routePrivate=no`；Wi-Fi 记录 `route-kept / already-external`（不是切网）。未切 4G。Wi-Fi 同窗另有保存主机的证书指纹不匹配拒绝日志，而音频探针各自成功 206；暂未关联到具体请求，不能作为私网→4G 证书分支通过或推断绕过。
- Apple TV 4K 第三代 / AppleTV14,1 与 iPhone 18 Pro Max / iPhone19,7 都在只读现装 App 查询报 CoreDevice 4016，均未更新，当前系统仍无法实时查询。Navidrome 服务卡显示警告，详情只提供通用串流入口，未核实有可用原生授权，不测试服务端喜欢和歌单写入。授权样本目录仍只有两份 60 秒 FLAC；长无损及真实冷门样本未测。
