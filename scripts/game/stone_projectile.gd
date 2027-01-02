extends Node3D
## 0.2 石子抛射物：从玩家朝面朝方向抛出，抛物线飞行，落地时通过 SoundEvents 发出噪音引开敌人。
## 飞行速度/距离/噪音半径/弧高来自 config/stealth_config.gd。

signal landed(world_position: Vector3)

const Stealth = preload("res://config/stealth_config.gd")

var _start := Vector3.ZERO
var _target := Vector3.ZERO
var _elapsed := 0.0
var _duration := 0.5
var _fired := false


func launch(from: Vector3, to: Vector3) -> void:
	_start = from
	_target = to
	global_position = from
	var flat := Vector2(to.x - from.x, to.z - from.z).length()
	_duration = clampf(flat / maxf(Stealth.STONE_THROW_SPEED, 0.1), 0.12, 1.5)
	_elapsed = 0.0
	_fired = true


func _ready() -> void:
	add_to_group("stone_projectile")
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = "StoneMesh"
	var sphere := SphereMesh.new()
	sphere.radius = 0.12
	sphere.height = 0.22
	sphere.radial_segments = 8
	sphere.rings = 4
	mesh_instance.mesh = sphere
	var material := StandardMaterial3D.new()
	material.albedo_color = Stealth.STONE_COLOR
	material.roughness = 0.9
	mesh_instance.material_override = material
	add_child(mesh_instance)


func is_flying() -> bool:
	return _fired


func _process(delta: float) -> void:
	if not _fired:
		return
	_elapsed += delta
	var t: float = clampf(_elapsed / _duration, 0.0, 1.0)
	var pos := _start.lerp(_target, t)
	pos.y = lerpf(_start.y, _target.y, t) + sin(t * PI) * Stealth.STONE_ARC_HEIGHT
	global_position = pos
	if t >= 1.0:
		_land()


func _land() -> void:
	_fired = false
	SoundEvents.emit_noise(Vector3(global_position.x, global_position.y, global_position.z), Stealth.STONE_NOISE_RADIUS, self)
	_spawn_impact_ring()
	landed.emit(global_position)
	queue_free()


func _spawn_impact_ring() -> void:
	var parent := get_parent()
	if parent == null:
		return
	var ring := MeshInstance3D.new()
	ring.name = "StoneImpactRing"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.25
	torus.outer_radius = 0.32
	torus.rings = 24
	torus.ring_segments = 6
	ring.mesh = torus
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(0.55, 0.9, 1.0, 0.85)
	material.no_depth_test = true
	ring.material_override = material
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position = Vector3(global_position.x, 0.07, global_position.z)
	ring.scale = Vector3(0.6, 1.0, 0.6)
	parent.add_child(ring)
	var tween := ring.create_tween()
	tween.set_parallel(true)
	tween.tween_property(ring, "scale", Vector3(3.2, 1.0, 3.2), 0.65)
	tween.tween_property(material, "albedo_color", Color(0.55, 0.9, 1.0, 0.0), 0.65)
	tween.chain().tween_callback(ring.queue_free)
