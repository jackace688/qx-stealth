extends Node3D

## 阶段 1/2 主菜单：按钮进入阶段 2 训练场。
## 界面中文使用内置 Noto Sans SC 子集，新增文字后需重跑 tools/subset_font.py。

const TRAINING_YARD_SCENE := "res://scenes/game/training_yard.tscn"

@onready var start_button: Button = $UI/Root/Center/VBox/StartButton
@onready var status_label: Label = $UI/Root/Center/VBox/StatusLabel

var _starting := false


func _ready() -> void:
	start_button.pressed.connect(_on_start_pressed)
	start_button.grab_focus()
	status_label.text = "阶段 2：移动 · 蹲下与奔跑 · 相机跟随"


func _on_start_pressed() -> void:
	if _starting:
		return
	_starting = true
	start_button.disabled = true
	status_label.text = "正在进入训练场…"
	get_tree().change_scene_to_file(TRAINING_YARD_SCENE)
