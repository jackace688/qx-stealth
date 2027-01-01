extends CharacterBody3D
## 阶段 3 敌人：路点巡逻、距离+角度+射线视线、警觉条（巡逻 → 起疑 ? → 发现 !）、
## 地面视野扇形、脚步噪音调查、头顶警觉条与 F3 调试射线/胶囊。
## 数值全部来自 res://config/enemy_config.gd；阶段 3 暂不实现追击、搜索、返回与抓捕。

signal alert_changed(alert: float)
signal state_changed(state: int)

enum State { PATROL, SUSPICIOUS, DISCOVERED }

const Cfg = preload("res://config/enemy_config.gd")
const CameraCfg = preload("res://config/camera_config.gd")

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

var _anim_player: AnimationPlayer = null
var _current_anim := ""
var _vision_timer := 0.0
var _vision_mesh: MeshInstance3D = null
var _vision_array_mesh: ArrayMesh = null
var _debug_ray_mesh: MeshInstance3D = null
var _debug_immediate: ImmediateMesh = null
var _debug_ray_material: StandardMaterial3D = null
var _debug_capsule: MeshInstance3D = null
var _vision_ray_ends: PackedVector3Array = PackedVector3Array()

var _alert_ui: Node3D = null
var _alert_bar_fill: MeshInstance3D = null
var _alert_icon: Label3D = null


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
	if player == null or not is_instance_valid(player):
		player = _find_player()
	_can_see_player = _check_vision()
	_update_alert(delta)
	_update_state()
	_update_movement(delta)
	_update_animation()
	_vision_timer -= delta
	if _vision_timer <= 0.0:
		_vision_timer = Cfg.VISION_UPDATE_INTERVAL
		_rebuild_vision_visuals()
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
	_vision_array_mesh = ArrayMesh.new()
	_vision_mesh.mesh = _vision_array_mesh
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.disable_receive_shadows = true
	_vision_mesh.material_override = material
	add_child(_vision_mesh)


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
	if _last_player_distance > Cfg.VIEW_DISTANCE:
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
	var exclude: Array[RID] = [get_rid()]
	if Cfg.VIEW_EXCLUDE_PLAYER and player is CollisionObject3D:
		exclude.append((player as CollisionObject3D).get_rid())
	var query := PhysicsRayQueryParameters3D.create(eye, target, Cfg.VIEW_COLLISION_MASK, exclude)
	var hit: Dictionary = space.intersect_ray(query)
	if hit.is_empty():
		_vision_status = "可见"
		return true
	_vision_status = "遮挡"
	return false


func _is_player_crouching() -> bool:
	if player == null or not is_instance_valid(player) or not player.has_method("get_move_mode_name"):
		return false
	return String(player.call("get_move_mode_name")) == "蹲下"


func _update_alert(delta: float) -> void:
	if _can_see_player and player != null and is_instance_valid(player):
		var t: float = clampf(inverse_lerp(Cfg.VIEW_NEAR_DISTANCE, Cfg.VIEW_DISTANCE, _last_player_distance), 0.0, 1.0)
		var fill_time: float = lerpf(Cfg.ALERT_FILL_TIME_NEAR, Cfg.ALERT_FILL_TIME_FAR, t)
		var rise_rate: float = 1.0 / maxf(fill_time, 0.001)
		if _is_player_crouching():
			rise_rate *= Cfg.CROUCH_ALERT_MULTIPLIER
		alert = minf(1.0, alert + rise_rate * delta)
	else:
		alert = maxf(0.0, alert - Cfg.ALERT_DECAY_PER_SECOND * delta)

	if not is_equal_approx(alert, _last_alert_value):
		_last_alert_value = alert
		alert_changed.emit(alert)

	if _investigate_active:
		_investigate_timer -= delta
		if _investigate_timer <= 0.0:
			_investigate_active = false


