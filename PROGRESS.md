# PROGRESS

> 每个阶段完成后更新本文件。新会话先读 `ROADMAP.md` 和本文件。

## 当前状态

- 当前版本：**0.3 通缉星级 1–5 星（梯度降星 5→4→3→2→1→0，每级 5 秒）+ 0.4 道具与武器 + 0.5 画面/音效/生命物资/拆雷/5 格背包/随机危险区/移除推车 + 主菜单改版/关卡加载插画/音乐追加播放列表/对局前预载修复/主菜单叠图/Cloudflare Worker 长缓存**（0.5 与 5★ 均需用户试玩/试听验收；最新音乐/背包/菜单/缓存更新已提交推送并部署上线，详情见下方最新阶段记录）
- 正式线上地址：https://ikun-god.ccwu.cc/ （Cloudflare Worker 反代到 GitHub Pages）
- Pages 源站：https://jackace688.github.io/qx-stealth/
- 已完成：阶段 1、2、3（含边缘闪烁修复）、4、5（用户已验收）；0.2 潜行深度（躲藏柜、扔石子、三关）；0.2R 随机大地图与事件（墙体接缝多轮修复，最新相关提交 d0db361 后用户确认接缝问题解决）；0.3 通缉星级 1–5 星（5★ 2027-01-02 扩展，见下方记录；2027-01-02 按用户 m07366 改为梯度降星：脱离全部视线后每 5 秒降 1 星，5→4→3→2→1→0）；0.4 道具与武器（含加载页、主菜单动态背景、难度方案 2）已实现并上线；0.5 模型与贴图升级第一批已上线；第二轮（门洞/门楣并入墙体合并网格 + 材质重做，提交 6eb6789）已实现并上线；0.5 音效与音量/静音设置已实现并上线（见下方 0.5 音效记录）；0.5 帧率优化已实现并上线（见下方性能优化记录）；0.5 流畅度修复已实现并导出（路灯固定灯池、地雷爆炸预热复用平滑特效与音效预加载、手工关地雷数据兼容，见下方记录）；0.3 通缉 5★ 扩展已实现并导出；0.5 手推车全向推动/无敌修复与危险区视觉重做已实现并导出（见下方记录）；以上 0.5 变更与 5★ 通缉均待用户试玩/试听验收；0.5 卡顿根源优化第二轮 + 推车玩法整体移除（2027-01-02 按用户 m06853）已实现并导出（见下方记录）；0.5 主菜单改版/加载插画/BGM 替换已上线（提交 6f40318）；0.5 通缉梯度降星 + 对局前预载 + 主菜单专用宽幅插图（用户 m07366）已实现并部署（见下方记录）；0.5 音乐追加播放列表/背包右上/主菜单叠图/Worker 长缓存/预加载修复（用户 m07529/m07656）已提交推送（提交 dca4b53）并部署上线，等待用户验收（见下方最新记录）
- 下一步：用户试玩 0.5 新内容（追加的三首音乐播放列表、右上角背包、体力条与通缉条布局、主菜单全屏叠图、打开速度/二次访问缓存与开局流畅度、梯度降星、现有 0.5 全部玩法与 5★ 通缉全流程），反馈问题；0.5 后续手机体验、画面进一步打磨与新内容按确认后的排期推进；新手引导不做；难度分级取消；手机真机帧率与触控完整流程仍需用户在手机上实测

## 阶段记录

### 2027-01-02 0.5 音乐追加播放列表 + 背包/体力布局 + 主菜单叠图 + Worker 缓存 + 预加载修复（用户 m07529 / m07656）

- 需求（用户 m07529）：新给两首音乐 mp3，要求不重复播放、不回头重放、阵亡也继续播放、不提前不变化；背包移到右上角并稍放大；体力条与通缉条重叠需下移；主菜单变化不明显，希望调透明度与左上角文字叠合；研究浏览器缓存；开局卡顿仍在。用户 m07656 补充：移除旧曲目不对，是“增加，不是替换”，旧的 `mission_theme.mp3` 保留，以后还可能继续加曲。
- 音乐：恢复用户旧曲并追加两首新 mp3：`assets/audio/music/mission_theme.mp3`（178.89s）、`track_01.mp3`（34.93s）、`track_02.mp3`（194.38s）；`config/audio_config.gd` 用 `MUSIC_PLAYLIST` 集中按顺序列出三首、`MUSIC_VOLUME_DB = -12`；`scripts/core/audio_manager.gd` 改为顺序播放列表：`ensure_music_playlist_started()`、`_play_music_index()`、`AudioStreamMP3.loop = false`，播完最后一首停止，不循环、不重播；移除菜单/游戏两首循环逻辑及失败/胜利处的 `stop_music()`，但返回主菜单或重开时若列表已开始则不会重置；以后加曲只需把文件放进 `assets/audio/music/` 并追加到 `MUSIC_PLAYLIST`；全部曲目仍在 `AudioManager._ready` 时预加载并缓存，不产生局内首次读盘卡顿；CREDITS.md 更新为“旧曲 + 两首新增用户曲目（后续继续追加）”，并保留用户提供来源说明。
- HUD：`scripts/ui/hud.gd` 背包面板移到右上角，槽位 54→64px、面板 388×124、标题 20 号、数量 18 号（`_position_inventory_panel()` 固定右上，F3 打开时覆盖）；体力条 y 76→86、消息/被抓条 126→136、搜索条 172→182，避开通缉条。
- 主菜单：移除左右分栏中的 HeroFrame；`scenes/main.tscn` 加入铺满屏幕的 `UI/HeroBackdrop`（`assets/ui/menu_hero.png`，`stretch_mode=6`）与 `UI/HeroVeil`（新 `assets/materials/menu_hero_veil.gdshader` 左暗右透渐变）；`scripts/main.gd` 让标题/副标题/标语叠在插图左上，高画质插图 alpha .84、遮罩 left_alpha .42/right_alpha .05，低画质 .68/.56/.14；已删除对旧 `hero_frame` 的引用。
- 预加载根因：原 `main.gd` 的 `ResourceLoader.load_threaded_request(TRAINING_YARD_SCENE)` 在 headless 下直接报 `Could not preload resource file "res://assets/models/environment/crate.glb"`（barrel/beveled_beam/lamp/贴图同类错误）并 `Failed loading resource: res://scenes/game/training_yard.tscn`，导致网页进入关卡重新同步加载、开局卡顿；改为菜单空闲一帧后同步 `load(TRAINING_YARD_SCENE) as PackedScene` 缓存，进入关卡用 `change_scene_to_packed`。
- 浏览器缓存：重写 `cloudflare/worker.js`：HTML 200 按正文哈希生成版本号并重写 `<script src>` 与 `GODOT_CONFIG` 的 `executable`/`fileSizes` 键为 `index.v-<16hex>.{js,wasm,pck}`，HTML 保持 `no-cache`、带 ETag、支持 `If-None-Match` 304；版本化大文件 GET 200 设 `public, max-age=31536000, immutable`，其他资源 no-cache；`cloudflare/README.md` 同步说明；本地 Node mock 测试通过并已部署 Worker（Version ID `ab8d6ab9-e15e-4638-aa87-a111fc0d6551`，HTTP 线上已确认 HTML 被改写版本号、版本化 JS 的 GET 返回 immutable 缓存头）。
- 验证（按用户不反复自测要求，仅必要检查）：`tools/subset_font.py` 字体 908 字符 / 776 汉字 / 247,736 B 并重新内嵌 `export/web_shell.html`；`Godot --headless --import` exit 0；主菜单与训练场 headless 启动 exit 0（仅既有退出资源清理警告）；Web 导出 exit 0：9 文件合计 45,060,935 B（`index.html` 718,373 B、`index.js` 282,807 B、`index.pck` 11,998,016 B、`index.wasm` 32,012,415 B 等，关闭线程支持）；headless 音乐检查确认 3 首长度 178.89/34.93/194.38s、loop=false、播放列表 3 首、重复 `ensure` 不会重置曲目索引；本地浏览器检查主菜单全屏叠图、加载遮罩、右上背包与下移体力条显示正常（`build/05v2-menu.png`、`05v2-yard.png`、`05v2-yard2.png`）；未做自动试玩、倒计时回归、手机真机测试。
- 提交与部署：代码提交 `dca4b53`「0.5: 音乐追加播放列表、HUD布局、主菜单叠图、Worker长缓存与预加载修复」已推送 main（21 文件，+317/-147），GitHub Actions run `53280950968` 成功；文档记录随后提交推送；线上复验（2027-01-02 17:56 左右）：入口 HTML 大小由 717029 变为 718710，脚本引用变为 `index.v-a33f15c17652d35d.js`，HTML 返回 `Cache-Control: no-cache, must-revalidate`，版本化 JS 返回 `public, max-age=31536000, immutable`；线上 https://ikun-god.ccwu.cc/ 已确认为新版本，待用户试玩验收。

### 2027-01-02 0.5 通缉梯度降星 + 对局前预载 + 主菜单专用宽幅插图（用户 m07366）

- 需求（用户 m07366）：通缉星级改为脱离全部敌人视线后梯度降级 5→4→3→2→1→0，每级 5 秒；询问再增加音乐会否带来卡顿、希望把容易卡顿的部分在进入对局前预先准备好；主菜单插图有缺失，要求只为新主菜单重新设计一张不同的插图（加载动画插图不动）。
- 梯度降星：`config/wanted_config.gd` 的 `COUNTDOWN_SECONDS` 改为 `[5.0, 5.0, 5.0, 5.0, 5.0]`（下标=星级-1，可分别调整）；`scripts/core/alert_manager.gd` 移除 5★ 降 4★ 的 `_deescalated_from_five` 特例/`is_five_star_deescalated()` 与“4★ 倒计时期间被看到恢复 5★”逻辑，倒计时归零时若星级>1 则降 1 星并继续保持倒计时（重新取新星级对应的秒数），5★→4★→3★→2★→1★→0；倒计时期间再被看到只取消并重置当前星级的计时；`scripts/ui/hud.gd` 计时文本改为“X.X 秒后降至 N★”/“X.X 秒后消星”；`scripts/game/training_yard.gd` 5★ 提示改 5 秒并新增通用降星提示“通缉降至 N★，继续脱离视线”；相关注释同步。
- 对局前预载：`scripts/main.gd` 在菜单 `_ready()` 后调用 `_prepare_game_resources()`：等一帧→`AudioManager.warmup_sfx()`→`ResourceLoader.load_threaded_request(TRAINING_YARD_SCENE)`；`_process()` 轮询线程加载状态，完成后缓存 `_yard_scene: PackedScene`；开始行动与随机大地图入口改走 `_change_to_training_yard()`（有缓存用 `change_scene_to_packed`，否则回退 `change_scene_to_file`）。音频方面：`AudioManager._ready` 原本已遍历预加载全部 SFX 与 MUSIC（当前 1 首 loop MP3）并缓存、`play_music` 复用缓存，因此新增曲目会在启动时全部读入内存（而不是局内首次播放读盘卡顿），但会增加启动加载/内存与解码开销；建议不要塞入过多长曲；本轮未新增其他曲目。
- 主菜单插图：`tools/generate_menu_art.py` 新增 `draw_menu_hero(img)`（1600×720 专用宽幅构图：暗色仓库、门洞暖灯、潜行特工背影、目标芯片与潜行路线、青色撤离环、背向视野扇区的守卫、木箱/油桶/路灯，主体位于安全区无裁切缺失）；`main()` 仅改主菜单输出，`loading_art.png` 生成逻辑与文件保持不变；重新生成 `assets/ui/menu_hero.png`（1600×720，227,607 B）；`CREDITS.md` 同步说明。
- 文档：`ROADMAP.md` 顶部状态、0.3 规则/说明/条目、0.5 新条目与 `CREDITS.md` 同步更新。
- 验证（按用户不反复自测要求，仅必要检查）：`python tools/subset_font.py` 输出 902 字符 / 770 汉字 / 246,892 B 并重新内嵌 `export/web_shell.html`；`Godot --headless --import` exit 0；主菜单 `--quit-after 20` 与训练场 `--quit-after 8 -- --seed=12345` 无界面启动均 exit 0（仅既有退出清理警告）；Web 导出 exit 0：9 个文件合计 40,965,386 B（`index.html` 717,248 B、`index.js` 282,807 B、`index.pck` 7,903,592 B、`index.wasm` 32,012,415 B 等，`GODOT_THREADS_ENABLED=false`）；本地无头 Chrome 打开 `http://127.0.0.1:8792/index.html?v=05grad`，主菜单新宽幅插图显示完整（`build/05grad-menu2.png`）；未做自动试玩/梯度倒计时浏览器回归/手机真机测试。
- 提交与部署：代码提交 `da432e0`「0.5: 通缉梯度降星、对局前预载与主菜单专用宽幅插图」已推送 main，GitHub Actions run `53276810685`（build+deploy）成功；文档记录随本次提交推送。线上 https://ikun-god.ccwu.cc/ （可用 `?v=05grad` 强制刷新）待用户试玩验收。

### 2027-01-02 0.5 主菜单改版 + 关卡加载插画 + BGM 替换 + 第三轮流程度优化（用户 m07085/86）

- 需求（用户 m07085/86）：进图/随机图加载等待几秒画面尴尬，希望加插画；主菜单截图偏简陋，要求美化；使用用户提供的音频 `mission_theme.mp3` 替换音乐（只换一首即可）；同时继续优化进图/使用道具/走路时的偶发卡顿；本轮不需要助手反复自测。
- 主菜单：`scenes/main.tscn` 重做为左右分栏（左：标题/副标题/标语/HeroFrame+`assets/ui/menu_hero.png`；右：HeaderLabel/开始行动/关卡列表/随机大地图/系统设置（画质、音量）/StatusLabel）；`scripts/main.gd` 重写，统一 `StyleBoxFlat` 按钮样式（默认/悬停/按下/焦点/禁用）、面板与插图边框、主菜单背景高画质流动/低画质静止、动态创建音量与关卡按钮、异步进入前 `await` 两帧并 `AudioManager.warmup_sfx()`；保留旧 getter 兼容。
- 加载插图与遮罩：`export/web_shell.html` 新增 `#level-loading` 全屏遮罩（场景插画 `.ll-art`、标题/副标题/进度条/轮换提示、80ms 淡出、`prefers-reduced-motion` 兼容），暴露 `window.qxShowLoading(title,subtitle,tip)` / `window.qxHideLoading()`；`tools/subset_font.py` 将 `assets/ui/loading_art.png` 以 base64 注入 web_shell 并继续内嵌字体；`main.gd` 在进入关卡/随机图（含种子）时调用显示遮罩；`training_yard.gd` 预热首帧后再隐藏遮罩。
- 原创美术：新增 `tools/generate_menu_art.py`（Python + NumPy + Pillow 程序化绘制），输出 `assets/ui/menu_hero.png`（760×760）与 `assets/ui/loading_art.png`（1600×900）；为项目原创 CC0，已写入 `CREDITS.md`。
- BGM：`assets/audio/music/mission_theme.mp3`（用户提供，约 2.86 MB）替换并删除旧 `music_menu.wav`/`music_game.wav`；`config/audio_config.gd` 的 menu/game 均指向该曲（-11/-13 dB）；`AudioManager.warmup_sfx()` 预初始化 23 个音效播放流；`tools/generate_audio.py` 不再生成背景音乐；`CREDITS.md` 标注用户来源与授权提示。
- 流畅度：`training_yard.gd` 增加 4 条预建弹道光束池（`_build_tracers/_play_tracer/_update_tracers`，替代开火时临时创建 BoxMesh/StandardMaterial3D/场景节点），`_begin_scene_warmup()` 隐藏预热瞬态效果两帧并在首帧后延迟 0.55s 隐藏网页遮罩；`stone_projectile.gd` 改用静态共享 `_shared_mesh/_shared_material`；`scene warmup` 仍保持既有无界面启动不报错。
- 验证（按用户要求不做自动试玩/冒烟）：`tools/subset_font.py` 输出 899 字符 / 767 汉字 / 245,968 B；`Godot --headless --import` exit 0；主菜单与训练场 `--quit-after 5` 无界面启动 exit 0（仅既有退出清理警告）；Web 导出 exit 0，9 文件合计 40,920,170 B（index.html 716,016 B、index.js 282,807 B、index.pck 7,859,608 B、index.wasm 32,012,415 B 等，`GODOT_THREADS_ENABLED=false`）；无头 Chrome 打开本地构建 `http://127.0.0.1:8791/index.html?v=05final3`：分栏主菜单显示正常（`build/05final-menu2.png`），点击随机地图后真实加载遮罩显示随机种子与插图（`build/05final-random-loading.png`），随后进入随机地图（`build/05final-random2.png`）；临时脚本 `build/preview-eval.mjs` 与预览进程已清理/不入库。未做手机真机测试。
- 提交与部署：代码提交 `6f40318`「0.5: 主菜单改版、关卡加载插画、BGM替换与第三轮流程度优化」已推送 main，GitHub Actions run `53274076465`（build+deploy）成功；文档记录随本次提交推送。线上 https://ikun-god.ccwu.cc/ 已更新，待用户试玩验收（未做自动试玩/手机真机测试）。

### 2027-01-02 0.5 手推车玩法整体移除 + 卡顿根源优化第二轮（用户 m06853）

