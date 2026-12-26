# 2026-12-19 四终端最新签名包保数据覆装回执

## 1. 源码与构建核对
- **Git HEAD**: `840cbbfa`（保留当前工作树全部未提交改动；未执行 `reset` / `clean` / `revert`）
- **最新源码修改时间**: iOS `2026-12-19 17:22:15`（`TasksView.swift`），tvOS `2026-12-19 11:57:11`
- **构建配置与时间**:
  - **iOS (`Nastart.app`)**: `Debug` (`generic/platform=iOS`), 构建时间 `2026-12-19T17:33:07+0800` → `17:34:58+0800`（晚于最新源码）
  - **tvOS (`NastartTV.app`)**: `Debug` (`generic/platform=tvOS`), 构建时间 `2026-12-19T17:33:07+0800` → `17:34:31+0800`（晚于最新源码）
- **签名与描述文件**:
  - **iOS (`com.changliwen.nastart`, `0.1.0 / 1`)**: `codesign --verify --deep --strict` 通过；Team `5436TB5498`；内嵌描述文件 `fb879e09-6249-4a51-b1e7-81b43aa8828f`（有效期至 `2026-12-26 01:58:09 UTC`），覆盖 `iPhone 13`、`iPhone 18 Pro Max`、`iPad (A16)`。
  - **tvOS (`com.changliwen.nastart.tv`, `0.1.0 / 1`)**: `codesign --verify --deep --strict` 通过；Team `5436TB5498`；内嵌描述文件 `04cb49af-1bab-41be-836e-31bd319a9144`（有效期至 `2026-12-26 01:58:06 UTC`），覆盖 `Apple TV 4K`。
- **产物 SHA-256**:
  - `Nastart.app/Nastart`: `0df0120df6177a208d2e34030d2a1fb63b84b7eb494ee15a9e97fad363a37362`（ZIP `80ff0566ee1bc7ecbaab20c0cf2faf8ad74d162ed415a6303e393bcff52945cc`）
  - `NastartTV.app/NastartTV`: `10f3da909dde6e6b325fe7a81279e9b37d19149e6ccffd8622ad755b1e50ef13`（ZIP `6a6e4f8034d214659c021bc7cf3fc02a47e7d3feadb9fe60efab5f07fe8345c4`）
- **私有证据目录**: `~/Library/Application Support/Nastart/DebugEvidence/2026-12-19-four-device-update/`（原始设备详情、安装日志、`pre`/`post` 偏好 plist 与首屏截图仅存于本机私有目录）。

## 2. 四台真机核对、保数据覆装与正常启动结果

| 设备 | 型号 / 系统 / UDID 尾号 | 传输与安装方式 | 装前进程处理 | 装后 Bundle 容器与实跑 PID | 无参数启动与实屏核对 | `pre` → `post` 偏好核对 |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **iPhone 13** | `iPhone14,5` / iOS `16.3.1 (20D67)` / `...401E` | USB (`ios-deploy --no-wifi --nostart`) | 已核对并仅停止旧 `Nastart` (`pid 58524`)；保留 `DSCloudStorage` (`pid 57211`) | `/.../AD2A93FE-.../Nastart.app/Nastart` / `pid 59092` | `dvt launch` 成功；WDA `activeAppInfo` 确认前台 `com.changliwen.nastart` (`args=[]`, `env={}`)；实屏 DS918+ 在线 | `48` → `48` 键，`0` 缺失、`0` 新增；仅 `diagnostics.entries.v1` 运行时更新，`15` 项 DSM/主题/同步键 `0` 差异 |
| **iPhone 18 Pro Max** | `iPhone19,7` / iOS `27.3 (24C69)` / `...000A` | Wi-Fi (`devicectl device install app`) | 已核对并停止旧 `Nastart` (`pid 19184`) | `/.../40877DA4-.../Nastart.app/Nastart` (`seq 3004`) / `pid 19859` | `devicectl process launch` 成功并持续驻留；未走测试环境变量 | `42` → `42` 键，`0` 缺失、`0` 新增；仅 `SK*LastChecked` 与 `diagnostics.entries.v1` 运行时更新，`15` 项 DSM/主题/同步键 `0` 差异 |
| **iPad (A16)** | `iPad15,7` / iPadOS `27.2.1 (24B156)` / `...0032` | USB (`devicectl device install app`) | 已核对并停止旧 `Nastart` (`pid 7836`)；保留 `DSCloudStorage` (`pid 6848`) | `/.../58038AB7-.../Nastart.app/Nastart` (`seq 1924`) / `pid 8047` | `devicectl process launch` 成功；WDA `activeAppInfo` 确认前台 `com.changliwen.nastart`；实屏 DS918+ 在线 | `41` → `41` 键，`0` 缺失、`0` 新增；仅 `SK*LastChecked` 与 `diagnostics.entries.v1` 运行时更新，`13` 项 DSM/主题/同步键 `0` 差异 |
| **Apple TV 4K (3rd gen)** | `AppleTV14,1` / tvOS `27.2 (24K122)` / `...801E` | Wi-Fi (`devicectl device install app`) | 已核对并停止旧 `NastartTV` (`pid 3133`) | `/.../31F0AA7D-.../NastartTV.app/NastartTV` (`seq 2944`) / `pid 3176` | `devicectl process launch` 成功并持续驻留 | `22` → `22` 键，整文件**逐字节完全一致** (`byte_exact=True`) |

## 3. 未完成与后续真机验收边界
- 本批仅完成当前最新源码 `Debug` 安装包在四台真机上的保数据覆装、无参数正常启动核对与偏好完整性对比；不代表新建 DSM 文件编辑/批量上传、提醒/Plus UI、Apple TV 实体遥控或 iPhone 13/18 Jellyfin 大文件与外地蜂窝播放测试已通过真机功能验收。
- iPhone 13 与 iPad (A16) 上原有 `DSCloudStorage` (`DS One`) 后台会话未被终止，装后因需验证 Nastart 正常启动已切至 Nastart 前台；如需继续使用 DS One 对照播放可直接在设备切换回前台。
- 下一步真机功能验收按原清单在各端继续：File Station 专用临时目录上传/编辑/删除实测、提醒与 Plus 页面实机核对、Apple TV 实体 Siri Remote 与页头交互复验、iPhone 13 Jellyfin 大文件及 iPhone 18 外地蜂窝对照。
