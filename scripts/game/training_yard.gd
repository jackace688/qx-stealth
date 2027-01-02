extends Node3D
## 0.2 关卡场景（节点名沿用 TrainingYard）：按 config/level_config.gd 的当前关卡生成
## 地面、墙、箱子、油桶、灯柱、躲藏柜、石子、目标、撤离点、灯光/雾/泛光、玩家/相机/HUD 与巡逻敌人；
## 支持躲藏柜藏身、扔石子引敌、失败/成功界面、重新开始、下一关、返回主菜单与高低画质。
## 所有可调数值集中在 config/*.gd。

const Cfg = preload("res://config/level_config.gd")
const Stealth = preload("res://config/stealth_config.gd")
const InputSetup = preload("res://scripts/core/input_setup.gd")
const PlayerScript = preload("res://scripts/player/player.gd")
const CameraRigScript = preload("res://scripts/game/iso_camera_rig.gd")
const HudScript = preload("res://scripts/ui/hud.gd")
const EnemyScene = preload("res://scenes/enemy/enemy.tscn")
const TargetItemScript = preload("res://scripts/game/target_item.gd")
const ExtractionScript = preload("res://scripts/game/extraction_zone.gd")
const HidingCabinetScript = preload("res://scripts/game/hiding_cabinet.gd")
const StonePickupScript = preload("res://scripts/game/stone_pickup.gd")
const StoneProjectileScript = preload("res://scripts/game/stone_projectile.gd")
const QualityConfig = preload("res://config/quality_config.gd")
const MapGenerator = preload("res://scripts/game/map_generator.gd")
const MapSpec = preload("res://config/level_spec.gd")
const EquipmentCfg = preload("res://config/equipment_config.gd")
const HazardCfg = preload("res://config/hazard_config.gd")
const EquipmentPickupScript = preload("res://scripts/items/equipment_pickup.gd")
const LandmineScript = preload("res://scripts/game/landmine.gd")
const MAIN_MENU_SCENE := "res://scenes/main.tscn"
const TRAINING_YARD_SCENE := "res://scenes/game/training_yard.tscn"
const FLOOR_SHADER := "res://assets/materials/floor_grid.gdshader"
const ENV_CRATE_SCENE := preload("res://assets/models/environment/crate.glb")
const ENV_BARREL_SCENE := preload("res://assets/models/environment/barrel.glb")
const ENV_BEAM_SCENE := preload("res://assets/models/environment/beveled_beam.glb")
const TEX_FLOOR := preload("res://assets/textures/floor_tiles.png")
const TEX_WALL_PANEL := preload("res://assets/textures/wall_panel.png")
const TEX_WALL_TOP := preload("res://assets/textures/wall_top.png")
const TEX_WOOD := preload("res://assets/textures/crate_wood.png")
const TEX_METAL_DRUM := preload("res://assets/textures/metal_drum.png")

@onready var player: PlayerScript = $Player
@onready var camera_rig: CameraRigScript = $CameraRig
@onready var hud: HudScript = $HUD

var _materials := {}
var _emissive_materials := {}
var _textured_materials := {}
var _enemies: Array = []
var _cabinets: Array = []
var _stone_pickups: Array = []
var _equipment_pickups: Array = []
var _landmines: Array = []
var _lamps: Array = []
var _target_item: Node3D
var _extraction: Node3D
var _sun: DirectionalLight3D
var _environment: Environment
var _quality := QualityConfig.QUALITY_HIGH
var _game_over := false
var _victory := false
var _player_in_extraction := false
var _level: Dictionary = {}
var _target_pickup_radius := 1.05
var _target_name := "情报芯片"
var _stone_counter := 0


func _ready() -> void:
	InputSetup.ensure_actions()
	AlertManager.clear()
	_apply_seed_override()
	_level = Cfg.get_current_level()
	if not bool(_level.get("generated", false)):
		_level = _level.duplicate(true)
		var extras: Dictionary = HazardCfg.get_manual_extras(Cfg.get_current_level_index())
		_level["landmines"] = extras.get("landmines", [])
		_level["weapon_pickups"] = extras.get("weapon_pickups", [])
	var target_data: Dictionary = _level.get("target_item", {})
	_target_pickup_radius = float(target_data.get("pickup_radius", 1.05))
	_target_name = String(target_data.get("name", "情报芯片"))
	_quality = QualityConfig.load_quality()
	_build_environment()
	_build_ground()
	_build_walls()
	_build_props()
	_build_cabinets()
	_build_stones()
	_build_landmines()
	_build_equipment_pickups()
	_build_lamps()
	_build_target_and_extraction()
	_place_player()
	_spawn_enemies()
	hud.setup(player, camera_rig, _enemies)
	hud.set_level_text(Cfg.get_level_name())
	if hud.has_method("set_victory_message"):
		hud.set_victory_message("已取得%s并成功撤离" % _target_name)
	if hud.has_method("set_debug_extra_text"):
		hud.set_debug_extra_text(_build_map_debug_text())
	if not hud.restart_requested.is_connected(_on_restart_requested):
		hud.restart_requested.connect(_on_restart_requested)
	if not hud.menu_requested.is_connected(_on_menu_requested):
		hud.menu_requested.connect(_on_menu_requested)
	if not hud.interact_requested.is_connected(_on_interact_requested):
		hud.interact_requested.connect(_on_interact_requested)
	if not hud.throw_requested.is_connected(_on_throw_requested):
		hud.throw_requested.connect(_on_throw_requested)
	if not hud.next_level_requested.is_connected(_on_next_level_requested):
		hud.next_level_requested.connect(_on_next_level_requested)
	if not hud.taser_requested.is_connected(_on_taser_requested):
		hud.taser_requested.connect(_on_taser_requested)
	if not hud.pistol_requested.is_connected(_on_pistol_requested):
		hud.pistol_requested.connect(_on_pistol_requested)
	if not player.interact_requested.is_connected(_on_interact_requested):
		player.interact_requested.connect(_on_interact_requested)
	if not player.throw_requested.is_connected(_on_throw_requested):
		player.throw_requested.connect(_on_throw_requested)
	if not player.taser_used.is_connected(_on_taser_used):
		player.taser_used.connect(_on_taser_used)
	if not player.pistol_fired.is_connected(_on_pistol_fired):
		player.pistol_fired.connect(_on_pistol_fired)
	_update_objective_text()
	apply_quality(_quality, false)
	_apply_cmdline_options()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		get_tree().change_scene_to_file(MAIN_MENU_SCENE)
	elif event.is_action_pressed("quality_toggle"):
		get_viewport().set_input_as_handled()
		_toggle_quality()