- 需求（用户 m06853）：“把推车玩法整个移除，并且优化流畅度，减少卡顿”；用户实测高/低画质都卡且设备性能很强（3A PC / 旗舰手机），要求从代码根源优化，而不是继续调画质。
- 移除推车：删除 `scripts/game/push_cart.gd`、`config/cart_config.gd`、`assets/models/environment/cart.glb` 及其 `.uid`/`.import`；删除 `tools/blender/build_environment_kit.py` 的 `build_cart()` 与调用；删除 `config/hazard_config.gd` 三关 `carts`、`config/level_spec.gd` 的 CART_* 常量、`scripts/game/map_generator.gd` carts 生成与返回字段；`config/movement_config.gd` 玩家 `COLLISION_MASK` 由 5 恢复为 1；清理 `scripts/game/training_yard.gd` 全部推车预加载/变量/构建/交互/更新/命中处理/getter、`scripts/game/landmine.gd` 的 push_cart 触发、`scripts/ui/hud.gd` 提示中的“推车（点按粘手）”；`CREDITS.md` 移除 cart.glb 说明并标注已删除。
- 卡顿根源优化：`scripts/game/training_yard.gd` 将通缉更新与物资柜搜索/拆雷/危险区/药包/石子/装备拾取合并到 30Hz 批量处理（`_wanted_accum`、`_simulation_accum`）；新增预创建并复用的石子落点环 `_build_stone_impact_effect/_play_stone_impact_effect/_hide_stone_impact_effect`，`_on_throw_requested` 连接 `stone.landed`；`scripts/game/stone_projectile.gd` 新增静态 `active_projectiles` 并删除每次落地新建网格/材质的 `_spawn_impact_ring`；`scripts/game/landmine.gd` 触发检测 0.05s 节流、改遍历静态石子列表并移除推车触发；`scripts/game/hazard_zone.gd` 动画 30Hz 节流；`config/enemy_config.gd` 新增 SIGHT_CHECK_INTERVAL/ALERT_UI_UPDATE_INTERVAL 0.05s；`scripts/enemy/enemy.gd` 视线射线与头顶警觉条按 0.05s 更新、`_rebuild_vision_visuals()` 复用 `_vision_points`/仅调试时写 `_vision_ray_ends`、`_is_player_crouching()` 直接比较 `move_mode == 1` 避免每帧字符串分配。
- 验证：`Godot_v4.8-stable_win64_console.exe --headless --path F:\QX --import` exit 0；主菜单与训练场无界面启动 exit 0（训练场 seed=12345，无 SCRIPT ERROR/Parse Error；仅既有退出清理警告）；Web 导出 exit 0（9 文件合计 37,672,595 B，`GODOT_THREADS_ENABLED=false`）。提交与部署：代码提交 `6861adc`「0.5: 移除推车玩法并优化卡顿根源（批量30Hz交互/石子列表/检测节流）」已推送 main，Actions run `53270031351`（build+deploy）；按用户要求不做自动试玩，待用户实测卡顿是否改善。


### 2027-01-02 0.5 手推车全向推动/无敌修复 + 火焰/毒气危险区视觉重做（用户 m06650）

- 需求（用户 m06650）：手推车要按住互动后能握住往任意方向移动，而不是只能向前；手推车应当无敌，不能被地雷炸一次就消失；火焰/毒气区太粗糙，用 Blender 建模做成类似参考图的低模火焰（火舌/火星/炭块）、毒气（烟团/气泡）与地面发光虚线环。
- 实现：
  - `scripts/game/push_cart.gd`：`set_push_input(active, direction, max_speed)`；移动方向改由 `training_yard._update_cart_push()` 传入玩家当前 `move_dir`（不再用“玩家指向车”的径向方向），按住互动时玩家向任意方向走/拉时车跟随该方向，离开互动/眩晕/躲藏/受击/出界时释放并滑行阻尼停下；新增 `is_invincible() -> true` 与空 `apply_hit(hit)`，通用受击 `HitReceiver` 对车无效；`landmine.gd` 仍检测 `push_cart` 组触发爆炸，但爆炸不再销毁或隐藏车辆。
  - 危险区模型：新增 `tools/blender/build_hazard_zones.py`（Blender 5.3.1 无界面），生成 `assets/models/hazards/fire_zone.glb`（`FireZone` 根节点：Charred 炭块、FlameRed/FlameOrange/FlameHot 分层发光锥形火舌、Ember 火星）与 `assets/models/hazards/gas_zone.glb`（`GasZone` 根节点：SmokeLight/SmokeMid/SmokeDark 低模烟团、Bubble 气泡）；新增 `assets/materials/hazard_zone.gdshader`（地面圆盘：径向渐变 + 虚线发光环 + 闪烁 + 火焰噪波/毒气旋流 + 暗角，支持 low_quality 降低闪烁）；`scripts/game/hazard_zone.gd` 移除旧圆盘/圆环几何体，改为模型实例 + 着色器地面圆盘 + Label3D，保留 `update_hazard()` 伤害逻辑（火焰每 1s 半心、毒气 1.5s 结算最高 4 半心、躲藏免疫）与 `_process` 动画：火舌缩放/摇摆、火星环绕浮动、烟团缓慢漂移旋转、气泡上升、地面圆盘 time/闪烁/低画质；毒气材质 alpha 调低（light .22 / mid .28 / dark .34 / bubble .80）。
  - 预览验证：临时 `preview_hazard.gd` 用正交 45° 相机渲染两块区域，`build/hazard_preview.png` 显示火焰火舌/火星/炭块与毒气烟团/气泡/虚线环；调用后删除临时脚本并清理本地 8790/Chrome 9260。Godot `--headless --import` exit 0；无界面训练场（seed=12345）exit 0；Web 导出 exit 0（`GODOT_THREADS_ENABLED=false`，9 文件合计 37,717,535 B，其中 index.pck 5,032,448 B）。
  - 文档：ROADMAP 顶部状态与 0.5 清单、PROGRESS 当前状态/阶段记录、CREDITS（Blender 环境模型 + 危险区模型/着色器，项目原创 CC0）同步更新。
- 提交与部署：代码提交 `5f6fee9`「0.5: 手推车全向推动与无敌修复，危险区Blender模型重做」推送 main，GitHub Actions run `53267132594`（build+deploy）成功；线上 https://ikun-god.ccwu.cc/ 已更新，待用户试玩验收。

### 2027-01-02 0.5 拆雷 + 5 格可视化背包 + 随机危险区（用户 m06282）

- 需求（用户 m06282）：可拆雷（互动键 E，约 1 秒）；背包做成可视化 5 格（参考背包网格图），同类型药包叠加，后续会继续增加道具；顺便把随机危险区做好。
- 实现：
  - 新增 `config/inventory_config.gd`（`SLOT_COUNT=5`、`ITEMS` 目录含名称/图标/效果/提示，`ITEM_ORDER` 供后续扩展；当前小药包 `small_medkit`、大药包 `large_medkit`，同类自动叠放，满 5 格拒绝新种类）。`tools/generate_ui_icons.py` 增加 `render_medkit`，生成 `assets/ui/item_small_medkit.png`、`item_large_medkit.png`（4× 超采样，原创 CC0）。
  - `scripts/player/player.gd`：背包改为 `Array[Dictionary]`（`items` 槽位、同类叠加），`get_inventory_slots`/`get_inventory_item_count`/`get_inventory_item_at`/`add_inventory_item`/`remove_inventory_item`/`use_inventory_item`/`use_inventory_slot`/`get_inventory_slot_count`；小/大药包经背包使用（3/4 键与点击格子共用 `use_inventory_item`），中药包仍拾取后立即持续恢复；新增 `inventory_changed`/`inventory_item_used` 信号。
  - `config/hazard_zone_config.gd`（随机危险区 1–2 个；火焰区半径 2.0m、每 1 秒半心；毒气区半径 2.35m、每 1.5 秒结算、停留每 4.5 秒伤害 +1 半心最高 4 半心；名称/颜色/提示）；新增 `scripts/game/hazard_zone.gd`（半透明发光圆盘+环+Label3D，不创建光源，`update_hazard` 返回应扣半心数，躲藏中不受伤）。
  - `scripts/game/landmine.gd` + `config/hazard_config.gd`：新增 `LANDMINE_DEFUSE_DURATION=1.0`、`DEFUSE_DISTANCE=1.9`、`DEFUSE_MOVE_TOLERANCE=0.5`、`DEFUSE_CANCEL_RADIUS=2.6`；`begin_defuse`/`update_defuse`/`cancel_defuse`/`is_defusing`/`get_defuse_progress`；按住互动累计约 1 秒完成拆除并 `queue_free`，离开/移动/受击（眩晕）中断，不消耗药包也不升星。
  - `scripts/game/training_yard.gd`：预加载 InventoryCfg/HazardZoneCfg/HazardZone；新增 `_searching_landmine`、`_hazard_zones`；`_ready` 在 `_build_landmines()` 后调用 `_build_hazard_zones()`，并连接 `hud.inventory_slot_requested`、`player.inventory_item_used`；`_physics_process` 新增 `_update_landmine_defuse`、`_update_hazard_zones`；`_on_interact_requested` 交互优先级：退出躲藏 → 最近物资柜/躲藏柜/推车/地雷（按距离，并列时物资柜>躲藏柜>推车>地雷）→ 物资柜搜索 / 躲藏 / 推车粘手切换 / 地雷拆雷；失败/胜利/离开时自动取消拆雷；`_build_hazard_zones`/`_update_hazard_zones`/`_apply_hazard_damage`（半心扣血、屏幕闪光、提示、血量归零失败）；`_on_inventory_slot_requested`（点击格子用道具）/`_on_player_inventory_item_used`（提示消息）。
  - `scripts/game/map_generator.gd`：预加载 HazardZoneCfg；`weapon_reserve` 加入 `ZONE_COUNT_MAX` 预留；在石/雷/武器/推车/物资柜之后从 `remaining_cells` 生成 1–2 个 `hazard_zones`（随机火焰/毒气、半径取配置、±0.3 jitter，加入 `protected`），结果 dict 增加 `hazard_zones`；`level_spec.gd` 已有 `CART_COUNT_MIN/MAX` 与 `SUPPLY_CABINET_COUNT_MIN/MAX`。三关手工关不加危险区。
  - `scripts/ui/hud.gd`：新增 5 格可视化背包面板 `_build_inventory_panel()`（位于左上状态面板右侧，标题“背包”，5 个 54×54 按钮，TextureRect 图标 + 右下数量 Label + tooltip；空/满/眩晕禁用；点击触发 `inventory_slot_requested`）；`_update_inventory_ui()` 刷新；移除触屏小/大药按钮与旧信号，保留 3/4 键；搜索进度 `set_search_progress(value, prefix)` 支持“拆除地雷…”；状态文本去掉药包计数，改为生命 X/Y 心与恢复中标记；桌面提示/触屏提示更新。`scripts/core/input_setup.gd` 新增 `use_small_medkit`（3）与 `use_large_medkit`（4）。
- 验证：`python tools/subset_font.py`（886 字符 / 754 汉字 / 243,420 字节，已内嵌 `export/web_shell.html`）；`godot --headless --import` exit 0；无界面启动 `scenes/main.tscn` 与 `scenes/game/training_yard.tscn -- --seed=12345` exit 0（仅退出时 `ObjectDB instances leaked / resources still in use` 清理警告）；Web 导出 exit 0：9 个文件合计 37,649,215 B（`index.html` 340,541、`index.pck` 4,964,128、`index.wasm` 32,012,415、`index.js` 282,807 等），`GODOT_THREADS_ENABLED=false`。按用户要求未做自动试玩/浏览器实测。
- 部署：提交 `b970413`「0.5: 拆雷、5格背包与随机危险区」已推送 main；GitHub Actions run `53263527819` 构建 + 部署成功（2027-01-02 15:03 左右）；首次 `git push` 直连被重置，经代理 `127.0.0.1:7897` 重试成功；待用户试玩验收。
- 后续修复（用户 m06610 截图反馈）：背包面板原先挂在顶部栏内，与居中体力条重叠；现将 `_inventory_panel` 从顶部 HBox 移出、直接挂到 `_root`，新增 `_position_inventory_panel()`：桌面端锚定左下角、位于底部按键提示条上方（offset Rect2(24,-208,330,112)），触屏端位于摇杆上方（Rect2(24,-416,330,112)），并在 `_apply_touch_visibility()` 切换触屏界面时同步重新定位；不再与按键提示/摇杆/体力条重叠。导入、Web 导出通过（9 文件 37,649,247 B）。

### 2027-01-02 0.5 生命与物资系统（用户 m05731）

- 需求（用户 m05731）：3 颗心（满/空、可按半心扣除）；被抓住时扣 1 颗心且进入 0.8 秒无敌（不连续抓住），心归零才算任务失败；3 颗心为空时没有额外无敌；物资柜模型希望与其他家具区分；物资柜靠近后按 E 搜索约 1.4 秒，搜索过程中需保持靠近、离开中断；搜索完成 60% 概率掉 1 个药包（小 55%/中 30%/大 15%）；小药包回 1 颗心存背包按 3 使用；大药包回满生命存背包按 4 使用；中药包拾取后 6 秒内分次回 1.5 颗心但不立即加心，期间被攻击不会中断；物资柜 2–3 个/自动摆放、若药包不能生效（满血等）给出提示；手推车改为“点一次粘手再点一次释放”；手机触摸断触修复；伤害来源本轮先保持地雷 + 被抓，电击/手枪/敌人伤害暂不加。
- 实现：
  - 新增 `config/health_config.gd`（MAX_HEARTS=3、半心数=6、被抓扣 2 半心=1 颗心、无敌 0.8s、物资柜搜索 1.4s、掉落 60%、药包权重 55/30/15、拾取半径 1.05、物资柜尺寸/交互距离/掉落偏移、三关手工物资柜坐标、`get_medkit_info`/`pick_random_kind`/`get_manual_supply_cabinets`）。
  - 新增 `scripts/game/supply_cabinet.gd`（物资柜：独立配色 + 白十字 + Label3D + 交互光环，`begin_search`/`update_search`/`cancel_search`/`is_searched`/`get_drop_position`，按住搜索、近距离检查、完成后变灰只可搜一次，搜索/取消信号）。新增 `scripts/game/medkit_pickup.gd`（三种药包盒体 + 十字 + Label3D，按小/中/大配色区分，无光源以节省性能）。
  - `scripts/player/player.gd`：新增生命/药包/治疗状态与信号 `health_changed`/`medkits_changed`/`healing_changed`；`get_health_halves`/`get_max_health_halves`/`get_health_ratio`/`is_invulnerable`/`get_invulnerability_remaining`/`is_healing`/`get_healing_remaining`/`can_take_capture_damage`/`take_capture_damage`/`heal_halves`/`get_small_medkit_count`/`get_large_medkit_count`/`can_use_medkit`/`use_small_medkit`/`use_large_medkit`/`add_medkit`；无敌期间模型闪烁；中药包 6 秒持续恢复共 3 半心=1.5 颗心；新增按键动作 3（小药包）/4（大药包）。
  - `scripts/enemy/enemy.gd`：`_update_capture` 检查玩家 `can_take_capture_damage`（无敌/失败/不可抓时清空计时），新增 `release_capture()`；`training_yard._on_enemy_captured` 改为：玩家不可受伤则忽略 → 扣 1 颗心 → 释放所有敌人捕获状态 → 0.8 秒无敌 → 仅心归零时 `_trigger_failure()`；失败逻辑抽出，触发时清理物资柜搜索与推车。
  - `scripts/game/training_yard.gd`：接入物资柜（手工关 `manual_extras` 的 `supply_cabinets` + 随机关结果）、药包、药包拾取与自动使用信号；`_physics_process` 更新搜索与药包拾取；交互优先级：退出躲藏 → 最近物资柜 → 躲藏柜/推车；`_pushed_cart` 改成点按粘手（再按互动/移动超距/眩晕/躲藏/撞墙时脱手滑停）；新增物资柜搜索进度/中断提示/掉包/满血提醒等消息；连接 HUD；初始/调试文字更新。
  - `scripts/game/map_generator.gd` + `config/level_spec.gd`：随机地图增加 `SUPPLY_CABINET_COUNT_MIN=2/MAX=3`，在预留格中生成 2–3 个物资柜；手工三关由 `HealthCfg.get_manual_supply_cabinets` 各加 2 个。
  - `scripts/ui/hud.gd`：新增 3 颗心形图标（`assets/ui/heart_full/half/empty.png`，由 `tools/generate_ui_icons.py` 生成）+ 生命/药包状态行 + 触摸“小药/大药”按钮；新增物资柜搜索面板（搜索物资柜… XX%）；新增 `small_medkit_requested`/`large_medkit_requested` 信号与 `is_interact_held` 兼容；触摸按钮 `keep_pressed_outside=true`、网格扩为 3 行。
  - 手机触摸断触修复：`scripts/ui/virtual_joystick.gd` 扩大左侧捕获区（左下半屏）、支持触摸取消与窗口失焦复位；`export/web_shell.html` 禁止手势缩放/双击缩放/多指 touchmove 默认行为，并按页面隐藏触发 blur。
  - 验证：重裁字体（872 字符 / 740 汉字 / 239,708 B）；`--headless --import` exit 0；主菜单与 `training_yard.tscn -- --seed=12345` 无界面启动 exit 0（仅旧有资源退出警告）；Web 导出成功（9 文件合计 37,614,643 B，`GODOT_THREADS_ENABLED=false`）。按用户要求未做自动试玩/浏览器实测，本轮只做必要导入/启动/导出检查。
  - 部署：提交 `c01f427`「0.5: 生命与物资系统、触摸断触修复和推车粘手操作」已推送 main，Actions run `53260697308` build + deploy 成功；线上地址 https://ikun-god.ccwu.cc/ 。按用户要求未做自动试玩/浏览器实测，请用户在电脑/手机试玩验证生命、物资柜、药包、触摸与推车新操作（本轮伤害来源仅地雷+被抓，电击/手枪/敌人伤害暂不加）。

### 2027-01-02 0.5 互动道具手推车（用户 m05538 确认规则：“按住 E 推、松手滑停 眩晕 5 秒 不挡住敌人视线”）

