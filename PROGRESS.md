# PROGRESS

> 每个阶段完成后更新本文件。新会话先读 `ROADMAP.md` 和本文件。

## 当前状态

- 当前版本：**0.1 潜行核心**（阶段 1 进行中）
- 已完成：环境检查、文档骨架、工程骨架、字体子集脚本
- 下一步：本地无界面检查与 Web 导出测试 → GitHub 仓库与 Actions → Pages 线上验证

## 阶段记录

### 2027-01-01 阶段 1（进行中）

环境检查结论：

- Godot：**4.8.stable.official.6b1d9928d**，位于 `D:\DevTools\Godot\Godot_v4.8-stable_win64.exe`（另有 console 版）。
- 导出模板：`D:\DevTools\Godot\editor_data\export_templates\4.8.stable\`，含 `web_nothreads_release.zip`（自托管模式）。
- git 2.45.1；gh 2.108.0，已登录 `jackace688`；凭证助手走 gh。
- 已知限制：gh token 初始 scope 为 `gist, read:org, repo`，缺 `workflow`（推送 `.github/workflows/` 需要）；本机访问 GitHub 需注意代理（系统代理 127.0.0.1:7897，curl/gh 需显式设置 `HTTPS_PROXY`）。
- Python 3.12.10；fonttools 4.69.1 已安装（清华 pip 镜像不可用，使用官方源 `-i https://pypi.org/simple`）。
- 浏览器：本机有 Edge 与 Chrome，可用于本地/线上页面无头截图验收。
- 字体源：`D:\DevTools\_downloads\fonts\NotoSansSC-Regular.otf`（Noto Sans SC Regular，OFL 1.1，© 2014-2021 Adobe）。

待完成（本阶段）：

- [ ] 本地 Godot 无界面导入、运行检查与 Web 导出
- [ ] GitHub 公开仓库创建与推送
- [ ] Actions 自动导出 + GitHub Pages
- [ ] 线上页面验收（中文、按钮、报错、体积）
- [ ] 更新 ROADMAP 勾选并提交
