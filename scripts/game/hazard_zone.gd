extends Node3D
## 0.5 随机危险区：火焰区 / 毒气区。
## 只负责可视化和伤害计时（由 training_yard 每物理帧调用 update_hazard 并结算扣血）。
## 低开销：仅一张半透明发光圆盘 + 一圈 Torus + Label3D，不创建点光源、不加载贴图。

const ZoneCfg = preload("res://config/hazard_zone_config.gd")
const FONT_PATH := "res://assets/fonts/NotoSansSC-Subset.otf"

var _zone_type := ZoneCfg.ZONE_FIRE
var _radius := ZoneCfg.ZONE_FIRE_RADIUS
var _tick_seconds := ZoneCfg.FIRE_TICK_SECONDS
var _tick_timer := 0.0
var _exposure := 0.0
var _time := 0.0
var _disk_material: StandardMaterial3D
var _ring_material: StandardMaterial3D


func configure(data: Dictionary) -> void:
	var requested_type := String(data.get("type", ZoneCfg.ZONE_FIRE))
	_zone_type = ZoneCfg.ZONE_GAS if requested_type == ZoneCfg.ZONE_GAS else ZoneCfg.ZONE_FIRE
	_radius = float(data.get("radius", ZoneCfg.get_zone_radius(_zone_type)))
	_tick_seconds = ZoneCfg.GAS_TICK_SECONDS if _zone_type == ZoneCfg.ZONE_GAS else ZoneCfg.FIRE_TICK_SECONDS


func _ready() -> void:
	add_to_group("hazard_zone")
	if _radius <= 0.05:
		_radius = ZoneCfg.get_zone_radius(_zone_type)
	_tick_seconds = ZoneCfg.GAS_TICK_SECONDS if _zone_type == ZoneCfg.ZONE_GAS else ZoneCfg.FIRE_TICK_SECONDS
	_build_visual()


func _process(delta: float) -> void:
	_time += delta
	var pulse: float = 0.5 + 0.5 * sin(_time * 3.2)
	if _disk_material != null:
		_disk_material.emission_energy_multiplier = 1.1 + 0.55 * pulse
	if _ring_material != null:
		_ring_material.emission_energy_multiplier = 1.6 + 0.9 * pulse


func get_zone_type() -> String:
	return _zone_type


func get_zone_name() -> String:
	return ZoneCfg.get_zone_name(_zone_type)


func get_radius() -> float:
	return _radius


func contains_point(point: Vector3) -> bool:
	var diff := Vector2(point.x - global_position.x, point.z - global_position.z)
	return diff.length() <= _radius


## 返回本帧应扣除的半心数；每次判定后重置 tick 计时，离开区域清零暴露时间。
func update_hazard(delta: float, player_position: Vector3) -> int:
	if not contains_point(player_position):
		_tick_timer = 0.0
		_exposure = 0.0
		return 0
	_exposure += delta
	_tick_timer += delta
	if _tick_timer < _tick_seconds:
		return 0
	_tick_timer = fmod(_tick_timer, _tick_seconds)
	if _zone_type == ZoneCfg.ZONE_GAS:
		var steps: int = int(floor(_exposure / ZoneCfg.GAS_STEP_SECONDS))
		return clampi(
			ZoneCfg.GAS_BASE_DAMAGE_HALVES + steps,
			ZoneCfg.GAS_BASE_DAMAGE_HALVES,
			ZoneCfg.GAS_MAX_DAMAGE_HALVES
		)
	return ZoneCfg.FIRE_DAMAGE_HALVES


func _build_visual() -> void:
	var color: Color = ZoneCfg.get_zone_color(_zone_type)
	_disk_material = StandardMaterial3D.new()
	_disk_material.albedo_color = Color(color.r, color.g, color.b, 0.20)
	_disk_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_disk_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_disk_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_disk_material.emission_enabled = true
	_disk_material.emission = color
	_disk_material.emission_energy_multiplier = 1.2
	_disk_material.disable_receive_shadows = true

	var disk := MeshInstance3D.new()
	disk.name = "Disk"
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = _radius
	cylinder.bottom_radius = _radius
	cylinder.height = 0.035
	cylinder.radial_segments = 32
	cylinder.rings = 1
	disk.mesh = cylinder
	disk.material_override = _disk_material
	disk.position = Vector3(0.0, 0.025, 0.0)
	disk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(disk)

	_ring_material = StandardMaterial3D.new()
	_ring_material.albedo_color = Color(color.r, color.g, color.b, 0.85)
	_ring_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_material.emission_enabled = true
	_ring_material.emission = color
	_ring_material.emission_energy_multiplier = 1.8
	_ring_material.disable_receive_shadows = true

	var ring := MeshInstance3D.new()
	ring.name = "Ring"
	var torus := TorusMesh.new()
	torus.inner_radius = maxf(_radius - 0.09, 0.2)
	torus.outer_radius = _radius + 0.02
	torus.rings = 36
	torus.ring_segments = 4
	ring.mesh = torus
	ring.material_override = _ring_material
	ring.position = Vector3(0.0, 0.05, 0.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)

	var label := Label3D.new()
	label.name = "ZoneLabel"
	label.text = ZoneCfg.get_zone_name(_zone_type)
	label.font = load(FONT_PATH) as Font
	label.font_size = 40
	label.pixel_size = 0.0032
	label.modulate = color.lightened(0.22)
	label.outline_modulate = Color(0.02, 0.03, 0.04, 0.9)
	label.outline_size = 8
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = false
	label.position = Vector3(0.0, 1.35, 0.0)
	add_child(label)
