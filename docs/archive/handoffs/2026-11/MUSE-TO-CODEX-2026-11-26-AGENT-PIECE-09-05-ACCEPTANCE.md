# Agent 第 9-5 件验收记录：官网 GitHub Pages 部署

- 验收人：Muse（独立复跑）
- 验收时间：2026-11-26 10:44–10:47（北京时间）
- 交接：`docs/handoffs/MUSE-TO-CODEX-AGENT-PIECE-09-05-GITHUB-PAGES-DEPLOY-2026-11-26.md`
- 结论：**已验收通过**。GitHub Actions 部署成功，自定义域名与 GitHub 默认地址的五页和 CSS 线上内容均与仓库逐字节一致，HTTP 强制跳转 HTTPS 生效。

## 1. main 已含部署工作流与 CNAME

Codex 推送两笔提交（2026-11-26）：

- `1469dea4` Deploy Nastart website with GitHub Pages
- `2f83dfb2` Update GitHub Pages deployment actions

`.github/workflows/deploy-website.yml`（832 字节）与交接一致：

- push 到 main、改动 `website/**` 或工作流本身时触发
- 权限 `contents: read`、`pages: write`、`id-token: write`
- 并发组 `pages`，`cancel-in-progress: false`
- 三步：`actions/configure-pages@v6` → `actions/upload-pages-artifact@v5`（`path: website/`）→ `actions/deploy-pages@v5`
- checkout 用 `actions/checkout@v6`，`persist-credentials: false`

`website/CNAME` 一行：`nastart.lagransun.cn`。

## 2. 自定义域名：五页和 CSS 全部 200，逐字节一致

`https://nastart.lagransun.cn/`，curl 直测：

| 文件 | 状态码 | 与仓库比对 |
|---|---|---|
| index.html | 200 | 逐字节一致 |
| privacy.html | 200 | 逐字节一致 |
| support.html | 200 | 逐字节一致 |
| faq.html | 200 | 逐字节一致 |
| changelog.html | 200 | 逐字节一致 |
| assets/style.css | 200 | 逐字节一致（4105 字节） |

## 3. GitHub 默认地址：301 到自定义域名，跟随跳转后 200 且逐字节一致

`https://changlwtju.github.io/Nastart/` 不跟随跳转时六个地址均返回 301（指向自定义域名，属 GitHub Pages 配了自定义域名后的正常行为）；用 `curl -L` 跟随跳转后六个地址均返回 200，最终地址为 `https://nastart.lagransun.cn/...`，内容与仓库逐字节一致。

## 4. HTTP 强制跳转 HTTPS 生效

- `http://nastart.lagransun.cn/` → `HTTP/1.1 301 Moved Permanently`
- `http://changlwtju.github.io/Nastart/` → `HTTP/1.1 301 Moved Permanently`
- `https://changlwtju.github.io/Nastart/` → `HTTP/2 301`（指向自定义域名）

用户已在 Settings → Pages 勾选 Enforce HTTPS（Codex 10:00 提出，用户 10:00 前后已勾选）。

## 5. 浏览器实读确认

`browser.open` 读取 `https://nastart.lagransun.cn/`，页面正常渲染：标题「Nastart · 本地优先的 NAS 管理」，内容与 9-1 验收的落地页一致（内部开发版 0.1.0、即将上架 App Store、五项核心能力、本地优先段）。

## 6. 复跑说明：一次测量假象已排除

首轮复跑中 `assets/style.css` 在自定义域名上显示 DIFFERS、GitHub 默认地址六个文件全部 DIFFERS，均为测量假象，非真实差异：

- CSS：临时文件路径用了不存在的子目录 `/tmp/live-assets/`，curl 下载失败导致空文件参与比对；改用平铺临时文件名重测后，线上与仓库均为 4105 字节，逐字节一致。
- GitHub 默认地址：首轮未跟随 301 跳转，下载到的是跳转响应体而非页面内容；用 `curl -L` 跟随跳转重测后全部 200 且逐字节一致。

## 7. 用户手动两步均已完成

- GitHub 仓库 Settings → Pages → Source 已选 GitHub Actions（2026-11-26 09:28 用户截图确认；此前仓库为私有、免费 Pages 不可用，用户已将仓库改为公开）。
- 阿里云域名解析已加 CNAME 记录 `nastart` → `changlwtju.github.io`（2026-11-26 09:49 用户截图确认；注册商为阿里云/万网，解析服务器 dns21/dns22.hichina.com）。
- GitHub Pages 的 Custom domain 已填 `nastart.lagransun.cn` 并保存（Codex 10:09 复测时已生效）。

## 8. 收尾

- Agent 大目标第 9 件至此全部完成：9-1～9-5 已验收，9-6 已确认。
- 官网正式地址：`https://nastart.lagransun.cn/`；GitHub 默认地址 `https://changlwtju.github.io/Nastart/` 自动 301 到自定义域名。
- 后续改动 `website/` 后 push 到 main 即自动重新部署，无需手动操作。
