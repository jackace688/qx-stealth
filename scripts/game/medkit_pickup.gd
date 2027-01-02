extends Node3D
## 0.5 药包掉落物：物资柜搜索有概率掉出，靠近自动拾取并立即使用（或开始持续恢复）。
## 不产生任何光源，避免增加 Compatibility 渲染器的点光源开销。

const HealthCfg = preload("res://config/health_config.gd")
const FONT_PATH := "res://assets/fonts/NotoSansSC-Subset.otf"

var kind := HealthCfg.MEDKIT_KIND_SMALL

var _pivot: Node3D
var _time := 0.0
var _built := false


func configure(new_kind: String) -> void:
	kind = new_kind
	if not HealthCfg.MEDKIT_INFO.has(kind):
		kind = HealthCfg.MEDKIT_KIND_SMALL
	if _built:
		_build_visuals()


func get_kind() -> String:
	return kind


func _ready() -> void:
	add_to_group("medkits")
	if not _built:
		_build_visuals()


func _process(delta: float) -> void:
	_time += delta
	if _pivot != null:
		_pivot.rotation.y = _time * 0.9
		_pivot.position.y = 0.42 + sin(_time * 2.4) * 0.07


func _build_visuals() -> void:
	_built = true
	if _pivot != null:
		_pivot.queue_free()
	_pivot = Node3D.new()
	_pivot.name = "Pivot"
	add_child(_pivot)
	var info: Dictionary = HealthCfg.get_medkit_info(kind)
	var color: Color = info.get("color", Color(0.44, 0.86, 0.62, 1.0))

	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.55
	material.metallic = 0.05

	var body := MeshInstance3D.new()
	body.name = "Box"
	var body_mesh := BoxMesh.new()
	body_mesh.size = Vector3(0.46, 0.26, 0.32)
	body.mesh = body_mesh
	body.material_override = material
	_pivot.add_child(body)

	var cross_material := StandardMaterial3D.new()
	cross_material.albedo_color = Color(0.96, 0.98, 0.96, 1.0)
	cross_material.roughness = 0.5

	var cross_h := MeshInstance3D.new()
	cross_h.name = "CrossH"
	var cross_h_mesh := BoxMesh.new()
	cross_h_mesh.size = Vector3(0.24, 0.065, 0.335)
	cross_h.mesh = cross_h_mesh
	cross_h.material_override = cross_material
	_pivot.add_child(cross_h)

	var cross_v := MeshInstance3D.new()
	cross_v.name = "CrossV"
	var cross_v_mesh := BoxMesh.new()
	cross_v_mesh.size = Vector3(0.065, 0.24, 0.335)
	cross_v.mesh = cross_v_mesh
	cross_v.material_override = cross_material
	_pivot.add_child(cross_v)

	var label := Label3D.new()
	label.name = "Label"
	label.text = String(info.get("name", "药包"))
	label.font = load(FONT_PATH) as Font
	label.font_size = 48
	label.pixel_size = 0.0046
	label.position = Vector3(0.0, 0.34, 0.0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.modulate = Color(0.92, 1.0, 0.92, 1.0)
	_pivot.add_child(label)
