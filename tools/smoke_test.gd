extends SceneTree

## 阶段末尾唯一的轻量端到端冒烟测试：
## 主菜单画质切换 → 进入第一关 → 高低画质 → 未取得目标无法撤离 → 拾取目标 → 撤离胜利
## → 胜利界面重新开始 → 被抓失败 → 返回主菜单。只保留一个检查脚本，不再维护旧阶段测试。
## 运行：godot --headless --fixed-fps 60 --path . --script tools/smoke_test.gd

const MAIN_SCENE := "res://scenes/main.tscn"
const YARD_SCENE_NAME := "TrainingYard"
const QualityConfig = preload("res://config/quality_config.gd")

var _failures: Array[String] = []
var _original_quality := QualityConfig.QUALITY_HIGH


func _initialize() -> void:
	_original_quality = QualityConfig.load_quality()
	QualityConfig.save_quality(QualityConfig.QUALITY_HIGH)
	await _run()
	QualityConfig.save_quality(_original_quality)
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
	var quality_button: Button = menu.get_node("UI/Root/Center/VBox/QualityButton") as Button
	var status_label: Label = menu.get_node("UI/Root/Center/VBox/StatusLabel") as Label
	_check(title != null and title.text.contains("阶段 5"), "主菜单标题应显示阶段 5")
	_check(start_button != null and start_button.text == "开始", "主菜单开始按钮文本")
	_check(status_label != null and status_label.text.begins_with("阶段 5"), "主菜单状态文案应为阶段 5")
	_check(quality_button != null and quality_button.text == "画质：高", "默认画质按钮应显示高画质")
	if start_button == null or quality_button == null:
		return

	# 主菜单画质切换并写入 user://settings.cfg
	quality_button.pressed.emit()
	_check(quality_button.text == "画质：低", "画质按钮应切到低画质")
	_check(QualityConfig.load_quality() == QualityConfig.QUALITY_LOW, "低画质应写入本地设置")
	quality_button.pressed.emit()
	_check(quality_button.text == "画质：高", "画质按钮应切回高画质")
	_check(QualityConfig.load_quality() == QualityConfig.QUALITY_HIGH, "高画质应写入本地设置")

	start_button.pressed.emit()
	var yard_node: Node = await _wait_for_scene(YARD_SCENE_NAME, 240)
	_check(yard_node != null and String(yard_node.name) == YARD_SCENE_NAME, "开始后应进入第一关场景")
	if yard_node == null or String(yard_node.name) != YARD_SCENE_NAME:
		return
	await physics_frame
	var yard = yard_node
	var player = yard_node.get_node("Player")
	var hud = yard_node.get_node("HUD")
	var enemies: Array = yard.get_enemies()
	_check(enemies.size() >= 1, "第一关应生成至少 1 名敌人")
	_check(yard.get_target_item() != null, "第一关应生成目标物品")
	_check(yard.get_extraction_zone() != null, "第一关应生成撤离点")
	_check(hud.get_objective_text() == "取得情报芯片", "初始目标提示应为取得情报芯片")
	_check(InputMap.has_action("quality_toggle"), "F8 应注册 quality_toggle 输入动作")
	_check(yard.get_quality() == QualityConfig.QUALITY_HIGH, "第一关默认应使用高画质")
	_check(yard.get_sun_light() != null and yard.get_sun_light().shadow_enabled, "高画质应开启太阳阴影")
	_check(yard.get_environment() != null and yard.get_environment().glow_enabled, "高画质应开启泛光")
	_check(yard.get_environment().fog_enabled, "第一关应开启雾")
	_check(yard.get_lamps().size() >= 3, "第一关应布置少量点光源")
	if enemies.is_empty():
		return

	# 高低画质切换：低画质关闭阴影与泛光，不改玩法
	yard.apply_quality(QualityConfig.QUALITY_LOW, false)
	_check(yard.get_quality() == QualityConfig.QUALITY_LOW, "apply_quality 应切到低画质")
	_check(not yard.get_sun_light().shadow_enabled, "低画质应关闭太阳阴影")
	_check(not yard.get_environment().glow_enabled, "低画质应关闭泛光")
	_check(hud.get_quality_text() == "画质：低", "HUD 应显示低画质")
	yard.apply_quality(QualityConfig.QUALITY_HIGH, false)
	_check(yard.get_sun_light().shadow_enabled and yard.get_environment().glow_enabled, "切回高画质应恢复阴影与泛光")
	_check(hud.get_quality_text() == "画质：高", "HUD 应显示高画质")

	# 未取得目标时站进撤离点不胜利，HUD 提示先拿目标
	var target: Node3D = yard.get_target_item()
	var extraction: Node3D = yard.get_extraction_zone()
	player.place_at(extraction.global_position + Vector3(0.0, 0.02, 0.0), 0.0)
	await _wait_physics(3)
	_check(not yard.is_victory() and not hud.is_victory_visible(), "未取得目标时进入撤离点不应胜利")
	_check(hud.get_objective_text().contains("先取得"), "未取得目标进入撤离点应提示先取得目标")

	# 拾取目标后撤离点激活、目标提示更新
	player.place_at(target.global_position + Vector3(0.0, 0.02, 0.0), 0.0)
	await _wait_physics(3)
	_check(bool(target.call("is_collected")), "进入拾取半径应收集目标物品")
	_check(bool(extraction.call("is_active")), "拾取目标后撤离点应激活")
	_check(hud.get_objective_text() == "前往撤离点", "拾取目标后 HUD 目标提示应更新")

	# 进入撤离点触发胜利界面
	player.place_at(extraction.global_position + Vector3(0.0, 0.02, 0.0), 0.0)
	await _wait_physics(3)
	_check(yard.is_victory(), "带目标进入撤离点应触发胜利")
	_check(hud.is_victory_visible() and hud.get_victory_overlay().visible, "胜利界面应可见")
	_check(not hud.is_failure_visible(), "胜利时失败界面不应可见")
	_check(not hud.get_capture_panel().visible, "胜利时抓捕进度条应隐藏")
	_check(not player.input_enabled, "胜利后玩家输入应禁用")
	var victory_title: Label = hud.get_victory_overlay().find_child("Title", true, false) as Label
	var victory_message: Label = hud.get_victory_overlay().find_child("Message", true, false) as Label
	_check(victory_title != null and victory_title.text == "任务成功", "胜利标题应为任务成功")
	_check(victory_message != null and victory_message.text == "已取得情报芯片并成功撤离", "胜利说明文本")
	var victory_restart: Button = hud.get_victory_restart_button()
	var victory_menu: Button = hud.get_victory_menu_button()
	_check(victory_restart != null and victory_restart.text == "重新开始" and victory_restart.is_visible_in_tree(), "胜利界面应有重新开始按钮")
	_check(victory_menu != null and victory_menu.text == "返回主菜单" and victory_menu.is_visible_in_tree(), "胜利界面应有返回主菜单按钮")
	if victory_restart == null or victory_menu == null:
		return

	# 胜利后重新开始：新关卡状态完整重置，并可再次被抓失败
	victory_restart.pressed.emit()
	var new_yard_node: Node = await _wait_for_new_scene(yard_node, YARD_SCENE_NAME, 240)
	_check(new_yard_node != null and new_yard_node != yard_node, "胜利后重新开始应创建新的关卡实例")
	if new_yard_node == null or new_yard_node == yard_node:
		return
	await physics_frame
	var new_yard = new_yard_node
	var new_player = new_yard_node.get_node("Player")
	var new_hud = new_yard_node.get_node("HUD")
	_check(not new_yard.is_victory() and not new_hud.is_victory_visible() and not new_hud.is_failure_visible(), "重新开始后胜负状态与界面应重置")
	_check(not bool(new_yard.get_target_item().call("is_collected")), "重新开始后目标物品应重新出现")
	_check(not bool(new_yard.get_extraction_zone().call("is_active")), "重新开始后撤离点应恢复未激活")
	_check(new_hud.get_objective_text() == "取得情报芯片", "重新开始后目标提示应重置")
	_check(new_player.input_enabled, "重新开始后玩家应恢复可操作")
	var new_enemies: Array = new_yard.get_enemies()
	_check(new_enemies.size() >= 1, "重新开始后应重新生成敌人")
	if new_enemies.is_empty():
		return
	var new_enemy: Node = new_enemies[0]
	_check(String(new_enemy.call("get_state_name")) == "巡逻", "重新开始后敌人应回到巡逻")

	# 被抓失败回归检查
	new_player.place_at(Vector3(0.0, 0.02, 2.0), 180.0)
	new_enemy.call("configure", Vector3(0.0, 0.02, 4.2), 180.0, [], new_player)
	_check(await _wait_enemy(new_enemy, "is_chasing", 300), "近身测试前敌人应进入追击")
	new_enemy.call("teleport", Vector3(new_player.global_position.x, 0.02, new_player.global_position.z + 0.75), 180.0)
	_check(await _wait_until(func() -> bool: return new_hud.is_failure_visible(), 240), "近身持续 1 秒后应触发失败界面")
	_check(new_yard.is_game_over(), "被抓后关卡应进入失败状态")
	var failure_title: Label = new_hud.get_failure_overlay().find_child("Title", true, false) as Label
	var failure_message: Label = new_hud.get_failure_overlay().find_child("Message", true, false) as Label
	_check(failure_title != null and failure_title.text == "任务失败", "失败标题应为任务失败")
	_check(failure_message != null and failure_message.text == "你被敌人抓住了", "失败提示文本")
	var failure_menu: Button = new_hud.get_menu_button()
	_check(failure_menu != null and failure_menu.is_visible_in_tree(), "失败界面应有返回主菜单按钮")
	if failure_menu == null:
		return

	# 失败界面返回主菜单
	failure_menu.pressed.emit()
	var final_scene: Node = await _wait_for_main_menu(240)
	var final_button: Button = null
	var final_title: Label = null
	var final_quality: Button = null
	if final_scene != null:
		final_button = final_scene.get_node_or_null("UI/Root/Center/VBox/StartButton") as Button
		final_title = final_scene.get_node_or_null("UI/Root/Center/VBox/Title") as Label
		final_quality = final_scene.get_node_or_null("UI/Root/Center/VBox/QualityButton") as Button
	_check(final_button != null and final_button.text == "开始", "返回主菜单后应出现开始按钮")
	_check(final_title != null and final_title.text.contains("阶段 5"), "返回主菜单后标题应显示阶段 5")
	_check(final_quality != null and final_quality.text == "画质：高", "返回主菜单后画质按钮应保留高画质")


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
