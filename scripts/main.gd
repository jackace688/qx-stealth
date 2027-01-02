extends Node3D

## 0.5 主菜单：左右分栏版。左侧标题与场景插图，右侧关卡/设置面板。
## 关卡数据在 config/level_config.gd，新增文字后需重跑 tools/subset_font.py。

const TRAINING_YARD_SCENE := "res://scenes/game/training_yard.tscn"
const InputSetup := preload("res://scripts/core/input_setup.gd")
const QualityConfig := preload("res://config/quality_config.gd")
const LevelConfig := preload("res://config/level_config.gd")
const MapGenerator := preload("res://scripts/game/map_generator.gd")
const FONT_PATH := "res://assets/fonts/NotoSansSC-Subset.otf"

@onready var start_button: Button = $UI/Root/Margin/Content/RightPanel/PanelMargin/RightBox/StartButton
@onready var quality_button: Button = $UI/Root/Margin/Content/RightPanel/PanelMargin/RightBox/SettingsRow/QualityButton
@onready var status_label: Label = $UI/Root/Margin/Content/RightPanel/PanelMargin/RightBox/StatusLabel
@onready var level_list: VBoxContainer = $UI/Root/Margin/Content/RightPanel/PanelMargin/RightBox/LevelList
@onready var settings_row: HBoxContainer = $UI/Root/Margin/Content/RightPanel/PanelMargin/RightBox/SettingsRow
@onready var menu_background: ColorRect = $UI/MenuBackground
@onready var title_label: Label = $UI/Root/Margin/Content/LeftPanel/Title
@onready var subtitle_label: Label = $UI/Root/Margin/Content/LeftPanel/Subtitle
@onready var tagline_label: Label = $UI/Root/Margin/Content/LeftPanel/Tagline
@onready var hero_frame: PanelContainer = $UI/Root/Margin/Content/LeftPanel/HeroFrame
@onready var right_panel: PanelContainer = $UI/Root/Margin/Content/RightPanel
@onready var header_label: Label = $UI/Root/Margin/Content/RightPanel/PanelMargin/RightBox/HeaderLabel
@onready var levels_label: Label = $UI/Root/Margin/Content/RightPanel/PanelMargin/RightBox/LevelsLabel
@onready var settings_label: Label = $UI/Root/Margin/Content/RightPanel/PanelMargin/RightBox/SettingsLabel

var _starting := false
var _quality := QualityConfig.QUALITY_HIGH
var _level_buttons: Array[Button] = []
var _random_button: Button
var _volume_button: Button
var _yard_scene: PackedScene
var _yard_preload_requested := false


func _ready() -> void:
	InputSetup.ensure_actions()
	_quality = QualityConfig.load_quality()
	AudioManager.play_music("menu")
	start_button.pressed.connect(_on_start_pressed)
	quality_button.pressed.connect(_on_quality_pressed)
	_apply_styles()
	_build_audio_button()
	_build_level_buttons()
	_refresh_quality_button()
	_refresh_volume_button()
	_apply_menu_background()
	status_label.text = "0.5 打磨版 · 潜入、搜刮、甩掉追兵"
	_web_hide_loading()
	start_button.grab_focus()
	_prepare_game_resources()


## 菜单显示后后台预热：音效播放池 + 训练场场景（Web 无多线程时按帧分片加载），
## 玩家点击开始/随机地图时直接复用已加载资源，减少进入对局瞬间的卡顿。
func _prepare_game_resources() -> void:
	await get_tree().process_frame
	if AudioManager.has_method("warmup_sfx"):
		AudioManager.call("warmup_sfx")
	if _yard_scene == null and not _yard_preload_requested:
		var request_error := ResourceLoader.load_threaded_request(TRAINING_YARD_SCENE)
		_yard_preload_requested = request_error == OK


func _process(_delta: float) -> void:
	if not _yard_preload_requested or _yard_scene != null:
		return
	var preload_status := ResourceLoader.load_threaded_get_status(TRAINING_YARD_SCENE)
	if preload_status == ResourceLoader.THREAD_LOAD_LOADED:
		var loaded: Resource = ResourceLoader.load_threaded_get(TRAINING_YARD_SCENE)
		if loaded is PackedScene:
			_yard_scene = loaded as PackedScene
		_yard_preload_requested = false
	elif preload_status == ResourceLoader.THREAD_LOAD_FAILED or preload_status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		_yard_preload_requested = false


func _change_to_training_yard() -> void:
	if _yard_scene != null:
		get_tree().change_scene_to_packed(_yard_scene)
	else:
		get_tree().change_scene_to_file(TRAINING_YARD_SCENE)