- 需求：用户认为单纯增加静态模型意义不大，希望有可互动道具（手推车可撞敌/排雷），明确规则为按住 E 推、松手滑停、撞敌眩晕 5 秒、不挡住敌人视线；三手工关与随机地图各放 1–2 辆且不阻断目标/撤离路线；手机沿用互动按钮不新增按钮。
- 实现：
  - `config/cart_config.gd` 新增全部数值：PUSH_SPEED 1.75、PUSH_ACCELERATION 7.5、SLIDE_DECELERATION 6.0、INTERACT_DISTANCE 1.75、HIT_RADIUS 0.95、HIT_MIN_SPEED 0.65、ENEMY_STUN_SECONDS 5.0、HIT_COOLDOWN 0.8、NOISE_RADIUS 5.5、NOISE_INTERVAL 0.35、LANDMINE_TRIGGER_RADIUS 0.95、车体 1.15×1.05×1.3；`MANUAL_LEVEL_CARTS` 为三手工关各定义 2 个车位。
  - `tools/blender/build_environment_kit.py` 新增 `build_cart()`，用 Blender 5.3.1 生成 `assets/models/environment/cart.glb`（86,052 B，`CartMetal` 车架/四轮/推手，`CartWood` 木板车斗与木箱两个网格）；`scripts/game/push_cart.gd` 为 CharacterBody3D（层 4 / 掩码 1，Floating 模式）持有碰撞箱、模型与材质覆盖（金属用 `metal_drum.png`、木用 `crate_wood.png` 三平面材质），实现按住加速/松手减速滑行、撞墙停下并发出噪音、每 0.35s 发出半径 5.5m 滚动噪音、速度 ≥0.65 时撞敌调用 `HitReceiver.deliver` 眩晕 5 秒并发射 `hit_enemy` 信号、`is_moving()` 供地雷检测；不加入敌人视野检测层。
  - `scripts/game/landmine.gd`：`_physics_process` 增加遍历组 `push_cart`，对 `is_moving()` 且距离 ≤0.95m 的推车调用 `_detonate("cart")`。
  - `scripts/game/training_yard.gd`：`_ready` 读取手工关 `extras["carts"]`（随机关已带 `carts` 字段）；新增 `_build_carts()`（实例化 PushCartScript、连接 `hit_enemy`、加入 `_carts`）；`_physics_process` 每帧 `_update_cart_push()`（键盘 `Input.is_action_pressed("interact")` 或 HUD `is_interact_held()` 按住，玩家未躲藏/未眩晕/可操作时找到 `INTERACT_DISTANCE` 内最近推车并传入从玩家指向推车的方向，否则释放）；`_on_interact_requested()` 中若最近推车不比最近可用躲藏柜远，则优先推车不进入柜子；`_on_cart_hit_enemy` 播放 `stun` 音效并显示提示“推车撞晕守卫 5 秒！”；失败/胜利/暂停时 `_stop_cart_pushing()`；新增 `get_carts()`。
  - `scripts/ui/hud.gd`：新增 `_interact_held`、`button_down`/`button_up` 处理器与 `is_interact_held()`，触屏“互动”按钮支持按住推车；桌面提示改为“E 互动/躲藏（按住推车）”。
  - `config/movement_config.gd`：玩家 `COLLISION_MASK` 1 → 5（含层 4 手推车），使玩家可顶住推车；敌人视野射线仍只用层 1，因此推车不挡视线。
  - `config/hazard_config.gd`：`MANUAL_LEVEL_EXTRAS` 三关各新增 `carts` 车位（第一关 (-7.6,0,7.4)/(6.4,0,-2.4)，第二关 (7.9,0,7.5)/(-1.0,0,-4.7)，第三关 (1.8,0,6.2)/(8.0,0,4.5)）；`config/level_spec.gd` 新增 `CART_COUNT_MIN=1/CART_COUNT_MAX=2`；`scripts/game/map_generator.gd` 在 `weapon_reserve` 中预留推车格，武器/弹药之后从 `remaining_cells` 弹出 1–2 格生成 `carts` 并写入返回数据。
  - 字体：新增文案后重跑 `python tools/subset_font.py` → 850 字符 / 718 汉字 / 234,952 B，`export/web_shell.html` 已内嵌子集。
- 验证：Godot `--import` exit 0；`--headless --fixed-fps 60 --quit-after 5 res://scenes/game/training_yard.tscn -- --seed=12345` exit 0（仅既有退出清理警告，无脚本错误）；Web 导出 exit 0，9 个文件合计 37,551,709 B，`GODOT_THREADS_ENABLED=false`；本地临时预览随机地图/第三关截图确认木箱+金属车架推车外观正常（未作为自动试玩/回归测试）。
- 提交与部署：代码与文档提交 `db1ed3d` 已推送 `main`；Actions run `53255793369` 成功（构建 + 部署）。本环境未做浏览器试玩/自动试玩；线上刷新 https://ikun-god.ccwu.cc/?v=05d 后实际试玩验收。

### 2027-01-02 0.5 路灯建模重做（用户反馈“灯建模太丑”，m05469）

- 需求：用户要求优化画质，先把路灯从“细杆 + 小白球”改好，并列举后续画质优化清单。
- 实现：`tools/blender/build_environment_kit.py` 新增 `build_lamp()`（Blender 5.3.1 无界面生成 `assets/models/environment/lamp.glb`）：八角石质底座 + 收口环 + 装饰节锥形灯杆 + 六角灯笼框架（6 根竖肋、上下框、屋顶、宝顶），`LampMetal`/`LampGlass` 两个网格；`training_yard.gd` `_add_lamp()` 改用该 GLB，并按网格名对灯体应用深色拉丝金属材质、对灯罩应用与灯色呼应的自发光材质（灯罩不投射阴影）；点光源池逻辑保持不变。`CREDITS.md` 记录新模型与生成脚本。GLB 节点检查：`LampGlass` 位于 y≈2.06，`LampMetal` 高 2.65 m。
- 验证：Godot `--import` exit 0；无界面启动训练场（seed=12345）exit 0（仅既有退出清理警告，无脚本错误）；Web 导出 exit 0，9 个文件合计 37,498,565 B，`GODOT_THREADS_ENABLED=false`；按用户规则未做浏览器截图/试玩。
- 提交与部署：`c95ba1c`「0.5: 重做路灯模型（石座六角灯笼）」已推送 `main`；GitHub Actions run `53253624408` 构建 + 部署成功。

### 2027-01-02 0.3 通缉 5★ 扩展：4★增援 / 5★全城通缉与撤离点封锁（用户 m05283 批准）

- 需求：用户 2027-01-02 取消难度分级，要求在 0.3 通缉中补齐 5★；最终规则：1★ 10 秒、2★ 18 秒、3★ 28 秒、4★ 40 秒、5★ 10 秒（未被发现时降至 4★ 再按 4★ 40 秒消星）；再次进入追击或持续追捕 4 秒升星；5★ 敌人视野 +20%、速度 +15%、搜索更久更广更快；4★ 生成 2 名增援、5★ 再增至 4 名（全图封顶 8 人），增援从可达巡逻路线优先选离玩家较远的点、共享最后目击位置并搜索；5★ 撤离点暂时封锁，降至 4★ 解除，4★降级倒计时期间再被看到立即恢复 5★；增援通缉清除后撤离；躲藏倒计时 ×2、换装加速接口保留；被抓仍直接失败。
- 实现：
  - `config/wanted_config.gd`：`MAX_STARS=5`、`COUNTDOWN_SECONDS=[10,18,28,40,10]`、`FIVE_STAR_DEESCALATE_TO=4`、搜索时长/扫描角/扫描速度倍率扩到 5 级（时长 `[1,1.6,2.4,3.0,3.6]`、角度 `[1,1.35,1.7,1.85,2.0]`、速度 `[1,1.15,1.3,1.4,1.5]`）、`REINFORCEMENTS_AT_FOUR_STARS=2`、`REINFORCEMENTS_AT_FIVE_STARS=4`、`MAX_TOTAL_ENEMIES=8`、增援距离阈值 7.0/4.0/1.4、5★ 敌人视野倍率 1.2/速度倍率 1.15、`EXTRACTION_LOCK_STAR=5` 与 5★ 星色/增援色。
  - `scripts/core/alert_manager.gd`：5★ 倒计时归零先降至 4★ 并保持 40 秒倒计时，记录 `_deescalated_from_five`；4★降级期间再次被看到立即恢复 5★；新增 `get_enemy_vision_multiplier()`、`get_enemy_speed_multiplier()`、`is_extraction_locked()`、`is_five_star_deescalated()`；星数封顶 5。
  - `scripts/enemy/enemy.gd`：视野距离/警觉上涨/视野扇射线使用有效视距（5★ ×1.2）；移动速度乘 5★ ×1.15；新增增援标记（头顶红色 Label3D“增援”）、`set_reinforcement()/is_reinforcement()/refresh_vision_visuals_now()`；`configure()` 重置增援状态。
  - `scripts/game/extraction_zone.gd`：新增 `set_locked()/is_locked()`，封锁时红色+高发光+标签“撤离点（封锁）”。
  - `scripts/ui/hud.gd`：5★ 星级显示/倒计时“N 秒后降至 4★”、全城通缉红色；调试行显示增援人数、撤离点封锁；面板宽度 460。
  - `scripts/game/training_yard.gd`：5★ 封锁撤离点并阻止胜利，提示“撤离点封锁中：通缉降至 4★ 后才能撤离”；目标提示在封锁时显示“甩开通缉，等待撤离点解除封锁”；`_on_wanted_level_changed()` 负责升级/降级音效、封锁状态、增援生成/清理与消息提示（全城通缉/降 4★ 解封/4★ 增援/已摆脱通缉）；增援从 `_level["enemies"]` 巡逻路线旋转取可达候选、排除距玩家<4m、优先≥7m 且按玩家距离降序、距现有敌人≥1.4m；4★生成 2 名、5★补至 4 名且全图封顶 8 名；增援立即 `order_search(shared, wanted>=3)`；`_remove_reinforcements()` 消星清除。
  - 字体重新裁剪：837 字符/705 汉字/231,500 B；新增文案已包含。
- 验证：`--headless --import` exit 0；主菜单 `--headless --quit-after 4` 与训练场 `-- --seed=12345 --quit-after 4` 均 exit 0（仅既有退出清理警告，无脚本错误）；按用户规则未写/未跑冒烟测试，未在浏览器实际试玩 5★ 流程。
- 文档：`ROADMAP.md` 顶部与 0.3 清单更新为 1–5★、移除难度分级条目；`PROGRESS.md` 更新当前状态/下一步并新增本节。
- 提交与部署：代码/文档/字体提交 `4a937ea`「0.3: 扩展通缉至5星（4★增援、5★全城通缉与撤离点封锁）」已推送 `main`；GitHub Actions run `53252483361`（build + deploy）全部 success；正式入口 https://ikun-god.ccwu.cc/ 已更新（如仍见旧版请强制刷新或加 `?v=05c`）。待用户试玩 5★ 流程确认。

### 2027-01-02 0.5 流畅度修复：卡顿回退与地雷爆炸过渡（用户反馈）

- 用户反馈（m05126）：设备实际很好但老是卡顿一下，上一轮帧率优化后好像更卡；被地雷炸的过渡生硬、且一炸就卡，要求做流畅过渡。
- 卡顿回退修复：`scripts/game/training_yard.gd` 路灯不再切换 `OmniLight3D.visible`（疑似触发光照列表/着色器重建造成顿挫），改为常驻固定灯池——高画质 3 盏、低画质 2 盏，按与玩家的距离手动选最近灯位并更新位置/颜色/能量/范围，其余槽位能量置 0；每 0.25s 更新一次，全部保持可见。
- 地雷爆炸流畅过渡：`scripts/game/landmine.gd` 不再每次爆炸运行时创建球体网格/材质/Tween，只发出爆炸信号；`training_yard.gd` 加载时创建并预热 2 帧的 `ExplosionFlash` 网格与缓存材质，爆炸时复用：0.42s 平滑放大（`LANDMINE_BLAST_RADIUS*1.15`）并淡出；`hud.gd` 新增全屏暖色闪光 `flash_screen()`、事件提示每帧淡入/淡出；`iso_camera_rig.gd` 新增衰减式相机震动 `add_shake(0.22, 0.42)`；`audio_manager.gd` 启动时预加载全部音效与音乐，避免首次爆炸/播放时加载造成的尖峰。
- 顺手修复：`training_yard._build_landmines()` 兼容手工关 `landmines` 的 `Vector3` 数据（之前 `_build_landmines` 报 `Trying to assign value of type 'Vector3' to a variable of type 'Dictionary'` 并中断手工关初始化）。
- 验证：`python tools/subset_font.py`（827 字符/695 汉字/228,876 B）；`--headless --import` exit 0；新增临时无界面脚本 `build/check_fx.gd` 输出 `FX_CHECK_OK exploded=true lamps=3 all_visible=true`（exit 0，无 SCRIPT ERROR，仅退出时资源清理警告）；随机图种子 12345 无界面启动 exit 0；Web 导出 exit 0，9 个文件合计 37,461,725 B（`index.html` 320,267 B、`index.pck` 4,796,912 B、`index.wasm` 32,012,415 B；线程支持关闭）。未做浏览器实测/完整自动试玩，待用户试玩确认卡顿与爆炸过渡手感。
- 提交与部署：`44c0b66`（0.5: 修复灯光频闪卡顿并平滑地雷爆炸过渡，10 files changed, 219 insertions(+), 74 deletions(-)）已推送；Actions run `53248575165`（build + deploy）success；文档提交见下一条提交。

### 2027-01-02 0.5 性能优化：帧率（用户 m04861“优化帧率”）

- 需求：用户要求优化帧率（此前 PC 与手机上偶发卡顿）；不改变玩法，保持高低画质规格（低画质仍关阴影与泛光）；按既有规则不做完整自动试玩，只做必要导入/启动/导出与本地随机地图一次实测。
- 实现：
  - 点光源：`scripts/game/landmine.gd`、`scripts/items/item_base.gd`、`scripts/game/target_item.gd`、`scripts/game/extraction_zone.gd` 不再创建 OmniLight3D（保留自发光材质与泛光），地雷 LED 只在闪烁状态翻转时更新自发光；路灯只启用离玩家最近的 3 盏（高画质，26m 内）/2 盏（低画质，18m 内），每 0.25s 重新筛选（`config/level_config.gd` 新增 `LAMP_MAX_VISIBLE_HIGH/LOW`、`LAMP_ACTIVE_DISTANCE_HIGH/LOW`、`LAMP_CULL_INTERVAL`；`scripts/game/training_yard.gd` 新增 `_process`/`_update_lamp_culling`，`apply_quality` 时刷新）。
  - 阴影：`project.godot` 方向光阴影贴图 2048→1024（mobile 1024→512）；`config/level_config.gd` `SUN_SHADOW_MAX_DISTANCE` 60→42。
  - 敌人视野：`config/enemy_config.gd` `VISION_UPDATE_INTERVAL` 0.18→0.22，新增 `VISION_PHASE_STEP=0.055`；`scripts/enemy/enemy.gd` 新增 `set_vision_phase_offset`，用 `_vision_phase` 重置刷新计时；`training_yard.gd` 生成敌人时按序号错开刷新相位。
  - 墙体/地面：`training_yard.gd` 合并墙网格新增按面投影 UV（`_append_mesh_quad`/`_add_wall_surface`/`_wall_uv`），墙体材质改为非三平面（`_get_textured_material` 增加 `triplanar` 参数，墙体传 false）；随机关地面矩形合并为单个 ArrayMesh + 单个 ShaderMaterial，顶点色区分房间色（`assets/materials/floor_grid.gdshader` 新增 `use_vertex_color`），减少 draw call 与材质切换。
- 验证与性能数据（硬件 GPU 无头 Chrome 1262×568，随机大地图，rAF 采样）：
  - 改前：avg 20.41ms / p50 15 / p95 49.9 / p99 90 / max 520ms / over50 12（6s，294 帧）。
  - 第一阶段（点光源 + 阴影贴图/距离 + 视野相位）：avg 13.87 / p50 10 / p95 35 / p99 70.1 / max 95 / over50 12（6s，433 帧）。
  - 第二阶段（再加墙体 UV 非三平面 + 地面合并）：avg 10.71 / p50 10 / p95 30 / p99 50 / max 69.9 / over50 5（6s，561 帧）。
  - `godot --headless --import` exit 0；`res://scenes/game/training_yard.tscn -- --seed=12345` 无界面启动 exit 0；Web 导出 exit 0，9 个文件合计 37,450,589 B（`index.pck` 4,790,800 B、`index.html` 315,243 B、`index.wasm` 32,012,415 B、`index.js` 282,807 B），`GODOT_THREADS_ENABLED=false`。未做完整自动试玩；本地浏览器仅打开随机地图截图/测帧。
- 提交与部署：提交 `49b433e`（0.5: 帧率优化（点光源裁剪、阴影/贴图负担与视野刷新错峰））已推送 `main`；GitHub Actions run `53245686263` 的 build 与 deploy 全部 success（完成时间 2027-01-02 04:04:43Z），线上入口 https://ikun-god.ccwu.cc/ 已更新。实际流畅度与手机表现待用户试玩确认。

### 2027-01-02 0.5 统一音效、音量与静音设置（用户 m04631 批准先做声音）

