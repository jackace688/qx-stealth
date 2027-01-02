class_name HitReceiver
extends RefCounted
## 通用受击接口（0.4 预留，供武器、地雷与后续道具共用）。
## 约定：目标节点实现 `apply_hit(hit: Dictionary)`，hit 至少包含 `kind`（如 "stun"），
## 其余字段由实现自行读取（duration、source、attacker 等）。没有实现该方法的节点会被安全忽略。


static func deliver(target: Node, hit: Dictionary) -> bool:
	if target == null or not is_instance_valid(target):
		return false
	if not target.has_method("apply_hit"):
		return false
	target.call("apply_hit", hit)
	return true
