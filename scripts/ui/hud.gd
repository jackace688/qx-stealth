extends CanvasLayer
## 阶段 2-5 + 0.2 调试/触屏 HUD：状态/目标文字、关卡名、石子数、躲藏/互动与扔石子按钮、
## 敌人警戒摘要、抓捕进度条、失败与任务成功界面（含下一关按钮）、
## 桌面键位提示、虚拟摇杆、蹲下/奔跑按钮、F3 调试面板（含敌人状态/警觉/视线与射线数、画质）。
## 界面全部用脚本构建，字体使用项目内置的 Noto Sans SC 子集（新增文字后需重跑 tools/subset_font.py）。

signal restart_requested
signal menu_requested
signal interact_requested
signal throw_requested
signal next_level_requested
signal taser_requested
signal pistol_requested
signal inventory_slot_requested(slot_index: int)

const FONT_PATH := "res://assets/fonts/NotoSansSC-Subset.otf"
const JOYSTICK_SCRIPT := preload("res://scripts/ui/virtual_joystick.gd")
const PlayerScript := preload("res://scripts/player/player.gd")
const Cfg := preload("res://config/movement_config.gd")
const WantedCfg := preload("res://config/wanted_config.gd")
const HealthCfg := preload("res://config/health_config.gd")
const InventoryCfg := preload("res://config/inventory_config.gd")
const HEART_FULL := preload("res://assets/ui/heart_full.png")
const HEART_HALF := preload("res://assets/ui/heart_half.png")
const HEART_EMPTY := preload("res://assets/ui/heart_empty.png")

const COLOR_TEXT := Color(0.93, 0.97, 1.0, 1.0)
const COLOR_MUTED := Color(0.72, 0.82, 0.90, 0.92)
const COLOR_ACCENT := Color(0.43, 0.82, 0.92, 1.0)
const COLOR_DARK_TEXT := Color(0.03, 0.08, 0.11, 1.0)
const UI_REFRESH_INTERVAL := 0.1

var _player: PlayerScript
var _camera_rig: Node
var _font: Font
var _enemies: Array = []

var _root: Control
var _status_panel: PanelContainer
var _status_label: Label
var _desktop_hint: Label
var _touch_layer: Control
var _joystick
var _crouch_button: Button
var _sprint_button: Button
var _interact_button: Button
var _interact_held := false
var _throw_button: Button
var _taser_button: Button
var _pistol_button: Button
var _inventory_panel: PanelContainer
var _inventory_row: HBoxContainer
var _inventory_slot_views: Array[Dictionary] = []
var _inventory_icon_cache := {}
var _hearts_row: HBoxContainer
var _heart_icons: Array[TextureRect] = []
var _search_panel: PanelContainer
var _search_bar: ProgressBar
var _search_label: Label
var _stamina_panel: PanelContainer
var _stamina_bar: ProgressBar
var _stamina_label: Label
var _message_label: Label
var _message_timer := 0.0
var _message_elapsed := 0.0
var _screen_flash: ColorRect
var _screen_flash_tween: Tween
var _debug_panel: PanelContainer
var _debug_label: Label
var _capture_panel: PanelContainer
var _capture_bar: ProgressBar
var _failure_overlay: Control
var _restart_button: Button
var _menu_button: Button
var _victory_overlay: Control
var _victory_restart_button: Button
var _victory_menu_button: Button
var _next_level_button: Button
var _victory_message: Label
var _wanted_panel: PanelContainer
var _wanted_stars_label: Label
var _wanted_timer_label: Label

var _debug_visible := false
var _failure_visible := false
var _victory_visible := false
var _objective_text := "取得情报芯片"
var _quality_text := "画质：高"
var _level_text := "第一关：夜港货场"
var _debug_extra_text := ""
var _force_touch_mode := -1  # -1 自动(按触摸屏能力)，0 强制隐藏，1 强制显示
var _touch_layer_shown := false
var _wanted_blink_timer := 0.0
var _wanted_blink_on := true
var _ui_refresh_timer := 0.0
var _touch_supported := false
var _wanted_last_level := -1
var _wanted_last_timer_text := ""
var _wanted_last_star_color := Color(0, 0, 0, 0)
var _wanted_last_timer_color := Color(0, 0, 0, 0)


func _ready() -> void:
	layer = 10
	_touch_supported = DisplayServer.is_touchscreen_available()
	_font = load(FONT_PATH) as Font
	if _font == null:
		push_error("HUD 字体加载失败：" + FONT_PATH)
	_build_ui()
	_debug_panel.visible = false
	_apply_touch_visibility()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_toggle"):
		toggle_debug()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_touch_ui"):
		_toggle_touch_ui()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	_apply_touch_visibility()
	_update_message_ui(delta)
	_ui_refresh_timer += delta
	if _ui_refresh_timer < UI_REFRESH_INTERVAL:
		return
	var ui_delta := _ui_refresh_timer
	_ui_refresh_timer = 0.0
	_update_status_text()
	if _debug_visible:
		_update_debug_text()
	_update_capture_ui()
	_update_wanted_ui(ui_delta)
	_update_touch_buttons()
	_update_stamina_ui()
	_update_health_ui()
	_update_inventory_ui()


## 由关卡根节点在场景就绪后调用。
func setup(player: PlayerScript, camera_rig: Node, enemies: Array = []) -> void:
	_player = player
	_camera_rig = camera_rig
	_enemies = enemies
	if _player != null:
		if not _player.move_mode_changed.is_connected(_on_move_mode_changed):
			_player.move_mode_changed.connect(_on_move_mode_changed)
		_sync_mode_buttons(_player.move_mode)
		_player.set_debug_visible(_debug_visible)
	_sync_enemy_debug_visibility()
	_update_status_text()
	_ui_refresh_timer = 0.0


func toggle_debug() -> void:
	_debug_visible = not _debug_visible
	_debug_panel.visible = _debug_visible
	if _player != null and is_instance_valid(_player):
		_player.set_debug_visible(_debug_visible)
	_sync_enemy_debug_visibility()
	if _debug_visible:
		_update_debug_text()


func set_touch_ui_forced(visible: bool) -> void:
	_force_touch_mode = 1 if visible else 0
	_apply_touch_visibility()


func clear_touch_ui_forced() -> void:
	_force_touch_mode = -1
	_apply_touch_visibility()


func is_touch_layer_visible() -> bool:
	return _touch_layer_shown


func is_debug_visible() -> bool:
	return _debug_visible


func get_status_text() -> String:
	return _status_label.text if _status_label != null else ""


func get_enemy_status_text() -> String:
	return _enemy_status_text()


func get_joystick() -> Control:
	return _joystick as Control


func get_crouch_button() -> Button:
	return _crouch_button


func get_sprint_button() -> Button:
	return _sprint_button


func get_interact_button() -> Button:
	return _interact_button


func get_throw_button() -> Button:
	return _throw_button


func get_taser_button() -> Button:
	return _taser_button


