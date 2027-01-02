extends CharacterBody3D
## 玩家：俯视对齐移动、蹲下/奔跑模式、墙体碰撞、动画切换、调试碰撞体；
## 0.2 增加躲藏柜藏身与石子数量/投掷冷却。数值来自 movement_config.gd 与 stealth_config.gd。

signal move_mode_changed(mode: int)
signal animation_state_changed(state: String)
signal hidden_changed(hidden: bool)
signal stones_changed(count: int)
signal interact_requested
signal throw_requested
signal stamina_changed(value: float, maximum: float)
signal stunned_changed(stunned: bool)
signal equipment_changed
signal taser_used(target: Node3D, from_position: Vector3, to_position: Vector3)
signal pistol_fired(from_position: Vector3, to_position: Vector3)
signal health_changed(health_half: int, max_half: int)
signal medkits_changed(small_count: int, large_count: int)
signal healing_changed(active: bool)
signal inventory_changed
signal inventory_item_used(item_id: String)

enum MoveMode { STAND, CROUCH, SPRINT }

const Cfg = preload("res://config/movement_config.gd")
const InputSetup = preload("res://scripts/core/input_setup.gd")
const Stealth = preload("res://config/stealth_config.gd")
const EquipmentCfg = preload("res://config/equipment_config.gd")
const HealthCfg = preload("res://config/health_config.gd")
const InventoryCfg = preload("res://config/inventory_config.gd")
const WEAPON_MESH_NAMES := ["Knife_Offhand", "1H_Crossbow", "2H_Crossbow", "Knife", "Throwable"]

@export var initial_facing_yaw_degrees := 180.0

@onready var model: Node3D = $Model
@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var debug_shape: MeshInstance3D = $DebugShape

var move_mode: int = MoveMode.STAND
var input_enabled := true
var joystick_input := Vector2.ZERO
var move_dir := Vector3.ZERO
var stones := 0
var stamina := Cfg.STAMINA_MAX
var taser_charges := EquipmentCfg.TASER_START_CHARGES
var has_pistol := false
var pistol_ammo := 0
var selected_item := 0
## 0.5 可视化背包：最多 5 格，每格 {"id": String, "count": int}，同类型道具叠加。
var _inventory: Array[Dictionary] = []


var _anim_player: AnimationPlayer
var _current_anim_name := ""
var _current_anim_state := "idle"
var _moving := false
var _debug_capsule: MeshInstance3D
var _noise_timer := 0.0
var _hidden := false
var _hiding_cabinet: Node = null
var _throw_cooldown := 0.0
var _debug_visible := false
var _stamina_regen_delay := 0.0
var _stunned := false
var _stun_timer := 0.0
var _taser_cooldown := 0.0
var _pistol_cooldown := 0.0
var _health_half: int = HealthCfg.MAX_HEALTH_HALVES
var _invulnerable_left := 0.0
var _invuln_blink_timer := 0.0
var _heal_buffer := 0.0
var _heal_accum := 0.0
var _heal_rate := 0.5
var _healing := false


