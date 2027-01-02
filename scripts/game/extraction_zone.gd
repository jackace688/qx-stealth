extends Node3D
## 撤离区域：地面圆盘 + 光环 + 四角立柱 + 文字标签 + 点光源。
## 未取得目标时为待命色，目标到手后转为激活色；是否胜利由关卡脚本判定。
## 5 星通缉期间可被关卡脚本临时封锁（红色警示 + 标签显示“封锁”）。
## 关卡脚本调用 configure(data) 传入每关的名称/半径/颜色/发光参数。

const FONT_PATH := "res://assets/fonts/NotoSansSC-Subset.otf"

var _active := false
var _locked := false
var _ring_material: StandardMaterial3D
var _post_material: StandardMaterial3D
var _pad_material: StandardMaterial3D
var _label: Label3D
var _zone_name := "撤离点"
var _radius := 1.35
var _idle_color := Color(0.30, 0.82, 0.95, 1.0)
var _active_color := Color(0.36, 1.0, 0.62, 1.0)
var _emission_energy := 2.0
const LOCKED_COLOR := Color(1.0, 0.28, 0.22, 1.0)
const LOCKED_SUFFIX := "（封锁）"


func configure(data: Dictionary) -> void:
	_zone_name = String(data.get("name", _zone_name))
	_radius = float(data.get("radius", _radius))
	var configured_idle: Variant = data.get("idle_color", _idle_color)
	if configured_idle is Color:
		_idle_color = configured_idle as Color
	var configured_active: Variant = data.get("active_color", _active_color)
	if configured_active is Color:
		_active_color = configured_active as Color
	_emission_energy = float(data.get("emission_energy", _emission_energy))


func _ready() -> void:
	_build_visual()
	_apply_state()


func set_active(active: bool) -> void:
	_active = active
	_apply_state()


func is_active() -> bool:
	return _active


func set_locked(locked: bool) -> void:
	if _locked == locked:
		return
	_locked = locked
	_apply_state()


func is_locked() -> bool:
	return _locked


## 只判断水平距离；玩家中心进入圈内才可撤离。
func contains_point(world_position: Vector3, radius: float = -1.0) -> bool:
	var use_radius: float = _radius if radius < 0.0 else radius
	var offset: Vector3 = world_position - global_position
	return Vector2(offset.x, offset.z).length() <= use_radius


func _build_visual() -> void:
	_pad_material = StandardMaterial3D.new()
	_pad_material.albedo_color = Color(0.06, 0.09, 0.12, 1.0)
	_pad_material.roughness = 0.75
	_pad_material.metallic = 0.15
	_pad_material.emission_enabled = true

	var pad := MeshInstance3D.new()
	pad.name = "Pad"
	var pad_mesh := CylinderMesh.new()
	pad_mesh.top_radius = _radius
	pad_mesh.bottom_radius = _radius + 0.06
	pad_mesh.height = 0.06
	pad_mesh.radial_segments = 28
	pad_mesh.rings = 1
	pad.mesh = pad_mesh
	pad.material_override = _pad_material
	pad.position = Vector3(0.0, 0.03, 0.0)
	pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pad)

	_ring_material = StandardMaterial3D.new()
	_ring_material.albedo_color = Color(0.12, 0.2, 0.22, 1.0)
	_ring_material.roughness = 0.3
	_ring_material.metallic = 0.2
	_ring_material.emission_enabled = true
	var ring := MeshInstance3D.new()
	ring.name = "Ring"
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = maxf(_radius - 0.22, 0.1)
	ring_mesh.outer_radius = maxf(_radius - 0.02, 0.14)
	ring_mesh.rings = 36
	ring_mesh.ring_segments = 4
	ring.mesh = ring_mesh
	ring.material_override = _ring_material
	ring.position = Vector3(0.0, 0.08, 0.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)

	_post_material = StandardMaterial3D.new()
	_post_material.albedo_color = Color(0.08, 0.1, 0.13, 1.0)
	_post_material.roughness = 0.4
	_post_material.metallic = 0.3
	_post_material.emission_enabled = true
	var corner: float = _radius * 0.68
	var posts := Node3D.new()
	posts.name = "Posts"
	add_child(posts)
	for i in 4:
		var post := MeshInstance3D.new()
		post.name = "Post_%d" % i
		var post_mesh := BoxMesh.new()
		post_mesh.size = Vector3(0.1, 0.85, 0.1)
		post.mesh = post_mesh
		post.material_override = _post_material
		var px: float = corner if (i == 0 or i == 3) else -corner
		var pz: float = corner if (i < 2) else -corner
		post.position = Vector3(px, 0.42, pz)
		post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		posts.add_child(post)

	_label = Label3D.new()
	_label.name = "Label"
	_label.text = _zone_name
	_label.font = load(FONT_PATH) as Font
	_label.font_size = 48
	_label.pixel_size = 0.004
	_label.outline_size = 10
	_label.outline_modulate = Color(0.02, 0.03, 0.05, 0.9)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.position = Vector3(0.0, 2.0, 0.0)
	add_child(_label)

func _apply_state() -> void:
	if _ring_material == null:
		return
	var color: Color = _active_color if _active else _idle_color
	var energy: float = _emission_energy if _active else 1.1
	if _locked:
		color = LOCKED_COLOR
		energy = maxf(_emission_energy * 1.15, 2.4)
	_ring_material.emission = color
	_ring_material.emission_energy_multiplier = energy
	_post_material.emission = color
	_post_material.emission_energy_multiplier = energy * 0.55
	_pad_material.emission = color
	_pad_material.emission_energy_multiplier = 0.25
	if _label != null:
		_label.text = "%s%s" % [_zone_name, LOCKED_SUFFIX] if _locked else _zone_name
		_label.modulate = Color(color.r, color.g, color.b, 1.0).lightened(0.25)
