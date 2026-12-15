# Plus 第一批真机签装和验收

- [开发交接](GEMINI-2026-12-14-PLUS-BATCH1-STACKED-FREE-AND-EXPIRY.md)。完整工作树 HEAD `9f6f095ceeb536ad1a2071d2000c45e148f57093`，签名前校验 tracked diff 和未跟踪清单与构建输入一致。双端 arm64 Debug 重建、严格验签。
- iOS ZIP `c25b0ee38859fccf6d2e0f73fa29786fe581cd7f432d841d61c29524a4a1762e`，主程序 `3e78f506c2689859cbe5de21b68c42edc6b7488708dc157b7425d3b9bc095d23`。tvOS ZIP `e7bedb7ae1d5c0ace24cad16cfa40eeeb0dc899df639f6a15f6d6d811dade262`，主程序 `1f19c8dfb9ffbdf87c05061b8f1c7f2e9f47d2834a78fcdad054d4178c0c1724`、Debug dylib `5e4396b513331e89532cf3e0f193bb45109205056bc7b22b292d6fed687d3ff8`。
- iPhone 13 (16.3.1)、iPad A16 (27.2.1)、Apple TV 4K 第三代 (27.2) 保数据覆装并无参数启动。iPad 39 键、TV 22 键偏好文件覆装与启动后字节一致；iPhone 13 48 键仅 diagnostics.entries.v1 改变，不能记作全 plist 字节一致。iPhone 18 不可达，未动。签名到期（北京）：iOS 12-15 18:57:45，TV 12-20 10:03:04。
- iPhone 13：关闭 Debug Plus，清流和栈列都实际应用，栈列启动台及真实服务入口可见。流光有 Plus 标签，点按进入主题预览，给出调试 Plus 引导，不是立即切换或直接弹购买。恢复原栈列和 Debug Plus。
- iPad：免费权益页只列流光高级外观、自动 iCloud 云同步；同步开关 enabled=false、value=0。流光启用后关闭 Debug Plus，界面回退清流；退出重进外观后仍保存 glassDeck，且 Debug Plus=false。免费栈列实际应用。最终恢复原栈列、Debug Plus 开启、同步关闭。
- 电视（Device Hub 软件遥控，非实体）：免费栈列实际应用，流光打开「需要 Nastart Plus」。启用调试权益并选中流光后关闭，实际回退清流，保存 glassDeck 未改；重开权益自动恢复流光。最终偏好回到原清流、Debug Plus 开启。
- 未验证免费态文件／影音详情到首帧、实际订阅到期、跨端同步；未改 NAS、账号、连接、证书、CarPlay 或商品。现有实体遥控窗口仍独立开放。
