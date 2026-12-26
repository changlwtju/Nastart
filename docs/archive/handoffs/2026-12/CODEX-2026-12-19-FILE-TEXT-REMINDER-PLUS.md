# 文件编辑、新建提醒与 Plus

## 文件

「设备 → 文件」的共享目录更多菜单可批量选取和上传不同格式的文件。每个文件先检查当前 NAS 账户对目标名称的写权限，再单独提交。已有同名文件会保留。部分完成时按文件列出结果，取消、会话改变或无法判断写入结果时保留已完成项。当前界面刷新目录后可复查。

可创建 TXT、Markdown 和 CSV，也可从长按菜单打开同类文件的文本编辑器。编辑器处理最多 1 MiB 的 UTF‑8 文本，并保留原 UTF‑8 BOM。当前会话通过 File Station `CheckPermission.write` 检查完整目标，修改既有文件时打开前和保存前分别核对。只读或权限不足时不给编辑器数据与保存动作，既有预览入口仍可用。保存前重读 NAS 文件并对照打开时的原始字节，发现变化时阻止提交并保留草稿。File Station 的上传接口没有原子条件覆盖参数，重读和提交之间仍有竞态窗口。上传或保存后未获明确响应时要求核对目录。 [Synology File Station API 指南](https://global.download.synology.com/download/Document/Software/DeveloperGuide/Package/FileStation/All/enu/Synology_File_Station_API_Guide.pdf) · [前批上传](CODEX-2026-12-19-DSM-FILE-UPLOAD.md)

## 页面

「事项 → 新建提醒」将类型、标题与目标放入基础信息，日期与提前天数放入安排区。iPad 表单内容宽度最多 560 pt，手机按实际可用宽度滚动。保留原生 Back 与现有日历控件，右上角保留一个保存动作。必填项和到期时间校验继续沿用原规则。

「我的 → Nastart Plus」在最多 640 pt 的内容列展示当前状态、流光主题和 iCloud 自动同步的权益，以及实际可订阅方案。按产品目录显示 StoreKit 本地化价格和现有月／年计费周期，通过单独的订阅动作提交。保留自动续订条款、恢复购买和管理订阅。参考已有 iPad Claude 测量中的内容列、主次动作和项目创建流程。商品、购买与恢复调用、权益门控沿用当前逻辑。 [设计参照](../../../design/IPAD-CLAUDE-VISUAL-DETAILS-AND-NASTART-SPEC.md)

## 验证

iOS Debug `build-for-testing` 和 tvOS 模拟器 Debug 构建通过。File Station 定向单测 11 项、提醒日历与时间守卫 2 项均通过。iPhone 13 默认字号和 iPad A16（提醒及 Plus 使用 AXL）各通过 4 项界面测试，覆盖目录内系统多选、文本草稿、提醒校验与返回、Plus 权益与自动续订条款。首轮 Plus 父级无障碍标识影响了控件定位，移除后复验通过。初始提醒用例改为测试已预填字段的实际校验。

新建提醒的保存、类型选择和日期图标采用 Nastart 已有深强调色，变更后重编译并复跑两端提醒 UI，各 1 项通过。最终界面截图在下述证据的 `screens/iphone/` 和 `screens/ipad/`。

模拟器 App Store 目录没有返回产品。UI 覆盖了加载／暂不可用、重试、恢复入口与自动续订说明。当前价格读取逻辑沿用 `Product.displayPrice`，目录返回产品后的实机标价、交易及 NAS 真实写入待验证。原始截图与 `.xcresult` 在 `~/Library/Application Support/Nastart/DebugEvidence/2026-12-19-file-text-reminder-plus/`。