func _physics_process(delta: float) -> void:
	if _game_over or _victory or _target_item == null or _extraction == null:
		return
	AlertManager.update_wanted(delta, player)
	_update_stone_pickups()
	_update_equipment_pickups()
	if not bool(_target_item.call("is_collected")):
		if _flat_distance(player.global_position, _target_item.global_position) <= _target_pickup_radius:
			_target_item.call("collect")
			_on_target_collected()
	var was_inside := _player_in_extraction
	_player_in_extraction = bool(_extraction.call("contains_point", player.global_position))
	if _player_in_extraction != was_inside:
		_update_objective_text()
	if bool(_target_item.call("is_collected")) and _player_in_extraction:
		_on_victory()


func _apply_cmdline_options() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--touch-ui":
			hud.set_touch_ui_forced(true)
		elif arg == "--debug":
			if not hud.is_debug_visible():
				hud.toggle_debug()


func _apply_seed_override() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			var parsed := int(arg.trim_prefix("--seed="))
			if parsed >= 0:
				var spec: Dictionary = MapGenerator.generate(parsed)
				if not spec.is_empty():
					Cfg.set_generated_level(spec)
					Cfg.set_current_level(Cfg.RANDOM_LEVEL_INDEX)


func _build_map_debug_text() -> String:
	if not bool(_level.get("generated", false)):
		return ""
	var event_names: Array = _level.get("event_names", [])
	var room_names: Array = _level.get("room_names", [])
	var event_parts := PackedStringArray()
	for event_name in event_names:
		event_parts.append(String(event_name))
	var room_parts := PackedStringArray()
	for room_name in room_names:
		room_parts.append(String(room_name))
	var text: String = "随机种子：%d   房间：%d   敌人：%d\n" % [
		int(_level.get("seed", 0)),
		int(_level.get("room_count", 0)),
		_enemies.size(),
	]
	text += "事件：%s\n" % ("、".join(event_parts) if not event_parts.is_empty() else "无")
	var room_line: String = "房间："
	for i in range(room_parts.size()):
		if i > 0 and i % 4 == 0:
			room_line += "\n      "
		elif i > 0:
			room_line += "、"
		room_line += room_parts[i]
	text += room_line + "\n"
	text += "关键路径：%s" % String(_level.get("key_path_summary", ""))
	return text


func _update_stone_pickups() -> void:
	if player == null or not is_instance_valid(player):
		return
	if player.has_method("is_hidden") and bool(player.call("is_hidden")):
		return
	if player.has_method("can_carry_more_stones") and not bool(player.call("can_carry_more_stones")):
		return
	for i in range(_stone_pickups.size() - 1, -1, -1):
		var pickup = _stone_pickups[i]
		if pickup == null or not is_instance_valid(pickup):
			_stone_pickups.remove_at(i)
			continue
		if _flat_distance(player.global_position, pickup.global_position) > Stealth.STONE_PICKUP_RADIUS:
			continue
		var amount_value: Variant = pickup.get("amount")
		var amount := 1 if amount_value == null else maxi(1, int(amount_value))
		var added: int = int(player.call("add_stones", amount))
		if added > 0:
			if pickup.has_method("collect"):
				pickup.call("collect")
			_stone_pickups.remove_at(i)


func _update_equipment_pickups() -> void:
	if player == null or not is_instance_valid(player):
		return
	if player.has_method("is_hidden") and bool(player.call("is_hidden")):
		return
	for i in range(_equipment_pickups.size() - 1, -1, -1):
		var pickup = _equipment_pickups[i]
		if pickup == null or not is_instance_valid(pickup):
			_equipment_pickups.remove_at(i)
			continue
		var radius := EquipmentCfg.PICKUP_RADIUS
		if pickup.get("pickup_radius") != null:
			radius = float(pickup.get("pickup_radius"))
		if _flat_distance(player.global_position, pickup.global_position) > radius:
			continue
		var kind := String(pickup.get("item_kind"))
		if kind == "pistol":
			if player.give_pistol():
				pickup.call("collect")
				_equipment_pickups.remove_at(i)
				if hud.has_method("set_message"):
					hud.call("set_message", "获得消音手枪（R 开枪，开枪会升星）", 3.2)
		elif kind == "ammo":
			var added := player.add_pistol_ammo(EquipmentCfg.PISTOL_PICKUP_AMMO)
			if added > 0:
				pickup.call("collect")
				_equipment_pickups.remove_at(i)
				if hud.has_method("set_message"):
					hud.call("set_message", "手枪弹药 +%d" % added, 2.4)


func _on_taser_requested() -> void:
	if _game_over or _victory or player == null:
		return
	player.use_taser()


func _on_pistol_requested() -> void:
	if _game_over or _victory or player == null:
		return
	player.fire_pistol()


func _on_taser_used(target: Node3D, from_position: Vector3, to_position: Vector3) -> void:
	_spawn_tracer(from_position, to_position, Color(0.35, 0.95, 1.0, 1.0))
	if hud.has_method("set_message"):
		if target != null:
			hud.call("set_message", "电击命中：敌人眩晕 4 秒", 2.4)
		else:
			hud.call("set_message", "电击器已使用", 1.6)


func _on_pistol_fired(from_position: Vector3, to_position: Vector3) -> void:
	_spawn_tracer(from_position, to_position, Color(1.0, 0.78, 0.35, 1.0))
	if hud.has_method("set_message"):
		hud.call("set_message", "消音手枪开火：通缉 +1 星", 2.6)


func _spawn_tracer(from_position: Vector3, to_position: Vector3, color: Color) -> void:
	var direction := to_position - from_position
	var length := direction.length()
	if length <= 0.05:
		return
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = "Tracer"
	var box := BoxMesh.new()
	box.size = Vector3(0.055, 0.055, length)
	mesh_instance.mesh = box
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 2.5
	mesh_instance.material_override = material
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh_instance)
	mesh_instance.global_position = (from_position + to_position) * 0.5
	var target_dir := direction.normalized()
	if absf(target_dir.dot(Vector3.UP)) < 0.98:
		mesh_instance.look_at(mesh_instance.global_position + target_dir, Vector3.UP)
	else:
		mesh_instance.rotation.x = PI * 0.5
	var timer := get_tree().create_timer(0.14)
	timer.timeout.connect(mesh_instance.queue_free)


func _on_landmine_exploded(_world_position: Vector3, player_hit: bool) -> void:
	if hud.has_method("set_message"):
		if player_hit:
			hud.call("set_message", "被地雷炸晕！通缉 +1 星", 3.0)
		else:
			hud.call("set_message", "地雷爆炸！通缉 +1 星", 2.6)


