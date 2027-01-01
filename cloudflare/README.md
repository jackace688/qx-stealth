# Cloudflare Worker 反向代理

正式入口 https://ikun-god.ccwu.cc/ 由本目录的 Worker 反向代理到 GitHub Pages 源站 https://jackace688.github.io/qx-stealth/ 。

- `worker.js`：把请求映射到源站的 `/qx-stealth` 路径，并改写指向源站的重定向；不保存任何密钥。
- `wrangler.toml`：Worker 名为 `qx-stealth-proxy`，`workers_dev = true`，`routes` 用 `custom_domain = true` 绑定 `ikun-god.ccwu.cc`。

## 部署

需要已登录、且对 Cloudflare 账户有 Workers 编辑权限的 wrangler（本机使用用户级 wrangler OAuth 登录，`npx wrangler@latest whoami` 可验证）。本方案不需要额外 API Token，也不需要手动在 DNS 面板添加记录（Workers Custom Domain 会自动创建）。

```powershell
# 本机网络环境需要时设置代理
$env:HTTPS_PROXY = "http://127.0.0.1:7897"
cd cloudflare
npx --yes wrangler@latest deploy
```

部署后验证：用浏览器打开 https://ikun-god.ccwu.cc/ ，应显示“潜行 · 0.1 原型”，点击“开始”后显示“按钮已响应 · 链路正常”。

## 注意

- 不要在 GitHub Pages 设置和 Worker 中同时绑定同一个自定义域名。更换方案时，先清空 GitHub Pages 的 Custom domain，再改 Worker 路由。
- 修改源站地址或路径时，需要同时更新 `worker.js` 的 `ORIGIN` / `BASE_PATH` 以及 GitHub Pages 发布路径。
