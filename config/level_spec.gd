extends RefCounted
## 0.2R 随机大地图数据配置：LevelSpec 的房间模板库、掩体组合、随机目标、随机事件与生成参数。
## 结构：地图由若干房间模板（不同形状）+ 自动连廊/门洞拼装；所有规则与权重集中在与此文件。
## 新增中文文字后必须重跑 tools/subset_font.py。

## 0.4：地图网格扩大到 20×16 格 × 3m = 60m × 48m，房间更多、巡逻路线更长。
const CELL_SIZE := 3.0
const GRID_WIDTH := 20
const GRID_HEIGHT := 16

## 房间数量与生成重试。
const MIN_ROOMS := 6
const MAX_ROOMS := 8
const ROOM_PLACEMENT_ATTEMPTS := 180
const GENERATION_ATTEMPTS := 60
const FALLBACK_SEED := 20270101
const FIXED_SEED := -1  # -1 = 每次随机；设为非负整数则强制使用该种子

## 敌人数：基础 4–5 名，事件“加强巡逻”可再加 1 名，最多 6 名。
const MIN_ENEMIES := 4
const BASE_MAX_ENEMIES := 5
const MAX_ENEMIES := 6
## 巡逻路线偏向关键路径（出生点→目标→撤离点）：前 N 名敌人必定巡到关键路径格，
## 其余敌人按概率加入；数值越大，巡逻越常经过关键路线。
const KEY_ROUTE_PATROL_FORCED_COUNT := 1
const KEY_ROUTE_PATROL_CHANCE := 0.65

## 边界墙与室内隔墙尺寸：随机地图统一高度/厚度，避免相接处出现错台。
## 高度与 level_config.WALL_HEIGHT=2.6 保持一致。
const WALL_BOUNDARY_THICKNESS := 0.5
const WALL_INTERIOR_HEIGHT := 2.6
const WALL_INTERIOR_THICKNESS := 0.5
const DOOR_FRAME_COLOR := Color(0.30, 0.34, 0.42, 1.0)
const DOOR_LINTEL_HEIGHT := 2.35

## 各类可交互物件/随机点数量。
const CABINET_COUNT_MIN := 3
const CABINET_COUNT_MAX := 5
const CABINET_EXIT_OFFSET := 0.88
const STONE_COUNT_MIN := 5
const STONE_COUNT_MAX := 9
const STONE_DOUBLE_AMOUNT_CHANCE := 0.25
const LAMP_COUNT_MIN := 5
const LAMP_COUNT_MAX := 7
const LAMP_ENERGY_MIN := 1.2
const LAMP_ENERGY_MAX := 1.6
const LAMP_RANGE_MIN := 6.0
const LAMP_RANGE_MAX := 8.2
const COVER_FILL_CHANCE := 0.45
const EXTRA_STONES_PER_EVENT_DEFAULT := 2

## 0.4：随机地图里的危险物与武器补给数量。
## 地雷提高到 8–12 颗，并优先布置在通往目标/撤离点的关键路径上。
const LANDMINE_COUNT_MIN := 8
const LANDMINE_COUNT_MAX := 12
const LANDMINE_KEY_ROUTE_CHANCE := 0.70
const PISTOL_PICKUP_COUNT := 1
const AMMO_PICKUP_COUNT_MIN := 1
const AMMO_PICKUP_COUNT_MAX := 2
## 0.5：随机地图手推车 1–2 辆（仅放在非关键路径的剩余地面格，避免堵住目标/撤离路线）。
const CART_COUNT_MIN := 1
const CART_COUNT_MAX := 2
## 0.5：随机地图物资柜 2–3 个（只搜索一次，概率掉药包）。
const SUPPLY_CABINET_COUNT_MIN := 2
const SUPPLY_CABINET_COUNT_MAX := 3

## 地面／走廊与房间的低多边形色调（每间房从调色板取一种，避免整图一张底色）。
const CORRIDOR_FLOOR_COLOR := Color(0.17, 0.20, 0.23, 1.0)
const ROOM_FLOOR_TINTS := [
	Color(0.245, 0.275, 0.305, 1.0),
	Color(0.265, 0.275, 0.30, 1.0),
	Color(0.225, 0.28, 0.295, 1.0),
	Color(0.27, 0.265, 0.29, 1.0),
	Color(0.238, 0.255, 0.31, 1.0),
	Color(0.255, 0.28, 0.295, 1.0),
]
const LAMP_COLOR_PALETTE := [
	Color(1.0, 0.72, 0.42, 1.0),
	Color(0.62, 0.78, 1.0, 1.0),
	Color(1.0, 0.58, 0.30, 1.0),
	Color(1.0, 0.86, 0.66, 1.0),
]

## 房间模板库。cells 为相对格坐标（x 向右，y 向下 = 地图南向），会随机旋转/镜像。
const ROOM_TEMPLATES := [
	{
		"id": "rect_hall",
		"name": "矩形大厅",
		"weight": 3.0,
		"cells": [
			Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0),
			Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1),
			Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2), Vector2i(3, 2),
		],
	},
	{
		"id": "rect_room",
		"name": "方形房间",
		"weight": 2.0,
		"cells": [
			Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0),
			Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1),
		],
	},
	{
		"id": "small_room",
		"name": "小隔间",
		"weight": 1.2,
		"cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)],
	},
	{
		"id": "l_room",
		"name": "L 形房间",
		"weight": 2.2,
		"cells": [
			Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0),
			Vector2i(0, 1), Vector2i(0, 2), Vector2i(0, 3),
		],
	},
	{
		"id": "t_room",
		"name": "T 形房间",
		"weight": 2.0,
		"cells": [
			Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0),
			Vector2i(1, 1), Vector2i(1, 2), Vector2i(1, 3),
		],
	},
	{
		"id": "u_room",
		"name": "U 形房间",
		"weight": 1.6,
		"cells": [
			Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2), Vector2i(0, 3),
			Vector2i(3, 0), Vector2i(3, 1), Vector2i(3, 2), Vector2i(3, 3),
			Vector2i(1, 3), Vector2i(2, 3),
		],
	},
	{
		"id": "notched_hall",
		"name": "缺角大厅",
		"weight": 2.0,
		"cells": [
			Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0),
			Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1),
			Vector2i(0, 2), Vector2i(1, 2), Vector2i(0, 3), Vector2i(1, 3),
		],
	},
	{
		"id": "long_gallery",
		"name": "长廊展厅",
		"weight": 1.6,
		"cells": [
			Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0),
			Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1), Vector2i(4, 1),
		],
	},
]

