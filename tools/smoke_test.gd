extends SceneTree

## 无界面冒烟测试：加载主场景，验证中文文本与按钮点击反馈。
## 运行：godot --headless --path . --script tools/smoke_test.gd


func _initialize() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	if packed == null:
		push_error("无法加载主场景 res://scenes/main.tscn")
		quit(1)
		return
	var scene: Node = packed.instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame

	var title: Label = scene.get_node("UI/Root/Center/VBox/Title")
	var button: Button = scene.get_node("UI/Root/Center/VBox/StartButton")
	var status: Label = scene.get_node("UI/Root/Center/VBox/StatusLabel")
	print("title=", title.text)
	print("button_text=", button.text)
	print("button_rect=", button.get_global_rect())
	print("status_before=[", status.text, "]")

	button.pressed.emit()
	await process_frame
	print("status_after=[", status.text, "]")

	var ok: bool = title.text == "潜行 · 0.1 原型" and button.text == "开始" and status.text == "按钮已响应 · 链路正常"
	if not ok:
		push_error("冒烟测试失败：界面文本或按钮反馈不符合预期")
		quit(1)
		return
	print("SMOKE_OK")
	quit(0)
