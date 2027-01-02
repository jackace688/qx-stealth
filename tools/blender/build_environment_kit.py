# -*- coding: utf-8 -*-
"""0.5 场景模型套件（Blender 5.3 无界面脚本，原创 CC0）。
生成 assets/models/environment/ 下的低多边形 GLB：
  crate.glb        木质补给箱（1×1×1，原点在底面中心）
  barrel.glb       金属油桶（直径 1、高 1，原点在底面中心）
  beveled_beam.glb 带倒角的通用梁/门框件（1×1×1，原点在几何中心）
  lamp.glb         石座铸铁路灯（高 2.5，原点在底面中心；含 LampMetal / LampGlass）
  cart.glb         可推动手推车（约 1.15×1.3×1.1，原点在底面中心；含 CartMetal / CartWood）
用法：
  blender -b --python tools/blender/build_environment_kit.py
"""

import math
import os
import sys

import bpy

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT_DIR = os.path.join(ROOT, "assets", "models", "environment")


def _reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def _material(name, color, metallic=0.0, roughness=0.8):
    mat = bpy.data.materials.get(name)
    if mat is None:
        mat = bpy.data.materials.new(name)
        mat.use_nodes = True
        bsdf = mat.node_tree.nodes.get("Principled BSDF")
        if bsdf is not None:
            bsdf.inputs["Base Color"].default_value = color
            bsdf.inputs["Metallic"].default_value = metallic
            bsdf.inputs["Roughness"].default_value = roughness
        mat.diffuse_color = color
    return mat


def _assign_material(obj, mat):
    if obj.data.materials:
        obj.data.materials[0] = mat
    else:
        obj.data.materials.append(mat)


def _apply_bevel(obj, width, segments=1):
    if width <= 0.0:
        return
    mod = obj.modifiers.new("Bevel", "BEVEL")
    mod.width = width
    mod.segments = segments
    mod.limit_method = "ANGLE"
    mod.angle_limit = math.radians(40.0)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier=mod.name)


def _add_box(name, size, location, bevel=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=location)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = (size[0], size[1], size[2])
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    _apply_bevel(obj, bevel)
    return obj


def _add_cylinder(name, radius, depth, location, vertices=12):
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth, location=location)
    obj = bpy.context.active_object
    obj.name = name
    return obj


def _add_cone(name, radius1, radius2, depth, location, vertices=12):
    bpy.ops.mesh.primitive_cone_add(
        vertices=vertices, radius1=radius1, radius2=radius2, depth=depth, location=location
    )
    obj = bpy.context.active_object
    obj.name = name
    return obj


def _add_torus(name, major_radius, minor_radius, location, major_segments=12, minor_segments=4):
    bpy.ops.mesh.primitive_torus_add(
        major_segments=major_segments,
        minor_segments=minor_segments,
        major_radius=major_radius,
        minor_radius=minor_radius,
        location=location,
    )
    obj = bpy.context.active_object
    obj.name = name
    return obj


def _add_sphere(name, radius, location, segments=8, ring_count=4):
    bpy.ops.mesh.primitive_ico_sphere_add(radius=radius, subdivisions=1, location=location)
    obj = bpy.context.active_object
    obj.name = name
    return obj


def _rotate_z(obj, angle):
    obj.rotation_euler[2] = angle


def _join(objects, name, material):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.join()
    joined = bpy.context.active_object
    joined.name = name
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    _assign_material(joined, material)
    # 统一法线，避免低模倒角出现黑面
    bpy.context.view_layer.objects.active = joined
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    return joined


def _export(obj, filename):
    os.makedirs(OUT_DIR, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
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
        export_texcoords=True,
    )
    print(f"exported {path} ({os.path.getsize(path)} bytes)")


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
        export_texcoords=True,
    )
    print(f"exported {path} ({os.path.getsize(path)} bytes)")


def build_crate():
    _reset_scene()
    mat = _material("crate_wood", (0.58, 0.40, 0.24, 1.0), 0.0, 0.82)
    parts = []
    # 箱体主体
    parts.append(_add_box("Core", (0.86, 0.86, 0.84), (0.0, 0.0, 0.50), 0.028))
    # 顶盖
    parts.append(_add_box("Lid", (0.98, 0.98, 0.08), (0.0, 0.0, 0.955), 0.018))
    # 底部垫木
    parts.append(_add_box("SkidA", (1.0, 0.12, 0.08), (0.0, -0.32, 0.04), 0.012))
    parts.append(_add_box("SkidB", (1.0, 0.12, 0.08), (0.0, 0.32, 0.04), 0.012))
    # 四角立柱
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            parts.append(
                _add_box(
                    f"Post_{sx}_{sy}",
                    (0.09, 0.09, 0.86),
                    (sx * 0.445, sy * 0.445, 0.50),
                    0.016,
                )
            )
    # 四面上下横档
    for z in (0.22, 0.78):
        for sy in (-1.0, 1.0):
            parts.append(_add_box(f"RailFB_{z}_{sy}", (0.88, 0.06, 0.09), (0.0, sy * 0.455, z), 0.014))
        for sx in (-1.0, 1.0):
            parts.append(_add_box(f"RailLR_{z}_{sx}", (0.06, 0.88, 0.09), (sx * 0.455, 0.0, z), 0.014))
    joined = _join(parts, "Crate", mat)
    _export(joined, "crate.glb")


