extends CharacterBody3D
## 阶段 4 敌人：巡逻 → 起疑 ? → 发现 ! → 追击 → 搜索 → 返回；
## 距离+角度+射线视线、地面视野扇形、脚步噪音调查、近身连续 1 秒抓捕、
## 头顶警觉条与 F3 调试射线/胶囊。数值全部来自 res://config/enemy_config.gd。

signal alert_changed(alert: float)
signal state_changed(state: int)
signal capture_progress_changed(progress: float)
signal captured_player

enum State { PATROL, SUSPICIOUS, DISCOVERED, CHASE, SEARCH, RETURN }

const Cfg = preload("res://config/enemy_config.gd")
const CameraCfg = preload("res://config/camera_config.gd")
const Stealth = preload("res://config/stealth_config.gd")

@onready var model: Node3D = $Model
@onready var collision_shape: CollisionShape3D = $CollisionShape3D

var player: Node3D = null
var state: int = State.PATROL
var alert: float = 0.0
var debug_visible := false

var _patrol_points: Array[Vector3] = []
var _patrol_index := 0
var _wait_timer := 0.0
var _investigate_active := false
var _investigate_position := Vector3.ZERO
var _investigate_timer := 0.0
var _facing_yaw := 0.0
var _can_see_player := false
var _vision_status := "无目标"
var _last_player_distance := 0.0
var _last_alert_value := -1.0
var _discovery_timer := 0.0
var _chase_lost_timer := 0.0
var _search_timer := 0.0
var _search_elapsed := 0.0
var _search_center := Vector3.ZERO
var _search_center_yaw := 0.0
var _search_arrived := false
var _return_target := Vector3.ZERO
var _return_patrol_index := 0
var _last_seen_position := Vector3.ZERO
var _has_last_seen := false
var _capture_timer := 0.0
var _last_capture_progress := -1.0
var _capture_done := false
var _cabinet_inspect_timer := 0.0

var _anim_player: AnimationPlayer = null
var _current_anim := ""
var _vision_timer := 0.0
var _vision_phase := 0.0
var _vision_points: PackedVector3Array = PackedVector3Array()
var _sight_timer := 0.0
var _alert_ui_timer := 0.0
var _vision_mesh: MeshInstance3D = null
var _vision_array_mesh: ArrayMesh = null
var _vision_material: StandardMaterial3D = null
var _vision_vertices: PackedVector3Array = PackedVector3Array()
var _vision_vertex_count := 0
var _vision_surface_ready := false
var _vision_last_color := Color(0.0, 0.0, 0.0, -1.0)
var _debug_ray_mesh: MeshInstance3D = null
var _debug_immediate: ImmediateMesh = null
var _debug_ray_material: StandardMaterial3D = null
var _debug_capsule: MeshInstance3D = null
var _vision_ray_ends: PackedVector3Array = PackedVector3Array()
var _last_vision_pos := Vector3.INF
var _last_vision_yaw := 0.0
var _last_vision_state := -1
var _force_vision_refresh := true
var _ui_last_state := -1
var _ui_last_alert := -1.0
var _sight_query: PhysicsRayQueryParameters3D = null
var _sight_exclude: Array[RID] = []
var _vision_query: PhysicsRayQueryParameters3D = null
var _vision_exclude: Array[RID] = []
var _stunned := false
var _stun_timer := 0.0
var _defeated := false
var _reinforcement := false

var _alert_ui: Node3D = null
var _alert_bar_fill: MeshInstance3D = null
var _alert_icon: Label3D = null
var _reinforcement_label: Label3D = null


func _ready() -> void:
	add_to_group("enemy")
	collision_layer = Cfg.COLLISION_LAYER
	collision_mask = Cfg.COLLISION_MASK
	floor_snap_length = 0.2
	floor_max_angle = deg_to_rad(46.0)
	_setup_collision()
	_setup_model()
	_setup_animation_library()
	_hide_weapon_meshes()
	_setup_debug_capsule()
	_setup_vision_mesh()
	_setup_debug_rays()
	_setup_alert_ui()
	model.rotation.y = _facing_yaw
	AlertManager.register_enemy(self)
	if not SoundEvents.noise_emitted.is_connected(_on_noise_emitted):
		SoundEvents.noise_emitted.connect(_on_noise_emitted)
	_update_alert_ui()


func _exit_tree() -> void:
	AlertManager.unregister_enemy(self)
	if SoundEvents.noise_emitted.is_connected(_on_noise_emitted):
		SoundEvents.noise_emitted.disconnect(_on_noise_emitted)


func _physics_process(delta: float) -> void:
	if _defeated:
		velocity = Vector3.ZERO
		return
	if _stunned:
		_stun_timer = maxf(0.0, _stun_timer - delta)
		_can_see_player = false
		velocity = Vector3.ZERO
		if _stun_timer <= 0.0:
			_wake_from_stun()
		_update_animation()
		return
	if player == null or not is_instance_valid(player):
		player = _find_player()
	_sight_timer -= delta
	if _sight_timer <= 0.0:
		_sight_timer = Cfg.SIGHT_CHECK_INTERVAL
		_can_see_player = _check_vision()
	_update_alert(delta)
	_update_state(delta)
	_update_movement(delta)
	_update_capture(delta)
	_update_animation()
	_vision_timer -= delta
	if _vision_timer <= 0.0:
		_vision_timer = Cfg.VISION_UPDATE_INTERVAL
		_refresh_vision_visuals()
	_alert_ui_timer -= delta
	if _alert_ui_timer <= 0.0:
		_alert_ui_timer = Cfg.ALERT_UI_UPDATE_INTERVAL
		_update_alert_ui()


func _find_player() -> Node3D:
	var nodes: Array[Node] = get_tree().get_nodes_in_group("player")
	if not nodes.is_empty() and nodes[0] is Node3D:
		return nodes[0] as Node3D
	return null


# ---------------- 配置与初始化 ----------------

func _setup_collision() -> void:
	var capsule := CapsuleShape3D.new()
	capsule.radius = Cfg.CAPSULE_RADIUS
	capsule.height = Cfg.CAPSULE_HEIGHT
	collision_shape.shape = capsule
	collision_shape.position = Vector3(0.0, Cfg.CAPSULE_HEIGHT * 0.5, 0.0)


