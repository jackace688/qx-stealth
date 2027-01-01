extends Node
## 统一声音事件总线（架构预留，阶段 3 先接入脚步噪音）。
## 后续 0.2 石子、0.5 音效与音量设置都在此扩展，避免各玩法节点互相直接引用。

signal noise_emitted(position: Vector3, radius: float, source: Node)


## 发出一次脚步声/噪音事件：position 为声源位置，radius 为可听半径（米），source 为发出者。
func emit_noise(position: Vector3, radius: float, source: Node = null) -> void:
	if radius <= 0.0:
		return
	noise_emitted.emit(position, radius, source)
