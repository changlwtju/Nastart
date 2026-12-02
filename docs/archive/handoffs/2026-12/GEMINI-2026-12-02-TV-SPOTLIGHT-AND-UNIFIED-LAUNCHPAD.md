# 2026-12-02 Apple TV Spotlight 轮播按钮重塑与启动台首页一体化收口

- **完成日期**：2026-12-02
- **真机包身份**：`NastartTV.app/NastartTV`（Debug，SHA-256 `f719c15ee12c9c54ac6f2265d0966d0149bef5e15a12373f16626dcb7dfc0ae9`，构建时间 `2026-12-02 22:58:46 +0800`）

---

## 1. 两项 Apple TV 体验痛点改进

1. **Jellyfin 媒体库首页 Spotlight 精选轮播卡重塑（[TVViews.swift](../../../../tvos/NastartTV/Sources/TVViews.swift) `TVJellyfinSpotlightCarousel`）**：
   - 移除 16:9 电影剧照右侧的孤立 `190×285` 小竖海报，优化双层暗角渐变可读性并限定摘要宽幅（`920pt`），让横幅剧照充分铺展。
   - 取消违和的 `NastartMediaActionButtonStyle` + 冗长文案「继续或查看详情」与重复读数按钮「下一部（X/5）」；新增与全端 `56pt` 胶囊语言统一的 `TVSpotlightPrimaryButtonStyle`（`「继续观看」` / `「立即查看」`，焦点反白黑字高对比）与 `56×56` 毛玻璃圆角切换钮 `TVSpotlightCircleButtonStyle`（`chevron.forward`，保留 `.accessibilityLabel` 与 `tv.media.spotlight.open` / `tv.media.spotlight.next`）。
2. **Apple TV 启动台首页一体化去碎片重构（[TVNASViews.swift](../../../../tvos/NastartTV/Sources/TVNASViews.swift) `TVNASOverview`）**：
   - 将原本拆成独立大卡的 `summary`、`刷新`、`CPU / 内存 / 硬盘` 3 个大卡片与 `管理显示` 收拢进 **单一顶部设备控制台板**：`CPU / 内存 / 硬盘` 改为不可聚焦的一体化内联细条遥测指示，消除无效焦点阻挡、释放首屏黄金空间。
   - 废除原先 1 张孤立的 `shortcuts` 行叠加 3~4 个各自带折叠开关按钮的 `TVServiceGroup` 分区盒子，改为 **连续 3 列一体化的「快捷入口与服务」主宫格**：第 1 格为高亮「存储与媒体」（`tv.open.networkLibrary`），随后紧接所有已展示服务瓷砖（按媒体/工具/下载/系统优先级排布），彻底免去遥控器上下穿梭于多个折叠分组标题之间的繁琐操作；原有 `tv.service.item.<id>` 全部保留；次要隐藏服务收拢到底部紧凑折叠条，不与首屏抢焦点。

---

## 2. 验证与 Apple TV 真机保数据覆装

- **`Apple TV 4K (3rd gen)` `tvOS 27.2` 临时模拟器**：`NastartTVTests` **84/84 通过** + 4 项离线焦点/Hero/任务 `NastartTVUITests` **4/4 通过 / 0 失败**（`** TEST SUCCEEDED **`）。
- **`Appletv` 真机**（`00008110-000235903E99801E`，`devicectl`）：`check_tvos_embedded_libraries.py` 与 `codesign --verify --deep --strict` 通过；保数据覆装后 `PRE_KEYS: 20 -> POST_KEYS: 20`（`diff_keys: []`）并正常拉起。
