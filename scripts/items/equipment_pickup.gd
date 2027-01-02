extends ItemBase
## 0.4 武器与弹药拾取物：继承 ItemBase，按 kind 显示不同颜色、形状与文字。

const EquipmentCfg = preload("res://config/equipment_config.gd")


func get_default_kind() -> String:
	return "ammo"


func get_display_name() -> String:
	var names: Dictionary = EquipmentCfg.ITEM_NAMES
	return String(names.get(item_kind, "道具"))


func get_visual_color() -> Color:
	if item_kind == "pistol":
		return EquipmentCfg.PISTOL_COLOR
	return EquipmentCfg.PICKUP_AMMO_COLOR


func _build_visual() -> void:
	super._build_visual()
	if item_kind == "pistol" and _visual != null:
		var body: Node = _visual.get_node_or_null("Body")
		if body != null and body is MeshInstance3D:
			var pistol_mesh := BoxMesh.new()
			pistol_mesh.size = Vector3(0.46, 0.16, 0.18)
			(body as MeshInstance3D).mesh = pistol_mesh
			var barrel := MeshInstance3D.new()
			barrel.name = "Barrel"
			var barrel_mesh := CylinderMesh.new()
			barrel_mesh.top_radius = 0.045
			barrel_mesh.bottom_radius = 0.05
			barrel_mesh.height = 0.34
			barrel_mesh.radial_segments = 8
			barrel.mesh = barrel_mesh
			barrel.material_override = (body as MeshInstance3D).material_override
			barrel.rotation_degrees = Vector3(0.0, 0.0, 90.0)
			barrel.position = Vector3(0.34, 0.0, 0.0)
			_visual.add_child(barrel)
