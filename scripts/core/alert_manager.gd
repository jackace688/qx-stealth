extends Node
## 全局警戒与通缉管理器（autoload: AlertManager）：
## 1) 汇总敌人的最高警觉值 / 敌对敌人数；
## 2) 通缉星级：1–5 星、脱离全部视线后的降星/消星倒计时、再被看到恢复原星级、
##    2 星共享最后目击位置并增强搜索、3 星全图敌人合围搜索、躲藏柜/换装加速消星、
##    5 星临时封锁撤离点并在 10 秒未被发现后降为 4 星。
## 所有数值来自 config/wanted_config.gd。

signal wanted_level_changed(level: int)
signal wanted_countdown_changed(active: bool)
signal shared_search_broadcast(position: Vector3, level: int)

const WantedCfg = preload("res://config/wanted_config.gd")

var _enemies: Array = []
var _wanted_level := 0
var _countdown_active := false
var _countdown_remaining := 0.0
var _pursuit_timer := 0.0
var _shared_last_seen := Vector3.ZERO
var _has_shared_last_seen := false
var _outfit_active := false
var _enemy_was_chasing: Dictionary = {}
var _escalation_armed := true
var _deescalated_from_five := false


func register_enemy(enemy: Node) -> void:
	if enemy == null:
		return
	if not _enemies.has(enemy):
		_enemies.append(enemy)


func unregister_enemy(enemy: Node) -> void:
	_enemies.erase(enemy)
	if enemy != null:
		_enemy_was_chasing.erase(enemy.get_instance_id())


func clear() -> void:
	_enemies.clear()
	_enemy_was_chasing.clear()
	_wanted_level = 0
	_countdown_active = false
	_countdown_remaining = 0.0
	_pursuit_timer = 0.0
	_shared_last_seen = Vector3.ZERO
	_has_shared_last_seen = false
	_outfit_active = false
	_escalation_armed = true
	_deescalated_from_five = false


func get_enemy_count() -> int:
	return _get_valid_enemies().size()


## 当前所有敌人中的最高警觉值（0..1）。
func get_global_alert() -> float:
	var highest := 0.0
	for enemy in _get_valid_enemies():
		if enemy.has_method("get_alert_ratio"):
			highest = maxf(highest, float(enemy.call("get_alert_ratio")))
	return highest


## 已进入发现/追击/搜索（敌对）状态的敌人数量。
func get_discovered_count() -> int:
	var count := 0
	for enemy in _get_valid_enemies():
		if enemy.has_method("is_hostile") and bool(enemy.call("is_hostile")):
			count += 1
		elif enemy.has_method("is_discovered") and bool(enemy.call("is_discovered")):
			count += 1
	return count


func _get_valid_enemies() -> Array:
	for enemy in _enemies:
		if not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
			var alive: Array = []
			for candidate in _enemies:
				if is_instance_valid(candidate) and not candidate.is_queued_for_deletion():
					alive.append(candidate)
			_enemies = alive
			break
	return _enemies


# ---------------- 0.3 通缉星级 ----------------