- 需求：用户 2027-01-02 批准下一步先做声音系统与音效；要求统一声音事件系统、提供音量/静音设置；沿用用户规则：不做自动冒烟/试玩测试，只做必要导入、启动、导出检查并上线，由用户实际试听/试玩反馈。
- 实现：
  - 原创音频资产：新增 `tools/generate_audio.py`（Python + NumPy，固定种子程序合成，单声道 16-bit 22050 Hz，CC0 项目原创）。生成 23 个短音效到 `assets/audio/sfx/`：`footstep_walk/footstep_sprint/footstep_crouch/suspicious/discovered/chase/search/wanted_up/wanted_clear/taser/pistol/explosion/stone_throw/stone_land/pickup/pickup_equipment/hide/unhide/stun/target_collected/victory/defeat/ui_click.wav`，以及 `assets/audio/music/music_menu.wav`、`music_game.wav`（各 20 秒循环）。
  - 配置：新增 `config/audio_config.gd`（设置存 `user://settings.cfg` 的 `audio` 段；默认音量 0.75；循环档位 0/0.25/0.5/0.75/1.0；音效表含 path/volume_db/pitch_jitter；音乐音量 menu −12 dB、game −15 dB；`load_volume/save_volume/get_next_volume/get_volume_label`）。
  - 统一播放：新增 `scripts/core/audio_manager.gd`，注册为 autoload `AudioManager`；12 路 SFX 播放器池、随机音高抖动、资源缓存、背景音乐循环播放（`play_music("menu"/"game")`、同曲不重启、`stop_music`）、Master 总线音量/静音（`set_volume/cycle_volume/toggle_mute`）、`mute_audio`（M 键）响应；监听 `SoundEvents.noise_emitted`，把玩家脚步声（按移动模式）与石子落地自动映射为音效。
  - 输入/菜单：`scripts/core/input_setup.gd` 新增 `mute_audio`（M）；`scripts/main.gd` 预加载 InputSetup，进入主菜单播 `menu` 音乐；新增“音量”按钮（260×56，插在画质按钮下），点击循环 0/25/50/75/100% 并持久化，播 UI 点击音，提供 `get_volume_button()`；主菜单标题改为“潜行 · 0.5 打磨”，`scenes/main.tscn` 的 VBox 间距由 32 改为 20 以适配新增按钮不裁切。
  - HUD/场景事件：`scripts/ui/hud.gd` 各触屏/菜单按钮按下时播 `ui_click`，键鼠提示加入“M 静音”；`scripts/game/training_yard.gd` 进入关卡播 `game` 音乐，接入 `AlertManager.wanted_level_changed`（升星 wanted_up / 归零 wanted_clear）、敌人 `state_changed`（SUSPICIOUS→suspicious、DISCOVERED→discovered、CHASE→chase、SEARCH→search）、玩家 `hidden_changed`（hide/unhide）、`stunned_changed`（stun）、`taser_used`（taser）、`pistol_fired`（pistol）、`landmine.exploded`（explosion）、`throw_requested`（stone_throw）、石头/装备拾取（pickup/pickup_equipment）、目标收集（target_collected）、胜利/失败（victory/defeat 并停止音乐）、ESC/重开/回菜单/下一关（ui_click）。
  - 字体：新增中文/符号文字后重跑 `tools/subset_font.py`，子集 812 字符 / 680 汉字 / 225,108 B，已内嵌到 `export/web_shell.html`。
- 验证：Godot `--headless --import` 退出码 0；`res://scenes/main.tscn` 与 `res://scenes/game/training_yard.tscn -- --seed=12345` 无界面启动退出码 0（stderr 有 headless 音频退出提示 `WARNING: 2 ObjectDB instances were leaked at exit` / `ERROR: 1 resources still in use at exit`，已试加 `_exit_tree` 清理仍未消除，退出码正常，浏览器与导出不受影响）；Web 导出退出码 0，9 个文件合计 **37,448,685 B**（`index.html` 315,243 B、`index.pck` 4,788,896 B、`index.wasm` 32,012,415 B、`index.js` 282,807 B 等，`GODOT_THREADS_ENABLED=false`）；本地无头 Chrome 预览（1262×568）确认主菜单新增“音量：75%”按钮、整体不裁切，点击后变为“音量：100%”，音量循环生效（`assets/audio` 已入 Web 构建）。未做自动冒烟/完整试玩；实际音色、强弱与各事件触发音量待用户试听反馈。
- 文档/部署：更新 `CREDITS.md` 音效/音乐章节（均为项目原创 CC0，生成脚本与用途清单）、`ROADMAP.md` 顶部与 0.5 音效项、`PROGRESS.md` 当前状态与本记录；代码与文档提交并推送 `main`（`792714c`）；GitHub Actions run `53241899422` 成功；线上 `https://ikun-god.ccwu.cc/` 返回 200，Pages 源站 `index.html` 315,243 B（Last-Modified 2027-01-02 03:27:15 GMT）与本次导出大小一致，待用户试听音效并反馈。

### 2027-01-02 0.5 模型与贴图第二轮：门洞并入墙体 + 参考图材质重做（用户反馈）

- 需求：用户反馈随机地图门洞/横梁连接处仍能看到接缝（“接缝处什么时候搞成一体化，太难受了”），并认为第一批材质不好看，给出参考图（暖灰石砌建筑、石质压顶/立柱、石拱大门、深色石板地面、木箱、钢桶、柜子等博物馆式场景），表示“地图你改改搞个大门也行，反正不要有连接问题”。本轮目标：彻底消除门洞/门楣与墙体的连接问题，材质向参考图方向重做；独立石拱大门暂未加入（门洞升级为墙体内置石质门洞，后续如需可再加）。
- 根因：此前门洞由独立 `beveled_beam.glb` 门柱/门楣 + 深色金属贴图叠加在合并墙体之外，门楣/门柱与墙顶、墙面属于不同网格且材质割裂，连接处仍显得分段；第一批材质偏金属板风格、墙偏亮偏蓝，地面贴图基底偏暗几乎不可见。
- 实现：
  - `scripts/game/training_yard.gd`：`_build_merged_wall_mesh` 重写为 3D 轴对齐盒体并集体素网格——墙体盒（y 0..height）与门洞上方门楣盒（y 2.05..height）一起做 x/z/y 坐标压缩，仅生成外露面；竖直面按高度分为踢脚带（y<.28）、石材面、压顶带（y≥height-.30），顶面为浅石压顶材质，门楣底面为石材；墙顶、门楣、门洞侧壁共享同一批顶点，无重复面/共面重叠/接缝。新增常量 WALL_PLINTH_HEIGHT=.28、WALL_CAP_BAND_HEIGHT=.30、WALL_DOOR_OPENING_HEIGHT=2.05；删除旧独立门框相关死代码（`_add_doorway`、`_get_doorway_clear_segments`、`_wall_list_to_rects`、`_add_box_wall`、`_get_wall_material`）及 `Doorways` 节点构建。墙石材/压顶/踢脚配色与贴图：stone `Color(0.62,0.61,0.59).lerp(color,0.10)`（外墙再暗 10%），cap `Color(0.80,0.79,0.76)`，plinth `Color(0.34,0.35,0.38)`；贴图 wall_panel/wall_top，材质不接收阴影；木箱/屏障/油桶/躲藏柜三平面贴图参数适配新贴图。
  - `tools/generate_textures.py`：重写为参考图风格——`wall_panel.png` 暖灰石砌错缝大块、`wall_top.png` 浅石压顶石缝、`floor_tiles.png` 深蓝灰石板 2×2 板缝/磨损、`crate_wood.png` 暖棕横向木板/钉头、`metal_drum.png` 拉丝钢+锈迹、`metal_door.png` 双开钢门/横档/铆钉；仍为 6 张 512×512 原创 CC0；使用内置 Python（numpy 2.3.5 + Pillow 12.3.0）生成成功。
  - `assets/materials/floor_grid.gdshader`：贴图强度 .78、纹理增益 1.7、网格混色 line*.32、粗糙度随贴图变化；`config/level_config.gd`/`config/level_spec.gd`：地面基色与房间色、墙色、太阳/环境/雾/泛光参数整体调至参考风格（暖灰石+深石板+暖色点光）；`scripts/game/hiding_cabinet.gd` 材质同步。
- 验证（按用户要求不做自动试玩/冒烟，仅必要构建与外观检查）：
  - 贴图生成成功：6 张 PNG（512×512）重新写入 `assets/textures/`。
  - `godot --headless --path . --quit-after 3 res://scenes/game/training_yard.tscn -- --seed=12345` exit 0；Web 导出 exit 0：9 文件合计 36,946,053 B（`index.html` 307,723、`index.pck` 4,293,784、`index.wasm` 32,012,415、`index.js` 282,807 等），`GODOT_THREADS_ENABLED=false`。
  - 本地 Chrome 预览（Python 8782 + 无头 Chrome 9252，截图 `build/final-menu.png`、`build/final-random.png`、`build/final-random2.png`、`build/mat3-door-zoom.png`、`build/mat3-level1.png` 等，不入库）：门洞为墙体内置石质门洞，墙顶/压顶带/门楣/门洞侧壁连续无缝，未再出现深色叠加门框或连接处闪烁；墙面暖灰石砌块、深色石板地面、木箱/钢桶/柜子材质与参考图方向一致；手工第一关与随机地图均显示正常。
- 提交与部署：提交 `6eb6789`「0.5: 门洞并入墙体网格并按参考重做石砌/石板材质」已推送 `main`；GitHub Actions 运行 `53238870122` 的 build 与 deploy 全部 success，正式入口 `https://ikun-god.ccwu.cc/` 已更新（如仍见旧版请强刷或加 `?v=05b`）。待用户试玩验收。

### 2027-01-02 0.5 模型与贴图升级第一批（用户指定优先；不做新手引导）

- 需求：用户确认 0.5 先做模型贴图升级，并明确“新手引导没必要”；本轮不做玩法数值改动、不做新手引导、不做自动冒烟测试，由用户试玩验收。
- 实现：
  - 新增 `tools/generate_textures.py`（NumPy + Pillow，确定性种子）：生成 6 张原创 512×512 CC0 贴图到 `assets/textures/`：`floor_tiles.png`（2×2 地面板缝/污渍/划痕）、`wall_panel.png`（金属板缝/铆钉/竖渍）、`wall_top.png`（顶板压纹）、`crate_wood.png`（木板/钉头）、`metal_drum.png`（金属拉丝/锈迹）、`metal_door.png`（对开门缝/横档/铆钉）。
  - 新增 `tools/blender/build_environment_kit.py`（Blender 5.3.1 无界面）：生成 `assets/models/environment/crate.glb`（带板条/垫木/倒角木箱，底面原点）、`barrel.glb`（带箍/肋环/桶盖/小口油桶，底面原点）、`beveled_beam.glb`（中心原点倒角单元）；碰撞体仍由 Godot 关卡/生成器按原尺寸创建。
  - `assets/materials/floor_grid.gdshader`：增加 `floor_texture`（重复 + 线性 mipmap 各向异性）、`texture_scale=1/3`、`texture_strength=.55`，base_color 与纹理混色后叠加网格线；手工关与随机关地面均传入 `floor_tiles.png`。
  - `scripts/game/training_yard.gd`：新增三组预加载 GLB 与 5 张贴图预加载；新增 `_get_textured_material()`（三平面世界坐标 UV、albedo 着色、粗糙度/金属度、可选不接收阴影）与 `_spawn_model()/_apply_model_material()/_disable_model_shadows()`；合并墙体 side/top 表面改用墙板/墙顶贴图材质（仍不接收阴影）；门柱/门楣改用 `beveled_beam.glb` + 金属顶板贴图；`_add_box_prop` 按颜色区分木色（`crate.glb` + 木纹贴图）与金属屏障/立柱（`beveled_beam.glb` + 墙板贴图），碰撞盒保持原尺寸；`_add_barrel` 改用 `barrel.glb` + 金属桶贴图与圆柱碰撞。
  - `scripts/game/hiding_cabinet.gd`：柜体/门/把手材质接入 `wall_panel.png`、`metal_door.png`、`metal_drum.png` 三平面贴图。
  - 文档：`ROADMAP.md` 增加 0.5 模型贴图升级项并标注新手引导取消；`CREDITS.md` 记录原创 CC0 贴图/模型及生成脚本；新增 `licenses/Project-Generated-CC0.txt`。
- 验证（按用户要求仅做必要导入/导出与外观确认，不跑冒烟测试）：
  - `godot --headless --path . --import` 退出码 0（含新 GLB/PNG 导入）。
  - `godot --headless --path . --quit-after 5 res://scenes/main.tscn` 退出码 0；`godot --headless --fixed-fps 60 --path . --quit-after 5 res://scenes/game/training_yard.tscn -- --seed=12345` 退出码 0。
  - Web 导出退出码 0：9 个文件合计 36,890,725 B（`index.html` 307,723 B、`index.pck` 4,238,456 B、`index.wasm` 32,012,415 B、`index.js` 282,807 B）；`GODOT_THREADS_ENABLED=false`。
  - 本地 Chrome 打开主菜单动态背景与随机大地图，截图确认墙体/地面/木箱/油桶/门框/躲藏柜已换用新贴图与模型（截图 `build/kit-menu.png`、`build/kit-random.png`，不入库）；未做自动试玩与性能复测。
- 提交与部署：提交 `d53ea9e`「0.5: 模型与贴图升级第一批（原创贴图/Blender木箱油桶/墙体地面材质）」已推送 `main`；GitHub Actions 运行 `53235542812` 的 build 与 deploy 全部 success，线上正式入口 `https://ikun-god.ccwu.cc/`（如仍见旧版可加 `?v=05` 或强制刷新）。待用户试玩验收。

### 2027-01-02 0.4 后续：主菜单动态背景（方案 A）+ 难度方案 2（加地雷/加敌人）

- 需求：用户选择方案 A（2D 着色器动态背景：流动深色渐变/透视网格/斜向扫描光带/漂浮微粒，资源占用低、手机稳定；高画质播放动画，低画质可选静止）与难度方案 2（随机地图地雷 8–12 颗且优先关键路线；手工三关地雷每关 3→6；随机图基础敌人 4–5 名，巡逻更常经过关键路线，加强巡逻事件后最多 6 名）。用户说明本次不需要助手自测。
- 实现：
  - 新增 `assets/materials/menu_background.gdshader`（canvas_item，纯数学函数无贴图，speed/animate/intensity 及配色/强度 uniform）。
  - `scenes/main.tscn` 在 UI 最底层新增全屏 `MenuBackground` ColorRect（忽略鼠标）；`scripts/main.gd` 新增 `_apply_menu_background()`：高画质 animate=1.0/intensity=1.0，低画质 animate=0.0/intensity=0.75；在 `_ready()` 与 `_on_quality_pressed()` 调用。
  - `config/level_spec.gd`：MIN_ENEMIES=4、BASE_MAX_ENEMIES=5、MAX_ENEMIES=6；KEY_ROUTE_PATROL_FORCED_COUNT=1、KEY_ROUTE_PATROL_CHANCE=0.65；LANDMINE_COUNT_MIN/MAX=8/12、LANDMINE_KEY_ROUTE_CHANCE=0.70。
  - `config/hazard_config.gd`：三关手工地雷各 3→6 颗（新增坐标已按关卡静态避让墙体/箱子/桶/柜/石/灯）。
  - `scripts/game/map_generator.gd`：生成早期统一收集 `key_route_cells`（出生→目标→撤离）；敌人巡逻第 1 名强制选关键路线点（`_pick_key_route_cell`），其余 65% 概率偏向关键路线；新增 `mine_blocked_cells` 标记出生/目标/撤离点与之后放置的掩体/柜/灯/石；地雷候选分为关键路线候选（70% 概率优先）与其他空格候选；允许门洞、敌人巡逻/起始格布雷（地雷只由玩家/石子触发，敌人踩不爆，爆炸可波及敌人）；地雷与武器/弹药拾取点仍从剩余格选取，确保随机地图地雷数达到目标下限。
- 验证（遵循用户“不自测”，只做必要生成检查与导出构建）：
  - 临时检查脚本 `build/check_gen_update.gd`（不入库）对种子 1–120 生成检查：`GEN_CHECK OK seeds=120 avg_mines=9.84 avg_enemies=4.85`，地雷全部 8–12、敌人全部 4–6，退出码 0。
  - `godot --headless --path . --import` 退出码 0；`godot --headless --path . --quit-after 3 res://scenes/main.tscn` 退出码 0（无脚本/场景加载报错）。
  - Web 导出 `godot --headless --path . --export-release "Web" build/web/index.html` 退出码 0：9 个文件，`index.html` 307,723 B、`index.pck` 3,200,300 B、`index.wasm` 32,012,415 B、`index.js` 282,807 B；`GODOT_THREADS_ENABLED=false`；本地 Chrome 截图确认主菜单动态背景渲染正常（`build/menu-bg-live.png`，不入库）；未做游戏内自动试玩与冒烟测试，待用户试玩验收。
- 提交与部署：提交 `d2b348b`「0.4: 主菜单动态背景与难度提升（更多地雷/敌人/关键路线巡逻）」已推送 `main`；GitHub Actions 运行 `53233713069` 的 build 与 deploy 全部 success，线上正式入口 `https://ikun-god.ccwu.cc/`（如仍看到旧版请强制刷新或加 `?v=048`）。未进行线上自动试玩，具体手感与难度待用户试玩验收。

### 2027-01-02 0.4 后续：Web 启动加载页/加载动画（用户要求）

- 需求：用户反馈当前 Web 启动时是 Godot 默认画面、显得廉价，要求写加载动画；同时反馈地雷偏少、仍容易通关（难度方案待确认后再改数值）；询问主菜单（图一）是否可加动态背景，并说明先问、别生成，因此本轮未做动态背景、未改地雷/难度配置。
- 实现：
  - 新增 `export/web_shell.html`：自定义 Web 导出 HTML 外壳，替换默认加载页。暗色潜行主题：动态光晕、透视网格、扫描线、环形扫描+菱形核心动画、标题“潜行 / TACTICAL INFILTRATION”、进度条与百分比、阶段文案（正在潜入现场/正在搬运装备/正在部署现场/即将进入）、4 条轮换提示、缺少浏览器特性或加载失败提示、加载完成后遮罩淡出；纯 CSS + 内联 JS，无外部图片/字体请求；处理横屏、小屏高度、safe-area 与 `prefers-reduced-motion`。
  - `export_presets.cfg`：`html/custom_html_shell="res://export/web_shell.html"`；保持 `variant/thread_support=false`。
  - `tools/subset_font.py`：扫描后缀加入 `.html`，并在裁剪后把 `assets/fonts/NotoSansSC-Subset.otf` 以 base64 自动内嵌到 `export/web_shell.html` 的 `/*__LOADING_FONT_START__*/…/*__LOADING_FONT_END__*/` 之间，保证引擎启动前加载页中文不依赖系统字体（内嵌字体家族名 `QxSubset`）。