func _setup_model() -> void:
	model.scale = Vector3.ONE * Cfg.MODEL_SCALE


func _setup_animation_library() -> void:
	if model == null:
		return
	var players := model.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty():
		push_error("敌人模型缺少 AnimationPlayer")
		return
	_anim_player = players[0] as AnimationPlayer
	var library := load(Cfg.ANIMATION_LIBRARY_PATH) as AnimationLibrary
	if library == null:
		push_error("无法加载敌人动画库：" + Cfg.ANIMATION_LIBRARY_PATH)
		return
	if _anim_player.has_animation_library(Cfg.ANIM_LIBRARY_NAME):
		_anim_player.remove_animation_library(Cfg.ANIM_LIBRARY_NAME)
	var err := _anim_player.add_animation_library(Cfg.ANIM_LIBRARY_NAME, library)
	if err != OK:
		push_error("注册敌人动画库失败：%d" % err)
		return
	if _anim_player.has_animation(Cfg.ANIM_IDLE):
		_current_anim = Cfg.ANIM_IDLE
		_anim_player.play(Cfg.ANIM_IDLE, Cfg.ANIM_BLEND_TIME)


func _hide_weapon_meshes() -> void:
	for mesh_name in Cfg.WEAPON_MESH_NAMES:
		var node := model.find_child(String(mesh_name), true, false)
		if node is MeshInstance3D:
			(node as MeshInstance3D).visible = false


func _setup_debug_capsule() -> void:
	_debug_capsule = MeshInstance3D.new()
	_debug_capsule.name = "DebugCapsule"
	var mesh := CapsuleMesh.new()
	mesh.radius = Cfg.CAPSULE_RADIUS
	mesh.height = Cfg.CAPSULE_HEIGHT
	mesh.radial_segments = 16
	mesh.rings = 4
	var material := StandardMaterial3D.new()
	material.albedo_color = Cfg.DEBUG_CAPSULE_COLOR
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.no_depth_test = true
	mesh.material = material
	_debug_capsule.mesh = mesh
	_debug_capsule.position = Vector3(0.0, Cfg.CAPSULE_HEIGHT * 0.5, 0.0)
	_debug_capsule.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_debug_capsule.visible = false
	add_child(_debug_capsule)


func _setup_vision_mesh() -> void:
	_vision_mesh = MeshInstance3D.new()
	_vision_mesh.name = "VisionMesh"
	_vision_mesh.top_level = true
	_vision_mesh.transform = Transform3D.IDENTITY
	_vision_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 顶点位置会随敌人移动更新，固定一个覆盖地图范围的包围盒，避免被错误剔除。
	_vision_mesh.custom_aabb = AABB(Vector3(-120.0, -5.0, -120.0), Vector3(240.0, 20.0, 240.0))
	_vision_array_mesh = ArrayMesh.new()
	_vision_mesh.mesh = _vision_array_mesh
	_vision_material = StandardMaterial3D.new()
	_vision_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_vision_material.vertex_color_use_as_albedo = true
	_vision_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_vision_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_vision_material.disable_receive_shadows = true
	_vision_material.albedo_color = Cfg.VISION_COLOR_PATROL
	_vision_mesh.material_override = _vision_material
	add_child(_vision_mesh)
	# 视野扇形网格只创建一次：之后每帧只原地更新顶点位置，
	# 不再频繁 clear_surfaces()/add_surface_from_arrays() 重建 GPU 缓冲（WebGL 下会造成周期性卡顿）。
	var ray_count: int = Cfg.VISION_RAYS
	_vision_vertex_count = ray_count * 3
	var vertices := PackedVector3Array()
	vertices.resize(_vision_vertex_count)
	var colors := PackedColorArray()
	colors.resize(_vision_vertex_count)
	var edge_alpha: float = Cfg.VISION_EDGE_ALPHA_FACTOR
	for i in range(ray_count):
		var base: int = i * 3
		colors[base] = Color(1.0, 1.0, 1.0, 1.0)
		colors[base + 1] = Color(1.0, 1.0, 1.0, edge_alpha)
		colors[base + 2] = Color(1.0, 1.0, 1.0, edge_alpha)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	_vision_array_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_vision_vertices = vertices
	_vision_surface_ready = true


func _setup_debug_rays() -> void:
	_debug_ray_mesh = MeshInstance3D.new()
	_debug_ray_mesh.name = "DebugRays"
	_debug_ray_mesh.top_level = true
	_debug_ray_mesh.transform = Transform3D.IDENTITY
	_debug_ray_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_debug_ray_mesh.visible = false
	_debug_immediate = ImmediateMesh.new()
	_debug_ray_mesh.mesh = _debug_immediate
	_debug_ray_material = StandardMaterial3D.new()
	_debug_ray_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_debug_ray_material.albedo_color = Cfg.DEBUG_RAY_COLOR
	_debug_ray_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_debug_ray_material.no_depth_test = true
	_debug_ray_material.disable_receive_shadows = true
	_debug_ray_mesh.material_override = _debug_ray_material
	add_child(_debug_ray_mesh)


func _make_ui_material(color: Color, priority: int) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.no_depth_test = true
	material.disable_receive_shadows = true
	material.render_priority = priority
	return material