func get_pistol_button() -> Button:
	return _pistol_button


func get_stamina_bar() -> ProgressBar:
	return _stamina_bar


func get_stamina_label() -> Label:
	return _stamina_label


func get_message_text() -> String:
	return _message_label.text if _message_label != null else ""


func set_message(text: String, duration: float = 2.8) -> void:
	_message_timer = duration
	_message_elapsed = 0.0
	if _message_label != null:
		_message_label.text = text
		_message_label.visible = text != ""
		_message_label.modulate.a = 0.0


func _update_message_ui(delta: float) -> void:
	if _message_label == null or not _message_label.visible:
		return
	_message_timer -= delta
	_message_elapsed += delta
	if _message_timer <= 0.0:
		_message_timer = 0.0
		_message_label.visible = false
		return
	var fade_in := clampf(_message_elapsed / 0.12, 0.0, 1.0)
	var fade_out := clampf(_message_timer / 0.30, 0.0, 1.0)
	_message_label.modulate.a = minf(fade_in, fade_out)


## 全屏受击/爆炸闪光，透明度平滑衰减。
func flash_screen(color: Color, strength: float = 0.3, duration: float = 0.5) -> void:
	if _screen_flash == null:
		return
	if _screen_flash_tween != null and _screen_flash_tween.is_valid():
		_screen_flash_tween.kill()
	_screen_flash.visible = true
	_screen_flash.color = Color(color.r, color.g, color.b, strength)
	_screen_flash_tween = create_tween()
	_screen_flash_tween.tween_property(
		_screen_flash, "color", Color(color.r, color.g, color.b, 0.0), duration
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_screen_flash_tween.tween_callback(_hide_screen_flash)


func _hide_screen_flash() -> void:
	if _screen_flash != null:
		_screen_flash.visible = false


func _update_stamina_ui() -> void:
	if _stamina_bar == null or _player == null or not is_instance_valid(_player):
		return
	var ratio := 1.0
	if _player.has_method("get_stamina_ratio"):
		ratio = float(_player.call("get_stamina_ratio"))
	var bar_value := clampf(ratio * 100.0, 0.0, 100.0)
	if not is_equal_approx(_stamina_bar.value, bar_value):
		_stamina_bar.value = bar_value
	var label_text := "体力 %d%%" % int(round(bar_value))
	if _stamina_label != null and _stamina_label.text != label_text:
		_stamina_label.text = label_text


func get_capture_bar() -> ProgressBar:
	return _capture_bar


func get_capture_panel() -> PanelContainer:
	return _capture_panel


func get_failure_overlay() -> Control:
	return _failure_overlay


func get_restart_button() -> Button:
	return _restart_button


func get_menu_button() -> Button:
	return _menu_button


func is_failure_visible() -> bool:
	return _failure_visible


func show_failure() -> void:
	_victory_visible = false
	if _victory_overlay != null:
		_victory_overlay.visible = false
	_failure_visible = true
	if _failure_overlay != null:
		_failure_overlay.visible = true
	if _capture_panel != null:
		_capture_panel.visible = false
	if _joystick != null:
		_joystick.reset_value()
	if _restart_button != null:
		_restart_button.grab_focus()


func hide_failure() -> void:
	_failure_visible = false
	if _failure_overlay != null:
		_failure_overlay.visible = false


func show_victory() -> void:
	_failure_visible = false
	if _failure_overlay != null:
		_failure_overlay.visible = false
	_victory_visible = true
	if _victory_overlay != null:
		_victory_overlay.visible = true
	if _capture_panel != null:
		_capture_panel.visible = false
	if _joystick != null:
		_joystick.reset_value()
	if _victory_restart_button != null:
		_victory_restart_button.grab_focus()


func hide_victory() -> void:
	_victory_visible = false
	if _victory_overlay != null:
		_victory_overlay.visible = false


func is_victory_visible() -> bool:
	return _victory_visible


func get_victory_overlay() -> Control:
	return _victory_overlay


func get_victory_restart_button() -> Button:
	return _victory_restart_button


func get_victory_menu_button() -> Button:
	return _victory_menu_button


func get_next_level_button() -> Button:
	return _next_level_button


func set_next_level_available(available: bool) -> void:
	if _next_level_button != null:
		_next_level_button.visible = available


func set_level_text(text: String) -> void:
	_level_text = text


func get_level_text() -> String:
	return _level_text


func set_objective_text(text: String) -> void:
	_objective_text = text


func get_objective_text() -> String:
	return _objective_text


func set_quality_text(text: String) -> void:
	_quality_text = text


func get_quality_text() -> String:
	return _quality_text


func set_victory_message(text: String) -> void:
	if _victory_message != null:
		_victory_message.text = text


func set_debug_extra_text(text: String) -> void:
	_debug_extra_text = text


func get_debug_extra_text() -> String:
	return _debug_extra_text


func _update_capture_ui() -> void:
	if _capture_panel == null:
		return
	if _failure_visible or _victory_visible:
		if _capture_panel.visible:
			_capture_panel.visible = false
		return
	var progress := 0.0
	for enemy in _enemies:
		if enemy == null or not is_instance_valid(enemy):
			continue
		if enemy.has_method("get_capture_progress"):
			progress = maxf(progress, float(enemy.call("get_capture_progress")))
	var show_panel: bool = progress > 0.001
	if _capture_panel.visible != show_panel:
		_capture_panel.visible = show_panel
	if show_panel and _capture_bar != null:
		var value: float = clampf(progress * 100.0, 0.0, 100.0)
		if not is_equal_approx(_capture_bar.value, value):
			_capture_bar.value = value


func _update_wanted_ui(delta: float) -> void:
	if _wanted_panel == null:
		return
	var level := AlertManager.get_wanted_level()
	if level <= 0:
		if _wanted_panel.visible:
			_wanted_panel.visible = false
		_wanted_last_level = -1
		_wanted_last_timer_text = ""
		_wanted_last_star_color = Color(0, 0, 0, 0)
		_wanted_last_timer_color = Color(0, 0, 0, 0)
		_wanted_blink_timer = 0.0
		_wanted_blink_on = true
		return
	if not _wanted_panel.visible:
		_wanted_panel.visible = true
	var stars := ""
	for i in range(WantedCfg.MAX_STARS):
		stars += WantedCfg.STAR_FULL if i < level else WantedCfg.STAR_EMPTY
	if level != _wanted_last_level or _wanted_stars_label.text != stars:
		_wanted_last_level = level
		_wanted_stars_label.text = stars
	var star_color: Color
	var timer_text: String
	var timer_color: Color
	if AlertManager.is_wanted_countdown_active():
		_wanted_blink_timer += delta
		if _wanted_blink_timer >= WantedCfg.BLINK_INTERVAL:
			_wanted_blink_timer -= WantedCfg.BLINK_INTERVAL
			_wanted_blink_on = not _wanted_blink_on
		star_color = WantedCfg.COLOR_STAR_COUNTDOWN if _wanted_blink_on else WantedCfg.COLOR_STAR_COUNTDOWN_DIM
		var remaining: float = maxf(AlertManager.get_wanted_countdown_remaining(), 0.0)
		if level >= WantedCfg.MAX_STARS:
			timer_text = "%.1f 秒后降至 4★" % remaining
		else:
			timer_text = "%.1f 秒后消星" % remaining
		timer_color = WantedCfg.COLOR_COUNTDOWN_TEXT
	else:
		_wanted_blink_timer = 0.0
		_wanted_blink_on = true
		star_color = WantedCfg.COLOR_STAR_MAX if level >= WantedCfg.MAX_STARS else WantedCfg.COLOR_STAR
		timer_text = "全城通缉" if level >= WantedCfg.MAX_STARS else "追捕中"
		timer_color = WantedCfg.COLOR_STAR_MAX if level >= WantedCfg.MAX_STARS else WantedCfg.COLOR_STAR
	if star_color != _wanted_last_star_color:
		_wanted_last_star_color = star_color
		_wanted_stars_label.add_theme_color_override("font_color", star_color)
	if timer_text != _wanted_last_timer_text:
		_wanted_last_timer_text = timer_text
		_wanted_timer_label.text = timer_text
	if timer_color != _wanted_last_timer_color:
		_wanted_last_timer_color = timer_color
		_wanted_timer_label.add_theme_color_override("font_color", timer_color)


func _update_health_ui() -> void:
	if _player == null or not is_instance_valid(_player):
		return
	if _player.has_method("get_health_halves"):
		set_hearts(int(_player.call("get_health_halves")), int(_player.call("get_max_health_halves")))


func _get_inventory_icon(item_id: String) -> Texture2D:
	if _inventory_icon_cache.has(item_id):
		return _inventory_icon_cache[item_id] as Texture2D
	var path: String = InventoryCfg.get_item_icon_path(item_id)
	var texture: Texture2D = null
	if path != "" and ResourceLoader.exists(path):
		texture = load(path) as Texture2D
	_inventory_icon_cache[item_id] = texture
	return texture


func _update_inventory_ui() -> void:
	if _player == null or not is_instance_valid(_player) or _inventory_slot_views.is_empty():
		return
	var slots: Array = []
	if _player.has_method("get_inventory_slots"):
		slots = _player.call("get_inventory_slots")
	var stunned: bool = _player.is_stunned()
	for i in range(_inventory_slot_views.size()):
		var view: Dictionary = _inventory_slot_views[i]
		var button: Button = view["button"]
		var icon: TextureRect = view["icon"]
		var count_label: Label = view["count"]
		var filled: bool = i < slots.size()
		var item_id: String = ""
		var count: int = 0
		if filled:
			var slot: Dictionary = slots[i]
			item_id = String(slot.get("id", ""))
			count = int(slot.get("count", 0))
		var texture: Texture2D = _get_inventory_icon(item_id) if filled else null
		if icon.texture != texture:
			icon.texture = texture
		icon.visible = filled
		var count_text: String = str(count) if filled else ""
		if count_label.text != count_text:
			count_label.text = count_text
		var disabled: bool = not filled or stunned
		if button.disabled != disabled:
			button.disabled = disabled
		var tooltip: String = "空背包格"
		if filled:
			var info: Dictionary = InventoryCfg.get_item(item_id)
			tooltip = "%s：%s" % [String(info.get("name", item_id)), String(info.get("description", ""))]
		if button.tooltip_text != tooltip:
			button.tooltip_text = tooltip


func get_inventory_panel() -> PanelContainer:
	return _inventory_panel


func get_inventory_slot_buttons() -> Array:
	var result: Array = []
	for view in _inventory_slot_views:
		result.append(view["button"])
	return result


func set_hearts(health_half: int, max_half: int) -> void:
	if _heart_icons.is_empty():
		return
	for i in range(_heart_icons.size()):
		var heart_index := i * HealthCfg.HALVES_PER_HEART
		var remaining: int = health_half - heart_index
		var texture: Texture2D = HEART_EMPTY
		if remaining >= HealthCfg.HALVES_PER_HEART:
			texture = HEART_FULL
		elif remaining == 1:
			texture = HEART_HALF
		if _heart_icons[i].texture != texture:
			_heart_icons[i].texture = texture


func get_heart_icons() -> Array:
	return _heart_icons


func set_search_progress(value: float, prefix: String = "搜索物资柜…") -> void:
	if _search_panel == null:
		return
	var clamped := clampf(value, 0.0, 1.0)
	var show := clamped > 0.001
	if _search_panel.visible != show:
		_search_panel.visible = show
	if show:
		if _search_bar != null:
			_search_bar.value = clamped * 100.0
		if _search_label != null:
			var text := "%s %d%%" % [prefix, int(round(clamped * 100.0))]
			if _search_label.text != text:
				_search_label.text = text


func _on_inventory_slot_pressed(slot_index: int) -> void:
	AudioManager.play_sfx("ui_click")
	inventory_slot_requested.emit(slot_index)


func _update_touch_buttons() -> void:
	if _player == null or not is_instance_valid(_player):
		return
	var hidden := false
	if _player.has_method("is_hidden"):
		hidden = bool(_player.call("is_hidden"))
	var stunned := _player.is_stunned()
	if _throw_button != null:
		var stones := int(_player.call("get_stones")) if _player.has_method("get_stones") else 0
		var throw_text := "扔石子 %d" % stones
		if _throw_button.text != throw_text:
			_throw_button.text = throw_text
		var throw_disabled := hidden or stunned or stones <= 0
		if _throw_button.disabled != throw_disabled:
			_throw_button.disabled = throw_disabled
	if _interact_button != null:
		var interact_text := "离开" if hidden else "互动"
		if _interact_button.text != interact_text:
			_interact_button.text = interact_text
		if _interact_button.disabled != stunned:
			_interact_button.disabled = stunned
	if _crouch_button != null:
		var crouch_disabled := hidden or stunned
		if _crouch_button.disabled != crouch_disabled:
			_crouch_button.disabled = crouch_disabled
	if _sprint_button != null:
		var sprint_disabled := hidden or stunned
		if _sprint_button.disabled != sprint_disabled:
			_sprint_button.disabled = sprint_disabled
	if _taser_button != null:
		var taser_text := "电击 %d" % _player.get_taser_charges()
		if _taser_button.text != taser_text:
			_taser_button.text = taser_text
		var taser_disabled := hidden or stunned or _player.get_taser_charges() <= 0
		if _taser_button.disabled != taser_disabled:
			_taser_button.disabled = taser_disabled
	if _pistol_button != null:
		var pistol_text := "手枪 %d" % _player.get_pistol_ammo()
		if _pistol_button.text != pistol_text:
			_pistol_button.text = pistol_text
		var pistol_disabled := hidden or stunned or not _player.has_pistol or _player.get_pistol_ammo() <= 0
		if _pistol_button.disabled != pistol_disabled:
			_pistol_button.disabled = pistol_disabled


func _auto_touch_enabled() -> bool:
	return _touch_supported


func _touch_should_show() -> bool:
	if _force_touch_mode == 1:
		return true
	if _force_touch_mode == 0:
		return false
	return _auto_touch_enabled()


func _toggle_touch_ui() -> void:
	set_touch_ui_forced(not _touch_should_show())


func _apply_touch_visibility() -> void:
	var should_show := _touch_should_show()
	if should_show == _touch_layer_shown:
		return
	_touch_layer_shown = should_show
	_touch_layer.visible = should_show
	_desktop_hint.visible = not should_show
	_position_inventory_panel()
	if not should_show:
		_joystick.reset_value()
		if _player != null and is_instance_valid(_player):
			_player.clear_joystick_input()


func _update_status_text() -> void:
	if _player == null or _status_label == null or not is_instance_valid(_player):
		return
	var hidden := bool(_player.call("is_hidden")) if _player.has_method("is_hidden") else false
	var mode_name: String = "躲藏中" if hidden else _player.get_move_mode_name()
	var stones := int(_player.call("get_stones")) if _player.has_method("get_stones") else 0
	var stamina := int(round(float(_player.call("get_stamina_ratio")) * 100.0)) if _player.has_method("get_stamina_ratio") else 100
	var taser := int(_player.call("get_taser_charges")) if _player.has_method("get_taser_charges") else 0
	var weapon_line := "电击器 %d" % taser
	if _player.has_pistol:
		weapon_line += "    消音手枪 %d 发" % _player.get_pistol_ammo()
	else:
		weapon_line += "    （未拾取手枪）"
	var health_halves := int(_player.call("get_health_halves")) if _player.has_method("get_health_halves") else HealthCfg.MAX_HEALTH_HALVES
	var max_halves := int(_player.call("get_max_health_halves")) if _player.has_method("get_max_health_halves") else HealthCfg.MAX_HEALTH_HALVES
	var healing_text := " · 恢复中" if (_player.has_method("is_healing") and bool(_player.call("is_healing"))) else ""
	var new_text: String = "%s\n移动模式：%s    动作：%s    石子：%d\n体力：%d%%    %s\n生命：%s%s\n噪音：%s\n敌人：%s\n目标：%s" % [
		_level_text,
		mode_name,
		_player.get_animation_state_name(),
		stones,
		stamina,
		weapon_line,
		"%d/%d 心" % [health_halves, max_halves],
		healing_text,
		_noise_text(_player.get_noise_radius()),
		_enemy_status_text(),
		_objective_text,
	]
	if _status_label.text != new_text:
		_status_label.text = new_text


func _noise_text(radius: float) -> String:
	if radius <= 0.001:
		return "无"
	if radius <= 1.5:
		return "小 · %.1f 米" % radius
	if radius <= 3.5:
		return "中 · %.1f 米" % radius
	return "大 · %.1f 米" % radius


func _update_debug_text() -> void:
	if _player == null or _debug_label == null or not is_instance_valid(_player):
		return
	var pos := _player.global_position
	var speed := Vector2(_player.velocity.x, _player.velocity.z).length()
	var text: String = "调试面板（F3 关闭）\n"
	text += "状态：%s / %s\n" % [_player.get_move_mode_name(), _player.get_animation_state_name()]
	if _player.has_method("get_stamina_ratio"):
		var debug_weapon: String = "电击器 %d" % int(_player.call("get_taser_charges"))
		if _player.has_pistol:
			debug_weapon += "  手枪 %d 发" % _player.get_pistol_ammo()
		if _player.has_method("is_stunned") and bool(_player.call("is_stunned")):
			debug_weapon += "  [眩晕中]"
		text += "体力：%d%%    %s\n" % [int(round(float(_player.call("get_stamina_ratio")) * 100.0)), debug_weapon]
	if _player.has_method("get_health_halves"):
		text += "生命：%d/%d 心    无敌：%.1f 秒    持续恢复：%s\n" % [
			int(_player.call("get_health_halves")),
			int(_player.call("get_max_health_halves")),
			float(_player.call("get_invulnerability_remaining")) if _player.has_method("get_invulnerability_remaining") else 0.0,
			("是" if (_player.has_method("is_healing") and bool(_player.call("is_healing"))) else "否"),
		]
	if _player.has_method("is_hidden"):
		var stones := int(_player.call("get_stones")) if _player.has_method("get_stones") else 0
		text += "躲藏：%s    石子：%d\n" % ["是" if bool(_player.call("is_hidden")) else "否", stones]
	text += "动画资源：%s\n" % _player.get_current_animation_name()
	text += "位置：x %.2f   z %.2f   y %.2f\n" % [pos.x, pos.z, pos.y]
	text += "水平速度：%.2f m/s\n" % speed
	text += "碰撞胶囊：半径 %.2f · 高 %.2f · 显示中\n" % [Cfg.CAPSULE_RADIUS, Cfg.CAPSULE_HEIGHT]
	text += "噪音半径：%.1f 米\n" % _player.get_noise_radius()
	text += "触屏界面：%s\n" % ("显示" if _touch_layer_shown else "隐藏")
	text += "%s\n" % _quality_text
	var wanted_level := AlertManager.get_wanted_level()
	var wanted_stars := ""
	for i in range(WantedCfg.MAX_STARS):
		wanted_stars += WantedCfg.STAR_FULL if i < wanted_level else WantedCfg.STAR_EMPTY
	var wanted_line: String = "通缉：%s (%d/%d 星)" % [wanted_stars, wanted_level, WantedCfg.MAX_STARS]
	if wanted_level > 0:
		if AlertManager.is_wanted_countdown_active():
			wanted_line += "   倒计时 %.1f 秒" % maxf(AlertManager.get_wanted_countdown_remaining(), 0.0)
		elif wanted_level >= WantedCfg.MAX_STARS:
			wanted_line += "   全城通缉"
		else:
			wanted_line += "   追捕中"
		if wanted_level >= 4:
			var reinforcement_count := 0
			for enemy in _enemies:
				if enemy != null and is_instance_valid(enemy) and enemy.has_method("is_reinforcement") and bool(enemy.call("is_reinforcement")):
					reinforcement_count += 1
			wanted_line += "   增援 %d 名" % reinforcement_count
		if AlertManager.is_extraction_locked():
			wanted_line += "   撤离点封锁"
	text += wanted_line + "\n"
	if _debug_extra_text != "":
		text += _debug_extra_text + "\n"
	text += "全局警戒：%d%%   发现敌人：%d\n" % [
		int(round(AlertManager.get_global_alert() * 100.0)),
		AlertManager.get_discovered_count(),
	]
	text += _enemy_debug_text()
	if _debug_label.text != text:
		_debug_label.text = text


func _enemy_status_text() -> String:
	var best: Node = null
	var best_alert := -1.0
	for enemy in _enemies:
		if enemy == null or not is_instance_valid(enemy) or not enemy.has_method("get_alert_ratio"):
			continue
		var value: float = float(enemy.call("get_alert_ratio"))
		if value > best_alert:
			best_alert = value
			best = enemy
	if best == null:
		return "无"
	return "%s   警觉 %d%%" % [
		String(best.call("get_state_name")),
		int(round(best_alert * 100.0)),
	]


func _enemy_debug_text() -> String:
	if _enemies.is_empty():
		return "敌人：无"
	var text: String = ""
	var index := 0
	for enemy in _enemies:
		if enemy == null or not is_instance_valid(enemy) or not enemy.has_method("get_state_name"):
			continue
		index += 1
		var reinforcement_tag := ""
		if enemy.has_method("is_reinforcement") and bool(enemy.call("is_reinforcement")):
			reinforcement_tag = "（增援）"
		text += "敌人%d%s：%s   警觉 %d%%\n" % [
			index,
			reinforcement_tag,
			String(enemy.call("get_state_name")),
			int(enemy.call("get_alert_percent")),
		]
		text += "  距离：%.2f 米 · 视线：%s · 射线：%d 条\n" % [
			float(enemy.call("get_distance_to_player")),
			String(enemy.call("get_vision_status_text")),
			int(enemy.call("get_debug_ray_count")),
		]
		if enemy.has_method("get_capture_progress"):
			var capture_progress: float = float(enemy.call("get_capture_progress"))
			if capture_progress > 0.001:
				text += "  抓捕进度：%d%%\n" % int(round(capture_progress * 100.0))
	if index == 0:
		return "敌人：无"
	return text


func _sync_enemy_debug_visibility() -> void:
	for enemy in _enemies:
		if enemy == null or not is_instance_valid(enemy):
			continue
		if enemy.has_method("set_debug_visible"):
			enemy.call("set_debug_visible", _debug_visible)


func _on_move_mode_changed(mode: int) -> void:
	_sync_mode_buttons(mode)


func _sync_mode_buttons(mode: int) -> void:
	if _crouch_button != null:
		_crouch_button.set_pressed_no_signal(mode == PlayerScript.MoveMode.CROUCH)
	if _sprint_button != null:
		_sprint_button.set_pressed_no_signal(mode == PlayerScript.MoveMode.SPRINT)


func _on_crouch_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	if _player != null and is_instance_valid(_player):
		_player.toggle_crouch()


func _on_sprint_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	if _player != null and is_instance_valid(_player):
		_player.toggle_sprint()


func _on_joystick_changed(value: Vector2) -> void:
	if _player != null and is_instance_valid(_player):
		_player.set_joystick_input(value)


func _on_restart_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	restart_requested.emit()


func _on_menu_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	menu_requested.emit()


func _on_interact_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	interact_requested.emit()


func _on_interact_button_down() -> void:
	_interact_held = true


func _on_interact_button_up() -> void:
	_interact_held = false


func is_interact_held() -> bool:
	return _interact_held


func _on_throw_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	throw_requested.emit()


func _on_taser_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	taser_requested.emit()


func _on_pistol_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	pistol_requested.emit()


func _on_next_level_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	next_level_requested.emit()


# ---------------- 界面构建 ----------------

func _build_ui() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# 左上状态面板
	var top_bar := HBoxContainer.new()
	top_bar.name = "TopBar"
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(top_bar)
	_place(top_bar, 0.0, 0.0, 1.0, 0.0, Rect2(24.0, 20.0, -48.0, 235.0))

	_status_panel = PanelContainer.new()
	_status_panel.name = "StatusPanel"
	_status_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_panel.add_theme_stylebox_override("panel", _panel_style())
	var status_box := VBoxContainer.new()
	status_box.name = "StatusBox"
	status_box.add_theme_constant_override("separation", 6)
	status_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_panel.add_child(status_box)
	_hearts_row = HBoxContainer.new()
	_hearts_row.name = "HeartsRow"
	_hearts_row.add_theme_constant_override("separation", 4)
	_hearts_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_box.add_child(_hearts_row)
	for i in range(HealthCfg.MAX_HEARTS):
		var heart := TextureRect.new()
		heart.name = "Heart_%d" % i
		heart.texture = HEART_EMPTY
		heart.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		heart.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		heart.custom_minimum_size = Vector2(30.0, 30.0)
		heart.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hearts_row.add_child(heart)
		_heart_icons.append(heart)
	_status_label = _make_label("", 22, COLOR_TEXT)
	status_box.add_child(_status_label)
	top_bar.add_child(_status_panel)
	_build_inventory_panel()

	var top_spacer := Control.new()
	top_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(top_spacer)

	# 右上调试面板
	_debug_panel = PanelContainer.new()
	_debug_panel.name = "DebugPanel"
	_debug_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_debug_panel.add_theme_stylebox_override("panel", _panel_style())
	_debug_label = _make_label("", 18, COLOR_MUTED)
	_debug_label.custom_minimum_size = Vector2(600.0, 0.0)
	_debug_panel.add_child(_debug_label)
	_root.add_child(_debug_panel)
	_place(_debug_panel, 1.0, 0.0, 1.0, 0.0, Rect2(-640.0, 20.0, 620.0, 640.0))

	# 顶部居中：抓捕进度
	_capture_panel = PanelContainer.new()
	_capture_panel.name = "CapturePanel"
	_capture_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_capture_panel.add_theme_stylebox_override("panel", _panel_style())
	var capture_box := VBoxContainer.new()
	capture_box.add_theme_constant_override("separation", 8)
	_capture_panel.add_child(capture_box)
	var capture_label := _make_label("敌人正在抓捕你！快跑！", 22, Color(1.0, 0.78, 0.72, 1.0))
	capture_label.name = "CaptureLabel"
	capture_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	capture_box.add_child(capture_label)
	_capture_bar = ProgressBar.new()
	_capture_bar.name = "CaptureBar"
	_capture_bar.min_value = 0.0
	_capture_bar.max_value = 100.0
	_capture_bar.value = 0.0
	_capture_bar.show_percentage = false
	_capture_bar.custom_minimum_size = Vector2(400.0, 18.0)
	_capture_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_capture_bar.add_theme_stylebox_override("background", _capture_bar_style(false))
	_capture_bar.add_theme_stylebox_override("fill", _capture_bar_style(true))
	capture_box.add_child(_capture_bar)
	_root.add_child(_capture_panel)
	_place(_capture_panel, 0.5, 0.0, 0.5, 0.0, Rect2(-230.0, 126.0, 460.0, 96.0))
	_capture_panel.visible = false

	# 顶部居中：通缉星级与消星倒计时
	_wanted_panel = PanelContainer.new()
	_wanted_panel.name = "WantedPanel"
	_wanted_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wanted_panel.add_theme_stylebox_override("panel", _panel_style())
	var wanted_box := HBoxContainer.new()
	wanted_box.name = "WantedBox"
	wanted_box.alignment = BoxContainer.ALIGNMENT_CENTER
	wanted_box.add_theme_constant_override("separation", 10)
	_wanted_panel.add_child(wanted_box)
	var wanted_title := _make_label("通缉", 22, COLOR_TEXT)
	wanted_title.name = "WantedTitle"
	wanted_box.add_child(wanted_title)
	_wanted_stars_label = _make_label("", 28, WantedCfg.COLOR_STAR)
	_wanted_stars_label.name = "WantedStars"
	wanted_box.add_child(_wanted_stars_label)
	_wanted_timer_label = _make_label("", 22, COLOR_MUTED)
	_wanted_timer_label.name = "WantedTimer"
	wanted_box.add_child(_wanted_timer_label)
	_root.add_child(_wanted_panel)
	_place(_wanted_panel, 0.5, 0.0, 0.5, 0.0, Rect2(-230.0, 18.0, 460.0, 52.0))
	_wanted_panel.visible = false

	# 顶部居中：体力条
	_stamina_panel = PanelContainer.new()
	_stamina_panel.name = "StaminaPanel"
	_stamina_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stamina_panel.add_theme_stylebox_override("panel", _panel_style())
	var stamina_box := HBoxContainer.new()
	stamina_box.name = "StaminaBox"
	stamina_box.add_theme_constant_override("separation", 10)
	_stamina_panel.add_child(stamina_box)
	_stamina_label = _make_label("体力 100%", 20, COLOR_TEXT)
	_stamina_label.name = "StaminaLabel"
	stamina_box.add_child(_stamina_label)
	_stamina_bar = ProgressBar.new()
	_stamina_bar.name = "StaminaBar"
	_stamina_bar.min_value = 0.0
	_stamina_bar.max_value = 100.0
	_stamina_bar.value = 100.0
	_stamina_bar.show_percentage = false
	_stamina_bar.custom_minimum_size = Vector2(180.0, 14.0)
	_stamina_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_stamina_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stamina_bar.add_theme_stylebox_override("background", _stamina_bar_style(false))
	_stamina_bar.add_theme_stylebox_override("fill", _stamina_bar_style(true))
	stamina_box.add_child(_stamina_bar)
	_root.add_child(_stamina_panel)
	_place(_stamina_panel, 0.5, 0.0, 0.5, 0.0, Rect2(-170.0, 76.0, 340.0, 40.0))

	# 事件提示（拾取武器/被地雷炸晕等）
	_message_label = _make_label("", 22, Color(0.92, 0.98, 0.78, 1.0))
	_message_label.name = "MessageLabel"
	_message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_message_label.add_theme_stylebox_override("normal", _hint_style())
	_root.add_child(_message_label)
	_place(_message_label, 0.5, 0.0, 0.5, 0.0, Rect2(-340.0, 126.0, 680.0, 44.0))
	_message_label.visible = false

	# 物资柜搜索进度
	_search_panel = PanelContainer.new()
	_search_panel.name = "SearchPanel"
	_search_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_search_panel.add_theme_stylebox_override("panel", _panel_style())
	var search_box := HBoxContainer.new()
	search_box.name = "SearchBox"
	search_box.add_theme_constant_override("separation", 10)
	_search_panel.add_child(search_box)
	_search_label = _make_label("搜索物资柜… 0%", 20, COLOR_TEXT)
	_search_label.name = "SearchLabel"
	search_box.add_child(_search_label)
	_search_bar = ProgressBar.new()
	_search_bar.name = "SearchBar"
	_search_bar.min_value = 0.0
	_search_bar.max_value = 100.0
	_search_bar.value = 0.0
	_search_bar.show_percentage = false
	_search_bar.custom_minimum_size = Vector2(170.0, 14.0)
	_search_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_search_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_search_bar.add_theme_stylebox_override("background", _stamina_bar_style(false))
	_search_bar.add_theme_stylebox_override("fill", _stamina_bar_style(true))
	search_box.add_child(_search_bar)
	_root.add_child(_search_panel)
	_place(_search_panel, 0.5, 0.0, 0.5, 0.0, Rect2(-170.0, 172.0, 340.0, 40.0))
	_search_panel.visible = false

	# 桌面键位提示
	_desktop_hint = _make_label(
		"WASD / 方向键 移动    C 蹲下    Shift 奔跑    E 互动/躲藏/拆雷/推车（点按粘手）    Q 扔石子    F 电击    R 开枪\n1/2 切换道具    3 小药    4 大药    点击背包可用道具    F8 画质    M 静音    F3 调试    F9 触控    Esc 返回",
		18, COLOR_MUTED)
	_desktop_hint.name = "DesktopHint"
	_desktop_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_desktop_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_desktop_hint.add_theme_stylebox_override("normal", _hint_style())
	_root.add_child(_desktop_hint)
	_place(_desktop_hint, 0.0, 1.0, 1.0, 1.0, Rect2(24.0, -84.0, -48.0, 60.0))

	# 触屏层
	_touch_layer = Control.new()
	_touch_layer.name = "TouchLayer"
	_touch_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_touch_layer)
	_touch_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_touch_layer.visible = false

	_joystick = JOYSTICK_SCRIPT.new()
	_joystick.name = "Joystick"
	_touch_layer.add_child(_joystick)
	_place(_joystick, 0.0, 1.0, 0.0, 1.0, Rect2(28.0, -292.0, 260.0, 260.0))
	_joystick.input_changed.connect(_on_joystick_changed)

	var button_box := GridContainer.new()
	button_box.name = "ActionButtons"
	button_box.columns = 3
	button_box.add_theme_constant_override("h_separation", 12)
	button_box.add_theme_constant_override("v_separation", 10)
	_touch_layer.add_child(button_box)
	_place(button_box, 1.0, 1.0, 1.0, 1.0, Rect2(-466.0, -280.0, 438.0, 260.0))

	_crouch_button = _make_touch_button("蹲下")
	_crouch_button.name = "CrouchButton"
	_crouch_button.pressed.connect(_on_crouch_pressed)
	button_box.add_child(_crouch_button)

	_sprint_button = _make_touch_button("奔跑")
	_sprint_button.name = "SprintButton"
	_sprint_button.pressed.connect(_on_sprint_pressed)
	button_box.add_child(_sprint_button)

	_interact_button = _make_touch_command_button("互动")
	_interact_button.name = "InteractButton"
	_interact_button.pressed.connect(_on_interact_pressed)
	_interact_button.button_down.connect(_on_interact_button_down)
	_interact_button.button_up.connect(_on_interact_button_up)
	button_box.add_child(_interact_button)

	_throw_button = _make_touch_command_button("扔石子 3")
	_throw_button.name = "ThrowButton"
	_throw_button.pressed.connect(_on_throw_pressed)
	button_box.add_child(_throw_button)

	_taser_button = _make_touch_command_button("电击 3")
	_taser_button.name = "TaserButton"
	_taser_button.pressed.connect(_on_taser_pressed)
	button_box.add_child(_taser_button)

	_pistol_button = _make_touch_command_button("手枪 0")
	_pistol_button.name = "PistolButton"
	_pistol_button.pressed.connect(_on_pistol_pressed)
	button_box.add_child(_pistol_button)

	var touch_hint := _make_label("摇杆移动 · 右侧按钮操作 · 背包格可点击", 20, COLOR_MUTED)
	touch_hint.name = "TouchHint"
	touch_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	touch_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	touch_hint.add_theme_stylebox_override("normal", _hint_style())
	_touch_layer.add_child(touch_hint)
	_place(touch_hint, 0.5, 1.0, 0.5, 1.0, Rect2(-200.0, -76.0, 330.0, 40.0))

	# 失败界面（最上层）
	_failure_overlay = Control.new()
	_failure_overlay.name = "FailureOverlay"
	_failure_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_failure_overlay)
	_failure_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_failure_overlay.visible = false

	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(0.01, 0.02, 0.03, 0.76)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_failure_overlay.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	center.name = "Center"
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_failure_overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var failure_panel := PanelContainer.new()
	failure_panel.name = "FailurePanel"
	failure_panel.add_theme_stylebox_override("panel", _failure_panel_style())
	center.add_child(failure_panel)

	var failure_box := VBoxContainer.new()
	failure_box.add_theme_constant_override("separation", 18)
	failure_panel.add_child(failure_box)

	var title := _make_label("任务失败", 46, Color(1.0, 0.86, 0.82, 1.0))
	title.name = "Title"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	failure_box.add_child(title)

	var message := _make_label("你被敌人抓住了", 24, COLOR_MUTED)
	message.name = "Message"
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	failure_box.add_child(message)

	var buttons := HBoxContainer.new()
	buttons.name = "Buttons"
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 20)
	failure_box.add_child(buttons)

	_restart_button = _make_action_button("重新开始")
	_restart_button.name = "RestartButton"
	_restart_button.pressed.connect(_on_restart_pressed)
	buttons.add_child(_restart_button)

	_menu_button = _make_action_button("返回主菜单")
	_menu_button.name = "MenuButton"
	_menu_button.pressed.connect(_on_menu_pressed)
	buttons.add_child(_menu_button)

	# 成功界面（最上层，与失败界面同结构）
	_victory_overlay = Control.new()
	_victory_overlay.name = "SuccessOverlay"
	_victory_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_victory_overlay)
	_victory_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_victory_overlay.visible = false

	var success_dim := ColorRect.new()
	success_dim.name = "Dim"
	success_dim.color = Color(0.01, 0.035, 0.025, 0.78)
	success_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_victory_overlay.add_child(success_dim)
	success_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var success_center := CenterContainer.new()
	success_center.name = "Center"
	success_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_victory_overlay.add_child(success_center)
	success_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var success_panel := PanelContainer.new()
	success_panel.name = "SuccessPanel"
	success_panel.add_theme_stylebox_override("panel", _victory_panel_style())
	success_center.add_child(success_panel)

	var success_box := VBoxContainer.new()
	success_box.add_theme_constant_override("separation", 18)
	success_panel.add_child(success_box)

	var success_title := _make_label("任务成功", 46, Color(0.82, 1.0, 0.88, 1.0))
	success_title.name = "Title"
	success_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	success_box.add_child(success_title)

	var success_message := _make_label("已取得情报芯片并成功撤离", 24, COLOR_MUTED)
	success_message.name = "Message"
	success_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	success_box.add_child(success_message)
	_victory_message = success_message

	var success_buttons := HBoxContainer.new()
	success_buttons.name = "Buttons"
	success_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	success_buttons.add_theme_constant_override("separation", 20)
	success_box.add_child(success_buttons)

	_victory_restart_button = _make_action_button("重新开始")
	_victory_restart_button.name = "RestartButton"
	_victory_restart_button.pressed.connect(_on_restart_pressed)
	success_buttons.add_child(_victory_restart_button)

	_next_level_button = _make_action_button("下一关")
	_next_level_button.name = "NextLevelButton"
	_next_level_button.visible = false
	_next_level_button.pressed.connect(_on_next_level_pressed)
	success_buttons.add_child(_next_level_button)

	_victory_menu_button = _make_action_button("返回主菜单")
	_victory_menu_button.name = "MenuButton"
	_victory_menu_button.pressed.connect(_on_menu_pressed)
	success_buttons.add_child(_victory_menu_button)

	# 顶层全屏闪光遮罩（爆炸/受击过渡用）
	_screen_flash = ColorRect.new()
	_screen_flash.name = "ScreenFlash"
	_screen_flash.color = Color(1.0, 0.52, 0.18, 0.0)
	_screen_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen_flash.visible = false
	_root.add_child(_screen_flash)
	_place(_screen_flash, 0.0, 0.0, 1.0, 1.0, Rect2())


