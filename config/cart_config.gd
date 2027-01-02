extends RefCounted
## 0.5 互动手推车数值配置。
## 规则：按住互动键（E / 触屏“互动”）推动，松手后滑行减速停下；
## 滚动会发出噪音引敌、撞到敌人眩晕 5 秒、碾过地雷引爆地雷；车体不阻挡敌人视线。

const PUSH_SPEED := 1.75
const PUSH_ACCELERATION := 7.5
const SLIDE_DECELERATION := 6.0
const INTERACT_DISTANCE := 1.75

## 车体：宽(x) 高(y) 深(z)，碰撞盒略微离地避免 Floating 车身擦到地面。
const BODY_SIZE := Vector3(1.15, 1.05, 1.3)
const BODY_BOTTOM_OFFSET := 0.05

const HIT_RADIUS := 0.95
const HIT_MIN_SPEED := 0.65
const ENEMY_STUN_SECONDS := 5.0
const HIT_COOLDOWN := 0.8

const NOISE_RADIUS := 5.5
const NOISE_INTERVAL := 0.35
const NOISE_MIN_SPEED := 0.4
const WALL_CRASH_MIN_SPEED := 1.2

const LANDMINE_TRIGGER_RADIUS := 0.95

## 随机地图每局 1–2 辆（generator 读取 level_spec 的 CART_COUNT_MIN/MAX）。
## 手工三关每关 2 辆，位置避开出生点、墙、箱子、桶、柜子、石子、灯、地雷与撤离点。
const MANUAL_LEVEL_CARTS := {
	0: [
		Vector3(-7.6, 0.0, 7.4),
		Vector3(6.4, 0.0, -2.4),
	],
	1: [
		Vector3(7.9, 0.0, 7.5),
		Vector3(-1.0, 0.0, -4.7),
	],
	2: [
		Vector3(1.8, 0.0, 6.2),
		Vector3(8.0, 0.0, 4.5),
	],
}


static func get_manual_carts(level_index: int) -> Array:
	var carts: Variant = MANUAL_LEVEL_CARTS.get(level_index, [])
	if carts is Array:
		return carts as Array
	return []