func _setup_alert_ui() -> void:
	_alert_ui = Node3D.new()
	_alert_ui.name = "AlertUI"
	_alert_ui.position = Vector3(0.0, Cfg.ALERT_UI_HEIGHT, 0.0)
	add_child(_alert_ui)
	_orient_alert_ui()

	var background := MeshInstance3D.new()
	background.name = "AlertBarBackground"
	var background_quad := QuadMesh.new()
	background_quad.size = Vector2(Cfg.ALERT_BAR_WIDTH, Cfg.ALERT_BAR_HEIGHT)
	background.mesh = background_quad
	background.material_override = _make_ui_material(Cfg.ALERT_BAR_BACKGROUND_COLOR, 1)
	background.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_alert_ui.add_child(background)

	_alert_bar_fill = MeshInstance3D.new()
	_alert_bar_fill.name = "AlertBarFill"
	var fill_quad := QuadMesh.new()
	fill_quad.size = Vector2(Cfg.ALERT_BAR_WIDTH - 0.08, Cfg.ALERT_BAR_HEIGHT - 0.05)
	_alert_bar_fill.mesh = fill_quad
	_alert_bar_fill.material_override = _make_ui_material(Color(Cfg.ALERT_BAR_FILL_COLORS[0]), 2)
	_alert_bar_fill.position = Vector3(0.0, 0.0, 0.004)
	_alert_bar_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_alert_bar_fill.visible = false
	_alert_ui.add_child(_alert_bar_fill)

	_alert_icon = Label3D.new()
	_alert_icon.name = "AlertIcon"
	_alert_icon.text = ""
	_alert_icon.font = load(Cfg.ALERT_ICON_FONT_PATH) as Font
	_alert_icon.font_size = Cfg.ALERT_ICON_FONT_SIZE
	_alert_icon.pixel_size = Cfg.ALERT_ICON_PIXEL_SIZE
	_alert_icon.outline_size = 14
	_alert_icon.outline_modulate = Color(0.02, 0.03, 0.05, 0.9)
	_alert_icon.modulate = Cfg.ALERT_ICON_COLOR_PATROL
	_alert_icon.no_depth_test = true
	_alert_icon.position = Vector3(0.0, Cfg.ALERT_ICON_OFFSET_Y, 0.01)
	_alert_icon.render_priority = 3
	_alert_ui.add_child(_alert_icon)

	_reinforcement_label = Label3D.new()
	_reinforcement_label.name = "ReinforcementLabel"
	_reinforcement_label.text = "增援"
	_reinforcement_label.font = load(Cfg.ALERT_ICON_FONT_PATH) as Font
	_reinforcement_label.font_size = 34
	_reinforcement_label.pixel_size = 0.0046
	_reinforcement_label.outline_size = 8
	_reinforcement_label.outline_modulate = Color(0.02, 0.03, 0.05, 0.9)
	_reinforcement_label.modulate = Color(1.0, 0.34, 0.28, 1.0)
	_reinforcement_label.no_depth_test = true
	_reinforcement_label.position = Vector3(0.0, Cfg.ALERT_ICON_OFFSET_Y + 0.48, 0.01)
	_reinforcement_label.render_priority = 4
	_reinforcement_label.visible = false
	_alert_ui.add_child(_reinforcement_label)


func _orient_alert_ui() -> void:
	if _alert_ui == null:
		return
	var camera: Camera3D = null
	if is_inside_tree():
		camera = get_viewport().get_camera_3d()
	if camera != null:
		var ui_transform := _alert_ui.global_transform
		ui_transform.basis = camera.global_transform.basis.orthonormalized()
		_alert_ui.global_transform = ui_transform
	else:
		_alert_ui.rotation_degrees = CameraCfg.ROTATION_DEGREES


# ---------------- 感知与警觉 ----------------

func _check_vision() -> bool:
	if player == null or not is_instance_valid(player):
		_vision_status = "无目标"
		_last_player_distance = 0.0
		return false
	var flat := Vector3(player.global_position.x - global_position.x, 0.0, player.global_position.z - global_position.z)
	_last_player_distance = flat.length()
	if _is_player_hidden():
		_vision_status = "躲藏中"
		return false
	var view_distance: float = _get_view_distance()
	if _last_player_distance > view_distance:
		_vision_status = "距离外"
		return false
	if _last_player_distance > 0.001:
		var forward := Vector3(sin(_facing_yaw), 0.0, cos(_facing_yaw))
		var half_angle_cos: float = cos(deg_to_rad(Cfg.VIEW_HALF_ANGLE_DEGREES))
		if forward.dot(flat / _last_player_distance) < half_angle_cos:
			_vision_status = "角度外"
			return false
	var eye := global_position + Vector3(0.0, Cfg.VIEW_EYE_HEIGHT, 0.0)
	var target := player.global_position + Vector3(0.0, Cfg.VIEW_TARGET_HEIGHT, 0.0)
	var space: PhysicsDirectSpaceState3D = null
	if is_inside_tree():
		space = get_world_3d().direct_space_state
	if space == null:
		_vision_status = "可见"
		return true
	if _sight_query == null:
		_sight_exclude = [get_rid()]
		if Cfg.VIEW_EXCLUDE_PLAYER and player is CollisionObject3D:
			_sight_exclude.append((player as CollisionObject3D).get_rid())
		_sight_query = PhysicsRayQueryParameters3D.new()
		_sight_query.collision_mask = Cfg.VIEW_COLLISION_MASK
		_sight_query.exclude = _sight_exclude
	_sight_query.from = eye
	_sight_query.to = target
	var hit: Dictionary = space.intersect_ray(_sight_query)
	if hit.is_empty():
		_vision_status = "可见"
		return true
	_vision_status = "遮挡"
	return false


func _is_player_crouching() -> bool:
	if player == null or not is_instance_valid(player):
		return false
	# MoveMode: STAND=0, CROUCH=1, SPRINT=2；直接读变量避免每帧字符串分配。
	return int(player.get("move_mode")) == 1


func _is_player_hidden() -> bool:
	if player == null or not is_instance_valid(player) or not player.has_method("is_hidden"):
		return false
	return bool(player.call("is_hidden"))


## 搜索时检查附近的躲藏柜：持续靠近检查一段时间后把玩家揪出来。
func _check_hiding_cabinets(delta: float) -> bool:
	if not _is_player_hidden():
		_cabinet_inspect_timer = 0.0
		return false
	var cabinet: Node = null
	if player.has_method("get_hiding_cabinet"):
		cabinet = player.call("get_hiding_cabinet")
	if cabinet == null or not is_instance_valid(cabinet):
		_cabinet_inspect_timer = 0.0
		return false
	var flat := Vector2(cabinet.global_position.x - global_position.x, cabinet.global_position.z - global_position.z).length()
	if flat > Stealth.CABINET_INSPECT_DISTANCE:
		_cabinet_inspect_timer = 0.0
		return false
	_cabinet_inspect_timer += delta
	if _cabinet_inspect_timer < Stealth.CABINET_INSPECT_HOLD_SECONDS:
		return false
	_cabinet_inspect_timer = 0.0
	if cabinet.has_method("set_occupied"):
		cabinet.call("set_occupied", false)
	if player.has_method("exit_hiding"):
		var exit_position: Vector3 = cabinet.call("get_exit_position")
		player.call("exit_hiding", exit_position)
		_last_seen_position = Vector3(player.global_position.x, global_position.y, player.global_position.z)
		_has_last_seen = true
	return true