func _apply_styles() -> void:
	var heading := Color(0.55, 0.86, 0.95)
	var muted := Color(0.62, 0.74, 0.85)
	var light := Color(0.92, 0.96, 1.0)

	title_label.add_theme_color_override("font_color", light)
	title_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.55))
	title_label.add_theme_constant_override("shadow_offset_x", 0)
	title_label.add_theme_constant_override("shadow_offset_y", 4)
	title_label.add_theme_constant_override("shadow_outline_size", 0)
	subtitle_label.add_theme_color_override("font_color", heading)
	tagline_label.add_theme_color_override("font_color", Color(0.76, 0.85, 0.93))
	header_label.add_theme_color_override("font_color", heading)
	levels_label.add_theme_color_override("font_color", muted)
	settings_label.add_theme_color_override("font_color", muted)
	status_label.add_theme_color_override("font_color", muted)

	hero_frame.add_theme_stylebox_override(
		"panel",
		_panel_style(
			Color(0.03, 0.06, 0.095, 0.55),
			Color(0.38, 0.58, 0.72, 0.26),
			1,
			18,
			0.0,
			0.0,
			false
		)
	)
	right_panel.add_theme_stylebox_override(
		"panel",
		_panel_style(
			Color(0.028, 0.052, 0.082, 0.9),
			Color(0.4, 0.6, 0.75, 0.34),
			1,
			20,
			0.0,
			0.0,
			true
		)
	)
	_style_button(start_button, true, false)
	_style_button(quality_button, false, false)


func _panel_style(
	bg: Color,
	border: Color,
	border_width: int,
	radius: int,
	content_h: float,
	content_v: float,
	shadow: bool
) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.border_width_left = border_width
	box.border_width_right = border_width
	box.border_width_top = border_width
	box.border_width_bottom = border_width
	box.corner_radius_top_left = radius
	box.corner_radius_top_right = radius
	box.corner_radius_bottom_left = radius
	box.corner_radius_bottom_right = radius
	box.content_margin_left = content_h
	box.content_margin_right = content_h
	box.content_margin_top = content_v
	box.content_margin_bottom = content_v
	box.anti_aliasing = true
	if shadow:
		box.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
		box.shadow_size = 24
		box.shadow_offset = Vector2(0.0, 10.0)
	return box


func _style_button(button: Button, primary: bool, accent: bool) -> void:
	var bg_normal := Color(0.06, 0.10, 0.15, 0.84)
	var bg_hover := Color(0.10, 0.17, 0.24, 0.94)
	var bg_pressed := Color(0.12, 0.28, 0.36, 0.96)
	var border := Color(0.32, 0.48, 0.60, 0.55)
	var border_hover := Color(0.50, 0.82, 0.96, 0.9)
	var fg := Color(0.86, 0.93, 0.98)
	if primary:
		bg_normal = Color(0.09, 0.52, 0.64, 0.96)
		bg_hover = Color(0.14, 0.64, 0.77, 1.0)
		bg_pressed = Color(0.06, 0.40, 0.50, 1.0)
		border = Color(0.52, 0.88, 0.96, 0.9)
		border_hover = Color(0.92, 0.99, 1.0, 1.0)
		fg = Color(0.96, 1.0, 1.0)
	if accent:
		bg_normal = Color(0.12, 0.09, 0.05, 0.88)
		bg_hover = Color(0.20, 0.14, 0.06, 0.96)
		bg_pressed = Color(0.26, 0.18, 0.08, 0.98)
		border = Color(0.84, 0.58, 0.25, 0.78)
		border_hover = Color(1.0, 0.76, 0.36, 1.0)
		fg = Color(1.0, 0.83, 0.55)
	var radius := 12 if primary else 9
	var margin_h := 22.0
	var margin_v := 10.0
	var normal := _flat_button_style(bg_normal, border, 1, radius, margin_h, margin_v)
	var hover := _flat_button_style(bg_hover, border_hover, 1, radius, margin_h, margin_v)
	var pressed_style := _flat_button_style(bg_pressed, border_hover, 1, radius, margin_h, margin_v)
	var focus := _flat_button_style(Color(0, 0, 0, 0), Color(0.9, 0.98, 1.0, 0.8), 1, radius, margin_h, margin_v)
	var disabled := _flat_button_style(Color(bg_normal.r, bg_normal.g, bg_normal.b, 0.35), Color(border.r, border.g, border.b, 0.22), 1, radius, margin_h, margin_v)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed_style)
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_stylebox_override("disabled", disabled)
	button.add_theme_color_override("font_color", fg)
	button.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0))
	button.add_theme_color_override("font_pressed_color", Color(1.0, 1.0, 1.0))
	button.add_theme_color_override("font_focus_color", Color(1.0, 1.0, 1.0))
	button.add_theme_color_override("font_disabled_color", Color(fg.r, fg.g, fg.b, 0.4))
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _flat_button_style(
	bg: Color,
	border: Color,
	border_width: int,
	radius: int,
	margin_h: float,
	margin_v: float
) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.border_width_left = border_width
	box.border_width_right = border_width
	box.border_width_top = border_width
	box.border_width_bottom = border_width
	box.corner_radius_top_left = radius
	box.corner_radius_top_right = radius
	box.corner_radius_bottom_left = radius
	box.corner_radius_bottom_right = radius
	box.content_margin_left = margin_h
	box.content_margin_right = margin_h
	box.content_margin_top = margin_v
	box.content_margin_bottom = margin_v
	box.anti_aliasing = true
	return box


