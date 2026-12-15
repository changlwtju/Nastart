# P1 三端启动台、事项、iCloud 与移动端容器样板

工作区 `/Users/lagransun/workspace/Nastart`，`main/9f6f095c` 加现有未提交与未跟踪输入。沿用 [iPad 视觉规范](../../../design/IPAD-CLAUDE-VISUAL-DETAILS-AND-NASTART-SPEC.md) 和 [事项／同步规范](../../../design/TASK-STATUS-DOTS-AND-SYNC-COPY.md)，按 [A01–A18 三端审计](../../../design/CLAUDE-THREE-PLATFORM-P1-AUDIT.md) 登记改动和迁移顺序。[三端验证与步数](../../../testing/results/2026-12/2026-12-15-P1-THREE-PLATFORMS.md)。

- [启动台](../../../../ios/Nastart/Nastart/Features/Launchpad/LaunchpadView.swift) 将 NAS 名称、状态和连接详情同列呈现。资源读数、运行时间和诊断留在连接详情，下载、网络、工具及隐藏发现项收进次级面板。栈列的需关注筛选仍可查看服务异常，证书到期提醒沿用原判断。连接以外的网络、认证及安全策略无本批差异。
- [容器](../../../../ios/Nastart/Nastart/Features/Devices/DeviceStatusViews.swift) 的列表和详情用系统语义字号、同类内边距及同一标签起点。镜像和实际可用的摘要支持文本选取。宽窗固定列表列宽，窄窗沿用子页导航。关闭后用原条目 ID 请求还原 VoiceOver 焦点，若进详情时原条目持有键盘焦点，返回时恢复该目标。滚动位置随原列表保留。
- [事项](../../../../ios/Nastart/Nastart/Features/Tasks/TasksView.swift) 使用既有自动任务 ID 关联监测对象，条目未能确认来源时保留标题。排查说明保留在详情。点色按高优先级、提醒和归档呈现，期限文字和归档时间独立于连通状态。
- [iCloud](../../../../ios/Nastart/Nastart/Features/Mine/MineView.swift) 直接呈现既有同步状态及真实成功时间。开关附近显示凭据范围，完整同步范围在子页。iCloud 的六种状态来自 DEBUG 展示夹具。
- Apple TV 的 [启动台与同步范围](../../../../tvos/NastartTV/Sources/TVNASViews.swift) 使用电视内容行及原有 Back 模型。连接详情收运行时长、资源读数和可展开诊断。首次下移仍落影音。电视同步页按安装能力和待同步数据呈现范围，不借用手机开关。[电视事项](../../../../tvos/NastartTV/Sources/TVTaskViews.swift) 映射已有优先级，旧记录的占位时间只展示历史语义。软件遥控实证三条返回路径。

## 现场接续

当前样板交审，剩余页面待样板定案后迁移。若安排后续原机验收，使用完整工作区的最新源码并记录包身份，与现装包的 P0 回执分别归属。iPhone 和 iPad 补 VoiceOver 对对象／事件／期限或归档的实际朗读及回焦，iPad 另补系统双 App 窄窗和改变宽度后原选择、原详情及偏移，硬件键盘焦点另记。Apple TV 使用实体 Siri Remote 依次验诊断回原卡、事项回原行和 iCloud 两级 Back，并在观看距离记录文字及焦点。若失败，回传窗口尺寸、主题、字号、入口、原项和回程画面，以及包哈希和具体读屏或焦点现象。
