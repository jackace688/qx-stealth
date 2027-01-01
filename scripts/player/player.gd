extends CharacterBody3D
## 阶段 2 玩家：俯视对齐移动、蹲下/奔跑模式、墙体碰撞、动画切换、调试碰撞体。
## 速度、噪音、碰撞体与动画名全部来自 res://config/movement_config.gd。

signal move_mode_changed(mode: int)
signal animation_state_changed(state: String)

enum MoveMode { STAND, CROUCH, SPRINT }

const Cfg = preload("res://config/movement_config.gd")
const InputSetup = preload("res://scripts/core/input_setup.gd")
const WEAPON_MESH_NAMES := ["Knife_Offhand", "1H_Crossbow", "2H_Crossbow", "Knife", "Throwable"]

@export var initial_facing_yaw_degrees := 180.0

@onready var model: Node3D = $Model
@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var debug_shape: MeshInstance3D = $DebugShape

var move_mode: int = MoveMode.STAND
var input_enabled := true
var joystick_input := Vector2.ZERO
var move_dir := Vector3.ZERO


var _anim_player: AnimationPlayer
var _current_anim_name := ""
var _current_anim_state := "idle"
var _moving := false
var _debug_capsule: MeshInstance3D
var _noise_timer := 0.0


func _ready() -> void:
	InputSetup.ensure_actions()
	add_to_group("player")
	collision_layer = Cfg.COLLISION_LAYER
	collision_mask = Cfg.COLLISION_MASK
	floor_snap_length = 0.2
	floor_max_angle = deg_to_rad(46.0)
	_setup_collision()
	_setup_model()
	_setup_animation_library()
	_hide_weapon_meshes()
	_setup_debug_shape()
	model.rotation.y = deg_to_rad(initial_facing_yaw_degrees)
	_update_animation(true)
	set_debug_visible(false)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("crouch_toggle"):
		toggle_crouch()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("sprint_toggle"):
		toggle_sprint()
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	var input_vec := _read_move_input()
	var world_dir := _screen_to_world(input_vec)
	move_dir = world_dir
	_moving = world_dir.length() > 0.05 and input_enabled

	var target_velocity := world_dir * _get_speed()
	var accel := Cfg.ACCELERATION if world_dir.length() > 0.01 else Cfg.DECELERATION
	velocity.x = move_toward(velocity.x, target_velocity.x, accel * delta)
	velocity.z = move_toward(velocity.z, target_velocity.z, accel * delta)
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= Cfg.GRAVITY * delta
	move_and_slide()

	if world_dir.length() > 0.01:
		var target_yaw := atan2(world_dir.x, world_dir.z)
		model.rotation.y = lerp_angle(model.rotation.y, target_yaw, clampf(Cfg.TURN_SPEED * delta, 0.0, 1.0))
	_update_animation(false)
	_update_noise_emission(delta)


## 摇杆/触屏输入优先；没有摇杆输入时读取键盘方向。
func _read_move_input() -> Vector2:
	if not input_enabled:
		return Vector2.ZERO
	if joystick_input.length() > 0.08:
		return joystick_input.limit_length(1.0)
	return Input.get_vector("move_left", "move_right", "move_up", "move_down", 0.2)


## 把屏幕方向（x 右、y 下）转换成地面世界方向，并与当前相机对齐。
func _screen_to_world(screen_input: Vector2) -> Vector3:
	if screen_input.length() < 0.001:
		return Vector3.ZERO
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var right := Vector3.RIGHT
	var forward := Vector3.FORWARD
	if cam != null:
		var basis := cam.global_transform.basis
		var flat_right := Vector3(basis.x.x, 0.0, basis.x.z)
		var flat_forward := Vector3(-basis.z.x, 0.0, -basis.z.z)
		if flat_right.length() > 0.001:
			right = flat_right.normalized()
		if flat_forward.length() > 0.001:
			forward = flat_forward.normalized()
	var world_dir := right * screen_input.x + forward * (-screen_input.y)
	return world_dir.limit_length(1.0)


func _get_speed() -> float:
	match move_mode:
		MoveMode.CROUCH:
			return Cfg.CROUCH_SPEED
		MoveMode.SPRINT:
			return Cfg.SPRINT_SPEED
		_:
			return Cfg.WALK_SPEED


func _get_noise_radius() -> float:
	if not _moving:
		return 0.0
	match move_mode:
		MoveMode.CROUCH:
			return Cfg.CROUCH_NOISE_RADIUS
		MoveMode.SPRINT:
			return Cfg.SPRINT_NOISE_RADIUS
		_:
			return Cfg.WALK_NOISE_RADIUS


