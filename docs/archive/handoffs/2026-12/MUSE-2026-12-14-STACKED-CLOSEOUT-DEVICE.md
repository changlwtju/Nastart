# 栈列收口签装与真机抽查回执

2026-12-14，北京时间。依据 [Codex 离线收口](CODEX-2026-12-14-STACKED-OFFLINE-CLOSEOUT.md)。按当前完整工作树重建 arm64 Debug（无签名编译后复用既有有效开发描述文件签名）。对照交接的 26 项源码哈希通过；构建前后 tracked diff 与未跟踪内容清单一致。未改产品代码、NAS、证书、配对、Plus 门控或商品。iPhone 18 未动。

- HEAD：`9f6f095ceeb536ad1a2071d2000c45e148f57093`；tracked diff SHA-256：`552407020d58e0aa5a0c32404594ca4aa106524fcbd65980dd13dc508475f1eb`；未跟踪清单 SHA-256：`9c1f92a6bfa9deef30bd80e5a92e8b15056eb4707e2d2e1aee14bd34a4377f5b`。
- 两端校验 ZIP 与其中主程序一致；电视 Debug dylib 和内嵌运行库另验。旧包依据现场安装路径与旧回执比对，不是设备现场重新导出二进制。

## iOS / iPadOS 哈希

旧签名包：

```text
c25b0ee38859fccf6d2e0f73fa29786fe581cd7f432d841d61c29524a4a1762e  Nastart-signed.zip
3e78f506c2689859cbe5de21b68c42edc6b7488708dc157b7425d3b9bc095d23  Nastart.app/Nastart
```

新签名包：

```text
a27e21efaceffb9b8b3616b75b621666ddeebdb0e0be20a4630c5596afabee09  Nastart-signed.zip
f3429003564bb8dbce291b184ff9c7ba63f9be492f3941bc24acd5b5c666b75b  Nastart.app/Nastart
```

## tvOS 哈希

旧签名包：

```text
e7bedb7ae1d5c0ace24cad16cfa40eeeb0dc899df639f6a15f6d6d811dade262  NastartTV-signed.zip
1f19c8dfb9ffbdf87c05061b8f1c7f2e9f47d2834a78fcdad054d4178c0c1724  NastartTV.app/NastartTV
5e4396b513331e89532cf3e0f193bb45109205056bc7b22b292d6fed687d3ff8  NastartTV.app/NastartTV.debug.dylib
```

新签名包：

```text
f77f655cc5c965fb6c36364775abf31be011adc9ae8ec2d6d52b69d7a3a2d486  NastartTV-signed.zip
3e4954d039902a4dbe59636e3d2bca709c2dba3cf1685e697d1d2f98c52aefbc  NastartTV.app/NastartTV
6253bddc57b9585f1b9b2b37ed5d366f276849f5f6acb116276a164e6b07be2b  NastartTV.app/NastartTV.debug.dylib
```

## 设备与装机

| 设备 | 系统 | UDID 尾号 | 覆盖完成 → 无参数启动 | 覆盖前后偏好 |
| --- | --- | --- | --- | --- |
| iPhone 13 | iOS 16.3.1 | E0401E | 18:54:00 → 18:54:02 | 48 键，仅诊断日志键变化 |
| iPad A16 | iPadOS 27.2.1 | 920032 | 18:53:47 → 18:53:48 | 39 键，装完与启动后均字节一致 |
| Apple TV 4K 第 3 代 | tvOS 27.2 | 99801E | 18:54:22 → 18:54:24 | 22 键，装完与启动后均字节一致 |

iOS 开发描述文件有效至 12-15 18:57:45，TV 至 12-20 10:03:04；均为北京时间。全量设备 ID 与安装路径留本机照录。

## 真机结果与待验

- iPhone 13、iPad：三主题预览均见同组示例及「港湾灯火」；iPhone 清流和 iPad 流光预览分别选第 2 季、返回原剧集、重进保持选季。免费流光显示预览＋Plus 引导，无自动应用。iPad 栈列横屏为双栏；标准字号竖屏 820 pt 仍可并排，辅助字号 10 竖屏同页收为单列（19:00:13），不是旋转本身必收。iPad 宽窗关／开 Debug Plus，右侧外观留存。
- iPad 820 pt 竖屏、辅助字号 10、栈列：《指环王1：护戒使者》真实 Jellyfin，暂停后抽查画质末行 480p/4 Mbps（自动仍为选中）、末章 Official Fan Club Credits，字幕微调末端「延后 0.5s」（只查可达，未改参数），关闭并重开字幕仍显示样式页签。影片没有剧集标记上下文，片头／片尾编辑未验。19:02:47，「更多播放控制」滚至底部的截图见定时选项文字截断和顶部 AirPlay、静音、锁定图标视觉挤叠；面板关闭键可用。设备本轮未验 HDMI 或大字号硬件焦点。
- iPad 同条件，Audio Station《半岛铁盒》起播后暂停；音频选项滚至 60 分钟末行；「播完当前后停止」关面板再开仍选中，确认歌词 Tab 保留，定时复原为关闭。播放结束，无改曲库或标记。
- Apple TV（仅 Device Hub 软件遥控）：清流深色、免费栈列均核顶栏切入「设备」首个 Down 落文件、七格分工不变。栈列连接管理分别打开 Emby／Plex 授权页后 Back 回原项，无登录或保存。此电视所见两者均只有授权入口，因此无真实详情两级 Back 证据。实体 Siri Remote 用户选择稍后验；字幕／更多按键回焦与实源两级 Back 保留开放。
- 收尾恢复 iPhone/iPad 原栈列和原 Debug Plus；iPad 复原字号 3 与横屏，暂停测试播放、关闭睡眠定时。iPhone 复核仅诊断日志变化；iPad 真机试播后只有诊断、书签、最近播放和系统 StoreKit 检查时间键变化；TV 原清流、Debug Plus 与全部偏好均复核一致。
- 其他第 2/4、3/5 批页面、iPhone 最大字号真实媒体附属页、片头片尾编辑、正式 Sandbox／CloudKit、AirPlay 实声独立留待。
