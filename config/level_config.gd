extends RefCounted
## 0.2 关卡配置：三个手工关卡（夜港货场 / 雨夜仓库 / 地下金库）的布局、目标、撤离点、
## 躲藏柜、石子补给、敌人巡逻路线与光照参数全部集中在这里。
## 坐标约定：地面 y=0；箱子/桶/柜子的 y 为底面高度；墙体 pos 为几何中心（y = size.y / 2）。
## 选中关卡通过 set_current_level() 设置；主菜单选择后进入 TrainingYard 场景读取当前关卡。
## 0.2R：随机大地图生成结果通过 set_generated_level() 放在 RANDOM_LEVEL_INDEX 槽位，
## 三个手工关卡保持不变；随机地图的重开/换图由 scenes/game/training_yard.gd 处理。

const WALL_HEIGHT := 2.6
const WALL_THICKNESS := 0.6
const FLOOR_SIZE := Vector2(24.0, 18.0)
const OUTER_WALL_X := 12.0 - 0.3
const OUTER_WALL_Z := 9.0 - 0.3

const FLOOR_BASE_COLOR := Color(0.28, 0.31, 0.36, 1.0)
const FLOOR_GRID_COLOR := Color(0.42, 0.45, 0.50, 1.0)
const FLOOR_GRID_CELL := 1.5
const OUTSIDE_COLOR := Color(0.025, 0.032, 0.045, 1.0)
const OUTER_WALL_COLOR := Color(0.50, 0.50, 0.48, 1.0)
const INNER_WALL_COLOR := Color(0.64, 0.63, 0.60, 1.0)
const RANDOM_LEVEL_INDEX := 3

const OUTER_WALLS := [
	{"pos": Vector3(0.0, WALL_HEIGHT * 0.5, -OUTER_WALL_Z), "size": Vector3(FLOOR_SIZE.x, WALL_HEIGHT, WALL_THICKNESS)},
	{"pos": Vector3(0.0, WALL_HEIGHT * 0.5, OUTER_WALL_Z), "size": Vector3(FLOOR_SIZE.x, WALL_HEIGHT, WALL_THICKNESS)},
	{"pos": Vector3(-OUTER_WALL_X, WALL_HEIGHT * 0.5, 0.0), "size": Vector3(WALL_THICKNESS, WALL_HEIGHT, FLOOR_SIZE.y)},
	{"pos": Vector3(OUTER_WALL_X, WALL_HEIGHT * 0.5, 0.0), "size": Vector3(WALL_THICKNESS, WALL_HEIGHT, FLOOR_SIZE.y)},
]

const SUN_COLOR := Color(1.0, 0.96, 0.90, 1.0)
const SUN_ENERGY := 0.95
const SUN_ROTATION_DEGREES := Vector3(-54.0, -36.0, 0.0)
## 方向光只用一个正交阴影分片（2 分片会多一次阴影渲染），并加大偏移避免墙面 self-shadow 斑点。
const SUN_SHADOW_MAX_DISTANCE := 42.0
const SUN_SHADOW_SPLIT_1 := 0.1
const SUN_SHADOW_BIAS := 0.2
const SUN_SHADOW_NORMAL_BIAS := 4.0
const AMBIENT_COLOR := Color(0.38, 0.44, 0.58, 1.0)
const AMBIENT_ENERGY := 0.55
const BACKGROUND_COLOR := Color(0.022, 0.030, 0.045, 1.0)

## 氛围：非体积雾与泛光（Compatibility 渲染器可用；低画质会关闭泛光）。
const FOG_ENABLED := true
const FOG_LIGHT_COLOR := Color(0.14, 0.18, 0.25, 1.0)
const FOG_LIGHT_ENERGY := 0.55
const FOG_DENSITY := 0.009
const GLOW_ENABLED := true
const GLOW_INTENSITY := 0.7
const GLOW_STRENGTH := 1.0
const GLOW_BLOOM := 0.10
const GLOW_HDR_THRESHOLD := 0.85
const LAMP_MAX_VISIBLE_HIGH := 3
const LAMP_MAX_VISIBLE_LOW := 2
const LAMP_ACTIVE_DISTANCE_HIGH := 26.0
const LAMP_ACTIVE_DISTANCE_LOW := 18.0
const LAMP_CULL_INTERVAL := 0.25

