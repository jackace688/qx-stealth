extends RefCounted
## 训练场（阶段 2 测试场地）布局配置。
## 修改出生点、墙体、箱子、油桶的位置/尺寸/颜色即可调整场地。
## 坐标约定：地面 y=0；玩家与障碍的 y 为底面高度，墙体为几何中心高度中点为 y=size.y/2。

const LEVEL_NAME := "训练场"

## 地面尺寸（x 宽、z 深，米）。
const FLOOR_SIZE := Vector2(24.0, 18.0)
const WALL_HEIGHT := 2.6
const WALL_THICKNESS := 0.6
## 外圈墙位于地面边缘内侧；可走区域约为 x∈[-11.4,11.4]、z∈[-8.4,8.4]。
const OUTER_WALL_X := 12.0 - 0.3
const OUTER_WALL_Z := 9.0 - 0.3

const PLAYER_SPAWN := Vector3(0.0, 0.02, 2.0)
const PLAYER_INITIAL_YAW_DEGREES := 180.0

const FLOOR_BASE_COLOR := Color(0.105, 0.135, 0.18, 1.0)
const FLOOR_GRID_COLOR := Color(0.23, 0.29, 0.37, 1.0)
const FLOOR_GRID_CELL := 1.5
const OUTSIDE_COLOR := Color(0.045, 0.06, 0.085, 1.0)
const OUTER_WALL_COLOR := Color(0.34, 0.37, 0.44, 1.0)
const INNER_WALL_COLOR := Color(0.42, 0.44, 0.50, 1.0)

## 外墙：pos 为几何中心，size 为完整尺寸。
const OUTER_WALLS := [
	{"pos": Vector3(0.0, WALL_HEIGHT * 0.5, -OUTER_WALL_Z), "size": Vector3(FLOOR_SIZE.x, WALL_HEIGHT, WALL_THICKNESS)},
	{"pos": Vector3(0.0, WALL_HEIGHT * 0.5, OUTER_WALL_Z), "size": Vector3(FLOOR_SIZE.x, WALL_HEIGHT, WALL_THICKNESS)},
	{"pos": Vector3(-OUTER_WALL_X, WALL_HEIGHT * 0.5, 0.0), "size": Vector3(WALL_THICKNESS, WALL_HEIGHT, FLOOR_SIZE.y)},
	{"pos": Vector3(OUTER_WALL_X, WALL_HEIGHT * 0.5, 0.0), "size": Vector3(WALL_THICKNESS, WALL_HEIGHT, FLOOR_SIZE.y)},
]

## 场内矮墙（高度 1.6 米，可验证绕行与碰撞）。
const INNER_WALLS := [
	{"pos": Vector3(-4.0, 0.8, -2.6), "size": Vector3(5.0, 1.6, 0.5)},
	{"pos": Vector3(3.4, 0.8, 1.8), "size": Vector3(0.5, 1.6, 5.0)},
	{"pos": Vector3(5.6, 0.8, -4.6), "size": Vector3(3.6, 1.6, 0.5)},
	{"pos": Vector3(-6.8, 0.8, 3.8), "size": Vector3(0.5, 1.6, 4.2)},
]

## 箱子（静态碰撞）。
const PROPS := [
	{"pos": Vector3(-1.8, 0.55, 4.6), "size": Vector3(1.1, 1.1, 1.1), "color": Color(0.55, 0.37, 0.22)},
	{"pos": Vector3(7.2, 0.4, -1.2), "size": Vector3(1.2, 0.8, 1.2), "color": Color(0.50, 0.33, 0.20)},
	{"pos": Vector3(-7.4, 0.35, -4.8), "size": Vector3(1.4, 0.7, 0.9), "color": Color(0.58, 0.40, 0.24)},
]

## 油桶（低多边形圆柱，静态碰撞）。
const BARRELS := [
	{"pos": Vector3(6.0, 0.55, 3.6), "radius": 0.45, "height": 1.1, "color": Color(0.62, 0.32, 0.20)},
	{"pos": Vector3(6.9, 0.45, 4.4), "radius": 0.45, "height": 0.9, "color": Color(0.30, 0.42, 0.52)},
]

## 阶段 3 测试用敌人：1 名巡逻兵。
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

const SUN_COLOR := Color(1.0, 0.93, 0.82, 1.0)
const SUN_ENERGY := 1.15
const SUN_ROTATION_DEGREES := Vector3(-55.0, -35.0, 0.0)
const SUN_SHADOW_MAX_DISTANCE := 32.0
const SUN_SHADOW_SPLIT_1 := 0.3
const SUN_SHADOW_BIAS := 0.12
const SUN_SHADOW_NORMAL_BIAS := 2.5
const AMBIENT_COLOR := Color(0.52, 0.63, 0.80, 1.0)
const AMBIENT_ENERGY := 0.58
const BACKGROUND_COLOR := Color(0.055, 0.078, 0.11, 1.0)
