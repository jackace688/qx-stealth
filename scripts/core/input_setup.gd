extends RefCounted
## 输入动作在这里集中定义，避免手写 project.godot 的 InputEvent 序列化。
## 玩家与 HUD 在 _ready 时调用 ensure_actions()；重复调用安全。

const ACTIONS := {
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"move_up": [KEY_W, KEY_UP],
	"move_down": [KEY_S, KEY_DOWN],
	"crouch_toggle": [KEY_C],
	"sprint_toggle": [KEY_SHIFT],
	"interact": [KEY_E],
	"throw_stone": [KEY_Q],
	"use_taser": [KEY_F],
	"fire_pistol": [KEY_R],
	"select_item_1": [KEY_1],
	"select_item_2": [KEY_2],
	"use_small_medkit": [KEY_3],
	"use_large_medkit": [KEY_4],
	"debug_toggle": [KEY_F3],
	"quality_toggle": [KEY_F8],
	"toggle_touch_ui": [KEY_F9],
	"mute_audio": [KEY_M],
}


static func ensure_actions() -> void:
	for action_name in ACTIONS:
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name, 0.2)
		var keys: Array = ACTIONS[action_name]
		for key in keys:
			var event := InputEventKey.new()
			event.physical_keycode = int(key)
			if not InputMap.action_has_event(action_name, event):
				InputMap.action_add_event(action_name, event)
