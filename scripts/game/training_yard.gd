extends Node3D
## 0.2 关卡场景（节点名沿用 TrainingYard）：按 config/level_config.gd 的当前关卡生成
## 地面、墙、箱子、油桶、灯柱、躲藏柜、石子、目标、撤离点、灯光/雾/泛光、玩家/相机/HUD 与巡逻敌人；
## 支持躲藏柜藏身、扔石子引敌、失败/成功界面、重新开始、下一关、返回主菜单与高低画质。
## 所有可调数值集中在 config/*.gd。

const Cfg = preload("res://config/level_config.gd")
const Stealth = preload("res://config/stealth_config.gd")
const InputSetup = preload("res://scripts/core/input_setup.gd")
const PlayerScript = preload("res://scripts/player/player.gd")
const CameraRigScript = preload("res://scripts/game/iso_camera_rig.gd")
const HudScript = preload("res://scripts/ui/hud.gd")
const EnemyScript = preload("res://scripts/enemy/enemy.gd")
const EnemyScene = preload("res://scenes/enemy/enemy.tscn")
const TargetItemScript = preload("res://scripts/game/target_item.gd")
const ExtractionScript = preload("res://scripts/game/extraction_zone.gd")
const HidingCabinetScript = preload("res://scripts/game/hiding_cabinet.gd")
const StonePickupScript = preload("res://scripts/game/stone_pickup.gd")
const StoneProjectileScript = preload("res://scripts/game/stone_projectile.gd")
const QualityConfig = preload("res://config/quality_config.gd")
const MapGenerator = preload("res://scripts/game/map_generator.gd")
const MapSpec = preload("res://config/level_spec.gd")
const EquipmentCfg = preload("res://config/equipment_config.gd")
const HazardCfg = preload("res://config/hazard_config.gd")
const EquipmentPickupScript = preload("res://scripts/items/equipment_pickup.gd")
const LandmineScript = preload("res://scripts/game/landmine.gd")
const EnemyCfg = preload("res://config/enemy_config.gd")
const WantedCfg = preload("res://config/wanted_config.gd")
const HealthCfg = preload("res://config/health_config.gd")
const InventoryCfg = preload("res://config/inventory_config.gd")
const HazardZoneCfg = preload("res://config/hazard_zone_config.gd")
const SupplyCabinetScript = preload("res://scripts/game/supply_cabinet.gd")
const MedkitPickupScript = preload("res://scripts/game/medkit_pickup.gd")
const HazardZoneScript = preload("res://scripts/game/hazard_zone.gd")
const MAIN_MENU_SCENE := "res://scenes/main.tscn"
const TRAINING_YARD_SCENE := "res://scenes/game/training_yard.tscn"
const FLOOR_SHADER := "res://assets/materials/floor_grid.gdshader"
const ENV_CRATE_SCENE := preload("res://assets/models/environment/crate.glb")
const ENV_BARREL_SCENE := preload("res://assets/models/environment/barrel.glb")
const ENV_BEAM_SCENE := preload("res://assets/models/environment/beveled_beam.glb")
const ENV_LAMP_SCENE := preload("res://assets/models/environment/lamp.glb")
const TEX_FLOOR := preload("res://assets/textures/floor_tiles.png")
const TEX_WALL_PANEL := preload("res://assets/textures/wall_panel.png")
const TEX_WALL_TOP := preload("res://assets/textures/wall_top.png")
const TEX_WOOD := preload("res://assets/textures/crate_wood.png")
const TEX_METAL_DRUM := preload("res://assets/textures/metal_drum.png")
const WALL_PLINTH_HEIGHT := 0.28
const WALL_CAP_BAND_HEIGHT := 0.30
const WALL_DOOR_OPENING_HEIGHT := 2.05

@onready var player: PlayerScript = $Player
@onready var camera_rig: CameraRigScript = $CameraRig
@onready var hud: HudScript = $HUD

var _materials := {}
var _emissive_materials := {}
var _textured_materials := {}
var _enemies: Array = []
var _cabinets: Array = []
var _stone_pickups: Array = []
var _equipment_pickups: Array = []
var _landmines: Array = []
var _lamps: Array = []
var _lamp_positions: Array[Vector3] = []
var _lamp_colors: Array[Color] = []
var _lamp_energies: Array[float] = []
var _lamp_ranges: Array[float] = []
var _lamp_cull_timer := 0.0
var _explosion_flash: MeshInstance3D
var _explosion_flash_material: StandardMaterial3D
var _explosion_flash_tween: Tween
var _stone_impact_ring: MeshInstance3D
var _stone_impact_material: StandardMaterial3D
var _stone_impact_tween: Tween
var _tracers: Array[MeshInstance3D] = []
var _tracer_times: Array[float] = []
var _tracer_box: BoxMesh
var _wanted_accum := 0.0
var _simulation_accum := 0.0
var _target_item: Node3D
var _extraction: Node3D
var _sun: DirectionalLight3D
var _environment: Environment
var _quality := QualityConfig.QUALITY_HIGH
var _game_over := false
var _victory := false
var _player_in_extraction := false
var _level: Dictionary = {}
var _target_pickup_radius := 1.05
var _target_name := "情报芯片"
var _stone_counter := 0
var _last_wanted_level := 0
var _enemies_root: Node3D = null
var _reinforcement_enemies: Array = []
var _supply_cabinets: Array = []
var _medkits: Array = []
var _medkit_counter := 0
var _searching_supply_cabinet: Node = null
var _searching_landmine: Node = null
var _loot_rng := RandomNumberGenerator.new()
var _hazard_zones: Array = []


func _ready() -> void:
	InputSetup.ensure_actions()
	AlertManager.clear()
	_apply_seed_override()
	_level = Cfg.get_current_level()
	if not bool(_level.get("generated", false)):
		_level = _level.duplicate(true)
		var extras: Dictionary = HazardCfg.get_manual_extras(Cfg.get_current_level_index())
		_level["landmines"] = extras.get("landmines", [])
		_level["weapon_pickups"] = extras.get("weapon_pickups", [])
		_level["supply_cabinets"] = HealthCfg.get_manual_supply_cabinets(Cfg.get_current_level_index())
	_loot_rng.randomize()
	var target_data: Dictionary = _level.get("target_item", {})
	_target_pickup_radius = float(target_data.get("pickup_radius", 1.05))
	_target_name = String(target_data.get("name", "情报芯片"))
	_quality = QualityConfig.load_quality()
	_build_environment()
	_build_ground()
	_build_walls()
	_build_props()
	_build_cabinets()
	_build_stones()
	_build_supply_cabinets()
	_build_landmines()
	_build_hazard_zones()
	_build_equipment_pickups()
	_build_lamps()
	_build_target_and_extraction()
	_place_player()
	_build_explosion_effect()
	_build_stone_impact_effect()
	_build_tracers()
	_spawn_enemies()
	hud.setup(player, camera_rig, _enemies)
	hud.set_level_text(Cfg.get_level_name())
	if hud.has_method("set_victory_message"):
		hud.set_victory_message("已取得%s并成功撤离" % _target_name)
	if hud.has_method("set_debug_extra_text"):
		hud.set_debug_extra_text(_build_map_debug_text())
	if not hud.restart_requested.is_connected(_on_restart_requested):
		hud.restart_requested.connect(_on_restart_requested)
	if not hud.menu_requested.is_connected(_on_menu_requested):
		hud.menu_requested.connect(_on_menu_requested)
	if not hud.interact_requested.is_connected(_on_interact_requested):
		hud.interact_requested.connect(_on_interact_requested)
	if not hud.throw_requested.is_connected(_on_throw_requested):
		hud.throw_requested.connect(_on_throw_requested)
	if not hud.next_level_requested.is_connected(_on_next_level_requested):
		hud.next_level_requested.connect(_on_next_level_requested)
	if not hud.taser_requested.is_connected(_on_taser_requested):
		hud.taser_requested.connect(_on_taser_requested)
	if not hud.pistol_requested.is_connected(_on_pistol_requested):
		hud.pistol_requested.connect(_on_pistol_requested)
	if not player.interact_requested.is_connected(_on_interact_requested):
		player.interact_requested.connect(_on_interact_requested)
	if not player.throw_requested.is_connected(_on_throw_requested):
		player.throw_requested.connect(_on_throw_requested)
	if not player.taser_used.is_connected(_on_taser_used):
		player.taser_used.connect(_on_taser_used)
	if not player.pistol_fired.is_connected(_on_pistol_fired):
		player.pistol_fired.connect(_on_pistol_fired)
	if not AlertManager.wanted_level_changed.is_connected(_on_wanted_level_changed):
		AlertManager.wanted_level_changed.connect(_on_wanted_level_changed)
	if not player.hidden_changed.is_connected(_on_player_hidden_changed):
		player.hidden_changed.connect(_on_player_hidden_changed)
	if not player.stunned_changed.is_connected(_on_player_stunned_changed):
		player.stunned_changed.connect(_on_player_stunned_changed)
	if hud.has_signal("inventory_slot_requested") and not hud.inventory_slot_requested.is_connected(_on_inventory_slot_requested):
		hud.inventory_slot_requested.connect(_on_inventory_slot_requested)
	if not player.inventory_item_used.is_connected(_on_player_inventory_item_used):
		player.inventory_item_used.connect(_on_player_inventory_item_used)
	_last_wanted_level = AlertManager.get_wanted_level()
	if _extraction != null and _extraction.has_method("set_locked"):
		_extraction.call("set_locked", AlertManager.is_extraction_locked())
	AudioManager.play_music("game")
	_update_objective_text()
	apply_quality(_quality, false)
	_apply_cmdline_options()
	_begin_scene_warmup()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		AudioManager.play_sfx("ui_click")
		get_tree().change_scene_to_file(MAIN_MENU_SCENE)
	elif event.is_action_pressed("quality_toggle"):
		get_viewport().set_input_as_handled()
		_toggle_quality()


func _physics_process(delta: float) -> void:
	if _game_over or _victory or _target_item == null or _extraction == null:
		return
	# 通缉星级与大部分交互逻辑不需要 60Hz：按 30Hz 累积执行，减少每帧全表遍历与动态调用。
	_wanted_accum += delta
	if _wanted_accum >= 1.0 / 30.0:
		AlertManager.update_wanted(_wanted_accum, player)
		_wanted_accum = 0.0
	_simulation_accum += delta
	if _simulation_accum >= 1.0 / 30.0:
		var step: float = _simulation_accum
		_simulation_accum = 0.0
		_update_supply_cabinet_search(step)
		_update_landmine_defuse(step)
		_update_hazard_zones(step)
		if _game_over or _victory:
			return
		_update_medkit_pickups()
		_update_stone_pickups()
		_update_equipment_pickups()
	if not bool(_target_item.call("is_collected")):
		if _flat_distance(player.global_position, _target_item.global_position) <= _target_pickup_radius:
			_target_item.call("collect")
			_on_target_collected()
	var was_inside := _player_in_extraction
	_player_in_extraction = bool(_extraction.call("contains_point", player.global_position))
	if _player_in_extraction != was_inside:
		_update_objective_text()
		if _player_in_extraction and bool(_target_item.call("is_collected")) and AlertManager.is_extraction_locked():
			if hud.has_method("set_message"):
				hud.call("set_message", "撤离点封锁中：通缉降至 4★ 后才能撤离", 2.8)
	if bool(_target_item.call("is_collected")) and _player_in_extraction and not AlertManager.is_extraction_locked():
		_on_victory()