func _update_alert(delta: float) -> void:
	if state == State.DISCOVERED or state == State.CHASE:
		_set_alert_value(1.0)
	elif _can_see_player and player != null and is_instance_valid(player):
		var t: float = clampf(inverse_lerp(Cfg.VIEW_NEAR_DISTANCE, _get_view_distance(), _last_player_distance), 0.0, 1.0)
		var fill_time: float = lerpf(Cfg.ALERT_FILL_TIME_NEAR, Cfg.ALERT_FILL_TIME_FAR, t)
		var rise_rate: float = 1.0 / maxf(fill_time, 0.001)
		if _is_player_crouching():
			rise_rate *= Cfg.CROUCH_ALERT_MULTIPLIER
		_set_alert_value(alert + rise_rate * delta)
	else:
		_set_alert_value(alert - Cfg.ALERT_DECAY_PER_SECOND * delta)

	if _investigate_active:
		_investigate_timer -= delta
		if _investigate_timer <= 0.0:
			_investigate_active = false


func _set_alert_value(value: float) -> void:
	var clamped: float = clampf(value, 0.0, 1.0)
	if not is_equal_approx(clamped, _last_alert_value):
		_last_alert_value = clamped
		alert_changed.emit(clamped)
	alert = clamped


func _update_state(delta: float) -> void:
	var new_state: int = state
	match state:
		State.PATROL:
			if alert >= Cfg.DISCOVERY_THRESHOLD:
				new_state = State.DISCOVERED
			elif alert >= Cfg.SUSPICION_THRESHOLD or _investigate_active:
				new_state = State.SUSPICIOUS
		State.SUSPICIOUS:
			if alert >= Cfg.DISCOVERY_THRESHOLD:
				new_state = State.DISCOVERED
			elif alert <= Cfg.SUSPICION_EXIT_THRESHOLD and not _investigate_active:
				new_state = State.PATROL
		State.DISCOVERED:
			_discovery_timer -= delta
			if _discovery_timer <= 0.0:
				new_state = State.CHASE
		State.CHASE:
			if _can_see_player and player != null and is_instance_valid(player):
				_last_seen_position = Vector3(player.global_position.x, global_position.y, player.global_position.z)
				_has_last_seen = true
				_chase_lost_timer = 0.0
			else:
				_chase_lost_timer += delta
				if _chase_lost_timer >= Cfg.CHASE_LOSE_SIGHT_SECONDS:
					new_state = State.SEARCH
		State.SEARCH:
			_search_timer -= delta
			_search_elapsed += delta
			if _check_hiding_cabinets(delta):
				new_state = State.CHASE
			elif _can_see_player and alert >= Cfg.DISCOVERY_THRESHOLD:
				new_state = State.DISCOVERED
			elif _search_timer <= 0.0:
				new_state = State.RETURN
		State.RETURN:
			if alert >= Cfg.DISCOVERY_THRESHOLD:
				new_state = State.DISCOVERED
			elif _investigate_active or (alert >= Cfg.SUSPICION_THRESHOLD and _can_see_player):
				new_state = State.SUSPICIOUS
			else:
				var to_return: Vector3 = _return_target - global_position
				to_return.y = 0.0
				if to_return.length() <= Cfg.RETURN_ARRIVE_DISTANCE:
					new_state = State.PATROL
	if new_state != state:
		_enter_state(new_state)


func _enter_state(new_state: int) -> void:
	var previous_state: int = state
	state = new_state
	_vision_timer = _vision_phase
	_cabinet_inspect_timer = 0.0
	match new_state:
		State.DISCOVERED:
			_set_alert_value(1.0)
			_discovery_timer = Cfg.DISCOVERY_REACTION_SECONDS
			_chase_lost_timer = 0.0
			_investigate_active = false
			if player != null and is_instance_valid(player):
				_last_seen_position = Vector3(player.global_position.x, global_position.y, player.global_position.z)
				_has_last_seen = true
		State.CHASE:
			_set_alert_value(1.0)
			_chase_lost_timer = 0.0
		State.SEARCH:
			var center: Vector3 = _last_seen_position if _has_last_seen else global_position
			if AlertManager.get_wanted_level() >= 2 and AlertManager.has_shared_last_seen():
				center = AlertManager.get_shared_last_seen()
			_apply_search_center(center)
		State.RETURN:
			_return_patrol_index = _find_nearest_patrol_point_index()
			if not _patrol_points.is_empty():
				_return_target = _patrol_points[_return_patrol_index]
			else:
				_return_target = global_position
			_investigate_active = false
		State.PATROL:
			_investigate_active = false
			_set_alert_value(0.0)
			if previous_state == State.RETURN:
				_patrol_index = _return_patrol_index
			_wait_timer = 0.0
		_:
			pass
	state_changed.emit(state)


func _find_nearest_patrol_point_index() -> int:
	var best_index := 0
	var best_distance := INF
	for i in range(_patrol_points.size()):
		var offset: Vector3 = _patrol_points[i] - global_position
		offset.y = 0.0
		var distance_squared: float = offset.length_squared()
		if distance_squared < best_distance:
			best_distance = distance_squared
			best_index = i
	return best_index


func _on_noise_emitted(noise_position: Vector3, radius: float, source: Node) -> void:
	if source == self:
		return
	if _stunned or _defeated:
		return
	if state == State.DISCOVERED or state == State.CHASE:
		return
	var flat := Vector3(noise_position.x - global_position.x, 0.0, noise_position.z - global_position.z)
	if flat.length() > radius:
		return
	if state == State.SEARCH:
		_apply_search_center(noise_position)
		_investigate_active = false
		return
	_investigate_active = true
	_investigate_position = Vector3(noise_position.x, global_position.y, noise_position.z)
	_investigate_timer = Cfg.NOISE_INVESTIGATE_SECONDS
	var raised: float = minf(Cfg.NOISE_ALERT_CAP, alert + Cfg.NOISE_ALERT_GAIN)
	_set_alert_value(maxf(alert, raised))


