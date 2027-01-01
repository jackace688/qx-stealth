extends Node3D

## 0.2 主菜单：三个关卡入口按钮 + 开始（继续当前关）+ 画质切换。
## 关卡数据在 config/level_config.gd，新增文字后需重跑 tools/subset_font.py。

const TRAINING_YARD_SCENE := "res://scenes/game/training_yard.tscn"
const QualityConfig := preload("res://config/quality_config.gd")
const LevelConfig := preload("res://config/level_config.gd")
const FONT_PATH := "res://assets/fonts/NotoSansSC-Subset.otf"

@onready var start_button: Button = $UI/Root/Center/VBox/StartButton
@onready var quality_button: Button = $UI/Root/Center/VBox/QualityButton
@onready var status_label: Label = $UI/Root/Center/VBox/StatusLabel
@onready var vbox: VBoxContainer = $UI/Root/Center/VBox

var _starting := false
var _quality := QualityConfig.QUALITY_HIGH
var _level_buttons: Array[Button] = []


func _ready() -> void:
	_quality = QualityConfig.load_quality()
	start_button.pressed.connect(_on_start_pressed)
	quality_button.pressed.connect(_on_quality_pressed)
	_build_level_buttons()
	_refresh_quality_button()
	status_label.text = "阶段 0.2：躲藏柜 · 扔石子引敌 · 三个关卡"
	start_button.grab_focus()


func _build_level_buttons() -> void:
	var font := load(FONT_PATH) as Font
	for i in LevelConfig.get_level_count():
		var button := Button.new()
		button.name = "LevelButton%d" % i
		button.text = LevelConfig.get_level_name(i)
		button.custom_minimum_size = Vector2(260.0, 48.0)
		button.focus_mode = Control.FOCUS_ALL
		if font != null:
			button.add_theme_font_override("font", font)
		button.add_theme_font_size_override("font_size", 20)
		button.pressed.connect(_on_level_pressed.bind(i))
		vbox.add_child(button)
		vbox.move_child(button, status_label.get_index())
		_level_buttons.append(button)


func _start_selected_level() -> void:
	if _starting:
		return
	_starting = true
	start_button.disabled = true
	quality_button.disabled = true
	for button in _level_buttons:
		button.disabled = true
	status_label.text = "正在进入%s…" % LevelConfig.get_level_name()
	get_tree().change_scene_to_file(TRAINING_YARD_SCENE)


func _on_start_pressed() -> void:
	_start_selected_level()


func _on_level_pressed(index: int) -> void:
	LevelConfig.set_current_level(index)
	_start_selected_level()


func _on_quality_pressed() -> void:
	_quality = QualityConfig.toggle_quality(_quality)
	QualityConfig.save_quality(_quality)
	_refresh_quality_button()


func _refresh_quality_button() -> void:
	quality_button.text = QualityConfig.get_quality_label(_quality)


func get_quality() -> String:
	return _quality


func get_level_buttons() -> Array:
	return _level_buttons