func _process(delta: float) -> void:
	_update_tracers(delta)
	if _lamps.is_empty():
		return
	_lamp_cull_timer -= delta
	if _lamp_cull_timer > 0.0:
		return
	_lamp_cull_timer = Cfg.LAMP_CULL_INTERVAL
	_update_lamp_culling()


## 只保留离玩家最近的少量路灯点光源；灯头自发光仍全部保留。
## Compatibility 渲染器会为每个可见点光源增加逐像素开销，灯多时在 Web/手机上尤其明显。
## 灯光池固定可见，只移动/修改最近灯位，避免频繁切换可见性导致光源列表/着色器反复重建而卡顿。
func _update_lamp_culling() -> void:
	if _lamps.is_empty() or _lamp_positions.is_empty() or player == null:
		return
	var high: bool = _quality == QualityConfig.QUALITY_HIGH
	var max_visible: int = mini(Cfg.LAMP_MAX_VISIBLE_HIGH if high else Cfg.LAMP_MAX_VISIBLE_LOW, _lamps.size())
	var max_distance: float = Cfg.LAMP_ACTIVE_DISTANCE_HIGH if high else Cfg.LAMP_ACTIVE_DISTANCE_LOW
	var max_distance_sq: float = max_distance * max_distance
	var p: Vector3 = player.global_position
	var best_indices: Array[int] = []
	var best_distances: Array[float] = []
	for i in range(_lamp_positions.size()):
		var lamp_pos: Vector3 = _lamp_positions[i]
		var dx: float = p.x - lamp_pos.x
		var dz: float = p.z - lamp_pos.z
		var dist2: float = dx * dx + dz * dz
		if dist2 > max_distance_sq:
			continue
		var pos: int = 0
		while pos < best_distances.size() and best_distances[pos] <= dist2:
			pos += 1
		if pos < max_visible:
			best_indices.insert(pos, i)
			best_distances.insert(pos, dist2)
			if best_indices.size() > max_visible:
				best_indices.pop_back()
				best_distances.pop_back()
	for slot in range(_lamps.size()):
		var light := _lamps[slot] as OmniLight3D
		if light == null:
			continue
		if slot < best_indices.size():
			var lamp_index: int = best_indices[slot]
			light.position = _lamp_positions[lamp_index] + Vector3(0.0, 2.25, 0.0)
			light.light_color = _lamp_colors[lamp_index]
			light.light_energy = _lamp_energies[lamp_index]
			light.omni_range = _lamp_ranges[lamp_index]
		else:
			light.light_energy = 0.0


func _apply_cmdline_options() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--touch-ui":
			hud.set_touch_ui_forced(true)
		elif arg == "--debug":
			if not hud.is_debug_visible():
				hud.toggle_debug()


func _apply_seed_override() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			var parsed := int(arg.trim_prefix("--seed="))
			if parsed >= 0:
				var spec: Dictionary = MapGenerator.generate(parsed)
				if not spec.is_empty():
					Cfg.set_generated_level(spec)
					Cfg.set_current_level(Cfg.RANDOM_LEVEL_INDEX)


func _build_map_debug_text() -> String:
	if not bool(_level.get("generated", false)):
		return ""
	var event_names: Array = _level.get("event_names", [])
	var room_names: Array = _level.get("room_names", [])
	var event_parts := PackedStringArray()
	for event_name in event_names:
		event_parts.append(String(event_name))
	var room_parts := PackedStringArray()
	for room_name in room_names:
		room_parts.append(String(room_name))
	var text: String = "随机种子：%d   房间：%d   敌人：%d\n" % [
		int(_level.get("seed", 0)),
		int(_level.get("room_count", 0)),
		_enemies.size(),
	]
	text += "事件：%s\n" % ("、".join(event_parts) if not event_parts.is_empty() else "无")
	var room_line: String = "房间："
	for i in range(room_parts.size()):
		if i > 0 and i % 4 == 0:
			room_line += "\n      "
		elif i > 0:
			room_line += "、"
		room_line += room_parts[i]
	text += room_line + "\n"
	text += "关键路径：%s" % String(_level.get("key_path_summary", ""))
	return text


func _update_stone_pickups() -> void:
	if player == null or not is_instance_valid(player):
		return
	if player.has_method("is_hidden") and bool(player.call("is_hidden")):
		return
	if player.has_method("can_carry_more_stones") and not bool(player.call("can_carry_more_stones")):
		return
	for i in range(_stone_pickups.size() - 1, -1, -1):
		var pickup = _stone_pickups[i]
		if pickup == null or not is_instance_valid(pickup):
			_stone_pickups.remove_at(i)
			continue
		if _flat_distance(player.global_position, pickup.global_position) > Stealth.STONE_PICKUP_RADIUS:
			continue
		var amount_value: Variant = pickup.get("amount")
		var amount := 1 if amount_value == null else maxi(1, int(amount_value))
		var added: int = int(player.call("add_stones", amount))
		if added > 0:
			if pickup.has_method("collect"):
				pickup.call("collect")
			_stone_pickups.remove_at(i)
			AudioManager.play_sfx("pickup")


func _update_equipment_pickups() -> void:
	if player == null or not is_instance_valid(player):
		return
	if player.has_method("is_hidden") and bool(player.call("is_hidden")):
		return
	for i in range(_equipment_pickups.size() - 1, -1, -1):
		var pickup = _equipment_pickups[i]
		if pickup == null or not is_instance_valid(pickup):
			_equipment_pickups.remove_at(i)
			continue
		var radius := EquipmentCfg.PICKUP_RADIUS
		if pickup.get("pickup_radius") != null:
			radius = float(pickup.get("pickup_radius"))
		if _flat_distance(player.global_position, pickup.global_position) > radius:
			continue
		var kind := String(pickup.get("item_kind"))
		if kind == "pistol":
			if player.give_pistol():
				pickup.call("collect")
				_equipment_pickups.remove_at(i)
				AudioManager.play_sfx("pickup_equipment")
				if hud.has_method("set_message"):
					hud.call("set_message", "获得消音手枪（R 开枪，开枪会升星）", 3.2)
		elif kind == "ammo":
			var added := player.add_pistol_ammo(EquipmentCfg.PISTOL_PICKUP_AMMO)
			if added > 0:
				pickup.call("collect")
				_equipment_pickups.remove_at(i)
				AudioManager.play_sfx("pickup_equipment")
				if hud.has_method("set_message"):
					hud.call("set_message", "手枪弹药 +%d" % added, 2.4)


func _on_taser_requested() -> void:
	if _game_over or _victory or player == null:
		return
	player.use_taser()


func _on_pistol_requested() -> void:
	if _game_over or _victory or player == null:
		return
	player.fire_pistol()


func _on_taser_used(target: Node3D, from_position: Vector3, to_position: Vector3) -> void:
	AudioManager.play_sfx("taser")
	_play_tracer(from_position, to_position, Color(0.35, 0.95, 1.0, 1.0))
	if hud.has_method("set_message"):
		if target != null:
			hud.call("set_message", "电击命中：敌人眩晕 4 秒", 2.4)
		else:
			hud.call("set_message", "电击器已使用", 1.6)


func _on_pistol_fired(from_position: Vector3, to_position: Vector3) -> void:
	AudioManager.play_sfx("pistol")
	_play_tracer(from_position, to_position, Color(1.0, 0.78, 0.35, 1.0))
	if hud.has_method("set_message"):
		hud.call("set_message", "消音手枪开火：通缉 +1 星", 2.6)


## 电击/手枪弹道：提前创建并复用的网格与材质，避免开火瞬间临时建资源/编着色器造成卡顿。
func _build_tracers() -> void:
	_tracer_box = BoxMesh.new()
	_tracer_box.size = Vector3(0.055, 0.055, 1.0)
	_tracers.clear()
	_tracer_times.clear()
	for i in 4:
		var color := Color(0.35, 0.95, 1.0, 1.0) if i < 2 else Color(1.0, 0.78, 0.35, 1.0)
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = 2.5
		var mesh_instance := MeshInstance3D.new()
		mesh_instance.name = "Tracer_%d" % i
		mesh_instance.mesh = _tracer_box
		mesh_instance.material_override = material
		mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh_instance.visible = false
		add_child(mesh_instance)
		_tracers.append(mesh_instance)
		_tracer_times.append(0.0)


func _play_tracer(from_position: Vector3, to_position: Vector3, color: Color) -> void:
	var direction := to_position - from_position
	var length := direction.length()
	if length <= 0.05 or _tracers.is_empty():
		return
	var slot := 0
	var best_time := INF
	for i in range(_tracers.size()):
		if _tracer_times[i] <= 0.0:
			slot = i
			break
		if _tracer_times[i] < best_time:
			best_time = _tracer_times[i]
			slot = i
	var mesh_instance: MeshInstance3D = _tracers[slot]
	var material := mesh_instance.material_override as StandardMaterial3D
	if material != null:
		material.albedo_color = color
		material.emission = color
	mesh_instance.scale = Vector3(1.0, 1.0, length)
	mesh_instance.visible = true
	mesh_instance.global_position = (from_position + to_position) * 0.5
	var target_dir := direction.normalized()
	if absf(target_dir.dot(Vector3.UP)) < 0.98:
		mesh_instance.look_at(mesh_instance.global_position + target_dir, Vector3.UP)
	else:
		mesh_instance.rotation.x = PI * 0.5
	_tracer_times[slot] = 0.12


func _update_tracers(delta: float) -> void:
	for i in range(_tracers.size()):
		if _tracer_times[i] <= 0.0:
			continue
		_tracer_times[i] -= delta
		if _tracer_times[i] <= 0.0:
			_tracers[i].visible = false


## 首帧隐藏预热：把很少用到的瞬态效果（弹道、石子冲击环）先提交一次渲染，
## 并在 Web 端等首帧稳定后再撤掉 HTML 加载遮罩，避免“刚进去卡一下”。
func _begin_scene_warmup() -> void:
	_prewarm_transient_effects(true)
	await get_tree().process_frame
	await get_tree().process_frame
	_prewarm_transient_effects(false)
	await get_tree().create_timer(0.55).timeout
	_hide_web_loading()


func _prewarm_transient_effects(show_effects: bool) -> void:
	var origin := player.global_position if player != null else Vector3.ZERO
	if _stone_impact_ring != null:
		_stone_impact_ring.visible = show_effects
		if show_effects:
			_stone_impact_ring.position = Vector3(origin.x, 0.07, origin.z)
			_stone_impact_ring.scale = Vector3(0.4, 1.0, 0.4)
			if _stone_impact_material != null:
				_stone_impact_material.albedo_color = Color(0.55, 0.9, 1.0, 0.01)
	for i in range(_tracers.size()):
		var tracer := _tracers[i]
		tracer.visible = show_effects
		if show_effects:
			tracer.scale = Vector3(0.5, 0.5, 0.2)
			tracer.global_position = origin + Vector3(0.0, 0.65 + 0.05 * i, 0.0)
		_tracer_times[i] = 0.0


func _hide_web_loading() -> void:
	if not OS.has_feature("web"):
		return
	if not Engine.has_singleton("JavaScriptBridge"):
		return
	var bridge: Object = Engine.get_singleton("JavaScriptBridge")
	if bridge != null:
		bridge.call("eval", "window.qxHideLoading && window.qxHideLoading();")


func _on_landmine_exploded(world_position: Vector3, player_hit: bool) -> void:
	AudioManager.play_sfx("explosion")
	_play_explosion_effect(world_position)
	if camera_rig != null:
		camera_rig.add_shake(0.22, 0.42)
	if hud != null and hud.has_method("flash_screen"):
		hud.call("flash_screen", Color(1.0, 0.52, 0.18), 0.28 if player_hit else 0.16, 0.5)
	if hud.has_method("set_message"):
		if player_hit:
			hud.call("set_message", "被地雷炸晕！通缉 +1 星", 3.0)
		else:
			hud.call("set_message", "地雷爆炸！通缉 +1 星", 2.6)


