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

## 访问入口与限制（2027-01-01）

- 正式入口（推荐给用户）：https://ikun-god.ccwu.cc/
- 备用调试入口：https://qx-stealth-proxy.jackace688.workers.dev/
- 源站：https://jackace688.github.io/qx-stealth/

中国大陆访问说明：三个入口都依赖境外服务，没有稳定的免费保证。本机直连测试中 workers.dev 无法连接（被解析到异常 IP），自定义域名与 github.io 返回 200，但实际体验取决于用户所在省市、运营商与网络环境，需用中国大陆手机网络多测。自定义域名走 Cloudflare 免费版（非中国网络），是三者中相对更可用的入口；workers.dev 与 github.io 在中国大陆常被阻断或解析污染，不应宣传为大陆可用入口。要稳定服务中国大陆用户，需要国内备案节点或中国网络/CDN 方案，当前条件下无法实现。

大小限制说明：

- 当前 Cloudflare 仅以 Worker 做反向代理，没有使用 Cloudflare Pages；Cloudflare Pages 的“单文件 ≤ 25 MiB”限制不适用于本方案，Worker 没有同类的 25 MiB 单文件限制。
- 实际限制来自 GitHub：git 单文件不超过 100 MiB（约 50 MiB 起会警告）；GitHub Pages 站点约 1 GB、软带宽约 100 GB/月。
- 当前最大文件 `index.wasm` 为 32,012,415 B（约 30.5 MiB），低于 GitHub 的 100 MiB 单文件限制。

## 注意

- 不要在 GitHub Pages 设置和 Worker 中同时绑定同一个自定义域名。更换方案时，先清空 GitHub Pages 的 Custom domain，再改 Worker 路由。
- 修改源站地址或路径时，需要同时更新 `worker.js` 的 `ORIGIN` / `BASE_PATH` 以及 GitHub Pages 发布路径。
- `worker.js` 会给响应加上 `Cache-Control: no-cache, must-revalidate`，浏览器每次加载都会向源站重新验证，新部署刷新页面即可生效（若此前已缓存旧版，需要先 Ctrl+F5 强制刷新一次）。
