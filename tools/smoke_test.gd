extends SceneTree

## 阶段末尾唯一的轻量端到端冒烟测试（0.2）：
## 主菜单 3 关入口与画质 → 第一关基本流程（拾取/撤离/胜利）→ 躲藏柜进入/离开/敌人搜索揭开
## → 石子拾取/投掷噪音引敌 → 第二关与第三关数据（敌人/柜子/石子数量）。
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
	var title: Label = menu.get_node_or_null("UI/Root/Center/VBox/Title") as Label
	var start_button: Button = menu.get_node_or_null("UI/Root/Center/VBox/StartButton") as Button
	var quality_button: Button = menu.get_node_or_null("UI/Root/Center/VBox/QualityButton") as Button
	var status_label: Label = menu.get_node_or_null("UI/Root/Center/VBox/StatusLabel") as Label
	_check(title != null and title.text.contains("0.2 潜行深度"), "主菜单标题应显示 0.2 潜行深度")
	_check(start_button != null and start_button.text == "开始", "主菜单开始按钮文本")
	_check(status_label != null and status_label.text.begins_with("阶段 0.2"), "主菜单状态文案应为阶段 0.2")
	_check(quality_button != null and quality_button.text == "画质：高", "默认画质按钮应显示高画质")
	var level_buttons: Array = menu.call("get_level_buttons")
	_check(level_buttons.size() == 3, "主菜单应有 3 个关卡按钮")
	if level_buttons.size() == 3:
		_check(String(level_buttons[0].text).contains("第一关"), "关卡按钮 1 文本")
		_check(String(level_buttons[1].text).contains("第二关"), "关卡按钮 2 文本")
		_check(String(level_buttons[2].text).contains("第三关"), "关卡按钮 3 文本")
	if start_button == null:
		return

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
	_check(enemies.size() == 1, "第一关应有 1 名敌人")
	_check(yard.get_cabinets().size() == 2, "第一关应有 2 个躲藏柜")
	_check(yard.get_stone_pickups().size() == 3, "第一关应有 3 个可拾取石子")
	_check(String(yard.get_level_name()).contains("第一关"), "第一关关卡名")
	_check(hud.get_quality_text() == "画质：高", "HUD 应显示高画质")
	_check(hud.get_interact_button() != null and hud.get_throw_button() != null, "HUD 应有互动与扔石子按钮")
	_check(InputMap.has_action("interact") and InputMap.has_action("throw_stone"), "应注册互动与扔石子输入动作")
	_check(hud.get_objective_text() == "取得情报芯片", "初始目标提示应为取得情报芯片")
	var enemy = enemies[0]
	enemy.set_physics_process(false)
	_check(player.get_stones() == 3, "初始应有 3 颗石子")

	# 拾取一颗石子
	var first_pickup: Node = yard.get_stone_pickups()[0]
	player.place_at(Vector3(first_pickup.global_position.x, 0.02, first_pickup.global_position.z), 0.0)
	await _wait_physics(4)
	_check(player.get_stones() == 4, "靠近石子应拾取并增加到 4 颗")

	# 躲藏柜：靠近按互动进入，再按互动离开
	var cabinet: Node = yard.get_cabinets()[0]
	player.place_at(Vector3(cabinet.global_position.x, 0.02, cabinet.global_position.z + 1.2), 180.0)
	await _wait_physics(2)
	yard.call("_on_interact_requested")
	await _wait_physics(2)
	_check(player.is_hidden() and cabinet.is_occupied(), "靠近躲藏柜按互动应进入躲藏")
	player.call("exit_hiding", cabinet.call("get_exit_position"))
	cabinet.call("set_occupied", false)
	await _wait_physics(2)
	_check(not player.is_hidden() and not cabinet.is_occupied(), "离开躲藏后状态应恢复")

	# 躲藏时柜子外的敌人看不见玩家
	player.call("enter_hiding", cabinet)
	cabinet.call("set_occupied", true)
	enemy.call("configure", Vector3(cabinet.global_position.x + 1.2, 0.02, cabinet.global_position.z), 270.0, [], player)
	enemy.set_physics_process(true)
	await _wait_physics(40)
	_check(player.is_hidden() and enemy.get_alert_ratio() < 0.01, "躲藏时敌人不应发现玩家")
	enemy.set_physics_process(false)

	# 搜索状态下的敌人检查附近躲藏柜会把玩家抓出来
	enemy.call("configure", Vector3(cabinet.global_position.x + 1.2, 0.02, cabinet.global_position.z), 270.0, [], player)
	enemy.set_physics_process(true)
	enemy.call("_enter_state", 4)
	await _wait_physics(56)
	_check(not player.is_hidden() and not cabinet.is_occupied(), "敌人搜索检查躲藏柜应把玩家抓出来")
	_check(enemy.is_chasing(), "被柜子抓出后敌人应进入追击")
	enemy.set_physics_process(false)

	# 石子投掷噪音引敌
	var stone_pos := Vector3(4.0, 0.02, -7.0)
	player.place_at(stone_pos, 0.0)
	enemy.call("configure", Vector3(4.8, 0.02, 4.6), 90.0, [], player)
	enemy.set_physics_process(true)
	var stones_before: int = player.get_stones()
	yard.call("_on_throw_requested")
	await _wait_physics(2)
	_check(player.get_stones() == stones_before - 1, "扔石子应消耗一颗石子")
	await _wait_physics(70)
	_check(enemy.is_suspicious(), "石子落地的噪音应让敌人起疑并过来查看")
	enemy.set_physics_process(false)

	# 目标拾取与撤离胜利（回归）
	var target: Node3D = yard.get_target_item()
	var extraction: Node3D = yard.get_extraction_zone()
	player.place_at(target.global_position + Vector3(0.0, 0.02, 0.0), 0.0)
	await _wait_physics(3)
	_check(bool(target.call("is_collected")), "进入拾取半径应收集目标物品")
	_check(bool(extraction.call("is_active")), "拾取目标后撤离点应激活")
	_check(hud.get_objective_text() == "前往撤离点", "拾取目标后 HUD 目标提示应更新")
	player.place_at(extraction.global_position + Vector3(0.0, 0.02, 0.0), 0.0)
	await _wait_physics(3)
	_check(yard.is_victory(), "带目标进入撤离点应触发胜利")
	_check(hud.is_victory_visible(), "胜利界面应可见")
	var next_button: Button = hud.get_next_level_button()
	_check(next_button != null and next_button.is_visible_in_tree(), "第一关胜利后应显示下一关按钮")
	if not hud.is_victory_visible():
		return

	# 胜利界面返回主菜单，再用关卡按钮进入第二关、第三关并核对关卡数据
	var menu_button: Button = hud.get_victory_menu_button()
	menu_button.pressed.emit()
	var menu2: Node = await _wait_for_main_menu(240)
	_check(menu2 != null, "胜利后返回主菜单")
	if menu2 == null:
		return
	var buttons2: Array = menu2.call("get_level_buttons")
	if buttons2.size() != 3:
		_check(false, "返回主菜单后应有 3 个关卡按钮")
		return
	buttons2[1].pressed.emit()
	var yard2: Node = await _wait_for_scene(YARD_SCENE_NAME, 240)
	await physics_frame
	_check(yard2 != null and String(yard2.call("get_level_name")).contains("第二关"), "第二关入口应进入第二关")
	if yard2 != null:
		_check(yard2.get_enemies().size() == 2, "第二关应有 2 名敌人")
		_check(yard2.get_cabinets().size() == 2, "第二关应有 2 个躲藏柜")
		_check(yard2.get_stone_pickups().size() == 3, "第二关应有 3 个可拾取石子")
	change_scene_to_file(MAIN_SCENE)
	var menu3: Node = await _wait_for_main_menu(240)
	if menu3 == null:
		_check(false, "无法返回主菜单进入第三关")
		return
	var buttons3: Array = menu3.call("get_level_buttons")
	if buttons3.size() != 3:
		_check(false, "第三关入口前应有 3 个关卡按钮")
		return
	buttons3[2].pressed.emit()
	var yard3: Node = await _wait_for_scene(YARD_SCENE_NAME, 240)
	await physics_frame
	_check(yard3 != null and String(yard3.call("get_level_name")).contains("第三关"), "第三关入口应进入第三关")
	if yard3 != null:
		_check(yard3.get_enemies().size() == 2, "第三关应有 2 名敌人")
		_check(yard3.get_cabinets().size() == 2, "第三关应有 2 个躲藏柜")
		_check(yard3.get_stone_pickups().size() == 4, "第三关应有 4 个可拾取石子")


func _check(condition: bool, message: String) -> void:
	if condition:
		print("[PASS] ", message)
	else:
		_failures.append(message)
		print("[FAIL] ", message)


func _wait_physics(frames: int) -> void:
	for _i in range(frames):
		await physics_frame


func _wait_for_scene(scene_name: String, max_frames: int) -> Node:
	for _i in range(max_frames):
		if current_scene != null and String(current_scene.name) == scene_name:
			return current_scene
		await process_frame
	return current_scene


func _wait_for_main_menu(max_frames: int) -> Node:
	for _i in range(max_frames):
		if current_scene != null and current_scene.get_node_or_null("UI/Root/Center/VBox/StartButton") != null:
			return current_scene
		await process_frame
	return current_scene