func _ready() -> void:
	InputSetup.ensure_actions()
	add_to_group("player")
	stones = Stealth.STARTING_STONES
	stamina = Cfg.STAMINA_MAX
	taser_charges = EquipmentCfg.TASER_START_CHARGES
	_health_half = HealthCfg.MAX_HEALTH_HALVES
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
	if event.is_action_pressed("use_small_medkit"):
		use_small_medkit()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("use_large_medkit"):
		use_large_medkit()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("interact"):
		if _hidden or (input_enabled and not _stunned):
			interact_requested.emit()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("throw_stone"):
		if not _hidden and input_enabled and not _stunned and stones > 0 and _throw_cooldown <= 0.0:
			throw_requested.emit()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("use_taser"):
		_try_use_taser()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("fire_pistol"):
		_try_fire_pistol()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("select_item_1"):
		select_item(0)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("select_item_2"):
		select_item(1)
		get_viewport().set_input_as_handled()
		return
	if _hidden:
		return
	if _stunned:
		return
	if event.is_action_pressed("crouch_toggle"):
		toggle_crouch()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("sprint_toggle"):
		toggle_sprint()
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	_throw_cooldown = maxf(0.0, _throw_cooldown - delta)
	_taser_cooldown = maxf(0.0, _taser_cooldown - delta)
	_pistol_cooldown = maxf(0.0, _pistol_cooldown - delta)
	_update_health_state(delta)
	if _stunned:
		_stun_timer = maxf(0.0, _stun_timer - delta)
		if _stun_timer <= 0.0:
			_stunned = false
			stunned_changed.emit(false)
		velocity = Vector3.ZERO
		move_dir = Vector3.ZERO
		_moving = false
		_update_stamina(delta)
		_update_animation(false)
		return
	if _hidden:
		velocity = Vector3.ZERO
		move_dir = Vector3.ZERO
		_moving = false
		_update_stamina(delta)
		return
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
	_update_stamina(delta)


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


## 0.4 体力条：奔跑消耗，停止奔跑一段时间后恢复；耗尽自动退出奔跑。
func _update_stamina(delta: float) -> void:
	var draining := _moving and move_mode == MoveMode.SPRINT and input_enabled
	if draining:
		var before := stamina
		stamina = maxf(0.0, stamina - Cfg.STAMINA_DRAIN_PER_SECOND * delta)
		_stamina_regen_delay = Cfg.STAMINA_REGEN_DELAY
		if not is_equal_approx(before, stamina):
			stamina_changed.emit(stamina, Cfg.STAMINA_MAX)
		if stamina <= 0.0 and move_mode == MoveMode.SPRINT:
			_set_move_mode(MoveMode.STAND)
		return
	if _stamina_regen_delay > 0.0:
		_stamina_regen_delay = maxf(0.0, _stamina_regen_delay - delta)
		return
	if stamina >= Cfg.STAMINA_MAX:
		return
	var multiplier := 1.0
	if not _moving:
		multiplier = Cfg.STAMINA_IDLE_REGEN_MULTIPLIER
	elif move_mode == MoveMode.CROUCH:
		multiplier = Cfg.STAMINA_CROUCH_REGEN_MULTIPLIER
	var before_regen := stamina
	stamina = minf(Cfg.STAMINA_MAX, stamina + Cfg.STAMINA_REGEN_PER_SECOND * multiplier * delta)
	if not is_equal_approx(before_regen, stamina):
		stamina_changed.emit(stamina, Cfg.STAMINA_MAX)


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
	if _hidden or _stunned:
		return
	_set_move_mode(MoveMode.STAND if move_mode == MoveMode.CROUCH else MoveMode.CROUCH)


func toggle_sprint() -> void:
	if _hidden or _stunned:
		return
	_set_move_mode(MoveMode.STAND if move_mode == MoveMode.SPRINT else MoveMode.SPRINT)


func _set_move_mode(new_mode: int) -> void:
	if move_mode == new_mode:
		return
	if new_mode == MoveMode.SPRINT and stamina < Cfg.STAMINA_SPRINT_MIN:
		return
	move_mode = new_mode
	move_mode_changed.emit(move_mode)
	_update_animation(false)


func set_joystick_input(value: Vector2) -> void:
	joystick_input = value.limit_length(1.0)


func clear_joystick_input() -> void:
	joystick_input = Vector2.ZERO


func set_debug_visible(enabled: bool) -> void:
	_debug_visible = enabled
	if debug_shape == null:
		return
	debug_shape.visible = enabled and not _hidden


func place_at(world_position: Vector3, yaw_degrees: float) -> void:
	global_position = world_position
	velocity = Vector3.ZERO
	_stunned = false
	_stun_timer = 0.0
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


# ---- 0.4 体力、受击与武器 ----

func get_stamina() -> float:
	return stamina


