# -*- coding: utf-8 -*-
"""0.5 随机危险区模型（Blender 5.3 无界面脚本，项目原创 CC0）。
生成 assets/models/hazards/：
  fire_zone.glb  火焰区：低模火舌簇 + 火星 + 焦木
  gas_zone.glb   毒气区：低模烟团簇 + 气泡
用法：
  blender -b --python tools/blender/build_hazard_zones.py
Blender 为 Z 轴向上，导出 glTF 时自动转换为 Godot 的 Y 轴向上。
"""

import math
import os
import random
import sys

import bpy

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT_DIR = os.path.join(ROOT, "assets", "models", "hazards")


def _reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def _material(name, color, emission=0.0):
    mat = bpy.data.materials.get(name)
    if mat is None:
        mat = bpy.data.materials.new(name)
        mat.use_nodes = True
        bsdf = mat.node_tree.nodes.get("Principled BSDF")
        if bsdf is not None:
            bsdf.inputs["Base Color"].default_value = color
            bsdf.inputs["Roughness"].default_value = 0.85
            if emission > 0.0:
                if "Emission Color" in bsdf.inputs:
                    bsdf.inputs["Emission Color"].default_value = color
                if "Emission Strength" in bsdf.inputs:
                    bsdf.inputs["Emission Strength"].default_value = emission
        mat.diffuse_color = color
    return mat


def _add_cone(name, radius1, radius2, depth, location, vertices=6, rotation=(0.0, 0.0, 0.0)):
    bpy.ops.mesh.primitive_cone_add(
        vertices=vertices,
        radius1=radius1,
        radius2=radius2,
        depth=depth,
        location=location,
    )
    obj = bpy.context.active_object
    obj.name = name
    obj.rotation_euler = rotation
    return obj


def _add_cylinder(name, radius, depth, location, vertices=8, rotation=(0.0, 0.0, 0.0)):
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=vertices, radius=radius, depth=depth, location=location
    )
    obj = bpy.context.active_object
    obj.name = name
    obj.rotation_euler = rotation
    return obj


def _add_ico(name, radius, location, subdivisions=1, scale=(1.0, 1.0, 1.0), rotation=(0.0, 0.0, 0.0)):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=subdivisions, radius=radius, location=location)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    obj.rotation_euler = rotation
    return obj


def _join(objects, name, material):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.join()
    joined = bpy.context.active_object
    joined.name = name
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if joined.data.materials:
        joined.data.materials[0] = material
    else:
        joined.data.materials.append(material)
    bpy.context.view_layer.objects.active = joined
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    return joined


