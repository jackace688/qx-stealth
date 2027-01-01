extends RefCounted
## 第一关（夜港货场）布局、目标、撤离点与光照配置。
## 修改出生点、墙体、箱子、油桶、灯柱、目标与撤离点即可调整关卡。
## 坐标约定：地面 y=0；玩家与障碍的 y 为底面高度，墙体 pos 为几何中心（y=size.y/2）。

const LEVEL_NAME := "第一关：夜港货场"

## 地面尺寸（x 宽、z 深，米）。
const FLOOR_SIZE := Vector2(24.0, 18.0)
const WALL_HEIGHT := 2.6
const WALL_THICKNESS := 0.6
## 外圈墙位于地面边缘内侧；可走区域约为 x∈[-11.4,11.4]、z∈[-8.4,8.4]。
const OUTER_WALL_X := 12.0 - 0.3
const OUTER_WALL_Z := 9.0 - 0.3

const PLAYER_SPAWN := Vector3(-8.8, 0.02, 6.4)
const PLAYER_INITIAL_YAW_DEGREES := 180.0

const FLOOR_BASE_COLOR := Color(0.075, 0.10, 0.145, 1.0)
const FLOOR_GRID_COLOR := Color(0.20, 0.27, 0.37, 1.0)
const FLOOR_GRID_CELL := 1.5
const OUTSIDE_COLOR := Color(0.03, 0.04, 0.06, 1.0)
const OUTER_WALL_COLOR := Color(0.31, 0.35, 0.43, 1.0)
const INNER_WALL_COLOR := Color(0.40, 0.43, 0.50, 1.0)

## 目标物品与撤离点。
const TARGET_ITEM_NAME := "情报芯片"
const TARGET_ITEM_POSITION := Vector3(-8.8, 0.0, -5.8)
const TARGET_ITEM_PICKUP_RADIUS := 1.05
const TARGET_ITEM_COLOR := Color(1.0, 0.66, 0.28, 1.0)
const TARGET_ITEM_EMISSION_ENERGY := 2.6

const EXTRACTION_NAME := "撤离点"
const EXTRACTION_POSITION := Vector3(9.0, 0.0, 6.6)
const EXTRACTION_RADIUS := 1.35
const EXTRACTION_IDLE_COLOR := Color(0.30, 0.82, 0.95, 1.0)
const EXTRACTION_ACTIVE_COLOR := Color(0.36, 1.0, 0.62, 1.0)
const EXTRACTION_EMISSION_ENERGY := 2.0

## 外墙：pos 为几何中心，size 为完整尺寸。
const OUTER_WALLS := [
	{"pos": Vector3(0.0, WALL_HEIGHT * 0.5, -OUTER_WALL_Z), "size": Vector3(FLOOR_SIZE.x, WALL_HEIGHT, WALL_THICKNESS)},
	{"pos": Vector3(0.0, WALL_HEIGHT * 0.5, OUTER_WALL_Z), "size": Vector3(FLOOR_SIZE.x, WALL_HEIGHT, WALL_THICKNESS)},
	{"pos": Vector3(-OUTER_WALL_X, WALL_HEIGHT * 0.5, 0.0), "size": Vector3(WALL_THICKNESS, WALL_HEIGHT, FLOOR_SIZE.y)},
	{"pos": Vector3(OUTER_WALL_X, WALL_HEIGHT * 0.5, 0.0), "size": Vector3(WALL_THICKNESS, WALL_HEIGHT, FLOOR_SIZE.y)},
]

## 场内矮墙（高度 1.6 米）：形成货场隔断与可绕行掩体。
const INNER_WALLS := [
	{"pos": Vector3(-4.0, 0.8, -2.6), "size": Vector3(5.0, 1.6, 0.5)},
	{"pos": Vector3(3.4, 0.8, 1.8), "size": Vector3(0.5, 1.6, 5.0)},
	{"pos": Vector3(5.6, 0.8, -4.6), "size": Vector3(3.6, 1.6, 0.5)},
	{"pos": Vector3(-6.8, 0.8, 3.8), "size": Vector3(0.5, 1.6, 4.2)},
	{"pos": Vector3(-7.8, 0.8, -3.0), "size": Vector3(0.5, 1.6, 3.6)},
	{"pos": Vector3(1.6, 0.8, -3.2), "size": Vector3(0.5, 1.6, 3.0)},
	{"pos": Vector3(-9.9, 0.8, 3.2), "size": Vector3(0.5, 1.6, 2.4)},
]

