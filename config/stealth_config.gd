extends RefCounted
## 0.2 潜行深度：躲藏柜与石子的全部数值集中在这里。
## 长度单位为米，时间单位为秒；调整手感只需要改本文件。

# ---- 躲藏柜 ----
const CABINET_SIZE := Vector3(1.1, 1.95, 0.9)
const CABINET_BODY_COLOR := Color(0.30, 0.25, 0.20, 1.0)
const CABINET_DOOR_COLOR := Color(0.38, 0.32, 0.25, 1.0)
const CABINET_TRIM_COLOR := Color(0.50, 0.44, 0.36, 1.0)
const CABINET_HANDLE_COLOR := Color(0.80, 0.70, 0.48, 1.0)
const CABINET_LABEL_COLOR := Color(0.95, 0.84, 0.62, 1.0)
const CABINET_DEBUG_COLOR := Color(0.55, 0.95, 1.0, 0.95)
const CABINET_INTERACT_DISTANCE := 1.5
## 敌人搜索时走到躲藏柜旁持续检查的时长（秒）；超过后判定找到玩家。
const CABINET_INSPECT_DISTANCE := 1.45
const CABINET_INSPECT_HOLD_SECONDS := 0.8

# ---- 石子 ----
const STARTING_STONES := 3
const MAX_STONES := 5
const STONE_THROW_RANGE := 8.0
const STONE_THROW_SPEED := 12.0
const STONE_THROW_COOLDOWN := 0.45
const STONE_THROW_START_HEIGHT := 0.7
const STONE_DETECT_HEIGHT := 0.5
const STONE_ARC_HEIGHT := 0.7
const STONE_NOISE_RADIUS := 6.0
const STONE_PICKUP_RADIUS := 0.95
const STONE_PICKUP_DEFAULT_AMOUNT := 1
const STONE_COLOR := Color(0.62, 0.64, 0.68, 1.0)
const STONE_LABEL_COLOR := Color(0.86, 0.90, 0.96, 1.0)
const STONE_DEBUG_COLOR := Color(1.0, 0.80, 0.38, 0.95)