def build_barrel():
    _reset_scene()
    mat = _material("barrel_metal", (0.46, 0.49, 0.54, 1.0), 0.25, 0.58)
    parts = []
    parts.append(_add_cylinder("RimBottom", 0.47, 0.06, (0.0, 0.0, 0.03)))
    parts.append(_add_cone("BodyLower", 0.47, 0.50, 0.44, (0.0, 0.0, 0.28)))
    parts.append(_add_cone("BodyUpper", 0.50, 0.47, 0.44, (0.0, 0.0, 0.72)))
    parts.append(_add_cylinder("RimTop", 0.47, 0.06, (0.0, 0.0, 0.97)))
    parts.append(_add_torus("RibLow", 0.505, 0.026, (0.0, 0.0, 0.30)))
    parts.append(_add_torus("RibHigh", 0.505, 0.026, (0.0, 0.0, 0.70)))
    parts.append(_add_cylinder("Lid", 0.39, 0.025, (0.0, 0.0, 0.992)))
    parts.append(_add_cylinder("Bung", 0.075, 0.045, (0.16, 0.10, 1.015)))
    joined = _join(parts, "Barrel", mat)
    _export(joined, "barrel.glb")


def build_beam():
    _reset_scene()
    mat = _material("beveled_beam", (0.19, 0.21, 0.26, 1.0), 0.15, 0.6)
    obj = _add_box("Beam", (1.0, 1.0, 1.0), (0.0, 0.0, 0.0), 0.04)
    _assign_material(obj, mat)
    joined = _join([obj], "BeveledBeam", mat)
    _export(joined, "beveled_beam.glb")


def build_lamp():
    _reset_scene()
    metal = _material("lamp_metal", (0.18, 0.19, 0.22, 1.0), 0.45, 0.52)
    glass = _material("lamp_glass", (1.0, 0.74, 0.38, 1.0), 0.0, 0.32)
    bsdf = glass.node_tree.nodes.get("Principled BSDF")
    if bsdf is not None:
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = (1.0, 0.68, 0.30, 1.0)
        if "Emission Strength" in bsdf.inputs:
            bsdf.inputs["Emission Strength"].default_value = 2.4

    parts = []
    # 八角石质底座 + 铁质收口
    parts.append(_add_cylinder("Plinth", 0.25, 0.10, (0.0, 0.0, 0.05), vertices=8))
    parts.append(_add_cylinder("PlinthStep", 0.20, 0.08, (0.0, 0.0, 0.14), vertices=8))
    parts.append(_add_cone("BaseCollar", 0.16, 0.075, 0.14, (0.0, 0.0, 0.25), vertices=8))
    parts.append(_add_torus("BaseRing", 0.095, 0.026, (0.0, 0.0, 0.34), major_segments=10))

    # 带装饰节的锥形灯杆
    parts.append(_add_cone("PostLower", 0.072, 0.050, 0.42, (0.0, 0.0, 0.55), vertices=8))
    parts.append(_add_sphere("PostKnob", 0.075, (0.0, 0.0, 0.79)))
    parts.append(_add_torus("PostRingLow", 0.060, 0.018, (0.0, 0.0, 0.86), major_segments=10))
    parts.append(_add_cone("PostUpper", 0.050, 0.040, 0.72, (0.0, 0.0, 1.23), vertices=8))
    parts.append(_add_torus("PostRingHigh", 0.055, 0.018, (0.0, 0.0, 1.62), major_segments=10))
    parts.append(_add_cone("Capital", 0.050, 0.135, 0.18, (0.0, 0.0, 1.77), vertices=8))

    # 六角灯笼：底框、竖肋、顶框、灯罩与宝顶
    parts.append(_add_cylinder("LanternBase", 0.215, 0.055, (0.0, 0.0, 1.875), vertices=6))
    glass_obj = _add_cone("LampGlass", 0.150, 0.190, 0.32, (0.0, 0.0, 2.06), vertices=6)
    glass_obj.name = "LampGlass"
    for i in range(6):
        ang = i * math.pi / 3.0
        rib = _add_box("Rib_%d" % i, (0.026, 0.026, 0.33), (0.175 * math.cos(ang), 0.175 * math.sin(ang), 2.06), 0.006)
        _rotate_z(rib, ang)
        parts.append(rib)
    parts.append(_add_cylinder("LanternTop", 0.235, 0.050, (0.0, 0.0, 2.265), vertices=6))
    parts.append(_add_cone("LanternRoof", 0.285, 0.070, 0.15, (0.0, 0.0, 2.365), vertices=6))
    parts.append(_add_cone("LanternRoofTier", 0.105, 0.040, 0.06, (0.0, 0.0, 2.465), vertices=6))
    parts.append(_add_sphere("Finial", 0.050, (0.0, 0.0, 2.525)))
    parts.append(_add_cone("FinialTip", 0.030, 0.0, 0.10, (0.0, 0.0, 2.60), vertices=6))

    metal_obj = _join(parts, "LampMetal", metal)
    _assign_material(glass_obj, glass)
    _export_multi([metal_obj, glass_obj], "lamp.glb")