## 每物理帧由关卡根节点调用（失败/胜利后不会再调用，失败不进入消星流程）。
func update_wanted(delta: float, player_node: Node) -> void:
	var valid := _get_valid_enemies()
	var any_seeing := false
	var any_chasing := false
	var newly_chasing := false
	for enemy in valid:
		var id: int = enemy.get_instance_id()
		var seeing := bool(enemy.call("can_see_player")) if enemy.has_method("can_see_player") else false
		var chasing := bool(enemy.call("is_chasing")) if enemy.has_method("is_chasing") else false
		if seeing:
			any_seeing = true
		if chasing:
			any_chasing = true
		var was_chasing := bool(_enemy_was_chasing.get(id, false))
		if chasing and not was_chasing:
			newly_chasing = true
		_enemy_was_chasing[id] = chasing

	var shared_moved := false
	if any_seeing and player_node != null and is_instance_valid(player_node):
		var latest := Vector3(player_node.global_position.x, 0.0, player_node.global_position.z)
		if not _has_shared_last_seen or latest.distance_to(_shared_last_seen) >= WantedCfg.SHARED_POSITION_MIN_MOVE:
			_shared_last_seen = latest
			_has_shared_last_seen = true
			shared_moved = true

	var was_countdown := _countdown_active
	if _wanted_level <= 0:
		_pursuit_timer = 0.0
		if any_chasing:
			_set_wanted_level(1)
		return

	if any_seeing:
		if was_countdown:
			# 倒计时期间再次被看到：恢复原星级、取消倒计时并重置计时。
			_countdown_active = false
			_countdown_remaining = get_countdown_seconds_for(_wanted_level)
			_pursuit_timer = 0.0
			_escalation_armed = false
			wanted_countdown_changed.emit(false)
			if _deescalated_from_five and _wanted_level == WantedCfg.FIVE_STAR_DEESCALATE_TO:
				# 5 星刚降为 4 星又被看到：立即恢复 5 星并重新封锁撤离点。
				_set_wanted_level(WantedCfg.MAX_STARS)
				_deescalated_from_five = false
		elif newly_chasing and _escalation_armed:
			_escalate_wanted()
		if any_chasing:
			_pursuit_timer += delta
			if _pursuit_timer >= WantedCfg.PURSUIT_ESCALATE_SECONDS:
				_pursuit_timer = 0.0
				_escalate_wanted()
		else:
			_pursuit_timer = 0.0
		if _wanted_level >= 2 and (shared_moved or newly_chasing):
			_broadcast_shared_search()
		return

	# 没有任何敌人能看到玩家：开始/继续消星倒计时。
	_pursuit_timer = 0.0
	if not _countdown_active:
		_countdown_active = true
		_countdown_remaining = get_countdown_seconds_for(_wanted_level)
		_escalation_armed = true
		wanted_countdown_changed.emit(true)
	var speed := 1.0
	if player_node != null and is_instance_valid(player_node) and player_node.has_method("is_hidden"):
		if bool(player_node.call("is_hidden")):
			speed *= WantedCfg.HIDE_COUNTDOWN_MULTIPLIER
	if _outfit_active:
		speed *= WantedCfg.OUTFIT_COUNTDOWN_MULTIPLIER
	_countdown_remaining -= delta * speed
	if _countdown_remaining <= 0.0:
		if _wanted_level >= WantedCfg.MAX_STARS:
			# 5 星只要连续 10 秒未被发现就降为 4 星并解除封锁；随后按 4 星继续倒计时。
			_set_wanted_level(WantedCfg.FIVE_STAR_DEESCALATE_TO)
			_deescalated_from_five = true
			_countdown_active = true
			_countdown_remaining = get_countdown_seconds_for(_wanted_level)
		else:
			_clear_wanted()


func _escalate_wanted() -> void:
	if _wanted_level >= WantedCfg.MAX_STARS:
		return
	_set_wanted_level(_wanted_level + 1)


## 0.4：外部事件（地雷、消音手枪等）直接加星，并把最后目击位置设为事件位置。
## 加星后若没有敌人看到玩家，普通消退倒计时仍按 0.3 规则进行。
func add_wanted_stars(amount: int, event_position: Vector3) -> void:
	if amount <= 0:
		return
	_shared_last_seen = Vector3(event_position.x, 0.0, event_position.z)
	_has_shared_last_seen = true
	_pursuit_timer = 0.0
	_escalation_armed = true
	var was_countdown := _countdown_active
	_countdown_active = false
	if was_countdown:
		wanted_countdown_changed.emit(false)
	var target_level: int = mini(_wanted_level + amount, WantedCfg.MAX_STARS)
	if target_level == _wanted_level:
		_countdown_remaining = get_countdown_seconds_for(_wanted_level)
		if _wanted_level >= 2:
			_broadcast_shared_search()
	else:
		_set_wanted_level(target_level)


