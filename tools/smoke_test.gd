extends SceneTree

## 无界面冒烟测试：验证主菜单中文文本、按钮点击以及进入阶段 3 训练场。
## 运行：godot --headless --fixed-fps 60 --path . --script tools/smoke_test.gd


func _initialize() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	if packed == null:
		push_error("无法加载主场景 res://scenes/main.tscn")
		quit(1)
		return
	var menu: Node = packed.instantiate()
	root.add_child(menu)
	await process_frame
	await process_frame

	var title: Label = menu.get_node("UI/Root/Center/VBox/Title")
	var button: Button = menu.get_node("UI/Root/Center/VBox/StartButton")
	var status: Label = menu.get_node("UI/Root/Center/VBox/StatusLabel")
	print("title=", title.text)
	print("button_text=", button.text)
	print("status_before=[", status.text, "]")
	var status_before: String = status.text

	button.pressed.emit()
	await process_frame
	print("status_after=[", status.text, "]")
	var status_after: String = status.text
	await process_frame
	await process_frame
	await process_frame

	var current: Node = current_scene
	var current_name: String = String(current.name) if current != null else "<null>"
	print("current_scene=", current_name)

	var ok: bool = (
		title.text == "潜行 · 0.1 原型\n阶段 3"
		and button.text == "开始"
		and status_before == "阶段 3：巡逻敌人 · 视野 · 警觉条"
		and status_after == "正在进入训练场…"
		and current_name == "TrainingYard"
	)
	if not ok:
		push_error("冒烟测试失败：主菜单文本/按钮/场景切换不符合预期")
		quit(1)
		return
	print("SMOKE_OK")
	quit(0)