## 移动时按固定间隔通过统一声音事件总线发出脚步噪音（奔跑半径最大）。
func _update_noise_emission(delta: float) -> void:
	var radius := _get_noise_radius()
	if radius <= 0.0:
		_noise_timer = 0.0
		return
	_noise_timer -= delta
	if _noise_timer > 0.0:
		return
	_noise_timer = Cfg.NOISE_EMIT_INTERVAL
	SoundEvents.emit_noise(global_position, radius, self)


func _update_animation(force: bool) -> void:
	var anim_name := Cfg.ANIM_IDLE
	var state := "idle"
	match move_mode:
		MoveMode.CROUCH:
			if _moving:
				anim_name = Cfg.ANIM_CROUCH_WALK
				state = "crouch_walk"
			else:
				anim_name = Cfg.ANIM_CROUCH_IDLE
				state = "crouch_idle"
		MoveMode.SPRINT:
			if _moving:
				anim_name = Cfg.ANIM_RUN
				state = "run"
		_:
			if _moving:
				anim_name = Cfg.ANIM_WALK
				state = "walk"

	if state != _current_anim_state:
		_current_anim_state = state
		animation_state_changed.emit(state)
	if force or anim_name != _current_anim_name:
		_play_animation(anim_name)


func _play_animation(anim_name: String) -> void:
	if _anim_player == null:
		return
	if not _anim_player.has_animation(anim_name):
		push_warning("动画缺失：" + anim_name)
		return
	_current_anim_name = anim_name
	_anim_player.play(anim_name, Cfg.ANIM_BLEND_TIME)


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
		push_error("角色模型缺少 AnimationPlayer")
		return
	_anim_player = players[0] as AnimationPlayer
	var library := load(Cfg.ANIMATION_LIBRARY_PATH) as AnimationLibrary
	if library == null:
		push_error("无法加载玩家动画库：" + Cfg.ANIMATION_LIBRARY_PATH)
		return
	if _anim_player.has_animation_library(Cfg.ANIM_LIBRARY_NAME):
		_anim_player.remove_animation_library(Cfg.ANIM_LIBRARY_NAME)
	var err := _anim_player.add_animation_library(Cfg.ANIM_LIBRARY_NAME, library)
	if err != OK:
		push_error("注册玩家动画库失败：%d" % err)


func _hide_weapon_meshes() -> void:
	for mesh_name in WEAPON_MESH_NAMES:
		var node := model.find_child(mesh_name, true, false)
		if node is MeshInstance3D:
			(node as MeshInstance3D).visible = false


func _setup_debug_shape() -> void:
	_debug_capsule = debug_shape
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


# ---- 供 HUD、虚拟摇杆与测试调用 ----

func toggle_crouch() -> void:
	_set_move_mode(MoveMode.STAND if move_mode == MoveMode.CROUCH else MoveMode.CROUCH)


func toggle_sprint() -> void:
	_set_move_mode(MoveMode.STAND if move_mode == MoveMode.SPRINT else MoveMode.SPRINT)


func _set_move_mode(new_mode: int) -> void:
	if move_mode == new_mode:
		return
	move_mode = new_mode
	move_mode_changed.emit(move_mode)
	_update_animation(false)


func set_joystick_input(value: Vector2) -> void:
	joystick_input = value.limit_length(1.0)


func clear_joystick_input() -> void:
	joystick_input = Vector2.ZERO


func set_debug_visible(enabled: bool) -> void:
	if debug_shape == null:
		return
	debug_shape.visible = enabled


func place_at(world_position: Vector3, yaw_degrees: float) -> void:
	global_position = world_position
	velocity = Vector3.ZERO
	model.rotation.y = deg_to_rad(yaw_degrees)
	reset_physics_interpolation()


func get_move_mode_name() -> String:
	match move_mode:
		MoveMode.CROUCH:
			return "蹲下"
		MoveMode.SPRINT:
			return "奔跑"
		_:
			return "站立"


func get_animation_state_name() -> String:
	match _current_anim_state:
		"walk":
			return "行走"
		"run":
			return "奔跑"
		"crouch_idle":
			return "蹲下待机"
		"crouch_walk":
			return "蹲行"
		_:
			return "待机"


func get_current_animation_name() -> String:
	return _current_anim_name


func get_noise_radius() -> float:
	return _get_noise_radius()


func is_moving() -> bool:
	return _moving