func get_stamina_max() -> float:
	return Cfg.STAMINA_MAX


func get_stamina_ratio() -> float:
	return clampf(stamina / Cfg.STAMINA_MAX, 0.0, 1.0)


func is_stunned() -> bool:
	return _stunned


func apply_stun(duration: float) -> void:
	if duration <= 0.0 or _hidden:
		return
	_stunned = true
	_stun_timer = maxf(_stun_timer, duration)
	if move_mode == MoveMode.SPRINT:
		_set_move_mode(MoveMode.STAND)
	joystick_input = Vector2.ZERO
	velocity = Vector3.ZERO
	_moving = false
	stunned_changed.emit(true)
	_update_animation(false)


func apply_hit(hit: Dictionary) -> void:
	if not input_enabled or _hidden:
		return
	var kind := String(hit.get("kind", ""))
	if kind == "stun":
		apply_stun(float(hit.get("duration", 0.0)))


func _update_health_state(delta: float) -> void:
	if _invulnerable_left > 0.0:
		_invulnerable_left = maxf(0.0, _invulnerable_left - delta)
		_invuln_blink_timer += delta
		if not _hidden:
			var blink_step := int(floor(_invuln_blink_timer / HealthCfg.INVULNERABILITY_BLINK_INTERVAL))
			model.visible = blink_step % 2 == 0
		if _invulnerable_left <= 0.0:
			_invuln_blink_timer = 0.0
			if not _hidden:
				model.visible = true
	if _healing:
		if _health_half >= HealthCfg.MAX_HEALTH_HALVES:
			_stop_healing()
			return
		var heal_step := _heal_rate * delta
		_heal_buffer = maxf(0.0, _heal_buffer - heal_step)
		_heal_accum += heal_step
		while _heal_accum >= 1.0 and _health_half < HealthCfg.MAX_HEALTH_HALVES:
			_heal_accum -= 1.0
			_health_half += 1
			health_changed.emit(_health_half, HealthCfg.MAX_HEALTH_HALVES)
		if _health_half >= HealthCfg.MAX_HEALTH_HALVES or _heal_buffer <= 0.0001:
			_stop_healing()


func _stop_healing() -> void:
	var was_healing := _healing
	_healing = false
	_heal_buffer = 0.0
	_heal_accum = 0.0
	if was_healing:
		healing_changed.emit(false)


func get_health_halves() -> int:
	return _health_half


func get_max_health_halves() -> int:
	return HealthCfg.MAX_HEALTH_HALVES


func get_health_ratio() -> float:
	return clampf(float(_health_half) / float(HealthCfg.MAX_HEALTH_HALVES), 0.0, 1.0)


func is_invulnerable() -> bool:
	return _invulnerable_left > 0.0


func get_invulnerability_remaining() -> float:
	return maxf(_invulnerable_left, 0.0)


func is_healing() -> bool:
	return _healing


func get_healing_remaining() -> float:
	return _heal_buffer


func can_take_capture_damage() -> bool:
	return input_enabled and _invulnerable_left <= 0.0 and _health_half > 0


## 被敌人抓住时扣 1 颗心并进入 0.8 秒无敌；返回是否实际扣血。
func take_capture_damage() -> bool:
	if not can_take_capture_damage():
		return false
	return apply_damage(HealthCfg.CAPTURE_DAMAGE_HALVES) > 0


## 通用环境/受击扣血：扣指定半心数并进入 0.8 秒无敌；返回实际扣除的半心数。
## 地雷/被抓/火焰区/毒气区等伤害都走这里，重复扣血会被无敌帧挡住。
func apply_damage(halves: int) -> int:
	if halves <= 0 or _invulnerable_left > 0.0 or _health_half <= 0:
		return 0
	var lost: int = mini(halves, _health_half)
	if lost <= 0:
		return 0
	_health_half -= lost
	_invulnerable_left = HealthCfg.INVULNERABILITY_SECONDS
	_invuln_blink_timer = 0.0
	health_changed.emit(_health_half, HealthCfg.MAX_HEALTH_HALVES)
	return lost