- 验证（遵循用户“不自测”要求，仅做必要构建/外观检查）：
  - `python tools/subset_font.py` exit 0：789 字符（657 汉字），`assets/fonts/NotoSansSC-Subset.otf` 219,468 B；加载页非 ASCII 字符缺字 0。
  - Godot `--headless --import` exit 0；`--headless --export-release "Web" build/web/index.html` exit 0；`build/web/index.html` 307,723 B（含内嵌字体），`index.pck` 3,193,720 B，`GODOT_PLACEHOLDER` 无残留。
  - 本地 Chrome 无头截图 `build/loading-screen-2.png` 确认加载页排版、内嵌中文字体与动画正常；未做游戏内自动试玩。
- 提交与部署：提交 `e8d4e0f`「新增 Web 启动加载动画（自定义加载页与内嵌中文字体）」已推送 `main`；GitHub Actions 运行 `53230137463` 的 build 与 deploy 全部 success，已在线上生效（如仍看到 Godot 默认加载页请强刷或加 `?v=load`）。

### 2027-01-02 0.4 道具与武器（已实现并本地导出，待提交上线与用户试玩验收）

- 范围：电击器、消音手枪、有限弹药、体力条、地雷（眩晕 + 升星 + 引敌）、通用受击接口、可扩展道具基类；随机地图扩大至 60m×48m（20×16 格）、6–8 个房间、3–4 名基础敌人（加强巡逻事件最多 5 名）、更多掩体/柜子/石子/灯；三关手工关同步加入地雷与武器弹药拾取。按用户 2027-01-02 指示，本轮不新增/运行冒烟测试，由用户试玩验收。
- 新增文件：
  - `config/equipment_config.gd`：电击器初始 3 次、射程 2.0m、半角 24°、眩晕 4.0s、冷却 1.0s；消音手枪拾取 4 发、弹药包 +2、上限 10 发、射程 9.0m、最大显示距离 12.0m、冷却 0.55s、噪音半径 7.0m；拾取半径 1.05m。
  - `config/hazard_config.gd`：地雷触发半径 0.7m、石子触发 0.45m、布设延迟 0.35s、闪烁间隔 0.9s、玩家眩晕 2.0s、敌人眩晕 3.5s、噪音半径 14.0m、引爆通缉 +1 星。
  - `scripts/core/hit_receiver.gd`：通用受击接口 `HitReceiver.deliver(target, hit)` / `apply(...)`。
  - `scripts/items/item_base.gd`、`scripts/items/equipment_pickup.gd`：道具基类与拾取物（电击器 / 手枪 / 弹药）。
  - `scripts/game/landmine.gd`：可见闪烁地雷，玩家或石子触发后延迟引爆，范围眩晕、发出噪音，并给通缉 +1 星；被引爆后留在原地（延迟 12.0s 移除）。
- 修改文件：
  - `config/movement_config.gd`：体力参数（最大 100、奔跑消耗 18/s、停止奔跑 0.9s 后恢复 13/s、冲刺需体力 ≥12、站立恢复 ×1.35、蹲下恢复 ×1.1）与 `SPRINT_LOCKOUT_SECONDS` 0.4s。
  - `config/level_spec.gd` / `scripts/game/map_generator.gd`：随机地图扩大到 20×16 格（60×48m）、房间 6–8、基础敌人 3–4（加强巡逻最多 5）、柜 3–5、石头 5–9、灯 5–7、地雷 3–5、手枪掉落 1、弹药包 1–2；生成结果包含武器/弹药拾取点与地雷点。
  - `scripts/player/player.gd`：体力、眩晕与行动锁定、电击器（`use_taser`/`can_use_taser`）、消音手枪（`fire_pistol`/`can_fire_pistol`）、道具切换（`select_item`）、`apply_stun`、`apply_hit`、`give_pistol`/`add_pistol_ammo` 等；新增 `stamina_changed`、`stunned_changed`、`equipment_changed`、`taser_used`、`pistol_fired` 信号。
  - `scripts/enemy/enemy.gd`：`apply_stun`、`apply_hit`（击倒/脱战）、`is_stunned`/`is_defeated`/`get_stun_remaining`；眩晕时停止 AI、隐藏视野/UI、禁用视线与噪音响应；兼容共享搜索与奔跑动画切换。
  - `scripts/core/alert_manager.gd`：新增 `add_wanted_stars(stars, position)`（地雷/手枪升星入口）。
  - `scripts/game/training_yard.gd`：布置地雷与武器/弹药拾取；接收玩家 `taser_used`/`pistol_fired` 信号生成电击/枪口/弹道效果与噪音；处理地雷引爆与敌人受击；查询接口 `get_landmines()`/`get_equipment_pickups()`；随机关与三手工关均生效。
  - `scripts/game/stone_projectile.gd`：加入 `stone_projectile` 组，记录飞行状态与落地信号（用于引爆地雷）。
  - `scripts/ui/hud.gd`：顶部体力条/数值；消息提示；道具行（电击次数 / 手枪弹药）；触屏按钮区新增电击/手枪并改为 3 列布局；F/R 键位提示；通缉面板与状态文案更新；抓捕进度与提示条位置调整。
  - `scripts/main.gd` / `scenes/main.tscn`：标题“潜行 · 0.4 道具与武器”，状态文案“阶段 0.4：电击器 · 消音手枪 · 体力 · 地雷”。
  - `config/input_setup.gd`：新增 `use_taser`（F）、`fire_pistol`（R）、`select_item_1`（1）、`select_item_2`（2）。
  - 字体：`tools/subset_font.py` 重新裁剪为 774 字符 / 642 汉字，`assets/fonts/NotoSansSC-Subset.otf` 215,308 B。
  - 清理：删除 `tools/smoke_test.gd`（按用户要求不再保留/运行冒烟测试）。
- 检查结果（按要求仅做必要检查）：
  - `python tools/subset_font.py` exit 0。
  - `godot --headless --path F:\QX --import` exit 0 后修复 `scripts/player/player.gd:202` 解析错误（`Expected indented block after "if" block`，体力/噪音函数缩进与 match 块恢复），修复后导入与启动均通过。
  - 无界面启动 `godot --headless --fixed-fps 60 --path F:\QX --quit-after 5 res://scenes/game/training_yard.tscn -- --seed=12345` exit 0。
  - Web 导出 `godot --headless --path F:\QX --export-release "Web" build/web/index.html` exit 0：10 个文件合计 35,544,216 B，`index.html` 中 `GODOT_THREADS_ENABLED=false`（移除误复制进 build/web 的字体后重新统计）。
  - **未做**冒烟/自动试玩/线上试玩（按用户本轮要求）；0.4 手感、体力、武器、地雷与手机触控待用户试玩验收。
- 提交与部署：提交 `2cae439`「0.4: 道具与武器、体力、地雷与扩大随机地图」已推送 `main`；GitHub Actions 运行 `53228359787` 的 build 与 deploy 全部 success，线上正式入口 `https://ikun-god.ccwu.cc/`（如仍看到旧版请强刷或加 `?v=04`）。未进行线上自动试玩，具体玩法/触控体验待用户试玩验收。

### 2027-01-02 0.3 后续修复：随机地图门楣接缝闪烁 + Web 卡顿优化（用户反馈）

- 用户反馈（含截图）：闪烁不在墙角，而在“深色横梁（门楣）与墙面连接处”；PC 与手机都会偶尔卡顿，要求从代码层排查优化；本轮获得实测许可。
- 闪烁根因与修复：
  - 根因：随机地图门洞宽 3 米，门框按整宽生成；墙体合并网格中的垂直墙会伸入门洞边缘线约半个墙厚（0.25 米），其顶面与门楣顶面同在高度 2.6 米并在门洞两侧形成共面重叠，产生斜纹闪烁。
  - `scripts/game/training_yard.gd`：新增 `_wall_list_to_rects()`、`_get_doorway_clear_segments()`；`_add_doorway(parent, name, data, span_start, span_end)` 只按净空段生成门柱与门楣；随机地图的净空段按 `_expand_wall_rects_for_corners()` 扩张后的墙矩形计算，手工关卡用完整跨度；`_build_walls()` 为随机地图计算 `generated_wall_rects`。
  - 验证：`build/check_door_frames.gd` 对种子 1–60 检查，结果 `overlaps=0, frames=1347, blocked_doors=0`；本地浏览器截图 `build/fix3-random.png`、`build/fix3-door-zoom.png` 可见门楣与墙体接缝无重叠闪烁。
- 卡顿优化（代码层）：
  - `scripts/enemy/enemy.gd`：视野扇面改为预分配 `ArrayMesh` + `surface_update_vertex_region()` 原地更新（不再每 0.18 秒 `clear_surfaces()` + `add_surface_from_arrays()`）；复用 `PhysicsRayQueryParameters3D`（`_sight_query` / `_vision_query` 与 exclude 数组），不再每帧、每射线创建；调试射线只在 `debug_visible` 时重建；`configure()` 重置查询与视锥材质缓存。
  - `scripts/core/alert_manager.gd`：移除每物理帧创建临时 `seen_ids` 字典；`_get_valid_enemies()` 在无失效敌人时不重建数组；`unregister_enemy()` 同步清理 `_enemy_was_chasing`。
  - `scripts/ui/hud.gd`：缓存触屏能力 `_touch_supported`；通缉面板只在星级/文本/颜色/显隐变化时更新 Label 与主题颜色；保留 10Hz 刷新节流和按需文本刷新。
  - `project.godot`：新增 `application/run/max_fps=60`（原生稳定 60 帧；Web 端浏览器按自身 VSync 调度，不保证该上限生效）。
- 实测结果：
  - 原生 Godot 4.8 / RTX 4060 / Compatibility：`build/native_stats.gd` 随机地图固定 60 帧下 frames=361、avg=16.67ms、p95=17.00ms、p99=18.06ms、max=20.15ms；draw_calls=110、primitives=16127、objects=201、nodes=294，说明场景本身开销不高，原生可稳定 60 帧。
  - 硬件加速无头 Chrome（ANGLE/D3D11 RTX 4060）随机地图 12 秒：avg≈9.7ms、p50=5ms、p95=25.1ms、p99=85ms，仍有少量浏览器侧帧间隔尖峰。对照实验：禁用视野刷新、低画质、甚至无敌人时仍有尖峰；10 秒 `PerformanceObserver('longtask')` 仅 2 次（52ms、82ms），而 rAF 间隔 >25ms 有 40 次，说明多数尖峰不是游戏主线程长任务造成，怀疑是测试环境浏览器/GPU 调度（无 VSync）影响，手机真机需用户实测确认。
  - 优化前后同环境随机地图高画质（无头硬件 Chrome，10 秒→12 秒）：平均帧间隔约 15.95ms → 9.7ms（禁用视野扇面时对照 ≈9.67ms），视野/查询/HUD 优化已消除主要代码热点。
  - 导入 `--import` exit 0、无界面启动 exit 0、Web 导出 exit 0；`build/web` 10 个文件合计 35,491,244 B，`GODOT_THREADS_ENABLED=false`。
- 验证约定：按用户要求不自跑冒烟测试；本轮仅做必要导入/导出与一次实测。`build/` 下临时测量脚本与截图不入库；Blender 5.3.1 已确认可用但本次根因是共面几何重叠，不需要更换材质模型。
- 提交与线上验证：提交 `9b726cf`「修复随机地图门楣接缝闪烁并优化Web卡顿」已推送 `main`；GitHub Actions 运行 `53223571183` 的 build 与 deploy 全部 success。线上 `https://ikun-god.ccwu.cc/?v=03fix` 用硬件 GPU 无头 Chrome 打开确认：主菜单显示“潜行 · 0.3 通缉星级”；点击“随机大地图”进入种子 512212084 的地图，门洞立柱/门楣与墙体连接处无斜纹闪烁；控制台仅有引擎/OpenGL 信息与 WebGL ReadPixels 性能提示。截图 `build/online-fix03-menu.png`、`build/online-fix03-random.png`。手机/PC 实际试玩中的卡顿感受需用户确认。

### 2027-01-01 0.3 后续修复：随机地图残留闪烁 + 卡顿优化（用户反馈）

- 用户反馈：随机地图墙角/墙边仍有小片斜纹闪烁，游戏太卡，可考虑用 Blender 换材质并优化代码。排查结论：墙体合并网格已无重叠面，剩下的是兼容渲染器方向光阴影贴图在薄墙/门楣顶面的自阴影斑点；性能热点是每帧 HUD 文本重排、敌人每 0.08 秒重建 29 条射线视野扇区（且始终重建调试线）、2 分片阴影、2x MSAA、随机地图灯 6–10 盏等。
- 修复（本次改动）：
  - `scripts/game/training_yard.gd`：新增 `_get_wall_material()`，墙体与门框使用 `disable_receive_shadows=true` 的材质（仍投射阴影，地面与道具照常接收阴影）；方向光改为 `SHADOW_ORTHOGONAL` 单个正交阴影分片。
  - `config/level_config.gd`：`SUN_SHADOW_MAX_DISTANCE 32→60`、`SUN_SHADOW_BIAS 0.12→0.2`、`SUN_SHADOW_NORMAL_BIAS 2.5→4.0`、`SUN_SHADOW_SPLIT_1 0.3→0.1`（单分片下仅保留配置兼容）。
  - `project.godot`：`msaa_3d 2→0`（Compatibility 不支持 FXAA，关闭 MSAA 换帧率）、方向光阴影贴图 `2048`（移动端 `1024`）。
  - `config/level_spec.gd`：随机地图 `LAMP_COUNT_MIN/MAX 6/10→4/6`。
  - `config/enemy_config.gd`：`VISION_RAYS 28→16`、`VISION_UPDATE_INTERVAL 0.08→0.18`。
  - `scripts/enemy/enemy.gd`：新增 `_refresh_vision_visuals()`，位置移动 <0.2 米、朝向变化 <1.5° 且状态不变时跳过视野网格重建；调试射线只在 `debug_visible` 时重建；警报条 UI 仅在警觉值变化 ≥0.002 或状态变化时更新；`configure()` 重置相关缓存。
  - `scripts/ui/hud.gd`：`_process` 增加 0.1 秒（10 Hz）刷新节流；状态文本、调试文本、抓捕进度条、触屏按钮文字/禁用状态只在变化时设置；`setup()` 重置刷新计时。
- 验证（按用户要求仍不写/不跑冒烟测试）：`godot --headless --path F:\QX --import` exit 0；`godot --headless --fixed-fps 60 --path F:\QX res://scenes/game/training_yard.tscn --quit-after 3` exit 0，无运行报错（去掉无效的 `screen_space_aa` 警告后复跑通过）；Web 导出 exit 0，`GODOT_THREADS_ENABLED=false`，`build/web` 9 个文件合计 35,489,571 B（index.pck 3,132,844 B）；许可证已复制。未做线上逐项试玩，闪烁与帧率改善由用户试玩确认。
- 关于 Blender：本机为 Blender 5.3.1（`D:\DevTools\Blender\blender-5.3.1-windows-x64\blender.exe`）。本轮闪烁根因是阴影接收/贴合而非材质外观，先用材质参数与几何/阴影设置修复；后续做模型、贴图、倒角模块或新角色时再用 Blender 生成资源并入 CREDITS。

### 2027-01-01 0.3 通缉星级（已实现、已导出，待用户试玩验收）

- 范围：按用户确认先实现 1–3 星通缉；5 星的大规模追捕/增援/封锁与换装玩法留到以后（换装仅预留加速接口）；不实现 0.4+、难度分级。按用户“不要自己反复冒烟测试”的要求，本轮只做导入、无界面启动与 Web 导出/线上打开检查。
- 新增配置 `config/wanted_config.gd`：
  - 星级上限 3；各星级消星倒计时 10 / 18 / 28 秒；持续追捕 4 秒或再次进入追击升星；共享目击位置最小移动 0.35 米。
  - 2/3 星搜索倍率（下标 = 星级-1）：搜索时长 ×1.0/1.6/2.4，扫描半角 ×1.0/1.35/1.7，扫描速度 ×1.0/1.15/1.3。
  - 消星加速：躲藏柜 ×2.0、换装 ×2.0（换装接口预留、未启用）；HUD 星星颜色、闪烁间隔 0.3 秒等显示参数。
- 通缉逻辑 `scripts/core/alert_manager.gd`：
  - 新增 `wanted_level_changed`、`wanted_countdown_changed`、`shared_search_broadcast` 信号；`update_wanted(delta, player_node)` 每物理帧由 `training_yard.gd` 调用（失败/胜利后不调用，失败不进入消星）。
  - 1★：任意敌人进入追击（`is_chasing()`）时亮起；只有看见/追击玩家的敌人参与，不召唤其他敌人。
  - 升星：已有星级时，新的追击（`newly_chasing`）或连续追捕达到 4 秒且升级未被抑制 → +1 星（最高 3 星）。消星倒计时期间再次被看到时取消倒计时、恢复原星级并重置计时，同时本次恢复不立即升星（`_escalation_armed=false`），直到下一次倒计时开始再恢复升星资格。
  - 2★：正在搜索（SEARCH）的敌人共享最后目击点并刷新搜索；3★：其余未被追击/发现的敌人也通过 `order_search(..., true)` 转入搜索，全部为现有敌人，不刷增援、不封撤离点。
  - 消星：没有任何敌人能看到玩家时开始/继续倒计时；玩家在躲藏柜内（`player.is_hidden()`）速度 ×2，换装激活（`set_outfit_active`）也 ×2；倒计时归零清除通缉。4★/5★ 未扩展。
  - 提供 `get_wanted_level/get_max_wanted_level/is_wanted_countdown_active/get_wanted_countdown_remaining/get_countdown_seconds_for/get_shared_last_seen/has_shared_last_seen/set_outfit_active` 等接口与搜索倍率 getter。
- 敌人 `scripts/enemy/enemy.gd`：
  - SEARCH 进入时若通缉 ≥2 且有共享目击点，则以 `AlertManager.get_shared_last_seen()` 为搜索中心；搜索时长、扫描半角、扫描速度按通缉倍率（`_get_search_duration/_get_search_scan_half_angle/_get_search_scan_speed`）；新增 `_apply_search_center()`，噪音在 SEARCH 状态改为重置到噪音点；新增 `order_search(shared_position, force_start)`：2★ 只刷新正在搜索的敌人，3★ 令 PATROL/SUSPICIOUS/SEARCH/RETURN 等非敌对敌人强制进入 SEARCH；DISCOVERED/CHASE 不受影响。