# ---------------- 移动与动画 ----------------

func _yaw_to(target_position: Vector3) -> float:
	var flat := Vector3(target_position.x - global_position.x, 0.0, target_position.z - global_position.z)
	if flat.length_squared() < 0.0001:
		return _facing_yaw
	return atan2(flat.x, flat.z)


func _get_search_duration() -> float:
	return Cfg.SEARCH_DURATION_SECONDS * AlertManager.get_search_duration_multiplier()


func _get_search_scan_half_angle() -> float:
	return Cfg.SEARCH_SCAN_HALF_ANGLE_DEGREES * AlertManager.get_search_scan_half_angle_multiplier()


func _get_search_scan_speed() -> float:
	return Cfg.SEARCH_SCAN_SPEED_DEGREES * AlertManager.get_search_scan_speed_multiplier()


func _apply_search_center(center_position: Vector3) -> void:
	_last_seen_position = Vector3(center_position.x, global_position.y, center_position.z)
	_has_last_seen = true
	_search_center = _last_seen_position
	_search_center_yaw = _yaw_to(_search_center)
	_search_arrived = false
	_search_elapsed = 0.0
	_search_timer = _get_search_duration()


## 通缉 2/3 星时由 AlertManager 调用：2 星让正在搜索的敌人共享目击点，3 星让其余敌人也前往搜索。
func order_search(shared_position: Vector3, force_start: bool = false) -> void:
	if _stunned or _defeated:
		return
	if state == State.CHASE or state == State.DISCOVERED:
		return
	if state == State.SEARCH:
		_apply_search_center(shared_position)
		return
	if not force_start:
		return
	_investigate_active = false
	_last_seen_position = Vector3(shared_position.x, global_position.y, shared_position.z)
	_has_last_seen = true
	_enter_state(State.SEARCH)


func _update_movement(delta: float) -> void:
	var desired_dir := Vector3.ZERO
	var move_speed := 0.0
	var target_facing := _facing_yaw

	if state == State.DISCOVERED:
		if player != null and is_instance_valid(player):
			target_facing = _yaw_to(player.global_position)
	elif state == State.CHASE:
		var chase_target: Vector3 = _last_seen_position
		if _can_see_player and player != null and is_instance_valid(player):
			chase_target = player.global_position
		var to_chase: Vector3 = chase_target - global_position
		to_chase.y = 0.0
		var chase_dist: float = to_chase.length()
		if chase_dist > 0.05:
			desired_dir = to_chase / chase_dist
			move_speed = Cfg.CHASE_SPEED
			target_facing = atan2(desired_dir.x, desired_dir.z)
	elif state == State.SEARCH:
		if not _search_arrived:
			var to_search: Vector3 = _search_center - global_position
			to_search.y = 0.0
			var search_dist: float = to_search.length()
			if search_dist <= Cfg.SEARCH_ARRIVE_DISTANCE:
				_search_arrived = true
				target_facing = _yaw_to(_search_center)
			else:
				desired_dir = to_search / search_dist
				move_speed = Cfg.SEARCH_SPEED
				target_facing = atan2(desired_dir.x, desired_dir.z)
		else:
			target_facing = _search_center_yaw + deg_to_rad(_get_search_scan_half_angle()) * sin(_search_elapsed * deg_to_rad(_get_search_scan_speed()))
	elif state == State.RETURN:
		var to_return: Vector3 = _return_target - global_position
		to_return.y = 0.0
		var return_dist: float = to_return.length()
		if return_dist > Cfg.RETURN_ARRIVE_DISTANCE:
			desired_dir = to_return / return_dist
			move_speed = Cfg.RETURN_SPEED
			target_facing = atan2(desired_dir.x, desired_dir.z)
	elif _investigate_active:
		var to_noise := _investigate_position - global_position
		to_noise.y = 0.0
		var noise_dist := to_noise.length()
		if noise_dist > Cfg.NOISE_ARRIVE_DISTANCE:
			desired_dir = to_noise / noise_dist
			move_speed = Cfg.INVESTIGATE_SPEED
			target_facing = atan2(desired_dir.x, desired_dir.z)
		elif player != null and is_instance_valid(player):
			target_facing = _yaw_to(player.global_position)
	elif state == State.SUSPICIOUS:
		if _can_see_player and player != null and is_instance_valid(player):
			target_facing = _yaw_to(player.global_position)
	elif state == State.PATROL and not _patrol_points.is_empty():
		if _wait_timer > 0.0:
			_wait_timer = maxf(0.0, _wait_timer - delta)
		else:
			var target_point: Vector3 = _patrol_points[_patrol_index]
			var to_point := target_point - global_position
			to_point.y = 0.0
			var point_dist := to_point.length()
			if point_dist <= Cfg.WAYPOINT_REACH_DISTANCE:
				_patrol_index = (_patrol_index + 1) % _patrol_points.size()
				_wait_timer = Cfg.WAYPOINT_WAIT_SECONDS
			else:
				desired_dir = to_point / point_dist
				move_speed = Cfg.PATROL_SPEED
				target_facing = atan2(desired_dir.x, desired_dir.z)

	_facing_yaw = lerp_angle(_facing_yaw, target_facing, clampf(Cfg.TURN_SPEED * delta, 0.0, 1.0))
	model.rotation.y = _facing_yaw

	move_speed *= AlertManager.get_enemy_speed_multiplier()
	var target_velocity := desired_dir * move_speed
	var accel: float = Cfg.MOVE_ACCELERATION if target_velocity.length_squared() > 0.0001 else Cfg.MOVE_DECELERATION
	velocity.x = move_toward(velocity.x, target_velocity.x, accel * delta)
	velocity.z = move_toward(velocity.z, target_velocity.z, accel * delta)
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= Cfg.GRAVITY * delta
	move_and_slide()


