extends StaticBody3D
## 0.5 物资柜：靠近按互动键搜索约 1.4 秒，有概率掉出药包。
## 搜索过程中玩家离开或移动会中断；每个物资柜只能搜索一次。

signal search_finished(dropped: bool)

const HealthCfg = preload("res://config/health_config.gd")
const FONT_PATH := "res://assets/fonts/NotoSansSC-Subset.otf"
const TEX_METAL_DOOR := preload("res://assets/textures/metal_door.png")
const TEX_METAL_DRUM := preload("res://assets/textures/metal_drum.png")

var drop_offset := HealthCfg.SUPPLY_CABINET_DROP_EXIT_OFFSET

var _searched := false
var _searching := false
var _search_timer := 0.0
var _search_anchor := Vector3.ZERO
var _rng := RandomNumberGenerator.new()
var _ring: MeshInstance3D
var _ring_material: StandardMaterial3D
var _label: Label3D


func configure(data: Dictionary) -> void:
	var configured: Variant = data.get("drop_offset", drop_offset)
	if configured is Vector3:
		drop_offset = configured as Vector3


func _ready() -> void:
	collision_layer = 1
	collision_mask = 1
	add_to_group("supply_cabinets")
	_rng.randomize()
	_build()


func _build() -> void:
	var size: Vector3 = HealthCfg.SUPPLY_CABINET_SIZE
	var body_material := _make_material(Color(0.54, 0.66, 0.56, 1.0), 0.72, TEX_METAL_DRUM, 0.85, 0.20)
	var door_material := _make_material(Color(0.62, 0.74, 0.64, 1.0), 0.56, TEX_METAL_DOOR, 1.0, 0.25)
	var handle_material := _make_material(Color(0.86, 0.76, 0.48, 1.0), 0.36, TEX_METAL_DRUM, 2.1, 0.55)
	_ring_material = _make_emissive_material(HealthCfg.SUPPLY_CABINET_RING_COLOR, 1.3)

	var body_mesh := MeshInstance3D.new()
	body_mesh.name = "Body"
	var box := BoxMesh.new()
	box.size = size
	body_mesh.mesh = box
	body_mesh.material_override = body_material
	body_mesh.position = Vector3(0.0, size.y * 0.5, 0.0)
	add_child(body_mesh)

	var top_cap := MeshInstance3D.new()
	top_cap.name = "TopCap"
	var cap_mesh := BoxMesh.new()
	cap_mesh.size = Vector3(size.x + 0.08, 0.1, size.z + 0.08)
	top_cap.mesh = cap_mesh
	top_cap.material_override = _make_material(Color(0.36, 0.44, 0.38, 1.0), 0.7)
	top_cap.position = Vector3(0.0, size.y + 0.05, 0.0)
	add_child(top_cap)

	for side in [-1.0, 1.0]:
		for horizontal in [-1.0, 1.0]:
			var door := MeshInstance3D.new()
			door.name = "Door_%s_%s" % ["Front" if side < 0.0 else "Back", "L" if horizontal < 0.0 else "R"]
			var door_mesh := BoxMesh.new()
			door_mesh.size = Vector3(size.x * 0.42, size.y * 0.82, 0.06)
			door.mesh = door_mesh
			door.material_override = door_material
			door.position = Vector3(horizontal * size.x * 0.225, size.y * 0.5, side * (size.z * 0.5 + 0.025))
			add_child(door)

			var handle := MeshInstance3D.new()
			handle.name = "Handle_%s_%s" % ["Front" if side < 0.0 else "Back", "L" if horizontal < 0.0 else "R"]
			var handle_mesh := BoxMesh.new()
			handle_mesh.size = Vector3(0.08, 0.22, 0.09)
			handle.mesh = handle_mesh
			handle.material_override = handle_material
			handle.position = Vector3(horizontal * 0.06, size.y * 0.52, side * (size.z * 0.5 + 0.075))
			add_child(handle)

	# 正面白色十字标记（说明是医疗物资柜）
	var cross_material := _make_material(Color(0.92, 0.96, 0.92, 1.0), 0.55)
	var cross_h := MeshInstance3D.new()
	cross_h.name = "CrossH"
	var cross_h_mesh := BoxMesh.new()
	cross_h_mesh.size = Vector3(0.26, 0.075, 0.035)
	cross_h.mesh = cross_h_mesh
	cross_h.material_override = cross_material
	cross_h.position = Vector3(0.0, size.y * 0.62, -(size.z * 0.5 + 0.07))
	add_child(cross_h)
	var cross_v := MeshInstance3D.new()
	cross_v.name = "CrossV"
	var cross_v_mesh := BoxMesh.new()
	cross_v_mesh.size = Vector3(0.075, 0.26, 0.035)
	cross_v.mesh = cross_v_mesh
	cross_v.material_override = cross_material
	cross_v.position = Vector3(0.0, size.y * 0.62, -(size.z * 0.5 + 0.07))
	add_child(cross_v)

	_ring = MeshInstance3D.new()
	_ring.name = "InteractRing"
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.72
	ring_mesh.outer_radius = 0.8
	ring_mesh.rings = 24
	ring_mesh.ring_segments = 6
	_ring.mesh = ring_mesh
	_ring.material_override = _ring_material
	_ring.position = Vector3(0.0, 0.045, 0.0)
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)

	_label = Label3D.new()
	_label.name = "Label"
	_label.text = "物资柜"
	_label.font = load(FONT_PATH) as Font
	_label.font_size = 64
	_label.pixel_size = 0.0048
	_label.position = Vector3(0.0, size.y + 0.34, 0.0)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.modulate = HealthCfg.SUPPLY_CABINET_LABEL_COLOR
	add_child(_label)

	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = shape
	collision.position = Vector3(0.0, size.y * 0.5, 0.0)
	add_child(collision)


