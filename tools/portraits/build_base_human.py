"""
Blender workshop script: build the base human mesh with MakeHuman/MPFB2
morph targets (shape keys) and the game_engine rig, then export to GLB.

Run headless:
    blender --background --python tools/portraits/build_base_human.py -- \
        --out godot/assets/portraits/base_human.glb

Assets produced are derived from MakeHuman / MPFB2 bundled data (CC0 1.0).
"""

import argparse
import importlib
import os
import sys

import bmesh
import bpy
from mathutils import Vector


def dynamic_import(absolute_package_str: str, key: str):
    """Import a symbol from the installed MPFB2 Blender extension."""
    for amod in list(sys.modules):
        if amod.endswith(absolute_package_str):
            mod = importlib.import_module(amod)
            if hasattr(mod, key):
                return getattr(mod, key)
    raise RuntimeError(
        f"MPFB2 extension not loaded (could not find {absolute_package_str}.{key}). "
        "Install MPFB2 first via tools/portraits/install_mpfb.sh."
    )


def parse_args():
    argv = sys.argv
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    else:
        argv = []
    p = argparse.ArgumentParser()
    p.add_argument(
        "--out",
        default="godot/assets/portraits/base_human.glb",
        help="Output GLB path",
    )
    p.add_argument(
        "--blend-out",
        default="",
        help="Optional .blend output (kept with helpers for wardrobe fitting)",
    )
    return p.parse_args(argv)


def bake_macro_delta_key(bm, basis_coords, key_name, props_dict, HumanObjectProperties, TargetService):
    """Apply a set of MPFB macro properties, capture vertex delta vs basis, and store as a shape key."""
    # Reset macro props to neutral adult male
    neutral = {
        "gender": 1.0,       # 1.0 = male, 0.0 = female
        "age": 0.5,          # 0.5 = young adult (~25-30)
        "muscle": 0.5,
        "weight": 0.5,
        "height": 0.5,
        "proportions": 0.5,
        "african": 0.333,
        "asian": 0.333,
        "caucasian": 0.334,
    }
    neutral.update(props_dict)
    for k, v in neutral.items():
        HumanObjectProperties.set_value(k, float(v), entity_reference=bm)
    TargetService.reapply_macro_details(bm)

    # Evaluate final vertex positions after macro shape keys
    depsgraph = bpy.context.evaluated_depsgraph_get()
    eval_obj = bm.evaluated_get(depsgraph)
    eval_mesh = eval_obj.to_mesh()
    coords = [v.co.copy() for v in eval_mesh.vertices]
    eval_obj.to_mesh_clear()

    # Compute delta relative to basis
    deltas = [coords[i] - basis_coords[i] for i in range(len(basis_coords))]
    return key_name, deltas


def load_combined_target(bm, troot, rel_paths, key_name, TargetService, scale=1.0):
    """Load one or more MPFB targets (e.g. left+right pair) and merge into a single shape key."""
    basis = bm.data.shape_keys.key_blocks["Basis"]
    n = len(bm.data.vertices)
    acc = [Vector((0.0, 0.0, 0.0)) for _ in range(n)]

    for rel in rel_paths:
        full = os.path.join(troot, rel)
        if not os.path.exists(full):
            print(f"[WARN] Missing target: {full}")
            continue
        before = set(bm.data.shape_keys.key_blocks.keys())
        TargetService.load_target(bm, full, weight=0.0)
        after = set(bm.data.shape_keys.key_blocks.keys())
        new_keys = list(after - before)
        if not new_keys:
            continue
        sk = bm.data.shape_keys.key_blocks[new_keys[0]]
        for i in range(n):
            acc[i] += (sk.data[i].co - basis.data[i].co) * scale
        bm.shape_key_remove(sk)

    sk_out = bm.shape_key_add(name=key_name, from_mix=False)
    sk_out.value = 0.0
    sk_out.slider_min = -1.0
    sk_out.slider_max = 1.5
    for i in range(n):
        sk_out.data[i].co = basis.data[i].co + acc[i]
    return sk_out


