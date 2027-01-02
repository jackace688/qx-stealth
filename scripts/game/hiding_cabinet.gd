extends StaticBody3D
## 0.2 躲藏柜：低多边形柜体 + 可交互提示。玩家按交互键藏在里面，
## 敌人视线无法发现；搜索状态下敌人靠近柜子检查会把玩家揪出来。
## 尺寸/颜色/检查距离等数值来自 config/stealth_config.gd。

signal player_hidden_changed(hidden: bool)

const Stealth = preload("res://config/stealth_config.gd")
const FONT_PATH := "res://assets/fonts/NotoSansSC-Subset.otf"
const TEX_WALL_PANEL := preload("res://assets/textures/wall_panel.png")
const TEX_METAL_DOOR := preload("res://assets/textures/metal_door.png")
const TEX_METAL_DRUM := preload("res://assets/textures/metal_drum.png")

var exit_offset := Vector3(1.3, 0.0, 0.0)

var _occupied := false
var _body_material: StandardMaterial3D
var _door_material: StandardMaterial3D
var _handle_material: StandardMaterial3D
var _ring_material: StandardMaterial3D
var _ring: MeshInstance3D


func configure(data: Dictionary) -> void:
	var configured: Variant = data.get("exit_offset", exit_offset)
	if configured is Vector3:
		exit_offset = configured as Vector3


func _ready() -> void:
	collision_layer = 1
	collision_mask = 1
	add_to_group("hiding_cabinets")
	_build()


func _build() -> void:
	var size: Vector3 = Stealth.CABINET_SIZE
	_body_material = _make_material(Color(0.86, 0.88, 0.92, 1.0), 0.68, TEX_METAL_DRUM, 0.75, 0.22)
	_door_material = _make_material(Color(0.90, 0.92, 0.96, 1.0), 0.58, TEX_METAL_DOOR, 0.9, 0.28)
	_handle_material = _make_material(Color(0.82, 0.68, 0.40, 1.0), 0.38, TEX_METAL_DRUM, 2.2, 0.55)
	_ring_material = _make_emissive_material(Stealth.CABINET_DEBUG_COLOR, 1.4)

	var body_mesh := MeshInstance3D.new()
	body_mesh.name = "Body"
	var box := BoxMesh.new()
	box.size = size
	body_mesh.mesh = box
	body_mesh.material_override = _body_material
	body_mesh.position = Vector3(0.0, size.y * 0.5, 0.0)
	add_child(body_mesh)

	var top_cap := MeshInstance3D.new()
	top_cap.name = "TopCap"
	var cap_mesh := BoxMesh.new()
	cap_mesh.size = Vector3(size.x + 0.08, 0.1, size.z + 0.08)
	top_cap.mesh = cap_mesh
	top_cap.material_override = _make_material(Color(0.55, 0.57, 0.62, 1.0), 0.72)
	top_cap.position = Vector3(0.0, size.y + 0.05, 0.0)
	add_child(top_cap)

	# 前后两扇门（分缝 + 把手），朝向 -Z 的一面作为交互正面。
	for side in [-1.0, 1.0]:
		for horizontal in [-1.0, 1.0]:
			var door := MeshInstance3D.new()
			door.name = "Door_%s_%s" % ["Front" if side < 0.0 else "Back", "L" if horizontal < 0.0 else "R"]
			var door_mesh := BoxMesh.new()
			door_mesh.size = Vector3(size.x * 0.42, size.y * 0.82, 0.06)
			door.mesh = door_mesh
			door.material_override = _door_material
			door.position = Vector3(horizontal * size.x * 0.225, size.y * 0.5, side * (size.z * 0.5 + 0.025))
			add_child(door)

			var handle := MeshInstance3D.new()
			handle.name = "Handle_%s_%s" % ["Front" if side < 0.0 else "Back", "L" if horizontal < 0.0 else "R"]
			var handle_mesh := BoxMesh.new()
			handle_mesh.size = Vector3(0.08, 0.22, 0.09)
			handle.mesh = handle_mesh
			handle.material_override = _handle_material
			handle.position = Vector3(horizontal * 0.06, size.y * 0.52, side * (size.z * 0.5 + 0.075))
			add_child(handle)

	var ring := MeshInstance3D.new()
	_ring = ring
	ring.name = "InteractRing"
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.72
	ring_mesh.outer_radius = 0.8
	ring_mesh.rings = 24
	ring_mesh.ring_segments = 6
	ring.mesh = ring_mesh
	ring.material_override = _ring_material
	ring.position = Vector3(0.0, 0.045, 0.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)

	var label := Label3D.new()
	label.name = "Label"
	label.text = "躲藏柜"
	label.font = load(FONT_PATH) as Font
	label.font_size = 64
	label.pixel_size = 0.0048
	label.position = Vector3(0.0, size.y + 0.34, 0.0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.modulate = Stealth.CABINET_LABEL_COLOR
	add_child(label)

	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = shape
	collision.position = Vector3(0.0, size.y * 0.5, 0.0)
	add_child(collision)


func set_occupied(occupied: bool) -> void:
	if _occupied == occupied:
		return
	_occupied = occupied
	if _ring != null:
		_ring.visible = not occupied
	player_hidden_changed.emit(occupied)


func is_occupied() -> bool:
	return _occupied


func get_hide_position() -> Vector3:
	return global_position + Vector3(0.0, 0.02, 0.0)


func get_exit_position() -> Vector3:
	return global_position + exit_offset + Vector3(0.0, 0.02, 0.0)


func _make_material(
	color: Color,
	roughness: float,
	texture: Texture2D = null,
	uv_scale: float = 1.0,
	metallic: float = 0.0
) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	if texture != null:
		material.albedo_texture = texture
		material.uv1_triplanar = true
		material.uv1_world_triplanar = true
		material.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return material


func _make_emissive_material(color: Color, energy: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color.darkened(0.4)
	material.roughness = 0.4
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	return material