func heal_halves(amount: int) -> int:
	if amount <= 0 or _health_half >= HealthCfg.MAX_HEALTH_HALVES:
		return 0
	var healed := mini(amount, HealthCfg.MAX_HEALTH_HALVES - _health_half)
	if healed <= 0:
		return 0
	_health_half += healed
	health_changed.emit(_health_half, HealthCfg.MAX_HEALTH_HALVES)
	return healed


func get_small_medkit_count() -> int:
	return get_inventory_item_count(InventoryCfg.ITEM_SMALL_MEDKIT)


func get_large_medkit_count() -> int:
	return get_inventory_item_count(InventoryCfg.ITEM_LARGE_MEDKIT)


func can_use_medkit() -> bool:
	return input_enabled and not _stunned and _health_half < HealthCfg.MAX_HEALTH_HALVES


func use_small_medkit() -> bool:
	return use_inventory_item(InventoryCfg.ITEM_SMALL_MEDKIT)


func use_large_medkit() -> bool:
	return use_inventory_item(InventoryCfg.ITEM_LARGE_MEDKIT)


func get_inventory_slots() -> Array:
	var result: Array = []
	for slot in _inventory:
		if String(slot.get("id", "")) == "":
			continue
		result.append({"id": String(slot.get("id", "")), "count": int(slot.get("count", 0))})
	return result


func get_inventory_slot_count() -> int:
	return InventoryCfg.SLOT_COUNT


func get_inventory_item_count(item_id: String) -> int:
	for slot in _inventory:
		if String(slot.get("id", "")) == item_id:
			return int(slot.get("count", 0))
	return 0


func get_inventory_item_at(index: int) -> Dictionary:
	if index < 0 or index >= _inventory.size():
		return {}
	return _inventory[index] as Dictionary


func _emit_inventory_changed() -> void:
	medkits_changed.emit(get_small_medkit_count(), get_large_medkit_count())
	inventory_changed.emit()


func add_inventory_item(item_id: String, amount: int = 1) -> bool:
	if amount <= 0 or not InventoryCfg.has_item(item_id):
		return false
	for slot in _inventory:
		if String(slot.get("id", "")) == item_id:
			slot["count"] = int(slot.get("count", 0)) + amount
			_emit_inventory_changed()
			return true
	if _inventory.size() >= InventoryCfg.SLOT_COUNT:
		return false
	_inventory.append({"id": item_id, "count": amount})
	_emit_inventory_changed()
	return true


func remove_inventory_item(item_id: String, amount: int = 1) -> bool:
	if amount <= 0:
		return false
	for i in range(_inventory.size()):
		var slot: Dictionary = _inventory[i]
		if String(slot.get("id", "")) != item_id:
			continue
		var count: int = int(slot.get("count", 0))
		if count < amount:
			return false
		if count == amount:
			_inventory.remove_at(i)
		else:
			slot["count"] = count - amount
		_emit_inventory_changed()
		return true
	return false


## 使用背包中指定道具（目前只有即时回血类药包；后续可在 InventoryCfg 增加 use_action）。
func use_inventory_item(item_id: String) -> bool:
	if not InventoryCfg.has_item(item_id):
		return false
	if get_inventory_item_count(item_id) <= 0 or not can_use_medkit():
		return false
	var info: Dictionary = InventoryCfg.get_item(item_id)
	if String(info.get("use_action", "")) != "heal":
		return false
	if heal_halves(int(info.get("heal_halves", 0))) <= 0:
		return false
	if not remove_inventory_item(item_id, 1):
		return false
	inventory_item_used.emit(item_id)
	return true


func use_inventory_slot(index: int) -> bool:
	if index < 0 or index >= _inventory.size():
		return false
	return use_inventory_item(String(_inventory[index].get("id", "")))