def assign_materials(bm):
    """Create clean Skin, Eyes, Lips, and Nails material slots and assign faces."""
    bm.data.materials.clear()

    def make_mat(name, color, roughness=0.55, specular=0.35):
        m = bpy.data.materials.new(name=name)
        m.use_nodes = True
        bsdf = m.node_tree.nodes.get("Principled BSDF")
        if bsdf:
            bsdf.inputs["Base Color"].default_value = (*color, 1.0)
            bsdf.inputs["Roughness"].default_value = roughness
            if "Specular IOR Level" in bsdf.inputs:
                bsdf.inputs["Specular IOR Level"].default_value = specular
        return m

    mat_skin = make_mat("Skin", (0.78, 0.60, 0.48), roughness=0.58, specular=0.32)
    mat_eyes = make_mat("Eyes", (0.94, 0.93, 0.91), roughness=0.08, specular=0.85)
    mat_lips = make_mat("Lips", (0.64, 0.38, 0.34), roughness=0.45, specular=0.40)

    bm.data.materials.append(mat_skin)  # 0
    bm.data.materials.append(mat_eyes)  # 1
    bm.data.materials.append(mat_lips)  # 2

    vg_l_eye = bm.vertex_groups.get("helper-l-eye")
    vg_r_eye = bm.vertex_groups.get("helper-r-eye")
    vg_lips = bm.vertex_groups.get("lips")

    eye_verts = set()
    lip_verts = set()
    for v in bm.data.vertices:
        for g in v.groups:
            if vg_l_eye and g.group == vg_l_eye.index and g.weight > 0.5:
                eye_verts.add(v.index)
            elif vg_r_eye and g.group == vg_r_eye.index and g.weight > 0.5:
                eye_verts.add(v.index)
            elif vg_lips and g.group == vg_lips.index and g.weight > 0.5:
                lip_verts.add(v.index)

    for poly in bm.data.polygons:
        vset = set(poly.vertices)
        if vset & eye_verts:
            poly.material_index = 1
        elif vset.issubset(lip_verts):
            poly.material_index = 2
        else:
            poly.material_index = 0


def strip_unused_helpers(bm):
    """Keep 'body' + eyeball helpers ('helper-l-eye', 'helper-r-eye'), delete other helper geometry."""
    keep_groups = {"body", "helper-l-eye", "helper-r-eye"}
    keep_idx = {
        vg.index for vg in bm.vertex_groups if vg.name in keep_groups
    }
    keep_verts = set()
    for v in bm.data.vertices:
        for g in v.groups:
            if g.group in keep_idx and g.weight > 0.5:
                keep_verts.add(v.index)
                break

    bpy.context.view_layer.objects.active = bm
    bpy.ops.object.mode_set(mode="EDIT")
    me = bm.data
    b = bmesh.from_edit_mesh(me)
    b.verts.ensure_lookup_table()
    to_del = [v for v in b.verts if v.index not in keep_verts]
    bmesh.ops.delete(b, geom=to_del, context="VERTS")
    bmesh.update_edit_mesh(me)
    bpy.ops.object.mode_set(mode="OBJECT")

    # Smooth shading on all polygons
    for poly in bm.data.polygons:
        poly.use_smooth = True


