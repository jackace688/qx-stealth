extends SceneTree

## 阶段 2 无界面集成测试：移动方向、速度/噪音、动画切换、碰撞、相机跟随、HUD/触屏输入。
## 运行：godot --headless --fixed-fps 60 --path . --script tools/stage2_test.gd

const LEVEL_PATH := "res://scenes/game/training_yard.tscn"
const MovementCfg := preload("res://config/movement_config.gd")
const CameraCfg := preload("res://config/camera_config.gd")

var _failures: Array[String] = []
var _passes := 0


func _check(condition: bool, label: String) -> void:
	if condition:
		_passes += 1
		print("  [PASS] ", label)
	else:
		_failures.append(label)
		print("  [FAIL] ", label)


func _approx(value: float, target: float, tolerance: float) -> bool:
	return absf(value - target) <= tolerance


func _wait_physics(frames: int) -> void:
	for _i in range(frames):
		await physics_frame


func _wait_process(frames: int) -> void:
	for _i in range(frames):
		await process_frame


func _horizontal_speed(player) -> float:
	return Vector2(player.velocity.x, player.velocity.z).length()


func _initialize() -> void:
	var packed: PackedScene = load(LEVEL_PATH)
	if packed == null:
		push_error("无法加载训练场：" + LEVEL_PATH)
		quit(1)
		return
	var yard: Node = packed.instantiate()
	root.add_child(yard)
	await _wait_physics(4)
	await _wait_process(4)

	var player = yard.get_node_or_null("Player")
	var camera_rig = yard.get_node_or_null("CameraRig")
	var camera = camera_rig.get_node_or_null("Camera3D") if camera_rig != null else null
	var hud = yard.get_node_or_null("HUD")
	_check(player != null and camera_rig != null and camera != null and hud != null, "训练场 Player/CameraRig/Camera3D/HUD 节点齐全")
	if player == null or camera_rig == null or camera == null or hud == null:
		print("STAGE2_FAILED: ", _failures)
		quit(1)
		return

	print("== 相机参数 ==")
	var cam_basis: Basis = camera.global_transform.basis
	var flat_right := Vector3(cam_basis.x.x, 0.0, cam_basis.x.z).normalized()
	var flat_forward := Vector3(-cam_basis.z.x, 0.0, -cam_basis.z.z).normalized()
	_check(camera.projection == Camera3D.PROJECTION_ORTHOGONAL, "相机正交投影")
	_check(_approx(camera.size, CameraCfg.ORTHO_SIZE, 0.001), "正交尺寸 %.1f" % CameraCfg.ORTHO_SIZE)
	_check((camera.rotation_degrees - CameraCfg.ROTATION_DEGREES).length() < 0.05, "相机旋转为固定 (-45, 45, 0)")
	_check(flat_right.dot(Vector3(0.7071068, 0.0, -0.7071068)) > 0.999, "屏幕右方向 = (0.707, 0, -0.707)")
	_check(flat_forward.dot(Vector3(-0.7071068, 0.0, -0.7071068)) > 0.999, "屏幕前方向 = (-0.707, 0, -0.707)")
	_check(cam_basis.z.y > 0.6, "相机俯角向下 45°")
	_check(camera.current, "相机为当前相机")
	var desired0: Vector3 = player.global_position + Vector3.UP * CameraCfg.TARGET_HEIGHT_OFFSET
	_check(camera_rig.global_position.distance_to(desired0) < 0.12, "相机初始位置对准玩家胸口高度")

	print("== 输入动作 ==")
	for action_name in ["move_left", "move_right", "move_up", "move_down", "crouch_toggle", "sprint_toggle", "debug_toggle", "toggle_touch_ui"]:
		_check(InputMap.has_action(action_name), "输入动作已注册：" + action_name)
	_check(InputMap.action_get_events("move_left").size() >= 2 and InputMap.action_get_events("move_up").size() >= 2, "WASD 与方向键同时绑定")

	print("== 站立行走与方向 ==")
	player.place_at(Vector3(6.5, 0.02, 7.5), 180.0)
	await _wait_physics(6)
	var start_pos: Vector3 = player.global_position
	Input.action_press("move_up")
	await _wait_physics(30)
	var moved: Vector3 = player.global_position - start_pos
	var moved_flat := Vector3(moved.x, 0.0, moved.z)
	_check(moved_flat.length() > 0.8, "按住 move_up 后玩家明显移动")
	_check(moved_flat.normalized().dot(flat_forward) > 0.985, "move_up 沿相机前方斜线移动")
	_check(_approx(_horizontal_speed(player), MovementCfg.WALK_SPEED, 0.25), "行走速度 ≈ %.1f" % MovementCfg.WALK_SPEED)
	_check(player.get_move_mode_name() == "站立", "移动模式：站立")
	_check(player.get_animation_state_name() == "行走", "动画状态：行走")
	_check(player.get_current_animation_name() == MovementCfg.ANIM_WALK, "播放 stealth/walk")
	_check(_approx(player.get_noise_radius(), MovementCfg.WALK_NOISE_RADIUS, 0.001), "行走噪音半径 ≈ %.1f" % MovementCfg.WALK_NOISE_RADIUS)
	await _wait_process(2)
	var hud_text: String = hud.get_status_text()
	_check(hud_text.contains("移动模式：站立") and hud_text.contains("动作：行走") and hud_text.contains("中"), "HUD 显示站立/行走/中噪音")
	Input.action_release("move_up")
	await _wait_physics(10)
	_check(player.get_animation_state_name() == "待机", "停步后动画状态：待机")
	_check(player.get_current_animation_name() == MovementCfg.ANIM_IDLE, "停步后播放 stealth/idle")
	_check(player.get_noise_radius() <= 0.001, "停步后噪音为无")

	player.place_at(Vector3(-6.0, 0.02, -6.0), 180.0)
	await _wait_physics(4)
	start_pos = player.global_position
	Input.action_press("move_right")
	await _wait_physics(24)
	moved = player.global_position - start_pos
	moved_flat = Vector3(moved.x, 0.0, moved.z)
	_check(moved_flat.length() > 0.5, "按住 move_right 后玩家明显移动")
	_check(moved_flat.normalized().dot(flat_right) > 0.985, "move_right 沿相机右方斜线移动")
	Input.action_release("move_right")
	await _wait_physics(8)

	print("== 蹲下 ==")
	player.place_at(Vector3(-2.5, 0.02, 7.5), 180.0)
	await _wait_physics(4)
	player.toggle_crouch()
	await _wait_process(2)
	_check(player.get_move_mode_name() == "蹲下", "切换后移动模式：蹲下")
	_check(hud.get_crouch_button().button_pressed and not hud.get_sprint_button().button_pressed, "HUD 蹲下按钮高亮，奔跑按钮未高亮")
	_check(player.get_animation_state_name() == "蹲下待机" and player.get_current_animation_name() == MovementCfg.ANIM_CROUCH_IDLE, "蹲下静止播放 stealth/crouch_idle")
	_check(player.get_noise_radius() <= 0.001, "蹲下静止无噪音")
	Input.action_press("move_up")
	await _wait_physics(36)
	_check(_approx(_horizontal_speed(player), MovementCfg.CROUCH_SPEED, 0.2), "蹲行速度 ≈ %.1f" % MovementCfg.CROUCH_SPEED)
	_check(player.get_animation_state_name() == "蹲行", "动画状态：蹲行")
	_check(player.get_current_animation_name() == MovementCfg.ANIM_CROUCH_WALK, "播放 stealth/crouch_walk")
	_check(_approx(player.get_noise_radius(), MovementCfg.CROUCH_NOISE_RADIUS, 0.001), "蹲行噪音半径 ≈ %.1f" % MovementCfg.CROUCH_NOISE_RADIUS)
	await _wait_process(2)
	hud_text = hud.get_status_text()
	_check(hud_text.contains("移动模式：蹲下") and hud_text.contains("动作：蹲行") and hud_text.contains("小"), "HUD 显示蹲下/蹲行/小噪音")
	Input.action_release("move_up")
	await _wait_physics(8)
	_check(player.get_animation_state_name() == "蹲下待机" and player.get_noise_radius() <= 0.001, "蹲行停步回到蹲下待机且无噪音")

	print("== 奔跑 ==")
	player.toggle_sprint()
	await _wait_process(2)
	_check(player.get_move_mode_name() == "奔跑", "切换后移动模式：奔跑")
	_check(hud.get_sprint_button().button_pressed and not hud.get_crouch_button().button_pressed, "HUD 奔跑按钮高亮，蹲下按钮未高亮")
	player.place_at(Vector3(-2.5, 0.02, 7.5), 180.0)
	await _wait_physics(4)
	_check(player.get_animation_state_name() == "待机", "奔跑静止动画状态：待机")
	Input.action_press("move_up")
	await _wait_physics(30)
	_check(_approx(_horizontal_speed(player), MovementCfg.SPRINT_SPEED, 0.3), "奔跑速度 ≈ %.1f" % MovementCfg.SPRINT_SPEED)
	_check(player.get_animation_state_name() == "奔跑", "动画状态：奔跑")
	_check(player.get_current_animation_name() == MovementCfg.ANIM_RUN, "播放 stealth/run")
	_check(_approx(player.get_noise_radius(), MovementCfg.SPRINT_NOISE_RADIUS, 0.001), "奔跑噪音半径 ≈ %.1f" % MovementCfg.SPRINT_NOISE_RADIUS)
	await _wait_process(2)
	hud_text = hud.get_status_text()
	_check(hud_text.contains("移动模式：奔跑") and hud_text.contains("动作：奔跑") and hud_text.contains("大"), "HUD 显示奔跑/奔跑/大噪音")
	Input.action_release("move_up")
	await _wait_physics(8)
	_check(player.get_animation_state_name() == "待机" and player.get_noise_radius() <= 0.001, "奔跑停步回到待机")
	player.toggle_sprint()
	await _wait_process(2)
	_check(player.get_move_mode_name() == "站立", "再次切换回到站立")
	_check(not hud.get_crouch_button().button_pressed and not hud.get_sprint_button().button_pressed, "HUD 两个模式按钮均未高亮")

	print("== 触屏按钮接线 ==")
	hud.get_sprint_button().pressed.emit()
	await _wait_process(2)
	_check(player.get_move_mode_name() == "奔跑" and hud.get_sprint_button().button_pressed, "触屏奔跑按钮切换到奔跑并高亮")
	hud.get_sprint_button().pressed.emit()
	await _wait_process(2)
	_check(player.get_move_mode_name() == "站立", "再次点击触屏奔跑按钮回到站立")
	hud.get_crouch_button().pressed.emit()
	await _wait_process(2)
	_check(player.get_move_mode_name() == "蹲下" and hud.get_crouch_button().button_pressed, "触屏蹲下按钮切换到蹲下并高亮")
	hud.get_crouch_button().pressed.emit()
	await _wait_process(2)
	_check(player.get_move_mode_name() == "站立", "再次点击触屏蹲下按钮回到站立")

	print("== 调试面板 ==")
	_check(not hud.is_debug_visible(), "默认调试面板关闭")
	hud.toggle_debug()
	await _wait_process(2)
	var debug_panel: Control = hud.get_node("Root/DebugPanel")
	var debug_label: Label = debug_panel.get_child(0) as Label
	_check(hud.is_debug_visible() and debug_panel.visible, "打开调试面板并可见")
	_check(debug_label.text.contains("调试面板") and debug_label.text.contains("状态：站立") and debug_label.text.contains("位置：") and debug_label.text.contains("碰撞胶囊"), "调试面板显示玩家状态/位置/碰撞胶囊")
	_check(player.get_node("DebugShape").visible, "调试模式显示玩家碰撞胶囊")
	hud.toggle_debug()
	await _wait_process(2)
	_check(not hud.is_debug_visible() and not debug_panel.visible and not player.get_node("DebugShape").visible, "关闭调试后隐藏面板与碰撞胶囊")

	print("== 触屏界面与虚拟摇杆 ==")
	_check(not hud.is_touch_layer_visible(), "非触屏环境默认隐藏触控界面")
	hud.set_touch_ui_forced(true)
	await _wait_process(3)
	var touch_layer: Control = hud.get_node("Root/TouchLayer")
	var desktop_hint: Control = hud.get_node("Root/DesktopHint")
	_check(hud.is_touch_layer_visible() and touch_layer.visible, "强制显示触控层")
	_check(not desktop_hint.visible, "触控模式隐藏桌面键位提示")
	player.place_at(Vector3(6.5, 0.02, 7.5), 180.0)
	await _wait_physics(6)
	var joystick = hud.get_joystick()
	var center: Vector2 = joystick.global_position + joystick.size * 0.5
	print("  INFO joystick_rect=", joystick.get_global_rect(), " center=", center, " viewport=", root.get_visible_rect())
	var touch := InputEventScreenTouch.new()
	touch.index = 0
	touch.pressed = true
	touch.position = center + Vector2(joystick.get_base_radius(), 0.0)
	root.push_input(touch, true)
	await _wait_process(2)
	_check(player.joystick_input.x > 0.9, "触摸摇杆右侧产生 x≈1 的输入")
	start_pos = player.global_position
	await _wait_physics(30)
	moved = player.global_position - start_pos
	moved_flat = Vector3(moved.x, 0.0, moved.z)
	_check(moved_flat.length() > 0.8, "摇杆输入驱动玩家移动")
	_check(moved_flat.normalized().dot(flat_right) > 0.985, "摇杆向右沿相机右方斜线移动")
	_check(_approx(_horizontal_speed(player), MovementCfg.WALK_SPEED, 0.25), "摇杆推动时按站立速度移动")
	var release := InputEventScreenTouch.new()
	release.index = 0
	release.pressed = false
	release.position = center + Vector2(joystick.get_base_radius(), 0.0)
	root.push_input(release, true)
	await _wait_process(2)
	await _wait_physics(6)
	_check(player.joystick_input.length() < 0.01, "松开触摸后摇杆归零")
	_check(player.get_animation_state_name() == "待机", "摇杆松开后回到待机")
	hud.clear_touch_ui_forced()
	await _wait_process(2)
	_check(not hud.is_touch_layer_visible(), "取消强制后触控层恢复自动隐藏")

	print("== 墙体碰撞 ==")
	player.place_at(Vector3(2.6, 0.02, 3.5), 180.0)
	await _wait_physics(6)
	Input.action_press("move_right")
	await _wait_physics(45)
	var px: float = player.global_position.x
	var pz: float = player.global_position.z
	_check(px <= 3.15 - MovementCfg.CAPSULE_RADIUS + 0.06, "向右撞矮墙不穿墙 (x=%.3f)" % px)
	_check(px >= 2.5, "玩家确实靠近矮墙 (x=%.3f)" % px)
	_check(pz < 3.0, "撞墙后沿墙滑动 (z=%.3f)" % pz)
	Input.action_release("move_right")
	await _wait_physics(8)

	player.place_at(Vector3(10.9, 0.02, 2.0), 180.0)
	await _wait_physics(6)
	Input.action_press("move_right")
	await _wait_physics(60)
	_check(player.global_position.x <= 11.4 - MovementCfg.CAPSULE_RADIUS + 0.06, "撞东侧外墙不越界 (x=%.3f)" % player.global_position.x)
	_check(absf(player.global_position.z) <= 8.1, "沿外墙滑动仍在场地内 (z=%.3f)" % player.global_position.z)
	Input.action_release("move_right")
	await _wait_physics(8)

	player.place_at(Vector3(2.0, 0.02, -7.8), 180.0)
	await _wait_physics(6)
	Input.action_press("move_up")
	await _wait_physics(45)
	_check(player.global_position.z >= -8.4 + MovementCfg.CAPSULE_RADIUS - 0.06, "撞北侧外墙不越界 (z=%.3f)" % player.global_position.z)
	_check(player.global_position.z <= -7.9 and absf(player.global_position.x) < 11.1, "沿北墙滑动且未出界")
	Input.action_release("move_up")
	await _wait_physics(8)
	_check(absf(player.global_position.y) < 0.08, "玩家站在地面上不穿地 (y=%.3f)" % player.global_position.y)

	print("== 相机平滑跟随 ==")
	await _wait_process(55)
	var desired_final: Vector3 = player.global_position + Vector3.UP * CameraCfg.TARGET_HEIGHT_OFFSET
	var follow_error: float = camera_rig.global_position.distance_to(desired_final)
	_check(follow_error < 0.1, "相机平滑跟随到玩家 (误差 %.4f)" % follow_error)

	for action_name in ["move_left", "move_right", "move_up", "move_down", "crouch_toggle", "sprint_toggle"]:
		Input.action_release(action_name)

	print("== 摘要 ==")
	print("  PASS=%d FAIL=%d" % [_passes, _failures.size()])
	if _failures.is_empty():
		print("STAGE2_OK")
		quit(0)
	else:
		print("STAGE2_FAILED: ", _failures)
		quit(1)
