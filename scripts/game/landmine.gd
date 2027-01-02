extends Node3D
## 0.4 地雷：玩家踩到或被石子击中时爆炸。
## 效果：炸晕范围内玩家（2 秒）/敌人（3.5 秒，可被电击器或手枪补刀）、
## 发出大范围噪音引敌、通缉 +1 星；红色 LED 周期性闪烁作为可见预警（音效留到 0.5）。

signal exploded(world_position: Vector3, player_hit: bool)

const HazardCfg = preload("res://config/hazard_config.gd")

var _triggered := false
var _time := 0.0
var _arm_delay := 0.35
var _trigger_radius := HazardCfg.LANDMINE_TRIGGER_RADIUS
var _blast_radius := HazardCfg.LANDMINE_BLAST_RADIUS
var _player: Node3D
var _led_material: StandardMaterial3D
var _led_light: OmniLight3D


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
	if _led_material != null:
		_led_material.emission_energy_multiplier = 4.2 if blink_on else 0.45
	if _led_light != null:
		_led_light.light_energy = 1.7 if blink_on else 0.22


func _physics_process(delta: float) -> void:
	if _triggered:
		return
	_arm_delay -= delta
	if _arm_delay > 0.0:
		return
	if _player != null and is_instance_valid(_player):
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


func _flat_distance(point: Vector3) -> float:
	var diff := Vector2(point.x - global_position.x, point.z - global_position.z)
	return diff.length()


func _detonate(cause: String = "landmine") -> void:
	if _triggered:
		return
	_triggered = true
	set_physics_process(false)
	set_process(false)
	var blast_center := global_position
	visible = false
	_spawn_flash(blast_center)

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


func _spawn_flash(center: Vector3) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var flash := Node3D.new()
	flash.name = "LandmineFlash"
	parent.add_child(flash)
	flash.global_position = center

	var light := OmniLight3D.new()
	light.name = "FlashLight"
	light.light_color = HazardCfg.LANDMINE_FLASH_COLOR
	light.light_energy = 7.0
	light.omni_range = _blast_radius * 2.3
	light.omni_attenuation = 1.4
	light.shadow_enabled = false
	light.position = Vector3(0.0, 0.8, 0.0)
	flash.add_child(light)

	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = "FlashMesh"
	var sphere := SphereMesh.new()
	sphere.radius = 0.25
	sphere.height = 0.5
	sphere.radial_segments = 8
	sphere.rings = 4
	mesh_instance.mesh = sphere
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(1.0, 0.55, 0.2, 0.52)
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh_instance.material_override = material
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh_instance.position = Vector3(0.0, 0.35, 0.0)
	flash.add_child(mesh_instance)

	var tween: Tween = flash.create_tween()
	tween.set_parallel(true)
	tween.tween_property(mesh_instance, "scale", Vector3.ONE * (_blast_radius * 1.15), 0.3)
	tween.tween_property(light, "light_energy", 0.0, 0.34)
	tween.tween_property(material, "albedo_color", Color(1.0, 0.55, 0.2, 0.0), 0.3)
	tween.chain().tween_callback(flash.queue_free)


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

	_led_light = OmniLight3D.new()
	_led_light.name = "LedLight"
	_led_light.light_color = HazardCfg.LANDMINE_LED_COLOR
	_led_light.light_energy = 0.9
	_led_light.omni_range = 2.2
	_led_light.omni_attenuation = 1.6
	_led_light.shadow_enabled = false
	_led_light.position = Vector3(0.0, 0.4, 0.0)
	add_child(_led_light)
