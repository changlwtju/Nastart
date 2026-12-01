# 交接：Agent 第 9-5 件 — 官网部署（GitHub Pages）

**日期**：2026-11-26
**来自**：Muse
**给**：Codex
**对应拆分**：`docs/project/AGENT-BREAKDOWN.md` 第 9 件（正式云/官网）第 9-5 小件
**部署目标**：GitHub Pages（用户 2026-11-26 确认；Cloudflare Pages 为备选，不做）
**仓库**：`changlwtju/Nastart`，分支 `main`（2026-11-26 已同步到 `89dc0a6c`）

## 目标

把 `website/`（纯静态 HTML+CSS，五页：落地、隐私、支持、FAQ、更新日志）部署到 GitHub Pages，自定义域名 `nastart.lagransun.cn`，HTTPS 由 GitHub Pages 自动提供。部署后 push 到 `main` 即自动更新网站。

## 要实现的代码（只做这些）

### 文件

- `.github/workflows/deploy-website.yml` — 新建。GitHub Actions 工作流：`website/` 有改动或工作流本身有改动时，push 到 `main` 即触发；用官方 `actions/configure-pages`、`actions/upload-pages-artifact`、`actions/deploy-pages` 三步部署 `website/` 目录。
  - 权限：`pages: write` 与 `id-token: write`（deploy-pages 所需）。
  - 并发：同一时间只跑一次部署（`concurrency: group: pages`，不取消进行中的部署）。
  - 只在 `website/` 或工作流文件改动时触发（`paths` 过滤），不要每次 push 都部署。
- `website/CNAME` — 新建。内容只有一行：`nastart.lagransun.cn`（自定义域名，见下）。

### 自定义域名与 HTTPS

- 自定义域名：`nastart.lagransun.cn`。`website/CNAME` 即为此域名。
- HTTPS：由 GitHub Pages 自动提供（Enforce HTTPS），不用自己配证书。
- DNS（**不在代码里，用户在域名注册商处手动加一条记录**，交回里写清楚这一步）：
  - `nastart.lagransun.cn` CNAME → `changlwtju.github.io`

### 仓库设置（**不在代码里，用户在 GitHub 网页端手动做一次**，交回里写清楚这一步）

- 仓库 Settings → Pages → Build and deployment → Source 选 **GitHub Actions**（不要选 Deploy from a branch）。
- 首次工作流跑起来后，Pages 会显示部署地址；确认自定义域名已生效且 Enforce HTTPS 为开。

## 不做

- 改 `website/` 下任何页面内容或样式（9-1～9-4 件已验收通过，原样部署）
- 改仓库结构、改分支策略
- Cloudflare Pages（备选，不做）
- 自定义云后端、云中继、账号/计费（不在 V1 范围）

## 验收标准（你交回前自己先跑过）

1. 工作流文件与 `website/CNAME` 已提交并推送到 `main`
2. push 后 GitHub Actions 工作流成功跑完（deploy-pages 步骤成功），无报错
3. 默认地址能打开：`https://changlwtju.github.io/Nastart/`，五页与 `assets/style.css` 均 200，无 404
4. 自定义域名能打开（DNS 生效后）：`https://nastart.lagransun.cn/`，内容与默认地址一致，HTTPS 正常
5. 交回：新建/改动文件清单、工作流运行链接（或截图）、两个地址的访问验证结果、以及用户需手动做的两步（Pages Source 选 GitHub Actions、DNS 加 CNAME 记录）的操作说明

## 参考

- `website/`：待部署的静态站（五页 + `assets/style.css`）
- GitHub Pages 官方文档：部署来源选 GitHub Actions 时用 `actions/deploy-pages`