func _build_inventory_panel() -> void:
	_inventory_panel = PanelContainer.new()
	_inventory_panel.name = "InventoryPanel"
	_inventory_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_inventory_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_inventory_panel.add_theme_stylebox_override("panel", _panel_style())
	var inventory_box := VBoxContainer.new()
	inventory_box.name = "InventoryBox"
	inventory_box.add_theme_constant_override("separation", 4)
	inventory_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inventory_panel.add_child(inventory_box)
	var title := _make_label("背包", 18, COLOR_MUTED)
	title.name = "InventoryTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inventory_box.add_child(title)
	_inventory_row = HBoxContainer.new()
	_inventory_row.name = "InventoryRow"
	_inventory_row.add_theme_constant_override("separation", 6)
	_inventory_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inventory_box.add_child(_inventory_row)
	_inventory_slot_views.clear()
	for i in range(InventoryCfg.SLOT_COUNT):
		var button := Button.new()
		button.name = "InventorySlot_%d" % i
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(54.0, 54.0)
		button.mouse_filter = Control.MOUSE_FILTER_STOP
		button.tooltip_text = "空背包格"
		button.add_theme_stylebox_override("normal", _inventory_slot_style(false))
		button.add_theme_stylebox_override("hover", _inventory_slot_style(false, true))
		button.add_theme_stylebox_override("pressed", _inventory_slot_style(true))
		button.add_theme_stylebox_override("disabled", _inventory_slot_style(false, false, true))
		button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		button.pressed.connect(_on_inventory_slot_pressed.bind(i))
		var icon := TextureRect.new()
		icon.name = "Icon"
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.visible = false
		button.add_child(icon)
		_place(icon, 0.0, 0.0, 1.0, 1.0, Rect2(7.0, 7.0, -7.0, -7.0))
		var count_label := _make_label("", 16, COLOR_TEXT)
		count_label.name = "Count"
		count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		count_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		count_label.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.06, 0.95))
		count_label.add_theme_constant_override("outline_size", 4)
		button.add_child(count_label)
		_place(count_label, 1.0, 0.0, 1.0, 1.0, Rect2(-34.0, 0.0, -4.0, -2.0))
		_inventory_row.add_child(button)
		_inventory_slot_views.append({"button": button, "icon": icon, "count": count_label})
	_root.add_child(_inventory_panel)
	_position_inventory_panel()