def build_cart():
    _reset_scene()
    metal = _material("cart_metal", (0.24, 0.26, 0.30, 1.0), 0.45, 0.55)
    wood = _material("cart_wood", (0.58, 0.40, 0.24, 1.0), 0.0, 0.82)
    metal_parts = []
    wood_parts = []

    # 四个轮子（车轴沿 X；Blender 里用 Y 轴旋转 90°）
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            wheel = _add_cylinder(
                "Wheel_%s_%s" % (sx, sy), 0.205, 0.095,
                (sx * 0.50, sy * 0.42, 0.205), vertices=12
            )
            wheel.rotation_euler[1] = math.pi * 0.5
            bpy.context.view_layer.objects.active = wheel
            bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
            metal_parts.append(wheel)
            hub = _add_cylinder(
                "Hub_%s_%s" % (sx, sy), 0.075, 0.11,
                (sx * 0.50, sy * 0.42, 0.205), vertices=8
            )
            hub.rotation_euler[1] = math.pi * 0.5
            bpy.context.view_layer.objects.active = hub
            bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
            metal_parts.append(hub)

    # 车架：两根纵梁 + 前后横梁 + 轮轴
    for sx in (-1.0, 1.0):
        metal_parts.append(_add_box("Rail_%s" % sx, (0.07, 1.22, 0.09), (sx * 0.46, 0.0, 0.45), 0.012))
    for sy in (-1.0, 1.0):
        metal_parts.append(_add_box("AxleBeam_%s" % sy, (1.06, 0.07, 0.08), (0.0, sy * 0.42, 0.34), 0.012))
        metal_parts.append(_add_box("EndBeam_%s" % sy, (0.98, 0.07, 0.09), (0.0, sy * 0.61, 0.45), 0.012))

    # 木板车斗（wood）
    wood_parts.append(_add_box("Deck", (0.98, 1.26, 0.075), (0.0, 0.0, 0.60), 0.015))
    for sx in (-1.0, 1.0):
        wood_parts.append(_add_box("Side_%s" % sx, (0.06, 1.26, 0.24), (sx * 0.455, 0.0, 0.75), 0.012))
    for sy in (-1.0, 1.0):
        wood_parts.append(_add_box("End_%s" % sy, (0.86, 0.06, 0.24), (0.0, sy * 0.60, 0.75), 0.012))

    # 车上的木箱（wood）
    wood_parts.append(_add_box("Cargo", (0.52, 0.56, 0.42), (-0.10, -0.12, 0.87), 0.02))
    wood_parts.append(_add_box("CargoLid", (0.58, 0.62, 0.06), (-0.10, -0.12, 1.11), 0.012))
    wood_parts.append(_add_box("CargoSmall", (0.30, 0.32, 0.26), (0.25, 0.34, 0.79), 0.015))

    # 推手：后方（Blender +Y = Godot -Z，朝向玩家一侧）两根立柱 + 横杆
    for sx in (-1.0, 1.0):
        metal_parts.append(_add_box("HandlePost_%s" % sx, (0.055, 0.055, 0.52), (sx * 0.38, 0.64, 0.74), 0.012))
        metal_parts.append(_add_box("HandleBrace_%s" % sx, (0.045, 0.36, 0.045), (sx * 0.38, 0.48, 0.48), 0.01))
    metal_parts.append(_add_box("HandleBar", (0.86, 0.065, 0.065), (0.0, 0.66, 0.99), 0.016))
    metal_parts.append(_add_box("FrontBumper", (1.02, 0.06, 0.12), (0.0, -0.68, 0.34), 0.014))

    metal_obj = _join(metal_parts, "CartMetal", metal)
    wood_obj = _join(wood_parts, "CartWood", wood)
    _export_multi([metal_obj, wood_obj], "cart.glb")


def main():
    build_crate()
    build_barrel()
    build_beam()
    build_lamp()
    build_cart()
    print("environment kit done")


if __name__ == "__main__":
    main()
