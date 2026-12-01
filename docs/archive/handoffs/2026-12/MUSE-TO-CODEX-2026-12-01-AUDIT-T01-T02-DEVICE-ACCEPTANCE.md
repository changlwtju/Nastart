# Muse 真机验收 · T01 DSM 与 T02 TMDB

2026-12-01 · iPhone 13、iPad A16 · Nastart `3176c582`

## 安装包身份

- Xcode 26.6，Debug iPhoneOS，构建于 2026-12-01 08:06:05 +08:00。个人开发描述文件覆盖本轮两台设备，到期为 2026-12-02 10:15:16 +08:00。
- 包路径为 `/Users/lagransun/Library/Logs/Nastart-T02-20261201-l7vfd8ed/DerivedData/Build/Products/Debug-iphoneos/Nastart.app`。
- `Nastart` SHA-256 为 `3176c5821b7c7ded34aee70edcb366deee6c49fc0e0c2eef28ec4cacf495a78c`，`Nastart.debug.dylib` 为 `a936234ca108c8340ed55f43b66ff72342a69e1c182f0ff61c07bc5fa7363e80`。Codex 在 Mac 复核两份哈希及 `codesign --verify --deep --strict`。 [源码基线、描述文件与构建记录](CODEX-2026-12-01-AUDIT-T02-INTEGRATION-SIGNED-DEBUG.md)

## Muse 回传

| 项目 | iPhone 13 | iPad A16 |
|---|---|---|
| 保留数据覆盖及普通启动 | `ios-deploy --no-wifi --nostart`，100% `InstallComplete`。普通启动 PID `28888`，启动台 DSM、Agent 在线，硬盘 5%。 | `devicectl` 完成覆盖，重新查询设备并由进程路径核到新包，PID `6319`。普通启动后 DSM 在线，硬盘 5%。 |
| T01 关闭「记住密码」后点取消 | 重开回填，两个记住开关恢复开启。 | 重开回填，开关恢复开启。 |
| T01 关闭「记住填写内容」后下滑 | 慢速下滑关闭，重开后主机、账号、密码回填，两个开关恢复开启。 | 900 ms 慢速下滑关闭，重开回填。 |
| T01 连接失败及重开 | 一次受控错密码失败，取消再开后原密码回填，DSM 在线。 | 本轮 WDA 无法输入错密码。一次实际连接触发 DSM 2FA 失败，随后原配置完整回填，DSM 在线。 |
| T02 重开读取已有凭据 | 关闭再开设置页仍显示「已保存在本机钥匙串」。 | 关闭再开设置页仍显示已保存。 |
| T01 成功提交关闭记忆、T02 首次保存／替换／删除 | 本机有真实凭据，这些真机操作跳过。 | 本机有真实凭据，这些真机操作跳过。 |

iPad WDA 的 `clear` 和 `value` 响应成功但字段值未变化，键盘未弹出，`/keys` 返回 404，W3C 键操作未生效。iPhone 13 同轮输入可用。两台最终回到启动台，原连接在线，两项记忆保持开启。Muse 未读取、修改或删除真实凭据。

原始截图留在 `/Users/lagransun/Library/Application Support/Nastart/DebugEvidence/2026-12-01-audit/`。iPhone 13 关键截图为 `shot13_t_15_reopen_a`、`shot13_t_20_reopen_b`、`shot13_t_26_reopen_c`、`shot13_t_33_tmdb_reopen`、`shot13_t_36_final`。iPad 对应 `shot_ipad_t_10_a_reopen`、`shot_ipad_t_13_b_reopen`、`shot_ipad_t_20_c_after_fail_dialog`、`shot_ipad_t_22_c_reopen`、`shot_ipad_t_30_tmdb_reopen`、`shot_ipad_t_31_final_launchpad`。文件名已核对，场景与设备状态采用 Muse 回传。

## Codex 隔离补验

2026-12-01 09:48 +08:00，Xcode 26.6 Debug，临时 iPhone 17e／iOS 26.5，`NastartTests` 宿主 6/6 通过，0 跳过。`DSMRememberedLoginTests` 5/5，`HostedTMDBCredentialVaultTests` 1/1。对照签名构建的 627 项输入，只有 `NonPlaybackPolicyTests.swift` 因新增 T01 回归测试有差异。测试结束后已删除临时模拟器。

- T01 用合成 DSM 条目走认证成功后的生产提交方法。仅关「记住密码」时保留主机和账号的记忆选项，全关时三项关闭。两种情况下真实 Keychain 先删除测试条目，然后才调用偏好保存回调。测试核对回调收到的选择及删除顺序。SwiftUI 表单的成功提交、实际偏好回写和冷启页面未在本轮模拟器走查。 [测试源码](../../../../ios/Nastart/NastartTests/NonPlaybackPolicyTests.swift#L211)
- T02 用独立随机 service 和合成 key 走真实 Keychain 的首次保存、替换、读取和删除。写入失败保留旧值沿用已通过的故障注入证据。 [测试源码](../../../../ios/Nastart/NastartTests/NonPlaybackPolicyTests.swift#L10) · [合入验证](CODEX-2026-12-01-AUDIT-T02-INTEGRATION-SIGNED-DEBUG.md)

本轮隔离测试原件位于 `/Users/lagransun/Library/Logs/Nastart-T01-T02-Acceptance-20261201-tFLKCUX0/Hosted.xcresult`，同目录留存构建日志与模拟器清理记录。

## 播放相关接续

- B-01 本轮 iPhone 13 没有正在播放的音频，未实点睡眠定时。片尾「从头播放」未回传新包结果，继续归 T11。
- 旧包 `0761620a` 的 B-02／B-03 追加验证因 20 分钟无活动结束，未收到新增结论，截图到 `shot13_b_55`。已归档的部分验收继续有效。 [旧包验收](MUSE-TO-CODEX-2026-12-01-B02-B03-IPHONE13-ACCEPTANCE.md)