func _update_state() -> void:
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
			if alert < Cfg.DISCOVERED_EXIT_THRESHOLD:
				new_state = State.SUSPICIOUS
	if new_state != state:
		state = new_state
		_vision_timer = 0.0
		state_changed.emit(state)


func _on_noise_emitted(noise_position: Vector3, radius: float, source: Node) -> void:
	if source == self:
		return
	if state == State.DISCOVERED:
		return
	var flat := Vector3(noise_position.x - global_position.x, 0.0, noise_position.z - global_position.z)
	if flat.length() > radius:
		return
	_investigate_active = true
	_investigate_position = Vector3(noise_position.x, global_position.y, noise_position.z)
	_investigate_timer = Cfg.NOISE_INVESTIGATE_SECONDS
	var raised: float = minf(Cfg.NOISE_ALERT_CAP, alert + Cfg.NOISE_ALERT_GAIN)
	alert = maxf(alert, raised)
	if not is_equal_approx(alert, _last_alert_value):
		_last_alert_value = alert
		alert_changed.emit(alert)


# ---------------- 移动与动画 ----------------

func _yaw_to(target_position: Vector3) -> float:
	var flat := Vector3(target_position.x - global_position.x, 0.0, target_position.z - global_position.z)
	if flat.length_squared() < 0.0001:
		return _facing_yaw
	return atan2(flat.x, flat.z)


func _update_movement(delta: float) -> void:
	var desired_dir := Vector3.ZERO
	var move_speed := 0.0
	var target_facing := _facing_yaw

	if state == State.DISCOVERED:
		if player != null and is_instance_valid(player):
			target_facing = _yaw_to(player.global_position)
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

	var target_velocity := desired_dir * move_speed
	var accel: float = Cfg.MOVE_ACCELERATION if target_velocity.length_squared() > 0.0001 else Cfg.MOVE_DECELERATION
	velocity.x = move_toward(velocity.x, target_velocity.x, accel * delta)
	velocity.z = move_toward(velocity.z, target_velocity.z, accel * delta)
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= Cfg.GRAVITY * delta
	move_and_slide()


func _update_animation() -> void:
	if _anim_player == null:
		return
	var moving := Vector2(velocity.x, velocity.z).length() > 0.15
	var anim_name: String = Cfg.ANIM_WALK if moving else Cfg.ANIM_IDLE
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
		_:
			return Cfg.VISION_COLOR_PATROL


