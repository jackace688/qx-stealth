extends SceneTree
## 临时验证脚本：确认玩家动画库轨道路径正确且能驱动 Rogue 骨架。
func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	await process_frame
	var ps: PackedScene = load("res://assets/models/characters/kaykit/rogue_hooded.glb")
	var inst: Node3D = ps.instantiate()
	root.add_child(inst)
	await process_frame
	var ap: AnimationPlayer = inst.find_children("*", "AnimationPlayer", true, false)[0]
	var skel: Skeleton3D = inst.find_children("*", "Skeleton3D", true, false)[0]
	var lib: AnimationLibrary = load("res://assets/models/animations/kaykit/player_animations.res")
	var add_err: int = ap.add_animation_library("stealth", lib)
	print("add_animation_library err=", add_err)
	var names: Array[String] = ["idle", "walk", "run", "crouch_idle", "crouch_walk"]
	var bone_idx: int = skel.find_bone("lowerleg.l")
	for n in names:
		var full: String = "stealth/" + n
		var anim: Animation = ap.get_animation(full)
		if anim == null:
			print("FAIL missing ", full); quit(1); return
		var bad: int = 0
		for t in anim.get_track_count():
			var p: String = str(anim.track_get_path(t))
			if not p.begins_with("Rig/Skeleton3D:"):
				print("FAIL track ", full, " -> ", p); bad += 1
		skel.reset_bone_poses()
		var rest: Quaternion = skel.get_bone_pose_rotation(bone_idx)
		ap.play(full)
		ap.advance(0.4)
		var pose: Quaternion = skel.get_bone_pose_rotation(bone_idx)
		var delta: float = rest.angle_to(pose)
		print("%s ok=%s tracks=%d lowerleg_delta_deg=%.2f loop=%d len=%.3f" % [full, bad == 0, anim.get_track_count(), rad_to_deg(delta), anim.loop_mode, anim.length])
		if bad != 0:
			quit(1); return
	inst.queue_free()
	quit(0)
