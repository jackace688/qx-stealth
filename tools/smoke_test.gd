extends SceneTree

## 阶段末尾唯一的轻量端到端冒烟测试：
## 主菜单 → 训练场 → 发现/追击 → 丢失视线 → 搜索 → 返回 → 巡逻 → 被抓失败
## → 重新开始 → 再次被抓 → 返回主菜单。
## 运行：godot --headless --fixed-fps 60 --path . --script tools/smoke_test.gd

const MAIN_SCENE := "res://scenes/main.tscn"
const YARD_SCENE_NAME := "TrainingYard"

var _failures: Array[String] = []


func _initialize() -> void:
	await _run()
	if _failures.is_empty():
		print("SMOKE_OK")
		quit(0)
	else:
		for message in _failures:
			push_error("SMOKE_FAIL: " + message)
		print("SMOKE_FAILED count=", _failures.size())
		quit(1)


func _run() -> void:
	var menu_packed: PackedScene = load(MAIN_SCENE) as PackedScene
	if menu_packed == null:
		_check(false, "无法加载主菜单")
		return
	var menu: Node = menu_packed.instantiate()
	root.add_child(menu)
	await process_frame
	await process_frame
	var title: Label = menu.get_node("UI/Root/Center/VBox/Title") as Label
	var start_button: Button = menu.get_node("UI/Root/Center/VBox/StartButton") as Button
	var status_label: Label = menu.get_node("UI/Root/Center/VBox/StatusLabel") as Label
	_check(title != null and title.text.contains("阶段 4"), "主菜单标题应显示阶段 4")
	_check(start_button != null and start_button.text == "开始", "主菜单开始按钮文本")
	_check(status_label != null and status_label.text.begins_with("阶段 4"), "主菜单状态文案应为阶段 4")
	if start_button == null:
		return
	start_button.pressed.emit()
	var yard_node: Node = await _wait_for_scene(YARD_SCENE_NAME, 240)
	_check(yard_node != null and String(yard_node.name) == YARD_SCENE_NAME, "开始后应进入 TrainingYard")
	if yard_node == null or String(yard_node.name) != YARD_SCENE_NAME:
		return
	await physics_frame
	var yard = yard_node
	var player = yard_node.get_node("Player")
	var hud = yard_node.get_node("HUD")
	var enemies: Array = yard.get_enemies()
	_check(enemies.size() >= 1, "训练场应生成至少 1 名敌人")
	if enemies.is_empty():
		return
	var enemy: Node = enemies[0]

	# 调试开关仍然可用
	var debug_before: bool = hud.is_debug_visible()
	hud.toggle_debug()
	_check(hud.is_debug_visible() != debug_before, "F3 调试开关应能切换")
	hud.toggle_debug()

	# 1) 发现 → 追击
	player.place_at(Vector3(0.0, 0.02, 2.0), 180.0)
	enemy.call("configure", Vector3(0.0, 0.02, 4.2), 180.0, [Vector3(0.0, 0.02, 0.5)], player)
	_check(await _wait_enemy(enemy, "is_chasing", 300), "敌人应发现玩家并进入追击")
	_check(String(enemy.call("get_state_name")) == "追击 !", "追击状态名称应为 追击 !")
	# 立刻躲到远处，让敌人丢失视线（此阶段不应被抓）
	player.place_at(Vector3(-8.5, 0.02, -6.6), 0.0)
	_check(await _wait_enemy(enemy, "is_searching", 240), "丢失视线后应进入搜索")
	_check(String(enemy.call("get_state_name")) == "搜索 ?", "搜索状态名称应为 搜索 ?")
	_check(not hud.is_failure_visible(), "丢失视线后不应触发被抓")
	_check(await _wait_enemy(enemy, "is_returning", 720), "搜索超时后应进入返回")
	_check(String(enemy.call("get_state_name")) == "返回", "返回状态名称应为 返回")
	_check(await _wait_enemy_state_name(enemy, "巡逻", 720), "返回巡逻路线后应恢复巡逻")
	_check(float(enemy.call("get_alert_ratio")) < 0.01, "回到巡逻后警觉应归零")

	# 2) 被抓：近身需要持续约 1 秒
	player.place_at(Vector3(0.0, 0.02, 2.0), 180.0)
	enemy.call("configure", Vector3(0.0, 0.02, 4.2), 180.0, [], player)
	_check(await _wait_enemy(enemy, "is_chasing", 300), "第二次应进入追击")
	enemy.call("teleport", Vector3(player.global_position.x, 0.02, player.global_position.z + 0.75), 180.0)
	await _wait_physics(30)
	_check(not hud.is_failure_visible(), "近身不到 1 秒不应立即失败")
	_check(player.input_enabled, "未满 1 秒时玩家仍可操作")
	var progress := float(enemy.call("get_capture_progress"))
	_check(progress > 0.25 and progress < 0.9, "抓捕进度应处于中间值（实际 %.2f）" % progress)
	_check(hud.get_capture_panel().visible, "抓捕过程中应显示抓捕进度条")
	_check(await _wait_until(func() -> bool: return hud.is_failure_visible(), 240), "近身持续 1 秒后应触发失败界面")
	_check(yard.is_game_over(), "被抓后关卡应进入失败状态")
	_check(not player.input_enabled, "被抓后玩家输入应被禁用")
	_check(float(enemy.call("get_capture_progress")) >= 0.999, "被抓时抓捕进度应为 100%")
	_check(hud.get_failure_overlay().visible, "失败界面应可见")
	var title_label: Label = hud.get_failure_overlay().find_child("Title", true, false) as Label
	var message_label: Label = hud.get_failure_overlay().find_child("Message", true, false) as Label
	_check(title_label != null and title_label.text == "任务失败", "失败标题应为 任务失败")
	_check(message_label != null and message_label.text == "你被敌人抓住了", "失败提示文本")
	var restart_button: Button = hud.get_restart_button()
	var menu_button: Button = hud.get_menu_button()
	_check(restart_button != null and restart_button.text == "重新开始" and restart_button.is_visible_in_tree(), "应有可见的重新开始按钮")
	_check(menu_button != null and menu_button.text == "返回主菜单" and menu_button.is_visible_in_tree(), "应有可见的返回主菜单按钮")
	if restart_button == null or menu_button == null:
		return

	# 3) 重新开始 → 新关卡可再次被抓
	restart_button.pressed.emit()
	var new_yard_node: Node = await _wait_for_new_scene(yard_node, YARD_SCENE_NAME, 240)
	_check(new_yard_node != null and new_yard_node != yard_node, "重新开始应创建新的关卡实例")
	if new_yard_node == null or new_yard_node == yard_node:
		return
	await physics_frame
	var new_yard = new_yard_node
	var new_player = new_yard_node.get_node("Player")
	var new_hud = new_yard_node.get_node("HUD")
	_check(not new_hud.is_failure_visible(), "重新开始后失败界面应隐藏")
	_check(not new_yard.is_game_over(), "重新开始后失败状态应重置")
	var new_enemies: Array = new_yard.get_enemies()
	_check(new_enemies.size() >= 1, "重新开始后应重新生成敌人")
	if new_enemies.is_empty():
		return
	var new_enemy: Node = new_enemies[0]
	_check(String(new_enemy.call("get_state_name")) == "巡逻", "重新开始后敌人应回到巡逻")
	new_player.place_at(Vector3(0.0, 0.02, 2.0), 180.0)
	new_enemy.call("configure", Vector3(0.0, 0.02, 4.2), 180.0, [], new_player)
	_check(await _wait_enemy(new_enemy, "is_chasing", 300), "重新开始后应能再次进入追击")
	new_enemy.call("teleport", Vector3(new_player.global_position.x, 0.02, new_player.global_position.z + 0.75), 180.0)
	_check(await _wait_until(func() -> bool: return new_hud.is_failure_visible(), 300), "重新开始后再次近身 1 秒应触发失败")
	new_hud.get_menu_button().pressed.emit()
	var final_scene: Node = await _wait_for_main_menu(240)
	var final_button: Button = null
	var final_title: Label = null
	if final_scene != null:
		final_button = final_scene.get_node_or_null("UI/Root/Center/VBox/StartButton") as Button
		final_title = final_scene.get_node_or_null("UI/Root/Center/VBox/Title") as Label
	_check(final_button != null and final_button.text == "开始", "返回主菜单后应出现开始按钮")
	_check(final_title != null and final_title.text.contains("阶段 4"), "返回主菜单后标题应显示阶段 4")