## 背包固定在左下角：桌面端放在底部按键提示条上方；触屏端放在摇杆上方，避免重叠。
func _position_inventory_panel() -> void:
	if _inventory_panel == null:
		return
	if _touch_layer_shown:
		_place(_inventory_panel, 0.0, 1.0, 0.0, 1.0, Rect2(24.0, -416.0, 330.0, 112.0))
	else:
		_place(_inventory_panel, 0.0, 1.0, 0.0, 1.0, Rect2(24.0, -208.0, 330.0, 112.0))


func _inventory_slot_style(pressed: bool, hover: bool = false, disabled: bool = false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	if disabled:
		style.bg_color = Color(0.04, 0.07, 0.10, 0.55)
		style.border_color = Color(0.43, 0.82, 0.92, 0.18)
	elif pressed:
		style.bg_color = Color(0.43, 0.82, 0.92, 0.85)
		style.border_color = Color(0.90, 0.98, 1.0, 0.95)
	elif hover:
		style.bg_color = Color(0.09, 0.15, 0.21, 0.94)
		style.border_color = Color(0.43, 0.82, 0.92, 0.85)
	else:
		style.bg_color = Color(0.05, 0.09, 0.13, 0.86)
		style.border_color = Color(0.43, 0.82, 0.92, 0.5)
	style.set_corner_radius_all(10)
	style.set_border_width_all(2)
	style.set_content_margin_all(0.0)
	return style


func _place(control: Control, anchor_left: float, anchor_top: float, anchor_right: float, anchor_bottom: float, offsets: Rect2) -> void:
	control.anchor_left = anchor_left
	control.anchor_top = anchor_top
	control.anchor_right = anchor_right
	control.anchor_bottom = anchor_bottom
	control.offset_left = offsets.position.x
	control.offset_top = offsets.position.y
	control.offset_right = offsets.end.x
	control.offset_bottom = offsets.end.y


func _make_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	if _font != null:
		label.add_theme_font_override("font", _font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _make_action_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_ALL
	button.custom_minimum_size = Vector2(260.0, 84.0)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if _font != null:
		button.add_theme_font_override("font", _font)
	button.add_theme_font_size_override("font_size", 30)
	button.add_theme_color_override("font_color", COLOR_TEXT)
	button.add_theme_color_override("font_hover_color", COLOR_TEXT)
	button.add_theme_color_override("font_pressed_color", COLOR_DARK_TEXT)
	button.add_theme_color_override("font_focus_color", COLOR_TEXT)
	button.add_theme_stylebox_override("normal", _button_style(false))
	button.add_theme_stylebox_override("hover", _button_style(false, true))
	button.add_theme_stylebox_override("pressed", _button_style(true))
	button.add_theme_stylebox_override("focus", _focus_style())
	return button


func _make_touch_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.toggle_mode = true
	button.focus_mode = Control.FOCUS_NONE
	button.keep_pressed_outside = true
	button.custom_minimum_size = Vector2(138.0, 80.0)
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	if _font != null:
		button.add_theme_font_override("font", _font)
	button.add_theme_font_size_override("font_size", 22)
	button.add_theme_color_override("font_color", COLOR_TEXT)
	button.add_theme_color_override("font_hover_color", COLOR_TEXT)
	button.add_theme_color_override("font_pressed_color", COLOR_DARK_TEXT)
	button.add_theme_color_override("font_focus_color", COLOR_TEXT)
	button.add_theme_stylebox_override("normal", _button_style(false))
	button.add_theme_stylebox_override("hover", _button_style(false, true))
	button.add_theme_stylebox_override("pressed", _button_style(true))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return button


func _make_touch_command_button(text: String) -> Button:
	var button := _make_touch_button(text)
	button.toggle_mode = false
	return button


func _button_style(pressed: bool, hover: bool = false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	if pressed:
		style.bg_color = Color(0.43, 0.82, 0.92, 0.94)
		style.border_color = Color(0.86, 0.97, 1.0, 0.95)
	else:
		style.bg_color = Color(0.05, 0.09, 0.13, 0.86) if not hover else Color(0.09, 0.15, 0.21, 0.94)
		style.border_color = Color(0.43, 0.82, 0.92, 0.75 if hover else 0.5)
	style.set_corner_radius_all(20)
	style.set_border_width_all(2)
	style.set_content_margin_all(14.0)
	return style


func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.07, 0.10, 0.78)
	style.border_color = Color(0.43, 0.82, 0.92, 0.38)
	style.set_corner_radius_all(18)
	style.set_border_width_all(2)
	style.content_margin_left = 18.0
	style.content_margin_right = 18.0
	style.content_margin_top = 12.0
	style.content_margin_bottom = 12.0
	return style


func _focus_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.43, 0.82, 0.92, 0.12)
	style.border_color = Color(0.86, 0.97, 1.0, 0.95)
	style.set_corner_radius_all(20)
	style.set_border_width_all(3)
	return style


func _capture_bar_style(filled: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	if filled:
		style.bg_color = Color(1.0, 0.36, 0.28, 0.96)
		style.border_color = Color(1.0, 0.72, 0.64, 0.95)
	else:
		style.bg_color = Color(0.03, 0.06, 0.09, 0.92)
		style.border_color = Color(0.43, 0.82, 0.92, 0.35)
	style.set_corner_radius_all(9)
	style.set_border_width_all(1)
	return style


func _stamina_bar_style(filled: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	if filled:
		style.bg_color = Color(0.42, 0.9, 0.72, 0.96)
		style.border_color = Color(0.78, 1.0, 0.9, 0.95)
	else:
		style.bg_color = Color(0.03, 0.06, 0.09, 0.92)
		style.border_color = Color(0.43, 0.82, 0.92, 0.35)
	style.set_corner_radius_all(7)
	style.set_border_width_all(1)
	return style


func _failure_panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.05, 0.07, 0.96)
	style.border_color = Color(1.0, 0.42, 0.34, 0.72)
	style.set_corner_radius_all(24)
	style.set_border_width_all(2)
	style.content_margin_left = 40.0
	style.content_margin_right = 40.0
	style.content_margin_top = 30.0
	style.content_margin_bottom = 30.0
	return style


func _victory_panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.07, 0.06, 0.96)
	style.border_color = Color(0.45, 0.95, 0.66, 0.78)
	style.set_corner_radius_all(24)
	style.set_border_width_all(2)
	style.content_margin_left = 40.0
	style.content_margin_right = 40.0
	style.content_margin_top = 30.0
	style.content_margin_bottom = 30.0
	return style


## 底部提示文字的底板：避免文字压在道具上时看不清。
func _hint_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.07, 0.10, 0.66)
	style.border_color = Color(0.43, 0.82, 0.92, 0.22)
	style.set_corner_radius_all(14)
	style.set_border_width_all(1)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 4.0
	style.content_margin_bottom = 4.0
	return style
