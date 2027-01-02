extends Node3D
## 固定斜 45° 正交相机跟随。
## 本节点随玩家平滑平移；Camera3D 作为子节点保持固定偏移与固定旋转。

const Cam = preload("res://config/camera_config.gd")

@export var target_path: NodePath
@export var snap_on_ready := true

@onready var camera: Camera3D = $Camera3D

var _target: Node3D
var _shake_amount := 0.0
var _shake_duration := 0.0
var _shake_time_left := 0.0
var _shake_elapsed := 0.0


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
	_update_shake(delta)
	if _target == null:
		return
	var desired := _target.global_position + Vector3.UP * Cam.TARGET_HEIGHT_OFFSET
	if Cam.FOLLOW_SMOOTHING <= 0.0:
		global_position = desired
		return
	var weight := 1.0 - exp(-Cam.FOLLOW_SMOOTHING * delta)
	global_position = global_position.lerp(desired, weight)


func add_shake(amount: float, duration: float = 0.35) -> void:
	_shake_amount = maxf(amount, 0.0)
	_shake_duration = maxf(duration, 0.01)
	_shake_time_left = _shake_duration
	_shake_elapsed = 0.0


func _update_shake(delta: float) -> void:
	if _shake_time_left <= 0.0:
		if camera.h_offset != 0.0 or camera.v_offset != 0.0:
			camera.h_offset = 0.0
			camera.v_offset = 0.0
		return
	_shake_time_left = maxf(_shake_time_left - delta, 0.0)
	_shake_elapsed += delta
	var falloff := _shake_time_left / _shake_duration
	var amplitude := _shake_amount * falloff * falloff
	camera.h_offset = sin(_shake_elapsed * 83.0) * amplitude
	camera.v_offset = cos(_shake_elapsed * 97.0) * amplitude * 0.65


func snap_to_target() -> void:
	if _target == null:
		return
	global_position = _target.global_position + Vector3.UP * Cam.TARGET_HEIGHT_OFFSET
