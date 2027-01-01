extends SceneTree
## 工具脚本：从 KayKit Character Animations（CC0）GLB 生成玩家动画库。
## 运行：godot --headless --path . --script res://tools/build_player_animations.gd
## 源文件来自 https://kaylousberg.itch.io/kaykit-character-animations (Free 1.1)，CC0。
## 输出：res://assets/models/animations/kaykit/player_animations.res

const ROGUE_SCENE := "res://assets/models/characters/kaykit/rogue_hooded.glb"
const OUT_PATH := "res://assets/models/animations/kaykit/player_animations.res"
const SOURCES := {
	"res://tools/asset_sources/kaykit/rig_medium_general.glb": {
		"Idle_A": "idle",
	},
	"res://tools/asset_sources/kaykit/rig_medium_movement_basic.glb": {
		"Walking_A": "walk",
		"Running_A": "run",
	},
	"res://tools/asset_sources/kaykit/rig_medium_movement_advanced.glb": {
		"Crouching": "crouch_idle",
		"Sneaking": "crouch_walk",
	},
}

func _initialize() -> void:
	var ok := _build()
	quit(0 if ok else 1)

func _build() -> bool:
	var rogue: PackedScene = load(ROGUE_SCENE)
	if rogue == null:
		push_error("无法加载角色 GLB：" + ROGUE_SCENE)
		return false
	var inst: Node3D = rogue.instantiate()
	var skels := inst.find_children("*", "Skeleton3D", true, false)
	if skels.is_empty():
		push_error("角色 GLB 中没有 Skeleton3D")
		inst.free()
		return false
	var skeleton: Skeleton3D = skels[0]
	var bones := {}
	for i in skeleton.get_bone_count():
		bones[skeleton.get_bone_name(i)] = true
	# 轨道路径必须相对 AnimationPlayer 的 root_node（角色 GLB 根节点）：
	# 即 “Rig/Skeleton3D:<bone>”，不能反向从骨架向上找模型根。
	var rig_path: String = str(inst.get_path_to(skeleton))
	var prefix := rig_path + ":"
	print("角色骨架路径前缀: ", prefix, "，骨骼数: ", bones.size())
	inst.free()

	var lib := AnimationLibrary.new()
	for src_path in SOURCES:
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		var err := doc.append_from_file(ProjectSettings.globalize_path(src_path), state)
		if err != OK:
			push_error("无法读取动画源：%s (err=%d)" % [src_path, err])
			return false
		var scene: Node = doc.generate_scene(state)
		if scene == null:
			push_error("无法生成动画场景：" + src_path)
			return false
		var aps := scene.find_children("*", "AnimationPlayer", true, false)
		if aps.is_empty():
			push_error("动画源缺少 AnimationPlayer：" + src_path)
			scene.free()
			return false
		var ap: AnimationPlayer = aps[0]
		var src_rig_prefix := "Rig_Medium/Skeleton3D:"
		for src_name in SOURCES[src_path]:
			var dst_name: String = SOURCES[src_path][src_name]
			if not ap.has_animation(src_name):
				push_error("动画缺失：%s -> %s" % [src_path, src_name])
				scene.free()
				return false
			var anim: Animation = ap.get_animation(src_name).duplicate(true)
			var missing_bones: Dictionary = {}
			for t in anim.get_track_count():
				var p: String = str(anim.track_get_path(t))
				if p.begins_with(src_rig_prefix):
					var bone_name := p.substr(src_rig_prefix.length())
					if not bones.has(bone_name):
						missing_bones[bone_name] = true
					anim.track_set_path(t, NodePath(prefix + bone_name))
				else:
					push_warning("跳过未识别轨道路径: %s (%s)" % [p, src_name])
					anim.remove_track(t)
					# remove_track 会让后续索引前移，重新检查同一索引。
					# 这里直接返回失败，避免生成错误数据。
					push_error("存在非 Rig_Medium 轨道，停止生成：" + p)
					scene.free()
					return false
			if not missing_bones.is_empty():
				push_error("角色骨架缺少骨骼 %s（动画 %s）" % [missing_bones.keys(), src_name])
				scene.free()
				return false
			anim.loop_mode = Animation.LOOP_LINEAR
			anim.length = anim.length
			lib.add_animation(dst_name, anim)
			print("  %-10s <- %-28s (%s) 轨道=%d 时长=%.3fs" % [dst_name, src_name, src_path.get_file(), anim.get_track_count(), anim.length])
		scene.free()

	var err2 := ResourceSaver.save(lib, OUT_PATH)
	if err2 != OK:
		push_error("保存动画库失败：%s (err=%d)" % [OUT_PATH, err2])
		return false
	print("已保存动画库: ", OUT_PATH, "，动画: ", lib.get_animation_list())
	return true
