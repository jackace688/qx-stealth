extends Node3D
## 0.5 随机危险区：火焰区 / 毒气区。
## 只负责可视化和伤害计时（由 training_yard 每物理帧调用 update_hazard 并结算扣血）。
## 视觉：Blender 低模火舌簇/烟团 + 地面虚线警示环着色器（无点光源、无贴图采样，性能友好）。

const ZoneCfg = preload("res://config/hazard_zone_config.gd")
const FONT_PATH := "res://assets/fonts/NotoSansSC-Subset.otf"
const HazardGroundShader = preload("res://assets/materials/hazard_zone.gdshader")
const FireZoneScene = preload("res://assets/models/hazards/fire_zone.glb")
const GasZoneScene = preload("res://assets/models/hazards/gas_zone.glb")

var _zone_type := ZoneCfg.ZONE_FIRE
var _radius := ZoneCfg.ZONE_FIRE_RADIUS
var _tick_seconds := ZoneCfg.FIRE_TICK_SECONDS
var _tick_timer := 0.0
var _exposure := 0.0
var _time := 0.0
var _flames: Array[Dictionary] = []
var _embers: Array[Dictionary] = []
var _puffs: Array[Dictionary] = []
var _bubbles: Array[Dictionary] = []
var _zone_materials: Dictionary = {}
var _anim_accum := 0.0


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
	_anim_accum += delta
	if _anim_accum < 1.0 / 30.0:
		return
	_time += _anim_accum
	_anim_accum = 0.0
	if _zone_type == ZoneCfg.ZONE_GAS:
		_animate_gas()
	else:
		_animate_fire()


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
	_build_ground(color)
	var model: Node3D
	if _zone_type == ZoneCfg.ZONE_GAS:
		model = GasZoneScene.instantiate() as Node3D
		model.name = "GasZoneModel"
		add_child(model)
		_setup_gas_model(model)
	else:
		model = FireZoneScene.instantiate() as Node3D
		model.name = "FireZoneModel"
		add_child(model)
		_setup_fire_model(model)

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
	label.position = Vector3(0.0, 2.72 if _zone_type == ZoneCfg.ZONE_GAS else 2.35, 0.0)
	add_child(label)


func _build_ground(color: Color) -> void:
	var half_size: float = _radius + 0.30
	var plane := PlaneMesh.new()
	plane.size = Vector2(half_size * 2.0, half_size * 2.0)
	plane.center_offset = Vector3.ZERO

	var shader_material := ShaderMaterial.new()
	shader_material.shader = HazardGroundShader
	shader_material.render_priority = 1
	var fill_color: Color
	var ring_color: Color
	if _zone_type == ZoneCfg.ZONE_GAS:
		fill_color = Color(color.r, color.g, color.b, 0.30)
		ring_color = Color(color.r + 0.10, 1.0, color.b + 0.16, 0.95)
	else:
		fill_color = Color(color.r, color.g * 0.72, color.b * 0.5, 0.36)
		ring_color = Color(color.r, color.g * 1.15, color.b * 1.25, 0.96)
	shader_material.set_shader_parameter("fill_color", fill_color)
	shader_material.set_shader_parameter("ring_color", ring_color)
	shader_material.set_shader_parameter("ring_radius", _radius / half_size)
	shader_material.set_shader_parameter("ring_width", 0.036 if _zone_type == ZoneCfg.ZONE_FIRE else 0.032)
	shader_material.set_shader_parameter("dash_count", 40.0 if _zone_type == ZoneCfg.ZONE_FIRE else 48.0)
	shader_material.set_shader_parameter("fill_strength", 0.66 if _zone_type == ZoneCfg.ZONE_FIRE else 0.58)
	shader_material.set_shader_parameter("pulse_speed", 2.6 if _zone_type == ZoneCfg.ZONE_FIRE else 1.7)

	var disc := MeshInstance3D.new()
	disc.name = "GroundDisk"
	disc.mesh = plane
	disc.material_override = shader_material
	disc.position = Vector3(0.0, 0.028, 0.0)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(disc)


func _setup_fire_model(model: Node3D) -> void:
	var flame_index := 0
	var ember_index := 0
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh_node.material_override = _get_flame_material(mesh_node.name)
		var lower_name := String(mesh_node.name).to_lower()
		if lower_name.contains("flame"):
			_flames.append({
				"node": mesh_node,
				"base_position": mesh_node.position,
				"base_scale": mesh_node.scale,
				"base_yaw": mesh_node.rotation.y,
				"phase": float(flame_index) * 1.37,
				"speed": 2.2 + 0.17 * float(flame_index % 5),
			})
			flame_index += 1
		elif lower_name.contains("ember"):
			_embers.append({
				"node": mesh_node,
				"base_position": mesh_node.position,
				"base_scale": mesh_node.scale,
				"phase": float(ember_index) * 0.91,
				"speed": 1.6 + 0.11 * float(ember_index % 4),
			})
			ember_index += 1


func _setup_gas_model(model: Node3D) -> void:
	var puff_index := 0
	var bubble_index := 0
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh_node.material_override = _get_gas_material(mesh_node.name)
		var lower_name := String(mesh_node.name).to_lower()
		if lower_name.contains("smoke"):
			_puffs.append({
				"node": mesh_node,
				"base_position": mesh_node.position,
				"base_scale": mesh_node.scale,
				"base_yaw": mesh_node.rotation.y,
				"phase": float(puff_index) * 1.11,
				"speed": 0.16 + 0.035 * float(puff_index % 4),
			})
			puff_index += 1
		elif lower_name.contains("bubble"):
			_bubbles.append({
				"node": mesh_node,
				"base_position": mesh_node.position,
				"base_scale": mesh_node.scale,
				"phase": float(bubble_index) * 1.27,
				"speed": 1.1 + 0.14 * float(bubble_index % 3),
			})
			bubble_index += 1


