extends RefCounted
## 0.5 随机危险区配置：随机地图里的火焰区 / 毒气区。
## 火焰区：每秒失去半颗心（进入后计时，离开即重置）。
## 毒气区：每 1.5 秒判定一次，停留越久单次伤害越高（1 点起，每 4.5 秒 +1，最多 4 点，1 点=半颗心）。

const ZONE_FIRE := "fire"
const ZONE_GAS := "gas"

const ZONE_COUNT_MIN := 1
const ZONE_COUNT_MAX := 2

const ZONE_FIRE_NAME := "火焰区"
const ZONE_GAS_NAME := "毒气区"

const ZONE_FIRE_RADIUS := 2.0
const ZONE_GAS_RADIUS := 2.35

const ZONE_FIRE_COLOR := Color(1.0, 0.42, 0.14, 1.0)
const ZONE_GAS_COLOR := Color(0.48, 1.0, 0.34, 1.0)

const FIRE_TICK_SECONDS := 1.0
const FIRE_DAMAGE_HALVES := 1

const GAS_TICK_SECONDS := 1.5
const GAS_STEP_SECONDS := 4.5
const GAS_BASE_DAMAGE_HALVES := 1
const GAS_MAX_DAMAGE_HALVES := 4

const FIRE_DAMAGE_MESSAGE := "火焰灼烧！失去 %d 半颗心"
const GAS_DAMAGE_MESSAGE := "毒气侵蚀！失去 %d 半颗心"


static func get_zone_name(zone_type: String) -> String:
	return ZONE_GAS_NAME if zone_type == ZONE_GAS else ZONE_FIRE_NAME


static func get_zone_radius(zone_type: String) -> float:
	return ZONE_GAS_RADIUS if zone_type == ZONE_GAS else ZONE_FIRE_RADIUS


static func get_zone_color(zone_type: String) -> Color:
	return ZONE_GAS_COLOR if zone_type == ZONE_GAS else ZONE_FIRE_COLOR


static func get_damage_message(zone_type: String) -> String:
	return GAS_DAMAGE_MESSAGE if zone_type == ZONE_GAS else FIRE_DAMAGE_MESSAGE