## 交互键：未躲藏时靠近躲藏柜进入；躲藏中则离开柜子。
func _on_interact_requested() -> void:
	if _game_over or _victory:
		return
	if player.has_method("is_hidden") and bool(player.call("is_hidden")):
		var cabinet: Node = player.call("get_hiding_cabinet")
		if cabinet != null and is_instance_valid(cabinet):
			var exit_position: Vector3 = cabinet.call("get_exit_position")
			cabinet.call("set_occupied", false)
			player.call("exit_hiding", exit_position)
		return
	var best: Node = null
	var best_distance := Stealth.CABINET_INTERACT_DISTANCE
	for cabinet in _cabinets:
		if cabinet == null or not is_instance_valid(cabinet):
			continue
		if bool(cabinet.call("is_occupied")):
			continue
		var distance := _flat_distance(player.global_position, cabinet.global_position)
		if distance <= best_distance:
			best_distance = distance
			best = cabinet
	if best != null:
		best.call("set_occupied", true)
		player.call("enter_hiding", best)


func _on_throw_requested() -> void:
	if _game_over or _victory:
		return
	if not bool(player.call("consume_stone")):
		return
	var stone := StoneProjectileScript.new()
	_stone_counter += 1
	stone.name = "Stone_%d" % _stone_counter
	add_child(stone)
	stone.call("launch", player.call("get_throw_origin"), player.call("get_throw_target"))


func _on_enemy_captured() -> void:
	if _game_over or _victory:
		return
	_game_over = true
	player.input_enabled = false
	player.velocity = Vector3.ZERO
	player.clear_joystick_input()
	for enemy in _enemies:
		if enemy != null and is_instance_valid(enemy):
			enemy.set_physics_process(false)
	hud.show_failure()


func _on_target_collected() -> void:
	if _extraction != null:
		_extraction.call("set_active", true)
	_update_objective_text()


func _on_victory() -> void:
	if _game_over or _victory:
		return
	_victory = true
	player.input_enabled = false
	player.velocity = Vector3.ZERO
	player.clear_joystick_input()
	for enemy in _enemies:
		if enemy != null and is_instance_valid(enemy):
			enemy.set_physics_process(false)
	var generated := bool(_level.get("generated", false))
	var has_next := generated or Cfg.get_current_level_index() < Cfg.get_level_count() - 1
	if hud.has_method("set_next_level_available"):
		hud.call("set_next_level_available", has_next)
	if hud.has_method("get_next_level_button"):
		var next_button = hud.call("get_next_level_button")
		if next_button != null:
			next_button.text = "换一张地图" if generated else "下一关"
	hud.show_victory()


func _update_objective_text() -> void:
	if hud == null or _target_item == null:
		return
	if bool(_target_item.call("is_collected")):
		hud.set_objective_text("前往撤离点")
	elif _player_in_extraction:
		hud.set_objective_text("先取得%s，再前往撤离点" % _target_name)
	else:
		hud.set_objective_text("取得%s" % _target_name)


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _on_restart_requested() -> void:
	_game_over = false
	_victory = false
	get_tree().change_scene_to_file(TRAINING_YARD_SCENE)


func _on_menu_requested() -> void:
	_game_over = false
	_victory = false
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)


func _on_next_level_requested() -> void:
	if bool(_level.get("generated", false)):
		var spec: Dictionary = MapGenerator.generate(-1)
		if spec.is_empty():
			return
		Cfg.set_generated_level(spec)
		Cfg.set_current_level(Cfg.RANDOM_LEVEL_INDEX)
		_game_over = false
		_victory = false
		get_tree().change_scene_to_file(TRAINING_YARD_SCENE)
		return
	if Cfg.get_current_level_index() >= Cfg.get_level_count() - 1:
		return
	Cfg.set_current_level(Cfg.get_current_level_index() + 1)
	_game_over = false
	_victory = false
	get_tree().change_scene_to_file(TRAINING_YARD_SCENE)


func is_game_over() -> bool:
	return _game_over


func is_victory() -> bool:
	return _victory


func get_target_item() -> Node3D:
	return _target_item


func get_extraction_zone() -> Node3D:
	return _extraction


func get_quality() -> String:
	return _quality


func get_sun_light() -> DirectionalLight3D:
	return _sun


func get_environment() -> Environment:
	return _environment


func get_lamps() -> Array:
	return _lamps


func get_cabinets() -> Array:
	return _cabinets


func get_stone_pickups() -> Array:
	return _stone_pickups


func get_landmines() -> Array:
	return _landmines


func get_equipment_pickups() -> Array:
	return _equipment_pickups


func get_level_data() -> Dictionary:
	return _level


func get_level_name() -> String:
	return Cfg.get_level_name()


func is_generated_map() -> bool:
	return bool(_level.get("generated", false))


func get_map_seed() -> int:
	return int(_level.get("seed", 0))


func get_map_debug_text() -> String:
	return _build_map_debug_text()


func apply_quality(quality: String, save: bool = false) -> void:
	_quality = QualityConfig.normalize_quality(quality)
	var high := _quality == QualityConfig.QUALITY_HIGH
	if _sun != null:
		_sun.shadow_enabled = high
	if _environment != null:
		_environment.glow_enabled = high and Cfg.GLOW_ENABLED
	if hud != null:
		hud.set_quality_text(QualityConfig.get_quality_label(_quality))
	if save:
		QualityConfig.save_quality(_quality)


func _toggle_quality() -> void:
	apply_quality(QualityConfig.toggle_quality(_quality), true)


func _build_environment() -> void:
	var ambient_multiplier: float = float(_level.get("ambient_multiplier", 1.0))
	var fog_multiplier: float = float(_level.get("fog_multiplier", 1.0))
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Cfg.BACKGROUND_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Cfg.AMBIENT_COLOR
	env.ambient_light_energy = Cfg.AMBIENT_ENERGY * ambient_multiplier
	env.fog_enabled = Cfg.FOG_ENABLED
	env.fog_light_color = Cfg.FOG_LIGHT_COLOR
	env.fog_light_energy = Cfg.FOG_LIGHT_ENERGY * fog_multiplier
	env.fog_density = Cfg.FOG_DENSITY * fog_multiplier
	env.glow_enabled = Cfg.GLOW_ENABLED
	env.glow_intensity = Cfg.GLOW_INTENSITY
	env.glow_strength = Cfg.GLOW_STRENGTH
	env.glow_bloom = Cfg.GLOW_BLOOM
	env.glow_hdr_threshold = Cfg.GLOW_HDR_THRESHOLD
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	_environment = env
	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = Cfg.SUN_COLOR
	sun.light_energy = Cfg.SUN_ENERGY
	sun.rotation_degrees = Cfg.SUN_ROTATION_DEGREES
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = Cfg.SUN_SHADOW_MAX_DISTANCE
	sun.directional_shadow_split_1 = Cfg.SUN_SHADOW_SPLIT_1
	sun.shadow_bias = Cfg.SUN_SHADOW_BIAS
	sun.shadow_normal_bias = Cfg.SUN_SHADOW_NORMAL_BIAS
	_sun = sun
	add_child(sun)