## 地雷爆炸闪光：网格与材质在关卡加载时创建并预热，避免第一次爆炸时临时编译着色器而卡顿。
func _build_explosion_effect() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 0.25
	sphere.height = 0.5
	sphere.radial_segments = 8
	sphere.rings = 4
	_explosion_flash_material = StandardMaterial3D.new()
	_explosion_flash_material.albedo_color = Color(1.0, 0.55, 0.2, 0.0)
	_explosion_flash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_explosion_flash_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_explosion_flash_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_explosion_flash_material.disable_receive_shadows = true
	_explosion_flash = MeshInstance3D.new()
	_explosion_flash.name = "ExplosionFlash"
	_explosion_flash.mesh = sphere
	_explosion_flash.material_override = _explosion_flash_material
	_explosion_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_explosion_flash.visible = false
	_explosion_flash.scale = Vector3.ONE * 0.001
	add_child(_explosion_flash)
	_warmup_explosion_effect()


func _warmup_explosion_effect() -> void:
	if _explosion_flash == null:
		return
	_explosion_flash.global_position = player.global_position + Vector3(0.0, 0.35, 0.0)
	_explosion_flash.visible = true
	await get_tree().process_frame
	await get_tree().process_frame
	if _explosion_flash != null:
		_explosion_flash.visible = false


func _play_explosion_effect(center: Vector3) -> void:
	if _explosion_flash == null or _explosion_flash_material == null:
		return
	if _explosion_flash_tween != null and _explosion_flash_tween.is_valid():
		_explosion_flash_tween.kill()
	_explosion_flash_material.albedo_color = Color(1.0, 0.55, 0.2, 0.55)
	_explosion_flash.global_position = center + Vector3(0.0, 0.35, 0.0)
	_explosion_flash.scale = Vector3.ONE * 0.22
	_explosion_flash.visible = true
	_explosion_flash_tween = create_tween()
	_explosion_flash_tween.set_parallel(true)
	_explosion_flash_tween.tween_property(_explosion_flash, "scale", Vector3.ONE * (HazardCfg.LANDMINE_BLAST_RADIUS * 1.15), 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_explosion_flash_tween.tween_property(_explosion_flash_material, "albedo_color", Color(1.0, 0.55, 0.2, 0.0), 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_explosion_flash_tween.chain().tween_callback(_hide_explosion_flash)


func _hide_explosion_flash() -> void:
	if _explosion_flash != null:
		_explosion_flash.visible = false


func _build_stone_impact_effect() -> void:
	_stone_impact_ring = MeshInstance3D.new()
	_stone_impact_ring.name = "StoneImpactRing"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.25
	torus.outer_radius = 0.32
	torus.rings = 24
	torus.ring_segments = 6
	_stone_impact_ring.mesh = torus
	_stone_impact_material = StandardMaterial3D.new()
	_stone_impact_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_stone_impact_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_stone_impact_material.albedo_color = Color(0.55, 0.9, 1.0, 0.85)
	_stone_impact_material.no_depth_test = true
	_stone_impact_ring.material_override = _stone_impact_material
	_stone_impact_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stone_impact_ring.visible = false
	add_child(_stone_impact_ring)


func _on_stone_landed(world_position: Vector3) -> void:
	_play_stone_impact_effect(world_position)


func _play_stone_impact_effect(world_position: Vector3) -> void:
	if _stone_impact_ring == null or _stone_impact_material == null:
		return
	if _stone_impact_tween != null and _stone_impact_tween.is_valid():
		_stone_impact_tween.kill()
	_stone_impact_material.albedo_color = Color(0.55, 0.9, 1.0, 0.85)
	_stone_impact_ring.position = Vector3(world_position.x, 0.07, world_position.z)
	_stone_impact_ring.scale = Vector3(0.6, 1.0, 0.6)
	_stone_impact_ring.visible = true
	_stone_impact_tween = create_tween()
	_stone_impact_tween.set_parallel(true)
	_stone_impact_tween.tween_property(_stone_impact_ring, "scale", Vector3(3.2, 1.0, 3.2), 0.65)
	_stone_impact_tween.tween_property(_stone_impact_material, "albedo_color", Color(0.55, 0.9, 1.0, 0.0), 0.65)
	_stone_impact_tween.chain().tween_callback(_hide_stone_impact_effect)


func _hide_stone_impact_effect() -> void:
	if _stone_impact_ring != null:
		_stone_impact_ring.visible = false


## 交互键：退出躲藏 → 按距离选择最近的物资柜/躲藏柜/地雷。
func _on_interact_requested() -> void:
	if _game_over or _victory:
		return
	if player.has_method("is_hidden") and bool(player.call("is_hidden")):
		var cabinet: Node = player.call("get_hiding_cabinet")
		if cabinet != null and is_instance_valid(cabinet):
			var exit_position: Vector3 = cabinet.call("get_exit_position")
			cabinet.call("set_occupied", false)
			player.call("exit_hiding", exit_position)
		return
	if _searching_supply_cabinet != null or _searching_landmine != null:
		return
	var supply: Node = _find_nearest_supply_cabinet()
	var supply_distance := INF
	if supply != null:
		supply_distance = _flat_distance(player.global_position, supply.global_position)
	var hiding: Node = _find_nearest_hiding_cabinet()
	var hiding_distance := INF
	if hiding != null:
		hiding_distance = _flat_distance(player.global_position, hiding.global_position)
	var mine: Node3D = _find_nearest_landmine()
	var mine_distance := INF
	if mine != null:
		mine_distance = _flat_distance(player.global_position, mine.global_position)
	# 最近的可交互对象优先；距离相同时优先级：物资柜 > 躲藏柜 > 地雷。
	if supply != null and supply_distance <= hiding_distance and supply_distance <= mine_distance:
		_start_supply_search(supply)
		return
	if hiding != null and hiding_distance <= mine_distance:
		hiding.call("set_occupied", true)
		player.call("enter_hiding", hiding)
		return
	if mine != null:
		_start_landmine_defuse(mine)


func _on_throw_requested() -> void:
	if _game_over or _victory:
		return
	if not bool(player.call("consume_stone")):
		return
	var stone := StoneProjectileScript.new()
	_stone_counter += 1
	stone.name = "Stone_%d" % _stone_counter
	add_child(stone)
	stone.landed.connect(_on_stone_landed)
	stone.call("launch", player.call("get_throw_origin"), player.call("get_throw_target"))
	AudioManager.play_sfx("stone_throw")


func _on_enemy_captured() -> void:
	if _game_over or _victory:
		return
	# 被抓住先扣 1 颗心并进入 0.8 秒无敌；只有生命归零才会失败。
	if player.has_method("can_take_capture_damage") and not bool(player.call("can_take_capture_damage")):
		return
	if player.has_method("take_capture_damage") and not bool(player.call("take_capture_damage")):
		return
	for enemy in _enemies:
		if enemy != null and is_instance_valid(enemy) and enemy.has_method("release_capture"):
			enemy.call("release_capture")
	AudioManager.play_sfx("stun")
	if hud.has_method("flash_screen"):
		hud.call("flash_screen", Color(1.0, 0.28, 0.2, 1.0), 0.34, 0.55)
	if hud.has_method("set_message"):
		hud.call("set_message", "被守卫抓住了！失去 1 颗心，0.8 秒内无敌", 2.6)
	if int(player.call("get_health_halves")) <= 0:
		_trigger_failure()


func _trigger_failure() -> void:
	if _game_over or _victory:
		return
	_game_over = true
	_cancel_supply_search()
	_cancel_landmine_defuse()
	player.input_enabled = false
	player.velocity = Vector3.ZERO
	player.clear_joystick_input()
	for enemy in _enemies:
		if enemy != null and is_instance_valid(enemy):
			enemy.set_physics_process(false)
	AudioManager.stop_music()
	AudioManager.play_sfx("defeat")
	hud.show_failure()


func _on_target_collected() -> void:
	AudioManager.play_sfx("target_collected")
	if _extraction != null:
		_extraction.call("set_active", true)
	_update_objective_text()


func _on_victory() -> void:
	if _game_over or _victory:
		return
	_victory = true
	_cancel_supply_search()
	_cancel_landmine_defuse()
	player.input_enabled = false
	player.velocity = Vector3.ZERO
	player.clear_joystick_input()
	for enemy in _enemies:
		if enemy != null and is_instance_valid(enemy):
			enemy.set_physics_process(false)
	var generated := bool(_level.get("generated", false))
	var has_next := generated or Cfg.get_current_level_index() < Cfg.get_level_count() - 1
	if hud.has_method("set_next_level_available"):
		hud.call("set_next_level_available", has_next)
	if hud.has_method("get_next_level_button"):
		var next_button = hud.call("get_next_level_button")
		if next_button != null:
			next_button.text = "换一张地图" if generated else "下一关"
	AudioManager.stop_music()
	AudioManager.play_sfx("victory")
	hud.show_victory()


func _update_objective_text() -> void:
	if hud == null or _target_item == null:
		return
	if bool(_target_item.call("is_collected")):
		if AlertManager.is_extraction_locked():
			hud.set_objective_text("甩开通缉，等待撤离点解除封锁")
		else:
			hud.set_objective_text("前往撤离点")
	elif _player_in_extraction:
		hud.set_objective_text("先取得%s，再前往撤离点" % _target_name)
	else:
		hud.set_objective_text("取得%s" % _target_name)


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _on_restart_requested() -> void:
	AudioManager.play_sfx("ui_click")
	_game_over = false
	_victory = false
	get_tree().change_scene_to_file(TRAINING_YARD_SCENE)


func _on_menu_requested() -> void:
	AudioManager.play_sfx("ui_click")
	_game_over = false
	_victory = false
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)


func _on_next_level_requested() -> void:
	AudioManager.play_sfx("ui_click")
	if bool(_level.get("generated", false)):
		var spec: Dictionary = MapGenerator.generate(-1)
		if spec.is_empty():
			return
		Cfg.set_generated_level(spec)
		Cfg.set_current_level(Cfg.RANDOM_LEVEL_INDEX)
		_game_over = false
		_victory = false
		get_tree().change_scene_to_file(TRAINING_YARD_SCENE)
		return
	if Cfg.get_current_level_index() >= Cfg.get_level_count() - 1:
		return
	Cfg.set_current_level(Cfg.get_current_level_index() + 1)
	_game_over = false
	_victory = false
	get_tree().change_scene_to_file(TRAINING_YARD_SCENE)


func is_game_over() -> bool:
	return _game_over


func is_victory() -> bool:
	return _victory


func get_target_item() -> Node3D:
	return _target_item


func get_extraction_zone() -> Node3D:
	return _extraction


func get_quality() -> String:
	return _quality


func get_sun_light() -> DirectionalLight3D:
	return _sun


func get_environment() -> Environment:
	return _environment


func get_lamps() -> Array:
	return _lamps


func get_cabinets() -> Array:
	return _cabinets


func get_stone_pickups() -> Array:
	return _stone_pickups


func get_landmines() -> Array:
	return _landmines


func get_equipment_pickups() -> Array:
	return _equipment_pickups


func get_level_data() -> Dictionary:
	return _level


func get_level_name() -> String:
	return Cfg.get_level_name()


func is_generated_map() -> bool:
	return bool(_level.get("generated", false))


func get_map_seed() -> int:
	return int(_level.get("seed", 0))


func get_map_debug_text() -> String:
	return _build_map_debug_text()


func apply_quality(quality: String, save: bool = false) -> void:
	_quality = QualityConfig.normalize_quality(quality)
	var high := _quality == QualityConfig.QUALITY_HIGH
	if _sun != null:
		_sun.shadow_enabled = high
	if _environment != null:
		_environment.glow_enabled = high and Cfg.GLOW_ENABLED
	_update_lamp_culling()
	if hud != null:
		hud.set_quality_text(QualityConfig.get_quality_label(_quality))
	if save:
		QualityConfig.save_quality(_quality)


func _toggle_quality() -> void:
	apply_quality(QualityConfig.toggle_quality(_quality), true)


func _build_environment() -> void:
	var ambient_multiplier: float = float(_level.get("ambient_multiplier", 1.0))
	var fog_multiplier: float = float(_level.get("fog_multiplier", 1.0))
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Cfg.BACKGROUND_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Cfg.AMBIENT_COLOR
	env.ambient_light_energy = Cfg.AMBIENT_ENERGY * ambient_multiplier
	env.fog_enabled = Cfg.FOG_ENABLED
	env.fog_light_color = Cfg.FOG_LIGHT_COLOR
	env.fog_light_energy = Cfg.FOG_LIGHT_ENERGY * fog_multiplier
	env.fog_density = Cfg.FOG_DENSITY * fog_multiplier
	env.glow_enabled = Cfg.GLOW_ENABLED
	env.glow_intensity = Cfg.GLOW_INTENSITY
	env.glow_strength = Cfg.GLOW_STRENGTH
	env.glow_bloom = Cfg.GLOW_BLOOM
	env.glow_hdr_threshold = Cfg.GLOW_HDR_THRESHOLD
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	_environment = env
	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = Cfg.SUN_COLOR
	sun.light_energy = Cfg.SUN_ENERGY
	sun.rotation_degrees = Cfg.SUN_ROTATION_DEGREES
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = Cfg.SUN_SHADOW_MAX_DISTANCE
	sun.directional_shadow_split_1 = Cfg.SUN_SHADOW_SPLIT_1
	sun.shadow_bias = Cfg.SUN_SHADOW_BIAS
	sun.shadow_normal_bias = Cfg.SUN_SHADOW_NORMAL_BIAS
	_sun = sun
	add_child(sun)


func _build_ground() -> void:
	var ground := StaticBody3D.new()
	ground.name = "Ground"
	ground.collision_layer = 1
	ground.collision_mask = 1
	add_child(ground)

	var floor_rects: Array = _level.get("floor_rects", [])
	var map_size: Vector2 = Cfg.FLOOR_SIZE
	if _level.has("map_size"):
		var map_size_value: Vector2 = _level["map_size"]
		map_size = map_size_value
	if floor_rects.is_empty():
		var floor_mesh := MeshInstance3D.new()
		floor_mesh.name = "FloorMesh"
		var plane := PlaneMesh.new()
		plane.size = map_size
		floor_mesh.mesh = plane
		var shader_material := ShaderMaterial.new()
		shader_material.shader = load(FLOOR_SHADER) as Shader
		shader_material.set_shader_parameter("base_color", Cfg.FLOOR_BASE_COLOR)
		shader_material.set_shader_parameter("grid_color", Cfg.FLOOR_GRID_COLOR)
		shader_material.set_shader_parameter("cell_size", Cfg.FLOOR_GRID_CELL)
		shader_material.set_shader_parameter("floor_texture", TEX_FLOOR)
		floor_mesh.material_override = shader_material
		floor_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ground.add_child(floor_mesh)
	else:
		# 随机关地面矩形合并为单个网格 + 单个材质，用顶点色区分房间色调，减少 draw call 与材质切换。
		var floor_mesh := MeshInstance3D.new()
		floor_mesh.name = "FloorMesh"
		var floor_verts: PackedVector3Array = PackedVector3Array()
		var floor_normals: PackedVector3Array = PackedVector3Array()
		var floor_colors: PackedColorArray = PackedColorArray()
		for i in range(floor_rects.size()):
			var rect: Dictionary = floor_rects[i]
			var rect_size: Vector2 = rect["size"]
			var rect_pos_value: Vector3 = rect["pos"]
			var rect_color: Color = rect.get("color", Cfg.FLOOR_BASE_COLOR)
			var fx0: float = rect_pos_value.x - rect_size.x * 0.5
			var fx1: float = rect_pos_value.x + rect_size.x * 0.5
			var fz0: float = rect_pos_value.z - rect_size.y * 0.5
			var fz1: float = rect_pos_value.z + rect_size.y * 0.5
			var quad: Array[Vector3] = [
				Vector3(fx0, 0.0, fz0), Vector3(fx1, 0.0, fz0), Vector3(fx1, 0.0, fz1),
				Vector3(fx0, 0.0, fz0), Vector3(fx1, 0.0, fz1), Vector3(fx0, 0.0, fz1),
			]
			for point in quad:
				floor_verts.append(point)
				floor_normals.append(Vector3.UP)
				floor_colors.append(rect_color)
		var floor_arrays: Array = []
		floor_arrays.resize(Mesh.ARRAY_MAX)
		floor_arrays[Mesh.ARRAY_VERTEX] = floor_verts
		floor_arrays[Mesh.ARRAY_NORMAL] = floor_normals
		floor_arrays[Mesh.ARRAY_COLOR] = floor_colors
		var floor_array_mesh := ArrayMesh.new()
		floor_array_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, floor_arrays)
		var floor_material := ShaderMaterial.new()
		floor_material.shader = load(FLOOR_SHADER) as Shader
		floor_material.set_shader_parameter("use_vertex_color", true)
		floor_material.set_shader_parameter("base_color", Cfg.FLOOR_BASE_COLOR)
		floor_material.set_shader_parameter("grid_color", Cfg.FLOOR_GRID_COLOR)
		floor_material.set_shader_parameter("cell_size", Cfg.FLOOR_GRID_CELL)
		floor_material.set_shader_parameter("floor_texture", TEX_FLOOR)
		floor_array_mesh.surface_set_material(0, floor_material)
		floor_mesh.mesh = floor_array_mesh
		floor_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ground.add_child(floor_mesh)

	var floor_collision := CollisionShape3D.new()
	floor_collision.name = "FloorCollision"
	var box := BoxShape3D.new()
	box.size = Vector3(map_size.x, 0.5, map_size.y)
	floor_collision.shape = box
	floor_collision.position = Vector3(0.0, -0.25, 0.0)
	ground.add_child(floor_collision)

	var outside_mesh := MeshInstance3D.new()
	outside_mesh.name = "OutsideGround"
	var outside_plane := PlaneMesh.new()
	outside_plane.size = Vector2(maxf(64.0, map_size.x + 40.0), maxf(64.0, map_size.y + 40.0))
	outside_mesh.mesh = outside_plane
	outside_mesh.material_override = _get_material(Cfg.OUTSIDE_COLOR, 1.0)
	outside_mesh.position = Vector3(0.0, -0.03, 0.0)
	outside_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(outside_mesh)


