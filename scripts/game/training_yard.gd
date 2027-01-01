extends Node3D
## 第一关（夜港货场）：按 config/level_config.gd 生成地面、墙、箱子、油桶、灯柱、目标、
## 撤离点、灯光/雾/泛光、玩家/相机/HUD 与巡逻敌人；支持失败/成功界面、重新开始、返回主菜单与高低画质。
## 所有可调数值集中在 config/*.gd。

const Cfg = preload("res://config/level_config.gd")
const InputSetup = preload("res://scripts/core/input_setup.gd")
const PlayerScript = preload("res://scripts/player/player.gd")
const CameraRigScript = preload("res://scripts/game/iso_camera_rig.gd")
const HudScript = preload("res://scripts/ui/hud.gd")
const EnemyScene = preload("res://scenes/enemy/enemy.tscn")
const TargetItemScript = preload("res://scripts/game/target_item.gd")
const ExtractionScript = preload("res://scripts/game/extraction_zone.gd")
const QualityConfig = preload("res://config/quality_config.gd")
const MAIN_MENU_SCENE := "res://scenes/main.tscn"
const TRAINING_YARD_SCENE := "res://scenes/game/training_yard.tscn"
const FLOOR_SHADER := "res://assets/materials/floor_grid.gdshader"

@onready var player: PlayerScript = $Player
@onready var camera_rig: CameraRigScript = $CameraRig
@onready var hud: HudScript = $HUD

var _materials := {}
var _emissive_materials := {}
var _enemies: Array = []
var _lamps: Array = []
var _target_item: Node3D
var _extraction: Node3D
var _sun: DirectionalLight3D
var _environment: Environment
var _quality := QualityConfig.QUALITY_HIGH
var _game_over := false
var _victory := false
var _player_in_extraction := false


func _ready() -> void:
	InputSetup.ensure_actions()
	AlertManager.clear()
	_quality = QualityConfig.load_quality()
	_build_environment()
	_build_ground()
	_build_walls()
	_build_props()
	_build_lamps()
	_build_target_and_extraction()
	_place_player()
	_spawn_enemies()
	hud.setup(player, camera_rig, _enemies)
	if not hud.restart_requested.is_connected(_on_restart_requested):
		hud.restart_requested.connect(_on_restart_requested)
	if not hud.menu_requested.is_connected(_on_menu_requested):
		hud.menu_requested.connect(_on_menu_requested)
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


func _physics_process(_delta: float) -> void:
	if _game_over or _victory or _target_item == null or _extraction == null:
		return
	if not bool(_target_item.call("is_collected")):
		if _flat_distance(player.global_position, _target_item.global_position) <= Cfg.TARGET_ITEM_PICKUP_RADIUS:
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
	hud.show_victory()


func _update_objective_text() -> void:
	if hud == null or _target_item == null:
		return
	if bool(_target_item.call("is_collected")):
		hud.set_objective_text("前往撤离点")
	elif _player_in_extraction:
		hud.set_objective_text("先取得情报芯片，再前往撤离点")
	else:
		hud.set_objective_text("取得情报芯片")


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
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Cfg.BACKGROUND_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Cfg.AMBIENT_COLOR
	env.ambient_light_energy = Cfg.AMBIENT_ENERGY
	env.fog_enabled = Cfg.FOG_ENABLED
	env.fog_light_color = Cfg.FOG_LIGHT_COLOR
	env.fog_light_energy = Cfg.FOG_LIGHT_ENERGY
	env.fog_density = Cfg.FOG_DENSITY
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
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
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

	var floor_mesh := MeshInstance3D.new()
	floor_mesh.name = "FloorMesh"
	var plane := PlaneMesh.new()
	plane.size = Cfg.FLOOR_SIZE
	floor_mesh.mesh = plane
	var shader_material := ShaderMaterial.new()
	shader_material.shader = load(FLOOR_SHADER) as Shader
	shader_material.set_shader_parameter("base_color", Cfg.FLOOR_BASE_COLOR)
	shader_material.set_shader_parameter("grid_color", Cfg.FLOOR_GRID_COLOR)
	shader_material.set_shader_parameter("cell_size", Cfg.FLOOR_GRID_CELL)
	floor_mesh.material_override = shader_material
	floor_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ground.add_child(floor_mesh)

	var floor_collision := CollisionShape3D.new()
	floor_collision.name = "FloorCollision"
	var box := BoxShape3D.new()
	box.size = Vector3(Cfg.FLOOR_SIZE.x, 0.5, Cfg.FLOOR_SIZE.y)
	floor_collision.shape = box
	floor_collision.position = Vector3(0.0, -0.25, 0.0)
	ground.add_child(floor_collision)

	var outside_mesh := MeshInstance3D.new()
	outside_mesh.name = "OutsideGround"
	var outside_plane := PlaneMesh.new()
	outside_plane.size = Vector2(64.0, 64.0)
	outside_mesh.mesh = outside_plane
	outside_mesh.material_override = _get_material(Cfg.OUTSIDE_COLOR, 1.0)
	outside_mesh.position = Vector3(0.0, -0.03, 0.0)
	outside_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(outside_mesh)


