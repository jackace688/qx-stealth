# PROGRESS

> 每个阶段完成后更新本文件。新会话先读 `ROADMAP.md` 和本文件。

## 当前状态

- 当前版本：**0.1 潜行核心**（阶段 1 已完成，等待用户验收）
- 正式线上地址：https://ikun-god.ccwu.cc/ （Cloudflare Worker 反代到 GitHub Pages）
- Pages 源站：https://jackace688.github.io/qx-stealth/
- 已完成：阶段 1（工程骨架、中文字体子集、本地检查与 Web 导出、公开仓库、Actions 自动部署、Pages 线上验收）+ 自定义域名接入
- 下一步：用户确认阶段 1 验收后，开始阶段 2（玩家移动、蹲下/奔跑、碰撞、相机、触控与角色模型动画）

## 阶段记录

### 2027-01-01 阶段 1（完成，等待用户验收）

环境检查结论：

- Godot：**4.8.stable.official.6b1d9928d**，位于 `D:\DevTools\Godot\Godot_v4.8-stable_win64.exe`（另有 console 版）。
- 导出模板：`D:\DevTools\Godot\editor_data\export_templates\4.8.stable\`，含 `web_nothreads_release.zip`（自托管模式）。
- git 2.45.1；gh 2.108.0，已登录 `jackace688`；凭证助手走 gh。
- 已知限制：gh token 初始 scope 为 `gist, read:org, repo`，缺 `workflow`（推送 `.github/workflows/` 需要）；本机访问 GitHub 需注意代理（系统代理 127.0.0.1:7897，curl/gh 需显式设置 `HTTPS_PROXY`）。
- Python 3.12.10；fonttools 4.69.1 已安装（清华 pip 镜像不可用，使用官方源 `-i https://pypi.org/simple`）。
- 浏览器：本机有 Edge 与 Chrome，可用于本地/线上页面无头截图验收。
- 字体源：`D:\DevTools\_downloads\fonts\NotoSansSC-Regular.otf`（Noto Sans SC Regular，OFL 1.1，© 2014-2021 Adobe）。

本阶段结果：

- [x] 本地 Godot 无界面导入、运行检查与 Web 导出
- [x] GitHub 公开仓库创建与推送：https://github.com/jackace688/qx-stealth
- [x] Actions 自动导出 + GitHub Pages（build_type=workflow，https 强制）
- [x] 线上页面验收（中文、按钮、报错、体积）
- [x] 更新 ROADMAP 勾选并提交

验证记录：

- `godot --headless --path . --import` → exit 0；`--quit-after 3` → exit 0。
- 无界面冒烟测试 `godot --headless --path . --script res://tools/smoke_test.gd` → `SMOKE_OK`；标题“潜行 · 0.1 原型”、按钮“开始”、点击后状态“按钮已响应 · 链路正常”。
- `godot --headless --path . --export-release "Web" build/web/index.html` → exit 0；导出产物中 `GODOT_THREADS_ENABLED = false`（已关闭 Thread Support）。
- GitHub Actions 运行 `53113672039`：build 51s、deploy 8s，全部步骤成功。
- 线上 `https://jackace688.github.io/qx-stealth/` 返回 HTTP 200；无头 Chrome 159 在 1280×720 视口通过 CDP 实测：中文标题与“开始”按钮显示正常，鼠标点击后出现“按钮已响应 · 链路正常”；控制台无报错（仅有截图导致的 WebGL ReadPixels 性能提示）。
- 体积：导出未压缩总计约 32.4 MB（index.wasm 32,012,415 B、index.js 282,807 B、index.pck 64,588 B、index.html 5,439 B、worklets 与图标）；线上 gzip 传输实测 index.wasm 9,681,027 B、index.js 70,866 B、index.pck 62,816 B、index.html 2,190 B，另加图标与 worklets（42,424 B），合计约 9.86 MB（9,859,323 B，gzip 传输）。
- 验收截图（本地验收产物，未入库）：`F:\QX\build\online-before.png`、`F:\QX\build\online-after.png`。
- 备注：无界面 Godot 窗口为 64×64 时，`expand` 拉伸会把 1280×720 画布扩为 1280×1280，这是测试窗口尺寸造成的现象；已在真实 1280×720 浏览器视口中确认居中正确。
- 备注：gh token 原先缺少 `workflow` scope，已通过设备授权补齐（`gist, read:org, repo, workflow`）；token 有有效期，后续推送若认证失败需重新 `gh auth login` 或 `gh auth refresh`。
- 中文字体：`tools/subset_font.py` 按项目脚本/场景/配置中出现的字符重新裁剪（当前 172 字符 / 74,920 B），新增文字后必须重新运行再提交；许可证随 Web 构建发布在 `/licenses/`。

