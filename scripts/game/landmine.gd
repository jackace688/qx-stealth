extends Node3D
## 0.4 地雷：玩家踩到或被石子击中时爆炸。
## 效果：炸晕范围内玩家（2 秒）/敌人（3.5 秒，可被电击器或手枪补刀）、
## 发出大范围噪音引敌、通缉 +1 星；红色 LED 周期性闪烁作为可见预警。
## 爆炸闪光由关卡复用特效播放（避免运行时新建网格/材质引发首炸卡顿与生硬切换）。

signal exploded(world_position: Vector3, player_hit: bool)

const HazardCfg = preload("res://config/hazard_config.gd")
const CartCfg = preload("res://config/cart_config.gd")

var _triggered := false
var _time := 0.0
var _arm_delay := 0.35
var _trigger_radius := HazardCfg.LANDMINE_TRIGGER_RADIUS
var _blast_radius := HazardCfg.LANDMINE_BLAST_RADIUS
var _player: Node3D
var _led_material: StandardMaterial3D
var _blink_on := false
var _defusing := false
var _defuse_elapsed := 0.0
var _defuse_anchor := Vector3.ZERO


func configure(data: Dictionary) -> void:
	_trigger_radius = float(data.get("trigger_radius", _trigger_radius))
	_blast_radius = float(data.get("blast_radius", _blast_radius))


func _ready() -> void:
	add_to_group("landmine")
	_player = get_tree().get_first_node_in_group("player") as Node3D
	_build_visual()
	set_process(true)


func _process(delta: float) -> void:
	if _triggered:
		return
	_time += delta
	var blink_on: bool = fmod(_time, HazardCfg.LANDMINE_BLINK_PERIOD) < 0.16
	if blink_on == _blink_on:
		return
	_blink_on = blink_on
	if _led_material != null:
		_led_material.emission_energy_multiplier = 4.2 if blink_on else 0.45


func _physics_process(delta: float) -> void:
	if _triggered:
		return
	_arm_delay -= delta
	if _arm_delay > 0.0:
		return
	if not _defusing and _player != null and is_instance_valid(_player):
		if _flat_distance(_player.global_position) <= _trigger_radius:
			if not (_player.has_method("is_hidden") and bool(_player.call("is_hidden"))):
				_detonate()
				return
	for node in get_tree().get_nodes_in_group("stone_projectile"):
		if node == null or not is_instance_valid(node) or not node is Node3D:
			continue
		if not node.has_method("is_flying") or not bool(node.call("is_flying")):
			continue
		var stone := node as Node3D
		if _flat_distance(stone.global_position) <= HazardCfg.LANDMINE_STONE_TRIGGER_RADIUS:
			_detonate()
			return
	for node in get_tree().get_nodes_in_group("push_cart"):
		if node == null or not is_instance_valid(node) or not node is Node3D:
			continue
		if not node.has_method("is_moving") or not bool(node.call("is_moving")):
			continue
		var cart := node as Node3D
		if _flat_distance(cart.global_position) <= CartCfg.LANDMINE_TRIGGER_RADIUS:
			_detonate("cart")
			return


func trigger(cause: String = "script") -> void:
	if _triggered:
		return
	_detonate(cause)


func is_triggered() -> bool:
	return _triggered


func get_trigger_radius() -> float:
	return _trigger_radius


func get_blast_radius() -> float:
	return _blast_radius


func is_defusing() -> bool:
	return _defusing


func get_defuse_progress() -> float:
	if not _defusing:
		return 0.0
	return clampf(_defuse_elapsed / maxf(HazardCfg.LANDMINE_DEFUSE_SECONDS, 0.01), 0.0, 1.0)


func begin_defuse(anchor_position: Vector3) -> bool:
	if _triggered or _defusing:
		return false
	_defusing = true
	_defuse_elapsed = 0.0
	_defuse_anchor = Vector3(anchor_position.x, 0.0, anchor_position.z)
	return true


func cancel_defuse() -> void:
	_defusing = false
	_defuse_elapsed = 0.0


