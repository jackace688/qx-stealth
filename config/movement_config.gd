extends RefCounted
## 玩家移动、动画与脚步声数值。
## 调整阶段 2 的手感只改这里；阶段 3 的敌人听觉会复用 NOISE_*_RADIUS。
## 速度单位：米/秒；噪音半径单位：米。

const WALK_SPEED := 3.4
const SPRINT_SPEED := 5.6
const CROUCH_SPEED := 1.8
const ACCELERATION := 30.0
const DECELERATION := 36.0
const TURN_SPEED := 14.0
const GRAVITY := 25.0

## 碰撞体与模型比例（KayKit Rogue 原始身高约 2.25，缩放后约 1.8）。
const MODEL_SCALE := 0.8
const CAPSULE_RADIUS := 0.33
const CAPSULE_HEIGHT := 1.7
const COLLISION_LAYER := 1
## 层 1 = 墙/地面/玩家；层 4 = 可推动手推车。玩家掩码包含 4 才能顶住车推动。
const COLLISION_MASK := 5

## 噪音半径：蹲下最小、奔跑最大。站立行走居中。
const WALK_NOISE_RADIUS := 3.0
const SPRINT_NOISE_RADIUS := 5.5
const CROUCH_NOISE_RADIUS := 1.2
## 移动时每隔多少秒发出一次脚步声噪音事件（供敌人听觉使用）。
const NOISE_EMIT_INTERVAL := 0.3

## 0.4 体力条：奔跑消耗体力，耗尽后自动退出奔跑；停止奔跑一段时间后恢复。
const STAMINA_MAX := 100.0
const STAMINA_DRAIN_PER_SECOND := 18.0
const STAMINA_REGEN_PER_SECOND := 13.0
const STAMINA_REGEN_DELAY := 0.9
const STAMINA_SPRINT_MIN := 12.0
const STAMINA_IDLE_REGEN_MULTIPLIER := 1.35
const STAMINA_CROUCH_REGEN_MULTIPLIER := 1.1

## 玩家动画库中的五个标准片段（见 tools/build_player_animations.gd）。
const ANIM_LIBRARY_NAME := "stealth"
const ANIMATION_LIBRARY_PATH := "res://assets/models/animations/kaykit/player_animations.res"
const ANIM_IDLE := "stealth/idle"
const ANIM_WALK := "stealth/walk"
const ANIM_RUN := "stealth/run"
const ANIM_CROUCH_IDLE := "stealth/crouch_idle"
const ANIM_CROUCH_WALK := "stealth/crouch_walk"
const ANIM_BLEND_TIME := 0.15

## 调试碰撞体显示颜色（半透明红色）。
const DEBUG_CAPSULE_COLOR := Color(1.0, 0.32, 0.32, 0.38)