const TARGET_INFO := {
	"name": "情报芯片",
	"pickup_radius": 1.05,
	"color": Color(1.0, 0.66, 0.28, 1.0),
	"emission_energy": 2.6,
}
const EXTRACTION_INFO := {
	"name": "撤离点",
	"radius": 1.35,
	"idle_color": Color(0.30, 0.82, 0.95, 1.0),
	"active_color": Color(0.36, 1.0, 0.62, 1.0),
	"emission_energy": 2.0,
}

## 三个关卡的完整数据。
## inner_walls / props / barrels / lamps / enemies / cabinets / stones 的字段含义：
##  - inner_walls: pos(中心), size
##  - props: pos(中心), size, color
##  - barrels: pos(中心), radius, height, color
##  - lamps: post(地面位置), color, energy, range
##  - enemies: position, yaw_degrees, patrol_points
##  - cabinets: position, exit_offset（离开时相对柜子中心的位置偏移）
##  - stones: position, amount
const LEVELS := [
	{
		"name": "第一关：夜港货场",
		"player_spawn": Vector3(-8.8, 0.02, 6.4),
		"player_yaw_degrees": 180.0,
		"target_item": {
			"position": Vector3(-8.8, 0.0, -5.8),
			"name": "情报芯片",
			"pickup_radius": 1.05,
			"color": Color(1.0, 0.66, 0.28, 1.0),
			"emission_energy": 2.6,
		},
		"extraction": {
			"position": Vector3(9.0, 0.0, 6.6),
			"name": "撤离点",
			"radius": 1.35,
			"idle_color": Color(0.30, 0.82, 0.95, 1.0),
			"active_color": Color(0.36, 1.0, 0.62, 1.0),
			"emission_energy": 2.0,
		},
		"inner_walls": [
			{"pos": Vector3(-4.0, 0.8, -2.6), "size": Vector3(5.0, 1.6, 0.5)},
			{"pos": Vector3(3.4, 0.8, 1.8), "size": Vector3(0.5, 1.6, 5.0)},
			{"pos": Vector3(5.6, 0.8, -4.6), "size": Vector3(3.6, 1.6, 0.5)},
			{"pos": Vector3(-6.8, 0.8, 3.8), "size": Vector3(0.5, 1.6, 4.2)},
			{"pos": Vector3(-7.8, 0.8, -3.0), "size": Vector3(0.5, 1.6, 3.6)},
			{"pos": Vector3(1.6, 0.8, -3.2), "size": Vector3(0.5, 1.6, 3.0)},
			{"pos": Vector3(-9.9, 0.8, 3.2), "size": Vector3(0.5, 1.6, 2.4)},
		],
		"props": [
			{"pos": Vector3(-1.8, 0.55, 4.6), "size": Vector3(1.1, 1.1, 1.1), "color": Color(0.55, 0.37, 0.22)},
			{"pos": Vector3(7.2, 0.4, -1.2), "size": Vector3(1.2, 0.8, 1.2), "color": Color(0.50, 0.33, 0.20)},
			{"pos": Vector3(-9.9, 0.35, -4.4), "size": Vector3(1.0, 0.7, 0.9), "color": Color(0.58, 0.40, 0.24)},
			{"pos": Vector3(-10.2, 0.45, -0.8), "size": Vector3(0.9, 0.9, 0.9), "color": Color(0.52, 0.36, 0.23)},
			{"pos": Vector3(8.6, 0.45, -2.2), "size": Vector3(0.9, 0.9, 0.9), "color": Color(0.56, 0.38, 0.22)},
			{"pos": Vector3(0.6, 0.4, 7.6), "size": Vector3(1.0, 0.8, 1.0), "color": Color(0.47, 0.32, 0.20)},
			{"pos": Vector3(-5.6, 0.45, -6.9), "size": Vector3(0.9, 0.9, 0.9), "color": Color(0.60, 0.42, 0.26)},
		],
		"barrels": [
			{"pos": Vector3(6.0, 0.55, 3.6), "radius": 0.45, "height": 1.1, "color": Color(0.62, 0.32, 0.20)},
			{"pos": Vector3(6.9, 0.45, 4.4), "radius": 0.45, "height": 0.9, "color": Color(0.30, 0.42, 0.52)},
			{"pos": Vector3(1.2, 0.55, -6.2), "radius": 0.42, "height": 1.1, "color": Color(0.56, 0.30, 0.22)},
			{"pos": Vector3(9.0, 0.45, -5.8), "radius": 0.42, "height": 0.9, "color": Color(0.28, 0.40, 0.46)},
		],
		"enemies": [
			{
				"position": Vector3(1.5, 0.02, 5.8),
				"yaw_degrees": 90.0,
				"patrol_points": [
					Vector3(1.5, 0.0, 5.8),
					Vector3(8.8, 0.0, 5.8),
					Vector3(8.8, 0.0, 0.5),
					Vector3(5.0, 0.0, 0.5),
					Vector3(5.0, 0.0, 5.0),
				],
			},
		],
		"cabinets": [
			{"position": Vector3(-10.75, 0.0, 1.6), "exit_offset": Vector3(1.3, 0.0, 0.0)},
			{"position": Vector3(9.8, 0.0, -6.9), "exit_offset": Vector3(-1.3, 0.0, 0.0)},
		],
		"stones": [
			{"position": Vector3(-6.0, 0.0, 1.0), "amount": 1},
			{"position": Vector3(4.0, 0.0, -5.7), "amount": 1},
			{"position": Vector3(2.0, 0.0, 7.0), "amount": 1},
		],
		"lamps": [
			{"post": Vector3(-2.4, 0.0, 7.8), "color": Color(1.0, 0.68, 0.38, 1.0), "energy": 1.5, "range": 8.0},
			{"post": Vector3(-10.3, 0.0, -6.8), "color": Color(1.0, 0.55, 0.25, 1.0), "energy": 1.6, "range": 6.5},
			{"post": Vector3(10.3, 0.0, 7.8), "color": Color(0.32, 0.95, 0.82, 1.0), "energy": 1.7, "range": 6.5},
			{"post": Vector3(6.6, 0.0, -7.8), "color": Color(0.45, 0.68, 1.0, 1.0), "energy": 1.3, "range": 7.5},
		],
	},
	{
		"name": "第二关：雨夜仓库",
		"player_spawn": Vector3(10.2, 0.02, 7.0),
		"player_yaw_degrees": 180.0,
		"target_item": {
			"position": Vector3(-10.0, 0.0, 6.0),
			"name": "情报芯片",
			"pickup_radius": 1.05,
			"color": Color(0.45, 0.85, 1.0, 1.0),
			"emission_energy": 2.8,
		},
		"extraction": {
			"position": Vector3(10.0, 0.0, -6.9),
			"name": "撤离点",
			"radius": 1.25,
			"idle_color": Color(0.30, 0.82, 0.95, 1.0),
			"active_color": Color(0.42, 1.0, 0.70, 1.0),
			"emission_energy": 2.1,
		},
		"inner_walls": [
			{"pos": Vector3(0.0, 0.8, 6.2), "size": Vector3(5.0, 1.6, 0.5)},
			{"pos": Vector3(5.0, 0.8, 3.2), "size": Vector3(0.5, 1.6, 4.0)},
			{"pos": Vector3(0.0, 0.8, 1.8), "size": Vector3(5.0, 1.6, 0.5)},
			{"pos": Vector3(-5.0, 0.8, 0.8), "size": Vector3(0.5, 1.6, 4.5)},
			{"pos": Vector3(-1.5, 0.8, -3.0), "size": Vector3(6.0, 1.6, 0.5)},
			{"pos": Vector3(6.0, 0.8, -3.2), "size": Vector3(0.5, 1.6, 4.0)},
			{"pos": Vector3(-8.5, 0.8, -5.0), "size": Vector3(0.5, 1.6, 3.0)},
			{"pos": Vector3(2.5, 0.8, -6.5), "size": Vector3(5.0, 1.6, 0.5)},
		],
		"props": [
			{"pos": Vector3(-6.5, 0.45, 5.8), "size": Vector3(1.0, 0.9, 1.0), "color": Color(0.50, 0.36, 0.24)},
			{"pos": Vector3(-9.6, 0.5, -1.2), "size": Vector3(1.2, 1.0, 1.2), "color": Color(0.44, 0.32, 0.22)},
			{"pos": Vector3(8.8, 0.45, 4.0), "size": Vector3(0.9, 0.9, 0.9), "color": Color(0.56, 0.38, 0.22)},
			{"pos": Vector3(8.8, 0.45, 1.6), "size": Vector3(0.9, 0.9, 0.9), "color": Color(0.48, 0.34, 0.22)},
			{"pos": Vector3(-2.8, 0.55, -5.8), "size": Vector3(1.1, 1.1, 1.1), "color": Color(0.55, 0.37, 0.22)},
			{"pos": Vector3(0.5, 0.45, -1.2), "size": Vector3(0.9, 0.9, 0.9), "color": Color(0.52, 0.36, 0.23)},
			{"pos": Vector3(10.0, 0.45, -3.4), "size": Vector3(1.0, 0.9, 1.0), "color": Color(0.58, 0.40, 0.24)},
		],
		"barrels": [
			{"pos": Vector3(-7.8, 0.55, 1.8), "radius": 0.45, "height": 1.1, "color": Color(0.62, 0.32, 0.20)},
			{"pos": Vector3(4.1, 0.45, 2.4), "radius": 0.42, "height": 0.9, "color": Color(0.30, 0.42, 0.52)},
			{"pos": Vector3(9.0, 0.55, -0.8), "radius": 0.45, "height": 1.1, "color": Color(0.56, 0.30, 0.22)},
			{"pos": Vector3(-4.4, 0.45, -7.0), "radius": 0.42, "height": 0.9, "color": Color(0.28, 0.40, 0.46)},
		],
		"enemies": [
			{
				"position": Vector3(3.0, 0.02, 4.2),
				"yaw_degrees": 270.0,
				"patrol_points": [
					Vector3(3.0, 0.0, 4.2),
					Vector3(-3.3, 0.0, 4.2),
					Vector3(-3.3, 0.0, 7.2),
					Vector3(3.0, 0.0, 7.2),
				],
			},
			{
				"position": Vector3(7.0, 0.02, 2.7),
				"yaw_degrees": 90.0,
				"patrol_points": [
					Vector3(7.0, 0.0, 2.7),
					Vector3(10.2, 0.0, 2.7),
					Vector3(10.2, 0.0, -2.2),
					Vector3(7.6, 0.0, -2.2),
					Vector3(7.4, 0.0, 2.7),
				],
			},
		],
		"cabinets": [
			{"position": Vector3(-10.7, 0.0, 2.8), "exit_offset": Vector3(1.3, 0.0, 0.0)},
			{"position": Vector3(9.0, 0.0, 6.6), "exit_offset": Vector3(-1.3, 0.0, 0.0)},
		],
		"stones": [
			{"position": Vector3(-1.0, 0.0, -6.8), "amount": 1},
			{"position": Vector3(3.0, 0.0, 0.2), "amount": 1},
			{"position": Vector3(7.2, 0.0, 6.0), "amount": 1},
		],
		"lamps": [
			{"post": Vector3(-8.6, 0.0, 7.6), "color": Color(0.45, 0.70, 1.0, 1.0), "energy": 1.4, "range": 7.0},
			{"post": Vector3(8.0, 0.0, -7.8), "color": Color(0.35, 0.95, 0.85, 1.0), "energy": 1.7, "range": 6.5},
			{"post": Vector3(-7.2, 0.0, -1.8), "color": Color(1.0, 0.60, 0.32, 1.0), "energy": 1.4, "range": 6.5},
			{"post": Vector3(2.8, 0.0, 0.2), "color": Color(0.55, 0.72, 1.0, 1.0), "energy": 1.3, "range": 7.5},
		],
	},
	{
		"name": "第三关：地下金库",
		"player_spawn": Vector3(0.0, 0.02, 7.0),
		"player_yaw_degrees": 180.0,
		"target_item": {
			"position": Vector3(0.0, 0.0, -6.9),
			"name": "情报芯片",
			"pickup_radius": 1.05,
			"color": Color(0.78, 0.55, 1.0, 1.0),
			"emission_energy": 3.0,
		},
		"extraction": {
			"position": Vector3(-10.0, 0.0, -0.5),
			"name": "撤离点",
			"radius": 1.25,
			"idle_color": Color(0.95, 0.62, 0.32, 1.0),
			"active_color": Color(0.42, 1.0, 0.70, 1.0),
			"emission_energy": 2.2,
		},
		"inner_walls": [
			{"pos": Vector3(-4.5, 0.8, 4.0), "size": Vector3(5.0, 1.6, 0.5)},
			{"pos": Vector3(4.5, 0.8, 4.0), "size": Vector3(5.0, 1.6, 0.5)},
			{"pos": Vector3(0.0, 0.8, 0.0), "size": Vector3(0.5, 1.6, 4.5)},
			{"pos": Vector3(-6.0, 0.8, -2.0), "size": Vector3(0.5, 1.6, 4.0)},
			{"pos": Vector3(6.0, 0.8, -2.0), "size": Vector3(0.5, 1.6, 4.0)},
			{"pos": Vector3(-2.5, 0.8, -5.0), "size": Vector3(4.0, 1.6, 0.5)},
			{"pos": Vector3(2.5, 0.8, -5.0), "size": Vector3(4.0, 1.6, 0.5)},
		],
		"props": [
			{"pos": Vector3(-6.0, 0.4, 7.0), "size": Vector3(1.0, 0.8, 1.0), "color": Color(0.50, 0.35, 0.22)},
			{"pos": Vector3(6.0, 0.4, 7.0), "size": Vector3(1.0, 0.8, 1.0), "color": Color(0.50, 0.35, 0.22)},
			{"pos": Vector3(-8.8, 0.45, -6.2), "size": Vector3(1.0, 0.9, 1.0), "color": Color(0.56, 0.39, 0.24)},
			{"pos": Vector3(8.8, 0.45, -6.2), "size": Vector3(1.0, 0.9, 1.0), "color": Color(0.56, 0.39, 0.24)},
			{"pos": Vector3(-4.5, 0.45, 1.0), "size": Vector3(0.9, 0.9, 0.9), "color": Color(0.54, 0.37, 0.22)},
			{"pos": Vector3(4.5, 0.45, 1.0), "size": Vector3(0.9, 0.9, 0.9), "color": Color(0.54, 0.37, 0.22)},
		],
		"barrels": [
			{"pos": Vector3(-8.0, 0.55, 1.8), "radius": 0.45, "height": 1.1, "color": Color(0.62, 0.32, 0.20)},
			{"pos": Vector3(8.0, 0.55, 1.8), "radius": 0.45, "height": 1.1, "color": Color(0.62, 0.32, 0.20)},
			{"pos": Vector3(-3.8, 0.45, -3.3), "radius": 0.42, "height": 0.9, "color": Color(0.30, 0.42, 0.52)},
			{"pos": Vector3(3.8, 0.45, -3.3), "radius": 0.42, "height": 0.9, "color": Color(0.30, 0.42, 0.52)},
		],
		"enemies": [
			{
				"position": Vector3(-9.3, 0.02, 7.2),
				"yaw_degrees": 270.0,
				"patrol_points": [
					Vector3(-9.3, 0.0, 7.2),
					Vector3(-9.3, 0.0, 4.9),
					Vector3(-7.8, 0.0, 4.9),
					Vector3(-7.8, 0.0, 7.2),
				],
			},
			{
				"position": Vector3(-8.8, 0.02, -7.4),
				"yaw_degrees": 90.0,
				"patrol_points": [
					Vector3(-8.8, 0.0, -7.4),
					Vector3(8.8, 0.0, -7.4),
				],
			},
		],
		"cabinets": [
			{"position": Vector3(-10.6, 0.0, 4.6), "exit_offset": Vector3(0.0, 0.0, 1.25)},
			{"position": Vector3(10.6, 0.0, -0.5), "exit_offset": Vector3(-1.25, 0.0, 0.0)},
		],
		"stones": [
			{"position": Vector3(-4.2, 0.0, 6.8), "amount": 1},
			{"position": Vector3(4.2, 0.0, 6.8), "amount": 1},
			{"position": Vector3(0.0, 0.0, -3.4), "amount": 1},
			{"position": Vector3(-8.2, 0.0, -3.5), "amount": 1},
		],
		"lamps": [
			{"post": Vector3(-10.2, 0.0, 7.8), "color": Color(1.0, 0.62, 0.34, 1.0), "energy": 1.4, "range": 6.5},
			{"post": Vector3(10.2, 0.0, 7.8), "color": Color(0.42, 0.68, 1.0, 1.0), "energy": 1.4, "range": 6.5},
			{"post": Vector3(0.0, 0.0, 5.6), "color": Color(1.0, 0.70, 0.42, 1.0), "energy": 1.5, "range": 7.5},
			{"post": Vector3(0.0, 0.0, -7.8), "color": Color(0.48, 0.72, 1.0, 1.0), "energy": 1.5, "range": 7.0},
		],
	},
]