func _build_ground() -> void:
	var ground := StaticBody3D.new()
	ground.name = "Ground"
	ground.collision_layer = 1
	ground.collision_mask = 1
	add_child(ground)

	var floor_rects: Array = _level.get("floor_rects", [])
	var map_size: Vector2 = Cfg.FLOOR_SIZE
	if _level.has("map_size"):
		var map_size_value: Vector2 = _level["map_size"]
		map_size = map_size_value
	if floor_rects.is_empty():
		var floor_mesh := MeshInstance3D.new()
		floor_mesh.name = "FloorMesh"
		var plane := PlaneMesh.new()
		plane.size = map_size
		floor_mesh.mesh = plane
		var shader_material := ShaderMaterial.new()
		shader_material.shader = load(FLOOR_SHADER) as Shader
		shader_material.set_shader_parameter("base_color", Cfg.FLOOR_BASE_COLOR)
		shader_material.set_shader_parameter("grid_color", Cfg.FLOOR_GRID_COLOR)
		shader_material.set_shader_parameter("cell_size", Cfg.FLOOR_GRID_CELL)
		shader_material.set_shader_parameter("floor_texture", TEX_FLOOR)
		floor_mesh.material_override = shader_material
		floor_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ground.add_child(floor_mesh)
	else:
		var floor_root := Node3D.new()
		floor_root.name = "FloorRects"
		ground.add_child(floor_root)
		for i in range(floor_rects.size()):
			var rect: Dictionary = floor_rects[i]
			var rect_size: Vector2 = rect["size"]
			var rect_pos_value: Vector3 = rect["pos"]
			var rect_color: Color = rect.get("color", Cfg.FLOOR_BASE_COLOR)
			var rect_mesh := MeshInstance3D.new()
			rect_mesh.name = "FloorRect_%d" % i
			var rect_plane := PlaneMesh.new()
			rect_plane.size = rect_size
			rect_mesh.mesh = rect_plane
			var rect_material := ShaderMaterial.new()
			rect_material.shader = load(FLOOR_SHADER) as Shader
			rect_material.set_shader_parameter("base_color", rect_color)
			rect_material.set_shader_parameter("grid_color", Cfg.FLOOR_GRID_COLOR)
			rect_material.set_shader_parameter("cell_size", Cfg.FLOOR_GRID_CELL)
			rect_material.set_shader_parameter("floor_texture", TEX_FLOOR)
			rect_mesh.material_override = rect_material
			rect_mesh.position = Vector3(rect_pos_value.x, 0.0, rect_pos_value.z)
			rect_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			floor_root.add_child(rect_mesh)

	var floor_collision := CollisionShape3D.new()
	floor_collision.name = "FloorCollision"
	var box := BoxShape3D.new()
	box.size = Vector3(map_size.x, 0.5, map_size.y)
	floor_collision.shape = box
	floor_collision.position = Vector3(0.0, -0.25, 0.0)
	ground.add_child(floor_collision)

	var outside_mesh := MeshInstance3D.new()
	outside_mesh.name = "OutsideGround"
	var outside_plane := PlaneMesh.new()
	outside_plane.size = Vector2(maxf(64.0, map_size.x + 40.0), maxf(64.0, map_size.y + 40.0))
	outside_mesh.mesh = outside_plane
	outside_mesh.material_override = _get_material(Cfg.OUTSIDE_COLOR, 1.0)
	outside_mesh.position = Vector3(0.0, -0.03, 0.0)
	outside_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(outside_mesh)


func _build_walls() -> void:
	var walls := Node3D.new()
	walls.name = "Walls"
	add_child(walls)
	var outer_walls: Array = _level.get("outer_walls", Cfg.OUTER_WALLS)
	var inner_walls: Array = _level.get("inner_walls", [])
	var doorways: Array = _level.get("doorways", [])
	var generated: bool = bool(_level.get("generated", false))
	var generated_wall_rects: Array = []
	if generated:
		# 随机地图：内外墙同高同厚同色，合并为一组连续网格，接墙处不会错台或重叠。
		var combined_walls: Array = []
		combined_walls.append_array(outer_walls)
		combined_walls.append_array(inner_walls)
		_build_merged_walls(walls, "GeneratedWalls", combined_walls, Cfg.INNER_WALL_COLOR, true, doorways)
		if not doorways.is_empty():
			# 门洞净开口必须按“扩张后的墙矩形”计算：垂直墙本身会伸进门洞边缘线
			# （约为半个墙厚），门框若按完整 3 米宽生成，其顶面与墙顶面共面重叠会闪烁。
			generated_wall_rects = _expand_wall_rects_for_corners(_wall_list_to_rects(combined_walls), doorways)
	else:
		_build_merged_walls(walls, "OuterWalls", outer_walls, Cfg.OUTER_WALL_COLOR, true, doorways)
		_build_merged_walls(walls, "InnerWalls", inner_walls, Cfg.INNER_WALL_COLOR, false, doorways)
	if not doorways.is_empty():
		var doorway_root := Node3D.new()
		doorway_root.name = "Doorways"
		add_child(doorway_root)
		for i in range(doorways.size()):
			var doorway: Dictionary = doorways[i]
			if generated:
				var segments: Array = _get_doorway_clear_segments(doorway, generated_wall_rects)
				for segment_index in range(segments.size()):
					var segment: Vector2 = segments[segment_index]
					_add_doorway(doorway_root, "Doorway_%d_%d" % [i, segment_index], doorway, segment.x, segment.y)
			else:
				var door_pos: Vector3 = doorway.get("pos", Vector3.ZERO)
				var door_axis: String = String(doorway.get("axis", "x"))
				var door_width: float = float(doorway.get("width", MapSpec.CELL_SIZE))
				var center_along: float = door_pos.x if door_axis == "x" else door_pos.z
				_add_doorway(doorway_root, "Doorway_%d" % i, doorway, center_along - door_width * 0.5, center_along + door_width * 0.5)


func _wall_list_to_rects(wall_list: Array) -> Array:
	var rects: Array = []
	for wall_v in wall_list:
		var wall: Dictionary = wall_v
		var center: Vector3 = wall["pos"]
		var wall_size: Vector3 = wall["size"]
		rects.append({
			"x0": center.x - wall_size.x * 0.5,
			"x1": center.x + wall_size.x * 0.5,
			"z0": center.z - wall_size.z * 0.5,
			"z1": center.z + wall_size.z * 0.5,
		})
	return rects