## 掩体组合：放在单个 3m 格内，offset 为相对格子中心的水平偏移；kind 支持 box / barrel。
const COVER_PATTERNS := [
	{
		"id": "single_crate",
		"weight": 3.0,
		"pieces": [
			{"kind": "box", "offset": Vector3(0.0, 0.0, 0.0), "size": Vector3(1.15, 1.15, 1.15), "color": Color(0.55, 0.38, 0.23, 1.0)},
		],
	},
	{
		"id": "crate_pair",
		"weight": 2.4,
		"pieces": [
			{"kind": "box", "offset": Vector3(-0.52, 0.0, 0.05), "size": Vector3(0.86, 0.86, 0.86), "color": Color(0.50, 0.34, 0.21, 1.0)},
			{"kind": "box", "offset": Vector3(0.5, 0.0, -0.08), "size": Vector3(0.78, 0.78, 0.78), "color": Color(0.62, 0.44, 0.27, 1.0)},
		],
	},
	{
		"id": "barrel_pair",
		"weight": 2.4,
		"pieces": [
			{"kind": "barrel", "offset": Vector3(-0.42, 0.0, 0.25), "radius": 0.34, "height": 0.95, "color": Color(0.62, 0.32, 0.20, 1.0)},
			{"kind": "barrel", "offset": Vector3(0.42, 0.0, -0.20), "radius": 0.32, "height": 0.85, "color": Color(0.30, 0.42, 0.52, 1.0)},
		],
	},
	{
		"id": "barrel_trio",
		"weight": 1.3,
		"pieces": [
			{"kind": "barrel", "offset": Vector3(-0.42, 0.0, -0.25), "radius": 0.31, "height": 0.88, "color": Color(0.62, 0.32, 0.20, 1.0)},
			{"kind": "barrel", "offset": Vector3(0.0, 0.0, 0.34), "radius": 0.30, "height": 0.84, "color": Color(0.30, 0.42, 0.52, 1.0)},
			{"kind": "barrel", "offset": Vector3(0.42, 0.0, -0.15), "radius": 0.29, "height": 0.82, "color": Color(0.48, 0.38, 0.24, 1.0)},
		],
	},
	{
		"id": "crate_barrel",
		"weight": 2.0,
		"pieces": [
			{"kind": "box", "offset": Vector3(-0.20, 0.0, -0.35), "size": Vector3(0.95, 0.95, 0.95), "color": Color(0.55, 0.37, 0.22, 1.0)},
			{"kind": "barrel", "offset": Vector3(0.40, 0.0, 0.40), "radius": 0.32, "height": 0.85, "color": Color(0.30, 0.42, 0.52, 1.0)},
		],
	},
	{
		"id": "low_barrier",
		"weight": 2.0,
		"pieces": [
			{"kind": "box", "offset": Vector3(0.0, 0.0, 0.0), "size": Vector3(1.9, 1.0, 0.34), "color": Color(0.42, 0.45, 0.52, 1.0)},
		],
	},
	{
		"id": "pillar",
		"weight": 1.5,
		"pieces": [
			{"kind": "box", "offset": Vector3(0.0, 0.0, 0.0), "size": Vector3(0.6, 2.2, 0.6), "color": Color(0.40, 0.44, 0.53, 1.0)},
		],
	},
	{
		"id": "crate_stack",
		"weight": 1.5,
		"pieces": [
			{"kind": "box", "offset": Vector3(0.0, 0.0, 0.0), "size": Vector3(0.9, 1.5, 0.9), "color": Color(0.50, 0.36, 0.23, 1.0)},
		],
	},
]

## 随机目标物品（名称/颜色/发光/拾取半径）。
const TARGET_ITEMS := [
	{"name": "情报芯片", "color": Color(1.0, 0.66, 0.28, 1.0), "emission_energy": 2.6, "pickup_radius": 1.05},
	{"name": "加密硬盘", "color": Color(0.35, 0.82, 1.0, 1.0), "emission_energy": 2.5, "pickup_radius": 1.05},
	{"name": "机密文件", "color": Color(0.55, 1.0, 0.55, 1.0), "emission_energy": 2.2, "pickup_radius": 1.05},
	{"name": "走私账本", "color": Color(1.0, 0.45, 0.72, 1.0), "emission_energy": 2.4, "pickup_radius": 1.05},
]

## 随机事件：每张图 1–2 个（不重复），权重与效果集中在此。
const MIN_EVENTS := 1
const MAX_EVENTS := 2
const EVENTS := [
	{"id": "fog", "name": "浓雾", "weight": 3.0, "fog_multiplier": 1.55, "ambient_multiplier": 0.9},
	{"id": "blackout", "name": "局部停电", "weight": 3.0, "lamp_energy_multiplier": 0.5},
	{"id": "supply_drop", "name": "补给掉落", "weight": 2.0, "extra_stones": 2},
	{"id": "extra_patrol", "name": "加强巡逻", "weight": 2.0, "extra_enemies": 1},
]