func begin_search(anchor_position: Vector3) -> bool:
	if _searched or _searching:
		return false
	_searching = true
	_search_timer = 0.0
	_search_anchor = anchor_position
	_set_ring_color(Color(1.0, 0.82, 0.38, 1.0), 2.2)
	return true


## 返回 "progress"/"cancel"/"done"/"idle"。
func update_search(delta: float, player_position: Vector3) -> String:
	if not _searching:
		return "idle"
	var distance := Vector2(player_position.x - global_position.x, player_position.z - global_position.z).length()
	var moved := Vector2(player_position.x - _search_anchor.x, player_position.z - _search_anchor.z).length()
	if distance > HealthCfg.SUPPLY_CABINET_INTERACT_DISTANCE or moved > 0.35:
		_searching = false
		_search_timer = 0.0
		_restore_ring()
		return "cancel"
	_search_timer += delta
	if _search_timer >= HealthCfg.SUPPLY_CABINET_SEARCH_SECONDS:
		_searching = false
		_searched = true
		_search_timer = 0.0
		if _ring != null:
			_ring.visible = false
		if _label != null:
			_label.modulate = Color(0.62, 0.68, 0.68, 0.85)
		var dropped := _rng.randf() < HealthCfg.SUPPLY_CABINET_DROP_CHANCE
		search_finished.emit(dropped)
		return "done"
	return "progress"


func cancel_search() -> void:
	if _searching:
		_searching = false
		_search_timer = 0.0
		_restore_ring()


func is_searched() -> bool:
	return _searched


func is_searching() -> bool:
	return _searching


func get_search_progress() -> float:
	return clampf(_search_timer / HealthCfg.SUPPLY_CABINET_SEARCH_SECONDS, 0.0, 1.0)


func get_drop_position() -> Vector3:
	return global_position + drop_offset


func _restore_ring() -> void:
	_set_ring_color(HealthCfg.SUPPLY_CABINET_RING_COLOR, 1.3)


func _set_ring_color(color: Color, energy: float) -> void:
	if _ring_material == null:
		return
	_ring_material.albedo_color = color.darkened(0.4)
	_ring_material.emission = color
	_ring_material.emission_energy_multiplier = energy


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
