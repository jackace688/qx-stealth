# CREDITS

本文件记录所有第三方素材的来源与许可证。新增素材时同步更新，并把许可证文本放入 `licenses/`。

## 字体（阶段 1 引入）

### Noto Sans SC Regular

- 文件：`tools/font_source/NotoSansSC-Regular.otf`（原始字体，不参与游戏导出）；`assets/fonts/NotoSansSC-Subset.otf`（游戏内子集，由 `tools/subset_font.py` 生成）
- 来源：Google Fonts / Noto 项目 — <https://fonts.google.com/noto/specimen/Noto+Sans+SC>
- 版权：© 2014-2021 Adobe (<http://www.adobe.com/>)
- 许可证：SIL Open Font License 1.1 — 见 `licenses/NotoSansSC-OFL.txt`（该文件同时随 Web 构建发布在 `licenses/` 目录）
- 用途：游戏内全部中文与界面文字

## 3D 模型与动画

- 仅使用授权明确的免费素材，优先 CC0；CC-BY 素材在此署名。

### KayKit Character Pack: Adventurers 1.0 — Rogue Hooded（阶段 2 引入）

- 作者：Kay Lousberg（KayKit）
- 文件：`assets/models/characters/kaykit/rogue_hooded.glb`（原始包中的 `Characters/gltf/Rogue_Hooded.glb`，另有 Godot 导入生成的贴图 `rogue_hooded_rogue_texture.png`）
- 来源：<https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0>（commit `672074b73ba276876a19e8816ecdc5241817ab47`）；官方 itch 页面 <https://kaylousberg.itch.io/kaykit-adventurers>；作者资产页 <https://kaylousberg.com/game-assets>
- 许可证：CC0 1.0 Universal（Kay Lousberg）— 见 `licenses/KayKit-Adventurers-CC0.txt`
- 用途：玩家角色模型（低多边形盗贼，游戏内缩放 0.8）。游戏内隐藏了未使用的武器网格（`Knife_Offhand`、`1H_Crossbow`、`2H_Crossbow`、`Knife`、`Throwable`）；该包自带的 76 个动画未在游戏内使用，改由下方动画包驱动。

### KayKit Character Pack: Adventurers 1.0 — Knight（阶段 3 引入）

- 作者：Kay Lousberg（KayKit）
- 文件：`assets/models/characters/kaykit/knight.glb`（原始包中的 `Characters/gltf/Knight.glb`，另有 Godot 导入生成的贴图 `knight_knight_texture.png`）
- 来源：<https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0>（commit `672074b73ba276876a19e8816ecdc5241817ab47`）；官方 itch 页面 <https://kaylousberg.itch.io/kaykit-adventurers>；作者资产页 <https://kaylousberg.com/game-assets>
- 许可证：CC0 1.0 Universal（Kay Lousberg）— 见 `licenses/KayKit-Adventurers-CC0.txt`
- 用途：巡逻敌人模型（低多边形骑士，游戏内缩放 0.8）。游戏内隐藏了未使用的武器/盾牌网格（`1H_Sword_Offhand`、`Badge_Shield`、`Rectangle_Shield`、`Round_Shield`、`Spike_Shield`、`1H_Sword`、`2H_Sword`）；该包自带动画未在游戏内使用，敌人复用下方 Character Animations 生成的 `stealth/*` 动画库（同为 KayKit Rig_Medium 骨架）。

### KayKit Character Animations 1.1（阶段 2 引入）

- 作者：Kay Lousberg（KayKit）
- 文件：`tools/asset_sources/kaykit/rig_medium_general.glb`、`rig_medium_movement_basic.glb`、`rig_medium_movement_advanced.glb`（来自官方包 `Animations/gltf/Rig_Medium/`，仅作为生成源，不参与游戏导出）；游戏内使用的 `assets/models/animations/kaykit/player_animations.res` 由 `tools/build_player_animations.gd` 合并生成
- 来源：<https://kaylousberg.com/game-assets/character-animations>；下载包 <https://kaylousberg.itch.io/kaykit-character-animations>（Free 1.1）
- 许可证：CC0 1.0 Universal（Kay Lousberg）— 见 `licenses/KayKit-Character-Animations-CC0.txt`
- 修改说明：从上述三个 GLB 中抽取 `Idle_A`、`Walking_A`、`Running_A`、`Crouching`、`Sneaking` 五段动画，重命名并循环化为 `stealth/idle`、`stealth/walk`、`stealth/run`、`stealth/crouch_idle`、`stealth/crouch_walk`，轨道绑定到 KayKit Rig_Medium 骨架（`Rogue_Hooded` 与 `Knight` 共用）；未改变原素材许可条款。

## 环境模型与贴图（0.5 模型贴图升级，2027-01-02 引入）

- 以下内容均为本项目原创生成，不含第三方素材；项目将其以 CC0 1.0 Universal 公有领域贡献发布，许可证声明见 `licenses/Project-Generated-CC0.txt`。

### 环境贴图（6 张，512×512）

- 文件：`assets/textures/floor_tiles.png`、`wall_panel.png`、`wall_top.png`、`crate_wood.png`、`metal_drum.png`、`metal_door.png`
- 生成：`tools/generate_textures.py`（Python + NumPy + Pillow，固定随机种子，正弦/噪声程序化生成）
- 用途（2027-01-02 第二轮按用户参考图重做）：`floor_tiles.png` 深蓝灰石板 2×2 板缝与磨损，用于所有地面；`wall_panel.png` 暖灰石砌错缝大块与风化纹理，用于墙体石材面；`wall_top.png` 浅色石质压顶/顶面纹理，用于墙顶与压顶带；`crate_wood.png` 暖棕横向木板与钉头，用于木箱/木色掩体；`metal_drum.png` 拉丝钢与锈迹，用于油桶、柜体与把手；`metal_door.png` 双开钢门/横档/铆钉，用于躲藏柜柜门。

### UI 图标（0.5 生命系统新增）

- 文件：`assets/ui/heart_full.png`、`assets/ui/heart_half.png`、`assets/ui/heart_empty.png`、`assets/ui/item_small_medkit.png`、`assets/ui/item_large_medkit.png`
- 生成：`tools/generate_ui_icons.py`（Python + Pillow 程序绘制，4× 超采样；心形满/半/空三态 + 5 格背包的小药包/大药包图标）
- 生成：`tools/generate_menu_art.py`（Python + NumPy + Pillow 程序化绘制）→ `assets/ui/menu_hero.png`（主菜单左侧专用宽幅场景插图，1600×720，2027-01-02 按用户 m07366 重新设计：潜行特工、目标芯片、撤离点、潜行路线与背向守卫）与 `assets/ui/loading_art.png`（关卡/随机地图加载遮罩背景，1600×900，本次未改动，并由 `tools/subset_font.py` 以 base64 内嵌到 `export/web_shell.html`）；均为项目原创 CC0。
- 用途：HUD 顶部生命值显示（3 颗心，按半心扣血）与 5 格背包中的药品图标；项目原创，不含第三方素材。
- 许可证：CC0 1.0 Universal（项目原创贡献）— 见 `licenses/Project-Generated-CC0.txt`

### Blender 环境模型（GLB）

- 文件：`assets/models/environment/crate.glb`、`barrel.glb`、`beveled_beam.glb`、`lamp.glb`（手推车 `cart.glb` 已按用户要求移除）
- 生成：`tools/blender/build_environment_kit.py`（Blender 5.3.1 无界面脚本；倒角、木箱板条/垫木/横档、油桶箍/肋环、倒角梁单元立方体、石座铸铁灯笼路灯）
- 用途：木箱/木箱掩体、金属油桶、带倒角的屏障/立柱、路灯（八角石座+收口环+装饰节锥形灯杆+六角灯笼框架/灯罩/宝顶，`LampMetal`/`LampGlass` 两个网格由 Godot 材质覆盖）；碰撞体仍由 Godot 侧按关卡/生成器尺寸创建。门洞/门楣自 2027-01-02 第二轮起不再使用独立门框模型，而是直接并入 `scripts/game/training_yard.gd` 的 3D 合并墙体网格，保证墙顶、门楣与门洞侧壁无缝且无共面闪烁。

- 危险区模型（2027-01-02，用户 m06650 要求重做）：`assets/models/hazards/fire_zone.glb`（`FireZone` 根节点：炭块 `Charred`、分层发光锥形火舌 `FlameRed`/`FlameOrange`/`FlameHot`、火星 `Ember`）、`assets/models/hazards/gas_zone.glb`（`GasZone` 根节点：`SmokeLight`/`SmokeMid`/`SmokeDark` 低模烟团与 `Bubble` 气泡）；生成脚本 `tools/blender/build_hazard_zones.py`（Blender 5.3.1 无界面，原创低模几何体）；地面发光虚线环/渐变由 `assets/materials/hazard_zone.gdshader`（Godot Shader）绘制，火焰/毒气动画与伤害逻辑在 `scripts/game/hazard_zone.gd`。均为项目原创，CC0 1.0 Universal（见 `licenses/Project-Generated-CC0.txt`）。

## 音效 / 音乐

### 程序合成音效（0.5 引入，2027-01-02）

- 文件：`assets/audio/sfx/*.wav`（23 个短音效：脚步 3 种、警觉/发现、追击/搜索、通缉升星/消星、电击器、消音手枪、地雷爆炸、石子投掷/落地、普通拾取/装备拾取、躲藏/出柜、眩晕、目标收集、胜利、失败、UI 点击）；旧版程序合成 `music_menu.wav`/`music_game.wav` 已移除
- 生成：`tools/generate_audio.py`（Python + NumPy，固定随机种子程序合成，单声道 16-bit PCM、22050 Hz），全部为本项目原创，不含任何第三方采样
- 许可证：CC0 1.0 Universal（项目原创贡献）— 见 `licenses/Project-Generated-CC0.txt`

### 用户提供背景音乐（0.5 起逐步增加，2027-01-02）

- 文件（按播放顺序）：
  - `assets/audio/music/mission_theme.mp3`（约 2.8 MB，用户聊天原文件 `bfcee0ed711244f19ddbcd9f9accba08.mp3`）
  - `assets/audio/music/track_01.mp3`（约 0.98 MB，用户聊天原文件 `2ef2ebc0b57345c88b1630a7b9fb9e22.mp3`）
  - `assets/audio/music/track_02.mp3`（约 3.1 MB，用户聊天原文件 `551ec14430714aedb1fbb9f4a55e5ba3.mp3`）
- 用途：按用户要求从开局起按上述顺序各播放一次，不循环、不提前切换；阵亡/胜利/返回菜单继续播放。以后新增曲目只需把 mp3 放进 `assets/audio/music/` 并追加到 `config/audio_config.gd` 的 `MUSIC_PLAYLIST` 末尾。
- 授权说明：该文件由用户提供；如对外公开发布，请确认已获得原作者/权利方授权
- 用途：由 `scripts/core/audio_manager.gd`（autoload `AudioManager`）统一播放；音量与静音设置由 `config/audio_config.gd` 管理并持久化到 `user://settings.cfg`；主菜单“音量”按钮循环 0/25/50/75/100%，M 键静音
