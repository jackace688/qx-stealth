extends RefCounted
## 0.3 通缉星级配置：星级上限、各星级消星倒计时、升星条件、搜索范围倍率与显示参数。
## 时间单位：秒；星级范围：0..MAX_STARS。调整通缉难度只改本文件。

const MAX_STARS := 3

# ---- 消星倒计时：脱离所有敌人视线后开始，再次被看到则取消并重置 ----
const COUNTDOWN_SECONDS := [10.0, 18.0, 28.0]

# ---- 升星：再次被发现（新进入追击）或持续被追捕达到该秒数 ----
const PURSUIT_ESCALATE_SECONDS := 4.0

# ---- 共享目击位置 ----
## 其他敌人看到的玩家位置变化超过该距离时才向正在搜索的敌人广播，避免每帧重置搜索。
const SHARED_POSITION_MIN_MOVE := 0.35

# ---- 2/3 星搜索增强倍率（下标 = 星级 - 1） ----
const SEARCH_DURATION_MULTIPLIERS := [1.0, 1.6, 2.4]
const SEARCH_SCAN_HALF_ANGLE_MULTIPLIERS := [1.0, 1.35, 1.7]
const SEARCH_SCAN_SPEED_MULTIPLIERS := [1.0, 1.15, 1.3]

# ---- 消星加速：躲藏柜 / 换装（换装接口预留，当前未启用） ----
const HIDE_COUNTDOWN_MULTIPLIER := 2.0
const OUTFIT_COUNTDOWN_MULTIPLIER := 2.0

# ---- HUD 显示 ----
const STAR_FULL := "★"
const STAR_EMPTY := "☆"
const COLOR_STAR := Color(1.0, 0.84, 0.36, 1.0)
const COLOR_STAR_COUNTDOWN := Color(1.0, 0.55, 0.20, 1.0)
const COLOR_STAR_COUNTDOWN_DIM := Color(1.0, 0.55, 0.20, 0.22)
const COLOR_COUNTDOWN_TEXT := Color(1.0, 0.74, 0.45, 1.0)
const BLINK_INTERVAL := 0.3