func _build_walls() -> void:
	var walls := Node3D.new()
	walls.name = "Walls"
	add_child(walls)
	for i in Cfg.OUTER_WALLS.size():
		var data: Dictionary = Cfg.OUTER_WALLS[i]
		_add_box_wall(walls, "OuterWall_%d" % i, data["pos"], data["size"], Cfg.OUTER_WALL_COLOR, true)
	for i in Cfg.INNER_WALLS.size():
		var data: Dictionary = Cfg.INNER_WALLS[i]
		_add_box_wall(walls, "InnerWall_%d" % i, data["pos"], data["size"], Cfg.INNER_WALL_COLOR, false)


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
	for i in Cfg.PROPS.size():
		var data: Dictionary = Cfg.PROPS[i]
		_add_box_prop(props, "Crate_%d" % i, data["pos"], data["size"], data["color"])
	for i in Cfg.BARRELS.size():
		var data: Dictionary = Cfg.BARRELS[i]
		_add_barrel(props, "Barrel_%d" % i, data["pos"], data["radius"], data["height"], data["color"])


func _build_lamps() -> void:
	var lamps_root := Node3D.new()
	lamps_root.name = "Lamps"
	add_child(lamps_root)
	for i in Cfg.LAMPS.size():
		_add_lamp(lamps_root, "Lamp_%d" % i, Cfg.LAMPS[i])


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
	_target_item = TargetItemScript.new()
	_target_item.name = "TargetItem"
	_target_item.position = Cfg.TARGET_ITEM_POSITION
	add_child(_target_item)

	_extraction = ExtractionScript.new()
	_extraction.name = "ExtractionZone"
	_extraction.position = Cfg.EXTRACTION_POSITION
	add_child(_extraction)


func _add_box_prop(parent: Node3D, prop_name: String, center: Vector3, size: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.name = prop_name
	body.position = center
	body.collision_layer = 1
	body.collision_mask = 1
	parent.add_child(body)

	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = "Mesh"
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	mesh_instance.material_override = _get_material(color, 0.85)
	body.add_child(mesh_instance)

	var trim := MeshInstance3D.new()
	trim.name = "Trim"
	var trim_mesh := BoxMesh.new()
	trim_mesh.size = Vector3(size.x * 0.92, 0.08, size.z * 0.92)
	trim.mesh = trim_mesh
	trim.material_override = _get_material(color.lightened(0.18), 0.8)
	trim.position = Vector3(0.0, size.y * 0.5 + 0.035, 0.0)
	trim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(trim)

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

	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = "Mesh"
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	mesh.rings = 1
	mesh_instance.mesh = mesh
	mesh_instance.material_override = _get_material(color, 0.75)
	body.add_child(mesh_instance)

	var cap := MeshInstance3D.new()
	cap.name = "Cap"
	var cap_mesh := CylinderMesh.new()
	cap_mesh.top_radius = radius * 0.82
	cap_mesh.bottom_radius = radius * 0.82
	cap_mesh.height = 0.06
	cap_mesh.radial_segments = 12
	cap_mesh.rings = 1
	cap.mesh = cap_mesh
	cap.material_override = _get_material(color.lightened(0.22), 0.7)
	cap.position = Vector3(0.0, height * 0.5 + 0.01, 0.0)
	cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(cap)

	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	collision.shape = shape
	body.add_child(collision)


func _place_player() -> void:
	player.place_at(Cfg.PLAYER_SPAWN, Cfg.PLAYER_INITIAL_YAW_DEGREES)
	camera_rig.snap_to_target()


func _spawn_enemies() -> void:
	var enemies_root := Node3D.new()
	enemies_root.name = "Enemies"
	add_child(enemies_root)
	for i in Cfg.ENEMY_SPAWNS.size():
		var spawn_data: Dictionary = Cfg.ENEMY_SPAWNS[i]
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
