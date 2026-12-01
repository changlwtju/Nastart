# File Station 文件夹名含 `+` 时无法读取（2026-11-28，Muse 复现并定位根因）

## 现象（用户报告，Muse 在 iPhone 13 真机复现）

- 入口：设备 → 文件（File Station）。
- 报错：`无法读取此文件夹，请检查 DSM 会话与 File Station 权限后重试。`，带「重试」按钮。
- 报错路径（13 真机实测，两台子文件夹都报）：
  - `/video/downloads/interesting/杏吧探花高颜值女神系列,极品模特清纯女大饥渴少妇淫语连篇，各种御姐少女嫩妹出镜合集/杏吧探花…合集第一弹【50G_68V+146P】`
  - `/video/downloads/interesting/…合集/杏吧探花…合集第二弹【43.5G_55V+125P】`
- 同一路径在 DSM 网页 File Station 里能正常打开，文件确实存在；DSM 会话本身正常
  （同一次会话里其它文件夹都能打开）。
- 对照：10 个顶层共享文件夹（video/rescue/photo/music/hyperbackup/homes/home/drive/
  docker/Backup）与 video/downloads/interesting 及其父文件夹全部能正常打开。
  **只有名字里带 `+` 的两个文件夹打不开。**

## 根因（已实证，不是 DSM 会话/权限问题）

1. 设备 → 文件走 `DSMClient.listFolder`（`AppStateStores.swift:292`），经
   `DSMClient.call()`（`DSMClient.swift:1180` 起）用 `URLComponents.queryItems`
   拼 `SYNO.FileStation.List` 的 GET 请求，`folder_path` 是用户控制的路径。
2. `URLComponents` 不会对 query 值里的 `+` 做百分号编码。Muse 在 Mac 上用 Swift
   实测（`swift /tmp/urltest.swift`）：
   - 输入 `folder_path = /video/downloads/interesting/ABC【50G_68V+146P】`
   - 产出 `…&folder_path=/video/downloads/interesting/ABC%E3%80%9050G_68V+146P%E3%80%91&…`
   - `【】`被正确编码（`%E3%80%90`/`%E3%80%91`），但 `+` 原样留在 query 里。
3. DSM 侧按 `application/x-www-form-urlencoded` 解析 query 时，字面 `+` 被解成空格，
   于是 DSM 收到的路径是 `…【50G_68V 146P】`（`+` 变空格），与真实路径不符，
   列表调用失败，App 统一显示「无法读取此文件夹…」。
4. **同项目已有正确先例**：媒体库那路 FileStation 客户端
   （`ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/FileStation.swift:48-49`）
   早就处理了同一问题：
   ```swift
   var form = URLComponents(); form.queryItems = values
   request.httpBody = form.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B").data(using: .utf8)
   ```
   只有 `DSMClient` 这路没做。

## 涉及文件

- `ios/Nastart/Nastart/Core/Stores/DSMClient.swift`
  - `call()`（约 1180 行）：`components.queryItems = queryItems` 后取 `components.url`
    直接发 GET。**主修点**：取 `components.percentEncodedQuery`，把 `+` 换成 `%2B`
    再写回（与 FileStation.swift:49 同一做法），覆盖所有经此路的 DSM 调用
    （File Station list/download 等，不只 list）。
  - `postFormCall()`（约 1270 行）：`formComponents.percentEncodedQuery` 直接作
    POST body，未做 `+` → `%2B`。同类隐患（表单值里若含 `+`，如密码），顺手同修。
  - `authenticationEndpointInfo()`（约 583 行）只有固定 API 名，无用户控制值，不用改。
- `ios/Nastart/Nastart/Core/Stores/AppStateStores.swift:10`（`DSMURLBuilder`）只拼
  base path，不用改。
- `ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/FileStation.swift:48-49`
  已正确，无需改动（作为参照）。
- 现有 `FileStationTests.swift` 里没有覆盖 `+` 编码的用例，需补。

## 修复要求

1. `DSMClient.call()` 与 `postFormCall()` 的 query/form 编码里，`+` 一律编成 `%2B`
   （沿用 FileStation.swift:49 的做法，不要另起一套编码）。
2. 不要只修 `folder_path` 一个参数：修在统一的编码点上，让所有经 `call()` /
   `postFormCall()` 的 DSM 请求都受益。
3. 补单元测试：构造含 `+` 的文件夹路径（如 `…【50G_68V+146P】`），断言最终请求的
   query 里是 `%2B` 而不是字面 `+`；另补一个不含 `+` 的对照用例。
4. 报错文案顺手区分一下（可选，不挡验收）：路径不存在/编码类失败不要再提示
   「检查 DSM 会话与 File Station 权限」，避免误导；若改动大可另立一件。

## 验收标准（Muse 做）

1. iPhone 13 真机：上述两个文件夹（第一弹、第二弹）能正常打开并列出里面的文件，
   不再报「无法读取此文件夹」。
2. 回归：10 个顶层共享文件夹与 video/downloads/interesting 仍能正常打开。
3. iPhone 18 同路径抽查一个文件夹能打开。
4. 单元测试：新增的 `+` 编码用例与既有 FileStation 相关测试全过。

## 可直接转发的 Codex 指令

```
修复 Nastart 设备→文件里文件夹名含 `+` 时无法读取的问题。根因：DSMClient.call()
（ios/Nastart/Nastart/Core/Stores/DSMClient.swift 约 1180 行）用 URLComponents.queryItems
拼 SYNO.FileStation.List 的 GET 请求，`+` 不会被百分号编码，DSM 按表单编码把 `+`
解成空格，路径对不上就失败。复现路径：/video/downloads/interesting/…/…第一弹【50G_68V+146P】
与第二弹【43.5G_55V+125P】，iPhone 13 真机已复现，报错「无法读取此文件夹，请检查
DSM 会话与 File Station 权限后重试。」。

修复：沿用 ios/Nastart/Packages/NetworkMedia/Sources/NetworkMedia/FileStation.swift:49
已有做法，在 DSMClient.call() 里取 percentEncodedQuery 后把 `+` 换成 `%2B` 再发请求；
postFormCall()（约 1270 行）同类隐患顺手同修；不要只修 folder_path 一个参数，修在
统一编码点上。补单元测试：含 `+` 的路径断言 query 里是 `%2B` 而非字面 `+`，另补
不含 `+` 的对照用例。实现方必须自己编过、跑过相关测试再交回。交回时附改动文件清单、
测试结果与失败原文。
```
