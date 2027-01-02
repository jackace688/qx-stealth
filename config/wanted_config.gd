extends RefCounted
## 通缉星级配置：星级上限（5 星）、梯度降星倒计时、升星条件、4/5 星增援、
## 5 星撤离点封锁、搜索范围倍率与显示参数。
## 时间单位：秒；星级范围：0..MAX_STARS。调整通缉难度只改本文件。

const MAX_STARS := 5

# ---- 梯度降星倒计时：脱离所有敌人视线后开始，再次被看到则取消并重置 ----
# 5→4→3→2→1→0：每一级都需要连续 5 秒未被发现，然后降低 1 星；
# 1 星倒计时结束后清空通缉。数组下标 = 当前星级 - 1，可分别调整每一级时长。
const COUNTDOWN_SECONDS := [5.0, 5.0, 5.0, 5.0, 5.0]
const FIVE_STAR_DEESCALATE_TO := 4

# ---- 升星：再次被发现（新进入追击）或持续被追捕达到该秒数 ----
const PURSUIT_ESCALATE_SECONDS := 4.0

# ---- 共享目击位置 ----
## 其他敌人看到的玩家位置变化超过该距离时才向正在搜索的敌人广播，避免每帧重置搜索。
const SHARED_POSITION_MIN_MOVE := 0.35

# ---- 2~5 星搜索增强倍率（下标 = 星级 - 1） ----
const SEARCH_DURATION_MULTIPLIERS := [1.0, 1.6, 2.4, 3.0, 3.6]
const SEARCH_SCAN_HALF_ANGLE_MULTIPLIERS := [1.0, 1.35, 1.7, 1.85, 2.0]
const SEARCH_SCAN_SPEED_MULTIPLIERS := [1.0, 1.15, 1.3, 1.4, 1.5]

# ---- 4/5 星增援与 5 星强化 ----
const REINFORCEMENTS_AT_FOUR_STARS := 2
const REINFORCEMENTS_AT_FIVE_STARS := 4
const MAX_TOTAL_ENEMIES := 8
const REINFORCEMENT_MIN_PLAYER_DISTANCE := 7.0
const REINFORCEMENT_HARD_MIN_PLAYER_DISTANCE := 4.0
const REINFORCEMENT_MIN_ENEMY_DISTANCE := 1.4
const FIVE_STAR_ENEMY_VISION_MULTIPLIER := 1.2
const FIVE_STAR_ENEMY_SPEED_MULTIPLIER := 1.15
const EXTRACTION_LOCK_STAR := 5

# ---- 消星加速：躲藏柜 / 换装（换装接口预留，当前未启用） ----
const HIDE_COUNTDOWN_MULTIPLIER := 2.0
const OUTFIT_COUNTDOWN_MULTIPLIER := 2.0

# ---- HUD 显示 ----
const STAR_FULL := "★"
const STAR_EMPTY := "☆"
const COLOR_STAR := Color(1.0, 0.84, 0.36, 1.0)
const COLOR_STAR_MAX := Color(1.0, 0.36, 0.30, 1.0)
const COLOR_REINFORCEMENT := Color(1.0, 0.32, 0.26, 1.0)
const COLOR_STAR_COUNTDOWN := Color(1.0, 0.55, 0.20, 1.0)
const COLOR_STAR_COUNTDOWN_DIM := Color(1.0, 0.55, 0.20, 0.22)
const COLOR_COUNTDOWN_TEXT := Color(1.0, 0.74, 0.45, 1.0)
const BLINK_INTERVAL := 0.3
