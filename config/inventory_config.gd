extends RefCounted
## 0.5 背包配置：5 个可视化格子，同类型道具叠加。
## 以后新增道具：在 ITEMS 添加条目（名字、图标、use_action、效果与提示），
## 再把 id 加入 ITEM_ORDER 即可自动出现在背包与叠放逻辑中。
## 当前可用道具：小药包、大药包（中药包拾取后立即持续恢复，不进背包）。

const SLOT_COUNT := 5

const ITEM_SMALL_MEDKIT := "small_medkit"
const ITEM_LARGE_MEDKIT := "large_medkit"

const ITEM_ORDER := [
	ITEM_SMALL_MEDKIT,
	ITEM_LARGE_MEDKIT,
]

const ITEMS := {
	ITEM_SMALL_MEDKIT: {
		"name": "小药包",
		"icon": "res://assets/ui/item_small_medkit.png",
		"use_action": "heal",
		"heal_halves": 2,
		"use_message": "使用小药包：恢复 1 颗心",
		"fail_message": "生命已满",
		"description": "恢复 1 颗心",
	},
	ITEM_LARGE_MEDKIT: {
		"name": "大药包",
		"icon": "res://assets/ui/item_large_medkit.png",
		"use_action": "heal",
		"heal_halves": 6,
		"use_message": "使用大药包：生命已全部恢复",
		"fail_message": "生命已满",
		"description": "恢复全部生命",
	},
}


static func has_item(item_id: String) -> bool:
	return ITEMS.has(item_id)


static func get_item(item_id: String) -> Dictionary:
	if ITEMS.has(item_id):
		return ITEMS[item_id] as Dictionary
	return {}


static func get_item_name(item_id: String) -> String:
	return String(get_item(item_id).get("name", item_id))


static func get_item_icon_path(item_id: String) -> String:
	return String(get_item(item_id).get("icon", ""))


static func is_usable(item_id: String) -> bool:
	return not get_item(item_id).is_empty()
