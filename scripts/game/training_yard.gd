extends Node3D
## 阶段 2-4 测试场地：按 config/level_config.gd 生成地面、墙、箱子、油桶、灯光、
## 玩家/相机/HUD 与巡逻敌人；阶段 4 增加被抓失败界面、重新开始与返回主菜单。
## 所有可调数值集中在 config/*.gd。

const Cfg = preload("res://config/level_config.gd")
const InputSetup = preload("res://scripts/core/input_setup.gd")
const PlayerScript = preload("res://scripts/player/player.gd")
const CameraRigScript = preload("res://scripts/game/iso_camera_rig.gd")
const HudScript = preload("res://scripts/ui/hud.gd")
const EnemyScene = preload("res://scenes/enemy/enemy.tscn")
const MAIN_MENU_SCENE := "res://scenes/main.tscn"
const TRAINING_YARD_SCENE := "res://scenes/game/training_yard.tscn"
const FLOOR_SHADER := "res://assets/materials/floor_grid.gdshader"

@onready var player: PlayerScript = $Player
@onready var camera_rig: CameraRigScript = $CameraRig
@onready var hud: HudScript = $HUD

var _materials := {}
var _enemies: Array = []
var _game_over := false


func _ready() -> void:
	InputSetup.ensure_actions()
	AlertManager.clear()
	_build_environment()
	_build_ground()
	_build_walls()
	_build_props()
	_place_player()
	_spawn_enemies()
	hud.setup(player, camera_rig, _enemies)
	if not hud.restart_requested.is_connected(_on_restart_requested):
		hud.restart_requested.connect(_on_restart_requested)
	if not hud.menu_requested.is_connected(_on_menu_requested):
		hud.menu_requested.connect(_on_menu_requested)
	_apply_cmdline_options()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		get_tree().change_scene_to_file(MAIN_MENU_SCENE)


func _apply_cmdline_options() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--touch-ui":
			hud.set_touch_ui_forced(true)
		elif arg == "--debug":
			if not hud.is_debug_visible():
				hud.toggle_debug()


func _on_enemy_captured() -> void:
	if _game_over:
		return
	_game_over = true
	player.input_enabled = false
	player.velocity = Vector3.ZERO
	player.clear_joystick_input()
	for enemy in _enemies:
		if enemy != null and is_instance_valid(enemy):
			enemy.set_physics_process(false)
	hud.show_failure()


func _on_restart_requested() -> void:
	_game_over = false
	get_tree().change_scene_to_file(TRAINING_YARD_SCENE)


func _on_menu_requested() -> void:
	_game_over = false
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)


func is_game_over() -> bool:
	return _game_over


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Cfg.BACKGROUND_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Cfg.AMBIENT_COLOR
	env.ambient_light_energy = Cfg.AMBIENT_ENERGY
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