func _build_walls() -> void:
	var walls := Node3D.new()
	walls.name = "Walls"
	add_child(walls)
	var outer_walls: Array = _level.get("outer_walls", Cfg.OUTER_WALLS)
	var inner_walls: Array = _level.get("inner_walls", [])
	var doorways: Array = _level.get("doorways", [])
	var generated: bool = bool(_level.get("generated", false))
	if generated:
		# 随机地图：内外墙同高同厚同色，合并为一组连续网格；门楣也在同一个网格里生成，
		# 不再使用叠在墙上的独立门框/门柱部件，避免接缝、缺口与共面闪烁。
		var combined_walls: Array = []
		combined_walls.append_array(outer_walls)
		combined_walls.append_array(inner_walls)
		_build_merged_walls(walls, "GeneratedWalls", combined_walls, Cfg.INNER_WALL_COLOR, true, doorways)
	else:
		_build_merged_walls(walls, "OuterWalls", outer_walls, Cfg.OUTER_WALL_COLOR, true, doorways)
		_build_merged_walls(walls, "InnerWalls", inner_walls, Cfg.INNER_WALL_COLOR, false, doorways)


func _build_merged_walls(parent: Node3D, group_name: String, wall_list: Array, color: Color, outer: bool, doorways: Array = []) -> void:
	if wall_list.is_empty():
		return
	var by_height: Dictionary = {}
	for wall_v in wall_list:
		var wall: Dictionary = wall_v
		var wall_size: Vector3 = wall["size"]
		var height_key: int = int(round(float(wall_size.y) * 1000.0))
		if not by_height.has(height_key):
			by_height[height_key] = []
		var group: Array = by_height[height_key]
		group.append(wall)
		by_height[height_key] = group
	var group_index: int = 0
	for height_key in by_height.keys():
		var wall_group: Array = by_height[height_key]
		var height: float = float(height_key) / 1000.0
		var body := StaticBody3D.new()
		body.name = "%s_%d" % [group_name, group_index]
		body.collision_layer = 1
		body.collision_mask = 1
		parent.add_child(body)
		var rects: Array = []
		for i in range(wall_group.size()):
			var wall: Dictionary = wall_group[i]
			var center: Vector3 = wall["pos"]
			var wall_size: Vector3 = wall["size"]
			rects.append({
				"x0": center.x - wall_size.x * 0.5,
				"x1": center.x + wall_size.x * 0.5,
				"z0": center.z - wall_size.z * 0.5,
				"z1": center.z + wall_size.z * 0.5,
			})
			var collision := CollisionShape3D.new()
			collision.name = "Collision_%d" % i
			collision.position = center
			var shape := BoxShape3D.new()
			shape.size = wall_size
			collision.shape = shape
			body.add_child(collision)
		var merged_mesh := _build_merged_wall_mesh(rects, height, color, outer, doorways)
		if merged_mesh != null:
			var mesh_instance := MeshInstance3D.new()
			mesh_instance.name = "Mesh"
			mesh_instance.mesh = merged_mesh
			body.add_child(mesh_instance)
		group_index += 1