## 物资柜掉落的药包：小/大药包存入背包；中药包立即开始 6 秒持续恢复（不被打断）。
func add_medkit(kind: String, amount: int = 1) -> bool:
	if amount <= 0:
		return false
	match kind:
		HealthCfg.MEDKIT_KIND_SMALL:
			return add_inventory_item(InventoryCfg.ITEM_SMALL_MEDKIT, amount)
		HealthCfg.MEDKIT_KIND_LARGE:
			return add_inventory_item(InventoryCfg.ITEM_LARGE_MEDKIT, amount)
		HealthCfg.MEDKIT_KIND_MEDIUM:
			if _health_half >= HealthCfg.MAX_HEALTH_HALVES:
				return false
			var info: Dictionary = HealthCfg.get_medkit_info(HealthCfg.MEDKIT_KIND_MEDIUM)
			var halves := float(info.get("heal_halves", 3))
			var seconds := maxf(float(info.get("heal_seconds", 6.0)), 0.01)
			_heal_rate = halves / seconds
			_heal_buffer += halves
			if not _healing:
				_healing = true
				healing_changed.emit(true)
			return true
	return false


func get_taser_charges() -> int:
	return taser_charges


func get_pistol_ammo() -> int:
	return pistol_ammo


func give_pistol() -> bool:
	if has_pistol:
		return false
	has_pistol = true
	pistol_ammo = EquipmentCfg.PISTOL_PICKUP_AMMO
	equipment_changed.emit()
	return true


func add_pistol_ammo(amount: int) -> int:
	if amount <= 0:
		return 0
	var added := clampi(pistol_ammo + amount, 0, EquipmentCfg.PISTOL_MAX_AMMO) - pistol_ammo
	if added > 0:
		pistol_ammo += added
		equipment_changed.emit()
	return added


func select_item(index: int) -> void:
	var clamped: int = clampi(index, 0, 1)
	if selected_item == clamped:
		return
	selected_item = clamped
	equipment_changed.emit()


func get_selected_item_name() -> String:
	if selected_item == 1 and has_pistol:
		return "消音手枪"
	return "电击器"


func use_taser() -> void:
	_try_use_taser()


func fire_pistol() -> void:
	_try_fire_pistol()


func _try_use_taser() -> void:
	if _hidden or _stunned or not input_enabled:
		return
	if _taser_cooldown > 0.0 or taser_charges <= 0:
		return
	var target := _find_enemy_in_front(EquipmentCfg.TASER_RANGE)
	if target == null:
		return
	_taser_cooldown = EquipmentCfg.TASER_COOLDOWN
	taser_charges -= 1
	var origin := global_position + Vector3(0.0, 1.0, 0.0)
	var target_point := target.global_position + Vector3(0.0, 1.0, 0.0)
	HitReceiver.deliver(target, {
		"kind": "stun",
		"duration": EquipmentCfg.TASER_STUN_SECONDS,
		"source": "taser",
		"origin": global_position,
	})
	SoundEvents.emit_noise(global_position, EquipmentCfg.TASER_NOISE_RADIUS, self)
	taser_used.emit(target, origin, target_point)
	equipment_changed.emit()


func _try_fire_pistol() -> void:
	if _hidden or _stunned or not input_enabled:
		return
	if not has_pistol or pistol_ammo <= 0 or _pistol_cooldown > 0.0:
		return
	var target := _find_enemy_in_front(EquipmentCfg.PISTOL_RANGE)
	if target == null:
		return
	_pistol_cooldown = EquipmentCfg.PISTOL_COOLDOWN
	pistol_ammo -= 1
	var origin := global_position + Vector3(0.0, 1.15, 0.0)
	var target_point := target.global_position + Vector3(0.0, 1.1, 0.0)
	HitReceiver.deliver(target, {
		"kind": "down",
		"source": "pistol",
		"origin": global_position,
	})
	SoundEvents.emit_noise(global_position, EquipmentCfg.PISTOL_NOISE_RADIUS, self)
	AlertManager.add_wanted_stars(EquipmentCfg.PISTOL_WANTED_STARS, global_position)
	pistol_fired.emit(origin, target_point)
	equipment_changed.emit()


