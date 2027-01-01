extends SceneTree

## 阶段 3 无界面集成测试：巡逻、距离/角度/遮挡视线、警觉上涨/衰减、起疑/发现状态、
## 蹲下降低上涨速度、噪音引敌、地面视野与 F3 调试显示、HUD 与全局警戒管理器。
## 运行：godot --headless --fixed-fps 60 --path . --script tools/stage3_test.gd

const LEVEL_PATH := "res://scenes/game/training_yard.tscn"
const EnemyCfg := preload("res://config/enemy_config.gd")
const MovementCfg := preload("res://config/movement_config.gd")
const LevelCfg := preload("res://config/level_config.gd")

var _failures: Array[String] = []
var _passes := 0
var _noise_events: Array = []
var _alert_manager = null


func _check(condition: bool, label: String) -> void:
	if condition:
		_passes += 1
		print("  [PASS] ", label)
	else:
		_failures.append(label)
		print("  [FAIL] ", label)


func _approx(value: float, target: float, tolerance: float) -> bool:
	return absf(value - target) <= tolerance


func _wait_physics(frames: int) -> void:
	for _i in range(frames):
		await physics_frame


func _wait_process(frames: int) -> void:
	for _i in range(frames):
		await process_frame


func _on_noise_emitted(noise_position: Vector3, radius: float, source: Node) -> void:
	_noise_events.append({"position": noise_position, "radius": radius, "source": source})


func _set_player_mode(player, target: String) -> void:
	if player.get_move_mode_name() == target:
		return
	if player.get_move_mode_name() == "蹲下":
		player.toggle_crouch()
	elif player.get_move_mode_name() == "奔跑":
		player.toggle_sprint()
	if target == "蹲下":
		player.toggle_crouch()
	elif target == "奔跑":
		player.toggle_sprint()


func _finish() -> void:
	print("  PASS=%d FAIL=%d" % [_passes, _failures.size()])
	if _failures.is_empty():
		print("STAGE3_OK")
		quit(0)
	else:
		print("STAGE3_FAILED: ", _failures)
		quit(1)


