extends RefCounted
## 0.4 环境危险物（地雷）数值配置。
## 地雷效果 = 眩晕玩家 / 炸晕敌人 + 引敌噪音 + 通缉升 1 星；扔出的石子也可以引爆地雷。

const LANDMINE_TRIGGER_RADIUS := 1.15
const LANDMINE_BLAST_RADIUS := 3.2
const LANDMINE_PLAYER_STUN_SECONDS := 2.0
const LANDMINE_ENEMY_STUN_SECONDS := 3.5
const LANDMINE_WANTED_STARS := 1
const LANDMINE_NOISE_RADIUS := 14.0
const LANDMINE_STONE_TRIGGER_RADIUS := 1.5
const LANDMINE_BLINK_PERIOD := 0.9
const LANDMINE_BODY_COLOR := Color(0.22, 0.25, 0.31, 1.0)
const LANDMINE_LED_COLOR := Color(1.0, 0.22, 0.16, 1.0)
const LANDMINE_FLASH_COLOR := Color(1.0, 0.62, 0.25, 1.0)

## 0.5 拆雷：靠近地雷按互动键开始，1 秒完成；中途移动/眩晕/离开会打断。
const LANDMINE_DEFUSE_SECONDS := 1.0
const LANDMINE_DEFUSE_DISTANCE := 1.9
const LANDMINE_DEFUSE_CANCEL_DISTANCE := 2.6
const LANDMINE_DEFUSE_ANCHOR_TOLERANCE := 0.5

## 手工三关追加的地雷与武器拾取点（坐标需避开墙、箱子、桶、柜子、石子和灯柱）。
const MANUAL_LEVEL_EXTRAS := {
	0: {
		"landmines": [
			Vector3(5.0, 0.0, -1.9), Vector3(-2.5, 0.0, 1.8), Vector3(7.8, 0.0, 2.6),
			Vector3(-8.6, 0.0, 0.2), Vector3(0.4, 0.0, 4.2), Vector3(-1.6, 0.0, -6.7),
		],
		"weapon_pickups": [
			{"kind": "pistol", "position": Vector3(4.6, 0.0, 1.6)},
			{"kind": "ammo", "position": Vector3(-3.6, 0.0, 5.6)},
			{"kind": "ammo", "position": Vector3(-1.2, 0.0, 2.2)},
		],
		"carts": [
			Vector3(-7.6, 0.0, 7.4),
			Vector3(6.4, 0.0, -2.4),
		],
	},
	1: {
		"landmines": [
			Vector3(-2.8, 0.0, 3.6), Vector3(8.2, 0.0, -4.2), Vector3(-6.4, 0.0, -4.8),
			Vector3(-8.2, 0.0, 4.4), Vector3(4.2, 0.0, -5.2), Vector3(0.8, 0.0, 4.4),
		],
		"weapon_pickups": [
			{"kind": "pistol", "position": Vector3(2.8, 0.0, 2.9)},
			{"kind": "ammo", "position": Vector3(-6.6, 0.0, -0.2)},
			{"kind": "ammo", "position": Vector3(9.4, 0.0, -2.0)},
		],
		"carts": [
			Vector3(7.9, 0.0, 7.5),
			Vector3(-1.0, 0.0, -4.7),
		],
	},
	2: {
		"landmines": [
			Vector3(3.0, 0.0, 5.8), Vector3(-3.0, 0.0, -2.0), Vector3(7.8, 0.0, -5.0),
			Vector3(-7.6, 0.0, 0.0), Vector3(0.0, 0.0, 2.8), Vector3(9.0, 0.0, -3.6),
		],
		"weapon_pickups": [
			{"kind": "pistol", "position": Vector3(-8.4, 0.0, 5.5)},
			{"kind": "ammo", "position": Vector3(2.6, 0.0, 1.8)},
			{"kind": "ammo", "position": Vector3(-1.0, 0.0, 0.8)},
		],
		"carts": [
			Vector3(1.8, 0.0, 6.2),
			Vector3(8.0, 0.0, 4.5),
		],
	},
}


static func get_manual_extras(level_index: int) -> Dictionary:
	var extras: Variant = MANUAL_LEVEL_EXTRAS.get(level_index, {})
	if extras is Dictionary:
		return extras as Dictionary
	return {}