## 计算门洞沿自身轴线方向的净开口（世界坐标区间数组）。
## 门洞所在的墙线带上可能压着垂直延伸过来的墙段（伸进开口约半个墙厚），
## 门框必须避开这些墙段，否则门楣/门柱顶面与墙顶面共面重叠会产生闪烁。
func _get_doorway_clear_segments(doorway: Dictionary, expanded_rects: Array) -> Array:
	var segments: Array = []
	var pos: Vector3 = doorway.get("pos", Vector3.ZERO)
	var axis: String = String(doorway.get("axis", "x"))
	var width: float = float(doorway.get("width", MapSpec.CELL_SIZE))
	var half_width: float = width * 0.5
	var half_thickness: float = MapSpec.WALL_INTERIOR_THICKNESS * 0.5
	var along_center: float = pos.x if axis == "x" else pos.z
	var start: float = along_center - half_width
	var end: float = along_center + half_width
	var blockers: Array[Vector2] = []
	for rect_v in expanded_rects:
		var rect: Dictionary = rect_v
		var rx0: float = float(rect["x0"])
		var rx1: float = float(rect["x1"])
		var rz0: float = float(rect["z0"])
		var rz1: float = float(rect["z1"])
		var block_start: float
		var block_end: float
		if axis == "x":
			if rz1 <= pos.z - half_thickness + 0.001 or rz0 >= pos.z + half_thickness - 0.001:
				continue
			block_start = maxf(start, rx0)
			block_end = minf(end, rx1)
		else:
			if rx1 <= pos.x - half_thickness + 0.001 or rx0 >= pos.x + half_thickness - 0.001:
				continue
			block_start = maxf(start, rz0)
			block_end = minf(end, rz1)
		if block_end - block_start > 0.001:
			blockers.append(Vector2(block_start, block_end))
	blockers.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var cursor: float = start
	for blocker in blockers:
		if blocker.x > cursor + 0.05:
			segments.append(Vector2(cursor, minf(blocker.x, end)))
		cursor = maxf(cursor, blocker.y)
		if cursor >= end:
			break
	if cursor < end - 0.05:
		segments.append(Vector2(cursor, end))
	return segments


func _build_merged_walls(parent: Node3D, group_name: String, wall_list: Array, color: Color, outer: bool, doorways: Array = []) -> void:
	if wall_list.is_empty():
		return
	var by_height: Dictionary = {}
	for wall_v in wall_list:
		var wall: Dictionary = wall_v
		var wall_size: Vector3 = wall["size"]
		var height_key: int = int(round(float(wall_size.y) * 1000.0))
		if not by_height.has(height_key):
			by_height[height_key] = []
		var group: Array = by_height[height_key]
		group.append(wall)
		by_height[height_key] = group
	var group_index: int = 0
	for height_key in by_height.keys():
		var wall_group: Array = by_height[height_key]
		var height: float = float(height_key) / 1000.0
		var body := StaticBody3D.new()
		body.name = "%s_%d" % [group_name, group_index]
		body.collision_layer = 1
		body.collision_mask = 1
		parent.add_child(body)
		var rects: Array = []
		for i in range(wall_group.size()):
			var wall: Dictionary = wall_group[i]
			var center: Vector3 = wall["pos"]
			var wall_size: Vector3 = wall["size"]
			rects.append({
				"x0": center.x - wall_size.x * 0.5,
				"x1": center.x + wall_size.x * 0.5,
				"z0": center.z - wall_size.z * 0.5,
				"z1": center.z + wall_size.z * 0.5,
			})
			var collision := CollisionShape3D.new()
			collision.name = "Collision_%d" % i
			collision.position = center
			var shape := BoxShape3D.new()
			shape.size = wall_size
			collision.shape = shape
			body.add_child(collision)
		var merged_mesh := _build_merged_wall_mesh(rects, height, color, outer, doorways)
		if merged_mesh != null:
			var mesh_instance := MeshInstance3D.new()
			mesh_instance.name = "Mesh"
			mesh_instance.mesh = merged_mesh
			body.add_child(mesh_instance)
		group_index += 1


func _build_merged_wall_mesh(rects: Array, height: float, color: Color, outer: bool, doorways: Array = []) -> ArrayMesh:
	if rects.is_empty():
		return null
	rects = _expand_wall_rects_for_corners(rects, doorways)
	var x_values: Array[float] = []
	var z_values: Array[float] = []
	for rect_v in rects:
		var rect: Dictionary = rect_v
		x_values.append(float(rect["x0"]))
		x_values.append(float(rect["x1"]))
		z_values.append(float(rect["z0"]))
		z_values.append(float(rect["z1"]))
	x_values.sort()
	z_values.sort()
	var xs: Array[float] = _dedupe_sorted_floats(x_values)
	var zs: Array[float] = _dedupe_sorted_floats(z_values)
	var occupied: Dictionary = {}
	for ix in range(xs.size() - 1):
		var cx: float = (xs[ix] + xs[ix + 1]) * 0.5
		for iz in range(zs.size() - 1):
			var cz: float = (zs[iz] + zs[iz + 1]) * 0.5
			for rect_v in rects:
				var rect: Dictionary = rect_v
				if cx > float(rect["x0"]) - 0.0001 and cx < float(rect["x1"]) + 0.0001 and cz > float(rect["z0"]) - 0.0001 and cz < float(rect["z1"]) + 0.0001:
					occupied[Vector2i(ix, iz)] = true
					break
	var side_verts: Array[Vector3] = []
	var side_normals: Array[Vector3] = []
	var top_verts: Array[Vector3] = []
	var top_normals: Array[Vector3] = []
	for cell_v in occupied.keys():
		var cell: Vector2i = cell_v
		var x0: float = xs[cell.x]
		var x1: float = xs[cell.x + 1]
		var z0: float = zs[cell.y]
		var z1: float = zs[cell.y + 1]
		_append_mesh_quad(top_verts, top_normals, Vector3(x0, height, z0), Vector3(x1, height, z0), Vector3(x1, height, z1), Vector3(x0, height, z1), Vector3.UP)
		if not occupied.has(Vector2i(cell.x - 1, cell.y)):
			_append_mesh_quad(side_verts, side_normals, Vector3(x0, height, z0), Vector3(x0, height, z1), Vector3(x0, 0.0, z1), Vector3(x0, 0.0, z0), Vector3.LEFT)
		if not occupied.has(Vector2i(cell.x + 1, cell.y)):
			_append_mesh_quad(side_verts, side_normals, Vector3(x1, height, z1), Vector3(x1, height, z0), Vector3(x1, 0.0, z0), Vector3(x1, 0.0, z1), Vector3.RIGHT)
		if not occupied.has(Vector2i(cell.x, cell.y - 1)):
			_append_mesh_quad(side_verts, side_normals, Vector3(x1, height, z0), Vector3(x0, height, z0), Vector3(x0, 0.0, z0), Vector3(x1, 0.0, z0), Vector3.FORWARD)
		if not occupied.has(Vector2i(cell.x, cell.y + 1)):
			_append_mesh_quad(side_verts, side_normals, Vector3(x0, height, z1), Vector3(x1, height, z1), Vector3(x1, 0.0, z1), Vector3(x0, 0.0, z1), Vector3.BACK)
	var mesh := ArrayMesh.new()
	if not side_verts.is_empty():
		var side_arrays: Array = []
		side_arrays.resize(Mesh.ARRAY_MAX)
		side_arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array(side_verts)
		side_arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array(side_normals)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, side_arrays)
		mesh.surface_set_material(
			mesh.get_surface_count() - 1,
			_get_textured_material("wall_side", color.lightened(0.08), 0.86, TEX_WALL_PANEL, 0.0, 0.52, true)
		)
	if not top_verts.is_empty():
		var top_arrays: Array = []
		top_arrays.resize(Mesh.ARRAY_MAX)
		top_arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array(top_verts)
		top_arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array(top_normals)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, top_arrays)
		mesh.surface_set_material(
			mesh.get_surface_count() - 1,
			_get_textured_material(
				"wall_top",
				color.lightened(0.24 if outer else 0.16),
				0.80,
				TEX_WALL_TOP,
				0.0,
				0.48,
				true
			)
		)
	return mesh


