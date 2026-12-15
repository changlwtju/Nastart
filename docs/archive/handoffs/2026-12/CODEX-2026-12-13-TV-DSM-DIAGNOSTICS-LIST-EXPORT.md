# Apple TV DSM 同批状态与脱敏诊断导出

接续 [Muse 现场排查](MUSE-2026-12-13-TV-DSM-TIMEOUT-TRIAGE.md) 与 [前一批状态分流](CODEX-2026-12-13-FILE-STATION-PLAYBACK-AND-TV-DSM-STATUS.md)。以 Nastart 当前完整工作树继续，保留其他改动。

## 实际现场

- `F05-7972` 的 `system_info` 超时，总耗时 10002 ms。连接与首字节均未观测，同批 `directory_shares` 结果没有留存。
- 用户重启电视后，原配对恢复。随后全刷 `F04-BC40` 的系统信息成功，连接 18 ms、首字节 221 ms、总耗时 244 ms。两次是独立现场，本批仍未定位超时根因。

## 实现

- [TVDSMClient.swift](../../../../tvos/NastartTV/Sources/TVDSMClient.swift) 分别发布系统信息和共享目录结果。同批一项成功时，另一阶段的超时、鉴权或连接错误会作为部分故障显示，明确的会话过期优先提示重新连接。两项都失败时区分鉴权拒绝、连接错误、双超时与普通失败。只有当前全刷同批的两项核心诊断参与状态，保留的旧值、局部重试和迟到结果不会重写当前可达性。本地会话仅记录凭据已载入。
- [TVNASViews.swift](../../../../tvos/NastartTV/Sources/TVNASViews.swift) 将「加载诊断」展开为可逐行聚焦的纵向七阶段列表，保留阶段归属批次、尝试次数、连接／首字节／总耗时、脱敏错误码与有缓存时的旧值出处。未测时显示「未观测」。
- 「导出脱敏诊断」把当前列表原子写入应用容器的 `Library/Caches/Nastart-DSM-Diagnostics.json`。JSON 只包含指定字段、受限批次 ID 和错误码，省略未知耗时、自由文本、端点、账号、SID、原始请求及文件路径。导出只写本机，后续显式导出覆盖前一份文件。tvOS 可清理缓存，因此应在同一现场取回文件。 [Apple tvOS 文件存储说明](https://developer.apple.com/videos/play/wwdc2023/10256/)

## 构建

北京时间 18:40:21，基于 `9f6f095ceeb5` 加当前完整工作树的通用 tvOS Debug 无签名编译通过，最低 tvOS 16.0，嵌入库检查通过。产物、离线日志和模拟器导出位于 `~/Library/Logs/nastart-tv-dsm-diagnostics.DaM0X4/`。本轮未在真机签装。

- 空白 tvOS 27.2 模拟器 `TVDSMClientTests` 25 项通过，含实际夹具全刷的系统信息超时／已认证目录成功、过期和拒绝鉴权、连接失败、可选项和旧批次迟到，以及脱敏文件实写校验。
- 遥控界面回归 1 项通过，方向键逐行往返全部七阶段，按确认生成 JSON，随后收起列表。已从模拟器容器独立读回，核对七阶段齐全、错误码脱敏、连接与首字节缺值保留。夹具截图与导出分别见私有证据目录的 `screens-layout/` 和 `simulator-layout-export.json`。首轮界面测试发现容器辅助功能标识覆盖子控件，已移除覆盖，复验通过。

| 产物 | SHA-256 |
| --- | --- |
| `TV-unsigned/NastartTV.app/NastartTV` | `16d2fcb25ca8107abf18ca44d4b2985c4ac075615fba0ee5999bc7fe8eb6e916` |
| `TV-unsigned/NastartTV.app/NastartTV.debug.dylib` | `f7d15c69e1ff4587b2175aa120b0e8049318a17e22ad59e9b94c7c3a580192e9` |

## Muse 真机接续

从当前完整工作树签 tvOS Debug。沿用已恢复的既有配对，先核电视型号、系统、现装身份、包哈希与描述文件覆盖，然后按需保数据覆盖和普通启动。电视 Release CloudKit 门槛沿用。

1. 用实体遥控打开 NAS 启动台的「加载诊断」，逐行到共享目录和服务发现，再向上回到「导出脱敏诊断」。核连接、首字节、总耗时及旧值归属均可读。
2. 选择导出，从已配对 Mac 读取这一个文件。取回后核七个阶段、F／R／D 批次、缺失值和脱敏字段。有独立授权夹具时可对照单项超时及鉴权拒绝，线上只登记自然发生的分支。
3. 若同批系统信息超时且目录读取成功，核顶部「NAS 可达，系统信息读取超时」及文件入口可用。若复现异常，回传导出 JSON、设备系统、签名包哈希及对应阶段。保留原地址、配对、证书和 NAS 设置。

```sh
xcrun devicectl device copy from --device "$tv_device" \
  --domain-type appDataContainer --domain-identifier com.changliwen.nastart.tv \
  --source Library/Caches/Nastart-DSM-Diagnostics.json \
  --destination "$private_dir/Nastart-DSM-Diagnostics.json"
```