- HUD `scripts/ui/hud.gd`：
  - 顶部居中新增 `WantedPanel`（“通缉 ★★☆ 倒计时/追捕中”），仅在通缉 >0 时显示；倒计时中星星按 `BLINK_INTERVAL=0.3s` 在橙亮/橙暗间闪烁并显示剩余 `%.1f 秒`，否则显示“追捕中”；面板为 `mouse_filter=IGNORE`，触屏/键鼠不受遮挡。
  - 抓捕进度面板下移到 y=80 避免与通缉面板重叠；调试面板新增“通缉：★☆☆ (n/3 星) 倒计时/追捕中”行。
- 其他：`scripts/game/training_yard.gd` 的 `_physics_process(delta)` 在非失败/胜利时调用 `AlertManager.update_wanted(delta, player)`；`scripts/main.gd` 状态文案改为“阶段 0.3：通缉星级 · 搜索与消星 · 躲藏加速”；`scenes/main.tscn` 标题改为“潜行 · 0.3 通缉星级”。
- 字体与检查（最小检查）：
  - `python tools/subset_font.py` → exit 0，698 字符 / 566 汉字，`assets/fonts/NotoSansSC-Subset.otf` 196,508 B。
  - `godot --headless --path . --import` → exit 0；`godot --headless --path . res://scenes/game/training_yard.tscn --quit-after 3` → exit 0，无运行报错。
  - 未运行冒烟测试或自动通缉流程演示；通缉升星、2★/3★ 共享搜索、倒计时消星、躲藏加速与重新被看到恢复由用户试玩验收。
  - Web 导出：清理 `build/web` 后 `--export-release "Web" build/web/index.html` → exit 0；`GODOT_THREADS_ENABLED=false`；12 个文件含 `licenses/` 合计 35,487,523 B（index.wasm 32,012,415、index.pck 3,130,796、index.js 282,807、index.html 5,441 等），未压缩 ≤ 40 MB；已复制许可证。
- 提交与推送：0.3 提交 `9b9b00b`「0.3: 通缉星级、搜索升级、消星倒计时与躲藏加速」已推送 `main`；GitHub Actions 运行 `53149191232` 的 build（含字体子集/导入/Web 导出/上传）与 deploy 全部成功。
- 线上验收（Chrome 159 无头 + CDP，1280×720，`https://ikun-god.ccwu.cc/?v=03`，只做一次打开检查）：主菜单显示“潜行 · 0.3 通缉星级”与副标题“阶段 0.3：通缉星级 · 搜索与消星 · 躲藏加速”；点击“开始”进入第一关“夜港货场”，HUD、躲藏柜、石子、目标与灯光显示正常；控制台仅 Godot/OpenGL 信息与无头环境 WebGL ReadPixels 性能提示，无脚本报错。截图：`build/online-03-menu.png`、`build/online-03-yard.png`。
- 未自动验证（等待用户试玩反馈）：1★ 升起时机、2★/3★ 升星与共享搜索、脱离视线后的闪烁倒计时与消星、躲藏柜加速、倒计时中再次被看到恢复原星级；按用户要求未运行冒烟测试或反复线上试玩。

### 2027-01-01 0.2R 随机大地图与事件（已实现、已导出，待用户试玩）

- 范围：0.2R 随机大地图/事件；不实现 0.3+、难度分级、0.2R 以外的新玩法；手工三关保持不变。
- 新增配置：
  - `config/level_spec.gd`：16×12 网格（每格 3 米 → 48×36 米）、4–8 房间、2–4 敌人（加强巡逻事件 +1，最多 4）、房间模板（矩形/小隔间/缺角大厅/T/L/U 形/长厅/窄室）、6 种掩体组合、随机目标（情报芯片/机密文件/加密硬盘/原型核心）、物资/灯/柜数量与 1–2 个随机事件（补给掉落/浓雾/局部停电/加强巡逻）权重；失败重试 24 次后回退种子 20270101。
  - `config/level_config.gd`：新增 `RANDOM_LEVEL_INDEX` 生成覆盖槽与 `set_generated_level/clear_generated_level/is_generated_level/get_generated_level`；`get_current_level()` 优先返回生成覆盖。
- 新增生成器 `scripts/game/map_generator.gd`：房间随机旋转/镜像拼装、BFS 连廊与门洞接入、全图连通性校验；外墙/内墙按同侧连续合并、门洞视觉；地面按房间/走廊合并矩形并分色；按房间图距离选出生房间/目标房/撤离房；敌人从非出生房出发沿 BFS 关键路点往返巡逻；按格摆放掩体、柜、灯、石子并保护关键路径/门洞；输出含 name/seed/generated/floor_rects/outer_walls/inner_walls/doorways/player_spawn/target_item/extraction/enemies/cabinets/stones/lamps/props/barrels/events/key_path/key_path_summary/fog_multiplier/ambient_multiplier 等的 LevelSpec 字典。
- 接入：
  - `scripts/main.gd` / `scenes/main.tscn`：标题“潜行 · 0.2R 随机大地图”，新增“随机大地图”按钮、状态文案；手工三关按钮仍保留。
  - `scripts/game/training_yard.gd`：支持生成地图的 floor_rects/outer_walls/doorways/雾与环境倍率、随机目标名、HUD 目标与胜利消息、`--seed=N`（`_apply_seed_override`）、F3 额外调试信息（种子/房间/敌人/事件/房间名/关键路径）、生成地图胜利后“换一张地图”与重开同种子；手工关卡的“下一关”保持。
  - `scripts/ui/hud.gd`：新增 `set_victory_message`、`set_debug_extra_text`/`get_debug_extra_text`；调试面板加宽加高以容纳随机地图信息；修正 `level_config` 索引上限（生成槽可被选中）。
- 验证（按用户要求不跑冒烟测试，只做必要检查）：
  - 字体子集重裁：680 字符 / 550 汉字，`assets/fonts/NotoSansSC-Subset.otf` 192,256 B；`--headless --import` exit 0；`--headless res://scenes/game/training_yard.tscn --quit-after 5 -- --seed=12345 --debug` exit 0，无运行报错。
  - Web 导出 exit 0：`build/web` 10 个文件共 35,465,172 B（未压缩，含许可证）；`GODOT_THREADS_ENABLED=false`。
  - 本地浏览器（Chrome 159 无头 + CDP，1280×720，端口 8772 / CDP 9242）：主菜单显示“潜行 · 0.2R 随机大地图”与“随机大地图”按钮；点击后进入随机地图：HUD 显示“随机地图 · 种子 1387129221 / 目标：取得机密文件”；F3 调试显示“房间：5 敌人：2 / 事件：浓雾、局部停电 / 房间：方形房间、T 形房间、方形房间、缺角大厅、U 形房间 / 关键路径：出生点 → 机密文件 → 撤离点”；多房间非矩形布局、门洞/连廊、地面分块、灯/柜/掩体/石子与目标/撤离点均可见。控制台仅引擎/OpenGL/WebGL ReadPixels 提示。截图：`build/stage02r-menu.png`、`stage02r-random.png`、`stage02r-random-debug.png`。
  - 尚未验证：线上部署（本轮提交后验证）、手机真机触屏与帧率、随机事件的逐项玩法效果（局部停电/浓雾/补给掉落/加强巡逻）与“换一张地图”完整流程；不声称已验收，等待用户试玩反馈。
- 提交与推送：0.2R 提交 `bf00770`「0.2R: 随机大地图、房间模板、随机事件与物资」已推送 `main`；GitHub Actions 运行 `53138565550` 的 build（46s，含字体子集、导入、Web 导出、上传）与 deploy（9s）全部成功。
- 线上验收（Chrome 159 无头 + CDP，1280×720，`https://ikun-god.ccwu.cc/?v=02r`，只做一次打开检查）：主菜单显示“潜行 · 0.2R 随机大地图”与“随机大地图”按钮；点击后进入随机地图，HUD 显示“随机地图 · 种子 783527351 / 目标：取得机密文件”；F3 调试显示“随机种子：783527351 房间：4 敌人：2 / 事件：浓雾、局部停电 / 房间：L 形房间、小隔间、U 形房间、L 形房间 / 关键路径：出生点 → 机密文件 → 撤离点（4 个房间 · 2 名敌人）”；墙面/门洞/灯光正常，控制台仅引擎/OpenGL/WebGL ReadPixels 提示。截图：`build/online-02r-menu.png`、`online-02r-random.png`、`online-02r-debug.png`。
- 线上/本地未覆盖：随机事件的逐项效果（浓雾/局部停电已有环境参数接入，补给掉落/加强巡逻未逐项试玩）、手机真机触屏与帧率、“换一张地图”完整胜利流程；等待用户试玩反馈。
- 墙体统一修复后用户再次反馈接缝闪烁，排查发现截图仍是合并前的旧版画面（旧版逐段墙体装饰条重叠导致 z-fighting）：线上 `index.js/index.pck/index.html` 原先只有 `Cache-Control: max-age=600`，刷新后浏览器可能继续使用旧缓存。已更新 `cloudflare/worker.js`，为代理响应统一加 `Cache-Control: no-cache, must-revalidate` 并重新部署 Worker（版本 `d420e408-6803-4a0e-8e68-87eadc8c2b1d`，HEAD 验证三类资源均返回该响应头）；之后用户强制刷新一次即可看到最新构建。
- 接缝修复（用户反馈“接缝有点不好看”）：`scripts/game/training_yard.gd` 的墙体由逐段 BoxMesh 改为按高度分组运行时合并的连续网格（墙面与墙顶分材质、去除重叠盒体导致的 z-fighting；碰撞仍保留逐段 BoxShape3D）。门框改为立柱高 2.0、过梁高度贴合墙顶 2.3，消除门框与墙体重叠。首次合并后用户截图指出外墙拐角仍有 V 形缺口，根因是边界墙条端点在格子顶点相接处的 L 角外象限缺失；已补充 `_expand_wall_rects_for_corners()` / `_has_perpendicular_wall_end()`，把同组垂直墙在相接端延伸半个墙厚后再合并，角部补成完整方角。之后用户再次反馈随机地图“都不在一个平面”：根因是随机地图内墙（高 2.3、厚 0.35）与边界墙（高 2.6、厚 0.5）尺寸不同，相接处错台且分属两组颜色不同的网格。已将 `config/level_spec.gd` 的 `WALL_INTERIOR_HEIGHT` 改为 2.6、`WALL_INTERIOR_THICKNESS` 改为 0.5，并在 `_build_walls()` 中对随机地图把 `outer_walls + inner_walls` 合并为同一组 `GeneratedWalls` 统一颜色连续网格（门框自动同步为 2.6 高/0.5 厚）；手工三关保持原来的内外墙分组。重新导出 Web（9 个文件，35,467,671 B，`GODOT_THREADS_ENABLED=false`），本地一次随机地图截图 `build/seam-fix-3.png`（种子 1120147353）确认墙顶/墙面高度与厚度统一、交接处无错台；Blender 5.3.1 已确认存在于 `D:\DevTools\Blender\blender-5.3.1-windows-x64\blender.exe`，后续模型/贴图打磨可用。用户随后指出门洞处“横梁与墙体”闪烁：根因是 `_expand_wall_rects_for_corners()` 在门洞两侧遇到垂直墙时，把墙体向门洞内延伸了半个墙厚，与横跨整个门洞的过梁在顶面（同为 2.6 高）重叠产生 z-fighting。已为 `_build_merged_walls()` / `_build_merged_wall_mesh()` / `_expand_wall_rects_for_corners()` 增加 doorways 参数与 `_rect_overlaps_doorway()` 判断，墙体端部延伸若与门洞体积重叠则跳过，保留完整门洞净宽；重新导出 Web（9 个文件，35,468,631 B）。

### 2027-01-01 0.2 潜行深度（完成实现、本地验证与线上部署验证，等待用户验收）

- 范围：躲藏柜、扔石子引敌、共 3 个关卡（未实现 0.2R/0.3+ 与难度分级；难度分级已记入 ROADMAP 0.5 规划）。
- 配置：
  - 新增 `config/stealth_config.gd`：躲藏柜尺寸/交互距离/检查距离/检查时长、石子初始 3/上限 5/拾取半径/投掷速度/冷却/落点噪音半径等全部集中配置。
  - 重写 `config/level_config.gd` 为 3 关数据表：第一关“夜港货场”（1 名敌人、2 柜、3 石子）、第二关“雨夜仓库”（2 名敌人、8 段内墙、2 柜、3 石子）、第三关“地下金库”（2 名敌人、7 段内墙、2 柜、4 石子）；每关各自目标、撤离点、巡逻路线、内墙、箱子、油桶、灯、躲藏柜与石子位置；`get_current_level()/set_current_level()/get_level_count()/get_level_name()` 提供切换。
- 新机制：
  - 躲藏柜 `scripts/game/hiding_cabinet.gd` + 玩家交互（E/触屏“互动”）：靠近 1.5 米内进入/离开；躲藏时隐藏模型与碰撞、禁用蹲/跑、敌人视线返回“躲藏中”且不涨警觉；搜索（SEARCH）中的敌人靠近柜子 1.45 米内检查 0.8 秒会把玩家拉出并转入追击；其他状态不会主动开柜。
  - 石子 `scripts/game/stone_pickup.gd`、`scripts/game/stone_projectile.gd`：关卡内拾取，初始 3 颗、上限 5 颗；Q/触屏“扔石子”消耗 1 颗并进入 0.45 秒冷却，朝当前面向抛掷 8 米，落地通过统一声音事件发出 6 米噪音，引巡逻/起疑敌人前来调查，并把搜索中的敌人引向落点。
  - `scripts/player/player.gd` 增加躲藏/石子状态与 API、隐藏/通知信号；`scripts/enemy/enemy.gd` 增加躲藏视线判定、搜索柜子检查与搜索中噪音重定向；`scripts/ui/hud.gd` 新增关卡名、石子数量、互动/扔石子/下一关按钮、触屏 4 按钮网格与新提示；`scripts/game/training_yard.gd` 重做为按当前关卡数据生成并支持下一关；`scripts/main.gd` 新增 3 个关卡按钮；`scripts/core/input_setup.gd` 新增 `interact`（E）、`throw_stone`（Q）；主菜单标题改为“潜行 · 0.2 潜行深度”。
- 验证（按用户“减少复核”要求，只在末尾做一次）：
  - 字体子集重裁：633 字符 / 504 汉字，`assets/fonts/NotoSansSC-Subset.otf` 181,496 B；`--import` exit 0；无界面启动 exit 0。
  - 唯一冒烟测试 `tools/smoke_test.gd` 41 项全部通过（SMOKE_OK）：主菜单 0.2 标题/3 个关卡按钮、第一关敌人数/柜子数/石子数、石子拾取与投掷消耗、躲藏进入与离开、躲藏时敌人不发现、搜索检查躲在柜中的玩家并抓出/转入追击、石子落点噪音令敌人起疑、目标拾取/撤离点激活/胜利界面/下一关按钮、胜利后返回主菜单、第二关与第三关的敌人/柜子/石子数量。
  - 本地 Web 导出 exit 0：`build/web` 12 个文件共 35,415,379 B（未压缩，含许可证）；index.wasm 32,012,415 B、index.pck 3,058,652 B、index.js 282,807 B、index.html 5,441 B；`GODOT_THREADS_ENABLED=false`。
  - 本地浏览器检查（Chrome 159 无头 + CDP，1280×720，本地端口 8771 / CDP 9240）：主菜单显示“潜行 · 0.2 潜行深度”、画质按钮与 3 个关卡按钮；进入第一关 HUD 显示“第一关：夜港货场 / 石子：3 / 敌人：巡逻 警觉 0% / 目标：取得情报芯片”与 E/Q/F8/F3/F9 提示；F9 触屏层显示摇杆与“蹲下/奔跑/互动/扔石子 3”四个按钮；从菜单进入第二关、第三关均正确显示对应关卡名与布局；控制台仅引擎/OpenGL 与无头环境 WebGL ReadPixels 提示，无脚本报错。截图：`build/stage02-menu.png`、`stage02-yard.png`、`stage02-yard-touch.png`、`stage02-level2.png`、`stage02-level3.png`。
- 提交与推送：0.2 提交 `d4eeeaa`「0.2: 躲藏柜、扔石子引敌与三个关卡」已推送到 `main`；GitHub Actions 运行 `53135871269` 的 build（40s，含字体子集/导入/Web 导出/上传）与 deploy（9s）全部步骤成功。
- 线上验收（Chrome 159 无头 + CDP，1280×720，`https://ikun-god.ccwu.cc/?v=02`）：主菜单显示“潜行 · 0.2 潜行深度”、画质按钮与 3 个关卡按钮，点击“开始”进入第一关，HUD 显示“第一关：夜港货场 / 石子：3 / 敌人：巡逻 警觉 0% / 目标：取得情报芯片”与 E/Q/F8/F3/F9 提示，场景中躲藏柜、石子、目标光环、灯与阴影正常；控制台仅引擎/OpenGL 与无头环境 WebGL ReadPixels 提示，无脚本报错。按用户“减少复核”要求，本阶段线上只做一次打开/进入第一关确认，未重复线上全流程、压缩体积与帧率测量（躲藏、石子、搜索抓出、三关切换由本地唯一冒烟测试与本地浏览器验证覆盖）。截图：`build/online-02-menu.png`（加载完成后的主菜单）、`online-02-yard-2.png`；本地三关截图 `build/stage02-level2.png`、`stage02-level3.png`。

### 2027-01-01 阶段 5（完成实现与本地验证，等待用户验收）

本阶段只做阶段 5 范围（未实现 0.1 之后的随机地图、难度分级、道具等）：

