# -*- coding: utf-8 -*-
"""0.5 场景模型套件（Blender 5.3 无界面脚本，原创 CC0）。
生成 assets/models/environment/ 下的低多边形 GLB：
  crate.glb        木质补给箱（1×1×1，原点在底面中心）
  barrel.glb       金属油桶（直径 1、高 1，原点在底面中心）
  beveled_beam.glb 带倒角的通用梁/门框件（1×1×1，原点在几何中心）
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


def main():
    build_crate()
    build_barrel()
    build_beam()
    print("environment kit done")


if __name__ == "__main__":
    main()