func _build_audio_button() -> void:
	var font := load(FONT_PATH) as Font
	_volume_button = Button.new()
	_volume_button.name = "VolumeButton"
	_volume_button.text = AudioManager.get_volume_label()
	_volume_button.custom_minimum_size = Vector2(0.0, 48.0)
	_volume_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_volume_button.focus_mode = Control.FOCUS_ALL
	if font != null:
		_volume_button.add_theme_font_override("font", font)
	_volume_button.add_theme_font_size_override("font_size", 20)
	_volume_button.pressed.connect(_on_volume_pressed)
	settings_row.add_child(_volume_button)
	_style_button(_volume_button, false, false)


func _build_level_buttons() -> void:
	var font := load(FONT_PATH) as Font
	for i in LevelConfig.get_level_count():
		var button := Button.new()
		button.name = "LevelButton%d" % i
		button.text = LevelConfig.get_level_name(i)
		button.custom_minimum_size = Vector2(0.0, 44.0)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.focus_mode = Control.FOCUS_ALL
		if font != null:
			button.add_theme_font_override("font", font)
		button.add_theme_font_size_override("font_size", 19)
		button.pressed.connect(_on_level_pressed.bind(i))
		level_list.add_child(button)
		_style_button(button, false, false)
		_level_buttons.append(button)
	_random_button = Button.new()
	_random_button.name = "RandomMapButton"
	_random_button.text = "随机大地图"
	_random_button.custom_minimum_size = Vector2(0.0, 46.0)
	_random_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_random_button.focus_mode = Control.FOCUS_ALL
	if font != null:
		_random_button.add_theme_font_override("font", font)
	_random_button.add_theme_font_size_override("font_size", 20)
	_random_button.pressed.connect(_on_random_pressed)
	level_list.add_child(_random_button)
	_style_button(_random_button, false, true)


func _set_controls_disabled(disabled: bool) -> void:
	start_button.disabled = disabled
	quality_button.disabled = disabled
	if _volume_button != null:
		_volume_button.disabled = disabled
	for button in _level_buttons:
		button.disabled = disabled
	if _random_button != null:
		_random_button.disabled = disabled


func _start_selected_level() -> void:
	if _starting:
		return
	_starting = true
	AudioManager.play_sfx("ui_click")
	if AudioManager.has_method("warmup_sfx"):
		AudioManager.call("warmup_sfx")
	_set_controls_disabled(true)
	var level_name := LevelConfig.get_level_name()
	status_label.text = "正在进入%s…" % level_name
	_web_show_loading("正在进入%s" % level_name, "布置现场、守卫与撤离路线…", "保持低姿态，蹲行更安静；留意地面上的视野扇区。")
	await get_tree().process_frame
	await get_tree().process_frame
	_change_to_training_yard()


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
	_starting = true
	AudioManager.play_sfx("ui_click")
	if AudioManager.has_method("warmup_sfx"):
		AudioManager.call("warmup_sfx")
	_set_controls_disabled(true)
	status_label.text = "正在生成随机大地图…"
	_web_show_loading("正在生成随机大地图", "安排房间、掩体、守卫与逃生路线…", "每次行动的房间、地雷、物资和巡逻路线都会重新布置。")
	await get_tree().process_frame
	await get_tree().process_frame
	var spec: Dictionary = MapGenerator.generate(-1)
	if spec.is_empty():
		_starting = false
		_set_controls_disabled(false)
		status_label.text = "随机地图生成失败，请再试一次"
		_web_hide_loading()
		return
	LevelConfig.set_generated_level(spec)
	LevelConfig.set_current_level(LevelConfig.RANDOM_LEVEL_INDEX)
	var level_name := LevelConfig.get_level_name()
	status_label.text = "正在进入%s…" % level_name
	_web_show_loading(
		"正在进入随机地图",
		"种子 %s · 布置现场、守卫与撤离路线…" % String(spec.get("seed", "")),
		"保持低姿态，蹲行更安静；查看视野扇区再行动。"
	)
	await get_tree().process_frame
	await get_tree().process_frame
	_change_to_training_yard()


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


func _web_show_loading(title: String, subtitle: String, tip: String) -> void:
	_web_eval("window.qxShowLoading && window.qxShowLoading.apply(null, %s);" % JSON.stringify([title, subtitle, tip]))


func _web_hide_loading() -> void:
	_web_eval("window.qxHideLoading && window.qxHideLoading();")


func _web_eval(code: String) -> void:
	if not OS.has_feature("web"):
		return
	if not Engine.has_singleton("JavaScriptBridge"):
		return
	var bridge: Object = Engine.get_singleton("JavaScriptBridge")
	if bridge != null:
		bridge.call("eval", code)


func get_quality() -> String:
	return _quality


func get_level_buttons() -> Array:
	return _level_buttons


func get_random_button() -> Button:
	return _random_button


func get_volume_button() -> Button:
	return _volume_button