func _rebuild_vision_visuals() -> void:
	if _vision_array_mesh == null:
		return
	var space: PhysicsDirectSpaceState3D = null
	if is_inside_tree():
		space = get_world_3d().direct_space_state
	var center := Vector3(global_position.x, Cfg.VISION_PLANE_HEIGHT, global_position.z)
	var eye := global_position + Vector3(0.0, Cfg.VIEW_EYE_HEIGHT, 0.0)
	var half_angle: float = deg_to_rad(Cfg.VIEW_HALF_ANGLE_DEGREES)
	var exclude: Array[RID] = [get_rid()]
	if Cfg.VIEW_EXCLUDE_PLAYER and player != null and is_instance_valid(player) and player is CollisionObject3D:
		exclude.append((player as CollisionObject3D).get_rid())

	var ray_count: int = Cfg.VISION_RAYS
	var points: PackedVector3Array = PackedVector3Array()
	_vision_ray_ends.clear()
	for i in range(ray_count + 1):
		var fraction: float = float(i) / float(ray_count)
		var angle: float = _facing_yaw - half_angle + 2.0 * half_angle * fraction
		var dir := Vector3(sin(angle), 0.0, cos(angle))
		var full_end := Vector3(center.x + dir.x * Cfg.VIEW_DISTANCE, Cfg.VISION_PLANE_HEIGHT, center.z + dir.z * Cfg.VIEW_DISTANCE)
		var end := full_end
		if space != null:
			var query := PhysicsRayQueryParameters3D.create(eye, full_end, Cfg.VIEW_COLLISION_MASK, exclude)
			var hit: Dictionary = space.intersect_ray(query)
			if not hit.is_empty():
				var hit_pos: Vector3 = hit["position"]
				var dx: float = hit_pos.x - center.x
				var dz: float = hit_pos.z - center.z
				var hit_dist: float = clampf(dx * dir.x + dz * dir.z, 0.05, Cfg.VIEW_DISTANCE)
				end = Vector3(center.x + dir.x * hit_dist, Cfg.VISION_PLANE_HEIGHT, center.z + dir.z * hit_dist)
		points.append(end)
		_vision_ray_ends.append(end)

	var base_color := _get_vision_color()
	var center_color := Color(base_color.r, base_color.g, base_color.b, base_color.a)
	var edge_color := Color(base_color.r, base_color.g, base_color.b, base_color.a * Cfg.VISION_EDGE_ALPHA_FACTOR)
	var vertices: PackedVector3Array = PackedVector3Array()
	var colors: PackedColorArray = PackedColorArray()
	for i in range(ray_count):
		vertices.append(center)
		vertices.append(points[i])
		vertices.append(points[i + 1])
		colors.append(center_color)
		colors.append(edge_color)
		colors.append(edge_color)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	_vision_array_mesh.clear_surfaces()
	if not vertices.is_empty():
		_vision_array_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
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
	var inner_width: float = Cfg.ALERT_BAR_WIDTH - 0.08
	_alert_bar_fill.scale = Vector3(maxf(clamped, 0.0001), 1.0, 1.0)
	_alert_bar_fill.position = Vector3(-inner_width * 0.5 + inner_width * clamped * 0.5, 0.0, 0.004)
	_alert_bar_fill.visible = clamped > 0.002
	var color_index: int = clampi(state, 0, 2)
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
		_:
			_alert_icon.text = Cfg.ALERT_ICON_TEXT_PATROL
			_alert_icon.modulate = Cfg.ALERT_ICON_COLOR_PATROL


# ---------------- 供关卡、HUD 与测试调用 ----------------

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
	_can_see_player = false
	_vision_status = "无目标"
	if not _patrol_points.is_empty():
		var first: Vector3 = _patrol_points[0]
		if Vector2(global_position.x - first.x, global_position.z - first.z).length() <= Cfg.WAYPOINT_REACH_DISTANCE:
			_patrol_index = 1 % _patrol_points.size()
	_vision_timer = 0.0
	if model != null:
		model.rotation.y = _facing_yaw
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
		_debug_ray_mesh.visible = enabled
	if enabled:
		_vision_timer = 0.0


func toggle_debug() -> void:
	set_debug_visible(not debug_visible)


func get_state_name() -> String:
	match state:
		State.SUSPICIOUS:
			return "起疑 ?"
		State.DISCOVERED:
			return "发现 !"
		_:
			return "巡逻"


func get_state_symbol() -> String:
	match state:
		State.SUSPICIOUS:
			return Cfg.ALERT_ICON_TEXT_SUSPICIOUS
		State.DISCOVERED:
			return Cfg.ALERT_ICON_TEXT_DISCOVERED
		_:
			return Cfg.ALERT_ICON_TEXT_PATROL


func get_alert_ratio() -> float:
	return alert


func get_alert_percent() -> int:
	return int(round(alert * 100.0))


func is_discovered() -> bool:
	return state == State.DISCOVERED


func is_suspicious() -> bool:
	return state == State.SUSPICIOUS


func is_investigating() -> bool:
	return _investigate_active


func can_see_player() -> bool:
	return _can_see_player


func get_vision_status_text() -> String:
	return _vision_status


func get_distance_to_player() -> float:
	return _last_player_distance


func get_debug_ray_count() -> int:
	return _vision_ray_ends.size()


func get_alert_icon_text() -> String:
	return _alert_icon.text if _alert_icon != null else ""


func get_vision_mesh() -> MeshInstance3D:
	return _vision_mesh


func get_alert_ui() -> Node3D:
	return _alert_ui
