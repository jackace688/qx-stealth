extends RefCounted
## 0.2R 随机大地图生成器：
## 1) 按 config/level_spec.gd 的房间模板在 20×16 网格上拼装房间，形状含矩形/L/T/U/缺角/长厅；
## 2) 用 BFS 连廊与门洞把新房间接入已有区域，保证每个房间连通；
## 3) 按“同一归属或门洞”关系合并外墙、内墙与门洞，地面按房间/走廊合并矩形并分色；
## 4) 按房间图距离选择出生点、目标房、撤离房，生成可通行校验后的敌人巡逻路线；
## 5) 随机目标物品、物资点、躲藏柜、灯、掩体组合与 1–2 个随机事件；
## 6) 失败自动换种子重试，最后回退到固定种子。
## 所有坐标与判定都在这里完成，场景脚本只负责按生成的 LevelSpec 建节点。

const Spec = preload("res://config/level_spec.gd")
const Cfg = preload("res://config/level_config.gd")
const HazardZoneCfg = preload("res://config/hazard_zone_config.gd")

const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]


static func generate(seed_value: int = -1) -> Dictionary:
	var requested_seed: int = seed_value
	var base_seed: int = seed_value
	if base_seed < 0:
		var random_seed_rng := RandomNumberGenerator.new()
		random_seed_rng.randomize()
		base_seed = int(random_seed_rng.randi() & 0x7fffffff)
		if base_seed <= 0:
			base_seed = 1
	for attempt in range(Spec.GENERATION_ATTEMPTS):
		var actual_seed: int = base_seed + attempt
		var result: Dictionary = _try_generate(actual_seed)
		if not result.is_empty():
			result["requested_seed"] = requested_seed
			return result
	var fallback: Dictionary = _try_generate(Spec.FALLBACK_SEED)
	if fallback.is_empty():
		push_error("随机地图生成失败：回退种子也未能通过校验")
		return {}
	fallback["requested_seed"] = requested_seed
	return fallback


