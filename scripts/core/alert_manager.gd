extends Node
## 全局警戒管理器（架构预留 + 阶段 3 最小实现）：
## 敌人登记自己并上报警觉值，HUD/调试/后续通缉星级统一从这里读取全局警戒。
## 阶段 3 只汇总“最高警觉值 / 发现数量 / 敌人数量”，不驱动任何追击或失败逻辑。

var _enemies: Array = []


func register_enemy(enemy: Node) -> void:
	if enemy == null:
		return
	if not _enemies.has(enemy):
		_enemies.append(enemy)


func unregister_enemy(enemy: Node) -> void:
	_enemies.erase(enemy)


func clear() -> void:
	_enemies.clear()


func get_enemy_count() -> int:
	return _get_valid_enemies().size()


## 当前所有敌人中的最高警觉值（0..1）。
func get_global_alert() -> float:
	var highest := 0.0
	for enemy in _get_valid_enemies():
		if enemy.has_method("get_alert_ratio"):
			highest = maxf(highest, float(enemy.call("get_alert_ratio")))
	return highest


## 已进入“发现(!)”状态的敌人数量。
func get_discovered_count() -> int:
	var count := 0
	for enemy in _get_valid_enemies():
		if enemy.has_method("is_discovered") and bool(enemy.call("is_discovered")):
			count += 1
	return count


func _get_valid_enemies() -> Array:
	var alive: Array = []
	for enemy in _enemies:
		if is_instance_valid(enemy) and not enemy.is_queued_for_deletion():
			alive.append(enemy)
	if alive.size() != _enemies.size():
		_enemies = alive
	return alive