- 目标与撤离：
  - `config/level_config.gd` 重构为“第一关：夜港货场”：24×18 米场地、9 段矮墙/箱桶/4 盏点光灯（暖黄、暖橙、青绿、蓝）、目标“情报芯片”位于 (-8.8, -5.8)、撤离点位于 (9.0, 6.6)；敌方路点保持 1 名 Knight 敌人；新增 `LAMPS`、雾与泛光/太阳/环境光参数。
  - `scripts/game/target_item.gd`：晶体目标 + 地面光环 + 标签“情报芯片” + 点光；被拾取后隐藏并发出 `collected` 信号。
  - `scripts/game/extraction_zone.gd`：撤离点底座/光环/四立柱/标签/点光；目标未取得时待机色，取得后切换为激活绿色高亮；`contains_point()` 以平面距离判定。
  - `scripts/game/training_yard.gd`：程序化搭建第一关；每物理帧检测拾取（平面距离 ≤ 1.05 米）并用 HUD 目标文本切换“取得情报芯片 → 先取得情报芯片，再前往撤离点 / 前往撤离点”；持有目标且进入撤离点半径 1.35 米即胜利，冻结玩家输入与敌人物理、显示胜利界面；复用失败界面的 `restart_requested/menu_requested` 信号；敌人捕获仍走阶段 4 的失败流程。
- 画质档位：
  - 新增 `config/quality_config.gd`：高/低两档，键 `quality`，默认 `high`，持久化到 `user://settings.cfg` 的 `[video]`；`toggle_quality()/load_quality()/save_quality()/get_quality_label()`（“画质：高/低”）。
  - 高画质：方向光实时阴影开启、环境泛光开启、雾开启、4 盏点光照亮场景；低画质：关闭方向光阴影与泛光（保留雾），点光/目标/撤离发光保留以维持可读性。按 F8 或主菜单“画质：高/低”按钮切换并持久化。
  - `scripts/core/input_setup.gd` 增加 `quality_toggle`（F8）；`scripts/main.gd` / `scenes/main.tscn` 更新为阶段 5，并新增画质按钮（260×56，字体 24）；HUD 提示栏增加“F8 画质”。
- 界面与字体：
  - `scripts/ui/hud.gd`：主菜单/关卡状态文案更新；HUD 状态栏新增“目标：…”；调试面板新增“画质：高/低”；胜利遮罩 `SuccessOverlay`（“任务成功 / 已取得情报芯片并成功撤离 / 重新开始 / 返回主菜单”），与失败遮罩互斥；新增 `show_victory()/hide_victory()/is_victory_visible()`、目标/画质文本 getter/setter 与胜利按钮 getter。
  - 字典重新裁剪：`tools/subset_font.py` 输出 616 字符 / 486 汉字，`assets/fonts/NotoSansSC-Subset.otf` 178,128 B。
- 验证流程精简（按用户要求）：仅保留 `tools/smoke_test.gd` 一个轻量冒烟测试（删除旧 stage2/3 测试与 verify 脚本）；本阶段只在末尾做一次导出与一次线上验收。临时帧率探针 `tools/fps_probe.gd` 已删除，未入库。
  - 冒烟测试改为阶段 5 全流程 57 项：主菜单标题/画质按钮、进入第一关、HUD 目标文本、F8 切换与持久化、高/低画质下阴影与泛光开关、未取得目标进撤离点不胜利、拾取目标、进入撤离点触发胜利（按钮/文本/输入禁用）、胜利后重新开始重置、被捕获失败回归、失败回主菜单。

验证记录（本机 2027-01-01）：

- `python tools/subset_font.py` → exit 0（616 字符 / 486 汉字 / 178,128 B）。
- `godot --headless --path . --import` → exit 0。
- `godot --headless --fixed-fps 60 --path . --script tools/smoke_test.gd` → `PASS=57 FAIL=0`、`SMOKE_OK`、exit 0。
- Web 导出：清理 `build/web` 后 `--export-release "Web" build/web/index.html` → exit 0；`GODOT_THREADS_ENABLED=false`；9 个文件含 `licenses/` 合计 35,376,255 B（index.wasm 32,012,415、index.pck 3,026,268、index.js 282,807、index.html 5,441 等），未压缩 ≤ 40 MB。
- 本地浏览器验收（Chrome 159 无头 + CDP，1280×720；本地 8770 端口，CDP 9238）：主菜单显示“阶段 5”、画质按钮高→低→高可点切换；点击开始进入“第一关：夜港货场”；F8 实测高/低画质切换（低画质阴影与泛光关闭）；拾取“情报芯片”后目标模型/标签消失、HUD 目标切换为“前往撤离点”；到达撤离点出现“任务成功 / 已取得情报芯片并成功撤离”遮罩与两个按钮；点击“返回主菜单”回到阶段 5 主菜单。控制台仅引擎/OpenGL 信息与无头环境 WebGL ReadPixels 提示，无脚本错误。
- 本地截图（`build/`，不入库）：`stage5-menu.png`、`stage5-menu-low.png`、`stage5-menu-high.png`、`stage5-yard-high.png`、`stage5-yard-low.png`、`stage5-yard-high-2.png`、`stage5-target.png`、`stage5-target-2.png`、`stage5-target-3.png`、`stage5-victory-2.png`、`stage5-back-menu.png`；过程截图 `stage5-route-*.png`、`stage5-debug-pos.png`、`stage5-victory-debug.png`。
- 帧率实测：真实渲染窗口（`Godot_v4.8-stable_win64_console.exe --path . --rendering-driver opengl3 --resolution 1280x720 --script tools/fps_probe.gd`，NVIDIA GeForce RTX 4060 Laptop GPU，Compatibility）第一关连续 5.00 秒 1000 帧，平均 200.0 帧/秒，高于电脑 60 帧目标。手机真机尚未实测（无设备），差距已记录在 ROADMAP；手机触控仅沿用阶段 2 的虚拟摇杆/按钮（Chrome 触屏模拟），本阶段新增的目标/撤离未在真机触控验证。
  - 说明：无头 Chrome 在 SwiftShader 软件渲染下帧率较低且受主线程调度影响，仅用于功能验收，不作为性能结论。
- 提交与推送：阶段 5 提交 `ba9196b`「阶段5: 目标/撤离/胜负界面、第一关画质与高低画质档」已推送到 `main`；GitHub Actions 运行 `53133083711` 的 build 与 deploy 全部步骤成功。
- 线上验收（Chrome 159 无头 + CDP，1280×720，`https://ikun-god.ccwu.cc/?v=stage5`）：主菜单显示“阶段 5”与“画质：高”按钮，点击开始进入“第一关：夜港货场”；F8 切换低画质（关闭阴影与泛光）再切回高画质，HUD 显示“目标：取得情报芯片”与 F8 提示；控制台仅 Godot/OpenGL 信息与无头环境 WebGL ReadPixels 提示，无脚本错误。按用户“减少复核”要求，阶段 5 的完整通关（目标→撤离→胜利）在本地浏览器与冒烟测试验证，线上只做一次打开/画质确认，未重复线上通关。线上截图：`build/online-stage5-menu.png`、`online-stage5-yard.png`、`online-stage5-yard-low.png`、`online-stage5-yard-high.png`（验收产物，不入库）。
- 线上首次加载压缩传输实测（CDP Network encodedDataLength，`https://ikun-god.ccwu.cc/?v=stage5sizes`）：`/index.html` 3,156 B（zstd）、`/index.js` 71,603 B（gzip）、`/index.pck` 2,936,504 B（gzip）、`/index.wasm` 9,692,435 B（gzip）、`/index.png` 21,890 B、`/index.icon.png` 6,191 B，合计 12,731,779 B（约 12.73 MB），远低于 40 MB 目标。
- 难度分级：用户 2027-01-01 提出“后期也可以搞难度分级，先记着”，已记录到 ROADMAP 0.5 待实现清单，本阶段未实现。

### 2027-01-01 阶段 4（完成，等待用户验收）

本阶段新增/修改（只做阶段 4 范围；未实现目标物品、撤离点、胜利界面与画质档位）：

- 敌人状态机：`scripts/enemy/enemy.gd` 的 State 增加 CHASE / SEARCH / RETURN；完整流转 巡逻 → 起疑(?) → 发现(!)（0.45 秒反应）→ 追击 → 丢失视线 0.7 秒后搜索（5 秒，围绕最后目击位置左右扫描 55°）→ 返回最近巡逻点 → 巡逻。追击中丢弃目标会回到最后目击点搜索；返回途中警觉升高或听到噪音会重新转入对应状态。新增 `capture_progress_changed`、`captured_player` 信号；视野扇随状态显示 青/黄/红/橙/蓝；头顶 UI 支持 `?`、`!`、`?`（搜索）、`…`（返回）；搜索期间忽略噪音；速度达到 `RUN_ANIM_THRESHOLD=2.2` 时播放 run 动画。
- 抓捕：仅在 CHASE 状态、与玩家距离 ≤ 1.15 米且视线可见时累积；连续满 1.0 秒判定被抓并发出 `captured_player`；离开距离或视线立即清零；不是进入视野就失败。
- 配置：`config/enemy_config.gd` 新增 `CHASE_SPEED=3.0`、`SEARCH_SPEED=2.2`、`RETURN_SPEED=1.7`、`DISCOVERY_REACTION_SECONDS=0.45`、`CHASE_LOSE_SIGHT_SECONDS=0.7`、`SEARCH_DURATION_SECONDS=5.0`、`SEARCH_ARRIVE_DISTANCE=0.6`、`SEARCH_SCAN_HALF_ANGLE_DEGREES=55.0`、`SEARCH_SCAN_SPEED_DEGREES=60.0`、`RETURN_ARRIVE_DISTANCE=0.35`、`CAPTURE_DISTANCE=1.15`、`CAPTURE_HOLD_SECONDS=1.0`、`ANIM_RUN`、`RUN_ANIM_THRESHOLD` 及新状态颜色；所有阈值集中在配置中。
- 全局警戒：`scripts/core/alert_manager.gd` 的发现敌人数统计改为调用敌人的 `is_hostile()`（含 DISCOVERED / CHASE / SEARCH）。
- 失败界面与提示：`scripts/ui/hud.gd` 新增 `restart_requested`、`menu_requested` 信号；抓捕时顶部显示“敌人正在抓捕你！快跑！”和进度条；被捕后显示全屏“任务失败”遮罩（“你被敌人抓住了”“重新开始”“返回主菜单”两个大按钮，重新开始按钮带焦点高亮）；调试面板显示抓捕进度；HUD 状态栏在追击/搜索/返回时同步显示。
- 关卡与主菜单：`scripts/game/training_yard.gd` 连接敌人 `captured_player`；被捕获后禁用玩家输入、清空摇杆输入、冻结所有敌人、显示失败界面；重新开始 = 重新加载训练场，返回主菜单 = 切回主菜单；Esc 仍可返回主菜单。`scripts/main.gd` / `scenes/main.tscn` 更新为“阶段 4 / 阶段 4：追击 · 搜索 · 返回 · 被抓”。
- 字体：`tools/subset_font.py` 重新裁剪（573 字符 / 443 汉字 / `assets/fonts/NotoSansSC-Subset.otf` 168,288 B）。
- 验证流程精简（按用户 2027-01-01 要求）：删除 `tools/stage2_test.gd`、`tools/stage3_test.gd`、`tools/verify_player_animations.gd`；只保留一个轻量 `tools/smoke_test.gd`（39 项断言）以及资源流程脚本 `tools/build_player_animations.gd`、`tools/subset_font.py`；阶段末只做一次导出与一次线上验收，不再重复跑旧测试和多轮复核。

验证记录（本机 2027-01-01）：

- `python tools/subset_font.py` → exit 0（573 字符 / 443 汉字 / 168,288 B）；`godot --headless --path . --import` → exit 0；`godot --headless --fixed-fps 60 --path . --script tools/smoke_test.gd` → `PASS=39 FAIL=0`、`SMOKE_OK`、exit 0。覆盖：巡逻→起疑→发现→追击→搜索→返回→巡逻、近身持续 1 秒抓捕、失败界面、重新开始回到新训练场、返回主菜单。
- Web 导出：清理旧 `build/web` 后 `--export-release "Web" build/web/index.html` → exit 0；`GODOT_THREADS_ENABLED=false`；12 个文件，含 `licenses/` 合计 35,353,663 B（index.wasm 32,012,415、index.pck 2,996,936、index.js 282,807、index.html 5,441 等），未压缩 ≤ 40 MB；许可证已复制到 `build/web/licenses/`。
- 本地浏览器实测（Chrome 159 无头 + CDP，1280×720，本地 8769 端口服务，CDP 9236）：主菜单显示“阶段 4 / 阶段 4：追击 · 搜索 · 返回 · 被抓”，点击开始进入训练场；控制玩家走到 (3.98, 0.95) 后敌人巡逻进入视野并完成发现 → 追击 → 抓捕，画面显示“任务失败 / 你被敌人抓住了”及“重新开始/返回主菜单”按钮，HUD 显示“敌人：追击！警觉 100%”；点击“重新开始”回到新的训练场（HUD“敌人：巡逻 警觉 0%”）；再次触发被捕获后点击“返回主菜单”回到阶段 4 主菜单；控制台仅 Godot/OpenGL 信息，无脚本错误。
- 验收截图（本地 `build/`，不入库）：`stage4-menu.png`、`stage4-yard.png`、`stage4-failure.png`（失败遮罩）、`stage4-restarted.png`（重新开始后的训练场）、`stage4-failure-2.png`（第二次被捕获）、`stage4-back-menu.png`（返回主菜单）；过程截图 `s4-dbg-0..4.png`、`s4-wait-1..3.png`。
- 提交与推送：阶段 4 提交 `692a175`「阶段4: 追击/搜索/返回与1秒抓捕、失败界面与重新开始」已推送到 `main`；GitHub Actions 运行 `53129609441` 的 build 与 deploy 全部步骤成功。
- 线上验收（Chrome 159 无头 + CDP，1280×720，`https://ikun-god.ccwu.cc/?v=stage4`）：主菜单显示“阶段 4 / 阶段 4：追击 · 搜索 · 返回 · 被抓”，点击“开始”进入训练场正常；控制玩家移动到巡逻视野后敌人进入追击并完成 1 秒抓捕，页面显示“任务失败 / 你被敌人抓住了”遮罩与“重新开始 / 返回主菜单”按钮（HUD 为“敌人：追击！警觉 100%”）；点击“重新开始”回到新训练场（HUD“敌人：巡逻 警觉 0%”）。控制台仅 Godot/OpenGL 信息与无头环境 WebGL ReadPixels 性能提示，无脚本报错。截图：`build/online-stage4-menu.png`、`online-stage4-yard.png`、`online-stage4-failure-clean.png`、`online-stage4-restarted.png`（验收产物，不入库）。
- 按用户要求精简验证：阶段 4 不再重复测量线上压缩传输体积（阶段 3 实测线上约 12.68 MB，本阶段仅 index.pck 增加约 18 KB；未压缩 35.35 MB 已记录）；阶段 5 做首屏加载与性能验收时统一实测。

### 2027-01-01 阶段 3 修复：区块边缘跑动闪烁（待用户确认）

用户反馈（带截图）：跑动时墙、箱子等区块边缘会闪烁；同时要求重新规划“随机地图、事件物资、目标任务”，先规划不写。当轮先修复闪烁并复核。

原因：

- `scripts/game/training_yard.gd` 中墙体装饰 Trim 顶面与墙体顶面共面（原中心 y = size.y × 0.5 - 0.06、厚度 0.12），箱子装饰同类做法；相机移动时产生深度冲突（z-fighting）。
- `project.godot` 原未开启抗锯齿（`msaa_3d=0`），斜边在移动时出现像素阶梯闪烁。
- 方向光阴影使用默认参数（`directional_shadow_max_distance=100` 等），长阴影边缘出现失真/斑点。

修复：

- `scripts/game/training_yard.gd`：墙体 Trim 中心改为 `size.y * 0.5 + 0.05`，箱子 Trim 中心改为 `size.y * 0.5 + 0.035`；Trim 与油桶盖 `cast_shadow = OFF`；碰撞体与墙体/道具尺寸不变。
- `config/level_config.gd`：新增 `SUN_SHADOW_MAX_DISTANCE = 32.0`、`SUN_SHADOW_SPLIT_1 = 0.3`、`SUN_SHADOW_BIAS = 0.12`、`SUN_SHADOW_NORMAL_BIAS = 2.5`；方向光使用这些值。
- `project.godot`：新增 `anti_aliasing/quality/msaa_3d=2`（2x MSAA）。依据 Godot 官方文档：Compatibility 渲染器支持 MSAA 3D（不支持 alpha to coverage）；参考 https://docs.godotengine.org/zh-cn/4.x/tutorials/rendering/renderers.html 与 https://docs.godotengine.org/en/latest/tutorials/3d/3d_antialiasing.html 。
- `ROADMAP.md`：阶段 3 新增“修复边缘闪烁”验收项并勾选；在 0.2 与 0.3 之间新增“0.2R 随机大地图与事件（规划，待实现）”章节（默认 48×36 米、4–8 区、2–4 敌，可扩至 80×60 米；房间模板/随机事件物资/种子复现；当前未实现、未勾选）。

验证（本机 2027-01-01）：