static func _try_generate(seed: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var floorplan: Dictionary = _build_floorplan(rng)
	if floorplan.is_empty():
		return {}
	var floor_owner: Dictionary = floorplan["floor_owner"]
	var door_edges: Dictionary = floorplan["door_edges"]
	var rooms: Array = floorplan["rooms"]
	var room_names: Array = floorplan["room_names"]

	var walls_result: Dictionary = _build_walls_and_doors(floor_owner, door_edges)
	var outer_walls: Array = walls_result["outer_walls"]
	var inner_walls: Array = walls_result["inner_walls"]
	var doorways: Array = walls_result["doorways"]
	var door_cells: Array = walls_result["door_cells"]
	var floor_rects: Array = _build_floor_rects(floor_owner)

	var room_count: int = rooms.size()
	var spawn_room: int = rng.randi_range(0, room_count - 1)
	var spawn_cell: Vector2i = _center_cell(rooms[spawn_room])
	var spawn_distances: Array = _distances_between_rooms(rooms, spawn_room, floor_owner, door_edges)
	var target_room: int = _pick_farthest_room(spawn_distances, [spawn_room], rng)
	if target_room < 0:
		return {}
	var target_cell: Vector2i = _center_cell(rooms[target_room])
	var target_distances: Array = _distances_between_rooms(rooms, target_room, floor_owner, door_edges)
	var extraction_room: int = _pick_farthest_room(target_distances, [target_room, spawn_room], rng)
	if extraction_room < 0:
		extraction_room = _pick_farthest_room(target_distances, [target_room], rng)
	if extraction_room < 0:
		return {}
	var extraction_cell: Vector2i = _center_cell(rooms[extraction_room])
	if spawn_cell == target_cell or target_cell == extraction_cell or spawn_cell == extraction_cell:
		return {}
	if not _all_floor_connected(spawn_cell, floor_owner, door_edges):
		return {}

	var path_to_target: Array[Vector2i] = _find_path(spawn_cell, target_cell, floor_owner, door_edges)
	var path_to_extraction: Array[Vector2i] = _find_path(target_cell, extraction_cell, floor_owner, door_edges)
	if path_to_target.is_empty() or path_to_extraction.is_empty():
		return {}

	var protected: Dictionary = {}
	protected[spawn_cell] = true
	protected[target_cell] = true
	protected[extraction_cell] = true
	for c in path_to_target:
		protected[c] = true
	for c in path_to_extraction:
		protected[c] = true
	for door_cell_v in door_cells:
		var door_cell: Vector2i = door_cell_v
		protected[door_cell] = true
	## 关键路径格子（出生点→目标→撤离点，去重）：巡逻与地雷都参考这份列表。
	var key_route_cells: Array[Vector2i] = []
	var key_route_seen: Dictionary = {}
	for c in path_to_target:
		if not key_route_seen.has(c):
			key_route_seen[c] = true
			key_route_cells.append(c)
	for c in path_to_extraction:
		if not key_route_seen.has(c):
			key_route_seen[c] = true
			key_route_cells.append(c)
	## 地雷禁放格：出生点/目标/撤离点以及之后放置的掩体、柜子、灯柱、石子。
	## 注意：敌人巡逻/起始格不在地雷禁放格中——地雷只会被玩家或石子触发，不会因敌人路过而爆炸。
	var mine_blocked_cells: Dictionary = {}
	mine_blocked_cells[spawn_cell] = true
	mine_blocked_cells[target_cell] = true
	mine_blocked_cells[extraction_cell] = true

	# ---------- 随机事件 ----------
	var event_state: Dictionary = _pick_events(rng)
	var events: Array = event_state["events"]
	var event_names: Array = event_state["event_names"]
	var extra_enemies: int = int(event_state["extra_enemies"])
	var extra_stones: int = int(event_state["extra_stones"])
	var fog_multiplier: float = float(event_state["fog_multiplier"])
	var ambient_multiplier: float = float(event_state["ambient_multiplier"])
	var lamp_energy_multiplier: float = float(event_state["lamp_energy_multiplier"])

	# ---------- 敌人巡逻路线 ----------
	var enemy_count: int = clampi(rng.randi_range(Spec.MIN_ENEMIES, Spec.BASE_MAX_ENEMIES) + extra_enemies, Spec.MIN_ENEMIES, Spec.MAX_ENEMIES)
	var enemy_list: Array = []
	var enemy_start_rooms: Array[int] = []
	for room_index in range(room_count):
		if room_index != spawn_room:
			enemy_start_rooms.append(room_index)
	if enemy_start_rooms.is_empty():
		enemy_start_rooms.append(spawn_room)
	_shuffle_ints(enemy_start_rooms, rng)
	var used_start_cells: Dictionary = {}
	for enemy_index in range(enemy_count):
		var start_room: int = enemy_start_rooms[enemy_index % enemy_start_rooms.size()]
		var patrol_start_cell: Vector2i = _choose_room_cell(rooms[start_room], used_start_cells)
		used_start_cells[patrol_start_cell] = true
		var start_room_distances: Array = _distances_between_rooms(rooms, start_room, floor_owner, door_edges)
		var patrol_end_cell: Vector2i = Vector2i(-1, -1)
		var use_key_patrol: bool = enemy_index < Spec.KEY_ROUTE_PATROL_FORCED_COUNT or rng.randf() < Spec.KEY_ROUTE_PATROL_CHANCE
		if use_key_patrol:
			patrol_end_cell = _pick_key_route_cell(key_route_cells, patrol_start_cell, spawn_cell, rng)
		if patrol_end_cell.x < 0:
			var patrol_target_room: int = _pick_farthest_room(start_room_distances, [start_room], rng)
			if patrol_target_room < 0:
				return {}
			patrol_end_cell = _center_cell(rooms[patrol_target_room])
		if patrol_start_cell == patrol_end_cell:
			return {}
		var route_path: Array[Vector2i] = _find_path(patrol_start_cell, patrol_end_cell, floor_owner, door_edges)
		if route_path.is_empty():
			return {}
		var waypoint_cells: Array[Vector2i] = _simplify_waypoints(route_path)
		if waypoint_cells.size() < 2:
			return {}
		var patrol_points: Array = []
		for wi in range(1, waypoint_cells.size()):
			patrol_points.append(_cell_center_world(waypoint_cells[wi], 0.02))
		for wi in range(waypoint_cells.size() - 2, 0, -1):
			patrol_points.append(_cell_center_world(waypoint_cells[wi], 0.02))
		patrol_points.append(_cell_center_world(waypoint_cells[0], 0.02))
		if patrol_points.size() < 2:
			return {}
		var start_world: Vector3 = _cell_center_world(waypoint_cells[0], 0.02)
		var first_world: Vector3 = _cell_center_world(waypoint_cells[1], 0.02)
		var facing: Vector3 = first_world - start_world
		var yaw_degrees: float = rad_to_deg(atan2(facing.x, facing.z))
		enemy_list.append({
			"position": start_world,
			"yaw_degrees": yaw_degrees,
			"patrol_points": patrol_points,
		})
		for route_cell in route_path:
			protected[route_cell] = true

	# ---------- 随机目标、撤离与关键路径 ----------
	var target_choice: Dictionary = _pick_weighted(Spec.TARGET_ITEMS, "", rng)
	var target_name: String = String(target_choice.get("name", "情报芯片"))
	var target_data: Dictionary = Cfg.TARGET_INFO.duplicate(true)
	target_data["name"] = target_name
	target_data["color"] = target_choice.get("color", Cfg.TARGET_INFO["color"])
	target_data["emission_energy"] = float(target_choice.get("emission_energy", 2.6))
	target_data["pickup_radius"] = float(target_choice.get("pickup_radius", 1.05))
	target_data["position"] = _cell_center_world(target_cell, 0.0)

	var extraction_data: Dictionary = Cfg.EXTRACTION_INFO.duplicate(true)
	extraction_data["name"] = "撤离点"
	extraction_data["radius"] = 1.25
	extraction_data["position"] = _cell_center_world(extraction_cell, 0.0)

	var spawn_world: Vector3 = _cell_center_world(spawn_cell, 0.02)
	var target_world: Vector3 = _cell_center_world(target_cell, 0.0)
	var to_target: Vector3 = target_world - spawn_world
	var spawn_yaw: float = rad_to_deg(atan2(to_target.x, to_target.z))

	var key_path_cells: Array[Vector2i] = []
	for c in _simplify_waypoints(path_to_target):
		key_path_cells.append(c)
	for c in _simplify_waypoints(path_to_extraction):
		if key_path_cells.is_empty() or key_path_cells[key_path_cells.size() - 1] != c:
			key_path_cells.append(c)
	var key_path_world: Array = []
	for c in key_path_cells:
		key_path_world.append(_cell_center_world(c, 0.15))

	# ---------- 掩体组合（按格放置）----------
	var room_cells: Array[Vector2i] = []
	for room_v in rooms:
		var room_cell_list: Array = room_v
		for c_v in room_cell_list:
			room_cells.append(c_v as Vector2i)
	var all_floor_cells: Array[Vector2i] = []
	for cell_v in floor_owner.keys():
		all_floor_cells.append(cell_v as Vector2i)

	var free_room_cells: Array[Vector2i] = []
	for c in room_cells:
		if not protected.has(c):
			free_room_cells.append(c)
	_shuffle_cells(free_room_cells, rng)
	var props: Array = []
	var barrels: Array = []
	var cover_placed: int = 0
	for idx in range(free_room_cells.size()):
		var cell: Vector2i = free_room_cells[idx]
		if protected.has(cell):
			continue
		if idx == 0 or rng.randf() < Spec.COVER_FILL_CHANCE:
			if _place_cover_pattern(cell, rng, props, barrels):
				protected[cell] = true
				mine_blocked_cells[cell] = true
				cover_placed += 1

	# ---------- 躲藏柜 ----------
	var cabinets: Array = []
	var cabinet_candidates: Array[Vector2i] = []
	for c in room_cells:
		if not protected.has(c):
			cabinet_candidates.append(c)
	_shuffle_cells(cabinet_candidates, rng)
	var cabinet_count: int = mini(rng.randi_range(Spec.CABINET_COUNT_MIN, Spec.CABINET_COUNT_MAX), cabinet_candidates.size())
	for i in range(cabinet_count):
		var cell: Vector2i = cabinet_candidates[i]
		var direction: Vector2i = DIRS[rng.randi_range(0, DIRS.size() - 1)]
		var exit_offset := Vector3(float(direction.x) * Spec.CABINET_EXIT_OFFSET, 0.0, float(direction.y) * Spec.CABINET_EXIT_OFFSET)
		cabinets.append({"position": _cell_center_world(cell, 0.0), "exit_offset": exit_offset})
		protected[cell] = true
		mine_blocked_cells[cell] = true

	# ---------- 灯柱（房间与走廊剩余格）----------
	var lamps: Array = []
	var lamp_candidates: Array[Vector2i] = []
	for c in all_floor_cells:
		if not protected.has(c):
			lamp_candidates.append(c)
	_shuffle_cells(lamp_candidates, rng)
	var lamp_count: int = mini(rng.randi_range(Spec.LAMP_COUNT_MIN, Spec.LAMP_COUNT_MAX), lamp_candidates.size())
	for i in range(lamp_count):
		var cell: Vector2i = lamp_candidates[i]
		var center: Vector3 = _cell_center_world(cell, 0.0)
		var offset_x: float = 0.72 if rng.randf() < 0.5 else -0.72
		var offset_z: float = 0.72 if rng.randf() < 0.5 else -0.72
		var color: Color = Spec.LAMP_COLOR_PALETTE[rng.randi_range(0, Spec.LAMP_COLOR_PALETTE.size() - 1)]
		lamps.append({
			"post": Vector3(center.x + offset_x, 0.0, center.z + offset_z),
			"color": color,
			"energy": rng.randf_range(Spec.LAMP_ENERGY_MIN, Spec.LAMP_ENERGY_MAX) * lamp_energy_multiplier,
			"range": rng.randf_range(Spec.LAMP_RANGE_MIN, Spec.LAMP_RANGE_MAX),
		})
		protected[cell] = true
		mine_blocked_cells[cell] = true

	# ---------- 石子物资点 ----------
	var stones: Array = []
	var stone_candidates: Array[Vector2i] = []
	for c in all_floor_cells:
		if not protected.has(c):
			stone_candidates.append(c)
	_shuffle_cells(stone_candidates, rng)
	var stone_count: int = mini(rng.randi_range(Spec.STONE_COUNT_MIN, Spec.STONE_COUNT_MAX) + extra_stones, stone_candidates.size())
	for i in range(stone_count):
		var cell: Vector2i = stone_candidates[i]
		var center: Vector3 = _cell_center_world(cell, 0.0)
		var jitter_x: float = rng.randf_range(-0.28, 0.28)
		var jitter_z: float = rng.randf_range(-0.28, 0.28)
		var amount: int = 2 if rng.randf() < Spec.STONE_DOUBLE_AMOUNT_CHANCE else 1
		stones.append({
			"position": Vector3(center.x + jitter_x, 0.0, center.z + jitter_z),
			"amount": amount,
		})
		protected[cell] = true
		mine_blocked_cells[cell] = true

	# ---------- 0.4 地雷、消音手枪与弹药补给 ----------
	## 优先把地雷放在关键路径上；避开出生点/目标/撤离点以及掩体/柜子/灯柱/石子格。
	## 门洞格同样可以放雷，用于保证小地图也能达到 8–12 颗的难度目标。
	## 地雷只会被玩家或石子触发，敌人巡逻/起始格可以埋伏（爆炸范围会波及附近敌人）。
	var key_mine_candidates: Array[Vector2i] = []
	for c in key_route_cells:
		if mine_blocked_cells.has(c):
			continue
		key_mine_candidates.append(c)
	_shuffle_cells(key_mine_candidates, rng)
	var remaining_cells: Array[Vector2i] = []
	for c in all_floor_cells:
		if mine_blocked_cells.has(c) or key_route_seen.has(c):
			continue
		remaining_cells.append(c)
	_shuffle_cells(remaining_cells, rng)
	var landmines: Array = []
	## 为手枪/弹药和手推车至少预留一些普通地面格，避免地雷把剩余格子全部占完。
	var weapon_reserve: int = Spec.PISTOL_PICKUP_COUNT + Spec.AMMO_PICKUP_COUNT_MAX + Spec.CART_COUNT_MAX + Spec.SUPPLY_CABINET_COUNT_MAX + HazardZoneCfg.ZONE_COUNT_MAX
	var mine_pool_size: int = key_mine_candidates.size() + maxi(remaining_cells.size() - weapon_reserve, 0)
	var landmine_count: int = mini(rng.randi_range(Spec.LANDMINE_COUNT_MIN, Spec.LANDMINE_COUNT_MAX), mine_pool_size)
	for i in range(landmine_count):
		var mine_cell: Vector2i = Vector2i(-1, -1)
		var use_key_mine: bool = not key_mine_candidates.is_empty() and (rng.randf() < Spec.LANDMINE_KEY_ROUTE_CHANCE or remaining_cells.size() <= weapon_reserve)
		if use_key_mine:
			mine_cell = key_mine_candidates.pop_back()
		elif remaining_cells.size() > weapon_reserve:
			mine_cell = remaining_cells.pop_back()
		elif not key_mine_candidates.is_empty():
			mine_cell = key_mine_candidates.pop_back()
		else:
			break
		var mine_center: Vector3 = _cell_center_world(mine_cell, 0.0)
		landmines.append({
			"position": Vector3(
				mine_center.x + rng.randf_range(-0.32, 0.32),
				0.0,
				mine_center.z + rng.randf_range(-0.32, 0.32)
			),
		})
		protected[mine_cell] = true

	var weapon_pickups: Array = []
	if not remaining_cells.is_empty():
		var pistol_cell: Vector2i = remaining_cells.pop_back()
		weapon_pickups.append({"kind": "pistol", "position": _cell_center_world(pistol_cell, 0.0)})
		protected[pistol_cell] = true
	var ammo_count: int = mini(rng.randi_range(Spec.AMMO_PICKUP_COUNT_MIN, Spec.AMMO_PICKUP_COUNT_MAX), remaining_cells.size())
	for i in range(ammo_count):
		var ammo_cell: Vector2i = remaining_cells.pop_back()
		weapon_pickups.append({"kind": "ammo", "position": _cell_center_world(ammo_cell, 0.0)})
		protected[ammo_cell] = true

	var carts: Array = []
	var cart_count: int = mini(rng.randi_range(Spec.CART_COUNT_MIN, Spec.CART_COUNT_MAX), remaining_cells.size())
	for i in range(cart_count):
		var cart_cell: Vector2i = remaining_cells.pop_back()
		var cart_center: Vector3 = _cell_center_world(cart_cell, 0.0)
		carts.append({
			"position": Vector3(
				cart_center.x + rng.randf_range(-0.18, 0.18),
				0.0,
				cart_center.z + rng.randf_range(-0.18, 0.18)
			),
		})
		protected[cart_cell] = true

	var supply_cabinets: Array = []
	var supply_count: int = mini(rng.randi_range(Spec.SUPPLY_CABINET_COUNT_MIN, Spec.SUPPLY_CABINET_COUNT_MAX), remaining_cells.size())
	for i in range(supply_count):
		var supply_cell: Vector2i = remaining_cells.pop_back()
		var supply_center: Vector3 = _cell_center_world(supply_cell, 0.0)
		supply_cabinets.append({
			"position": Vector3(
				supply_center.x + rng.randf_range(-0.25, 0.25),
				0.0,
				supply_center.z + rng.randf_range(-0.25, 0.25)
			),
		})
		protected[supply_cell] = true

	# ---------- 0.5 随机危险区（火焰区 / 毒气区） ----------
	## 仅在剩余地面格生成，避开关键路径、门洞、拾取物与道具格；只做地面半透明警示，不创建光源。
	var hazard_zones: Array = []
	var hazard_count: int = mini(rng.randi_range(HazardZoneCfg.ZONE_COUNT_MIN, HazardZoneCfg.ZONE_COUNT_MAX), remaining_cells.size())
	for i in range(hazard_count):
		var hazard_cell: Vector2i = remaining_cells.pop_back()
		var hazard_type: String = HazardZoneCfg.ZONE_GAS if rng.randf() < 0.5 else HazardZoneCfg.ZONE_FIRE
		var hazard_center: Vector3 = _cell_center_world(hazard_cell, 0.0)
		hazard_zones.append({
			"type": hazard_type,
			"position": Vector3(
				hazard_center.x + rng.randf_range(-0.3, 0.3),
				0.0,
				hazard_center.z + rng.randf_range(-0.3, 0.3)
			),
			"radius": HazardZoneCfg.get_zone_radius(hazard_type),
		})
		protected[hazard_cell] = true

	var level_name: String = "随机地图 · 种子 %d" % seed
	var summary: String = "出生点 → %s → 撤离点（%d 个房间·%d 名敌人）" % [target_name, room_count, enemy_list.size()]
	return {
		"name": level_name,
		"generated": true,
		"seed": seed,
		"grid_size": Vector2i(Spec.GRID_WIDTH, Spec.GRID_HEIGHT),
		"cell_size": Spec.CELL_SIZE,
		"map_size": Vector2(Spec.GRID_WIDTH * Spec.CELL_SIZE, Spec.GRID_HEIGHT * Spec.CELL_SIZE),
		"floor_rects": floor_rects,
		"outer_walls": outer_walls,
		"inner_walls": inner_walls,
		"doorways": doorways,
		"player_spawn": spawn_world,
		"player_yaw_degrees": spawn_yaw,
		"target_item": target_data,
		"extraction": extraction_data,
		"enemies": enemy_list,
		"cabinets": cabinets,
		"stones": stones,
		"landmines": landmines,
		"weapon_pickups": weapon_pickups,
		"carts": carts,
		"supply_cabinets": supply_cabinets,
		"hazard_zones": hazard_zones,
		"lamps": lamps,
		"props": props,
		"barrels": barrels,
		"room_count": room_count,
		"room_names": room_names,
		"events": events,
		"event_names": event_names,
		"key_path": key_path_world,
		"key_path_summary": summary,
		"fog_multiplier": fog_multiplier,
		"ambient_multiplier": ambient_multiplier,
		"lamp_energy_multiplier": lamp_energy_multiplier,
		"cover_count": cover_placed,
	}


# ============================== 房间拼装 ==============================

static func _build_floorplan(rng: RandomNumberGenerator) -> Dictionary:
	var floor_owner: Dictionary = {}
	var door_edges: Dictionary = {}
	var rooms: Array = []
	var room_names: Array = []
	var target_rooms: int = rng.randi_range(Spec.MIN_ROOMS, Spec.MAX_ROOMS)
	for slot in range(target_rooms):
		var placed: bool = false
		for attempt in range(Spec.ROOM_PLACEMENT_ATTEMPTS):
			var template: Dictionary = _pick_weighted(Spec.ROOM_TEMPLATES, "weight", rng)
			var cells: Array[Vector2i] = _transformed_cells(template, rng)
			if cells.is_empty():
				continue
			var bounds_w: int = 0
			var bounds_h: int = 0
			for c in cells:
				bounds_w = maxi(bounds_w, c.x + 1)
				bounds_h = maxi(bounds_h, c.y + 1)
			if bounds_w > Spec.GRID_WIDTH or bounds_h > Spec.GRID_HEIGHT:
				continue
			var origin := Vector2i(
				rng.randi_range(0, Spec.GRID_WIDTH - bounds_w),
				rng.randi_range(0, Spec.GRID_HEIGHT - bounds_h)
			)
			var world_cells: Array[Vector2i] = []
			var new_set: Dictionary = {}
			var overlap: bool = false
			for c in cells:
				var world_cell: Vector2i = c + origin
				if floor_owner.has(world_cell):
					overlap = true
					break
				world_cells.append(world_cell)
				new_set[world_cell] = true
			if overlap:
				continue
			var connected: bool = false
			if floor_owner.is_empty():
				connected = true
			else:
				var direct_key: String = _find_direct_door_key(world_cells, floor_owner, rng)
				if direct_key != "":
					door_edges[direct_key] = true
					connected = true
				else:
					var corridor: Dictionary = _find_corridor(world_cells, new_set, floor_owner, rng)
					if not corridor.is_empty():
						var corridor_cells: Array = corridor["cells"]
						for corridor_cell_v in corridor_cells:
							var corridor_cell: Vector2i = corridor_cell_v
							floor_owner[corridor_cell] = -1
						door_edges[String(corridor["door_a"])] = true
						door_edges[String(corridor["door_b"])] = true
						connected = true
			if not connected:
				continue
			var room_index: int = rooms.size()
			for room_cell in world_cells:
				floor_owner[room_cell] = room_index
			rooms.append(world_cells)
			room_names.append(String(template.get("name", "房间")))
			placed = true
			break
		if not placed:
			break
	if rooms.size() < Spec.MIN_ROOMS:
		return {}
	return {
		"floor_owner": floor_owner,
		"door_edges": door_edges,
		"rooms": rooms,
		"room_names": room_names,
	}


static func _transformed_cells(template: Dictionary, rng: RandomNumberGenerator) -> Array[Vector2i]:
	var raw_cells: Array = template.get("cells", [])
	var rotation: int = rng.randi_range(0, 3)
	var mirror: bool = rng.randf() < 0.5
	var transformed: Array[Vector2i] = []
	for raw_cell in raw_cells:
		var cell: Vector2i = raw_cell
		var x: int = cell.x
		var y: int = cell.y
		if mirror:
			x = -x
		for i in range(rotation):
			var rotated_x: int = -y
			var rotated_y: int = x
			x = rotated_x
			y = rotated_y
		transformed.append(Vector2i(x, y))
	var min_x: int = 0
	var min_y: int = 0
	var first: bool = true
	for cell in transformed:
		if first or cell.x < min_x:
			min_x = cell.x
		if first or cell.y < min_y:
			min_y = cell.y
		first = false
	var normalized: Array[Vector2i] = []
	for cell in transformed:
		normalized.append(Vector2i(cell.x - min_x, cell.y - min_y))
	_sort_cells(normalized)
	return normalized


static func _sort_cells(cells: Array[Vector2i]) -> void:
	for i in range(1, cells.size()):
		var current: Vector2i = cells[i]
		var j: int = i - 1
		while j >= 0 and _cell_less(current, cells[j]):
			cells[j + 1] = cells[j]
			j -= 1
		cells[j + 1] = current


static func _cell_less(a: Vector2i, b: Vector2i) -> bool:
	if a.y != b.y:
		return a.y < b.y
	return a.x < b.x


static func _find_direct_door_key(world_cells: Array[Vector2i], floor_owner: Dictionary, rng: RandomNumberGenerator) -> String:
	var keys: Array[String] = []
	for cell in world_cells:
		for dir in DIRS:
			var neighbor: Vector2i = cell + dir
			if floor_owner.has(neighbor):
				keys.append(_edge_key(cell, neighbor))
	if keys.is_empty():
		return ""
	return keys[rng.randi_range(0, keys.size() - 1)]


static func _find_corridor(world_cells: Array[Vector2i], new_set: Dictionary, floor_owner: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var queue: Array[Vector2i] = []
	var parent: Dictionary = {}
	var start_of: Dictionary = {}
	var visited: Dictionary = {}
	for cell in world_cells:
		for dir in DIRS:
			var neighbor: Vector2i = cell + dir
			if not _in_bounds(neighbor):
				continue
			if new_set.has(neighbor) or floor_owner.has(neighbor):
				continue
			if visited.has(neighbor):
				continue
			visited[neighbor] = true
			parent[neighbor] = Vector2i(-1, -1)
			start_of[neighbor] = cell
			queue.append(neighbor)
	var head: int = 0
	while head < queue.size():
		var current: Vector2i = queue[head]
		head += 1
		for dir in DIRS:
			var neighbor: Vector2i = current + dir
			if not _in_bounds(neighbor):
				continue
			if new_set.has(neighbor):
				continue
			if floor_owner.has(neighbor):
				var path: Array[Vector2i] = []
				var walk: Vector2i = current
				while walk != Vector2i(-1, -1):
					path.push_front(walk)
					walk = parent[walk]
				if path.is_empty():
					continue
				var start_room_cell: Vector2i = start_of[current]
				return {
					"cells": path,
					"door_a": _edge_key(start_room_cell, path[0]),
					"door_b": _edge_key(current, neighbor),
				}
			if not visited.has(neighbor) and not floor_owner.has(neighbor):
				visited[neighbor] = true
				parent[neighbor] = current
				start_of[neighbor] = start_of[current]
				queue.append(neighbor)
	return {}


static func _in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < Spec.GRID_WIDTH and cell.y < Spec.GRID_HEIGHT


static func _edge_key(a: Vector2i, b: Vector2i) -> String:
	var index_a: int = a.y * Spec.GRID_WIDTH + a.x
	var index_b: int = b.y * Spec.GRID_WIDTH + b.x
	if index_a > index_b:
		var temp: int = index_a
		index_a = index_b
		index_b = temp
	return "%d:%d" % [index_a, index_b]


static func _cell_center_world(cell: Vector2i, y: float) -> Vector3:
	var half_width: float = float(Spec.GRID_WIDTH) * 0.5
	var half_height: float = float(Spec.GRID_HEIGHT) * 0.5
	return Vector3(
		(float(cell.x) - half_width + 0.5) * Spec.CELL_SIZE,
		y,
		(float(cell.y) - half_height + 0.5) * Spec.CELL_SIZE
	)


static func _pick_weighted(items: Array, weight_key: String, rng: RandomNumberGenerator) -> Dictionary:
	var total_weight: float = 0.0
	for item_v in items:
		var item: Dictionary = item_v
		var weight: float = 1.0
		if weight_key != "" and item.has(weight_key):
			weight = float(item[weight_key])
		total_weight += maxf(weight, 0.0)
	if total_weight <= 0.0:
		return items[rng.randi_range(0, items.size() - 1)] as Dictionary
	var pick: float = rng.randf() * total_weight
	var accumulated: float = 0.0
	for item_v in items:
		var item: Dictionary = item_v
		var weight: float = 1.0
		if weight_key != "" and item.has(weight_key):
			weight = float(item[weight_key])
		accumulated += maxf(weight, 0.0)
		if pick <= accumulated:
			return item
	return items[items.size() - 1] as Dictionary


static func _shuffle_cells(cells: Array[Vector2i], rng: RandomNumberGenerator) -> void:
	for i in range(cells.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var temp: Vector2i = cells[i]
		cells[i] = cells[j]
		cells[j] = temp


static func _shuffle_ints(values: Array[int], rng: RandomNumberGenerator) -> void:
	for i in range(values.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var temp: int = values[i]
		values[i] = values[j]
		values[j] = temp


# ============================== 墙、门、地面 ==============================

static func _floor_neighbors(cell: Vector2i, floor_owner: Dictionary, door_edges: Dictionary) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var owner: int = int(floor_owner[cell])
	for dir in DIRS:
		var neighbor: Vector2i = cell + dir
		if not floor_owner.has(neighbor):
			continue
		var neighbor_owner: int = int(floor_owner[neighbor])
		if neighbor_owner == owner or door_edges.has(_edge_key(cell, neighbor)):
			result.append(neighbor)
	return result


static func _build_walls_and_doors(floor_owner: Dictionary, door_edges: Dictionary) -> Dictionary:
	var outer_groups: Dictionary = {}
	var inner_groups: Dictionary = {}
	var doorways: Array = []
	var door_cells: Array = []
	for cell_v in floor_owner.keys():
		var cell: Vector2i = cell_v
		var owner: int = int(floor_owner[cell])
		for dir in DIRS:
			var neighbor: Vector2i = cell + dir
			if not _in_bounds(neighbor) or not floor_owner.has(neighbor):
				_add_edge_group(outer_groups, cell, dir)
				continue
			if not _cell_less(cell, neighbor):
				continue
			var neighbor_owner: int = int(floor_owner[neighbor])
			if neighbor_owner == owner:
				continue
			var key: String = _edge_key(cell, neighbor)
			if door_edges.has(key):
				doorways.append(_door_descriptor(cell, neighbor))
				if not door_cells.has(cell):
					door_cells.append(cell)
				if not door_cells.has(neighbor):
					door_cells.append(neighbor)
			else:
				_add_edge_group(inner_groups, cell, dir)

	var outer_walls: Array = _groups_to_walls(outer_groups, Cfg.WALL_HEIGHT, Spec.WALL_BOUNDARY_THICKNESS)
	var inner_walls: Array = _groups_to_walls(inner_groups, Spec.WALL_INTERIOR_HEIGHT, Spec.WALL_INTERIOR_THICKNESS)
	return {
		"outer_walls": outer_walls,
		"inner_walls": inner_walls,
		"doorways": doorways,
		"door_cells": door_cells,
	}


static func _add_edge_group(groups: Dictionary, cell: Vector2i, dir: Vector2i) -> void:
	var half_width: float = float(Spec.GRID_WIDTH) * 0.5
	var half_height: float = float(Spec.GRID_HEIGHT) * 0.5
	var x_min: float = (float(cell.x) - half_width) * Spec.CELL_SIZE
	var x_max: float = x_min + Spec.CELL_SIZE
	var z_min: float = (float(cell.y) - half_height) * Spec.CELL_SIZE
	var z_max: float = z_min + Spec.CELL_SIZE
	var key: String = ""
	var interval := Vector2.ZERO
	if dir.x > 0:
		key = "v|%.3f" % x_max
		interval = Vector2(z_min, z_max)
	elif dir.x < 0:
		key = "v|%.3f" % x_min
		interval = Vector2(z_min, z_max)
	elif dir.y > 0:
		key = "h|%.3f" % z_max
		interval = Vector2(x_min, x_max)
	else:
		key = "h|%.3f" % z_min
		interval = Vector2(x_min, x_max)
	if not groups.has(key):
		groups[key] = []
	var intervals: Array = groups[key]
	intervals.append(interval)
	groups[key] = intervals


static func _groups_to_walls(groups: Dictionary, height: float, thickness: float) -> Array:
	var walls: Array = []
	for key_v in groups.keys():
		var key: String = String(key_v)
		var parts: PackedStringArray = key.split("|")
		if parts.size() < 2:
			continue
		var orientation: String = parts[0]
		var fixed_coord: float = float(parts[1])
		var intervals: Array = groups[key]
		_sort_intervals(intervals)
		var merged: Array[Vector2] = []
		for interval_v in intervals:
			var interval: Vector2 = interval_v
			if merged.is_empty():
				merged.append(interval)
				continue
			var last: Vector2 = merged[merged.size() - 1]
			if interval.x <= last.y + 0.01:
				if interval.y > last.y:
					merged[merged.size() - 1] = Vector2(last.x, interval.y)
			else:
				merged.append(interval)
		for interval in merged:
			var length: float = interval.y - interval.x
			if length <= 0.01:
				continue
			var center_along: float = (interval.x + interval.y) * 0.5
			if orientation == "h":
				walls.append({
					"pos": Vector3(center_along, height * 0.5, fixed_coord),
					"size": Vector3(length, height, thickness),
				})
			else:
				walls.append({
					"pos": Vector3(fixed_coord, height * 0.5, center_along),
					"size": Vector3(thickness, height, length),
				})
	return walls


static func _sort_intervals(intervals: Array) -> void:
	for i in range(1, intervals.size()):
		var current: Vector2 = intervals[i]
		var j: int = i - 1
		while j >= 0:
			var previous: Vector2 = intervals[j]
			if previous.x <= current.x:
				break
			intervals[j + 1] = previous
			j -= 1
		intervals[j + 1] = current


static func _door_descriptor(cell_a: Vector2i, cell_b: Vector2i) -> Dictionary:
	var half_width: float = float(Spec.GRID_WIDTH) * 0.5
	var half_height: float = float(Spec.GRID_HEIGHT) * 0.5
	if cell_a.x != cell_b.x:
		var edge_x: float = (float(mini(cell_a.x, cell_b.x) + 1) - half_width) * Spec.CELL_SIZE
		var center_z: float = (float(cell_a.y) - half_height + 0.5) * Spec.CELL_SIZE
		return {"pos": Vector3(edge_x, 0.0, center_z), "axis": "z", "width": Spec.CELL_SIZE}
	var edge_z: float = (float(mini(cell_a.y, cell_b.y) + 1) - half_height) * Spec.CELL_SIZE
	var center_x: float = (float(cell_a.x) - half_width + 0.5) * Spec.CELL_SIZE
	return {"pos": Vector3(center_x, 0.0, edge_z), "axis": "x", "width": Spec.CELL_SIZE}


static func _build_floor_rects(floor_owner: Dictionary) -> Array:
	var by_owner: Dictionary = {}
	for cell_v in floor_owner.keys():
		var cell: Vector2i = cell_v
		var owner: int = int(floor_owner[cell])
		if not by_owner.has(owner):
			by_owner[owner] = []
		var owner_cells: Array = by_owner[owner]
		owner_cells.append(cell)
		by_owner[owner] = owner_cells
	var owners: Array[int] = []
	for owner_v in by_owner.keys():
		owners.append(int(owner_v))
	owners.sort()
	var rects: Array = []
	for owner in owners:
		var cells: Array = by_owner[owner]
		var cell_set: Dictionary = {}
		var typed_cells: Array[Vector2i] = []
		for cell_v in cells:
			var cell: Vector2i = cell_v
			cell_set[cell] = true
			typed_cells.append(cell)
		_sort_cells(typed_cells)
		var visited: Dictionary = {}
		for start in typed_cells:
			if visited.has(start):
				continue
			var width: int = 1
			while cell_set.has(Vector2i(start.x + width, start.y)) and not visited.has(Vector2i(start.x + width, start.y)):
				width += 1
			var depth: int = 1
			while true:
				var row_ok: bool = true
				for dx in range(width):
					var probe := Vector2i(start.x + dx, start.y + depth)
					if not cell_set.has(probe) or visited.has(probe):
						row_ok = false
						break
				if not row_ok:
					break
				depth += 1
			for dz in range(depth):
				for dx in range(width):
					visited[Vector2i(start.x + dx, start.y + dz)] = true
			var center: Vector3 = _block_center_world(start, width, depth)
			var tint: Color = Spec.CORRIDOR_FLOOR_COLOR
			if owner >= 0:
				tint = Spec.ROOM_FLOOR_TINTS[owner % Spec.ROOM_FLOOR_TINTS.size()]
			rects.append({
				"pos": center,
				"size": Vector2(float(width) * Spec.CELL_SIZE, float(depth) * Spec.CELL_SIZE),
				"color": tint,
			})
	return rects


static func _block_center_world(start: Vector2i, width: int, depth: int) -> Vector3:
	var half_width: float = float(Spec.GRID_WIDTH) * 0.5
	var half_height: float = float(Spec.GRID_HEIGHT) * 0.5
	return Vector3(
		(float(start.x) + float(width) * 0.5 - half_width) * Spec.CELL_SIZE,
		0.0,
		(float(start.y) + float(depth) * 0.5 - half_height) * Spec.CELL_SIZE
	)


# ============================== 图搜索与房间选择 ==============================

static func _center_cell(room_cells: Array) -> Vector2i:
	if room_cells.is_empty():
		return Vector2i.ZERO
	var sum_x: float = 0.0
	var sum_y: float = 0.0
	for cell_v in room_cells:
		var cell: Vector2i = cell_v
		sum_x += float(cell.x)
		sum_y += float(cell.y)
	var mean_x: float = sum_x / float(room_cells.size())
	var mean_y: float = sum_y / float(room_cells.size())
	var best_cell: Vector2i = room_cells[0] as Vector2i
	var best_distance: float = INF
	for cell_v in room_cells:
		var cell: Vector2i = cell_v
		var dx: float = float(cell.x) - mean_x
		var dy: float = float(cell.y) - mean_y
		var distance: float = dx * dx + dy * dy
		if distance < best_distance:
			best_distance = distance
			best_cell = cell
	return best_cell


static func _choose_room_cell(room_cells: Array, used: Dictionary) -> Vector2i:
	var center: Vector2i = _center_cell(room_cells)
	if not used.has(center):
		return center
	var candidates: Array[Vector2i] = []
	for cell_v in room_cells:
		var cell: Vector2i = cell_v
		if not used.has(cell):
			candidates.append(cell)
	if candidates.is_empty():
		return center
	_sort_cells(candidates)
	return candidates[0]


static func _distances_between_rooms(rooms: Array, start_room: int, floor_owner: Dictionary, door_edges: Dictionary) -> Array:
	var distances: Array = []
	for i in range(rooms.size()):
		distances.append(-1)
	var cell_distances: Dictionary = {}
	var queue: Array[Vector2i] = []
	var start_cells: Array = rooms[start_room]
	for cell_v in start_cells:
		var cell: Vector2i = cell_v
		cell_distances[cell] = 0
		queue.append(cell)
	var head: int = 0
	while head < queue.size():
		var current: Vector2i = queue[head]
		head += 1
		var current_distance: int = int(cell_distances[current])
		var owner: int = int(floor_owner[current])
		if owner >= 0 and int(distances[owner]) < 0:
			distances[owner] = current_distance
		for neighbor in _floor_neighbors(current, floor_owner, door_edges):
			if not cell_distances.has(neighbor):
				cell_distances[neighbor] = current_distance + 1
				queue.append(neighbor)
	return distances


static func _all_floor_connected(start: Vector2i, floor_owner: Dictionary, door_edges: Dictionary) -> bool:
	if not floor_owner.has(start):
		return false
	var visited: Dictionary = {start: true}
	var queue: Array[Vector2i] = [start]
	var head: int = 0
	while head < queue.size():
		var current: Vector2i = queue[head]
		head += 1
		for neighbor in _floor_neighbors(current, floor_owner, door_edges):
			if not visited.has(neighbor):
				visited[neighbor] = true
				queue.append(neighbor)
	return visited.size() == floor_owner.size()


static func _find_path(start: Vector2i, goal: Vector2i, floor_owner: Dictionary, door_edges: Dictionary) -> Array[Vector2i]:
	var empty_result: Array[Vector2i] = []
	if not floor_owner.has(start) or not floor_owner.has(goal):
		return empty_result
	if start == goal:
		var single: Array[Vector2i] = [start]
		return single
	var parent: Dictionary = {start: start}
	var queue: Array[Vector2i] = [start]
	var head: int = 0
	while head < queue.size():
		var current: Vector2i = queue[head]
		head += 1
		for neighbor in _floor_neighbors(current, floor_owner, door_edges):
			if parent.has(neighbor):
				continue
			parent[neighbor] = current
			if neighbor == goal:
				var path: Array[Vector2i] = []
				var walk: Vector2i = goal
				while walk != start:
					path.push_front(walk)
					walk = parent[walk]
				path.push_front(start)
				return path
			queue.append(neighbor)
	return empty_result


static func _simplify_waypoints(path: Array[Vector2i]) -> Array[Vector2i]:
	if path.size() <= 2:
		var copy: Array[Vector2i] = []
		for cell in path:
			copy.append(cell)
		return copy
	var simplified: Array[Vector2i] = [path[0]]
	for i in range(1, path.size() - 1):
		var direction_a: Vector2i = path[i] - path[i - 1]
		var direction_b: Vector2i = path[i + 1] - path[i]
		if direction_a != direction_b:
			simplified.append(path[i])
	simplified.append(path[path.size() - 1])
	return simplified


static func _pick_farthest_room(distances: Array, excluded: Array, rng: RandomNumberGenerator) -> int:
	var max_distance: int = 0
	for i in range(distances.size()):
		if excluded.has(i):
			continue
		var d: int = int(distances[i])
		if d > max_distance:
			max_distance = d
	if max_distance <= 0:
		return -1
	var candidates: Array[int] = []
	for i in range(distances.size()):
		if excluded.has(i):
			continue
		if int(distances[i]) == max_distance:
			candidates.append(i)
	if candidates.is_empty():
		return -1
	return candidates[rng.randi_range(0, candidates.size() - 1)]


static func _pick_key_route_cell(key_route_cells: Array[Vector2i], start_cell: Vector2i, spawn_cell: Vector2i, rng: RandomNumberGenerator) -> Vector2i:
	var candidates: Array[Vector2i] = []
	for cell in key_route_cells:
		if cell == start_cell or cell == spawn_cell:
			continue
		candidates.append(cell)
	if candidates.is_empty():
		return Vector2i(-1, -1)
	return candidates[rng.randi_range(0, candidates.size() - 1)]


# ============================== 随机事件 / 掩体 ==============================

static func _pick_events(rng: RandomNumberGenerator) -> Dictionary:
	var pool: Array = []
	for event_v in Spec.EVENTS:
		pool.append(event_v)
	var events: Array = []
	var event_names: Array = []
	var fog_multiplier: float = 1.0
	var ambient_multiplier: float = 1.0
	var lamp_energy_multiplier: float = 1.0
	var extra_stones: int = 0
	var extra_enemies: int = 0
	var event_count: int = rng.randi_range(Spec.MIN_EVENTS, Spec.MAX_EVENTS)
	for i in range(event_count):
		if pool.is_empty():
			break
		var chosen: Dictionary = _pick_weighted(pool, "weight", rng)
		var chosen_index: int = pool.find(chosen)
		if chosen_index >= 0:
			pool.remove_at(chosen_index)
		events.append({"id": String(chosen.get("id", "")), "name": String(chosen.get("name", ""))})
		event_names.append(String(chosen.get("name", "")))
		fog_multiplier *= float(chosen.get("fog_multiplier", 1.0))
		ambient_multiplier *= float(chosen.get("ambient_multiplier", 1.0))
		lamp_energy_multiplier *= float(chosen.get("lamp_energy_multiplier", 1.0))
		extra_stones += int(chosen.get("extra_stones", 0))
		extra_enemies += int(chosen.get("extra_enemies", 0))
	return {
		"events": events,
		"event_names": event_names,
		"fog_multiplier": fog_multiplier,
		"ambient_multiplier": ambient_multiplier,
		"lamp_energy_multiplier": lamp_energy_multiplier,
		"extra_stones": extra_stones,
		"extra_enemies": extra_enemies,
	}


static func _place_cover_pattern(cell: Vector2i, rng: RandomNumberGenerator, props: Array, barrels: Array) -> bool:
	var pattern: Dictionary = _pick_weighted(Spec.COVER_PATTERNS, "weight", rng)
	var pieces: Array = pattern.get("pieces", [])
	if pieces.is_empty():
		return false
	var rotation: int = rng.randi_range(0, 3)
	var center: Vector3 = _cell_center_world(cell, 0.0)
	for piece_v in pieces:
		var piece: Dictionary = piece_v
		var kind: String = String(piece.get("kind", "box"))
		var offset_v: Vector3 = piece.get("offset", Vector3.ZERO)
		var offset: Vector3 = _rotate_offset(offset_v, rotation)
		if kind == "barrel":
			var height: float = float(piece.get("height", 0.9))
			var radius: float = float(piece.get("radius", 0.32))
			var color_v: Color = piece.get("color", Color(0.5, 0.35, 0.22, 1.0))
			barrels.append({
				"pos": Vector3(center.x + offset.x, height * 0.5, center.z + offset.z),
				"radius": radius,
				"height": height,
				"color": color_v,
			})
		else:
			var size_v: Vector3 = piece.get("size", Vector3(1.0, 1.0, 1.0))
			var size: Vector3 = size_v
			if rotation % 2 == 1:
				size = Vector3(size_v.z, size_v.y, size_v.x)
			var color_box: Color = piece.get("color", Color(0.55, 0.38, 0.23, 1.0))
			props.append({
				"pos": Vector3(center.x + offset.x, size.y * 0.5, center.z + offset.z),
				"size": size,
				"color": color_box,
			})
	return true


static func _rotate_offset(offset: Vector3, rotation: int) -> Vector3:
	var result: Vector3 = offset
	for i in range(rotation % 4):
		result = Vector3(result.z, result.y, -result.x)
	return result