func _expand_wall_rects_for_corners(rects: Array, doorways: Array = []) -> Array:
	var expanded_rects: Array = []
	for i in range(rects.size()):
		var rect: Dictionary = rects[i]
		var x0: float = float(rect["x0"])
		var x1: float = float(rect["x1"])
		var z0: float = float(rect["z0"])
		var z1: float = float(rect["z1"])
		var width: float = x1 - x0
		var depth: float = z1 - z0
		var thickness: float = minf(width, depth)
		var expanded: Dictionary = rect.duplicate()
		var extension: float = thickness * 0.5
		if width >= depth:
			var center_z: float = (z0 + z1) * 0.5
			if _has_perpendicular_wall_end(rects, i, x1, center_z, true):
				if not _rect_overlaps_doorway(x1, x1 + extension, z0, z1, doorways):
					expanded["x1"] = x1 + extension
			if _has_perpendicular_wall_end(rects, i, x0, center_z, true):
				if not _rect_overlaps_doorway(x0 - extension, x0, z0, z1, doorways):
					expanded["x0"] = x0 - extension
		else:
			var center_x: float = (x0 + x1) * 0.5
			if _has_perpendicular_wall_end(rects, i, center_x, z1, false):
				if not _rect_overlaps_doorway(x0, x1, z1, z1 + extension, doorways):
					expanded["z1"] = z1 + extension
			if _has_perpendicular_wall_end(rects, i, center_x, z0, false):
				if not _rect_overlaps_doorway(x0, x1, z0 - extension, z0, doorways):
					expanded["z0"] = z0 - extension
		expanded_rects.append(expanded)
	return expanded_rects


func _rect_overlaps_doorway(x0: float, x1: float, z0: float, z1: float, doorways: Array) -> bool:
	for doorway_v in doorways:
		if not doorway_v is Dictionary:
			continue
		var doorway: Dictionary = doorway_v
		var pos: Vector3 = doorway.get("pos", Vector3.ZERO)
		var axis: String = String(doorway.get("axis", "x"))
		var width: float = float(doorway.get("width", MapSpec.CELL_SIZE))
		var half_thickness: float = MapSpec.WALL_INTERIOR_THICKNESS * 0.5
		var ox0: float
		var ox1: float
		var oz0: float
		var oz1: float
		if axis == "x":
			ox0 = pos.x - width * 0.5
			ox1 = pos.x + width * 0.5
			oz0 = pos.z - half_thickness
			oz1 = pos.z + half_thickness
		else:
			ox0 = pos.x - half_thickness
			ox1 = pos.x + half_thickness
			oz0 = pos.z - width * 0.5
			oz1 = pos.z + width * 0.5
		var overlap_x: float = minf(x1, ox1) - maxf(x0, ox0)
		var overlap_z: float = minf(z1, oz1) - maxf(z0, oz0)
		if overlap_x > 0.01 and overlap_z > 0.01:
			return true
	return false


func _has_perpendicular_wall_end(rects: Array, skip_index: int, point_x: float, point_z: float, want_vertical: bool) -> bool:
	for j in range(rects.size()):
		if j == skip_index:
			continue
		var other: Dictionary = rects[j]
		var x0: float = float(other["x0"])
		var x1: float = float(other["x1"])
		var z0: float = float(other["z0"])
		var z1: float = float(other["z1"])
		var width: float = x1 - x0
		var depth: float = z1 - z0
		if want_vertical:
			if depth <= width:
				continue
			var center_x: float = (x0 + x1) * 0.5
			if absf(center_x - point_x) > 0.01:
				continue
			if absf(z0 - point_z) <= 0.01 or absf(z1 - point_z) <= 0.01:
				return true
		else:
			if width <= depth:
				continue
			var center_z: float = (z0 + z1) * 0.5
			if absf(center_z - point_z) > 0.01:
				continue
			if absf(x0 - point_x) <= 0.01 or absf(x1 - point_x) <= 0.01:
				return true
	return false


func _dedupe_sorted_floats(values: Array[float]) -> Array[float]:
	var result: Array[float] = []
	for value in values:
		if result.is_empty() or absf(value - result[result.size() - 1]) > 0.001:
			result.append(value)
	return result


func _append_mesh_quad(vertices: Array[Vector3], normals: Array[Vector3], p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, normal: Vector3) -> void:
	vertices.append(p0)
	vertices.append(p1)
	vertices.append(p2)
	vertices.append(p0)
	vertices.append(p2)
	vertices.append(p3)
	for i in range(6):
		normals.append(normal)


func _add_doorway(parent: Node3D, doorway_name: String, data: Dictionary, span_start: float, span_end: float) -> void:
	var pos: Vector3 = data.get("pos", Vector3.ZERO)
	var axis: String = String(data.get("axis", "x"))
	var thickness: float = MapSpec.WALL_INTERIOR_THICKNESS
	var height: float = MapSpec.WALL_INTERIOR_HEIGHT
	var world_center: float = pos.x if axis == "x" else pos.z
	var local_start: float = span_start - world_center
	var local_end: float = span_end - world_center
	var length: float = local_end - local_start
	if length < 0.35:
		return
	var doorway := Node3D.new()
	doorway.name = doorway_name
	doorway.position = Vector3(pos.x, 0.0, pos.z)
	parent.add_child(doorway)
	var center_along: float = (local_start + local_end) * 0.5
	var frame_material := _get_textured_material(
		"door_frame",
		MapSpec.DOOR_FRAME_COLOR.lightened(0.06),
		0.74,
		TEX_WALL_TOP,
		0.18,
		0.9,
		true
	)
	var post_height: float = minf(2.0, height)
	var post_size := Vector3(0.24, post_height, thickness) if axis == "x" else Vector3(thickness, post_height, 0.24)
	for side in [-1.0, 1.0]:
		var post_along: float = center_along + side * (length * 0.5 - 0.12)
		var post_position: Vector3
		if axis == "x":
			post_position = Vector3(post_along, post_height * 0.5, 0.0)
		else:
			post_position = Vector3(0.0, post_height * 0.5, post_along)
		_spawn_model(
			doorway,
			ENV_BEAM_SCENE,
			"Post_%s" % ("L" if side < 0.0 else "R"),
			post_position,
			post_size,
			frame_material,
			false
		)
	var lintel_height: float = maxf(height - post_height, 0.05)
	var lintel_size: Vector3
	var lintel_position: Vector3
	if axis == "x":
		lintel_size = Vector3(length, lintel_height, thickness)
		lintel_position = Vector3(center_along, post_height + lintel_height * 0.5, 0.0)
	else:
		lintel_size = Vector3(thickness, lintel_height, length)
		lintel_position = Vector3(0.0, post_height + lintel_height * 0.5, center_along)
	_spawn_model(doorway, ENV_BEAM_SCENE, "Lintel", lintel_position, lintel_size, frame_material, false)


