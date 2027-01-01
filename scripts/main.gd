extends Node3D

## 0.1 阶段 1：验证“Godot → Web 导出 → GitHub Pages”最小链路。
## 界面上的中文用于验证内嵌中文字体子集，按钮用于验证触屏/鼠标点击可用。

@onready var start_button: Button = $UI/Root/Center/VBox/StartButton
@onready var status_label: Label = $UI/Root/Center/VBox/StatusLabel


func _ready() -> void:
	start_button.pressed.connect(_on_start_pressed)


func _on_start_pressed() -> void:
	status_label.text = "按钮已响应 · 链路正常"
