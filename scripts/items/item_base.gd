class_name ItemBase
extends Node3D
## 可扩展的通用拾取道具基类（0.4）。
## 子类覆盖 `get_default_kind()` / `get_display_name()` / `get_visual_color()` 即可改变外观与文字；
## 关卡脚本通过 configure(data) 传入位置/类型/拾取半径，并在玩家进入半径时调用 collect()。

signal picked_up(kind: String)

const FONT_PATH := "res://assets/fonts/NotoSansSC-Subset.otf"

var item_kind := ""
var pickup_radius := 0.95
var _collected := false
var _visual: Node3D
var _time := 0.0
var _base_y := 0.6


func configure(data: Dictionary) -> void:
	item_kind = String(data.get("kind", item_kind))
	pickup_radius = float(data.get("pickup_radius", pickup_radius))


func _ready() -> void:
	if item_kind == "":
		item_kind = String(get_default_kind())
	_build_visual()
	set_process(true)


func _process(delta: float) -> void:
	if _collected or _visual == null:
		return
	_time += delta
	_visual.position.y = _base_y + sin(_time * 2.4) * 0.07
	_visual.rotation.y += delta * 1.0


func collect() -> void:
	if _collected:
		return
	_collected = true
	visible = false
	picked_up.emit(item_kind)
	queue_free()


func is_collected() -> bool:
	return _collected


func get_default_kind() -> String:
	return "item"


func get_display_name() -> String:
	return "道具"


func get_visual_color() -> Color:
	return Color(1.0, 0.9, 0.6, 1.0)


func _build_visual() -> void:
	var color: Color = get_visual_color()

	var ring := MeshInstance3D.new()
	ring.name = "Ring"
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.42
	ring_mesh.outer_radius = 0.54
	ring_mesh.rings = 16
	ring_mesh.ring_segments = 4
	ring.mesh = ring_mesh
	ring.material_override = _make_emissive_material(color, 1.3)
	ring.position = Vector3(0.0, 0.08, 0.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)

	_visual = Node3D.new()
	_visual.name = "Visual"
	_visual.position = Vector3(0.0, _base_y, 0.0)
	add_child(_visual)

	var body := MeshInstance3D.new()
	body.name = "Body"
	var box := BoxMesh.new()
	box.size = Vector3(0.42, 0.28, 0.24)
	body.mesh = box
	body.material_override = _make_emissive_material(color, 0.9)
	_visual.add_child(body)

	var label := Label3D.new()
	label.name = "Label"
	label.text = get_display_name()
	label.font = load(FONT_PATH) as Font
	label.font_size = 42
	label.pixel_size = 0.004
	label.outline_size = 9
	label.outline_modulate = Color(0.02, 0.03, 0.05, 0.9)
	label.modulate = Color(1.0, 0.94, 0.82, 1.0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(0.0, 1.15, 0.0)
	add_child(label)

	var light := OmniLight3D.new()
	light.name = "Light"
	light.light_color = color
	light.light_energy = 0.9
	light.omni_range = 3.0
	light.omni_attenuation = 1.2
	light.shadow_enabled = false
	light.position = Vector3(0.0, 0.8, 0.0)
	add_child(light)


func _make_emissive_material(color: Color, energy: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color.darkened(0.35)
	material.roughness = 0.4
	material.metallic = 0.1
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	return material