func _add_box_wall(parent: Node3D, wall_name: String, center: Vector3, size: Vector3, color: Color, outer: bool) -> void:
	var body := StaticBody3D.new()
	body.name = wall_name
	body.position = center
	body.collision_layer = 1
	body.collision_mask = 1
	parent.add_child(body)

	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = "Mesh"
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	mesh_instance.material_override = _get_material(color, 0.92)
	body.add_child(mesh_instance)

	var trim := MeshInstance3D.new()
	trim.name = "Trim"
	var trim_mesh := BoxMesh.new()
	trim_mesh.size = Vector3(size.x + 0.04, 0.12, size.z + 0.04)
	trim.mesh = trim_mesh
	trim.material_override = _get_material(color.lightened(0.16 if outer else 0.10), 0.85)
	trim.position = Vector3(0.0, size.y * 0.5 + 0.05, 0.0)
	trim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(trim)

	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)


func _build_props() -> void:
	var props := Node3D.new()
	props.name = "Props"
	add_child(props)
	var prop_list: Array = _level.get("props", [])
	for i in prop_list.size():
		var data: Dictionary = prop_list[i]
		_add_box_prop(props, "Crate_%d" % i, data["pos"], data["size"], data["color"])
	var barrel_list: Array = _level.get("barrels", [])
	for i in barrel_list.size():
		var data: Dictionary = barrel_list[i]
		_add_barrel(props, "Barrel_%d" % i, data["pos"], data["radius"], data["height"], data["color"])


func _build_cabinets() -> void:
	var root := Node3D.new()
	root.name = "Cabinets"
	add_child(root)
	var cabinet_list: Array = _level.get("cabinets", [])
	for i in cabinet_list.size():
		var data: Dictionary = cabinet_list[i]
		var cabinet := HidingCabinetScript.new()
		cabinet.name = "Cabinet_%d" % i
		var position_data: Vector3 = data.get("position", Vector3.ZERO)
		cabinet.position = Vector3(position_data.x, 0.0, position_data.z)
		cabinet.call("configure", data)
		root.add_child(cabinet)
		_cabinets.append(cabinet)


func _build_stones() -> void:
	var root := Node3D.new()
	root.name = "StonePickups"
	add_child(root)
	var stone_list: Array = _level.get("stones", [])
	for i in stone_list.size():
		var data: Dictionary = stone_list[i]
		var pickup := StonePickupScript.new()
		pickup.name = "StonePickup_%d" % i
		var position_data: Vector3 = data.get("position", Vector3.ZERO)
		pickup.position = Vector3(position_data.x, 0.0, position_data.z)
		pickup.call("configure", data)
		root.add_child(pickup)
		_stone_pickups.append(pickup)


func _build_landmines() -> void:
	var root := Node3D.new()
	root.name = "Landmines"
	add_child(root)
	var mine_list: Array = _level.get("landmines", [])
	for i in mine_list.size():
		var data: Dictionary = mine_list[i]
		var mine = LandmineScript.new()
		mine.name = "Landmine_%d" % i
		var position_data: Vector3 = data.get("position", Vector3.ZERO)
		mine.position = Vector3(position_data.x, 0.0, position_data.z)
		mine.call("configure", data)
		mine.connect("exploded", _on_landmine_exploded)
		root.add_child(mine)
		_landmines.append(mine)


func _build_equipment_pickups() -> void:
	var root := Node3D.new()
	root.name = "EquipmentPickups"
	add_child(root)
	var pickup_list: Array = _level.get("weapon_pickups", [])
	for i in pickup_list.size():
		var data: Dictionary = pickup_list[i]
		var pickup = EquipmentPickupScript.new()
		pickup.name = "EquipmentPickup_%d" % i
		var position_data: Vector3 = data.get("position", Vector3.ZERO)
		pickup.position = Vector3(position_data.x, 0.0, position_data.z)
		if pickup.has_method("configure"):
			pickup.call("configure", data)
		root.add_child(pickup)
		_equipment_pickups.append(pickup)


func _build_lamps() -> void:
	var lamps_root := Node3D.new()
	lamps_root.name = "Lamps"
	add_child(lamps_root)
	var lamp_list: Array = _level.get("lamps", [])
	for i in lamp_list.size():
		_add_lamp(lamps_root, "Lamp_%d" % i, lamp_list[i])


func _add_lamp(parent: Node3D, lamp_name: String, data: Dictionary) -> void:
	var post: Vector3 = data["post"]
	var color: Color = data["color"]
	var lamp := Node3D.new()
	lamp.name = lamp_name
	lamp.position = Vector3(post.x, 0.0, post.z)
	parent.add_child(lamp)

	var base := MeshInstance3D.new()
	base.name = "Base"
	var base_mesh := CylinderMesh.new()
	base_mesh.top_radius = 0.16
	base_mesh.bottom_radius = 0.22
	base_mesh.height = 0.14
	base_mesh.radial_segments = 8
	base.mesh = base_mesh
	base.material_override = _get_material(Color(0.10, 0.11, 0.14, 1.0), 0.75)
	base.position = Vector3(0.0, 0.07, 0.0)
	lamp.add_child(base)

	var pole := MeshInstance3D.new()
	pole.name = "Pole"
	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.055
	pole_mesh.bottom_radius = 0.075
	pole_mesh.height = 2.0
	pole_mesh.radial_segments = 8
	pole.mesh = pole_mesh
	pole.material_override = _get_material(Color(0.12, 0.14, 0.18, 1.0), 0.6)
	pole.position = Vector3(0.0, 1.0, 0.0)
	lamp.add_child(pole)

	var head := MeshInstance3D.new()
	head.name = "Head"
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.18
	head_mesh.height = 0.28
	head_mesh.radial_segments = 8
	head_mesh.rings = 4
	head.mesh = head_mesh
	head.material_override = _get_emissive_material(color, 2.4)
	head.position = Vector3(0.0, 2.1, 0.0)
	head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lamp.add_child(head)

	var light := OmniLight3D.new()
	light.name = "Light"
	light.light_color = color
	light.light_energy = float(data.get("energy", 1.2))
	light.omni_range = float(data.get("range", 6.0))
	light.omni_attenuation = 1.1
	light.shadow_enabled = false
	light.position = Vector3(0.0, 2.25, 0.0)
	lamp.add_child(light)
	_lamps.append(light)