### 2027-01-01 自定义域名接入（Cloudflare Worker 反向代理）

- 用户要求把 `ikun-god.ccwu.cc` 指向游戏页面。该子域 NS 已托管在 Cloudflare（gail/tim.ns.cloudflare.com），当时没有 A/CNAME 记录。
- 本机现有 wrangler OAuth 凭证（`C:\Users\Junyan\AppData\Roaming\xdg.config\.wrangler\config\default.toml`，属 jackace688@gmail.com）具备 Workers 编辑权限，但没有 DNS 编辑权限（Cloudflare DNS API 返回 403，POST 返回 10000 Authentication error）；按用户指示直接采用 Worker 方案，无需额外 API Token，也无需手动加 DNS 记录。
- 方案：部署 Cloudflare Worker `qx-stealth-proxy`（源码 `cloudflare/worker.js`、配置 `cloudflare/wrangler.toml`），用 Workers Custom Domain 绑定 `ikun-god.ccwu.cc`；Worker 反向代理到 `https://jackace688.github.io/qx-stealth/`，并改写指向源站的重定向。GitHub Pages 设置中的 Custom domain 已清空（cname=null），避免与 Worker 冲突；Pages 保持 build_type=workflow、https_enforced=true。
- 部署：`npx wrangler@latest deploy`（wrangler 4.177.0，经系统代理 127.0.0.1:7897）。先部署到 `https://qx-stealth-proxy.jackace688.workers.dev/`，再加 `routes = [{ pattern = "ikun-god.ccwu.cc", custom_domain = true }]` 重新部署；当前 Version ID `46026d28-b5aa-4100-984e-ef7330bd93d0`。
- 验证：DoH 查询 `ikun-god.ccwu.cc` 已有 A（104.21.52.208 / 172.67.203.230）与 AAAA（2606:4700:3035::ac43:cbe6 / 2606:4700:3030::6815:34d0）；HTTPS 返回 200。手工触发 GitHub Pages 重新部署（Actions 运行 `53116500580`，全部成功）后，源站 `https://jackace688.github.io/qx-stealth/` 恢复 200（此前因旧自定义域名配置曾 301 到 http://ikun-god.ccwu.cc/）。
- 无头 Chrome 159 在 1280×720 通过 CDP 实跑 `https://ikun-god.ccwu.cc/`：显示中文标题“潜行 · 0.1 原型”和“开始”按钮，点击后出现“按钮已响应 · 链路正常”；控制台无报错，仅有 WebGL ReadPixels 性能提示。截图：`F:\QX\build\custom2-before.png`、`F:\QX\build\custom2-after.png`（本地验收产物，未入库）。
- 带重试下载验证自定义域名资源：index.js 282,807 B、index.pck 64,588 B、index.wasm 32,012,415 B、licenses/NotoSansSC-OFL.txt 4,301 B，均与 CI 导出体积一致。本机 curl 经代理访问 Cloudflare 时偶发 schannel SSL 握手失败或错误 43（本地网络/代理问题），重试或使用浏览器即正常；Chrome 浏览器实测通过。
- 维护说明见 `cloudflare/README.md`；`cloudflare/.wrangler/` 为本地状态，已加入 `.gitignore`，不入库。
- 访问入口明确：正式入口 `https://ikun-god.ccwu.cc/`；备用调试入口 `https://qx-stealth-proxy.jackace688.workers.dev/`；源站 `https://jackace688.github.io/qx-stealth/`。Cloudflare 当前只做 Worker 反向代理（不是 Cloudflare Pages），不存在 25 MiB 单文件限制；实际限制来自 GitHub（git 单文件 ≤ 100 MiB，Pages 站点约 1 GB、软带宽约 100 GB/月）。当前最大文件 index.wasm 为 32,012,415 B。
- 中国大陆访问评估（2027-01-01）：三个入口均为境外服务，无稳定免费保证。本机直连测试（可能受本机网络环境影响）workers.dev 连接失败、被解析到异常 IP；自定义域名与 github.io 返回 200。自定义域名走 Cloudflare 免费版（非中国网络），是当前相对可用的入口；面向中国大陆用户仍需用多地手机网络实测，稳定方案需国内备案节点。