func _animate_fire() -> void:
	for flame in _flames:
		var node := flame["node"] as Node3D
		if node == null or not is_instance_valid(node):
			continue
		var t: float = _time * float(flame["speed"]) + float(flame["phase"])
		var base_scale: Vector3 = flame["base_scale"]
		var flicker: float = 0.88 + 0.14 * sin(t) + 0.04 * sin(t * 2.7 + 0.6)
		node.scale = Vector3(
			base_scale.x * (0.95 + 0.07 * sin(t * 1.3 + 0.8)),
			base_scale.y * flicker,
			base_scale.z * (0.95 + 0.07 * cos(t * 1.6))
		)
		var base_position: Vector3 = flame["base_position"]
		node.position = Vector3(
			base_position.x + 0.025 * sin(t * 0.9),
			base_position.y,
			base_position.z + 0.025 * cos(t * 0.8)
		)
		node.rotation.y = float(flame["base_yaw"]) + 0.10 * sin(t * 0.7)
		node.rotation.z = 0.06 * sin(t * 1.4)

	for ember in _embers:
		var node := ember["node"] as Node3D
		if node == null or not is_instance_valid(node):
			continue
		var t: float = _time * float(ember["speed"]) + float(ember["phase"])
		var base_position: Vector3 = ember["base_position"]
		node.position = Vector3(
			base_position.x + 0.13 * sin(t * 0.7),
			base_position.y + 0.16 + 0.20 * sin(t * 1.3),
			base_position.z + 0.13 * cos(t * 0.6)
		)
		var base_scale: Vector3 = ember["base_scale"]
		var pulse: float = 0.72 + 0.28 * sin(t * 1.9 + 0.4)
		node.scale = base_scale * pulse


func _animate_gas() -> void:
	for puff in _puffs:
		var node := puff["node"] as Node3D
		if node == null or not is_instance_valid(node):
			continue
		var t: float = _time * float(puff["speed"]) + float(puff["phase"])
		var base_position: Vector3 = puff["base_position"]
		node.position = Vector3(
			base_position.x + 0.12 * sin(t * 0.85),
			base_position.y + 0.07 * sin(t * 1.25),
			base_position.z + 0.12 * cos(t * 0.75)
		)
		var base_scale: Vector3 = puff["base_scale"]
		var breathe: float = 0.92 + 0.08 * sin(t * 1.1)
		node.scale = Vector3(base_scale.x * breathe, base_scale.y * (0.94 + 0.06 * cos(t * 1.4)), base_scale.z * breathe)
		node.rotation.y = float(puff["base_yaw"]) + t * 0.55

	for bubble in _bubbles:
		var node := bubble["node"] as Node3D
		if node == null or not is_instance_valid(node):
			continue
		var t: float = _time * float(bubble["speed"]) + float(bubble["phase"])
		var base_position: Vector3 = bubble["base_position"]
		node.position = Vector3(
			base_position.x + 0.07 * sin(t * 0.9),
			base_position.y + 0.22 + 0.24 * sin(t * 1.2),
			base_position.z + 0.07 * cos(t * 0.8)
		)
		var base_scale: Vector3 = bubble["base_scale"]
		var pulse: float = 0.78 + 0.22 * sin(t * 1.7)
		node.scale = base_scale * pulse


func _get_flame_material(node_name: String) -> StandardMaterial3D:
	var lower_name := String(node_name).to_lower()
	var key := "charred"
	if lower_name.contains("flamehot") or lower_name.contains("ember"):
		key = "hot"
	elif lower_name.contains("flameorange"):
		key = "orange"
	elif lower_name.contains("flamered"):
		key = "red"
	if _zone_materials.has(key):
		return _zone_materials[key] as StandardMaterial3D
	var material := StandardMaterial3D.new()
	if key == "charred":
		material.albedo_color = Color(0.10, 0.085, 0.075, 1.0)
		material.roughness = 0.95
		material.metallic = 0.0
	else:
		var color: Color = Color(1.0, 0.85, 0.38) if key == "hot" else (
			Color(1.0, 0.46, 0.11) if key == "orange" else Color(0.94, 0.22, 0.06)
		)
		if key == "hot" and lower_name_contains(node_name, "ember"):
			color = Color(1.0, 0.68, 0.25)
		material.albedo_color = color.darkened(0.55)
		material.roughness = 0.6
		material.metallic = 0.0
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = 2.8 if key == "hot" else (2.2 if key == "orange" else 1.8)
		material.disable_receive_shadows = true
	_zone_materials[key] = material
	return material


func lower_name_contains(node_name: String, needle: String) -> bool:
	return String(node_name).to_lower().contains(needle)


func _get_gas_material(node_name: String) -> StandardMaterial3D:
	var lower_name := String(node_name).to_lower()
	var key := "smoke_mid"
	if lower_name.contains("smokelight"):
		key = "smoke_light"
	elif lower_name.contains("smokedark"):
		key = "smoke_dark"
	elif lower_name.contains("smokemid"):
		key = "smoke_mid"
	elif lower_name.contains("bubble"):
		key = "bubble"
	if _zone_materials.has(key):
		return _zone_materials[key] as StandardMaterial3D
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.disable_receive_shadows = true
	material.disable_fog = true
	match key:
		"smoke_light":
			material.albedo_color = Color(0.64, 0.95, 0.50, 0.22)
		"smoke_dark":
			material.albedo_color = Color(0.12, 0.44, 0.16, 0.34)
		"bubble":
			material.albedo_color = Color(0.72, 1.0, 0.46, 0.80)
		_:
			material.albedo_color = Color(0.30, 0.76, 0.28, 0.28)
	_zone_materials[key] = material
	return material