func _update_capture(delta: float) -> void:
	if _capture_done:
		return
	var progress := 0.0
	if state == State.CHASE and player != null and is_instance_valid(player):
		var can_capture := true
		if player.has_method("can_take_capture_damage"):
			can_capture = bool(player.call("can_take_capture_damage"))
		var flat := Vector2(player.global_position.x - global_position.x, player.global_position.z - global_position.z)
		if can_capture and flat.length() <= Cfg.CAPTURE_DISTANCE and _can_see_player:
			_capture_timer = minf(_capture_timer + delta, Cfg.CAPTURE_HOLD_SECONDS)
		else:
			_capture_timer = 0.0
		if _capture_timer >= Cfg.CAPTURE_HOLD_SECONDS:
			_capture_done = true
			_last_capture_progress = 1.0
			capture_progress_changed.emit(1.0)
			captured_player.emit()
			return
		progress = _capture_timer / Cfg.CAPTURE_HOLD_SECONDS
	else:
		_capture_timer = 0.0
	if not is_equal_approx(progress, _last_capture_progress):
		_last_capture_progress = progress
		capture_progress_changed.emit(progress)


func _update_animation() -> void:
	if _anim_player == null:
		return
	var speed := Vector2(velocity.x, velocity.z).length()
	var moving := speed > 0.15
	var anim_name: String = Cfg.ANIM_WALK if moving else Cfg.ANIM_IDLE
	if moving and speed > Cfg.RUN_ANIM_THRESHOLD:
		anim_name = Cfg.ANIM_RUN
	if anim_name == _current_anim:
		return
	if not _anim_player.has_animation(anim_name):
		return
	_current_anim = anim_name
	_anim_player.play(anim_name, Cfg.ANIM_BLEND_TIME)


# ---------------- 地面视野与调试显示 ----------------

func _get_vision_color() -> Color:
	match state:
		State.SUSPICIOUS:
			return Cfg.VISION_COLOR_SUSPICIOUS
		State.DISCOVERED:
			return Cfg.VISION_COLOR_DISCOVERED
		State.CHASE:
			return Cfg.VISION_COLOR_CHASE
		State.SEARCH:
			return Cfg.VISION_COLOR_SEARCH
		State.RETURN:
			return Cfg.VISION_COLOR_RETURN
		_:
			return Cfg.VISION_COLOR_PATROL


func _refresh_vision_visuals() -> void:
	if not _force_vision_refresh:
		if state == _last_vision_state \
			and _last_vision_pos.distance_squared_to(global_position) < 0.04 \
			and absf(wrapf(_facing_yaw - _last_vision_yaw, -PI, PI)) < deg_to_rad(1.5):
			return
	_force_vision_refresh = false
	_last_vision_state = state
	_last_vision_pos = global_position
	_last_vision_yaw = _facing_yaw
	_rebuild_vision_visuals()


func _rebuild_vision_visuals() -> void:
	if _vision_array_mesh == null:
		return
	var space: PhysicsDirectSpaceState3D = null
	if is_inside_tree():
		space = get_world_3d().direct_space_state
	var center := Vector3(global_position.x, Cfg.VISION_PLANE_HEIGHT, global_position.z)
	var eye := global_position + Vector3(0.0, Cfg.VIEW_EYE_HEIGHT, 0.0)
	var half_angle: float = deg_to_rad(Cfg.VIEW_HALF_ANGLE_DEGREES)
	var view_distance: float = _get_view_distance()
	if _vision_query == null:
		_vision_exclude = [get_rid()]
		if Cfg.VIEW_EXCLUDE_PLAYER and player != null and is_instance_valid(player) and player is CollisionObject3D:
			_vision_exclude.append((player as CollisionObject3D).get_rid())
		_vision_query = PhysicsRayQueryParameters3D.new()
		_vision_query.collision_mask = Cfg.VIEW_COLLISION_MASK
		_vision_query.exclude = _vision_exclude

	var ray_count: int = Cfg.VISION_RAYS
	var points: PackedVector3Array = _vision_points
	points.resize(ray_count + 1)
	if debug_visible:
		_vision_ray_ends.clear()
	for i in range(ray_count + 1):
		var fraction: float = float(i) / float(ray_count)
		var angle: float = _facing_yaw - half_angle + 2.0 * half_angle * fraction
		var dir := Vector3(sin(angle), 0.0, cos(angle))
		var full_end := Vector3(center.x + dir.x * view_distance, Cfg.VISION_PLANE_HEIGHT, center.z + dir.z * view_distance)
		var end := full_end
		if space != null:
			_vision_query.from = eye
			_vision_query.to = full_end
			var hit: Dictionary = space.intersect_ray(_vision_query)
			if not hit.is_empty():
				var hit_pos: Vector3 = hit["position"]
				var dx: float = hit_pos.x - center.x
				var dz: float = hit_pos.z - center.z
				var hit_dist: float = clampf(dx * dir.x + dz * dir.z, 0.05, view_distance)
				end = Vector3(center.x + dir.x * hit_dist, Cfg.VISION_PLANE_HEIGHT, center.z + dir.z * hit_dist)
		points[i] = end
		if debug_visible:
			_vision_ray_ends.append(end)
	_vision_points = points

	if not _vision_surface_ready or _vision_vertices.size() != _vision_vertex_count:
		return
	for i in range(ray_count):
		var base: int = i * 3
		_vision_vertices[base] = center
		_vision_vertices[base + 1] = points[i]
		_vision_vertices[base + 2] = points[i + 1]
	var base_color := _get_vision_color()
	if _vision_material != null and base_color != _vision_last_color:
		_vision_last_color = base_color
		_vision_material.albedo_color = base_color
	_vision_array_mesh.surface_update_vertex_region(0, 0, _vision_vertices.to_byte_array())
	if debug_visible:
		_rebuild_debug_rays(eye)


func _rebuild_debug_rays(eye: Vector3) -> void:
	if _debug_immediate == null:
		return
	_debug_immediate.clear_surfaces()
	if _vision_ray_ends.is_empty():
		return
	_debug_immediate.surface_begin(Mesh.PRIMITIVE_LINES, _debug_ray_material)
	for end in _vision_ray_ends:
		_debug_immediate.surface_add_vertex(eye)
		_debug_immediate.surface_add_vertex(end)
	_debug_immediate.surface_end()


