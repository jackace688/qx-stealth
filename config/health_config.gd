extends RefCounted
## 0.5 生命与恢复配置：3 颗心（6 个半格）、被抓住扣 1 颗心、0.8 秒无敌帧、药包与物资柜。

const MAX_HEARTS := 3
const HALVES_PER_HEART := 2
const MAX_HEALTH_HALVES := MAX_HEARTS * HALVES_PER_HEART
## 敌人近身抓满 1 秒后扣 1 颗心（2 个半格）；0.8 秒内不会再次受伤。
const CAPTURE_DAMAGE_HALVES := 2
const INVULNERABILITY_SECONDS := 0.8
const INVULNERABILITY_BLINK_INTERVAL := 0.11

## 物资柜：靠近按 E 搜索，期间需保持靠近；约 60% 概率掉出药包。
const SUPPLY_CABINET_SIZE := Vector3(0.95, 1.75, 0.72)
const SUPPLY_CABINET_INTERACT_DISTANCE := 1.45
const SUPPLY_CABINET_SEARCH_SECONDS := 1.4
const SUPPLY_CABINET_DROP_CHANCE := 0.6
const SUPPLY_CABINET_DROP_EXIT_OFFSET := Vector3(0.95, 0.0, 0.0)
const SUPPLY_CABINET_LABEL_COLOR := Color(0.58, 1.0, 0.78, 1.0)
const SUPPLY_CABINET_RING_COLOR := Color(0.35, 0.92, 0.68, 1.0)
const SUPPLY_CABINET_EMPTY_RING_COLOR := Color(0.46, 0.52, 0.58, 1.0)
const SUPPLY_CABINET_MIN := 2
const SUPPLY_CABINET_MAX := 3

const MEDKIT_PICKUP_RADIUS := 1.05
const MEDKIT_KIND_SMALL := "small"
const MEDKIT_KIND_MEDIUM := "medium"
const MEDKIT_KIND_LARGE := "large"

## heal_halves 以半颗心为单位：小药包 1 颗心、中药包 1.5 颗心、大药包补满 3 颗心。
## 小/大药包拾取后存入背包，由玩家主动使用；中药包拾取后立即生效，6 秒内持续恢复且不被打断。
const MEDKIT_INFO := {
	"small": {
		"name": "小药包",
		"heal_halves": 2,
		"heal_seconds": 0.0,
		"weight": 55.0,
		"color": Color(0.44, 0.86, 0.62, 1.0),
		"description": "存入背包；使用后立即恢复 1 颗心",
	},
	"medium": {
		"name": "中药包",
		"heal_halves": 3,
		"heal_seconds": 6.0,
		"weight": 30.0,
		"color": Color(0.96, 0.64, 0.36, 1.0),
		"description": "6 秒内恢复 1.5 颗心",
	},
	"large": {
		"name": "大药包",
		"heal_halves": 6,
		"heal_seconds": 0.0,
		"weight": 15.0,
		"color": Color(0.52, 0.78, 1.0, 1.0),
		"description": "存入背包；使用后立即恢复全部生命",
	},
}

## 手工关卡物资柜位置（每关 2 个，避开墙/箱/桶/柜/石/地雷和出生/目标/撤离点）。
const MANUAL_SUPPLY_CABINETS := [
	[Vector3(0.8, 0.0, 0.5), Vector3(0.0, 0.0, -6.4)],
	[Vector3(-8.2, 0.0, 3.4), Vector3(-6.8, 0.0, -3.0)],
	[Vector3(0.0, 0.0, 4.0), Vector3(-9.2, 0.0, -4.2)],
]


static func get_medkit_info(kind: String) -> Dictionary:
	return MEDKIT_INFO.get(kind, MEDKIT_INFO[MEDKIT_KIND_SMALL]) as Dictionary


static func pick_random_kind(rng: RandomNumberGenerator) -> String:
	var total := 0.0
	for info_v in MEDKIT_INFO.values():
		total += float((info_v as Dictionary).get("weight", 1.0))
	var roll := rng.randf() * total
	for kind in MEDKIT_INFO.keys():
		roll -= float((MEDKIT_INFO[kind] as Dictionary).get("weight", 1.0))
		if roll <= 0.0:
			return String(kind)
	return MEDKIT_KIND_SMALL


static func get_manual_supply_cabinets(level_index: int) -> Array:
	if level_index < 0 or level_index >= MANUAL_SUPPLY_CABINETS.size():
		return []
	return (MANUAL_SUPPLY_CABINETS[level_index] as Array).duplicate()