func _initialize() -> void:
	var sound_events: Node = root.get_node_or_null("SoundEvents")
	var alert_manager: Node = root.get_node_or_null("AlertManager")
	_check(sound_events != null and alert_manager != null, "autoload SoundEvents / AlertManager 存在")
	_alert_manager = alert_manager
	if sound_events != null:
		sound_events.connect("noise_emitted", Callable(self, "_on_noise_emitted"))

	var packed: PackedScene = load(LEVEL_PATH)
	if packed == null:
		push_error("无法加载训练场：" + LEVEL_PATH)
		quit(1)
		return
	var yard: Node = packed.instantiate()
	root.add_child(yard)
	await _wait_physics(5)
	await _wait_process(5)

	var player = yard.get_node_or_null("Player")
	var hud = yard.get_node_or_null("HUD")
	var enemies: Array = yard.get_enemies()
	_check(player != null and hud != null and enemies.size() == 1, "训练场含 Player/HUD 与 1 名敌人")
	if player == null or hud == null or enemies.size() != 1:
		_finish()
		return
	var enemy = enemies[0]

	print("== 敌人创建与配置 ==")
	_check(enemy.is_in_group("enemy"), "敌人加入 enemy 分组")
	_check(enemy.collision_layer == EnemyCfg.COLLISION_LAYER and enemy.collision_mask == EnemyCfg.COLLISION_MASK, "敌人碰撞层/遮罩正确")
	_check(enemy.state == 0 and enemy.get_state_name() == "巡逻", "敌人初始为巡逻")
	_check(enemy.get_alert_ratio() == 0.0 and enemy.get_alert_icon_text() == "", "初始警觉为 0 且无状态符号")
	_check(_alert_manager.get_enemy_count() == 1, "全局警戒管理器登记 1 名敌人")
	var model: Node3D = enemy.get_node_or_null("Model") as Node3D
	_check(model != null and is_equal_approx(model.scale.x, EnemyCfg.MODEL_SCALE), "敌人使用低多边形模型并按配置缩放")
	var anim_players := model.find_children("*", "AnimationPlayer", true, false) if model != null else []
	_check(not anim_players.is_empty(), "敌人模型含 AnimationPlayer")
	if not anim_players.is_empty():
		var enemy_ap: AnimationPlayer = anim_players[0] as AnimationPlayer
		_check(enemy_ap.has_animation(EnemyCfg.ANIM_IDLE) and enemy_ap.has_animation(EnemyCfg.ANIM_WALK), "敌人复用 stealth/idle 与 stealth/walk")
	var weapons_hidden := true
	for mesh_name in EnemyCfg.WEAPON_MESH_NAMES:
		var node := model.find_child(String(mesh_name), true, false) if model != null else null
		if node == null or not (node is MeshInstance3D) or (node as MeshInstance3D).visible:
			weapons_hidden = false
	_check(weapons_hidden, "敌人武器与盾牌网格已隐藏")
	var vision: MeshInstance3D = enemy.get_vision_mesh()
	_check(vision != null and vision.mesh != null and vision.mesh.get_surface_count() >= 1, "地面视野扇形网格已生成")
	_check(enemy.get_debug_ray_count() == EnemyCfg.VISION_RAYS + 1, "视野采样射线数为 %d" % (EnemyCfg.VISION_RAYS + 1))

	print("== 路点巡逻 ==")
	player.place_at(Vector3(-10.5, 0.02, -7.5), 180.0)
	await _wait_physics(2)
	var waypoints: Array = LevelCfg.ENEMY_SPAWNS[0]["patrol_points"]
	var visited: Array[bool] = []
	for _i in range(waypoints.size()):
		visited.append(false)
	var patrol_state_ok := true
	var reached_other := false
	var looped_back := false
	var max_abs_y := 0.0
	for _frame in range(1800):
		await physics_frame
		if enemy.state != 0:
			patrol_state_ok = false
		if enemy.get_alert_ratio() > 0.001:
			patrol_state_ok = false
		max_abs_y = maxf(max_abs_y, absf(enemy.global_position.y))
		for i in range(waypoints.size()):
			var wp: Vector3 = waypoints[i]
			var wp_dist: float = Vector2(enemy.global_position.x - wp.x, enemy.global_position.z - wp.z).length()
			if wp_dist <= 0.5:
				if i == 0:
					if reached_other:
						looped_back = true
					visited[0] = true
				else:
					visited[i] = true
		if not reached_other:
			reached_other = visited[1] and visited[2] and visited[3] and visited[4]
		if looped_back:
			break
	_check(reached_other, "敌人沿巡逻路线经过 4 个后续路点")
	_check(looped_back, "敌人绕回起点，路点循环正常")
	_check(patrol_state_ok, "巡逻全程保持巡逻状态且警觉为 0")
	_check(max_abs_y < 0.15, "敌人贴地稳定（|y| < 0.15）")

	print("== 视线判断：距离 + 角度 + 射线遮挡 ==")
	enemy.configure(Vector3(0.0, 0.02, 6.5), 270.0, [], player)
	player.place_at(Vector3(-1.5, 0.02, 6.5), 180.0)
	await _wait_physics(4)
	_check(enemy.can_see_player() and enemy.get_vision_status_text() == "可见", "视线内、角度内、无遮挡 → 可见")
	_check(_approx(enemy.get_distance_to_player(), 1.5, 0.1), "距离计算正确（约 1.5 米）")

	enemy.configure(Vector3(0.0, 0.02, 6.5), 270.0, [], player)
	player.place_at(Vector3(0.0, 0.02, 7.8), 180.0)
	await _wait_physics(20)
	_check(not enemy.can_see_player() and enemy.get_vision_status_text() == "角度外", "角度外 → 不可见")
	_check(enemy.get_alert_ratio() <= 0.001, "角度外警觉不上升")

	enemy.configure(Vector3(0.0, 0.02, 6.5), 270.0, [], player)
	player.place_at(Vector3(-8.5, 0.02, 6.6), 180.0)
	await _wait_physics(20)
	_check(not enemy.can_see_player() and enemy.get_vision_status_text() == "距离外", "超出视野距离 → 不可见")
	_check(enemy.get_alert_ratio() <= 0.001, "距离外警觉不上升")

	enemy.configure(Vector3(5.0, 0.02, 2.0), 270.0, [], player)
	player.place_at(Vector3(2.0, 0.02, 2.0), 180.0)
	await _wait_physics(20)
	_check(not enemy.can_see_player() and enemy.get_vision_status_text() == "遮挡", "墙后视线被遮挡 → 不可见")
	_check(enemy.get_alert_ratio() <= 0.001, "墙后警觉不上升")
	player.place_at(Vector3(4.0, 0.02, 2.0), 180.0)
	await _wait_physics(4)
	_check(enemy.can_see_player() and enemy.get_vision_status_text() == "可见", "无遮挡近处 → 可见")

	print("== 警觉上涨与状态切换（近处约 0.5 秒） ==")
	enemy.configure(Vector3(0.0, 0.02, 6.5), 270.0, [], player)
	player.place_at(Vector3(-1.5, 0.02, 6.5), 180.0)
	var near_frames := 0
	var saw_suspicious := false
	var saw_question := false
	for i in range(240):
		await physics_frame
		if enemy.is_suspicious():
			saw_suspicious = true
			if enemy.get_alert_icon_text() == "?":
				saw_question = true
		if enemy.get_alert_ratio() >= 0.999:
			near_frames = i + 1
			break
	var near_time: float = float(near_frames) / 60.0
	print("  近距（1.5 米）满警觉：帧=%d 时间=%.3f 秒" % [near_frames, near_time])
	_check(near_frames > 0, "近距警觉达到满值")
	_check(near_time >= 0.40 and near_time <= 0.65, "近处约 0.5 秒满警觉（实测 %.3f 秒）" % near_time)
	_check(saw_suspicious and saw_question, "上涨途中进入起疑（?）")
	await _wait_physics(2)
	_check(enemy.is_discovered() and enemy.get_state_symbol() == "!" and enemy.get_alert_icon_text() == "!", "满值后进入发现（!）")
	_check(_alert_manager.get_discovered_count() == 1 and _alert_manager.get_global_alert() > 0.99, "全局警戒管理器汇总发现状态")

	print("== 警觉上涨与状态切换（远处约 2.5 秒） ==")
	enemy.configure(Vector3(0.0, 0.02, 6.5), 270.0, [], player)
	player.place_at(Vector3(-7.45, 0.02, 6.6), 180.0)
	var far_frames := 0
	for i in range(300):
		await physics_frame
		if enemy.is_discovered():
			far_frames = i + 1
			break
	var far_time: float = float(far_frames) / 60.0
	print("  远处（约 7.45 米）满警觉：帧=%d 时间=%.3f 秒" % [far_frames, far_time])
	_check(far_frames > 0, "远距警觉达到满值")
	_check(far_time >= 2.25 and far_time <= 2.80, "远处约 2.5 秒满警觉（实测 %.3f 秒）" % far_time)
	_check(far_time > near_time * 3.5, "距离越远警觉上涨越慢")
	_check(enemy.is_discovered(), "远距满值后进入发现状态")

	print("== 离开视野后的衰减与返回巡逻 ==")
	player.place_at(Vector3(4.0, 0.02, 2.0), 180.0)
	await _wait_physics(60)
	var decayed: float = enemy.get_alert_ratio()
	print("  离开视野 1 秒后警觉=%.3f" % decayed)
	_check(_approx(decayed, 1.0 - EnemyCfg.ALERT_DECAY_PER_SECOND, 0.06), "离开视野后约 0.22/秒下降")
	_check(enemy.is_discovered(), "1 秒后仍处于发现状态")
	var fall_frames := 0
	for i in range(180):
		await physics_frame
		if enemy.is_suspicious():
			fall_frames = i + 1
			break
	_check(fall_frames > 0, "警觉下降后从发现回落到起疑")
	_check(enemy.get_alert_ratio() <= EnemyCfg.DISCOVERED_EXIT_THRESHOLD + 0.01 and enemy.get_alert_ratio() >= EnemyCfg.DISCOVERED_EXIT_THRESHOLD - 0.08, "发现→起疑阈值约 0.65")
	_check(enemy.get_alert_icon_text() == "?", "回落到起疑时状态符号变为 ?")
	var patrol_frames := 0
	for i in range(300):
		await physics_frame
		if enemy.state == 0:
			patrol_frames = i + 1
			break
	_check(patrol_frames > 0, "警觉继续下降后回到巡逻")
	_check(enemy.get_alert_ratio() <= EnemyCfg.SUSPICION_EXIT_THRESHOLD + 0.005, "回到巡逻时警觉不高于 0.06")
	_check(enemy.get_alert_icon_text() == "", "回到巡逻后状态符号清空")
	_check(_alert_manager.get_discovered_count() == 0 and _alert_manager.get_global_alert() <= 0.07, "全局警戒管理器回落")

	print("== 蹲下降低警觉上涨速度 ==")
	_set_player_mode(player, "站立")
	enemy.configure(Vector3(0.0, 0.02, 6.5), 270.0, [], player)
	player.place_at(Vector3(-1.5, 0.02, 6.5), 180.0)
	_set_player_mode(player, "蹲下")
	await _wait_physics(2)
	var crouch_frames := 0
	for i in range(300):
		await physics_frame
		if enemy.get_alert_ratio() >= 0.999:
			crouch_frames = i + 1
			break
	var crouch_time: float = float(crouch_frames) / 60.0
	print("  蹲下近距满警觉：帧=%d 时间=%.3f 秒" % [crouch_frames, crouch_time])
	_check(crouch_frames > 0, "蹲下时警觉仍可达到满值")
	_check(crouch_time >= 0.78 and crouch_time <= 1.20, "蹲下约 0.9 秒满警觉（实测 %.3f 秒）" % crouch_time)
	_check(crouch_time > near_time * 1.5, "蹲下让警觉上涨明显更慢")
	_set_player_mode(player, "站立")

	print("== 奔跑噪音引来敌人 ==")
	enemy.configure(Vector3(0.0, 0.02, 6.5), 90.0, [], player)
	player.place_at(Vector3(-4.0, 0.02, 6.5), 180.0)
	_set_player_mode(player, "奔跑")
	_noise_events.clear()
	await _wait_physics(2)
	Input.action_press("move_up")
	await _wait_physics(20)
	Input.action_release("move_up")
	_set_player_mode(player, "站立")
	var sprint_noise_ok := false
	var sprint_radius := 0.0
	var noise_pos := Vector3.ZERO
	for event in _noise_events:
		var ev: Dictionary = event
		if ev["source"] == player:
			sprint_noise_ok = true
			sprint_radius = float(ev["radius"])
			noise_pos = ev["position"]
	_check(sprint_noise_ok, "奔跑移动通过 SoundEvents 发出噪音事件")
	_check(_approx(sprint_radius, MovementCfg.SPRINT_NOISE_RADIUS, 0.001), "奔跑噪音半径约 %.1f 米" % MovementCfg.SPRINT_NOISE_RADIUS)
	_check(enemy.is_suspicious() and enemy.is_investigating(), "敌人听到奔跑声进入起疑并前往调查")
	_check(enemy.get_alert_ratio() > 0.05, "听到噪音后警觉上升")
	player.place_at(Vector3(-10.5, 0.02, -7.5), 180.0)
	await _wait_physics(2)
	var start_for_noise: Vector3 = enemy.global_position
	var to_noise := Vector3(noise_pos.x - enemy.global_position.x, 0.0, noise_pos.z - enemy.global_position.z)
	await _wait_physics(50)
	var moved_for_noise: Vector3 = enemy.global_position - start_for_noise
	_check(moved_for_noise.length() > 0.8, "敌人向噪音位置移动")
	var flat_moved := Vector3(moved_for_noise.x, 0.0, moved_for_noise.z)
	_check(flat_moved.normalized().dot(to_noise.normalized()) > 0.8, "移动方向朝向声源")
	_check(enemy.is_investigating(), "调查仍在进行（3.5 秒计时）")

	print("== 行走噪音更小，不引来远处敌人 ==")
	_set_player_mode(player, "站立")
	enemy.configure(Vector3(0.0, 0.02, 6.5), 90.0, [], player)
	player.place_at(Vector3(-4.0, 0.02, 6.5), 180.0)
	_noise_events.clear()
	await _wait_physics(2)
	Input.action_press("move_up")
	await _wait_physics(20)
	Input.action_release("move_up")
	_set_player_mode(player, "站立")
	var walk_noise_ok := false
	var walk_radius := 0.0
	for event in _noise_events:
		var ev2: Dictionary = event
		if ev2["source"] == player:
			walk_noise_ok = true
			walk_radius = float(ev2["radius"])
	_check(walk_noise_ok and _approx(walk_radius, MovementCfg.WALK_NOISE_RADIUS, 0.001), "行走发出更小半径噪音（约 %.1f 米）" % MovementCfg.WALK_NOISE_RADIUS)
	_check(enemy.state == 0 and not enemy.is_investigating() and enemy.get_alert_ratio() <= 0.001, "4 米外行走声未被敌人听到，保持巡逻")

	print("== 地面视野、HUD 与调试显示 ==")
	_set_player_mode(player, "站立")
	enemy.configure(Vector3(0.0, 0.02, 6.5), 270.0, [], player)
	player.place_at(Vector3(-3.0, 0.02, 6.5), 180.0)
	await _wait_physics(28)
	_check(enemy.is_suspicious(), "3 米处警觉上涨进入起疑")
	var vision2: MeshInstance3D = enemy.get_vision_mesh()
	_check(vision2 != null and vision2.mesh != null and vision2.mesh.get_surface_count() >= 1, "地面视野扇形可绘制")
	await _wait_process(2)
	var hud_text: String = hud.get_status_text()
	_check(hud_text.contains("敌人：") and hud_text.contains("起疑 ?") and hud_text.contains("警觉"), "HUD 状态栏显示敌人状态与警觉")
	var debug_rays: MeshInstance3D = enemy.get_node("DebugRays") as MeshInstance3D
	var debug_capsule: MeshInstance3D = enemy.get_node("DebugCapsule") as MeshInstance3D
	_check(not enemy.debug_visible and debug_rays != null and not debug_rays.visible and debug_capsule != null and not debug_capsule.visible, "默认隐藏敌人调试射线与胶囊")
	hud.toggle_debug()
	await _wait_process(2)
	var debug_panel: Control = hud.get_node("Root/DebugPanel") as Control
	var debug_label: Label = debug_panel.get_child(0) as Label
	var debug_text: String = debug_label.text
	_check(debug_text.contains("敌人1：") and debug_text.contains("警觉") and debug_text.contains("视线：") and debug_text.contains("射线：") and debug_text.contains("全局警戒："), "调试面板包含敌人状态/警觉/视线/射线/全局警戒")
	_check(enemy.debug_visible and debug_rays.visible and debug_capsule.visible, "F3 调试显示敌人射线与胶囊")
	_check(debug_rays.mesh != null and debug_rays.mesh.get_surface_count() >= 1, "调试射线网格已绘制")
	hud.toggle_debug()
	await _wait_process(2)
	_check(not enemy.debug_visible and not debug_rays.visible and not debug_capsule.visible, "关闭调试后隐藏敌人射线与胶囊")
	var fill: MeshInstance3D = enemy.get_node("AlertUI/AlertBarFill") as MeshInstance3D
	var icon: Label3D = enemy.get_node("AlertUI/AlertIcon") as Label3D
	_check(fill != null and icon != null and fill.visible, "头顶警觉条与状态符号节点存在")
	if fill != null and icon != null:
		_check(icon.text == "?" and _approx(fill.scale.x, enemy.get_alert_ratio(), 0.05), "头顶警觉条填充与警觉值同步，符号为 ?")

	_finish()