## 箱子（静态碰撞）。
const PROPS := [
	{"pos": Vector3(-1.8, 0.55, 4.6), "size": Vector3(1.1, 1.1, 1.1), "color": Color(0.55, 0.37, 0.22)},
	{"pos": Vector3(7.2, 0.4, -1.2), "size": Vector3(1.2, 0.8, 1.2), "color": Color(0.50, 0.33, 0.20)},
	{"pos": Vector3(-9.9, 0.35, -4.4), "size": Vector3(1.0, 0.7, 0.9), "color": Color(0.58, 0.40, 0.24)},
	{"pos": Vector3(-10.2, 0.45, -0.8), "size": Vector3(0.9, 0.9, 0.9), "color": Color(0.52, 0.36, 0.23)},
	{"pos": Vector3(8.6, 0.45, -2.2), "size": Vector3(0.9, 0.9, 0.9), "color": Color(0.56, 0.38, 0.22)},
	{"pos": Vector3(0.6, 0.4, 7.6), "size": Vector3(1.0, 0.8, 1.0), "color": Color(0.47, 0.32, 0.20)},
	{"pos": Vector3(-5.6, 0.45, -6.9), "size": Vector3(0.9, 0.9, 0.9), "color": Color(0.60, 0.42, 0.26)},
]

## 油桶（低多边形圆柱，静态碰撞）。
const BARRELS := [
	{"pos": Vector3(6.0, 0.55, 3.6), "radius": 0.45, "height": 1.1, "color": Color(0.62, 0.32, 0.20)},
	{"pos": Vector3(6.9, 0.45, 4.4), "radius": 0.45, "height": 0.9, "color": Color(0.30, 0.42, 0.52)},
	{"pos": Vector3(1.2, 0.55, -6.2), "radius": 0.42, "height": 1.1, "color": Color(0.56, 0.30, 0.22)},
	{"pos": Vector3(9.0, 0.45, -5.8), "radius": 0.42, "height": 0.9, "color": Color(0.28, 0.40, 0.46)},
]

## 第一关敌人：1 名巡逻兵。
## position 为出生点；yaw_degrees 为初始朝向（0=+Z，90=+X）；patrol_points 为循环巡逻路点。
## 路线绕开墙体与道具：南侧走廊 → 东侧 → 东侧南北向 → 东北角 → 回到起点。
const ENEMY_SPAWNS := [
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
]

## 关键位置点光源（灯柱）：post 为地面位置，color/energy/range 为 OmniLight3D 参数。
## 灯杆仅作装饰，不带碰撞，避免阻挡潜行路线。
const LAMPS := [
	{"post": Vector3(-2.4, 0.0, 7.8), "color": Color(1.0, 0.68, 0.38, 1.0), "energy": 1.5, "range": 8.0},
	{"post": Vector3(-10.3, 0.0, -6.8), "color": Color(1.0, 0.55, 0.25, 1.0), "energy": 1.6, "range": 6.5},
	{"post": Vector3(10.3, 0.0, 7.8), "color": Color(0.32, 0.95, 0.82, 1.0), "energy": 1.7, "range": 6.5},
	{"post": Vector3(6.6, 0.0, -7.8), "color": Color(0.45, 0.68, 1.0, 1.0), "energy": 1.3, "range": 7.5},
]

const SUN_COLOR := Color(0.82, 0.88, 1.0, 1.0)
const SUN_ENERGY := 0.85
const SUN_ROTATION_DEGREES := Vector3(-58.0, -38.0, 0.0)
const SUN_SHADOW_MAX_DISTANCE := 32.0
const SUN_SHADOW_SPLIT_1 := 0.3
const SUN_SHADOW_BIAS := 0.12
const SUN_SHADOW_NORMAL_BIAS := 2.5
const AMBIENT_COLOR := Color(0.30, 0.40, 0.60, 1.0)
const AMBIENT_ENERGY := 0.42
const BACKGROUND_COLOR := Color(0.035, 0.05, 0.08, 1.0)

## 氛围：非体积雾与泛光（Compatibility 渲染器可用；低画质会关闭泛光）。
const FOG_ENABLED := true
const FOG_LIGHT_COLOR := Color(0.16, 0.25, 0.40, 1.0)
const FOG_LIGHT_ENERGY := 0.65
const FOG_DENSITY := 0.012
const GLOW_ENABLED := true
const GLOW_INTENSITY := 0.8
const GLOW_STRENGTH := 1.0
const GLOW_BLOOM := 0.12
const GLOW_HDR_THRESHOLD := 0.85