func _check(condition: bool, message: String) -> void:
	if condition:
		print("[PASS] ", message)
	else:
		_failures.append(message)
		print("[FAIL] ", message)


func _wait_physics(frames: int) -> void:
	for _i in range(frames):
		await physics_frame


func _wait_enemy(enemy: Node, method_name: String, max_frames: int) -> bool:
	for _i in range(max_frames):
		if enemy != null and is_instance_valid(enemy) and enemy.has_method(method_name) and bool(enemy.call(method_name)):
			return true
		await physics_frame
	return false


func _wait_enemy_state_name(enemy: Node, state_name: String, max_frames: int) -> bool:
	for _i in range(max_frames):
		if enemy != null and is_instance_valid(enemy) and String(enemy.call("get_state_name")) == state_name:
			return true
		await physics_frame
	return false


func _wait_until(condition: Callable, max_frames: int) -> bool:
	for _i in range(max_frames):
		if bool(condition.call()):
			return true
		await physics_frame
	return false


func _wait_for_scene(scene_name: String, max_frames: int) -> Node:
	for _i in range(max_frames):
		if current_scene != null and String(current_scene.name) == scene_name:
			return current_scene
		await process_frame
	return current_scene


func _wait_for_new_scene(previous: Node, scene_name: String, max_frames: int) -> Node:
	for _i in range(max_frames):
		if current_scene != null and current_scene != previous and String(current_scene.name) == scene_name:
			return current_scene
		await process_frame
	return current_scene


func _wait_for_main_menu(max_frames: int) -> Node:
	for _i in range(max_frames):
		if current_scene != null and current_scene.get_node_or_null("UI/Root/Center/VBox/StartButton") != null:
			return current_scene
		await process_frame
	return current_scene