func _update_alert_ui() -> void:
	if _alert_bar_fill == null or _alert_icon == null:
		return
	var clamped: float = clampf(alert, 0.0, 1.0)
	var state_changed: bool = state != _ui_last_state
	if not state_changed and absf(clamped - _ui_last_alert) < 0.002:
		return
	_ui_last_state = state
	_ui_last_alert = clamped
	var inner_width: float = Cfg.ALERT_BAR_WIDTH - 0.08
	_alert_bar_fill.scale = Vector3(maxf(clamped, 0.0001), 1.0, 1.0)
	_alert_bar_fill.position = Vector3(-inner_width * 0.5 + inner_width * clamped * 0.5, 0.0, 0.004)
	_alert_bar_fill.visible = clamped > 0.002
	if not state_changed:
		return
	var color_index: int = clampi(state, 0, Cfg.ALERT_BAR_FILL_COLORS.size() - 1)
	var fill_color: Color = Color(Cfg.ALERT_BAR_FILL_COLORS[color_index])
	var fill_material := _alert_bar_fill.material_override as StandardMaterial3D
	if fill_material != null:
		fill_material.albedo_color = fill_color
	match state:
		State.SUSPICIOUS:
			_alert_icon.text = Cfg.ALERT_ICON_TEXT_SUSPICIOUS
			_alert_icon.modulate = Cfg.ALERT_ICON_COLOR_SUSPICIOUS
		State.DISCOVERED:
			_alert_icon.text = Cfg.ALERT_ICON_TEXT_DISCOVERED
			_alert_icon.modulate = Cfg.ALERT_ICON_COLOR_DISCOVERED
		State.CHASE:
			_alert_icon.text = Cfg.ALERT_ICON_TEXT_DISCOVERED
			_alert_icon.modulate = Cfg.ALERT_ICON_COLOR_DISCOVERED
		State.SEARCH:
			_alert_icon.text = Cfg.ALERT_ICON_TEXT_SEARCH
			_alert_icon.modulate = Cfg.ALERT_ICON_COLOR_SEARCH
		State.RETURN:
			_alert_icon.text = Cfg.ALERT_ICON_TEXT_RETURN
			_alert_icon.modulate = Cfg.ALERT_ICON_COLOR_RETURN
		_:
			_alert_icon.text = Cfg.ALERT_ICON_TEXT_PATROL
			_alert_icon.modulate = Cfg.ALERT_ICON_COLOR_PATROL


# ---------------- 供关卡、HUD 与测试调用 ----------------

func set_vision_phase_offset(offset_seconds: float) -> void:
	_vision_phase = clampf(offset_seconds, 0.0, Cfg.VISION_UPDATE_INTERVAL)
	_vision_timer = _vision_phase


func set_reinforcement(value: bool) -> void:
	_reinforcement = value
	if _reinforcement_label != null:
		_reinforcement_label.visible = value


func is_reinforcement() -> bool:
	return _reinforcement


func _get_view_distance() -> float:
	return Cfg.VIEW_DISTANCE * AlertManager.get_enemy_vision_multiplier()


func refresh_vision_visuals_now() -> void:
	_force_vision_refresh = true
	_vision_timer = _vision_phase
	_refresh_vision_visuals()


func configure(start_position: Vector3, start_yaw_degrees: float, patrol_points: Array, player_node: Node3D) -> void:
	player = player_node
	_patrol_points.clear()
	for point in patrol_points:
		if point is Vector3:
			_patrol_points.append(point as Vector3)
	_facing_yaw = deg_to_rad(start_yaw_degrees)
	global_position = start_position
	velocity = Vector3.ZERO
	_patrol_index = 0
	_wait_timer = 0.0
	_investigate_active = false
	_investigate_timer = 0.0
	alert = 0.0
	state = State.PATROL
	_last_alert_value = -1.0
	_discovery_timer = 0.0
	_chase_lost_timer = 0.0
	_search_timer = 0.0
	_search_elapsed = 0.0
	_search_center = Vector3.ZERO
	_search_center_yaw = 0.0
	_search_arrived = false
	_return_target = Vector3.ZERO
	_return_patrol_index = 0
	_last_seen_position = Vector3.ZERO
	_has_last_seen = false
	_capture_timer = 0.0
	_last_capture_progress = -1.0
	_capture_done = false
	_cabinet_inspect_timer = 0.0
	_stunned = false
	_stun_timer = 0.0
	_defeated = false
	_reinforcement = false
	if _reinforcement_label != null:
		_reinforcement_label.visible = false
	capture_progress_changed.emit(0.0)
	_can_see_player = false
	_sight_query = null
	_vision_query = null
	_vision_status = "无目标"
	if not _patrol_points.is_empty():
		var first: Vector3 = _patrol_points[0]
		if Vector2(global_position.x - first.x, global_position.z - first.z).length() <= Cfg.WAYPOINT_REACH_DISTANCE:
			_patrol_index = 1 % _patrol_points.size()
	_vision_timer = _vision_phase
	_last_vision_pos = Vector3.INF
	_last_vision_yaw = _facing_yaw
	_last_vision_state = state
	_force_vision_refresh = true
	_ui_last_state = -1
	_ui_last_alert = -1.0
	if _anim_player != null:
		_anim_player.speed_scale = 1.0
	if _vision_mesh != null:
		_vision_mesh.visible = true
	if _alert_ui != null:
		_alert_ui.visible = true
	if _debug_ray_mesh != null:
		_debug_ray_mesh.visible = debug_visible
	if model != null:
		model.rotation.y = _facing_yaw
		model.rotation.z = 0.0
	reset_physics_interpolation()
	_orient_alert_ui()
	_update_alert_ui()


func teleport(world_position: Vector3, yaw_degrees: float) -> void:
	global_position = world_position
	velocity = Vector3.ZERO
	_facing_yaw = deg_to_rad(yaw_degrees)
	if model != null:
		model.rotation.y = _facing_yaw
	reset_physics_interpolation()


