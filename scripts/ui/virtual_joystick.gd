extends Control
## 屏幕虚拟摇杆：支持多点触控中的单指拖动，也支持鼠标按下拖动（桌面调试）。
## 在 _input 中用视口坐标处理事件，再换算到本控件中心，避免 GUI 局部坐标差异。
## value 范围 [-1,1]：x 向右、y 向下，与键盘移动输入保持一致。

signal input_changed(value: Vector2)

const BASE_RADIUS := 90.0
const KNOB_RADIUS := 34.0
const DEAD_ZONE := 0.12
const TOUCH_SLOP := 1.15

var value := Vector2.ZERO

var _touch_index := -1
var _mouse_active := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)
	visibility_changed.connect(_on_visibility_changed)
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		if is_visible_in_tree():
			reset_value()


func _on_visibility_changed() -> void:
	if not is_visible_in_tree():
		reset_value()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if _touch_index == -1 and (not _mouse_active) and _is_inside_zone(touch.position):
				_touch_index = touch.index
				_update_from_pointer(touch.position)
				get_viewport().set_input_as_handled()
		elif touch.index == _touch_index and (not touch.pressed or touch.canceled):
			_touch_index = -1
			_set_value(Vector2.ZERO)
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _touch_index:
			_update_from_pointer(drag.position)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var mouse_button := event as InputEventMouseButton
		if mouse_button.button_index == MOUSE_BUTTON_LEFT:
			if mouse_button.pressed:
				if _touch_index == -1 and (not _mouse_active) and _is_inside_zone(mouse_button.position):
					_mouse_active = true
					_update_from_pointer(mouse_button.position)
					get_viewport().set_input_as_handled()
			elif _mouse_active:
				_mouse_active = false
				_set_value(Vector2.ZERO)
				get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		if _mouse_active:
			_update_from_pointer(motion.position)


func reset_value() -> void:
	_touch_index = -1
	_mouse_active = false
	_set_value(Vector2.ZERO)


func get_base_radius() -> float:
	return BASE_RADIUS


func _center_global() -> Vector2:
	return global_position + size * 0.5


func _is_inside_zone(viewport_point: Vector2) -> bool:
	if viewport_point.distance_to(_center_global()) <= BASE_RADIUS * TOUCH_SLOP:
		return true
	# 触屏断触修复：左下大片区域按下也算拖动摇杆，避免必须精确点在小圆里。
	var viewport_size := get_viewport_rect().size
	return viewport_point.x <= viewport_size.x * 0.45 and viewport_point.y >= viewport_size.y * 0.22 and viewport_point.y <= viewport_size.y


func _update_from_pointer(viewport_point: Vector2) -> void:
	var offset := (viewport_point - _center_global()) / BASE_RADIUS
	offset = offset.limit_length(1.0)
	if offset.length() < DEAD_ZONE:
		offset = Vector2.ZERO
	_set_value(offset)


func _set_value(new_value: Vector2) -> void:
	if new_value.is_equal_approx(value):
		return
	value = new_value
	input_changed.emit(value)
	queue_redraw()


func _draw() -> void:
	var center := size * 0.5
	draw_circle(center, BASE_RADIUS, Color(0.04, 0.07, 0.10, 0.55))
	draw_arc(center, BASE_RADIUS, 0.0, TAU, 64, Color(0.62, 0.82, 0.92, 0.50), 3.0, true)
	draw_arc(center, BASE_RADIUS * 0.55, 0.0, TAU, 48, Color(0.62, 0.82, 0.92, 0.18), 2.0, true)
	var knob_center := center + value * BASE_RADIUS
	draw_circle(knob_center, KNOB_RADIUS, Color(0.43, 0.82, 0.92, 0.92))
	draw_arc(knob_center, KNOB_RADIUS, 0.0, TAU, 48, Color(0.93, 0.98, 1.0, 0.85), 3.0, true)
