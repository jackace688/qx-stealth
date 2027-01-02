extends CharacterBody3D
## 0.5 可互动手推车：按住互动键推，松手滑行；撞敌眩晕 5 秒、压雷引爆、滚动噪音引敌。
## 使用独立碰撞层 4：玩家碰撞掩码包含 4 因此能顶住车，敌人视线射线只用层 1，因此车不挡视线。

signal hit_enemy(enemy: Node)

const CartCfg = preload("res://config/cart_config.gd")
const CART_SCENE = preload("res://assets/models/environment/cart.glb")
const WOOD_TEXTURE = preload("res://assets/textures/crate_wood.png")
const METAL_TEXTURE = preload("res://assets/textures/metal_drum.png")

var _model: Node3D
var _push_requested := false
var _push_dir := Vector3.FORWARD
var _has_push_dir := false
var _push_speed_override := -1.0
var _noise_timer := 0.0
var _hit_cooldowns: Dictionary = {}
var _initialized := false


func _ready() -> void:
	add_to_group("push_cart")
	collision_layer = 4
	collision_mask = 1
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var shape_node := CollisionShape3D.new()
	shape_node.name = "Collision"
	var shape := BoxShape3D.new()
	shape.size = CartCfg.BODY_SIZE
	shape_node.shape = shape
	shape_node.position = Vector3(
		0.0,
		CartCfg.BODY_BOTTOM_OFFSET + CartCfg.BODY_SIZE.y * 0.5,
		0.0
	)
	add_child(shape_node)
	if _model == null:
		_model = CART_SCENE.instantiate() as Node3D
		_model.name = "Model"
		add_child(_model)
		_apply_model_materials(_model)
	_initialized = true
	set_physics_process(true)


func set_push_input(active: bool, direction: Vector3, target_speed: float = -1.0) -> void:
	if not _initialized:
		return
	_push_requested = active
	if active:
		var flat := Vector3(direction.x, 0.0, direction.z)
		if flat.length_squared() > 0.0001:
			_push_dir = flat.normalized()
			_has_push_dir = true
		else:
			_has_push_dir = false
		_push_speed_override = target_speed
	else:
		_has_push_dir = false
		_push_speed_override = -1.0


func stop_pushing() -> void:
	_push_requested = false
	_has_push_dir = false
	_push_speed_override = -1.0


func is_being_pushed() -> bool:
	return _push_requested


func is_moving() -> bool:
	return velocity.length() > CartCfg.NOISE_MIN_SPEED


func get_speed() -> float:
	return velocity.length()


## 手推车车体视为无敌：不接收爆炸/伤害，被地雷引爆后不会消失或变形。
func is_invincible() -> bool:
	return true


func apply_hit(_hit: Dictionary) -> void:
	return


func _physics_process(delta: float) -> void:
	if not _initialized:
		return
	if _push_requested and _has_push_dir:
		var move_speed: float = CartCfg.PUSH_SPEED
		if _push_speed_override > 0.0:
			move_speed = maxf(_push_speed_override, CartCfg.PUSH_SPEED)
		var target_velocity: Vector3 = _push_dir * move_speed
		velocity = velocity.move_toward(target_velocity, CartCfg.PUSH_ACCELERATION * delta)
	else:
		velocity = velocity.move_toward(Vector3.ZERO, CartCfg.SLIDE_DECELERATION * delta)
	velocity.y = 0.0
	if velocity.length() < 0.03:
		velocity = Vector3.ZERO
	var speed: float = velocity.length()
	if speed > 0.001:
		var flat_dir := Vector3(velocity.x, 0.0, velocity.z).normalized()
		if _model != null and flat_dir.length_squared() > 0.0001:
			_model.rotation.y = atan2(flat_dir.x, flat_dir.z)
		var speed_before: float = speed
		move_and_slide()
		if is_on_wall():
			if speed_before >= CartCfg.WALL_CRASH_MIN_SPEED:
				SoundEvents.emit_noise(global_position + Vector3(0.0, 0.5, 0.0), CartCfg.NOISE_RADIUS, self)
				AudioManager.play_sfx("stone_land")
			velocity = Vector3.ZERO
			_push_requested = false
	if velocity.length() > 0.001:
		_noise_timer -= delta
		if velocity.length() >= CartCfg.NOISE_MIN_SPEED and _noise_timer <= 0.0:
			_noise_timer = CartCfg.NOISE_INTERVAL
			SoundEvents.emit_noise(global_position + Vector3(0.0, 0.5, 0.0), CartCfg.NOISE_RADIUS, self)
	else:
		_noise_timer = 0.0
	_check_enemy_hits()


func _check_enemy_hits() -> void:
	if velocity.length() < CartCfg.HIT_MIN_SPEED:
		return
	var now_ms: int = Time.get_ticks_msec()
	for enemy in get_tree().get_nodes_in_group("enemy"):
		if enemy == null or not is_instance_valid(enemy) or not enemy is Node3D:
			continue
		if enemy.has_method("is_stunned") and bool(enemy.call("is_stunned")):
			continue
		if enemy.has_method("is_defeated") and bool(enemy.call("is_defeated")):
			continue
		var enemy_node := enemy as Node3D
		var dx: float = enemy_node.global_position.x - global_position.x
		var dz: float = enemy_node.global_position.z - global_position.z
		if dx * dx + dz * dz > CartCfg.HIT_RADIUS * CartCfg.HIT_RADIUS:
			continue
		var enemy_id: int = enemy_node.get_instance_id()
		if int(_hit_cooldowns.get(enemy_id, 0)) > now_ms:
			continue
		_hit_cooldowns[enemy_id] = now_ms + int(CartCfg.HIT_COOLDOWN * 1000.0)
		HitReceiver.deliver(enemy_node, {
			"kind": "stun",
			"duration": CartCfg.ENEMY_STUN_SECONDS,
			"source": "cart",
			"origin": global_position,
		})
		hit_enemy.emit(enemy_node)
		velocity *= 0.85


func _apply_model_materials(node: Node) -> void:
	var metal := _make_material(METAL_TEXTURE, Color(0.48, 0.50, 0.56, 1.0), 0.35, 0.55, 1.15)
	var wood := _make_material(WOOD_TEXTURE, Color(0.92, 0.86, 0.76, 1.0), 0.0, 0.82, 0.95)
	for child in node.get_children():
		if child is MeshInstance3D:
			var mesh_node := child as MeshInstance3D
			var node_name: String = String(mesh_node.name).to_lower()
			mesh_node.material_override = wood if node_name.contains("wood") else metal
		_apply_model_materials(child)


func _make_material(
	texture: Texture2D,
	color: Color,
	metallic: float,
	roughness: float,
	uv_scale: float
) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.albedo_texture = texture
	material.metallic = metallic
	material.roughness = roughness
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return material
