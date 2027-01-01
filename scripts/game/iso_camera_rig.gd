extends Node3D
## 固定斜 45° 正交相机跟随。
## 本节点随玩家平滑平移；Camera3D 作为子节点保持固定偏移与固定旋转。

const Cam = preload("res://config/camera_config.gd")

@export var target_path: NodePath
@export var snap_on_ready := true

@onready var camera: Camera3D = $Camera3D

var _target: Node3D


func _ready() -> void:
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = Cam.ORTHO_SIZE
	camera.near = Cam.NEAR
	camera.far = Cam.FAR
	camera.position = Cam.OFFSET
	camera.rotation_degrees = Cam.ROTATION_DEGREES
	camera.current = true
	if not target_path.is_empty():
		_target = get_node_or_null(target_path) as Node3D
	if snap_on_ready:
		snap_to_target()


func _process(delta: float) -> void:
	if _target == null:
		return
	var desired := _target.global_position + Vector3.UP * Cam.TARGET_HEIGHT_OFFSET
	if Cam.FOLLOW_SMOOTHING <= 0.0:
		global_position = desired
		return
	var weight := 1.0 - exp(-Cam.FOLLOW_SMOOTHING * delta)
	global_position = global_position.lerp(desired, weight)


func snap_to_target() -> void:
	if _target == null:
		return
	global_position = _target.global_position + Vector3.UP * Cam.TARGET_HEIGHT_OFFSET