## 拆雷中：玩家移动/离开会打断，1 秒后完成并返回 "done"，由关卡移除本节点。
func update_defuse(delta: float, player_position: Vector3) -> String:
	if not _defusing:
		return "idle"
	if _triggered:
		_defusing = false
		return "cancel"
	var anchor_diff := Vector2(player_position.x - _defuse_anchor.x, player_position.z - _defuse_anchor.z).length()
	if anchor_diff > HazardCfg.LANDMINE_DEFUSE_ANCHOR_TOLERANCE or _flat_distance(player_position) > HazardCfg.LANDMINE_DEFUSE_CANCEL_DISTANCE:
		cancel_defuse()
		return "cancel"
	_defuse_elapsed += delta
	if _defuse_elapsed >= HazardCfg.LANDMINE_DEFUSE_SECONDS:
		_defusing = false
		_defuse_elapsed = 0.0
		_triggered = true
		set_physics_process(false)
		set_process(false)
		visible = false
		return "done"
	return "progress"


func _flat_distance(point: Vector3) -> float:
	var diff := Vector2(point.x - global_position.x, point.z - global_position.z)
	return diff.length()


func _detonate(cause: String = "landmine") -> void:
	if _triggered:
		return
	_defusing = false
	_triggered = true
	set_physics_process(false)
	set_process(false)
	var blast_center := global_position
	visible = false

	var hit_player := false
	if _player != null and is_instance_valid(_player):
		if _flat_distance(_player.global_position) <= _blast_radius:
			if not (_player.has_method("is_hidden") and bool(_player.call("is_hidden"))):
				hit_player = HitReceiver.deliver(_player, {
					"kind": "stun",
					"duration": HazardCfg.LANDMINE_PLAYER_STUN_SECONDS,
					"source": cause,
					"origin": blast_center,
				})

	for enemy in get_tree().get_nodes_in_group("enemy"):
		if enemy == null or not is_instance_valid(enemy):
			continue
		if not enemy is Node3D:
			continue
		var enemy_node := enemy as Node3D
		if _flat_distance(enemy_node.global_position) <= _blast_radius:
			HitReceiver.deliver(enemy_node, {
				"kind": "stun",
				"duration": HazardCfg.LANDMINE_ENEMY_STUN_SECONDS,
				"source": cause,
				"origin": blast_center,
			})

	SoundEvents.emit_noise(blast_center, HazardCfg.LANDMINE_NOISE_RADIUS, self)
	AlertManager.add_wanted_stars(HazardCfg.LANDMINE_WANTED_STARS, blast_center)
	exploded.emit(blast_center, hit_player)
	queue_free()


func _build_visual() -> void:
	var base_material := StandardMaterial3D.new()
	base_material.albedo_color = HazardCfg.LANDMINE_BODY_COLOR
	base_material.roughness = 0.72
	base_material.metallic = 0.35

	var base_mesh := MeshInstance3D.new()
	base_mesh.name = "Base"
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.34
	cylinder.bottom_radius = 0.4
	cylinder.height = 0.09
	cylinder.radial_segments = 12
	cylinder.rings = 1
	base_mesh.mesh = cylinder
	base_mesh.material_override = base_material
	base_mesh.position = Vector3(0.0, 0.045, 0.0)
	add_child(base_mesh)

	var ring := MeshInstance3D.new()
	ring.name = "Ring"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.40
	torus.outer_radius = 0.48
	torus.rings = 16
	torus.ring_segments = 4
	ring.mesh = torus
	var ring_material := StandardMaterial3D.new()
	ring_material.albedo_color = Color(0.34, 0.37, 0.45, 1.0)
	ring_material.roughness = 0.65
	ring.material_override = ring_material
	ring.position = Vector3(0.0, 0.05, 0.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)

	_led_material = StandardMaterial3D.new()
	_led_material.albedo_color = HazardCfg.LANDMINE_LED_COLOR.darkened(0.2)
	_led_material.emission_enabled = true
	_led_material.emission = HazardCfg.LANDMINE_LED_COLOR
	_led_material.emission_energy_multiplier = 3.8

	var led := MeshInstance3D.new()
	led.name = "Led"
	var led_mesh := SphereMesh.new()
	led_mesh.radius = 0.075
	led_mesh.height = 0.13
	led_mesh.radial_segments = 8
	led_mesh.rings = 4
	led.mesh = led_mesh
	led.material_override = _led_material
	led.position = Vector3(0.0, 0.15, 0.0)
	led.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(led)
