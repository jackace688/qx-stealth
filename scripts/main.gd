extends Node3D

## 0.4 主菜单：三个手工关卡入口 + 随机大地图（更大地图/更多敌人/地雷/武器）+ 开始（继续当前关）+ 画质切换。
## 关卡数据在 config/level_config.gd，新增文字后需重跑 tools/subset_font.py。

const TRAINING_YARD_SCENE := "res://scenes/game/training_yard.tscn"
const InputSetup := preload("res://scripts/core/input_setup.gd")
const QualityConfig := preload("res://config/quality_config.gd")
const LevelConfig := preload("res://config/level_config.gd")
const MapGenerator := preload("res://scripts/game/map_generator.gd")
const FONT_PATH := "res://assets/fonts/NotoSansSC-Subset.otf"

@onready var start_button: Button = $UI/Root/Center/VBox/StartButton
@onready var quality_button: Button = $UI/Root/Center/VBox/QualityButton
@onready var status_label: Label = $UI/Root/Center/VBox/StatusLabel
@onready var vbox: VBoxContainer = $UI/Root/Center/VBox
@onready var menu_background: ColorRect = $UI/MenuBackground

var _starting := false
var _quality := QualityConfig.QUALITY_HIGH
var _level_buttons: Array[Button] = []
var _random_button: Button
var _volume_button: Button


func _ready() -> void:
	InputSetup.ensure_actions()
	_quality = QualityConfig.load_quality()
	AudioManager.play_music("menu")
	start_button.pressed.connect(_on_start_pressed)
	quality_button.pressed.connect(_on_quality_pressed)
	_build_audio_button()
	_build_level_buttons()
	_refresh_quality_button()
	_refresh_volume_button()
	_apply_menu_background()
	status_label.text = "阶段 0.5：统一音效 · 音量与静音设置"
	start_button.grab_focus()


func _build_audio_button() -> void:
	var font := load(FONT_PATH) as Font
	_volume_button = Button.new()
	_volume_button.name = "VolumeButton"
	_volume_button.text = AudioManager.get_volume_label()
	_volume_button.custom_minimum_size = Vector2(260.0, 56.0)
	_volume_button.focus_mode = Control.FOCUS_ALL
	if font != null:
		_volume_button.add_theme_font_override("font", font)
	_volume_button.add_theme_font_size_override("font_size", 24)
	_volume_button.pressed.connect(_on_volume_pressed)
	vbox.add_child(_volume_button)
	vbox.move_child(_volume_button, status_label.get_index())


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
	_random_button = Button.new()
	_random_button.name = "RandomMapButton"
	_random_button.text = "随机大地图"
	_random_button.custom_minimum_size = Vector2(260.0, 48.0)
	_random_button.focus_mode = Control.FOCUS_ALL
	if font != null:
		_random_button.add_theme_font_override("font", font)
	_random_button.add_theme_font_size_override("font_size", 20)
	_random_button.pressed.connect(_on_random_pressed)
	vbox.add_child(_random_button)
	vbox.move_child(_random_button, status_label.get_index())


func _start_selected_level() -> void:
	if _starting:
		return
	_starting = true
	AudioManager.play_sfx("ui_click")
	start_button.disabled = true
	quality_button.disabled = true
	if _volume_button != null:
		_volume_button.disabled = true
	for button in _level_buttons:
		button.disabled = true
	if _random_button != null:
		_random_button.disabled = true
	status_label.text = "正在进入%s…" % LevelConfig.get_level_name()
	get_tree().change_scene_to_file(TRAINING_YARD_SCENE)


func _on_start_pressed() -> void:
	if LevelConfig.is_generated_level() and LevelConfig.get_generated_level().is_empty():
		_on_random_pressed()
		return
	_start_selected_level()


func _on_level_pressed(index: int) -> void:
	LevelConfig.set_current_level(index)
	_start_selected_level()


func _on_random_pressed() -> void:
	if _starting:
		return
	var spec: Dictionary = MapGenerator.generate(-1)
	if spec.is_empty():
		status_label.text = "随机地图生成失败，请再试一次"
		return
	LevelConfig.set_generated_level(spec)
	LevelConfig.set_current_level(LevelConfig.RANDOM_LEVEL_INDEX)
	_start_selected_level()


func _on_quality_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	_quality = QualityConfig.toggle_quality(_quality)
	QualityConfig.save_quality(_quality)
	_refresh_quality_button()
	_apply_menu_background()


func _on_volume_pressed() -> void:
	AudioManager.cycle_volume()
	_refresh_volume_button()
	AudioManager.play_sfx("ui_click")


func _refresh_volume_button() -> void:
	if _volume_button != null:
		_volume_button.text = AudioManager.get_volume_label()


func _refresh_quality_button() -> void:
	quality_button.text = QualityConfig.get_quality_label(_quality)


## 主菜单动态背景：高画质流动，低画质静止并压低强度，避免额外耗电。
func _apply_menu_background() -> void:
	if menu_background == null:
		return
	var material := menu_background.material as ShaderMaterial
	if material == null:
		return
	var high_quality: bool = _quality == QualityConfig.QUALITY_HIGH
	material.set_shader_parameter("animate", 1.0 if high_quality else 0.0)
	material.set_shader_parameter("intensity", 1.0 if high_quality else 0.75)


func get_quality() -> String:
	return _quality


func get_level_buttons() -> Array:
	return _level_buttons


func get_random_button() -> Button:
	return _random_button


func get_volume_button() -> Button:
	return _volume_button