- `python tools/subset_font.py` → exit 0，字体 `assets/fonts/NotoSansSC-Subset.otf` 162,104 B（546 字符 / 416 汉字）。
- `godot --headless --path . --import` → exit 0。
- `tools/smoke_test.gd` → `SMOKE_OK`；`tools/stage2_test.gd` → `PASS=80 FAIL=0`、`STAGE2_OK`；`tools/stage3_test.gd` → `PASS=66 FAIL=0`、`STAGE3_OK`；`tools/verify_player_animations.gd` → exit 0。
- Web 导出 → exit 0；`GODOT_THREADS_ENABLED = false`；`build/web` 不含许可证为 35,328,843 B，含 `licenses/` 副本合计 35,335,583 B（未压缩，≤ 40 MB）。
- 本地 Chrome 159 无头 + CDP 1280×720（端口 9234）实测新构建：主菜单→训练场正常；走到巡逻路线后触发“发现！警觉 100%”，HUD 与 29 条调试射线/全局警戒 100% 正常；控制台无脚本报错（仅 WebGL ReadPixels 性能提示）。
- 对比截图（本地 `build/`，不入库）：`crop-before-after.png`、`crop-flicker-compare.png`（BEFORE / 修 Trim+阴影 / +2x MSAA 三列对比，墙与箱子局部放大后锯齿明显平滑）；`msaa-yard.png`、`fix-detect-1.png`、`fix-detect-4.png` 为修复后构建画面。
- 提交与推送：`9bf2182`「修复阶段 3 区块边缘跑动闪烁并补充 0.2R 随机地图规划」；GitHub Actions 运行 `53127434016`（build 43s、deploy 9s，全部步骤 success）。
- 线上验收（Chrome 159 无头 + CDP，1280×720，`https://ikun-god.ccwu.cc/?v=fix-msaa`）：主菜单显示“阶段 3”，点击“开始”进入训练场正常；控制台仅 Godot/OpenGL 引擎信息与无头环境 WebGL ReadPixels 性能提示，无脚本报错。截图 `F:\QX\build\online-fix-menu.png`、`F:\QX\build\online-fix-yard.png`；线上修复前后墙/箱子局部放大对比 `F:\QX\build\crop-online-fix.png`（线上页面已启用 2x MSAA，斜边阶梯平滑）。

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

### 2027-01-01 阶段 3（完成，等待用户验收）

本阶段新增/修改（只做阶段 3 范围；未实现追击/搜索/返回/被抓、目标物品、撤离点、胜负界面、画质档位等后续内容）：

- 敌人：新增 `scripts/enemy/enemy.gd` + `scenes/enemy/enemy.tscn`，模型为 KayKit Knight（CC0，来源与许可证见 `CREDITS.md`；隐藏 7 个武器/盾牌网格），复用 `stealth/*` 动画库。按 `config/level_config.gd` 的 `ENEMY_SPAWNS` 生成 1 名敌人，5 个路点循环巡逻（速度 1.55 m/s、路点等待 0.9 秒）；起疑时面向玩家/调查点并以 2.1 m/s 前往调查噪音点（3.5 秒调查时间）；发现后只面向玩家，**本阶段不追击、不抓捕**。
- 视线：`config/enemy_config.gd` 集中配置距离 7.5 米、前向半角 35°、29 条射线（28 扇区 + 中心）；从敌人眼高 1.35 米向玩家 1.0 米高度做物理射线（图层 1，排除双方），墙/箱子/油桶可遮挡；调试模式显示 29 条视线射线与敌人碰撞胶囊。
- 警觉条：起疑阈值 0.35、发现阈值 1.0、发现降回起疑 0.65、起疑降回巡逻 0.06。视野内按距离 1.5~7.5 米在 0.5~2.5 秒内充满（蹲下 ×0.55），实测近距 0.500 秒、远距 2.500 秒、蹲下近距 0.883 秒；离开视线按 0.22/秒衰减（实测 1 秒约降至 0.780）。敌人头顶显示警觉条与 `?` / `!` 图标，HUD 同步显示“敌人：状态 警觉 NN%”。
- 视野可视化：敌人地面视野扇（MeshInstance3D + 顶点色，随状态 青/黄/红），每 0.08 秒用物理射线截断，被墙/道具遮挡的部分不会画出；发现时扇形变红、头顶显示 `!`，起疑时变黄并显示 `?`。
- 脚步声与噪音：新增 autoload `SoundEvents`（`scripts/core/sound_events.gd`，信号 `noise_emitted(position, radius, source)`），玩家移动每 0.3 秒发出一次噪音事件（蹲 1.2 米 / 走 3.0 米 / 跑 5.5 米）；敌人在听力半径内听到后忽略视线，警觉至少抬到 0.75 并前往调查点；奔跑更容易引敌。
- 全局警戒：新增 autoload `AlertManager`（`scripts/core/alert_manager.gd`），敌人注册/反注册，提供全局最高警觉与发现敌人数，F3 调试面板显示（“全局警戒：NN% 发现敌人：N” + 每个敌人的状态/警觉/距离/视线状态/射线数）。
- 字体与界面：重新运行 `tools/subset_font.py`（含阶段 3 新增中文），`assets/fonts/NotoSansSC-Subset.otf` 为 162,104 B；主菜单标题改为“潜行 · 0.1 原型 / 阶段 3”，状态文案“阶段 3：巡逻敌人 · 视野 · 警觉条”。
- 清理：临时检查脚本 `tools/inspect_knight.gd` 已删除；保留 `tools/build_player_animations.gd`、`tools/verify_player_animations.gd`、`tools/stage2_test.gd`、`tools/stage3_test.gd`、`tools/smoke_test.gd`。

验证记录（本机 2027-01-01）：

- `godot --headless --path . --import` → exit 0；`godot --headless --quit-after 5` 正常退出。
- `tools/smoke_test.gd` → `SMOKE_OK`；`tools/stage2_test.gd` → `PASS=80 FAIL=0`、`STAGE2_OK`；`tools/stage3_test.gd` → `PASS=66 FAIL=0`、`STAGE3_OK`（近距满警觉帧=30 / 0.500 秒，远距约 2.500 秒，蹲下近距帧=53 / 0.883 秒，离开视线衰减、墙后/角度外不涨、噪音调查、F3 调试射线、全局警戒与 HUD 均通过）；`tools/verify_player_animations.gd` → exit 0。
- Web 导出：`--export-release "Web" build/web/index.html` → exit 0；未压缩总计 35,328,363 B（index.wasm 32,012,415、index.pck 2,978,376、index.js 282,807、index.html 5,441 等），满足 ≤ 40 MB；`GODOT_THREADS_ENABLED=false` 沿用之前配置；许可证复制到 `build/web/licenses/`。
- 浏览器实测（Chrome 159 无头 + CDP，1280×720，本地 `python -m http.server` 服务 `build/web`）：从阶段 3 主菜单点击“开始”进入训练场；巡逻时 HUD 显示“敌人：巡逻 警觉 0%”，Knight 地面视野扇为青色；玩家走到 (4.25, 1.08) 附近、敌人行至 C→D 路段时触发发现（HUD“敌人：发现！ 警觉 100%”，扇形变红，头顶 `!`）；绕到矮墙后脱离视线约 2 秒后衰减至 34%，显示“起疑 ?”与黄色扇形；F3 调试面板显示 29 条射线、位置、距离与“视线：遮挡/可见”，调试射线与碰撞胶囊可见；页面控制台仅 Godot/OpenGL 版本信息，无脚本报错（无头环境 WebGL ReadPixels 为性能提示）。
- 验收截图（本地 `build/`，不入库）：`stage3-browser-menu.png`、`stage3-browser-patrol.png`、`stage3-browser-patrol-2.png`、`stage3-browser-suspicious.png`（起疑 34%）、`stage3-browser-suspicious-debug.png`（起疑 52% + 调试射线/面板）、`stage3-browser-discovered.png`（发现 100%）、`stage3-browser-discovered-debug.png`（发现 100% + 调试射线/面板）；旧记录 `stage3-yard.png`、`stage3-t12.8.png` 等。
- 提交与推送：阶段 3 提交 `5f1baef`「阶段3: 巡逻敌人、视线遮挡、地面视野扇、警觉条与调试射线」已推送到 `main`；GitHub Actions 运行 `53124720854` 的 build 与 deploy 全部步骤成功。
- 线上验收：Chrome 159 无头 + CDP 在 1280×720 打开正式域名 `https://ikun-god.ccwu.cc/?v=stage3`：主菜单显示“阶段 3 / 阶段 3：巡逻敌人 · 视野 · 警觉条”；点击“开始”进入训练场，巡逻 Knight 与地面青色视野扇正常显示，HUD“敌人：巡逻 警觉 0%”；控制玩家走到 (4.95, 4.44) 附近后敌人发现玩家，HUD 变为“敌人：发现！ 警觉 100%”，视野扇变红，敌人头顶显示 `!`；F3 调试面板显示“全局警戒：100% 发现敌人：1”“距离：3.12 米 · 视线：可见 · 射线：29 条”，29 条调试视线射线可见。页面控制台仅 Godot/OpenGL 信息与无头环境的 WebGL ReadPixels 性能提示，无脚本报错。截图：`build/online-stage3-menu.png`、`online-stage3-yard.png`、`online-stage3-debug-1.png`、`online-stage3-pos.png`、`online-stage3-wait1.png`、`online-stage3-discovered.png`（验收产物，不入库）。
- 线上压缩传输实测（CDP Network，2027-01-01）：index.html 3,411 B (zstd) + index.js 71,392 B (gzip) + index.pck 2,889,083 B (gzip) + index.wasm 9,692,458 B (gzip) + index.png 21,947 B + index.icon.png 6,198 B = 12,684,489 B（约 12.1 MiB；音频 worklets 未计入）；满足压缩后 ≤ 40 MB。
- 说明/限制：本阶段是测试场地数值，敌人在发现后只是面向玩家，尚未接入阶段 4 的追击/搜索/返回与 1 秒抓捕；未新增触控按钮（沿用阶段 2 摇杆/蹲下/奔跑）。

### 2027-01-01 阶段 2（完成，等待用户验收）

本阶段新增/修改（只做阶段 2 范围，未实现敌人、目标、撤离、画质档位等后续内容）：

- 角色与动画素材：KayKit Rogue Hooded（CC0）+ KayKit Character Animations 1.1（CC0，均为 Kay Lousberg）。`assets/models/characters/kaykit/rogue_hooded.glb` 为游戏内角色；`tools/asset_sources/kaykit/` 保留三个 Rig_Medium 动画源 GLB；`tools/build_player_animations.gd` 生成 `assets/models/animations/kaykit/player_animations.res`（`stealth/idle`、`stealth/walk`、`stealth/run`、`stealth/crouch_idle`、`stealth/crouch_walk`，全部循环），`tools/verify_player_animations.gd` 校验轨道绑定和骨骼偏转。来源、修改说明与许可证见 `CREDITS.md`，许可证文本在 `licenses/`。
- 玩家：`scripts/player/player.gd` + `scenes/player/player.tscn`。CharacterBody3D 胶囊碰撞（半径 0.33、高 1.70，layer/mask 1）；WASD/方向键输入按固定斜 45° 相机平面投影（屏幕右 = (0.707, 0, -0.707)，屏幕前 = (-0.707, 0, -0.707)），角色朝向随移动方向转动；站立 3.4 m/s、蹲下 1.8 m/s、奔跑 5.6 m/s；C 切换蹲下、Shift 切换奔跑（互斥）；移动时播放对应动画（待机/行走/奔跑/蹲下待机/蹲行），0.15s 交叉切换。
- 噪音半径：蹲行 1.2 米、行走 3.0 米、奔跑 5.5 米，仅在移动时产生；当前阶段只在 HUD 显示，声音事件系统留待后续。
- 相机：`scripts/game/iso_camera_rig.gd`，正交投影尺寸 11、旋转 (-45°, 45°, 0)、偏移 (10, 14.142, 10)，以 8.0 平滑系数跟随玩家（含 0.9 米高度偏移），固定不旋转。
- 测试场地：`scripts/game/training_yard.gd` + `scenes/game/training_yard.tscn` + `config/level_config.gd`。24×18 地面（世界空间网格 shader `assets/materials/floor_grid.gdshader`）、4 面外墙 + 4 段内矮墙（StaticBody3D + 碰撞体、顶部亮条）、3 个箱子、2 个油桶、方向光实时阴影（2 splits，最大距离 45）与环境光；用于验证移动/碰撞/镜头，不是最终第一关。
- HUD 与触屏：`scripts/ui/hud.gd` + `scenes/ui/hud.tscn` + `scripts/ui/virtual_joystick.gd`。左上状态面板显示“移动模式 / 动作 / 噪音”，底部键位提示带底板；左下虚拟摇杆（260×260，半径 90，死区 0.12），右下“蹲下”“奔跑”按钮（240×92，切换式高亮）；`DisplayServer.is_touchscreen_available()` 自动决定是否显示触控层，F9 可强制切换；底部提示与按钮在手机上清晰可点。
- 调试：F3 打开右上调试面板（状态、动画资源、位置、水平速度、碰撞胶囊参数、噪音半径、触屏界面），同时在角色位置显示红色半透明碰撞胶囊；`--debug` 命令行参数可默认开启。
- 配置与输入：`config/movement_config.gd`（速度/加速度/减速度/转向/重力/胶囊/噪音半径/动画名与混合时间）、`config/camera_config.gd`、`config/level_config.gd`；`scripts/core/input_setup.gd` 运行时注册输入动作（WASD+方向键、C、Shift、F3、F9）。
- 主菜单：`scenes/main.tscn` 标题更新为“潜行 · 0.1 原型 / 阶段 2”，`scripts/main.gd` 点击“开始”切换到训练场（`res://scenes/game/training_yard.tscn`）；训练场内 Esc 返回主菜单。
- 字体：重新运行 `tools/subset_font.py`，当前子集 442 字符、其中 313 汉字，`assets/fonts/NotoSansSC-Subset.otf` 136,792 字节；新增文字后需再次运行。

验证记录（本机 2027-01-01）：

- `godot --headless --path . --import` → exit 0；`godot --headless --path . --quit-after 5` → exit 0。
- `godot --headless --fixed-fps 60 --path . --script tools/smoke_test.gd` → `SMOKE_OK`、exit 0（主菜单标题/按钮/状态，按下后切换 `current_scene=TrainingYard`）。
- `godot --headless --fixed-fps 60 --path . --script tools/stage2_test.gd` → `PASS=80 FAIL=0`、`STAGE2_OK`、exit 0。覆盖：相机正交/旋转/方向/跟随误差 0.0001；输入动作注册与 WASD+方向键绑定；站立/蹲下/奔跑速度、噪音、动画与 HUD 文字（实测 3.4/1.8/5.6 m/s，噪音 3.0/1.2/5.5 米）；触屏按钮接线与高亮；调试面板与碰撞胶囊显隐；触控层自动/强制显隐；真实 `InputEventScreenTouch` 摇杆输入驱动移动；矮墙/外墙碰撞（x=2.819、z=1.774、x=11.069、z=-8.069，最终 y=0.001）。
- Web 导出：`godot --headless --path . --export-release "Web" build/web/index.html` → exit 0；`index.html` 中 `GODOT_THREADS_ENABLED = false`；未压缩总计 33,943,227 B（index.wasm 32,012,415、index.js 282,807、index.pck 1,593,240、index.html 5,441、音频 worklets 10,266、图标 39,058）。许可证已复制到 `build/web/licenses/` 并随构建发布。
- 浏览器实测（Chrome 159 无头 + CDP，本地 `python -m http.server` 服务 build/web，1280×720）：桌面模式（maxTouchPoints=0）从主菜单点击“开始”进入训练场；按住 W 行走、C 蹲行、Shift+W 奔跑时 HUD 的移动模式/动作/噪音实时正确（站立/行走/中 3.0 米、蹲下/蹲行/小 1.2 米、奔跑/奔跑/大 5.5 米）；F3 显示调试面板与碰撞胶囊；Esc 返回主菜单。手机模拟（`Emulation.setTouchEmulationEnabled` maxTouchPoints=5、mobile 视口）：触控层自动显示，真实触摸事件拖动虚拟摇杆可移动，点击“蹲下”“奔跑”按钮能切换模式并高亮，状态与动画同步更新。无脚本报错；仅有 WebGL ReadPixels 性能提示与音频需用户手势的提示（无害）。
- 验收截图（本地 `build/`，不入库）：`final-menu.png`、`final-desktop-yard.png`、`final-desktop-walk.png`、`final-desktop-crouch.png`、`final-desktop-run.png`、`final-desktop-debug.png`、`final-desktop-back-menu.png`、`final-touch-yard.png`、`final-touch-walk.png`、`final-touch-crouch.png`、`final-touch-sprint.png`。
- 说明：无头测试在 64×64 窗口下 `expand` 拉伸会使逻辑视口变成 1280×1280（摇杆 rect 随视口变化属测试窗口现象）；真实 1280×720 浏览器视口已验证布局正确。角色自带武器网格已在玩家脚本中隐藏；鼠标当前用于 UI 点击与拖动虚拟摇杆（桌面调试），角色位移由键盘/触屏摇杆完成，鼠标瞄准/交互留待后续阶段按需接入。
- 提交与推送：阶段 2 提交 `4f56025`「阶段2: 玩家移动/蹲下与奔跑、碰撞、正交相机、角色动画与触控界面」已推送到 `main`；GitHub Actions 运行 `53120161802` 的 build 与 deploy 全部步骤成功（含字体重裁、无头导入、Web 导出、Pages 部署）。
- 线上验收：Chrome 159 无头 + CDP 在 1280×720 打开正式域名 `https://ikun-god.ccwu.cc/?v=stage2`：主菜单显示“阶段 2”，点击开始进入训练场；按住 W 行走时 HUD 显示“站立 / 行走 / 中 · 3.0 米”；F3 显示调试面板与碰撞胶囊，位置坐标正常更新。无脚本错误；无头环境仅有音频自动播放/音频设备提示（不影响游玩）。截图：`build/online-stage2-menu.png`、`online-stage2-yard.png`、`online-stage2-walk.png`、`online-stage2-debug.png`。
- 线上压缩传输实测（CDP Network，2027-01-01）：index.html 3,181 B (zstd) + index.js 71,501 B (gzip) + index.pck 1,515,758 B (gzip) + index.wasm 9,692,597 B (gzip) + index.png 22,016 B + index.icon.png 6,130 B = 11,311,183 B（约 11.31 MB；音频 worklets 在无音频触发时未计入，约 10 KB 级）。满足首次加载压缩后 ≤ 40 MB 目标。
- 限制：本阶段场景为测试场地，尚无敌人、警觉条、目标物品、撤离点、胜负界面与画质档位。