func _build_target_and_extraction() -> void:
	var target_data: Dictionary = _level.get("target_item", {})
	_target_item = TargetItemScript.new()
	_target_item.name = "TargetItem"
	_target_item.position = target_data.get("position", Vector3.ZERO)
	_target_item.call("configure", target_data)
	add_child(_target_item)

	var extraction_data: Dictionary = _level.get("extraction", {})
	_extraction = ExtractionScript.new()
	_extraction.name = "ExtractionZone"
	_extraction.position = extraction_data.get("position", Vector3.ZERO)
	_extraction.call("configure", extraction_data)
	add_child(_extraction)


func _add_box_prop(parent: Node3D, prop_name: String, center: Vector3, size: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.name = prop_name
	body.position = center
	body.collision_layer = 1
	body.collision_mask = 1
	parent.add_child(body)
	var is_wooden := color.r > color.b * 1.12
	if is_wooden:
		var crate_material := _get_textured_material(
			"crate_wood",
			color.lightened(0.18),
			0.82,
			TEX_WOOD,
			0.0,
			0.9,
			false
		)
		_spawn_model(
			body,
			ENV_CRATE_SCENE,
			"Model",
			Vector3(0.0, -size.y * 0.5, 0.0),
			size,
			crate_material,
			true
		)
	else:
		var barrier_material := _get_textured_material(
			"barrier_metal",
			color.lightened(0.12),
			0.80,
			TEX_WALL_PANEL,
			0.12,
			0.75,
			false
		)
		_spawn_model(body, ENV_BEAM_SCENE, "Model", Vector3.ZERO, size, barrier_material, true)
	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)


func _add_barrel(parent: Node3D, prop_name: String, center: Vector3, radius: float, height: float, color: Color) -> void:
	var body := StaticBody3D.new()
	body.name = prop_name
	body.position = center
	body.collision_layer = 1
	body.collision_mask = 1
	parent.add_child(body)

	var barrel_material := _get_textured_material(
		"barrel_metal",
		color.lightened(0.08),
		0.55,
		TEX_METAL_DRUM,
		0.18,
		1.0,
		false
	)
	_spawn_model(
		body,
		ENV_BARREL_SCENE,
		"Model",
		Vector3(0.0, -height * 0.5, 0.0),
		Vector3(radius * 2.0, height, radius * 2.0),
		barrel_material,
		true
	)

	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	collision.shape = shape
	body.add_child(collision)


func _place_player() -> void:
	var spawn: Vector3 = _level.get("player_spawn", Vector3.ZERO)
	var yaw := float(_level.get("player_yaw_degrees", 180.0))
	player.place_at(spawn, yaw)
	camera_rig.snap_to_target()


func _spawn_enemies() -> void:
	var enemies_root := Node3D.new()
	enemies_root.name = "Enemies"
	add_child(enemies_root)
	var enemy_list: Array = _level.get("enemies", [])
	for i in enemy_list.size():
		var spawn_data: Dictionary = enemy_list[i]
		if not spawn_data.has("position") or not spawn_data.has("patrol_points"):
			continue
		var enemy: Node = EnemyScene.instantiate()
		enemies_root.add_child(enemy)
		var start_pos: Vector3 = spawn_data["position"]
		var start_yaw: float = float(spawn_data.get("yaw_degrees", 0.0))
		var patrol: Array = spawn_data["patrol_points"]
		enemy.call("configure", start_pos, start_yaw, patrol, player)
		if enemy.has_signal("captured_player"):
			enemy.connect("captured_player", _on_enemy_captured)
		_enemies.append(enemy)


func get_enemies() -> Array:
	return _enemies


func _get_textured_material(
	prefix: String,
	color: Color,
	roughness: float,
	texture: Texture2D,
	metallic: float,
	uv_scale: float,
	disable_receive_shadows: bool
) -> StandardMaterial3D:
	var key := "%s_%s_%s_%s_%s_%s_%s" % [
		prefix,
		color.to_html(true),
		str(roughness),
		texture.resource_path,
		str(metallic),
		str(uv_scale),
		str(disable_receive_shadows),
	]
	if _textured_materials.has(key):
		return _textured_materials[key] as StandardMaterial3D
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.albedo_texture = texture
	material.roughness = roughness
	material.metallic = metallic
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	material.disable_receive_shadows = disable_receive_shadows
	_textured_materials[key] = material
	return material


func _spawn_model(
	parent: Node,
	scene: PackedScene,
	model_name: String,
	model_position: Vector3,
	model_scale: Vector3,
	material: Material,
	cast_shadow: bool = true
) -> Node3D:
	var model := scene.instantiate() as Node3D
	if model == null:
		return null
	model.name = model_name
	model.position = model_position
	model.scale = model_scale
	parent.add_child(model)
	_apply_model_material(model, material)
	if not cast_shadow:
		_disable_model_shadows(model)
	return model


func _apply_model_material(node: Node, material: Material) -> void:
	if material == null:
		return
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_override = material
	for child in node.get_children():
		_apply_model_material(child, material)


func _disable_model_shadows(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		_disable_model_shadows(child)


func _get_material(color: Color, roughness: float = 0.9) -> StandardMaterial3D:
	var key := color.to_html(true) + "_" + str(roughness)
	if _materials.has(key):
		return _materials[key] as StandardMaterial3D
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = 0.0
	_materials[key] = material
	return material


## 墙体/门框不接收阴影：墙面是薄几何体，在兼容渲染器的阴影贴图上容易出现自阴影斑点（斜纹闪烁）。
## 墙体仍然投射阴影；地面与道具照常接收阴影。
func _get_wall_material(color: Color, roughness: float = 0.92) -> StandardMaterial3D:
	var key := "wall_" + color.to_html(true) + "_" + str(roughness)
	if _materials.has(key):
		return _materials[key] as StandardMaterial3D
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = 0.0
	material.disable_receive_shadows = true
	_materials[key] = material
	return material


func _get_emissive_material(color: Color, energy: float) -> StandardMaterial3D:
	var key := "e_" + color.to_html(true) + "_" + str(energy)
	if _emissive_materials.has(key):
		return _emissive_materials[key] as StandardMaterial3D
	var material := StandardMaterial3D.new()
	material.albedo_color = color.darkened(0.3)
	material.roughness = 0.35
	material.metallic = 0.1
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	_emissive_materials[key] = material
	return material