func set_debug_visible(enabled: bool) -> void:
	debug_visible = enabled
	if _debug_capsule != null:
		_debug_capsule.visible = enabled
	if _debug_ray_mesh != null:
		_debug_ray_mesh.visible = enabled and not _defeated and not _stunned
	if enabled:
		_vision_timer = _vision_phase
		_force_vision_refresh = true


func toggle_debug() -> void:
	set_debug_visible(not debug_visible)


func get_state_name() -> String:
	if _defeated:
		return "倒地"
	if _stunned:
		return "眩晕"
	match state:
		State.SUSPICIOUS:
			return "起疑 ?"
		State.DISCOVERED:
			return "发现 !"
		State.CHASE:
			return "追击 !"
		State.SEARCH:
			return "搜索 ?"
		State.RETURN:
			return "返回"
		_:
			return "巡逻"


func get_state_symbol() -> String:
	if _defeated:
		return "×"
	if _stunned:
		return "…"
	match state:
		State.SUSPICIOUS:
			return Cfg.ALERT_ICON_TEXT_SUSPICIOUS
		State.DISCOVERED:
			return Cfg.ALERT_ICON_TEXT_DISCOVERED
		State.CHASE:
			return Cfg.ALERT_ICON_TEXT_DISCOVERED
		State.SEARCH:
			return Cfg.ALERT_ICON_TEXT_SEARCH
		State.RETURN:
			return Cfg.ALERT_ICON_TEXT_RETURN
		_:
			return Cfg.ALERT_ICON_TEXT_PATROL


func get_alert_ratio() -> float:
	if _defeated or _stunned:
		return 0.0
	return alert


func get_alert_percent() -> int:
	return int(round(get_alert_ratio() * 100.0))


func is_discovered() -> bool:
	return not _stunned and not _defeated and state == State.DISCOVERED


func is_suspicious() -> bool:
	return not _stunned and not _defeated and state == State.SUSPICIOUS


func is_investigating() -> bool:
	return _investigate_active


func is_chasing() -> bool:
	return not _stunned and not _defeated and state == State.CHASE


func is_searching() -> bool:
	return not _stunned and not _defeated and state == State.SEARCH


func is_returning() -> bool:
	return not _stunned and not _defeated and state == State.RETURN


func is_hostile() -> bool:
	if _stunned or _defeated:
		return false
	return state == State.DISCOVERED or state == State.CHASE or state == State.SEARCH


func is_captured() -> bool:
	return _capture_done


func get_capture_progress() -> float:
	if _stunned or _defeated:
		return 0.0
	if _capture_done:
		return 1.0
	return clampf(_capture_timer / Cfg.CAPTURE_HOLD_SECONDS, 0.0, 1.0)


## 玩家被抓扣心后调用：清空本次抓取判定，玩家无敌结束后才能再次被累计抓捕。
func release_capture() -> void:
	_capture_done = false
	_capture_timer = 0.0
	if not is_equal_approx(_last_capture_progress, 0.0):
		_last_capture_progress = 0.0
		capture_progress_changed.emit(0.0)


func can_see_player() -> bool:
	return _can_see_player and not _stunned and not _defeated


func get_vision_status_text() -> String:
	return _vision_status


func get_distance_to_player() -> float:
	return _last_player_distance


func get_debug_ray_count() -> int:
	return _vision_ray_ends.size()


# ---------------- 0.4 通用受击接口（电击器 / 消音手枪 / 地雷） ----------------

func apply_hit(hit: Dictionary) -> void:
	if _defeated:
		return
	var kind := String(hit.get("kind", ""))
	if kind == "stun":
		apply_stun(float(hit.get("duration", 0.0)))
	elif kind == "down":
		_defeat()


func apply_stun(duration: float) -> void:
	if _defeated or duration <= 0.0:
		return
	_stunned = true
	_stun_timer = maxf(_stun_timer, duration)
	_can_see_player = false
	_capture_timer = 0.0
	_last_capture_progress = -1.0
	velocity = Vector3.ZERO
	_vision_status = "眩晕"
	if state != State.PATROL:
		_enter_state(State.PATROL)
	else:
		_set_alert_value(0.0)
	if _vision_mesh != null:
		_vision_mesh.visible = false
	if _debug_ray_mesh != null:
		_debug_ray_mesh.visible = false
	if _alert_ui != null:
		_alert_ui.visible = false
	if _anim_player != null:
		_anim_player.speed_scale = 0.0
	state_changed.emit(state)


func _wake_from_stun() -> void:
	_stunned = false
	_stun_timer = 0.0
	_vision_status = "无目标"
	if _anim_player != null:
		_anim_player.speed_scale = 1.0
	if _vision_mesh != null:
		_vision_mesh.visible = true
	if _alert_ui != null:
		_alert_ui.visible = true
	if _debug_ray_mesh != null:
		_debug_ray_mesh.visible = debug_visible
	_force_vision_refresh = true
	_vision_timer = _vision_phase
	_ui_last_state = -1
	_update_alert_ui()
	state_changed.emit(state)


func _defeat() -> void:
	if _defeated:
		return
	_defeated = true
	_stunned = false
	_stun_timer = 0.0
	_can_see_player = false
	_capture_timer = 0.0
	_last_capture_progress = -1.0
	velocity = Vector3.ZERO
	_investigate_active = false
	_vision_status = "倒地"
	_set_alert_value(0.0)
	if _anim_player != null:
		_anim_player.speed_scale = 0.0
	if model != null:
		model.rotation.z = 1.35
	if _vision_mesh != null:
		_vision_mesh.visible = false
	if _debug_ray_mesh != null:
		_debug_ray_mesh.visible = false
	if _alert_ui != null:
		_alert_ui.visible = false
	_force_vision_refresh = true
	_ui_last_state = -1
	state_changed.emit(state)


func is_stunned() -> bool:
	return _stunned


func is_defeated() -> bool:
	return _defeated


func get_stun_remaining() -> float:
	return _stun_timer


func get_alert_icon_text() -> String:
	return _alert_icon.text if _alert_icon != null else ""


func get_vision_mesh() -> MeshInstance3D:
	return _vision_mesh


func get_alert_ui() -> Node3D:
	return _alert_ui