static var current_level_index: int = 0
static var _generated_levels: Dictionary = {}


static func get_level_count() -> int:
	return LEVELS.size()


static func set_generated_level(spec: Dictionary) -> void:
	if spec.is_empty():
		_generated_levels.erase(RANDOM_LEVEL_INDEX)
		return
	_generated_levels[RANDOM_LEVEL_INDEX] = spec


static func clear_generated_level() -> void:
	_generated_levels.erase(RANDOM_LEVEL_INDEX)


static func is_generated_level(index: int = -1) -> bool:
	var resolved := get_current_level_index() if index < 0 else index
	return _generated_levels.has(resolved)


static func get_generated_level() -> Dictionary:
	return _generated_levels.get(RANDOM_LEVEL_INDEX, {})


static func get_current_level_index() -> int:
	var max_index: int = RANDOM_LEVEL_INDEX if _generated_levels.has(RANDOM_LEVEL_INDEX) else LEVELS.size() - 1
	current_level_index = clampi(current_level_index, 0, max_index)
	return current_level_index


static func set_current_level(index: int) -> void:
	if index == RANDOM_LEVEL_INDEX and not _generated_levels.has(RANDOM_LEVEL_INDEX):
		index = LEVELS.size() - 1
	current_level_index = clampi(index, 0, RANDOM_LEVEL_INDEX)


static func get_current_level() -> Dictionary:
	if _generated_levels.has(get_current_level_index()):
		return _generated_levels[get_current_level_index()]
	return LEVELS[get_current_level_index()]


static func get_level_name(index: int = -1) -> String:
	var max_index: int = RANDOM_LEVEL_INDEX if _generated_levels.has(RANDOM_LEVEL_INDEX) else LEVELS.size() - 1
	var resolved: int = get_current_level_index() if index < 0 else clampi(index, 0, max_index)
	if _generated_levels.has(resolved):
		return String((_generated_levels[resolved] as Dictionary).get("name", "随机地图"))
	return String((LEVELS[resolved] as Dictionary)["name"])