def _export_multi(objects, filename):
    os.makedirs(OUT_DIR, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    path = os.path.join(OUT_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_cameras=False,
        export_lights=False,
        export_normals=True,
        export_texcoords=False,
    )
    print(f"exported {path} ({os.path.getsize(path)} bytes)")


def _make_flame(name, x, y, height, radius, material, lean_x=0.0, lean_y=0.0):
    parts = []
    parts.append(
        _add_cone(
            name + "_base",
            radius,
            radius * 0.56,
            height * 0.52,
            (x, y, height * 0.26),
            vertices=6,
        )
    )
    parts.append(
        _add_cone(
            name + "_mid",
            radius * 0.72,
            radius * 0.24,
            height * 0.56,
            (x + lean_x * 0.35, y + lean_y * 0.35, height * 0.55),
            vertices=6,
            rotation=(lean_y * 0.6, lean_x * 0.6, 0.4),
        )
    )
    parts.append(
        _add_cone(
            name + "_tip",
            radius * 0.36,
            radius * 0.06,
            height * 0.46,
            (x + lean_x * 0.75, y + lean_y * 0.75, height * 0.82),
            vertices=6,
            rotation=(lean_y * 1.1, lean_x * 1.1, 0.9),
        )
    )
    return _join(parts, name, material)


def build_fire_zone():
    _reset_scene()
    hot = _material("FireHot", (1.0, 0.72, 0.25, 1.0), emission=4.0)
    orange = _material("FireOrange", (1.0, 0.38, 0.08, 1.0), emission=3.0)
    red = _material("FireRed", (0.86, 0.16, 0.04, 1.0), emission=2.0)
    ember = _material("FireEmber", (1.0, 0.62, 0.18, 1.0), emission=5.0)
    charred = _material("FireCharred", (0.09, 0.075, 0.065, 1.0), emission=0.0)

    rng = random.Random(7)
    exported = []

    # 中央最高火舌
    exported.append(_make_flame("FlameHot_0", 0.0, 0.0, 1.95, 0.34, hot, 0.05, -0.03))
    # 中层火舌（橙色）
    middle = [
        ("FlameOrange_0", 0.82, 0.18, 1.22, 0.25, 0.10, 0.04),
        ("FlameOrange_1", -0.55, 0.68, 1.10, 0.23, -0.06, 0.10),
        ("FlameOrange_2", -0.20, -0.82, 1.32, 0.26, 0.04, -0.09),
        ("FlameOrange_3", 0.42, -0.62, 1.05, 0.22, 0.07, -0.05),
        ("FlameOrange_4", -0.86, -0.20, 0.98, 0.21, -0.10, 0.02),
    ]
    for name, x, y, h, r, lx, ly in middle:
        exported.append(_make_flame(name, x, y, h, r, orange, lx, ly))
    # 外圈火舌（红色）
    outer = [
        ("FlameRed_0", 1.22, -0.42, 0.80, 0.18),
        ("FlameRed_1", 0.95, 0.96, 0.74, 0.17),
        ("FlameRed_2", -0.42, 1.26, 0.86, 0.19),
        ("FlameRed_3", -1.28, 0.42, 0.70, 0.16),
        ("FlameRed_4", -1.05, -0.95, 0.76, 0.17),
        ("FlameRed_5", 0.02, 1.50, 0.62, 0.14),
    ]
    for name, x, y, h, r in outer:
        exported.append(_make_flame(name, x, y, h, r, red, rng.uniform(-0.08, 0.08), rng.uniform(-0.08, 0.08)))

    # 火星：漂浮的小八面体，由 Godot 脚本做上下浮动与闪烁
    for i in range(18):
        ang = rng.uniform(0.0, math.tau)
        dist = rng.uniform(0.35, 1.45)
        z = rng.uniform(0.75, 2.15)
        radius = rng.uniform(0.035, 0.07)
        exported.append(_add_ico("Ember_%02d" % i, radius, (math.cos(ang) * dist, math.sin(ang) * dist, z), 1, (0.8, 0.8, 1.5), (rng.uniform(0, 3), rng.uniform(0, 3), rng.uniform(0, 3))))
    # 焦黑木柴与炭块
    parts = []
    parts.append(_add_cylinder("CharLogA", 0.075, 1.15, (0.05, -0.05, 0.075), 6, (math.pi * 0.5, 0.18, 0.55)))
    parts.append(_add_cylinder("CharLogB", 0.075, 1.05, (-0.12, 0.12, 0.085), 6, (math.pi * 0.5, -0.22, -0.7)))
    for idx in range(8):
        ang = idx * math.tau / 8.0 + 0.3
        dist = rng.uniform(1.25, 1.55)
        parts.append(_add_ico("CharCoal_%d" % idx, rng.uniform(0.10, 0.16), (math.cos(ang) * dist, math.sin(ang) * dist, 0.08), 1, (1.0, 0.8, 0.55)))
    exported.append(_join(parts, "Charred", charred))
    _export_multi(exported, "fire_zone.glb")


def build_gas_zone():
    _reset_scene()
    light = _material("GasLight", (0.56, 0.93, 0.42, 1.0), emission=0.6)
    mid = _material("GasMid", (0.24, 0.68, 0.22, 1.0), emission=0.35)
    dark = _material("GasDark", (0.08, 0.36, 0.12, 1.0), emission=0.15)
    bubble = _material("GasBubble", (0.72, 1.0, 0.48, 1.0), emission=2.5)

    rng = random.Random(11)
    exported = []
    # 烟团：底部深色、中部主烟团、顶部亮色，全部是低模二十面体
    puffs = [
        ("SmokeDark_0", 0.0, 0.0, 0.30, 1.02, (1.25, 1.15, 0.62), 1, mid),
        ("SmokeDark_1", 0.85, 0.15, 0.28, 0.72, (1.0, 1.1, 0.62), 1, dark),
        ("SmokeDark_2", -0.78, 0.20, 0.28, 0.78, (1.15, 0.95, 0.60), 1, dark),
        ("SmokeDark_3", 0.12, -0.85, 0.26, 0.70, (1.0, 1.05, 0.58), 1, dark),
        ("SmokeMid_0", 0.48, 0.38, 0.62, 0.72, (1.05, 1.0, 0.80), 2, mid),
        ("SmokeMid_1", -0.46, 0.42, 0.58, 0.68, (1.0, 1.05, 0.78), 2, mid),
        ("SmokeMid_2", -0.18, -0.46, 0.60, 0.70, (1.08, 0.98, 0.78), 2, mid),
        ("SmokeMid_3", 0.72, -0.42, 0.52, 0.58, (1.0, 1.05, 0.72), 1, mid),
        ("SmokeMid_4", -0.86, -0.32, 0.46, 0.56, (1.05, 0.95, 0.70), 1, mid),
        ("SmokeLight_0", 0.02, 0.04, 1.02, 0.62, (1.0, 1.05, 0.80), 2, light),
        ("SmokeLight_1", 0.38, 0.28, 1.28, 0.48, (1.0, 0.95, 0.78), 1, light),
        ("SmokeLight_2", -0.42, -0.12, 1.20, 0.50, (1.05, 1.0, 0.76), 1, light),
        ("SmokeMid_5", 0.95, 0.66, 0.38, 0.55, (1.0, 1.0, 0.66), 1, mid),
        ("SmokeDark_4", -0.55, 0.98, 0.34, 0.58, (1.05, 0.95, 0.64), 1, dark),
        ("SmokeDark_5", 0.05, 1.26, 0.30, 0.50, (1.0, 1.05, 0.62), 1, dark),
        ("SmokeMid_6", -1.18, 0.62, 0.33, 0.50, (0.95, 1.0, 0.64), 1, mid),
    ]
    for name, x, y, z, radius, scale, subdiv, mat in puffs:
        rot = (rng.uniform(-0.5, 0.5), rng.uniform(-0.5, 0.5), rng.uniform(0.0, math.tau))
        exported.append(_add_ico(name, radius, (x, y, z), subdiv, scale, rot))
        exported[-1].data.materials.append(mat)
    # 气泡
    bubbles = [
        (0.25, 0.20, 1.76, 0.065),
        (-0.32, -0.10, 2.02, 0.055),
        (0.62, -0.28, 1.52, 0.050),
        (-0.60, 0.42, 1.60, 0.048),
        (0.05, 0.62, 1.86, 0.060),
        (1.06, 0.32, 1.02, 0.043),
        (-0.88, -0.62, 0.98, 0.046),
        (0.32, -0.92, 1.28, 0.044),
    ]
    for i, (x, y, z, radius) in enumerate(bubbles):
        exported.append(_add_ico("Bubble_%02d" % i, radius, (x, y, z), 1, (1.0, 1.0, 1.0), (0.0, 0.0, 0.0)))
        exported[-1].data.materials.append(bubble)
    _export_multi(exported, "gas_zone.glb")


def main():
    build_fire_zone()
    build_gas_zone()
    print("hazard zone models done")


if __name__ == "__main__":
    main()