func _build_merged_wall_mesh(rects: Array, height: float, color: Color, outer: bool, doorways: Array = []) -> ArrayMesh:
	if rects.is_empty():
		return null
	# 把墙体和每个门洞上方的门楣当作同一组轴对齐盒体求并集（3D 体素合并），
	# 只生成外露面；这样墙顶、门楣顶与门洞侧壁共享完全相同的顶点坐标，
	# 既没有重复面（不会共面闪烁），也没有独立门框压墙造成的接缝。
	var expanded_rects: Array = _expand_wall_rects_for_corners(rects, doorways)
	var boxes: Array = []
	for rect_v in expanded_rects:
		var rect: Dictionary = rect_v
		boxes.append({
			"x0": float(rect["x0"]),
			"x1": float(rect["x1"]),
			"z0": float(rect["z0"]),
			"z1": float(rect["z1"]),
			"y0": 0.0,
			"y1": height,
		})
	var door_bottom: float = WALL_DOOR_OPENING_HEIGHT
	if door_bottom < 0.5 or height < door_bottom + 0.15:
		door_bottom = 0.0
	if door_bottom > 0.0:
		for doorway_v in doorways:
			if not doorway_v is Dictionary:
				continue
			var doorway: Dictionary = doorway_v
			var pos: Vector3 = doorway.get("pos", Vector3.ZERO)
			var axis: String = String(doorway.get("axis", "x"))
			var width: float = float(doorway.get("width", MapSpec.CELL_SIZE))
			var half_thickness: float = MapSpec.WALL_INTERIOR_THICKNESS * 0.5
			if axis == "x":
				boxes.append({
					"x0": pos.x - width * 0.5,
					"x1": pos.x + width * 0.5,
					"z0": pos.z - half_thickness,
					"z1": pos.z + half_thickness,
					"y0": door_bottom,
					"y1": height,
				})
			else:
				boxes.append({
					"x0": pos.x - half_thickness,
					"x1": pos.x + half_thickness,
					"z0": pos.z - width * 0.5,
					"z1": pos.z + width * 0.5,
					"y0": door_bottom,
					"y1": height,
				})
	var plinth_top: float = WALL_PLINTH_HEIGHT if height > WALL_PLINTH_HEIGHT * 2.0 else 0.0
	var cap_bottom: float = height - WALL_CAP_BAND_HEIGHT if height > WALL_CAP_BAND_HEIGHT * 2.0 else height
	var x_values: Array[float] = []
	var z_values: Array[float] = []
	var y_values: Array[float] = []
	for box_v in boxes:
		var box: Dictionary = box_v
		x_values.append(float(box["x0"]))
		x_values.append(float(box["x1"]))
		z_values.append(float(box["z0"]))
		z_values.append(float(box["z1"]))
		y_values.append(float(box["y0"]))
		y_values.append(float(box["y1"]))
	if plinth_top > 0.01:
		y_values.append(plinth_top)
	if cap_bottom > 0.01 and cap_bottom < height - 0.01:
		y_values.append(cap_bottom)
	x_values.sort()
	z_values.sort()
	y_values.sort()
	var xs: Array[float] = _dedupe_sorted_floats(x_values)
	var zs: Array[float] = _dedupe_sorted_floats(z_values)
	var ys: Array[float] = _dedupe_sorted_floats(y_values)
	var occupied: Dictionary = {}
	for iy in range(ys.size() - 1):
		var layer_y0: float = ys[iy]
		var layer_y1: float = ys[iy + 1]
		var layer_mid: float = (layer_y0 + layer_y1) * 0.5
		var layer_boxes: Array = []
		for box_v in boxes:
			var box: Dictionary = box_v
			if layer_mid > float(box["y0"]) + 0.0001 and layer_mid < float(box["y1"]) - 0.0001:
				layer_boxes.append(box)
		if layer_boxes.is_empty():
			continue
		for ix in range(xs.size() - 1):
			var cx: float = (xs[ix] + xs[ix + 1]) * 0.5
			for iz in range(zs.size() - 1):
				var cz: float = (zs[iz] + zs[iz + 1]) * 0.5
				for box_v in layer_boxes:
					var box: Dictionary = box_v
					if cx > float(box["x0"]) - 0.0001 and cx < float(box["x1"]) + 0.0001 and cz > float(box["z0"]) - 0.0001 and cz < float(box["z1"]) + 0.0001:
						occupied[Vector3i(ix, iy, iz)] = true
						break
	var top_verts: Array[Vector3] = []
	var top_normals: Array[Vector3] = []
	var top_uvs: Array[Vector2] = []
	var side_verts: Array[Vector3] = []
	var side_normals: Array[Vector3] = []
	var side_uvs: Array[Vector2] = []
	var plinth_verts: Array[Vector3] = []
	var plinth_normals: Array[Vector3] = []
	var plinth_uvs: Array[Vector2] = []
	var cap_verts: Array[Vector3] = []
	var cap_normals: Array[Vector3] = []
	var cap_uvs: Array[Vector2] = []
	for cell_v in occupied.keys():
		var cell: Vector3i = cell_v
		var x0: float = xs[cell.x]
		var x1: float = xs[cell.x + 1]
		var z0: float = zs[cell.z]
		var z1: float = zs[cell.z + 1]
		var y0: float = ys[cell.y]
		var y1: float = ys[cell.y + 1]
		if not occupied.has(Vector3i(cell.x, cell.y + 1, cell.z)):
			_append_mesh_quad(top_verts, top_normals, top_uvs, Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(x0, y1, z1), Vector3.UP)
		if not occupied.has(Vector3i(cell.x, cell.y - 1, cell.z)):
			# 门楣底面（门洞顶）向下，使用与墙面相同的石材。
			_append_mesh_quad(side_verts, side_normals, side_uvs, Vector3(x0, y0, z0), Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y0, z0), Vector3.DOWN)
		if y1 <= plinth_top + 0.001:
			_append_wall_cell_sides(plinth_verts, plinth_normals, plinth_uvs, occupied, cell, xs, zs, ys)
		elif y0 >= cap_bottom - 0.001:
			_append_wall_cell_sides(cap_verts, cap_normals, cap_uvs, occupied, cell, xs, zs, ys)
		else:
			_append_wall_cell_sides(side_verts, side_normals, side_uvs, occupied, cell, xs, zs, ys)

	var stone: Color = Color(0.62, 0.61, 0.59, 1.0).lerp(color, 0.10)
	if outer:
		stone = stone.darkened(0.10)
	var cap_color := Color(0.80, 0.79, 0.76, 1.0)
	var plinth_color := Color(0.34, 0.35, 0.38, 1.0)
	var side_material := _get_textured_material("wall_side_stone", stone, 0.88, TEX_WALL_PANEL, 0.0, 0.62, true, false)
	var top_material := _get_textured_material("wall_cap_top", cap_color, 0.78, TEX_WALL_TOP, 0.0, 0.58, true, false)
	var cap_material := _get_textured_material("wall_cap_band", cap_color.darkened(0.03), 0.80, TEX_WALL_TOP, 0.0, 0.66, true, false)
	var plinth_material := _get_textured_material("wall_plinth", plinth_color, 0.92, TEX_WALL_PANEL, 0.0, 0.85, true, false)
	var mesh := ArrayMesh.new()
	_add_wall_surface(mesh, side_verts, side_normals, side_uvs, side_material)
	_add_wall_surface(mesh, plinth_verts, plinth_normals, plinth_uvs, plinth_material)
	_add_wall_surface(mesh, cap_verts, cap_normals, cap_uvs, cap_material)
	_add_wall_surface(mesh, top_verts, top_normals, top_uvs, top_material)
	return mesh


func _append_wall_cell_sides(
	vertices: Array[Vector3],
	normals: Array[Vector3],
	uvs: Array[Vector2],
	occupied: Dictionary,
	cell: Vector3i,
	xs: Array[float],
	zs: Array[float],
	ys: Array[float]
) -> void:
	var x0: float = xs[cell.x]
	var x1: float = xs[cell.x + 1]
	var z0: float = zs[cell.z]
	var z1: float = zs[cell.z + 1]
	var y0: float = ys[cell.y]
	var y1: float = ys[cell.y + 1]
	if not occupied.has(Vector3i(cell.x - 1, cell.y, cell.z)):
		_append_mesh_quad(vertices, normals, uvs, Vector3(x0, y1, z0), Vector3(x0, y1, z1), Vector3(x0, y0, z1), Vector3(x0, y0, z0), Vector3.LEFT)
	if not occupied.has(Vector3i(cell.x + 1, cell.y, cell.z)):
		_append_mesh_quad(vertices, normals, uvs, Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3.RIGHT)
	if not occupied.has(Vector3i(cell.x, cell.y, cell.z - 1)):
		_append_mesh_quad(vertices, normals, uvs, Vector3(x1, y1, z0), Vector3(x0, y1, z0), Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3.FORWARD)
	if not occupied.has(Vector3i(cell.x, cell.y, cell.z + 1)):
		_append_mesh_quad(vertices, normals, uvs, Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(x1, y0, z1), Vector3(x0, y0, z1), Vector3.BACK)


func _add_wall_surface(mesh: ArrayMesh, vertices: Array[Vector3], normals: Array[Vector3], uvs: Array[Vector2], material: Material) -> void:
	if vertices.is_empty():
		return
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array(vertices)
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array(normals)
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array(uvs)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(mesh.get_surface_count() - 1, material)


func _expand_wall_rects_for_corners(rects: Array, doorways: Array = []) -> Array:
	var expanded_rects: Array = []
	for i in range(rects.size()):
		var rect: Dictionary = rects[i]
		var x0: float = float(rect["x0"])
		var x1: float = float(rect["x1"])
		var z0: float = float(rect["z0"])
		var z1: float = float(rect["z1"])
		var width: float = x1 - x0
		var depth: float = z1 - z0
		var thickness: float = minf(width, depth)
		var expanded: Dictionary = rect.duplicate()
		var extension: float = thickness * 0.5
		if width >= depth:
			var center_z: float = (z0 + z1) * 0.5
			if _has_perpendicular_wall_end(rects, i, x1, center_z, true):
				if not _rect_overlaps_doorway(x1, x1 + extension, z0, z1, doorways):
					expanded["x1"] = x1 + extension
			if _has_perpendicular_wall_end(rects, i, x0, center_z, true):
				if not _rect_overlaps_doorway(x0 - extension, x0, z0, z1, doorways):
					expanded["x0"] = x0 - extension
		else:
			var center_x: float = (x0 + x1) * 0.5
			if _has_perpendicular_wall_end(rects, i, center_x, z1, false):
				if not _rect_overlaps_doorway(x0, x1, z1, z1 + extension, doorways):
					expanded["z1"] = z1 + extension
			if _has_perpendicular_wall_end(rects, i, center_x, z0, false):
				if not _rect_overlaps_doorway(x0, x1, z0 - extension, z0, doorways):
					expanded["z0"] = z0 - extension
		expanded_rects.append(expanded)
	return expanded_rects


func _rect_overlaps_doorway(x0: float, x1: float, z0: float, z1: float, doorways: Array) -> bool:
	for doorway_v in doorways:
		if not doorway_v is Dictionary:
			continue
		var doorway: Dictionary = doorway_v
		var pos: Vector3 = doorway.get("pos", Vector3.ZERO)
		var axis: String = String(doorway.get("axis", "x"))
		var width: float = float(doorway.get("width", MapSpec.CELL_SIZE))
		var half_thickness: float = MapSpec.WALL_INTERIOR_THICKNESS * 0.5
		var ox0: float
		var ox1: float
		var oz0: float
		var oz1: float
		if axis == "x":
			ox0 = pos.x - width * 0.5
			ox1 = pos.x + width * 0.5
			oz0 = pos.z - half_thickness
			oz1 = pos.z + half_thickness
		else:
			ox0 = pos.x - half_thickness
			ox1 = pos.x + half_thickness
			oz0 = pos.z - width * 0.5
			oz1 = pos.z + width * 0.5
		var overlap_x: float = minf(x1, ox1) - maxf(x0, ox0)
		var overlap_z: float = minf(z1, oz1) - maxf(z0, oz0)
		if overlap_x > 0.01 and overlap_z > 0.01:
			return true
	return false


func _has_perpendicular_wall_end(rects: Array, skip_index: int, point_x: float, point_z: float, want_vertical: bool) -> bool:
	for j in range(rects.size()):
		if j == skip_index:
			continue
		var other: Dictionary = rects[j]
		var x0: float = float(other["x0"])
		var x1: float = float(other["x1"])
		var z0: float = float(other["z0"])
		var z1: float = float(other["z1"])
		var width: float = x1 - x0
		var depth: float = z1 - z0
		if want_vertical:
			if depth <= width:
				continue
			var center_x: float = (x0 + x1) * 0.5
			if absf(center_x - point_x) > 0.01:
				continue
			if absf(z0 - point_z) <= 0.01 or absf(z1 - point_z) <= 0.01:
				return true
		else:
			if width <= depth:
				continue
			var center_z: float = (z0 + z1) * 0.5
			if absf(center_z - point_z) > 0.01:
				continue
			if absf(x0 - point_x) <= 0.01 or absf(x1 - point_x) <= 0.01:
				return true
	return false


