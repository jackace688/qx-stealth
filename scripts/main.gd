extends Node3D

## 阶段 5 主菜单：开始进入第一关，画质按钮切换高/低并本地保存。
## 界面中文使用内置 Noto Sans SC 子集，新增文字后需重跑 tools/subset_font.py。

const TRAINING_YARD_SCENE := "res://scenes/game/training_yard.tscn"
const QualityConfig := preload("res://config/quality_config.gd")

@onready var start_button: Button = $UI/Root/Center/VBox/StartButton
@onready var quality_button: Button = $UI/Root/Center/VBox/QualityButton
@onready var status_label: Label = $UI/Root/Center/VBox/StatusLabel

var _starting := false
var _quality := QualityConfig.QUALITY_HIGH


func _ready() -> void:
	_quality = QualityConfig.load_quality()
	start_button.pressed.connect(_on_start_pressed)
	quality_button.pressed.connect(_on_quality_pressed)
	_refresh_quality_button()
	start_button.grab_focus()
	status_label.text = "阶段 5：潜入 · 取得目标 · 撤离"


func _on_start_pressed() -> void:
	if _starting:
		return
	_starting = true
	start_button.disabled = true
	status_label.text = "正在进入第一关…"
	get_tree().change_scene_to_file(TRAINING_YARD_SCENE)


func _on_quality_pressed() -> void:
	_quality = QualityConfig.toggle_quality(_quality)
	QualityConfig.save_quality(_quality)
	_refresh_quality_button()


func _refresh_quality_button() -> void:
	quality_button.text = QualityConfig.get_quality_label(_quality)


func get_quality() -> String:
	return _quality
