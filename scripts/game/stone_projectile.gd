extends Node3D
## 0.2 石子抛射物：从玩家朝面朝方向抛出，抛物线飞行，落地时通过 SoundEvents 发出噪音引开敌人。
## 飞行速度/距离/噪音半径/弧高来自 config/stealth_config.gd。

signal landed(world_position: Vector3)

const Stealth = preload("res://config/stealth_config.gd")

## 正在飞行/已落地的石子列表：地雷直接遍历它，避免每帧对整棵场景树做组查询和数组分配。
static var active_projectiles: Array[Node3D] = []
static var _shared_mesh: SphereMesh
static var _shared_material: StandardMaterial3D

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
	active_projectiles.append(self)
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = "StoneMesh"
	if _shared_mesh == null:
		_shared_mesh = SphereMesh.new()
		_shared_mesh.radius = 0.12
		_shared_mesh.height = 0.22
		_shared_mesh.radial_segments = 8
		_shared_mesh.rings = 4
		_shared_material = StandardMaterial3D.new()
		_shared_material.albedo_color = Stealth.STONE_COLOR
		_shared_material.roughness = 0.9
	mesh_instance.mesh = _shared_mesh
	mesh_instance.material_override = _shared_material
	add_child(mesh_instance)


func _exit_tree() -> void:
	active_projectiles.erase(self)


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
	landed.emit(global_position)
	queue_free()