func _dedupe_sorted_floats(values: Array[float]) -> Array[float]:
	var result: Array[float] = []
	for value in values:
		if result.is_empty() or absf(value - result[result.size() - 1]) > 0.001:
			result.append(value)
	return result


func _append_mesh_quad(vertices: Array[Vector3], normals: Array[Vector3], uvs: Array[Vector2], p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, normal: Vector3) -> void:
	vertices.append(p0)
	vertices.append(p1)
	vertices.append(p2)
	vertices.append(p0)
	vertices.append(p2)
	vertices.append(p3)
	uvs.append(_wall_uv(p0, normal))
	uvs.append(_wall_uv(p1, normal))
	uvs.append(_wall_uv(p2, normal))
	uvs.append(_wall_uv(p0, normal))
	uvs.append(_wall_uv(p2, normal))
	uvs.append(_wall_uv(p3, normal))
	for i in range(6):
		normals.append(normal)


## 墙体合并网格的盒投影 UV（单位：米）：贴在墙面/顶面的世界坐标平面，配合材质 uv1_scale 使用。
func _wall_uv(point: Vector3, normal: Vector3) -> Vector2:
	if absf(normal.y) > 0.5:
		return Vector2(point.x, point.z)
	if absf(normal.x) > 0.5:
		return Vector2(point.z, -point.y)
	return Vector2(point.x, -point.y)


func _build_props() -> void:
	var props := Node3D.new()
	props.name = "Props"
	add_child(props)
	var prop_list: Array = _level.get("props", [])
	for i in prop_list.size():
		var data: Dictionary = prop_list[i]
		_add_box_prop(props, "Crate_%d" % i, data["pos"], data["size"], data["color"])
	var barrel_list: Array = _level.get("barrels", [])
	for i in barrel_list.size():
		var data: Dictionary = barrel_list[i]
		_add_barrel(props, "Barrel_%d" % i, data["pos"], data["radius"], data["height"], data["color"])


func _build_cabinets() -> void:
	var root := Node3D.new()
	root.name = "Cabinets"
	add_child(root)
	var cabinet_list: Array = _level.get("cabinets", [])
	for i in cabinet_list.size():
		var data: Dictionary = cabinet_list[i]
		var cabinet := HidingCabinetScript.new()
		cabinet.name = "Cabinet_%d" % i
		var position_data: Vector3 = data.get("position", Vector3.ZERO)
		cabinet.position = Vector3(position_data.x, 0.0, position_data.z)
		cabinet.call("configure", data)
		root.add_child(cabinet)
		_cabinets.append(cabinet)


func _build_stones() -> void:
	var root := Node3D.new()
	root.name = "StonePickups"
	add_child(root)
	var stone_list: Array = _level.get("stones", [])
	for i in stone_list.size():
		var data: Dictionary = stone_list[i]
		var pickup := StonePickupScript.new()
		pickup.name = "StonePickup_%d" % i
		var position_data: Vector3 = data.get("position", Vector3.ZERO)
		pickup.position = Vector3(position_data.x, 0.0, position_data.z)
		pickup.call("configure", data)
		root.add_child(pickup)
		_stone_pickups.append(pickup)


func _find_nearest_landmine() -> Node3D:
	var best: Node3D = null
	var best_distance: float = HazardCfg.LANDMINE_DEFUSE_DISTANCE
	for mine_v in _landmines:
		if mine_v == null or not is_instance_valid(mine_v) or not mine_v is Node3D:
			continue
		var mine := mine_v as Node3D
		if mine.has_method("is_triggered") and bool(mine.call("is_triggered")):
			continue
		var distance := _flat_distance(player.global_position, mine.global_position)
		if distance <= best_distance:
			best_distance = distance
			best = mine
	return best


func _build_supply_cabinets() -> void:
	var root := Node3D.new()
	root.name = "SupplyCabinets"
	add_child(root)
	var cabinet_list: Array = _level.get("supply_cabinets", [])
	for i in cabinet_list.size():
		var data_v: Variant = cabinet_list[i]
		var position_data := Vector3.ZERO
		if data_v is Vector3:
			position_data = data_v as Vector3
		elif data_v is Dictionary:
			position_data = (data_v as Dictionary).get("position", Vector3.ZERO)
		else:
			continue
		var cabinet := SupplyCabinetScript.new()
		cabinet.name = "SupplyCabinet_%d" % i
		cabinet.position = Vector3(position_data.x, 0.0, position_data.z)
		cabinet.connect("search_finished", _on_supply_cabinet_search_finished.bind(cabinet))
		root.add_child(cabinet)
		_supply_cabinets.append(cabinet)


func _find_nearest_supply_cabinet() -> Node:
	var best: Node = null
	var best_distance: float = HealthCfg.SUPPLY_CABINET_INTERACT_DISTANCE
	for cabinet_v in _supply_cabinets:
		if cabinet_v == null or not is_instance_valid(cabinet_v) or not cabinet_v is Node3D:
			continue
		var cabinet := cabinet_v as Node3D
		if cabinet.has_method("is_searched") and bool(cabinet.call("is_searched")):
			continue
		var distance := _flat_distance(player.global_position, cabinet.global_position)
		if distance <= best_distance:
			best_distance = distance
			best = cabinet
	return best


func _find_nearest_hiding_cabinet() -> Node:
	var best: Node = null
	var best_distance: float = Stealth.CABINET_INTERACT_DISTANCE
	for cabinet_v in _cabinets:
		if cabinet_v == null or not is_instance_valid(cabinet_v):
			continue
		if bool(cabinet_v.call("is_occupied")):
			continue
		var distance := _flat_distance(player.global_position, cabinet_v.global_position)
		if distance <= best_distance:
			best_distance = distance
			best = cabinet_v
	return best


func _start_supply_search(cabinet: Node) -> void:
	if cabinet == null or not is_instance_valid(cabinet):
		return
	if not bool(cabinet.call("begin_search", player.global_position)):
		return
	_searching_supply_cabinet = cabinet
	AudioManager.play_sfx("ui_click")
	if hud.has_method("set_message"):
		hud.call("set_message", "正在搜索物资柜…（保持靠近，不要移动）", 1.4)
	if hud.has_method("set_search_progress"):
		hud.call("set_search_progress", 0.0)


func _cancel_supply_search() -> void:
	if _searching_supply_cabinet != null and is_instance_valid(_searching_supply_cabinet):
		if _searching_supply_cabinet.has_method("cancel_search"):
			_searching_supply_cabinet.call("cancel_search")
	_searching_supply_cabinet = null
	if hud != null and hud.has_method("set_search_progress"):
		hud.call("set_search_progress", 0.0)


func _update_supply_cabinet_search(delta: float) -> void:
	if _searching_supply_cabinet == null:
		return
	if not is_instance_valid(_searching_supply_cabinet):
		_searching_supply_cabinet = null
		if hud != null and hud.has_method("set_search_progress"):
			hud.call("set_search_progress", 0.0)
		return
	if player.has_method("is_stunned") and bool(player.call("is_stunned")):
		_cancel_supply_search()
		if hud.has_method("set_message"):
			hud.call("set_message", "搜索被打断", 1.6)
		return
	var status: String = String(_searching_supply_cabinet.call("update_search", delta, player.global_position))
	if status == "progress":
		if hud.has_method("set_search_progress"):
			hud.call("set_search_progress", float(_searching_supply_cabinet.call("get_search_progress")))
	elif status == "cancel":
		_searching_supply_cabinet = null
		if hud.has_method("set_search_progress"):
			hud.call("set_search_progress", 0.0)
		if hud.has_method("set_message"):
			hud.call("set_message", "搜索被打断", 1.6)
	elif status == "done":
		# search_finished 信号已经同步触发，_on_supply_cabinet_search_finished 里生成药包。
		_searching_supply_cabinet = null
		if hud.has_method("set_search_progress"):
			hud.call("set_search_progress", 0.0)
	elif status == "idle":
		_searching_supply_cabinet = null
		if hud.has_method("set_search_progress"):
			hud.call("set_search_progress", 0.0)


func _on_supply_cabinet_search_finished(dropped: bool, cabinet: Node) -> void:
	if _game_over or _victory:
		return
	if not dropped:
		AudioManager.play_sfx("ui_click")
		if hud.has_method("set_message"):
			hud.call("set_message", "物资柜是空的", 2.0)
		return
	var kind: String = HealthCfg.pick_random_kind(_loot_rng)
	var drop_position := Vector3.ZERO
	if cabinet != null and is_instance_valid(cabinet):
		drop_position = cabinet.call("get_drop_position")
	_spawn_medkit(kind, drop_position)
	var info: Dictionary = HealthCfg.get_medkit_info(kind)
	AudioManager.play_sfx("pickup")
	if hud.has_method("set_message"):
		hud.call("set_message", "物资柜掉出了%s：%s" % [String(info.get("name", "药包")), String(info.get("description", ""))], 3.0)


func _spawn_medkit(kind: String, spawn_position: Vector3) -> void:
	_medkit_counter += 1
	var medkit := MedkitPickupScript.new()
	medkit.name = "Medkit_%d" % _medkit_counter
	medkit.position = Vector3(spawn_position.x, 0.0, spawn_position.z)
	medkit.call("configure", kind)
	add_child(medkit)
	_medkits.append(medkit)


func _update_medkit_pickups() -> void:
	for i in range(_medkits.size() - 1, -1, -1):
		var medkit_v = _medkits[i]
		if medkit_v == null or not is_instance_valid(medkit_v) or not medkit_v is Node3D:
			_medkits.remove_at(i)
			continue
		var medkit := medkit_v as Node3D
		if _flat_distance(player.global_position, medkit.global_position) > HealthCfg.MEDKIT_PICKUP_RADIUS:
			continue
		_collect_medkit(medkit)
		_medkits.remove_at(i)
		medkit.queue_free()


func _collect_medkit(medkit: Node3D) -> void:
	var kind: String = "small"
	if medkit.has_method("get_kind"):
		kind = String(medkit.call("get_kind"))
	var info: Dictionary = HealthCfg.get_medkit_info(kind)
	var display_name := String(info.get("name", "药包"))
	var used: bool = bool(player.call("add_medkit", kind, 1))
	if not used:
		if hud.has_method("set_message"):
			hud.call("set_message", "生命已满，%s 未生效" % display_name, 2.0)
		return
	AudioManager.play_sfx("pickup")
	if kind == HealthCfg.MEDKIT_KIND_MEDIUM:
		if hud.has_method("set_message"):
			hud.call("set_message", "使用%s：6 秒内持续恢复 1.5 颗心（不会被打断）" % display_name, 2.8)
	elif kind == HealthCfg.MEDKIT_KIND_SMALL:
		if hud.has_method("set_message"):
			hud.call("set_message", "%s已存入背包：按 3 使用（回复 1 颗心）" % display_name, 2.8)
	else:
		if hud.has_method("set_message"):
			hud.call("set_message", "%s已存入背包：按 4 使用（回复全部生命）" % display_name, 2.8)


func _on_inventory_slot_requested(slot_index: int) -> void:
	if _game_over or _victory:
		return
	var slots: Array = player.call("get_inventory_slots")
	if slot_index < 0 or slot_index >= slots.size():
		return
	var slot: Dictionary = slots[slot_index]
	var item_id: String = String(slot.get("id", ""))
	if item_id == "":
		return
	if bool(player.call("use_inventory_slot", slot_index)):
		return
	var info: Dictionary = InventoryCfg.get_item(item_id)
	var max_halves: int = int(player.call("get_max_health_halves"))
	var message: String = String(info.get("fail_message", "现在无法使用该道具"))
	if int(player.call("get_health_halves")) >= max_halves:
		message = "生命已满"
	AudioManager.play_sfx("ui_click")
	if hud.has_method("set_message"):
		hud.call("set_message", message, 1.6)