func _find_enemy_in_front(max_range: float) -> Node3D:
	var facing := get_facing_direction()
	var best: Node3D = null
	var best_distance := max_range + 0.001
	for node in get_tree().get_nodes_in_group("enemy"):
		if node == null or not is_instance_valid(node) or not node is Node3D:
			continue
		var enemy := node as Node3D
		if enemy.has_method("is_defeated") and bool(enemy.call("is_defeated")):
			continue
		var to_enemy := enemy.global_position - global_position
		to_enemy.y = 0.0
		var distance := to_enemy.length()
		if distance > max_range or distance > best_distance or distance < 0.05:
			continue
		var dir := to_enemy / distance
		if facing.dot(dir) < 0.55:
			continue
		if not _has_clear_shot(enemy):
			continue
		best = enemy
		best_distance = distance
	return best


func _has_clear_shot(enemy: Node3D) -> bool:
	if not is_inside_tree() or get_world_3d() == null:
		return true
	var from_point := global_position + Vector3(0.0, 1.0, 0.0)
	var to_point := enemy.global_position + Vector3(0.0, 1.0, 0.0)
	var query := PhysicsRayQueryParameters3D.create(from_point, to_point, Cfg.COLLISION_MASK, [self])
	var result := get_world_3d().direct_space_state.intersect_ray(query)
	if result.is_empty():
		return true
	var collider: Variant = result.get("collider")
	return collider == enemy


# ---- 0.2 躲藏与石子 ----

func enter_hiding(cabinet: Node) -> void:
	if _hidden or cabinet == null or _stunned:
		return
	_hidden = true
	_hiding_cabinet = cabinet
	velocity = Vector3.ZERO
	move_dir = Vector3.ZERO
	joystick_input = Vector2.ZERO
	_moving = false
	if cabinet.has_method("get_hide_position"):
		global_position = cabinet.call("get_hide_position")
	model.visible = false
	debug_shape.visible = false
	collision_shape.set_deferred("disabled", true)
	hidden_changed.emit(true)


func exit_hiding(exit_position: Vector3) -> void:
	if not _hidden:
		return
	_hidden = false
	_hiding_cabinet = null
	global_position = exit_position
	velocity = Vector3.ZERO
	model.visible = true
	debug_shape.visible = _debug_visible
	collision_shape.set_deferred("disabled", false)
	hidden_changed.emit(false)
	_update_animation(true)


func is_hidden() -> bool:
	return _hidden


func get_hiding_cabinet() -> Node:
	return _hiding_cabinet


func get_stones() -> int:
	return stones


func can_carry_more_stones() -> bool:
	return stones < Stealth.MAX_STONES


func add_stones(amount: int) -> int:
	var added := clampi(stones + amount, 0, Stealth.MAX_STONES) - stones
	if added > 0:
		stones += added
		stones_changed.emit(stones)
	return added


## 成功消耗一颗石子并开始投掷冷却；由关卡脚本在收到 throw_requested 后调用。
func consume_stone() -> bool:
	if stones <= 0 or _throw_cooldown > 0.0:
		return false
	stones -= 1
	_throw_cooldown = Stealth.STONE_THROW_COOLDOWN
	stones_changed.emit(stones)
	return true


func get_facing_direction() -> Vector3:
	var yaw := model.rotation.y if model != null else 0.0
	return Vector3(sin(yaw), 0.0, cos(yaw))


func get_throw_origin() -> Vector3:
	return global_position + Vector3(0.0, Stealth.STONE_THROW_START_HEIGHT, 0.0) + get_facing_direction() * 0.45


func get_throw_target() -> Vector3:
	var target := global_position + get_facing_direction() * Stealth.STONE_THROW_RANGE
	target.y = Stealth.STONE_DETECT_HEIGHT
	return target
