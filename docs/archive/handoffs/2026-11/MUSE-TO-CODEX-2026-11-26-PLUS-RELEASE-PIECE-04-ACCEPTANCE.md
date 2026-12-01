# 验收记录：3 号大目标第 4 件 — Release 构建与正式验证

- 日期：2026-11-26 22:37–22:45
- 结论：**阻塞，未通过**——签名 Release IPA 无法产出（见第 2 节）；脚本与无签名归档已验证（见第 3 节）。
- 交接：`docs/handoffs/MUSE-TO-CODEX-PLUS-RELEASE-PIECE-04-RELEASE-BUILD-2026-11-26.md`
- Codex 交回：`docs/archive/handoffs/2026-11/CODEX-2026-11-26-PLUS-RELEASE-PIECE-04-BUILD.md`；运行说明 `docs/development/IOS-RELEASE-BUILD.md`

## 1. 源码核对

- 补丁 `~/Library/Logs/Nastart-Release-20261126-2ft6yf/nastart-release-build.patch`（4 文件：`IOS-RELEASE-BUILD.md`、`exportOptions.plist`、`scripts/README.md`、`scripts/release_build.sh`）对工作区反向应用校验通过（`git apply --check --reverse` exit 0），工作区即补丁内容。
- 脚本要点与交接一致：`method=development`、team `5436TB5498`、离线依赖、archive + export、导出后核验 bundle ID/版本/build 号/签名，并要求三个 CloudKit entitlement 在签名中保留（缺失即退出）。

## 2. 阻塞：免费团队不支持 iCloud，签名 Release 归档无法产出

- 决定性证据（Xcode 原文，两次独立复现）：
  - `Cannot create a iOS App Development provisioning profile for "com.changliwen.nastart". Personal development teams, including "立文 常", do not support the iCloud capability.`
  - `Provisioning profile "iOS Team Provisioning Profile: com.changliwen.nastart" doesn't include the iCloud capability.`（另有容器与三个 entitlement 的同类报错）
- 复现一：Muse 用 `-allowProvisioningUpdates` 在 GUI Terminal 跑 Release build，Xcode 拒绝为个人团队创建含 iCloud 的开发描述文件，`BUILD FAILED`（exit 65）。证据 `~/Library/Logs/Nastart-Release-Acceptance-20261126/profile-regen.log`。
- 复现二：Muse 按交接跑 `scripts/release_build.sh`（GUI Terminal，离线依赖），archive 步即失败，`SCRIPT_EXIT=1`，`Release archive failed`。证据 `~/Library/Logs/Nastart-Release-Acceptance-20261126/ScriptRun/archive.log` 与 `script-run.log`。
- 结论：覆盖 CloudKit 的开发描述文件在免费团队下**无法取得**，不是操作问题。Release entitlements 要求 iCloud，而个人团队不具备该 capability。**签名 Release IPA 与真机验证须等开通付费开发者计划后做**，与第 1 件 Sandbox 验收、生产 CloudKit 容器、第 5 件并入第二阶段。
- 未做的事：未擅自去掉 CloudKit entitlement 去凑一个能签名的 Release 包——那不是真正的 Release 包，脚本的核验守卫也会拒收。

## 3. 已验证（不依赖签名）

- **无签名 Release 归档（Muse 独立复跑）**：`CODE_SIGNING_ALLOWED=NO`，`ARCHIVE SUCCEEDED`（exit 0）。版本 0.1.0/1；二进制含两个商品 ID（monthly/yearly）；`NastartDebugPlusActive` 字面值出现 0 次（Release 二进制无 Debug 模拟 Plus 参数）。主程序 SHA-256 `e042df06ed0d290fd252295d7056f04a4b686f1f871ce29ef5a59913e43e1857`——与 Codex 的 `7f681fab…` 不同，属不同 DerivedData 目录下重建的正常差异（链接 UUID 与绝对路径嵌入），功能属性一致。
- **脚本核验守卫有效**：Codex 的诊断 IPA（`09223ce5…`）因缺 CloudKit entitlement 被脚本核验拒收，符合设计；Muse 的 `release_build.sh` 实跑同样在 archive 步失败，行为一致。
- **模拟器对照（Codex 完成，Muse 已读证据）**：Release 与 Debug 模拟器在版本/冷启动、DSM 回环登录、Agent 未连接态、同步页、Plus 免费态、商品加载失败态均无差异；差异只在编译方式与 Plus 调试覆盖（Release 下 `-NastartDebugPlusActive` 不生效）。Jellyfin 真机播放入口与已配对 Agent 健康状态待真机验证（随签名 IPA 延后）。

## 4. 延后项（第二阶段开通付费计划后）

- 跑 `scripts/release_build.sh` 出签名 IPA（届时描述文件可覆盖 CloudKit），核验通过后保留数据覆盖安装 iPhone 13。
- 真机复验：冷启动、DSM 恢复、Jellyfin 播放入口、已配对 Agent 健康状态、同步页；记录实际 CloudKit 环境；Plus 检查保持只读。
