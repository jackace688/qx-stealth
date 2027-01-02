extends RefCounted
## 阶段 4 敌人配置：巡逻、视野/视线、警觉条、听觉、追击/搜索/返回、抓捕与调试显示数值全部集中在这里。
## 视野范围、警觉条上涨/下降、蹲下系数、噪音调查时间等调整只改本文件。
## 坐标与长度单位：米；角度单位：度；时间单位：秒；警觉值范围 0..1。

# ---- 移动与物理 ----
const PATROL_SPEED := 1.55
const INVESTIGATE_SPEED := 2.1
const CHASE_SPEED := 3.0
const SEARCH_SPEED := 2.2
const RETURN_SPEED := 1.7
const MOVE_ACCELERATION := 16.0
const MOVE_DECELERATION := 20.0
const GRAVITY := 25.0
const TURN_SPEED := 7.0
const WAYPOINT_REACH_DISTANCE := 0.3
const WAYPOINT_WAIT_SECONDS := 0.9

const COLLISION_LAYER := 2  # 敌人只和世界（layer 1）碰撞，不阻挡玩家
const COLLISION_MASK := 1
const CAPSULE_RADIUS := 0.36
const CAPSULE_HEIGHT := 1.75
const MODEL_SCALE := 0.8

# ---- 模型与动画（KayKit Knight，复用玩家动画库的 stealth 片段） ----
const MODEL_PATH := "res://assets/models/characters/kaykit/knight.glb"
const WEAPON_MESH_NAMES := ["1H_Sword_Offhand", "Badge_Shield", "Rectangle_Shield", "Round_Shield", "Spike_Shield", "1H_Sword", "2H_Sword"]
const ANIM_LIBRARY_NAME := "stealth"
const ANIMATION_LIBRARY_PATH := "res://assets/models/animations/kaykit/player_animations.res"
const ANIM_IDLE := "stealth/idle"
const ANIM_WALK := "stealth/walk"
const ANIM_RUN := "stealth/run"
const RUN_ANIM_THRESHOLD := 2.2
const ANIM_BLEND_TIME := 0.15

# ---- 视野与视线判断 ----
## 视野最大距离、半视角（全角 = 2 * 半角）。
const VIEW_DISTANCE := 7.5
const VIEW_HALF_ANGLE_DEGREES := 35.0
## 近处/远处的分界距离：用于把警觉满值时间在 ALERT_FILL_TIME_NEAR 与 _FAR 间插值。
const VIEW_NEAR_DISTANCE := 1.5
const VIEW_EYE_HEIGHT := 1.35
const VIEW_TARGET_HEIGHT := 1.0
const VIEW_COLLISION_MASK := 1
const VIEW_EXCLUDE_PLAYER := true

# ---- 地面视野显示与调试射线 ----
## 地面视野扇区不需要每帧重建：降低射线数与刷新频率，明显减轻 Web/手机的物理与网格开销。
const VISION_RAYS := 16
const VISION_UPDATE_INTERVAL := 0.22
const VISION_PHASE_STEP := 0.055
## 视线射线与头顶警觉条不需要每物理帧刷新：降低射线检测与 CanvasItem 更新开销。
const SIGHT_CHECK_INTERVAL := 0.05
const ALERT_UI_UPDATE_INTERVAL := 0.05
const VISION_PLANE_HEIGHT := 0.045
const VISION_COLOR_PATROL := Color(0.35, 0.82, 0.96, 0.26)
const VISION_COLOR_SUSPICIOUS := Color(1.0, 0.82, 0.30, 0.34)
const VISION_COLOR_DISCOVERED := Color(1.0, 0.32, 0.26, 0.38)
const VISION_COLOR_CHASE := Color(1.0, 0.22, 0.18, 0.42)
const VISION_COLOR_SEARCH := Color(1.0, 0.62, 0.25, 0.36)
const VISION_COLOR_RETURN := Color(0.45, 0.76, 0.95, 0.24)
const VISION_EDGE_ALPHA_FACTOR := 0.45
const DEBUG_RAY_COLOR := Color(0.55, 0.92, 1.0, 0.9)
const DEBUG_CAPSULE_COLOR := Color(1.0, 0.32, 0.32, 0.38)