def main():
    args = parse_args()

    HumanService = dynamic_import("mpfb.services.humanservice", "HumanService")
    TargetService = dynamic_import("mpfb.services.targetservice", "TargetService")
    LocationService = dynamic_import("mpfb.services.locationservice", "LocationService")
    HumanObjectProperties = dynamic_import("mpfb.entities.objectproperties", "HumanObjectProperties")

    bpy.ops.wm.read_factory_settings(use_empty=True)

    # 1. Create base human in neutral adult male proportions
    bm = HumanService.create_human()
    bm.name = "GezHumanBody"

    # Set neutral adult male baseline
    for k, v in [
        ("gender", 1.0),
        ("age", 0.5),
        ("muscle", 0.5),
        ("weight", 0.5),
        ("height", 0.5),
        ("proportions", 0.5),
        ("african", 0.333),
        ("asian", 0.333),
        ("caucasian", 0.334),
    ]:
        HumanObjectProperties.set_value(k, v, entity_reference=bm)
    TargetService.reapply_macro_details(bm)

    # Capture neutral adult male evaluated coordinates as our clean Basis
    depsgraph = bpy.context.evaluated_depsgraph_get()
    eval_obj = bm.evaluated_get(depsgraph)
    eval_mesh = eval_obj.to_mesh()
    basis_coords = [v.co.copy() for v in eval_mesh.vertices]
    eval_obj.to_mesh_clear()

    # 2. Bake clean macro delta shape keys (sex, age, build, weight, height, cranial ancestry)
    macro_specs = [
        ("macro_female", {"gender": 0.0}),
        ("macro_child", {"age": 0.14}),          # ~5-year-old child proportions
        ("macro_old", {"age": 0.95}),            # ~75-year-old elder proportions
        ("macro_heavy", {"weight": 1.0}),
        ("macro_thin", {"weight": 0.0}),
        ("macro_muscular", {"muscle": 1.0}),
        ("macro_tall", {"height": 1.0}),
        ("macro_short", {"height": 0.0}),
        ("macro_east_asian", {"asian": 1.0, "caucasian": 0.0, "african": 0.0}),
        ("macro_african", {"african": 1.0, "caucasian": 0.0, "asian": 0.0}),
        ("macro_caucasian", {"caucasian": 1.0, "african": 0.0, "asian": 0.0}),
    ]

    baked_macros = []
    for name, props in macro_specs:
        baked_macros.append(
            bake_macro_delta_key(bm, basis_coords, name, props, HumanObjectProperties, TargetService)
        )

    # Reset back to neutral and remove MPFB's internal $md-* shape keys, baking neutral into Basis
    if bm.data.shape_keys:
        for sk in list(bm.data.shape_keys.key_blocks):
            bm.shape_key_remove(sk)
    for i, co in enumerate(basis_coords):
        bm.data.vertices[i].co = co
    bm.shape_key_add(name="Basis", from_mix=False)

    # Add the clean baked macro shape keys
    for name, deltas in baked_macros:
        sk = bm.shape_key_add(name=name, from_mix=False)
        sk.value = 0.0
        sk.slider_min = 0.0
        sk.slider_max = 1.25
        for i, d in enumerate(deltas):
            sk.data[i].co = basis_coords[i] + d

    # 3. Load facial gene targets (symmetric pairs merged into single clean gene shape keys)
    troot = LocationService.get_mpfb_data("targets")
    gene_targets = [
        # Face & head shape
        ("gene_face_wide", ["head/head-scale-horiz-incr.target.gz"]),
        ("gene_face_narrow", ["head/head-scale-horiz-decr.target.gz"]),
        ("gene_face_long", ["head/head-scale-vert-incr.target.gz"]),
        ("gene_face_round", ["head/head-round.target.gz"]),
        ("gene_face_square", ["head/head-square.target.gz"]),
        ("gene_face_fat", ["head/head-fat-incr.target.gz"]),
        ("gene_face_gaunt", ["head/head-fat-decr.target.gz"]),
        ("gene_face_age", ["head/head-age-incr.target.gz"]),
        # Jaw & chin
        ("gene_jaw_wide", ["chin/chin-bones-incr.target.gz"]),
        ("gene_jaw_narrow", ["chin/chin-bones-decr.target.gz"]),
        ("gene_chin_long", ["chin/chin-height-incr.target.gz"]),
        ("gene_chin_prominent", ["chin/chin-prominent-incr.target.gz"]),
        ("gene_chin_receded", ["chin/chin-prominent-decr.target.gz"]),
        ("gene_chin_cleft", ["chin/chin-cleft-incr.target.gz"]),
        # Cheekbones
        ("gene_cheekbones_high", ["cheek/l-cheek-bones-incr.target.gz", "cheek/r-cheek-bones-incr.target.gz"]),
        ("gene_cheeks_full", ["cheek/l-cheek-volume-incr.target.gz", "cheek/r-cheek-volume-incr.target.gz"]),
        ("gene_cheeks_sunken", ["cheek/l-cheek-volume-decr.target.gz", "cheek/r-cheek-volume-decr.target.gz"]),
        # Nose
        ("gene_nose_long", ["nose/nose-scale-vert-incr.target.gz"]),
        ("gene_nose_short", ["nose/nose-scale-vert-decr.target.gz"]),
        ("gene_nose_wide", ["nose/nose-scale-horiz-incr.target.gz"]),
        ("gene_nose_narrow", ["nose/nose-scale-horiz-decr.target.gz"]),
        ("gene_nose_aquiline", ["nose/nose-hump-incr.target.gz", "nose/nose-curve-convex.target.gz"]),
        ("gene_nose_upturned", ["nose/nose-point-up.target.gz", "nose/nose-curve-concave.target.gz"]),
        ("gene_nose_prominent", ["nose/nose-scale-depth-incr.target.gz"]),
        # Eyes
        ("gene_eye_big", ["eyes/l-eye-scale-incr.target.gz", "eyes/r-eye-scale-incr.target.gz"]),
        ("gene_eye_small", ["eyes/l-eye-scale-decr.target.gz", "eyes/r-eye-scale-decr.target.gz"]),
        ("gene_eye_tilt_up", ["eyes/l-eye-corner2-up.target.gz", "eyes/r-eye-corner2-up.target.gz"]),
        ("gene_eye_tilt_down", ["eyes/l-eye-corner2-down.target.gz", "eyes/r-eye-corner2-down.target.gz"]),
        ("gene_eye_epicanthus", ["eyes/l-eye-epicanthus-in.target.gz", "eyes/r-eye-epicanthus-in.target.gz"]),
        ("gene_eye_bags", ["eyes/l-eye-bag-incr.target.gz", "eyes/r-eye-bag-incr.target.gz"]),
        # Brows & forehead
        ("gene_brow_low", ["eyebrows/eyebrows-trans-down.target.gz", "eyebrows/eyebrows-angle-down.target.gz"]),
        ("gene_brow_high", ["eyebrows/eyebrows-trans-up.target.gz", "eyebrows/eyebrows-angle-up.target.gz"]),
        ("gene_forehead_high", ["forehead/forehead-scale-vert-incr.target.gz"]),
        # Mouth & lips
        ("gene_mouth_wide", ["mouth/mouth-scale-horiz-incr.target.gz"]),
        ("gene_lips_full", ["mouth/mouth-upperlip-volume-incr.target.gz", "mouth/mouth-lowerlip-volume-incr.target.gz"]),
        ("gene_lips_thin", ["mouth/mouth-upperlip-volume-decr.target.gz", "mouth/mouth-lowerlip-volume-decr.target.gz"]),
        # Ears
        ("gene_ears_big", ["ears/l-ear-scale-incr.target.gz", "ears/r-ear-scale-incr.target.gz"]),
        ("gene_ears_out", ["ears/l-ear-wing-incr.target.gz", "ears/r-ear-wing-incr.target.gz"]),
    ]

    for key_name, rels in gene_targets:
        load_combined_target(bm, troot, rels, key_name, TargetService)

    # 4. Add standard game_engine rig (before stripping helpers so MPFB finds joint cubes)
    rig = HumanService.add_builtin_rig(bm, "game_engine")
    rig.name = "GezHumanRig"

    # Optionally save full .blend with helpers for wardrobe fitting
    if args.blend_out:
        os.makedirs(os.path.dirname(os.path.abspath(args.blend_out)), exist_ok=True)
        bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(args.blend_out))
        print(f"Saved workshop blend: {args.blend_out}")

    # 5. Assign materials and strip unused helper geometry
    assign_materials(bm)
    strip_unused_helpers(bm)

    # Ensure eyeball vertices are weighted 100% to the 'head' bone so they always
    # move with head poses and never detach or float.
    head_vg = bm.vertex_groups.get("head")
    if head_vg is None:
        head_vg = bm.vertex_groups.new(name="head")
    eye_v_indices = set()
    for poly in bm.data.polygons:
        if poly.material_index == 1:
            eye_v_indices.update(poly.vertices)
    for vi in eye_v_indices:
        for vg in bm.vertex_groups:
            vg.remove([vi])
        head_vg.add([vi], 1.0, "REPLACE")

    # Also ensure eyeball macro/gene shape keys follow the nearest body eye-socket vertices
    # (MPFB's macro_child/macro_east_asian sometimes leave helper-eye vertices unshifted).
    from mathutils.kdtree import KDTree
    basis = bm.data.shape_keys.key_blocks["Basis"]
    skin_indices = [v.index for v in bm.data.vertices if v.index not in eye_v_indices]
    kd = KDTree(len(skin_indices))
    for i, vi in enumerate(skin_indices):
        kd.insert(basis.data[vi].co, vi)
    kd.balance()
    # Compute eye center offset for left and right eye separately so eyeballs stay spherical
    left_eye = [vi for vi in eye_v_indices if basis.data[vi].co.x > 0.0]
    right_eye = [vi for vi in eye_v_indices if basis.data[vi].co.x <= 0.0]
    for group in (left_eye, right_eye):
        if not group:
            continue
        center = sum((basis.data[vi].co for vi in group), Vector((0, 0, 0))) / len(group)
        nbrs = kd.find_n(center, 12)
        ws = [1.0 / (d + 1e-4) for (_, _, d) in nbrs]
        wsum = sum(ws)
        ws = [w / wsum for w in ws]
        for sk in bm.data.shape_keys.key_blocks:
            if sk.name == "Basis":
                continue
            delta = Vector((0, 0, 0))
            for (_, svi, _), w in zip(nbrs, ws):
                delta += (sk.data[svi].co - basis.data[svi].co) * w
            # Slight scale for child eyeballs
            sc = 0.88 if sk.name == "macro_child" else 1.0
            for vi in group:
                p = basis.data[vi].co
                sk.data[vi].co = center + (p - center) * sc + delta

    # Remove unneeded vertex groups (keep only rig bone groups so GLB skinning is clean)
    bone_names = {b.name for b in rig.data.bones}
    for vg in list(bm.vertex_groups):
        if vg.name not in bone_names:
            bm.vertex_groups.remove(vg)

    # 6. Export to GLB
    os.makedirs(os.path.dirname(os.path.abspath(args.out)), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=os.path.abspath(args.out),
        export_format="GLB",
        export_apply=False,
        export_morph=True,
        export_morph_normal=False,  # cuts GLB size in half; Godot recomputes normals or uses base normals
        export_skins=True,
        export_materials="EXPORT",
        export_draco_mesh_compression_enable=False,
    )
    size_kb = os.path.getsize(args.out) / 1024.0
    print(
        f"Exported {args.out}: {len(bm.data.vertices)} verts, "
        f"{len(bm.data.polygons)} faces, "
        f"{len(bm.data.shape_keys.key_blocks) - 1} shape keys, "
        f"{size_kb:.1f} KB"
    )


if __name__ == "__main__":
    main()