func _set_wanted_level(level: int) -> void:
	var clamped: int = clampi(level, 0, WantedCfg.MAX_STARS)
	if clamped == _wanted_level:
		return
	_wanted_level = clamped
	_countdown_remaining = get_countdown_seconds_for(_wanted_level)
	_pursuit_timer = 0.0
	_deescalated_from_five = false
	wanted_level_changed.emit(_wanted_level)
	if _wanted_level >= 2 and _has_shared_last_seen:
		_broadcast_shared_search()


func _clear_wanted() -> void:
	var had_level := _wanted_level > 0
	_wanted_level = 0
	_countdown_active = false
	_countdown_remaining = 0.0
	_pursuit_timer = 0.0
	_has_shared_last_seen = false
	_shared_last_seen = Vector3.ZERO
	_enemy_was_chasing.clear()
	_escalation_armed = true
	_deescalated_from_five = false
	if had_level:
		wanted_level_changed.emit(0)
	wanted_countdown_changed.emit(false)


## 2 星：正在搜索的敌人同步最后目击位置；3 星：其余敌人也被派往该区域搜索。
func _broadcast_shared_search() -> void:
	if not _has_shared_last_seen or _wanted_level < 2:
		return
	var force_start := _wanted_level >= 3
	for enemy in _get_valid_enemies():
		if enemy.has_method("order_search"):
			enemy.call("order_search", _shared_last_seen, force_start)
	shared_search_broadcast.emit(_shared_last_seen, _wanted_level)


func get_countdown_seconds_for(level: int) -> float:
	if level <= 0:
		return 0.0
	var index: int = clampi(level - 1, 0, WantedCfg.COUNTDOWN_SECONDS.size() - 1)
	return float(WantedCfg.COUNTDOWN_SECONDS[index])


func get_wanted_level() -> int:
	return _wanted_level


func get_max_wanted_level() -> int:
	return WantedCfg.MAX_STARS


func is_wanted_countdown_active() -> bool:
	return _countdown_active


func get_wanted_countdown_remaining() -> float:
	return _countdown_remaining


func get_wanted_countdown_seconds() -> float:
	return get_countdown_seconds_for(_wanted_level)


func has_shared_last_seen() -> bool:
	return _has_shared_last_seen


func get_shared_last_seen() -> Vector3:
	return _shared_last_seen


func get_search_duration_multiplier() -> float:
	return _get_level_multiplier(WantedCfg.SEARCH_DURATION_MULTIPLIERS)


func get_search_scan_half_angle_multiplier() -> float:
	return _get_level_multiplier(WantedCfg.SEARCH_SCAN_HALF_ANGLE_MULTIPLIERS)


func get_search_scan_speed_multiplier() -> float:
	return _get_level_multiplier(WantedCfg.SEARCH_SCAN_SPEED_MULTIPLIERS)


## 4/5 星增援与 5 星强化读取接口。
func get_enemy_vision_multiplier() -> float:
	if _wanted_level >= WantedCfg.MAX_STARS:
		return WantedCfg.FIVE_STAR_ENEMY_VISION_MULTIPLIER
	return 1.0


func get_enemy_speed_multiplier() -> float:
	if _wanted_level >= WantedCfg.MAX_STARS:
		return WantedCfg.FIVE_STAR_ENEMY_SPEED_MULTIPLIER
	return 1.0


func is_extraction_locked() -> bool:
	return _wanted_level >= WantedCfg.EXTRACTION_LOCK_STAR


func is_five_star_deescalated() -> bool:
	return _deescalated_from_five


func _get_level_multiplier(values: Array) -> float:
	if _wanted_level <= 0 or values.is_empty():
		return 1.0
	return float(values[clampi(_wanted_level - 1, 0, values.size() - 1)])


## 换装系统预留接口：后续 0.3/0.4 接入换装后调用；当前无玩法入口。
func set_outfit_active(active: bool) -> void:
	_outfit_active = active


func is_outfit_active() -> bool:
	return _outfit_active