func _on_player_inventory_item_used(item_id: String) -> void:
	var info: Dictionary = InventoryCfg.get_item(item_id)
	AudioManager.play_sfx("pickup")
	if hud.has_method("set_message"):
		hud.call("set_message", String(info.get("use_message", "已使用道具")), 2.0)


func _start_landmine_defuse(mine: Node) -> void:
	if mine == null or not is_instance_valid(mine):
		return
	if player.has_method("is_stunned") and bool(player.call("is_stunned")):
		return
	if not bool(mine.call("begin_defuse", player.global_position)):
		return
	_searching_landmine = mine
	if hud.has_method("set_search_progress"):
		hud.call("set_search_progress", 0.0, "拆除地雷…")
	if hud.has_method("set_message"):
		hud.call("set_message", "正在拆除地雷…（保持不动，1 秒）", 1.4)


func _cancel_landmine_defuse() -> void:
	if _searching_landmine != null and is_instance_valid(_searching_landmine):
		if _searching_landmine.has_method("cancel_defuse"):
			_searching_landmine.call("cancel_defuse")
	_searching_landmine = null
	if hud != null and hud.has_method("set_search_progress"):
		hud.call("set_search_progress", 0.0)


func _update_landmine_defuse(delta: float) -> void:
	if _searching_landmine == null:
		return
	if not is_instance_valid(_searching_landmine):
		_searching_landmine = null
		if hud != null and hud.has_method("set_search_progress"):
			hud.call("set_search_progress", 0.0)
		return
	if player.has_method("is_stunned") and bool(player.call("is_stunned")):
		_cancel_landmine_defuse()
		if hud.has_method("set_message"):
			hud.call("set_message", "拆除被打断", 1.6)
		return
	var status: String = String(_searching_landmine.call("update_defuse", delta, player.global_position))
	if status == "progress":
		if hud.has_method("set_search_progress"):
			hud.call("set_search_progress", float(_searching_landmine.call("get_defuse_progress")), "拆除地雷…")
	elif status == "cancel":
		_searching_landmine = null
		if hud.has_method("set_search_progress"):
			hud.call("set_search_progress", 0.0)
		if hud.has_method("set_message"):
			hud.call("set_message", "拆除被打断", 1.6)
	elif status == "done":
		var mine: Node = _searching_landmine
		_searching_landmine = null
		_landmines.erase(mine)
		if is_instance_valid(mine):
			mine.queue_free()
		if hud.has_method("set_search_progress"):
			hud.call("set_search_progress", 0.0)
		AudioManager.play_sfx("pickup")
		if hud.has_method("set_message"):
			hud.call("set_message", "已拆除地雷", 1.8)
	else:
		_searching_landmine = null
		if hud.has_method("set_search_progress"):
			hud.call("set_search_progress", 0.0)


func _build_hazard_zones() -> void:
	var root := Node3D.new()
	root.name = "HazardZones"
	add_child(root)
	var zone_list: Array = _level.get("hazard_zones", [])
	for i in zone_list.size():
		var data_v: Variant = zone_list[i]
		var data: Dictionary
		if data_v is Dictionary:
			data = data_v as Dictionary
		else:
			continue
		var zone := HazardZoneScript.new()
		zone.name = "HazardZone_%d" % i
		var zone_position: Vector3 = data.get("position", Vector3.ZERO)
		zone.position = Vector3(zone_position.x, 0.0, zone_position.z)
		zone.call("configure", data)
		root.add_child(zone)
		_hazard_zones.append(zone)


func _update_hazard_zones(delta: float) -> void:
	if _hazard_zones.is_empty():
		return
	if player.has_method("is_hidden") and bool(player.call("is_hidden")):
		return
	for zone_v in _hazard_zones:
		if zone_v == null or not is_instance_valid(zone_v):
			continue
		var zone: Node3D = zone_v as Node3D
		var damage: int = int(zone.call("update_hazard", delta, player.global_position))
		if damage > 0:
			_apply_hazard_damage(zone, damage)
			if _game_over or _victory:
				return


func _apply_hazard_damage(zone: Node3D, halves: int) -> void:
	var lost: int = 0
	if player.has_method("apply_damage"):
		lost = int(player.call("apply_damage", halves))
	if lost <= 0:
		return
	var zone_type: String = String(zone.call("get_zone_type"))
	if hud.has_method("flash_screen"):
		hud.call("flash_screen", HazardZoneCfg.get_zone_color(zone_type), 0.30, 0.5)
	if hud.has_method("set_message"):
		hud.call("set_message", HazardZoneCfg.get_damage_message(zone_type) % lost, 2.2)
	if int(player.call("get_health_halves")) <= 0:
		_trigger_failure()


func get_supply_cabinets() -> Array:
	return _supply_cabinets


func get_medkits() -> Array:
	return _medkits


func _set_hud_hearts() -> void:
	if hud.has_method("set_hearts"):
		hud.call("set_hearts", player.get_health_halves(), player.get_max_health_halves())


func _build_landmines() -> void:
	var root := Node3D.new()
	root.name = "Landmines"
	add_child(root)
	var mine_list: Array = _level.get("landmines", [])
	for i in mine_list.size():
		var mine_data: Variant = mine_list[i]
		var data: Dictionary
		if mine_data is Vector3:
			data = {"position": mine_data}
		elif mine_data is Dictionary:
			data = mine_data as Dictionary
		else:
			continue
		var mine = LandmineScript.new()
		mine.name = "Landmine_%d" % i
		var position_data: Vector3 = data.get("position", Vector3.ZERO)
		mine.position = Vector3(position_data.x, 0.0, position_data.z)
		mine.call("configure", data)
		mine.connect("exploded", _on_landmine_exploded)
		root.add_child(mine)
		_landmines.append(mine)


func _build_equipment_pickups() -> void:
	var root := Node3D.new()
	root.name = "EquipmentPickups"
	add_child(root)
	var pickup_list: Array = _level.get("weapon_pickups", [])
	for i in pickup_list.size():
		var data: Dictionary = pickup_list[i]
		var pickup = EquipmentPickupScript.new()
		pickup.name = "EquipmentPickup_%d" % i
		var position_data: Vector3 = data.get("position", Vector3.ZERO)
		pickup.position = Vector3(position_data.x, 0.0, position_data.z)
		if pickup.has_method("configure"):
			pickup.call("configure", data)
		root.add_child(pickup)
		_equipment_pickups.append(pickup)


func _build_lamps() -> void:
	var lamps_root := Node3D.new()
	lamps_root.name = "Lamps"
	add_child(lamps_root)
	var lamp_list: Array = _level.get("lamps", [])
	for i in lamp_list.size():
		_add_lamp(lamps_root, "Lamp_%d" % i, lamp_list[i])
	if not _lamp_positions.is_empty():
		_build_lamp_lights(lamps_root)


func _build_lamp_lights(parent: Node3D) -> void:
	var count: int = Cfg.LAMP_MAX_VISIBLE_HIGH
	for i in range(count):
		var light := OmniLight3D.new()
		light.name = "LampLight_%d" % i
		light.omni_attenuation = 1.1
		light.shadow_enabled = false
		light.light_energy = 0.0
		light.visible = true
		light.position = Vector3(0.0, 2.25, 0.0)
		parent.add_child(light)
		_lamps.append(light)


func _add_lamp(parent: Node3D, lamp_name: String, data: Dictionary) -> void:
	var post: Vector3 = data["post"]
	var color: Color = data["color"]
	var lamp := Node3D.new()
	lamp.name = lamp_name
	lamp.position = Vector3(post.x, 0.0, post.z)
	parent.add_child(lamp)

	var model := ENV_LAMP_SCENE.instantiate() as Node3D
	model.name = "Model"
	lamp.add_child(model)
	var metal_material := _get_textured_material(
		"lamp_metal", Color(0.19, 0.20, 0.22, 1.0), 0.52, TEX_METAL_DRUM, 0.45, 1.25, false
	)
	var glass_color := Color(1.0, 0.72, 0.36, 1.0).lerp(color, 0.25)
	var glass_material := _get_emissive_material(glass_color, 2.4)
	_apply_lamp_materials(model, metal_material, glass_material)

	_lamp_positions.append(Vector3(post.x, 0.0, post.z))
	_lamp_colors.append(color)
	_lamp_energies.append(float(data.get("energy", 1.2)))
	_lamp_ranges.append(float(data.get("range", 6.0)))