# ---- 警觉条与状态阈值 ----
## 视野内满值时间：约 0.5 秒（近处）到约 2.5 秒（远处）。
const ALERT_FILL_TIME_NEAR := 0.5
const ALERT_FILL_TIME_FAR := 2.5
## 离开视野后每秒下降量（满值约 4.5 秒降到 0）。
const ALERT_DECAY_PER_SECOND := 0.22
## 蹲下时警觉上涨倍率（越小越慢）。
const CROUCH_ALERT_MULTIPLIER := 0.55
const SUSPICION_THRESHOLD := 0.35
const DISCOVERY_THRESHOLD := 1.0
const DISCOVERED_EXIT_THRESHOLD := 0.65
const SUSPICION_EXIT_THRESHOLD := 0.06

# ---- 阶段 4：发现反应、追击、搜索、返回与抓捕 ----
## 发现(!) 到开始追击的反应停顿；露出破绽的窗口。
const DISCOVERY_REACTION_SECONDS := 0.45
## 追击中丢失视线后的宽限时间（继续冲向最后目击点），超过后进入搜索。
const CHASE_LOSE_SIGHT_SECONDS := 0.7
## 搜索持续时间，超时后返回巡逻路线。
const SEARCH_DURATION_SECONDS := 5.0
## 搜索时到达最后目击点的判定距离，以及原地张望的摆头半角与速度。
const SEARCH_ARRIVE_DISTANCE := 0.6
const SEARCH_SCAN_HALF_ANGLE_DEGREES := 55.0
const SEARCH_SCAN_SPEED_DEGREES := 60.0
const RETURN_ARRIVE_DISTANCE := 0.35
## 近身距离与持续被抓时间：进入范围后必须连续累计满 1 秒才算抓住；离开/被遮挡即清零。
const CAPTURE_DISTANCE := 1.15
const CAPTURE_HOLD_SECONDS := 1.0

# ---- 听觉（奔跑等脚步噪音会引来敌人） ----
## 每听到一次噪音事件，警觉值至少增加/最多抬升的量与上限（听觉不会直接到“发现”）。
const NOISE_ALERT_GAIN := 0.35
const NOISE_ALERT_CAP := 0.75
## 听到噪音后前往最后声源位置的调查时长（秒）与到达判定距离。
const NOISE_INVESTIGATE_SECONDS := 3.5
const NOISE_ARRIVE_DISTANCE := 0.55

# ---- 头顶警觉条与状态符号（3D 朝向相机的 UI） ----
const ALERT_UI_HEIGHT := 2.3
const ALERT_BAR_WIDTH := 1.25
const ALERT_BAR_HEIGHT := 0.14
const ALERT_BAR_BACKGROUND_COLOR := Color(0.03, 0.05, 0.08, 0.82)
const ALERT_BAR_FILL_COLORS := [
	Color(0.35, 0.82, 0.96, 0.9),
	Color(1.0, 0.82, 0.30, 0.95),
	Color(1.0, 0.32, 0.26, 0.95),
	Color(1.0, 0.20, 0.16, 0.98),
	Color(1.0, 0.62, 0.25, 0.95),
	Color(0.55, 0.80, 0.98, 0.88),
]
const ALERT_ICON_FONT_PATH := "res://assets/fonts/NotoSansSC-Subset.otf"
const ALERT_ICON_FONT_SIZE := 96
const ALERT_ICON_PIXEL_SIZE := 0.0055
const ALERT_ICON_OFFSET_Y := 0.34
const ALERT_ICON_TEXT_PATROL := ""
const ALERT_ICON_TEXT_SUSPICIOUS := "?"
const ALERT_ICON_TEXT_DISCOVERED := "!"
const ALERT_ICON_TEXT_SEARCH := "?"
const ALERT_ICON_TEXT_RETURN := "…"
const ALERT_ICON_COLOR_PATROL := Color(0.92, 0.96, 1.0, 0.95)
const ALERT_ICON_COLOR_SUSPICIOUS := Color(1.0, 0.86, 0.35, 1.0)
const ALERT_ICON_COLOR_DISCOVERED := Color(1.0, 0.36, 0.30, 1.0)
const ALERT_ICON_COLOR_SEARCH := Color(1.0, 0.78, 0.35, 1.0)
const ALERT_ICON_COLOR_RETURN := Color(0.72, 0.88, 1.0, 0.95)
