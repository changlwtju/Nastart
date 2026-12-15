# 移动端音乐详情内搜索

接续 [音乐库能力补齐计划](../../../project/MASTER-OPTIMIZATION-WORK-PLAN-2026-12-02.md)。Navidrome 和 Subsonic 的专辑、艺术家、歌单子页接入 iOS 原生搜索。专辑和歌单按曲名、演唱者或专辑名查当前列表，艺术家页可按专辑名或年份查找。Audio Station 已有的曲目详情搜索复用同一匹配规则。

查找接受简繁中文及拉丁字母的大小写和重音差异，清空后按原顺序显示，匹配为空时给出当前列表提示。查找只基于当前页已加载的内容。单曲点播、续播确认及后续队列继续使用原集合与用户的队列偏好。Navidrome 的「播放全部」和整组添加沿用原集合，Audio Station 的全部播放沿用其现有按可见列表播放的行为。

## 构建

当前完整工作树基于 `9f6f095c` 并含既有未提交改动。iOS 无签名 Release 通过，最低系统 iOS 16.0。北京时间 13:31:44 核对 `~/Library/Logs/nastart-audio-collection-search.hhtjRS/final-Release-unsigned/Nastart.app`，主程序 SHA-256 `c0024ea733191d04ce33fff839bffae5bae01fb6945705f37beb3ea0641a0771`。

## 定向回归

iPhone 13 模拟器 iOS 26.5 共通过一项文字匹配单测和两项界面用例。Navidrome 的专辑、歌单、艺术家页面均查到匹配项，并验证无匹配及清空。专辑及歌单的筛选后单曲点击回调仍收到完整原列表。Audio Station 用现有隔离曲目夹具确认搜索空态及清空后恢复。临时界面宿主及测试已逐字节还原，单测保留。结果为同一证据目录的 `final-collection.xcresult`。真实服务、真机键盘及音频输出保持待验。

## Muse 真机接续

签名 Debug `5c41b4d6…` 已保数据更新 iPhone 13 和 iPad A16。Audio Station 简繁匹配、iPad 无匹配及清空恢复原顺序通过，沿用本次证据。 [Muse 回执](MUSE-2026-12-13-IOS-MUSIC-COLLECTION-SEARCH-DEVICE.md)

待独立授权 Navidrome／Subsonic 测试库就绪，先核现装身份，仅补专辑、歌单和艺术家页筛选、筛后单曲按原集合续播，并实测下一首到被筛掉的原集合相邻曲。若复现异常，回传包哈希、页面、关键词、预期及实际队列和脱敏实屏。电视 Emby 沿用原预检，正式库、配对、证书、签名和 TV Release CloudKit 边界沿用。
