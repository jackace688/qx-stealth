extends Node3D
## 目标物品节点：低多边形发光晶体 + 地面光环 + 点光源 + 文字标签。
## 由关卡脚本调用 configure(data) 传入每关的目标名称/颜色/发光参数；玩家进入拾取半径即收集。

signal collected

const FONT_PATH := "res://assets/fonts/NotoSansSC-Subset.otf"

var _collected := false
var _visual: Node3D
var _base_y := 0.9
var _time := 0.0
var _item_name := "情报芯片"
var _item_color := Color(1.0, 0.66, 0.28, 1.0)
var _emission_energy := 2.6


func configure(data: Dictionary) -> void:
	_item_name = String(data.get("name", _item_name))
	var configured_color: Variant = data.get("color", _item_color)
	if configured_color is Color:
		_item_color = configured_color as Color
	_emission_energy = float(data.get("emission_energy", _emission_energy))


func _ready() -> void:
	_build_visual()
	set_process(true)


func _process(delta: float) -> void:
	if _collected or _visual == null:
		return
	_time += delta
	_visual.rotation.y += delta * 1.1
	_visual.position.y = _base_y + sin(_time * 2.2) * 0.08


func collect() -> void:
	if _collected:
		return
	_collected = true
	visible = false
	collected.emit()


func is_collected() -> bool:
	return _collected


func _build_visual() -> void:
	var color: Color = _item_color
	var pad_material := StandardMaterial3D.new()
	pad_material.albedo_color = Color(0.10, 0.12, 0.16, 1.0)
	pad_material.roughness = 0.8
	pad_material.metallic = 0.1
	pad_material.emission_enabled = true
	pad_material.emission = color
	pad_material.emission_energy_multiplier = 0.35

	var pad := MeshInstance3D.new()
	pad.name = "Pad"
	var pad_mesh := CylinderMesh.new()
	pad_mesh.top_radius = 0.52
	pad_mesh.bottom_radius = 0.62
	pad_mesh.height = 0.08
	pad_mesh.radial_segments = 12
	pad_mesh.rings = 1
	pad.mesh = pad_mesh
	pad.material_override = pad_material
	pad.position = Vector3(0.0, 0.04, 0.0)
	pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pad)

	var ring := MeshInstance3D.new()
	ring.name = "Ring"
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.52
	ring_mesh.outer_radius = 0.64
	ring_mesh.rings = 20
	ring_mesh.ring_segments = 4
	ring.mesh = ring_mesh
	ring.material_override = _make_emissive_material(color, 1.6)
	ring.position = Vector3(0.0, 0.1, 0.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)

	_visual = Node3D.new()
	_visual.name = "Visual"
	_visual.position = Vector3(0.0, _base_y, 0.0)
	add_child(_visual)

	var crystal := MeshInstance3D.new()
	crystal.name = "Crystal"
	var crystal_mesh := SphereMesh.new()
	crystal_mesh.radius = 0.28
	crystal_mesh.height = 0.62
	crystal_mesh.radial_segments = 6
	crystal_mesh.rings = 2
	crystal.mesh = crystal_mesh
	crystal.material_override = _make_emissive_material(color, _emission_energy)
	_visual.add_child(crystal)

	var label := Label3D.new()
	label.name = "Label"
	label.text = _item_name
	label.font = load(FONT_PATH) as Font
	label.font_size = 48
	label.pixel_size = 0.004
	label.outline_size = 10
	label.outline_modulate = Color(0.02, 0.03, 0.05, 0.9)
	label.modulate = Color(1.0, 0.9, 0.72, 1.0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(0.0, 1.65, 0.0)
	add_child(label)

	var light := OmniLight3D.new()
	light.name = "Light"
	light.light_color = color
	light.light_energy = 1.4
	light.omni_range = 4.0
	light.omni_attenuation = 1.2
	light.shadow_enabled = false
	light.position = Vector3(0.0, 1.0, 0.0)
	add_child(light)


func _make_emissive_material(color: Color, energy: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color.darkened(0.35)
	material.roughness = 0.35
	material.metallic = 0.15
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	return material
