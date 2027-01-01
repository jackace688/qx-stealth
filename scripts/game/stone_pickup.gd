extends Node3D
## 0.2 可拾取石子：玩家靠近即拾取并增加石子数（上限见 stealth_config.gd）。

const Stealth = preload("res://config/stealth_config.gd")
const FONT_PATH := "res://assets/fonts/NotoSansSC-Subset.otf"

var amount := 1

var _collected := false
var _time := 0.0
var _stone_visual: Node3D
var _ring: MeshInstance3D


func configure(data: Dictionary) -> void:
	amount = maxi(1, int(data.get("amount", Stealth.STONE_PICKUP_DEFAULT_AMOUNT)))


func _ready() -> void:
	add_to_group("stone_pickups")
	_build()


func _build() -> void:
	_stone_visual = Node3D.new()
	_stone_visual.name = "Visual"
	add_child(_stone_visual)

	var stone := MeshInstance3D.new()
	stone.name = "Stone"
	var sphere := SphereMesh.new()
	sphere.radius = 0.13
	sphere.height = 0.24
	sphere.radial_segments = 8
	sphere.rings = 4
	stone.mesh = sphere
	stone.position = Vector3(0.0, 0.2, 0.0)
	stone.scale = Vector3(1.0, 0.8, 1.0)
	var stone_material := StandardMaterial3D.new()
	stone_material.albedo_color = Stealth.STONE_COLOR
	stone_material.roughness = 0.85
	stone.material_override = stone_material
	_stone_visual.add_child(stone)

	_ring = MeshInstance3D.new()
	_ring.name = "Ring"
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.34
	ring_mesh.outer_radius = 0.4
	ring_mesh.rings = 20
	ring_mesh.ring_segments = 6
	_ring.mesh = ring_mesh
	var ring_material := StandardMaterial3D.new()
	ring_material.albedo_color = Stealth.STONE_DEBUG_COLOR.darkened(0.25)
	ring_material.roughness = 0.5
	ring_material.emission_enabled = true
	ring_material.emission = Stealth.STONE_DEBUG_COLOR
	ring_material.emission_energy_multiplier = 1.1
	_ring.material_override = ring_material
	_ring.position = Vector3(0.0, 0.04, 0.0)
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)

	var label := Label3D.new()
	label.name = "Label"
	label.text = "石子"
	label.font = load(FONT_PATH) as Font
	label.font_size = 56
	label.pixel_size = 0.0045
	label.position = Vector3(0.0, 0.62, 0.0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.modulate = Stealth.STONE_LABEL_COLOR
	add_child(label)


func _process(delta: float) -> void:
	_time += delta
	if _stone_visual != null:
		_stone_visual.position.y = sin(_time * 2.6) * 0.06
	if _ring != null:
		_ring.rotation.y = _time * 0.9


func collect() -> void:
	if _collected:
		return
	_collected = true
	queue_free()