func _apply_lamp_materials(node: Node, metal_material: Material, glass_material: Material) -> void:
	if node is GeometryInstance3D:
		var is_glass := String(node.name).to_lower().contains("glass")
		(node as GeometryInstance3D).material_override = glass_material if is_glass else metal_material
		if is_glass:
			(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		_apply_lamp_materials(child, metal_material, glass_material)


func _build_target_and_extraction() -> void:
	var target_data: Dictionary = _level.get("target_item", {})
	_target_item = TargetItemScript.new()
	_target_item.name = "TargetItem"
	_target_item.position = target_data.get("position", Vector3.ZERO)
	_target_item.call("configure", target_data)
	add_child(_target_item)

	var extraction_data: Dictionary = _level.get("extraction", {})
	_extraction = ExtractionScript.new()
	_extraction.name = "ExtractionZone"
	_extraction.position = extraction_data.get("position", Vector3.ZERO)
	_extraction.call("configure", extraction_data)
	add_child(_extraction)


func _add_box_prop(parent: Node3D, prop_name: String, center: Vector3, size: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.name = prop_name
	body.position = center
	body.collision_layer = 1
	body.collision_mask = 1
	parent.add_child(body)
	var is_wooden := color.r > color.b * 1.12
	if is_wooden:
		var crate_color := color.lerp(Color(0.98, 0.93, 0.85, 1.0), 0.80)
		var crate_material := _get_textured_material(
			"crate_wood",
			crate_color,
			0.82,
			TEX_WOOD,
			0.0,
			0.95,
			false
		)
		_spawn_model(
			body,
			ENV_CRATE_SCENE,
			"Model",
			Vector3(0.0, -size.y * 0.5, 0.0),
			size,
			crate_material,
			true
		)
	else:
		var barrier_color := color.lerp(Color(0.86, 0.82, 0.76, 1.0), 0.85)
		var barrier_material := _get_textured_material(
			"barrier_stone",
			barrier_color,
			0.88,
			TEX_WALL_PANEL,
			0.0,
			0.62,
			false
		)
		_spawn_model(body, ENV_BEAM_SCENE, "Model", Vector3.ZERO, size, barrier_material, true)
	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)


func _add_barrel(parent: Node3D, prop_name: String, center: Vector3, radius: float, height: float, color: Color) -> void:
	var body := StaticBody3D.new()
	body.name = prop_name
	body.position = center
	body.collision_layer = 1
	body.collision_mask = 1
	parent.add_child(body)

	var barrel_color := color.lerp(Color(0.86, 0.84, 0.80, 1.0), 0.72)
	var barrel_material := _get_textured_material(
		"barrel_metal",
		barrel_color,
		0.58,
		TEX_METAL_DRUM,
		0.28,
		0.9,
		false
	)
	_spawn_model(
		body,
		ENV_BARREL_SCENE,
		"Model",
		Vector3(0.0, -height * 0.5, 0.0),
		Vector3(radius * 2.0, height, radius * 2.0),
		barrel_material,
		true
	)

	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	collision.shape = shape
	body.add_child(collision)


func _place_player() -> void:
	var spawn: Vector3 = _level.get("player_spawn", Vector3.ZERO)
	var yaw := float(_level.get("player_yaw_degrees", 180.0))
	player.place_at(spawn, yaw)
	camera_rig.snap_to_target()


func _spawn_enemies() -> void:
	_enemies_root = Node3D.new()
	_enemies_root.name = "Enemies"
	add_child(_enemies_root)
	var enemy_list: Array = _level.get("enemies", [])
	for i in enemy_list.size():
		var spawn_data: Dictionary = enemy_list[i]
		if not spawn_data.has("position") or not spawn_data.has("patrol_points"):
			continue
		var enemy: Node = EnemyScene.instantiate()
		_enemies_root.add_child(enemy)
		var start_pos: Vector3 = spawn_data["position"]
		var start_yaw: float = float(spawn_data.get("yaw_degrees", 0.0))
		var patrol: Array = spawn_data["patrol_points"]
		enemy.call("configure", start_pos, start_yaw, patrol, player)
		if enemy.has_method("set_vision_phase_offset"):
			enemy.call("set_vision_phase_offset", float(i) * EnemyCfg.VISION_PHASE_STEP)
		_connect_enemy_signals(enemy)
		_enemies.append(enemy)


func _on_enemy_state_changed(state: int) -> void:
	match state:
		EnemyScript.State.SUSPICIOUS:
			AudioManager.play_sfx("suspicious")
		EnemyScript.State.DISCOVERED:
			AudioManager.play_sfx("discovered")
		EnemyScript.State.CHASE:
			AudioManager.play_sfx("chase")
		EnemyScript.State.SEARCH:
			AudioManager.play_sfx("search")


func _on_wanted_level_changed(level: int) -> void:
	if level > _last_wanted_level:
		AudioManager.play_sfx("wanted_up")
	elif level <= 0 and _last_wanted_level > 0:
		AudioManager.play_sfx("wanted_clear")
	elif level < _last_wanted_level and level > 0:
		AudioManager.play_sfx("pickup")
	var previous_level := _last_wanted_level
	_last_wanted_level = level
	if _extraction != null and _extraction.has_method("set_locked"):
		_extraction.call("set_locked", AlertManager.is_extraction_locked())
	if level <= 0:
		_remove_reinforcements()
	else:
		_ensure_reinforcements(level)
	_update_objective_text()
	_refresh_enemy_vision_visuals()
	if hud.has_method("set_message"):
		if level >= WantedCfg.MAX_STARS:
			hud.call("set_message", "全城通缉！撤离点暂时封锁，5 秒未被发现后降至 4★", 3.4)
		elif previous_level >= WantedCfg.MAX_STARS and level == WantedCfg.FIVE_STAR_DEESCALATE_TO:
			hud.call("set_message", "通缉降至 4★，撤离点封锁解除", 3.0)
		elif level == WantedCfg.EXTRACTION_LOCK_STAR - 1 and previous_level < level:
			hud.call("set_message", "4★ 通缉：增援警力已出动！", 2.8)
		elif level < previous_level and level > 0:
			hud.call("set_message", "通缉降至 %d★，继续脱离视线" % level, 2.4)
		elif level <= 0 and previous_level > 0:
			hud.call("set_message", "已摆脱通缉", 2.2)


func _on_player_hidden_changed(hidden: bool) -> void:
	AudioManager.play_sfx("hide" if hidden else "unhide")


func _on_player_stunned_changed(stunned: bool) -> void:
	if stunned:
		AudioManager.play_sfx("stun")


func _connect_enemy_signals(enemy: Node) -> void:
	if enemy.has_signal("captured_player"):
		enemy.connect("captured_player", _on_enemy_captured)
	if enemy.has_signal("state_changed"):
		enemy.connect("state_changed", _on_enemy_state_changed)


func _refresh_enemy_vision_visuals() -> void:
	for enemy in _enemies:
		if enemy != null and is_instance_valid(enemy) and enemy.has_method("refresh_vision_visuals_now"):
			enemy.call("refresh_vision_visuals_now")


func _cleanup_reinforcement_tracking() -> void:
	for i in range(_reinforcement_enemies.size() - 1, -1, -1):
		var enemy = _reinforcement_enemies[i]
		if enemy == null or not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
			_reinforcement_enemies.remove_at(i)


func _ensure_reinforcements(level: int) -> void:
	if _enemies_root == null or level < WantedCfg.EXTRACTION_LOCK_STAR - 1:
		return
	_cleanup_reinforcement_tracking()
	var target_count: int = WantedCfg.REINFORCEMENTS_AT_FIVE_STARS if level >= WantedCfg.MAX_STARS else WantedCfg.REINFORCEMENTS_AT_FOUR_STARS
	var live_enemy_count := 0
	for enemy in _enemies:
		if enemy != null and is_instance_valid(enemy) and not enemy.is_queued_for_deletion():
			live_enemy_count += 1
	while _reinforcement_enemies.size() < target_count and live_enemy_count < WantedCfg.MAX_TOTAL_ENEMIES:
		var spawn: Dictionary = _pick_reinforcement_spawn()
		if spawn.is_empty():
			break
		_spawn_reinforcement(spawn)
		live_enemy_count += 1


func _spawn_reinforcement(spawn: Dictionary) -> Node:
	var enemy: Node = EnemyScene.instantiate()
	_enemies_root.add_child(enemy)
	enemy.call("configure", spawn["position"], float(spawn.get("yaw_degrees", 0.0)), spawn["patrol_points"], player)
	if enemy.has_method("set_reinforcement"):
		enemy.call("set_reinforcement", true)
	if enemy.has_method("set_vision_phase_offset"):
		enemy.call("set_vision_phase_offset", float(_enemies.size()) * EnemyCfg.VISION_PHASE_STEP)
	_connect_enemy_signals(enemy)
	_enemies.append(enemy)
	_reinforcement_enemies.append(enemy)
	if AlertManager.get_wanted_level() >= 2 and AlertManager.has_shared_last_seen() and enemy.has_method("order_search"):
		enemy.call("order_search", AlertManager.get_shared_last_seen(), AlertManager.get_wanted_level() >= 3)
	if enemy.has_method("refresh_vision_visuals_now"):
		enemy.call("refresh_vision_visuals_now")
	return enemy


func _pick_reinforcement_spawn() -> Dictionary:
	if _level.is_empty() or player == null:
		return {}
	var far_candidates: Array = []
	var all_candidates: Array = []
	var base_enemies: Array = _level.get("enemies", [])
	for enemy_data_v in base_enemies:
		if not enemy_data_v is Dictionary:
			continue
		var enemy_data: Dictionary = enemy_data_v
		var route: Array = []
		for point_v in enemy_data.get("patrol_points", []):
			if point_v is Vector3:
				route.append(point_v)
		if route.is_empty() and enemy_data.has("position"):
			route.append(enemy_data["position"])
		if route.is_empty():
			continue
		for start_index in range(route.size()):
			var start_point: Vector3 = route[start_index]
			var player_distance := _flat_distance(start_point, player.global_position)
			if player_distance < WantedCfg.REINFORCEMENT_HARD_MIN_PLAYER_DISTANCE:
				continue
			var rotated_route: Array = []
			for offset in range(route.size()):
				rotated_route.append(route[(start_index + offset) % route.size()])
			var yaw_degrees := 0.0
			if rotated_route.size() > 1:
				var next_point: Vector3 = rotated_route[1]
				yaw_degrees = rad_to_deg(atan2(next_point.x - start_point.x, next_point.z - start_point.z))
			var candidate: Dictionary = {
				"position": Vector3(start_point.x, 0.05, start_point.z),
				"yaw_degrees": yaw_degrees,
				"patrol_points": rotated_route,
				"player_distance": player_distance,
			}
			all_candidates.append(candidate)
			if player_distance >= WantedCfg.REINFORCEMENT_MIN_PLAYER_DISTANCE:
				far_candidates.append(candidate)
	var pool: Array = far_candidates if not far_candidates.is_empty() else all_candidates
	if pool.is_empty():
		return {}
	pool.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["player_distance"]) > float(b["player_distance"])
	)
	for candidate in pool:
		if not _is_reinforcement_spawn_clear(candidate["position"]):
			continue
		return candidate
	return {}


func _is_reinforcement_spawn_clear(position: Vector3) -> bool:
	for enemy in _enemies:
		if enemy == null or not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
			continue
		if _flat_distance(position, enemy.global_position) < WantedCfg.REINFORCEMENT_MIN_ENEMY_DISTANCE:
			return false
	return true


func _remove_reinforcements() -> void:
	for enemy in _reinforcement_enemies:
		if enemy != null and is_instance_valid(enemy):
			_enemies.erase(enemy)
			AlertManager.unregister_enemy(enemy)
			enemy.queue_free()
	_reinforcement_enemies.clear()


func get_enemies() -> Array:
	return _enemies


func get_reinforcement_count() -> int:
	var count := 0
	for enemy in _reinforcement_enemies:
		if enemy != null and is_instance_valid(enemy) and not enemy.is_queued_for_deletion():
			count += 1
	return count


func _get_textured_material(
	prefix: String,
	color: Color,
	roughness: float,
	texture: Texture2D,
	metallic: float,
	uv_scale: float,
	disable_receive_shadows: bool,
	triplanar: bool = true
) -> StandardMaterial3D:
	var key := "%s_%s_%s_%s_%s_%s_%s_%s" % [
		prefix,
		color.to_html(true),
		str(roughness),
		texture.resource_path,
		str(metallic),
		str(uv_scale),
		str(disable_receive_shadows),
		str(triplanar),
	]
	if _textured_materials.has(key):
		return _textured_materials[key] as StandardMaterial3D
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.albedo_texture = texture
	material.roughness = roughness
	material.metallic = metallic
	material.uv1_triplanar = triplanar
	material.uv1_world_triplanar = triplanar
	if triplanar:
		material.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)
	else:
		material.uv1_scale = Vector3(uv_scale, uv_scale, 1.0)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	material.disable_receive_shadows = disable_receive_shadows
	_textured_materials[key] = material
	return material


func _spawn_model(
	parent: Node,
	scene: PackedScene,
	model_name: String,
	model_position: Vector3,
	model_scale: Vector3,
	material: Material,
	cast_shadow: bool = true
) -> Node3D:
	var model := scene.instantiate() as Node3D
	if model == null:
		return null
	model.name = model_name
	model.position = model_position
	model.scale = model_scale
	parent.add_child(model)
	_apply_model_material(model, material)
	if not cast_shadow:
		_disable_model_shadows(model)
	return model


func _apply_model_material(node: Node, material: Material) -> void:
	if material == null:
		return
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_override = material
	for child in node.get_children():
		_apply_model_material(child, material)


func _disable_model_shadows(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		_disable_model_shadows(child)


func _get_material(color: Color, roughness: float = 0.9) -> StandardMaterial3D:
	var key := color.to_html(true) + "_" + str(roughness)
	if _materials.has(key):
		return _materials[key] as StandardMaterial3D
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = 0.0
	_materials[key] = material
	return material


func _get_emissive_material(color: Color, energy: float) -> StandardMaterial3D:
	var key := "e_" + color.to_html(true) + "_" + str(energy)
	if _emissive_materials.has(key):
		return _emissive_materials[key] as StandardMaterial3D
	var material := StandardMaterial3D.new()
	material.albedo_color = color.darkened(0.3)
	material.roughness = 0.35
	material.metallic = 0.1
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	_emissive_materials[key] = material
	return material
