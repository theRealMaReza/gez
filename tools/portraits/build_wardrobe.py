"""
Blender workshop script: build modular hair, beards, historical outfits,
headwear, and regalia fitted to GezHumanBody (with macro shape keys and
game_engine rig weights transferred via k-NN from the base human), then
export to godot/assets/portraits/wardrobe.glb.

Run headless (after build_base_human.py --blend-out /tmp/gez_base_human.blend):
    blender --background /tmp/gez_base_human.blend \
        --python tools/portraits/build_wardrobe.py -- \
        --out godot/assets/portraits/wardrobe.glb

All geometry in this script is procedurally constructed in code (project work,
CC0/MIT) and fitted to MakeHuman/MPFB2 base topology (CC0 1.0).
"""

import argparse
import math
import os
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector
from mathutils.kdtree import KDTree


MACRO_KEYS = [
    "macro_female",
    "macro_child",
    "macro_old",
    "macro_heavy",
    "macro_thin",
    "macro_muscular",
    "macro_tall",
    "macro_short",
    "macro_east_asian",
    "macro_african",
    "macro_caucasian",
]

FACE_BEARD_KEYS = [
    "gene_face_wide",
    "gene_face_narrow",
    "gene_face_long",
    "gene_jaw_wide",
    "gene_jaw_narrow",
    "gene_chin_long",
    "gene_chin_prominent",
    "gene_chin_receded",
    "gene_face_fat",
    "gene_face_gaunt",
]


def parse_args():
    argv = sys.argv
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    else:
        argv = []
    p = argparse.ArgumentParser()
    p.add_argument("--out", default="godot/assets/portraits/wardrobe.glb")
    return p.parse_args(argv)


def make_mat(name, color, roughness=0.65, metallic=0.0):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    m = bpy.data.materials.new(name=name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (*color, 1.0)
        bsdf.inputs["Roughness"].default_value = roughness
        bsdf.inputs["Metallic"].default_value = metallic
    return m


def build_body_kdtree(body_obj, group_filter=None):
    """Build a KDTree over body_obj's Basis vertices (optionally filtered to a vertex group)."""
    basis = body_obj.data.shape_keys.key_blocks["Basis"]
    if group_filter:
        vg = body_obj.vertex_groups.get(group_filter)
        indices = [
            v.index
            for v in body_obj.data.vertices
            if vg and any(g.group == vg.index and g.weight > 0.5 for g in v.groups)
        ]
    else:
        vg_body = body_obj.vertex_groups.get("body")
        indices = [
            v.index
            for v in body_obj.data.vertices
            if vg_body and any(g.group == vg_body.index and g.weight > 0.5 for g in v.groups)
        ]
    kd = KDTree(len(indices))
    for i, vi in enumerate(indices):
        kd.insert(basis.data[vi].co, vi)
    kd.balance()
    return kd


def transfer_rig_and_keys(
    obj,
    body_obj,
    rig_obj,
    kd,
    key_names,
    rigid_bone=None,
    k=4,
    rigid_anchor=None,
):
    """
    Transfer rig skinning and macro/face shape keys from body_obj to obj.
    - If rigid_bone is set (e.g. 'head' for hats/crowns or 'hand_r' for staffs),
      every vertex is weighted 100% to rigid_bone, and if rigid_anchor is given,
      all vertices translate/scale uniformly according to the anchor's macro delta
      (so a crown or hat never distorts, just sits cleanly on a child or elder head!).
    - Otherwise, k-NN inverse-distance interpolation copies bone weights and shape key deltas.
    """
    obj.parent = rig_obj
    mod = obj.modifiers.new(name="Armature", type="ARMATURE")
    mod.object = rig_obj

    bone_names = {b.name for b in rig_obj.data.bones}
    basis = body_obj.data.shape_keys.key_blocks["Basis"]
    sk_blocks = body_obj.data.shape_keys.key_blocks

    # Ensure Basis shape key on obj
    if not obj.data.shape_keys:
        obj.shape_key_add(name="Basis", from_mix=False)
    obj_basis = obj.data.shape_keys.key_blocks["Basis"]

    n_verts = len(obj.data.vertices)

    if rigid_bone is not None:
        vg = obj.vertex_groups.new(name=rigid_bone)
        vg.add(list(range(n_verts)), 1.0, "REPLACE")

        # Anchor point for rigid headwear/props: track translation + head scale from scalp/anchor
        anchor = Vector(rigid_anchor) if rigid_anchor is not None else Vector((0.0, -0.03, 1.68))
        neighbors = kd.find_n(anchor, 8)
        ws = [1.0 / (dist + 1e-4) for (_, _, dist) in neighbors]
        wsum = sum(ws)
        ws = [w / wsum for w in ws]

        for kn in key_names:
            if kn not in sk_blocks:
                continue
            src_sk = sk_blocks[kn]
            delta = Vector((0.0, 0.0, 0.0))
            for (_, vi, _), w in zip(neighbors, ws):
                delta += (src_sk.data[vi].co - basis.data[vi].co) * w
            # Gentle scale for child heads so hats fit 5-year-olds cleanly
            scale = 0.88 if kn == "macro_child" else 1.0
            sk = obj.shape_key_add(name=kn, from_mix=False)
            sk.value = 0.0
            for i in range(n_verts):
                p = obj_basis.data[i].co
                sk.data[i].co = anchor + (p - anchor) * scale + delta
        return

    # Deforming garment/hair/beard: k-NN weights + shape key deltas
    # Precompute vertex bone weights on body_obj
    vg_index_to_name = {vg.index: vg.name for vg in body_obj.vertex_groups if vg.name in bone_names}
    body_bone_weights = {}
    for v in body_obj.data.vertices:
        bw = []
        for g in v.groups:
            bn = vg_index_to_name.get(g.group)
            if bn and g.weight > 0.001:
                bw.append((bn, g.weight))
        body_bone_weights[v.index] = bw

    # Cache k-NN per vertex
    knn_cache = []
    for v in obj.data.vertices:
        hits = kd.find_n(v.co, k)
        ws = [1.0 / (d + 1e-4) for (_, _, d) in hits]
        wsum = sum(ws)
        knn_cache.append([(vi, w / wsum) for (_, vi, _), w in zip(hits, ws)])

    # Assign bone weights
    created_vgs = {}
    for i, nbrs in enumerate(knn_cache):
        acc = {}
        for vi, w in nbrs:
            for bn, bw in body_bone_weights.get(vi, []):
                acc[bn] = acc.get(bn, 0.0) + bw * w
        # Keep top 4 weights normalized
        top4 = sorted(acc.items(), key=lambda x: -x[1])[:4]
        tot = sum(val for _, val in top4) or 1.0
        for bn, val in top4:
            if bn not in created_vgs:
                created_vgs[bn] = obj.vertex_groups.new(name=bn)
            created_vgs[bn].add([i], val / tot, "REPLACE")

    # Transfer shape keys
    for kn in key_names:
        if kn not in sk_blocks:
            continue
        src_sk = sk_blocks[kn]
        sk = obj.shape_key_add(name=kn, from_mix=False)
        sk.value = 0.0
        for i, nbrs in enumerate(knn_cache):
            delta = Vector((0.0, 0.0, 0.0))
            for vi, w in nbrs:
                delta += (src_sk.data[vi].co - basis.data[vi].co) * w
            sk.data[i].co = obj_basis.data[i].co + delta


def set_smooth(obj):
    for p in obj.data.polygons:
        p.use_smooth = True


def new_mesh_obj(name, bm_data, mat=None):
    mesh = bpy.data.meshes.new(name)
    bm_data.to_mesh(mesh)
    bm_data.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    if mat is not None:
        obj.data.materials.append(mat)
    set_smooth(obj)
    return obj


def add_lathe_profile(bm, profile_rz, segments=28, center=(0.0, 0.0, 0.0), cap_top=True, cap_bottom=False, mat_index=0, x_scale=1.0, y_scale=1.0):
    """Build a smooth surface of revolution from [(r, z), ...] rings."""
    cx, cy, cz = center
    rings = []
    for r, z in profile_rz:
        ring = []
        for s in range(segments):
            ang = (2.0 * math.pi * s) / segments
            x = cx + r * math.cos(ang) * x_scale
            y = cy + r * math.sin(ang) * y_scale
            ring.append(bm.verts.new((x, y, cz + z)))
        rings.append(ring)

    for ri in range(len(rings) - 1):
        r0 = rings[ri]
        r1 = rings[ri + 1]
        for s in range(segments):
            sn = (s + 1) % segments
            f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
            f.material_index = mat_index

    if cap_top and len(rings[-1]) >= 3:
        top_c = bm.verts.new((cx, cy, cz + profile_rz[-1][1]))
        rtop = rings[-1]
        for s in range(segments):
            sn = (s + 1) % segments
            f = bm.faces.new((rtop[s], rtop[sn], top_c))
            f.material_index = mat_index
    if cap_bottom and len(rings[0]) >= 3:
        bot_c = bm.verts.new((cx, cy, cz + profile_rz[0][1]))
        rbot = rings[0]
        for s in range(segments):
            sn = (s + 1) % segments
            f = bm.faces.new((rbot[sn], rbot[s], bot_c))
            f.material_index = mat_index


def duplicate_body_shell(body_obj, name, z_min, z_max, inflate=0.015, include_arms=True, include_legs=True, skirt_flare=0.0, sleeve_flare=0.0, mat=None):
    """
    Create a clean draped garment shell by extracting faces from GezHumanBody
    within z_min..z_max and inflating outward along normals + optional skirt/sleeve flare.
    Because it starts from body_obj's vertices, it fits the torso and limbs naturally!
    """
    vg_body = body_obj.vertex_groups.get("body")
    body_verts = {
        v.index
        for v in body_obj.data.vertices
        if vg_body and any(g.group == vg_body.index and g.weight > 0.5 for g in v.groups)
    }

    basis = body_obj.data.shape_keys.key_blocks["Basis"]
    src_mesh = body_obj.data

    # Filter faces
    keep_polys = []
    for poly in src_mesh.polygons:
        if not all(vi in body_verts for vi in poly.vertices):
            continue
        pts = [basis.data[vi].co for vi in poly.vertices]
        cz = sum(p.z for p in pts) / len(pts)
        cx = sum(p.x for p in pts) / len(pts)
        if cz < z_min or cz > z_max:
            continue
        if not include_arms and abs(cx) > 0.21 and cz > 0.95:
            continue
        # Trim sleeves cleanly at the wrists so the hands emerge naturally from cuffs
        if include_arms and abs(cx) > 0.435:
            continue
        if not include_legs and cz < 0.88:
            continue
        keep_polys.append(poly)

    bm = bmesh.new()
    vmap = {}
    for poly in keep_polys:
        fverts = []
        for vi in poly.vertices:
            if vi not in vmap:
                p = basis.data[vi].co.copy()
                n = src_mesh.vertices[vi].normal.copy()
                p += n * inflate
                # Optional wide sleeve flare on forearms
                if sleeve_flare > 0.0 and abs(p.x) > 0.26 and p.z > 0.95:
                    t = min(1.0, (abs(p.x) - 0.26) / 0.24)
                    p.z -= sleeve_flare * t * 0.7
                    p += n * (sleeve_flare * t * 0.6)
                vmap[vi] = bm.verts.new(p)
            fverts.append(vmap[vi])
        try:
            bm.faces.new(fverts)
        except ValueError:
            pass

    # Smooth slightly to remove anatomical creases (making cloth drape like fabric, not tight skin!)
    bmesh.ops.smooth_vert(bm, verts=bm.verts, factor=0.55, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    bmesh.ops.smooth_vert(bm, verts=bm.verts, factor=0.55, use_axis_x=True, use_axis_y=True, use_axis_z=True)

    # Optional full-length robe skirt from waist (z=0.96) down to ankle (z=0.10)
    if skirt_flare > 0.0:
        # Build a clean pleated bell-shaped robe skirt from waist to ankle
        skirt_profile = [
            (0.24 + skirt_flare * 0.95, 0.08),
            (0.23 + skirt_flare * 0.72, 0.28),
            (0.21 + skirt_flare * 0.48, 0.50),
            (0.19 + skirt_flare * 0.22, 0.74),
            (0.175, 0.96),
            (0.165, 1.05),
        ]
        add_lathe_profile(
            bm,
            skirt_profile,
            segments=32,
            center=(0.0, -0.005, 0.0),
            cap_top=False,
            cap_bottom=False,
            mat_index=0,
            x_scale=1.18,
            y_scale=0.88,
        )

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return new_mesh_obj(name, bm, mat=mat)


def add_box(bm, center, size, rot_euler=(0, 0, 0), mat_index=0):
    m = Matrix.Translation(center) @ Euler(rot_euler).to_matrix().to_4x4() @ Matrix.Diagonal((*size, 1.0))
    res = bmesh.ops.create_cube(bm, size=1.0, matrix=m)
    for v in res["verts"]:
        for f in v.link_faces:
            f.material_index = mat_index


def add_cylinder(bm, center, radius1, radius2, depth, segments=20, rot_euler=(0, 0, 0), mat_index=0):
    m = Matrix.Translation(center) @ Euler(rot_euler).to_matrix().to_4x4()
    res = bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segments,
        radius1=radius1,
        radius2=radius2,
        depth=depth,
        matrix=m,
    )
    for v in res["verts"]:
        for f in v.link_faces:
            f.material_index = mat_index


def add_uv_sphere(bm, center, radius, scale=(1, 1, 1), segments=20, rings=12, mat_index=0):
    m = Matrix.Translation(center) @ Matrix.Diagonal((*scale, 1.0))
    res = bmesh.ops.create_uvsphere(bm, u_segments=segments, v_segments=rings, radius=radius, matrix=m)
    for v in res["verts"]:
        for f in v.link_faces:
            f.material_index = mat_index


def build_ottoman_kaftan(body_obj, rig_obj, kd, name, primary_mat, trim_mat, sash_mat, fur_mat):
    """Ottoman Sultan / Prince full-length kaftan with fur-lined collar, sash, and gold frogs."""
    obj = duplicate_body_shell(
        body_obj,
        name,
        z_min=0.92,
        z_max=1.47,
        inflate=0.020,
        include_arms=True,
        include_legs=False,
        skirt_flare=0.14,
        sleeve_flare=0.035,
        mat=primary_mat,
    )
    obj.data.materials.append(trim_mat)  # 1
    obj.data.materials.append(sash_mat)  # 2
    obj.data.materials.append(fur_mat)   # 3

    bm = bmesh.new()
    bm.from_mesh(obj.data)

    # Fur collar around neck and down the front opening
    collar_pts = [
        (0.095, 1.44),
        (0.115, 1.47),
        (0.105, 1.51),
        (0.075, 1.50),
    ]
    add_lathe_profile(bm, collar_pts, segments=24, center=(0.0, -0.02, 0.0), cap_top=False, mat_index=3, x_scale=1.15, y_scale=1.05)

    # Front vertical fur/gold trim bands down the center of the kaftan
    for sx in (-0.032, 0.032):
        add_box(bm, (sx, -0.145, 1.24), (0.028, 0.035, 0.42), mat_index=3)
    # Horizontal gold frogs (clasps) across chest
    for z in (1.38, 1.32, 1.26, 1.20):
        add_box(bm, (0.0, -0.155, z), (0.11, 0.018, 0.014), mat_index=1)

    # Wide Ottoman silk waist sash (kuşak)
    sash_profile = [
        (0.178, 0.94),
        (0.192, 0.99),
        (0.192, 1.05),
        (0.178, 1.09),
    ]
    add_lathe_profile(bm, sash_profile, segments=28, center=(0.0, -0.005, 0.0), cap_top=False, mat_index=2, x_scale=1.16, y_scale=0.92)

    # Gold hem trim at bottom of kaftan
    hem_profile = [
        (0.380, 0.07),
        (0.378, 0.13),
    ]
    add_lathe_profile(bm, hem_profile, segments=32, center=(0.0, -0.005, 0.0), cap_top=False, mat_index=1, x_scale=1.18, y_scale=0.88)

    # Boots wrapping around feet cleanly so no bare toes poke out
    for sx in (-0.195, 0.195):
        add_cylinder(bm, (sx, -0.055, 0.055), 0.062, 0.054, 0.12, mat_index=3)
        add_uv_sphere(bm, (sx, -0.105, 0.032), 0.056, scale=(1.05, 1.85, 0.72), mat_index=3)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(obj.data)
    bm.free()
    set_smooth(obj)
    transfer_rig_and_keys(obj, body_obj, rig_obj, kd, MACRO_KEYS)
    return obj


def build_papal_vestments(body_obj, rig_obj, kd, name, white_mat, crimson_mat, gold_mat):
    """Papal white cassock/alb + crimson velvet pluviale cope with gold orphrey border & morse clasp."""
    obj = duplicate_body_shell(
        body_obj,
        name,
        z_min=0.92,
        z_max=1.48,
        inflate=0.018,
        include_arms=True,
        include_legs=False,
        skirt_flare=0.16,
        sleeve_flare=0.04,
        mat=white_mat,
    )
    obj.data.materials.append(crimson_mat)  # 1
    obj.data.materials.append(gold_mat)     # 2

    bm = bmesh.new()
    bm.from_mesh(obj.data)

    # Crimson papal pluviale (mantle/cope) draped over shoulders & back down to calves
    cope_profile = [
        (0.42, 0.18),
        (0.39, 0.45),
        (0.34, 0.78),
        (0.28, 1.12),
        (0.24, 1.38),
        (0.11, 1.49),
    ]
    # Build open-front mantle (angles from -60 deg to +240 deg so front white alb shows!)
    segs = 24
    rings = []
    for r, z in cope_profile:
        ring = []
        for s in range(segs + 1):
            # -0.25*pi to 1.25*pi covers back and sides, leaving front open (-Y is -pi/2)
            ang = -0.32 * math.pi + (1.64 * math.pi * s) / segs
            x = r * math.cos(ang) * 1.05
            y = r * math.sin(ang) * 0.92 + 0.02
            ring.append(bm.verts.new((x, y, z)))
        rings.append(ring)
    for ri in range(len(rings) - 1):
        for s in range(segs):
            f = bm.faces.new((rings[ri][s], rings[ri][s + 1], rings[ri + 1][s + 1], rings[ri + 1][s]))
            f.material_index = 1

    # Gold orphrey (front border bands of the cope)
    for sx in (-0.11, 0.11):
        add_box(bm, (sx, -0.145, 0.95), (0.045, 0.032, 0.98), mat_index=2)
    # Ornate golden pectoral morse clasp across chest
    add_cylinder(bm, (0.0, -0.165, 1.37), 0.052, 0.048, 0.025, rot_euler=(math.pi / 2, 0, 0), mat_index=2)
    # Gold papal stole hanging down the white alb
    for sx in (-0.05, 0.05):
        add_box(bm, (sx, -0.155, 0.65), (0.032, 0.02, 0.85), mat_index=2)
    # Red velvet papal slippers wrapping feet cleanly
    for sx in (-0.195, 0.195):
        add_cylinder(bm, (sx, -0.055, 0.050), 0.060, 0.052, 0.10, mat_index=1)
        add_uv_sphere(bm, (sx, -0.105, 0.032), 0.056, scale=(1.05, 1.85, 0.72), mat_index=1)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(obj.data)
    bm.free()
    set_smooth(obj)
    transfer_rig_and_keys(obj, body_obj, rig_obj, kd, MACRO_KEYS)
    return obj


def build_ming_guanfu(body_obj, rig_obj, kd, name, crimson_mat, gold_mat, jade_mat, black_mat):
    """Ming official crimson round-collar robe (guanfu) with gold buzi rank badge and jade yudai hoop belt."""
    obj = duplicate_body_shell(
        body_obj,
        name,
        z_min=0.92,
        z_max=1.48,
        inflate=0.022,
        include_arms=True,
        include_legs=False,
        skirt_flare=0.18,
        sleeve_flare=0.085,  # Iconic wide hanging Ming sleeves!
        mat=crimson_mat,
    )
    obj.data.materials.append(gold_mat)   # 1
    obj.data.materials.append(jade_mat)   # 2
    obj.data.materials.append(black_mat)  # 3

    bm = bmesh.new()
    bm.from_mesh(obj.data)

    # White/gold round collar (yuanling)
    collar_pts = [
        (0.082, 1.44),
        (0.095, 1.48),
        (0.085, 1.52),
    ]
    add_lathe_profile(bm, collar_pts, segments=24, center=(0.0, -0.02, 0.0), cap_top=False, mat_index=1, x_scale=1.08, y_scale=1.02)

    # Square embroidered rank badge (buzi) on chest — gold & dark indigo border
    add_box(bm, (0.0, -0.158, 1.29), (0.16, 0.016, 0.16), mat_index=3)
    add_box(bm, (0.0, -0.164, 1.29), (0.135, 0.012, 0.135), mat_index=1)

    # Wide rigid hoop belt (yudai) standing slightly proud of waist with jade plaques
    belt_profile = [
        (0.225, 0.96),
        (0.232, 0.99),
        (0.232, 1.035),
        (0.225, 1.055),
    ]
    add_lathe_profile(bm, belt_profile, segments=28, center=(0.0, -0.005, 0.0), cap_top=False, mat_index=1, x_scale=1.22, y_scale=0.98)
    # Jade plaques around the front of the belt
    for deg in (-60, -30, 0, 30, 60):
        ang = math.radians(deg - 90)
        px = 0.238 * math.cos(ang) * 1.22
        py = 0.238 * math.sin(ang) * 0.98 - 0.005
        add_box(bm, (px, py, 1.01), (0.036, 0.016, 0.032), rot_euler=(0, 0, ang + math.pi / 2), mat_index=2)

    # Black official boots wrapping feet cleanly
    for sx in (-0.195, 0.195):
        add_cylinder(bm, (sx, -0.055, 0.055), 0.062, 0.054, 0.12, mat_index=3)
        add_uv_sphere(bm, (sx, -0.105, 0.032), 0.056, scale=(1.05, 1.85, 0.72), mat_index=3)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(obj.data)
    bm.free()
    set_smooth(obj)
    transfer_rig_and_keys(obj, body_obj, rig_obj, kd, MACRO_KEYS)
    return obj


def build_headwear(body_obj, rig_obj, kd_scalp):
    """Build iconic historical headwear, rigidly attached to 'head' with child-scale adjustment."""
    mat_white = make_mat("ClothWhite", (0.93, 0.91, 0.87), roughness=0.72)
    mat_red = make_mat("VelvetCrimson", (0.58, 0.09, 0.11), roughness=0.78)
    mat_gold = make_mat("RegaliaGold", (0.85, 0.66, 0.22), roughness=0.26, metallic=0.88)
    mat_black = make_mat("SilkBlack", (0.10, 0.10, 0.12), roughness=0.55)
    mat_jewel = make_mat("JewelEmerald", (0.12, 0.56, 0.28), roughness=0.15, metallic=0.2)
    mat_blue = make_mat("BrocadeBlue", (0.14, 0.26, 0.52), roughness=0.65)

    anchor = (0.0, -0.028, 1.69)

    # 1. Ottoman Sultan kavuk + voluminous wrapped white turban + jeweled aigrette (sorguç)
    bm = bmesh.new()
    # Tall crimson velvet fluted kavuk crown rising above the turban
    kavuk_prof = [
        (0.088, 1.68),
        (0.098, 1.76),
        (0.088, 1.85),
        (0.062, 1.91),
        (0.025, 1.93),
    ]
    add_lathe_profile(bm, kavuk_prof, segments=24, center=(0.0, -0.028, 0.0), cap_top=True, mat_index=1, x_scale=0.95, y_scale=1.05)
    # Voluminous wrapped white linen turban folds around the base
    turban_prof = [
        (0.095, 1.665),
        (0.132, 1.70),
        (0.146, 1.745),
        (0.142, 1.795),
        (0.122, 1.835),
        (0.096, 1.845),
    ]
    add_lathe_profile(bm, turban_prof, segments=28, center=(0.0, -0.032, 0.0), cap_top=False, mat_index=0, x_scale=1.02, y_scale=1.06)
    # Jeweled gold aigrette (sorguç) + dark plume on front-right of turban
    add_uv_sphere(bm, (0.042, -0.155, 1.765), 0.022, scale=(0.8, 0.5, 1.25), mat_index=2)
    add_uv_sphere(bm, (0.042, -0.164, 1.765), 0.011, scale=(0.8, 0.5, 1.2), mat_index=3)
    add_cylinder(bm, (0.046, -0.150, 1.84), 0.014, 0.004, 0.13, rot_euler=(-0.18, 0.12, 0), mat_index=0)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj_kavuk = new_mesh_obj("hat_ottoman_kavuk", bm, mat=mat_white)
    obj_kavuk.data.materials.append(mat_red)
    obj_kavuk.data.materials.append(mat_gold)
    obj_kavuk.data.materials.append(mat_jewel)
    transfer_rig_and_keys(obj_kavuk, body_obj, rig_obj, kd_scalp, MACRO_KEYS, rigid_bone="head", rigid_anchor=anchor)

    # 2. Ottoman Prince / Child cap (embroidered velvet cap with gold band & small white wrap)
    bm = bmesh.new()
    cap_prof = [
        (0.094, 1.67),
        (0.104, 1.71),
        (0.095, 1.76),
        (0.068, 1.79),
        (0.025, 1.805),
    ]
    add_lathe_profile(bm, cap_prof, segments=24, center=(0.0, -0.028, 0.0), cap_top=True, mat_index=0, x_scale=0.98, y_scale=1.06)
    band_prof = [
        (0.100, 1.675),
        (0.112, 1.70),
        (0.108, 1.725),
        (0.098, 1.735),
    ]
    add_lathe_profile(bm, band_prof, segments=24, center=(0.0, -0.030, 0.0), cap_top=False, mat_index=1, x_scale=1.00, y_scale=1.07)
    add_uv_sphere(bm, (0.0, -0.132, 1.715), 0.014, scale=(0.9, 0.5, 1.1), mat_index=2)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj_cap = new_mesh_obj("hat_ottoman_prince_cap", bm, mat=mat_blue)
    obj_cap.data.materials.append(mat_white)
    obj_cap.data.materials.append(mat_gold)
    transfer_rig_and_keys(obj_cap, body_obj, rig_obj, kd_scalp, MACRO_KEYS, rigid_bone="head", rigid_anchor=anchor)

    # 3. Papal Triple Tiara (triregnum) — white beehive mitre encircled by three golden crowns + orb & cross
    bm = bmesh.new()
    tiara_prof = [
        (0.092, 1.67),
        (0.102, 1.73),
        (0.106, 1.81),
        (0.094, 1.89),
        (0.068, 1.95),
        (0.028, 1.98),
    ]
    add_lathe_profile(bm, tiara_prof, segments=28, center=(0.0, -0.028, 0.0), cap_top=True, mat_index=0, x_scale=0.96, y_scale=1.05)
    # Three golden coronet rings
    for z_ring, r_ring in ((1.705, 0.107), (1.785, 0.112), (1.865, 0.102)):
        ring_prof = [
            (r_ring - 0.004, z_ring - 0.015),
            (r_ring + 0.006, z_ring),
            (r_ring - 0.002, z_ring + 0.018),
        ]
        add_lathe_profile(bm, ring_prof, segments=28, center=(0.0, -0.028, 0.0), cap_top=False, mat_index=1, x_scale=0.96, y_scale=1.05)
    # Golden orb (monde) and cross at apex
    add_uv_sphere(bm, (0.0, -0.028, 2.00), 0.020, mat_index=1)
    add_box(bm, (0.0, -0.028, 2.045), (0.008, 0.008, 0.055), mat_index=1)
    add_box(bm, (0.0, -0.028, 2.052), (0.036, 0.008, 0.008), mat_index=1)
    # Red lappets (infulae) hanging behind
    for sx in (-0.04, 0.04):
        add_box(bm, (sx, 0.075, 1.56), (0.028, 0.008, 0.24), rot_euler=(0.15, 0, 0), mat_index=2)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj_tiara = new_mesh_obj("hat_papal_tiara", bm, mat=mat_white)
    obj_tiara.data.materials.append(mat_gold)
    obj_tiara.data.materials.append(mat_red)
    transfer_rig_and_keys(obj_tiara, body_obj, rig_obj, kd_scalp, MACRO_KEYS, rigid_bone="head", rigid_anchor=anchor)

    # 4. Ming Official Winged Hat (wushamao) — black silk two-tiered cap + iconic horizontal wings!
    bm = bmesh.new()
    # Front lower crown
    wusha_prof = [
        (0.092, 1.665),
        (0.098, 1.72),
        (0.094, 1.77),
        (0.068, 1.795),
    ]
    add_lathe_profile(bm, wusha_prof, segments=24, center=(0.0, -0.028, 0.0), cap_top=True, mat_index=0, x_scale=0.96, y_scale=1.06)
    # Taller rear tier (typical Ming wushamao silhouette)
    rear_prof = [
        (0.068, 1.74),
        (0.070, 1.82),
        (0.058, 1.855),
    ]
    add_lathe_profile(bm, rear_prof, segments=20, center=(0.0, 0.008, 0.0), cap_top=True, mat_index=0, x_scale=0.95, y_scale=0.82)
    # Iconic horizontal black gauze wings (chijiao) extending left & right
    for sx in (-1.0, 1.0):
        add_box(bm, (sx * 0.195, 0.005, 1.735), (0.19, 0.008, 0.044), rot_euler=(0.0, sx * -0.04, 0.0), mat_index=0)
        add_uv_sphere(bm, (sx * 0.285, 0.005, 1.738), 0.022, scale=(1.1, 0.22, 1.0), mat_index=0)
    # Thin gold front trim band
    add_lathe_profile(bm, [(0.096, 1.675), (0.098, 1.690)], segments=24, center=(0.0, -0.028, 0.0), cap_top=False, mat_index=1, x_scale=0.96, y_scale=1.06)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj_wusha = new_mesh_obj("hat_ming_wushamao", bm, mat=mat_black)
    obj_wusha.data.materials.append(mat_gold)
    transfer_rig_and_keys(obj_wusha, body_obj, rig_obj, kd_scalp, MACRO_KEYS, rigid_bone="head", rigid_anchor=anchor)


def build_hair_and_beards(body_obj, rig_obj, kd_head):
    """Build procedural hair styles and beards that deform with macro + facial genes."""
    mat_hair = make_mat("Hair", (0.20, 0.13, 0.09), roughness=0.72)

    # 1. Short hair cap (from scalp vertices, inflated)
    obj_hair_short = duplicate_body_shell(
        body_obj,
        "hair_short",
        z_min=1.59,
        z_max=1.77,
        inflate=0.011,
        include_arms=False,
        include_legs=False,
        mat=mat_hair,
    )
    # Trim front forehead so hair sits naturally above brows (y > -0.105 or z > 1.695)
    bm = bmesh.new()
    bm.from_mesh(obj_hair_short.data)
    to_del = [v for v in bm.verts if v.co.y < -0.105 and v.co.z < 1.695]
    bmesh.ops.delete(bm, geom=to_del, context="VERTS")
    bm.to_mesh(obj_hair_short.data)
    bm.free()
    set_smooth(obj_hair_short)
    transfer_rig_and_keys(obj_hair_short, body_obj, rig_obj, kd_head, MACRO_KEYS + FACE_BEARD_KEYS)

    # 2. Tonsured / elder fringe hair (for old pope — ring of hair around sides & back)
    bm = bmesh.new()
    for deg in range(-75, 256, 15):
        ang = math.radians(deg)
        x = 0.088 * math.cos(ang)
        y = 0.095 * math.sin(ang) - 0.025
        add_uv_sphere(bm, (x, y, 1.655), 0.018, scale=(1.1, 1.1, 1.35), segments=10, rings=8)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj_tonsure = new_mesh_obj("hair_tonsure", bm, mat=mat_hair)
    transfer_rig_and_keys(obj_tonsure, body_obj, rig_obj, kd_head, MACRO_KEYS + FACE_BEARD_KEYS)

    # 3. Ottoman trimmed full beard + moustache sculpted smoothly from lower jaw/chin surface
    vg_body = body_obj.vertex_groups.get("body")
    body_verts = {
        v.index
        for v in body_obj.data.vertices
        if vg_body and any(g.group == vg_body.index and g.weight > 0.5 for g in v.groups)
    }
    basis = body_obj.data.shape_keys.key_blocks["Basis"]
    src_mesh = body_obj.data

    def extract_facial_hair(name, predicate, inflate_fn):
        bm_h = bmesh.new()
        vmap = {}
        for poly in src_mesh.polygons:
            if not all(vi in body_verts for vi in poly.vertices):
                continue
            pts = [basis.data[vi].co for vi in poly.vertices]
            cx = sum(p.x for p in pts) / len(pts)
            cy = sum(p.y for p in pts) / len(pts)
            cz = sum(p.z for p in pts) / len(pts)
            if not predicate(cx, cy, cz):
                continue
            fverts = []
            for vi in poly.vertices:
                if vi not in vmap:
                    p = basis.data[vi].co.copy()
                    n = src_mesh.vertices[vi].normal.copy()
                    p = inflate_fn(p, n)
                    vmap[vi] = bm_h.verts.new(p)
                fverts.append(vmap[vi])
            try:
                bm_h.faces.new(fverts)
            except ValueError:
                pass
        bmesh.ops.smooth_vert(bm_h, verts=bm_h.verts, factor=0.45, use_axis_x=True, use_axis_y=True, use_axis_z=True)
        # Solidify outward so beards/brows have real volume and never vanish under backface culling
        ret = bmesh.ops.solidify(bm_h, geom=list(bm_h.faces), thickness=-0.010)
        bmesh.ops.recalc_face_normals(bm_h, faces=bm_h.faces)
        return new_mesh_obj(name, bm_h, mat=mat_hair)

    # Trimmed Ottoman full beard (jawline + chin + upper lip moustache, leaving mouth open)
    def ottoman_beard_pred(x, y, z):
        if y > -0.055 or z > 1.595 or z < 1.485:
            return False
        # Leave lip opening clean
        if abs(x) < 0.026 and 1.537 < z < 1.555 and y < -0.130:
            return False
        # Upper cheeks stay clean
        if z > 1.568 and abs(x) < 0.055 and y < -0.095:
            return False
        return True

    def ottoman_beard_inflate(p, n):
        # Thicker at chin tip, neat along cheeks
        chin_t = max(0.0, 1.0 - abs(p.x) / 0.055) * max(0.0, (1.545 - p.z) / 0.055)
        out = p + n * (0.008 + 0.012 * chin_t)
        out.z -= 0.018 * chin_t
        return out

    obj_beard_full = extract_facial_hair("beard_ottoman_trimmed", ottoman_beard_pred, ottoman_beard_inflate)
    transfer_rig_and_keys(obj_beard_full, body_obj, rig_obj, kd_head, MACRO_KEYS + FACE_BEARD_KEYS)

    # 4. Ming Confucian long wispy beard & drooping moustache
    bm = bmesh.new()
    # Tapered silky chin beard flowing from under chin
    beard_prof = [
        (0.005, 1.365),
        (0.014, 1.415),
        (0.020, 1.465),
        (0.022, 1.505),
    ]
    add_lathe_profile(bm, beard_prof, segments=16, center=(0.0, -0.145, 0.0), cap_top=True, cap_bottom=True, x_scale=1.1, y_scale=0.65)
    # Thin drooping Confucian moustache
    for sx in (-1.0, 1.0):
        add_cylinder(bm, (sx * 0.016, -0.155, 1.558), 0.004, 0.005, 0.028, segments=10, rot_euler=(0.0, math.pi / 2 - sx * 0.25, 0.0))
        add_cylinder(bm, (sx * 0.032, -0.146, 1.525), 0.003, 0.005, 0.068, segments=10, rot_euler=(0.06, sx * 0.14, 0))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj_beard_ming = new_mesh_obj("beard_ming_wispy", bm, mat=mat_hair)
    transfer_rig_and_keys(obj_beard_ming, body_obj, rig_obj, kd_head, MACRO_KEYS + FACE_BEARD_KEYS)

    # 5. Eyebrows sculpted gently along brow ridge
    def brow_pred(x, y, z):
        return 0.010 < abs(x) < 0.052 and y < -0.112 and 1.653 < z < 1.669

    def brow_inflate(p, n):
        return p + n * 0.0045

    obj_brows = extract_facial_hair("eyebrows_default", brow_pred, brow_inflate)
    transfer_rig_and_keys(obj_brows, body_obj, rig_obj, kd_head, MACRO_KEYS + FACE_BEARD_KEYS)


def build_regalia_props(body_obj, rig_obj, kd):
    """Held regalia props attached to hand_r (papal ferula cross staff, Ming ivory hu tablet, Ottoman sword hilt)."""
    mat_gold = make_mat("RegaliaGold", (0.85, 0.66, 0.22), roughness=0.26, metallic=0.88)
    mat_ivory = make_mat("IvoryHu", (0.92, 0.89, 0.80), roughness=0.35)
    mat_wood = make_mat("DarkWood", (0.24, 0.14, 0.08), roughness=0.60)

    # Hand_r position in Basis (mirror of hand_l)
    hand_r = (-0.488, -0.207, 1.081)

    # 1. Papal Ferula (tall golden cross staff)
    bm = bmesh.new()
    add_cylinder(bm, (hand_r[0], hand_r[1], hand_r[2] - 0.15), 0.014, 0.014, 1.75, segments=12, mat_index=0)
    # Cross at top of staff
    top_z = hand_r[2] + 0.78
    add_box(bm, (hand_r[0], hand_r[1], top_z), (0.018, 0.018, 0.22), mat_index=0)
    add_box(bm, (hand_r[0], hand_r[1], top_z + 0.03), (0.14, 0.018, 0.018), mat_index=0)
    add_box(bm, (hand_r[0], hand_r[1], top_z + 0.08), (0.09, 0.016, 0.016), mat_index=0)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj_staff = new_mesh_obj("prop_papal_staff", bm, mat=mat_gold)
    transfer_rig_and_keys(obj_staff, body_obj, rig_obj, kd, MACRO_KEYS, rigid_bone="hand_r", rigid_anchor=hand_r)

    # 2. Ming Official Ivory Tablet (hu)
    bm = bmesh.new()
    add_box(bm, (hand_r[0], hand_r[1] - 0.04, hand_r[2] + 0.16), (0.055, 0.012, 0.36), rot_euler=(0.18, 0, 0), mat_index=0)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj_hu = new_mesh_obj("prop_ming_hu", bm, mat=mat_ivory)
    transfer_rig_and_keys(obj_hu, body_obj, rig_obj, kd, MACRO_KEYS, rigid_bone="hand_r", rigid_anchor=hand_r)

    # 3. Ottoman Kilij Sword (hanging at left hip on pelvis)
    hip_l = (0.20, -0.02, 0.92)
    bm = bmesh.new()
    add_cylinder(bm, (hip_l[0] + 0.03, hip_l[1] + 0.06, hip_l[2] - 0.28), 0.016, 0.022, 0.76, segments=12, rot_euler=(0.35, -0.12, 0), mat_index=1)
    add_box(bm, (hip_l[0] + 0.01, hip_l[1] - 0.06, hip_l[2] + 0.05), (0.12, 0.02, 0.02), rot_euler=(0.35, -0.12, 0), mat_index=0)
    add_cylinder(bm, (hip_l[0] + 0.01, hip_l[1] - 0.10, hip_l[2] + 0.12), 0.014, 0.016, 0.14, segments=10, rot_euler=(0.35, -0.12, 0), mat_index=0)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj_sword = new_mesh_obj("prop_ottoman_sword", bm, mat=mat_gold)
    obj_sword.data.materials.append(mat_wood)
    transfer_rig_and_keys(obj_sword, body_obj, rig_obj, kd, MACRO_KEYS, rigid_bone="pelvis", rigid_anchor=hip_l)


def build_expanded_outfits(body_obj, rig_obj, kd, mat_primary, mat_gold, mat_fur, mat_white, mat_crimson, mat_black):
    """Additional big-court & regional outfits: Western, Byzantine, Steppe, Japanese, African, Commander Armour, Women's Gown."""
    mat_steel = make_mat("PlateSteel", (0.58, 0.60, 0.64), roughness=0.30, metallic=0.88)
    mat_leather = make_mat("DarkLeather", (0.20, 0.13, 0.08), roughness=0.72)

    # 1. Western & Venetian court dress (houppelande / ducal robe with fur collar, cloak, gold chain of office)
    obj = duplicate_body_shell(body_obj, "outfit_western_court", z_min=0.92, z_max=1.47, inflate=0.019, include_arms=True, include_legs=False, skirt_flare=0.14, sleeve_flare=0.045, mat=mat_primary)
    obj.data.materials.append(mat_gold)
    obj.data.materials.append(mat_fur)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    add_lathe_profile(bm, [(0.11, 1.43), (0.14, 1.46), (0.12, 1.50)], segments=20, center=(0.0, -0.02, 0.0), cap_top=False, mat_index=2, x_scale=1.25, y_scale=1.05)
    # Gold chain of office (collar) across chest
    for deg in range(-55, 56, 18):
        ang = math.radians(deg - 90)
        add_uv_sphere(bm, (0.135 * math.cos(ang), 0.095 * math.sin(ang) - 0.06, 1.36 - 0.04 * math.cos(math.radians(deg))), 0.015, mat_index=1)
    add_lathe_profile(bm, [(0.18, 0.96), (0.19, 1.02), (0.18, 1.06)], segments=24, center=(0.0, -0.005, 0.0), cap_top=False, mat_index=1, x_scale=1.16, y_scale=0.92)
    for sx in (-0.195, 0.195):
        add_uv_sphere(bm, (sx, -0.105, 0.032), 0.056, scale=(1.05, 1.85, 0.72), mat_index=2)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(obj.data)
    bm.free()
    set_smooth(obj)
    transfer_rig_and_keys(obj, body_obj, rig_obj, kd, MACRO_KEYS)

    # 2. Byzantine / Orthodox imperial sakkos with jeweled gold loros stole
    obj = duplicate_body_shell(body_obj, "outfit_byzantine_court", z_min=0.92, z_max=1.48, inflate=0.020, include_arms=True, include_legs=False, skirt_flare=0.14, sleeve_flare=0.03, mat=mat_crimson)
    obj.data.materials.append(mat_gold)
    obj.data.materials.append(mat_black)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    # Broad golden jeweled loros collar + vertical imperial stole + waist wrap
    add_lathe_profile(bm, [(0.13, 1.40), (0.16, 1.45), (0.10, 1.50)], segments=24, center=(0.0, -0.02, 0.0), cap_top=False, mat_index=1, x_scale=1.22, y_scale=1.02)
    add_box(bm, (0.0, -0.155, 0.88), (0.11, 0.024, 1.12), mat_index=1)
    add_lathe_profile(bm, [(0.185, 0.95), (0.195, 1.03), (0.185, 1.08)], segments=24, center=(0.0, -0.005, 0.0), cap_top=False, mat_index=1, x_scale=1.18, y_scale=0.94)
    for sx in (-0.195, 0.195):
        add_uv_sphere(bm, (sx, -0.105, 0.032), 0.056, scale=(1.05, 1.85, 0.72), mat_index=2)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(obj.data)
    bm.free()
    set_smooth(obj)
    transfer_rig_and_keys(obj, body_obj, rig_obj, kd, MACRO_KEYS)

    # 3. Mongol & Steppe fur-trimmed deel coat
    obj = duplicate_body_shell(body_obj, "outfit_steppe_deel", z_min=0.92, z_max=1.47, inflate=0.022, include_arms=True, include_legs=False, skirt_flare=0.16, sleeve_flare=0.025, mat=mat_primary)
    obj.data.materials.append(mat_fur)
    obj.data.materials.append(mat_gold)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    # Diagonal overlapping deel fur trim + fur shoulder mantle + studded belt
    add_box(bm, (0.04, -0.152, 1.24), (0.045, 0.03, 0.44), rot_euler=(0.0, 0.28, 0.0), mat_index=1)
    add_lathe_profile(bm, [(0.11, 1.44), (0.14, 1.48), (0.10, 1.52)], segments=20, center=(0.0, -0.02, 0.0), cap_top=False, mat_index=1, x_scale=1.2, y_scale=1.05)
    add_lathe_profile(bm, [(0.185, 0.95), (0.198, 1.01), (0.185, 1.06)], segments=24, center=(0.0, -0.005, 0.0), cap_top=False, mat_index=2, x_scale=1.16, y_scale=0.92)
    add_lathe_profile(bm, [(0.395, 0.07), (0.390, 0.14)], segments=28, center=(0.0, -0.005, 0.0), cap_top=False, mat_index=1, x_scale=1.18, y_scale=0.88)
    for sx in (-0.195, 0.195):
        add_uv_sphere(bm, (sx, -0.105, 0.032), 0.056, scale=(1.05, 1.85, 0.72), mat_index=1)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(obj.data)
    bm.free()
    set_smooth(obj)
    transfer_rig_and_keys(obj, body_obj, rig_obj, kd, MACRO_KEYS)

    # 4. Japanese court & warrior dress (sokutai / hitoe wide-sleeved layered robe)
    obj = duplicate_body_shell(body_obj, "outfit_japanese_court", z_min=0.92, z_max=1.47, inflate=0.022, include_arms=True, include_legs=False, skirt_flare=0.20, sleeve_flare=0.095, mat=mat_black)
    obj.data.materials.append(mat_white)
    obj.data.materials.append(mat_gold)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    # Crisp white inner juban collar crossing in V-shape + wide obi sash
    for sx in (-1.0, 1.0):
        add_box(bm, (sx * 0.045, -0.148, 1.38), (0.032, 0.022, 0.22), rot_euler=(0.0, sx * 0.34, 0.0), mat_index=1)
    add_lathe_profile(bm, [(0.19, 0.94), (0.20, 1.02), (0.19, 1.08)], segments=24, center=(0.0, -0.005, 0.0), cap_top=False, mat_index=2, x_scale=1.18, y_scale=0.94)
    for sx in (-0.195, 0.195):
        add_uv_sphere(bm, (sx, -0.105, 0.032), 0.056, scale=(1.05, 1.85, 0.72), mat_index=1)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(obj.data)
    bm.free()
    set_smooth(obj)
    transfer_rig_and_keys(obj, body_obj, rig_obj, kd, MACRO_KEYS)

    # 5. Ethiopian & West African royal draped mantle (shamma / woven royal robe with embroidered border)
    obj = duplicate_body_shell(body_obj, "outfit_african_royal", z_min=0.92, z_max=1.47, inflate=0.020, include_arms=True, include_legs=False, skirt_flare=0.15, sleeve_flare=0.05, mat=mat_white)
    obj.data.materials.append(mat_gold)
    obj.data.materials.append(mat_crimson)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    # Diagonal embroidered royal sash across chest & shoulder + patterned hem border
    add_box(bm, (0.0, -0.152, 1.24), (0.075, 0.026, 0.50), rot_euler=(0.0, 0.52, 0.0), mat_index=2)
    add_box(bm, (0.0, -0.156, 1.24), (0.042, 0.022, 0.50), rot_euler=(0.0, 0.52, 0.0), mat_index=1)
    add_lathe_profile(bm, [(0.388, 0.08), (0.384, 0.16)], segments=28, center=(0.0, -0.005, 0.0), cap_top=False, mat_index=2, x_scale=1.18, y_scale=0.88)
    add_lathe_profile(bm, [(0.391, 0.10), (0.388, 0.14)], segments=28, center=(0.0, -0.005, 0.0), cap_top=False, mat_index=1, x_scale=1.18, y_scale=0.88)
    for sx in (-0.195, 0.195):
        add_uv_sphere(bm, (sx, -0.105, 0.032), 0.052, scale=(1.0, 1.75, 0.65), mat_index=2)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(obj.data)
    bm.free()
    set_smooth(obj)
    transfer_rig_and_keys(obj, body_obj, rig_obj, kd, MACRO_KEYS)

    # 6. Commander plate armour (steel cuirass, pauldrons, surcoat skirt, leather belt & boots)
    obj = duplicate_body_shell(body_obj, "outfit_commander_armour", z_min=0.92, z_max=1.47, inflate=0.024, include_arms=True, include_legs=False, skirt_flare=0.10, sleeve_flare=0.015, mat=mat_steel)
    obj.data.materials.append(mat_crimson)
    obj.data.materials.append(mat_gold)
    obj.data.materials.append(mat_leather)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    # Sculpted steel pauldrons on shoulders
    for sx in (-1.0, 1.0):
        add_uv_sphere(bm, (sx * 0.215, -0.02, 1.405), 0.085, scale=(1.05, 1.15, 0.85), segments=14, rings=10, mat_index=0)
    # Surcoat tabard over lower chest/waist + gold belt
    add_box(bm, (0.0, -0.162, 1.14), (0.19, 0.025, 0.42), mat_index=1)
    add_lathe_profile(bm, [(0.185, 0.95), (0.195, 1.01), (0.185, 1.05)], segments=24, center=(0.0, -0.005, 0.0), cap_top=False, mat_index=3, x_scale=1.18, y_scale=0.94)
    add_box(bm, (0.0, -0.182, 1.00), (0.055, 0.025, 0.055), mat_index=2)
    for sx in (-0.195, 0.195):
        add_cylinder(bm, (sx, -0.055, 0.055), 0.062, 0.054, 0.12, mat_index=0)
        add_uv_sphere(bm, (sx, -0.105, 0.032), 0.056, scale=(1.05, 1.85, 0.72), mat_index=0)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(obj.data)
    bm.free()
    set_smooth(obj)
    transfer_rig_and_keys(obj, body_obj, rig_obj, kd, MACRO_KEYS)

    # 7. Women's regional court gown (fitted bodice, flowing full skirt, pearl necklace & gold trim)
    obj = duplicate_body_shell(body_obj, "outfit_women_gown", z_min=0.94, z_max=1.44, inflate=0.016, include_arms=True, include_legs=False, skirt_flare=0.22, sleeve_flare=0.04, mat=mat_primary)
    obj.data.materials.append(mat_gold)
    obj.data.materials.append(mat_white)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    # High waist gold girdle + pearl necklace
    add_lathe_profile(bm, [(0.165, 1.04), (0.175, 1.09), (0.165, 1.13)], segments=24, center=(0.0, -0.005, 0.0), cap_top=False, mat_index=1, x_scale=1.12, y_scale=0.92)
    for deg in range(-50, 51, 16):
        ang = math.radians(deg - 90)
        add_uv_sphere(bm, (0.088 * math.cos(ang), 0.072 * math.sin(ang) - 0.05, 1.445 - 0.02 * math.cos(math.radians(deg))), 0.011, mat_index=2)
    add_lathe_profile(bm, [(0.445, 0.06), (0.440, 0.12)], segments=30, center=(0.0, -0.005, 0.0), cap_top=False, mat_index=1, x_scale=1.18, y_scale=0.88)
    for sx in (-0.195, 0.195):
        add_uv_sphere(bm, (sx, -0.105, 0.032), 0.050, scale=(1.0, 1.75, 0.65), mat_index=1)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(obj.data)
    bm.free()
    set_smooth(obj)
    transfer_rig_and_keys(obj, body_obj, rig_obj, kd, MACRO_KEYS)


def build_expanded_headwear(body_obj, rig_obj, kd_scalp):
    """Iconic headwear for all major 1453 courts & regions."""
    mat_white = make_mat("ClothWhite", (0.93, 0.91, 0.87), roughness=0.72)
    mat_red = make_mat("VelvetCrimson", (0.58, 0.09, 0.11), roughness=0.78)
    mat_gold = make_mat("RegaliaGold", (0.85, 0.66, 0.22), roughness=0.26, metallic=0.88)
    mat_black = make_mat("SilkBlack", (0.10, 0.10, 0.12), roughness=0.55)
    mat_fur = make_mat("SableFur", (0.22, 0.14, 0.09), roughness=0.88)
    mat_blue = make_mat("BrocadeBlue", (0.14, 0.26, 0.52), roughness=0.65)
    anchor = (0.0, -0.028, 1.69)

    def finish_hat(name, bm, mats):
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        obj = new_mesh_obj(name, bm, mat=mats[0])
        for m in mats[1:]:
            obj.data.materials.append(m)
        transfer_rig_and_keys(obj, body_obj, rig_obj, kd_scalp, MACRO_KEYS, rigid_bone="head", rigid_anchor=anchor)

    # 1. Venetian Doge's corno ducale (distinctive curved horn-peak brocade cap + white camauro liner)
    bm = bmesh.new()
    add_lathe_profile(bm, [(0.095, 1.665), (0.102, 1.70), (0.096, 1.72)], segments=22, center=(0.0, -0.028, 0.0), cap_top=False, mat_index=1, x_scale=0.98, y_scale=1.06)
    add_lathe_profile(bm, [(0.096, 1.70), (0.098, 1.77), (0.072, 1.83), (0.024, 1.87)], segments=22, center=(0.0, 0.005, 0.0), cap_top=True, mat_index=0, x_scale=0.92, y_scale=1.18)
    finish_hat("hat_venetian_corno", bm, [mat_gold, mat_white])

    # 2. Byzantine domed kamelaukion / stephanos crown with hanging pearl pendilia
    bm = bmesh.new()
    add_lathe_profile(bm, [(0.096, 1.675), (0.106, 1.71), (0.114, 1.76), (0.096, 1.82), (0.040, 1.855)], segments=24, center=(0.0, -0.028, 0.0), cap_top=True, mat_index=0, x_scale=0.98, y_scale=1.06)
    add_box(bm, (0.0, -0.028, 1.885), (0.008, 0.008, 0.048), mat_index=0)
    add_box(bm, (0.0, -0.028, 1.892), (0.032, 0.008, 0.008), mat_index=0)
    for sx in (-0.095, 0.095):
        for z in (1.65, 1.62, 1.59, 1.56):
            add_uv_sphere(bm, (sx, -0.035, z), 0.008, mat_index=1)
    finish_hat("hat_byzantine_crown", bm, [mat_gold, mat_white])

    # 3. Western European fleur-de-lis golden crown
    bm = bmesh.new()
    add_lathe_profile(bm, [(0.094, 1.675), (0.102, 1.715), (0.106, 1.745)], segments=24, center=(0.0, -0.028, 0.0), cap_top=False, mat_index=0, x_scale=0.98, y_scale=1.06)
    for k in range(8):
        ang = (2.0 * math.pi * k) / 8.0
        px = 0.103 * math.cos(ang) * 0.98
        py = 0.103 * math.sin(ang) * 1.06 - 0.028
        add_cylinder(bm, (px, py, 1.775), 0.014, 0.004, 0.06, segments=8, mat_index=0)
        add_uv_sphere(bm, (px, py, 1.808), 0.009, mat_index=0)
    # Velvet inner cap
    add_lathe_profile(bm, [(0.088, 1.69), (0.085, 1.75), (0.02, 1.78)], segments=20, center=(0.0, -0.028, 0.0), cap_top=True, mat_index=1, x_scale=0.96, y_scale=1.04)
    finish_hat("hat_western_crown", bm, [mat_gold, mat_red])

    # 4. Western European courtier velvet bonnet / chaperon
    bm = bmesh.new()
    add_lathe_profile(bm, [(0.094, 1.67), (0.118, 1.71), (0.112, 1.76), (0.065, 1.795), (0.02, 1.805)], segments=22, center=(0.0, -0.025, 0.0), cap_top=True, mat_index=0, x_scale=1.04, y_scale=1.08)
    finish_hat("hat_western_bonnet", bm, [mat_blue])

    # 5. Mamluk horned sultanic turban (takhfifa)
    bm = bmesh.new()
    add_lathe_profile(bm, [(0.096, 1.665), (0.135, 1.71), (0.140, 1.78), (0.115, 1.84), (0.082, 1.86)], segments=24, center=(0.0, -0.030, 0.0), cap_top=True, mat_index=0, x_scale=1.02, y_scale=1.06)
    for sx in (-1.0, 1.0):
        add_cylinder(bm, (sx * 0.095, -0.032, 1.88), 0.026, 0.012, 0.14, segments=12, rot_euler=(0.0, sx * -0.42, 0.0), mat_index=0)
    finish_hat("hat_mamluk_turban", bm, [mat_white])

    # 6. Persian / Turkmen taj turban (white turban around tall crimson baton)
    bm = bmesh.new()
    add_lathe_profile(bm, [(0.095, 1.665), (0.132, 1.71), (0.136, 1.765), (0.105, 1.81)], segments=24, center=(0.0, -0.030, 0.0), cap_top=False, mat_index=0, x_scale=1.0, y_scale=1.06)
    add_cylinder(bm, (0.0, -0.028, 1.86), 0.034, 0.020, 0.22, segments=14, mat_index=1)
    add_uv_sphere(bm, (0.0, -0.155, 1.75), 0.018, mat_index=2)
    finish_hat("hat_persian_taj", bm, [mat_white, mat_red, mat_gold])

    # 7. Mongol / Steppe fur-brimmed conical hat
    bm = bmesh.new()
    add_lathe_profile(bm, [(0.102, 1.665), (0.125, 1.695), (0.118, 1.735), (0.096, 1.745)], segments=24, center=(0.0, -0.028, 0.0), cap_top=False, mat_index=1, x_scale=1.04, y_scale=1.08)
    add_lathe_profile(bm, [(0.096, 1.73), (0.078, 1.81), (0.036, 1.88), (0.012, 1.91)], segments=20, center=(0.0, -0.028, 0.0), cap_top=True, mat_index=0, x_scale=0.98, y_scale=1.04)
    add_uv_sphere(bm, (0.0, -0.028, 1.925), 0.016, mat_index=2)
    finish_hat("hat_steppe_fur", bm, [mat_red, mat_fur, mat_gold])

    # 8. Japanese black lacquer eboshi court cap
    bm = bmesh.new()
    add_lathe_profile(bm, [(0.092, 1.67), (0.088, 1.75), (0.068, 1.84), (0.042, 1.91), (0.018, 1.94)], segments=20, center=(0.0, -0.022, 0.0), cap_top=True, mat_index=0, x_scale=0.76, y_scale=1.08)
    finish_hat("hat_japanese_eboshi", bm, [mat_black])

    # 9. Ethiopian cylindrical royal gold-and-velvet crown
    bm = bmesh.new()
    add_lathe_profile(bm, [(0.095, 1.67), (0.102, 1.74), (0.106, 1.84), (0.094, 1.91), (0.032, 1.94)], segments=24, center=(0.0, -0.028, 0.0), cap_top=True, mat_index=0, x_scale=0.98, y_scale=1.05)
    add_lathe_profile(bm, [(0.108, 1.74), (0.109, 1.79)], segments=24, center=(0.0, -0.028, 0.0), cap_top=False, mat_index=1, x_scale=0.98, y_scale=1.05)
    add_box(bm, (0.0, -0.028, 1.97), (0.009, 0.009, 0.055), mat_index=0)
    add_box(bm, (0.0, -0.028, 1.978), (0.038, 0.009, 0.009), mat_index=0)
    finish_hat("hat_ethiopian_crown", bm, [mat_gold, mat_red])

    # 10. West African royal headwrap
    bm = bmesh.new()
    add_lathe_profile(bm, [(0.096, 1.665), (0.122, 1.71), (0.126, 1.77), (0.102, 1.82), (0.045, 1.84)], segments=24, center=(0.0, -0.028, 0.0), cap_top=True, mat_index=0, x_scale=1.04, y_scale=1.08)
    add_lathe_profile(bm, [(0.128, 1.72), (0.129, 1.75)], segments=24, center=(0.0, -0.028, 0.0), cap_top=False, mat_index=1, x_scale=1.04, y_scale=1.08)
    finish_hat("hat_african_headwrap", bm, [mat_white, mat_gold])

    # 11. Women's draped court veil / wimple
    bm = bmesh.new()
    add_lathe_profile(bm, [(0.098, 1.665), (0.108, 1.72), (0.092, 1.77), (0.025, 1.79)], segments=22, center=(0.0, -0.022, 0.0), cap_top=True, mat_index=0, x_scale=1.04, y_scale=1.10)
    # Back drape falling to shoulders
    add_box(bm, (0.0, 0.068, 1.54), (0.20, 0.024, 0.34), rot_euler=(0.12, 0.0, 0.0), mat_index=0)
    finish_hat("hat_women_veil", bm, [mat_white])

    # 12. Queen's golden circlet / coronet
    bm = bmesh.new()
    add_lathe_profile(bm, [(0.096, 1.685), (0.100, 1.715), (0.102, 1.735)], segments=24, center=(0.0, -0.028, 0.0), cap_top=False, mat_index=0, x_scale=0.98, y_scale=1.06)
    for k in range(6):
        ang = (2.0 * math.pi * k) / 6.0
        px = 0.100 * math.cos(ang) * 0.98
        py = 0.100 * math.sin(ang) * 1.06 - 0.028
        add_uv_sphere(bm, (px, py, 1.748), 0.011, mat_index=0)
    finish_hat("hat_queen_crown", bm, [mat_gold])


def build_expanded_hair_beards_and_overlays(body_obj, rig_obj, kd_body, kd_scalp):
    """Extra hair styles, long beard, moustache, and visual overlays (eye-patch, scar, exile hood, prisoner bars)."""
    mat_hair = make_mat("Hair", (0.20, 0.13, 0.09), roughness=0.72)
    mat_leather = make_mat("DarkLeather", (0.12, 0.09, 0.07), roughness=0.68)
    mat_scar = make_mat("ScarTissue", (0.64, 0.30, 0.28), roughness=0.52)
    mat_exile = make_mat("ExileCloak", (0.16, 0.14, 0.13), roughness=0.92)
    mat_iron = make_mat("PrisonIron", (0.20, 0.21, 0.23), roughness=0.55, metallic=0.75)

    # 1. Long hair (shoulder-length — men & women)
    bm = bmesh.new()
    add_lathe_profile(bm, [(0.096, 1.66), (0.106, 1.72), (0.088, 1.765), (0.02, 1.78)], segments=20, center=(0.0, -0.022, 0.0), cap_top=True, mat_index=0, x_scale=1.02, y_scale=1.08)
    for sx in (-0.092, 0.092):
        add_cylinder(bm, (sx, -0.015, 1.54), 0.036, 0.026, 0.28, segments=12, mat_index=0)
    add_box(bm, (0.0, 0.062, 1.53), (0.18, 0.045, 0.30), mat_index=0)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj = new_mesh_obj("hair_long", bm, mat=mat_hair)
    transfer_rig_and_keys(obj, body_obj, rig_obj, kd_body, MACRO_KEYS + FACE_BEARD_KEYS)

    # 2. Long Orthodox / Patriarch beard
    bm = bmesh.new()
    add_lathe_profile(bm, [(0.015, 1.33), (0.042, 1.40), (0.056, 1.48), (0.048, 1.53)], segments=16, center=(0.0, -0.142, 0.0), cap_top=True, cap_bottom=True, x_scale=1.18, y_scale=0.68)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj = new_mesh_obj("beard_long", bm, mat=mat_hair)
    transfer_rig_and_keys(obj, body_obj, rig_obj, kd_body, MACRO_KEYS + FACE_BEARD_KEYS)

    # 3. Heavy moustache only (e.g. Vlad Dracula, Polish/Hungarian lords)
    bm = bmesh.new()
    for sx in (-1.0, 1.0):
        add_cylinder(bm, (sx * 0.022, -0.156, 1.558), 0.008, 0.009, 0.042, segments=10, rot_euler=(0.0, math.pi / 2 - sx * 0.22, 0.0))
        add_cylinder(bm, (sx * 0.042, -0.145, 1.540), 0.005, 0.008, 0.036, segments=10, rot_euler=(0.05, sx * 0.35, 0.0))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj = new_mesh_obj("beard_moustache", bm, mat=mat_hair)
    transfer_rig_and_keys(obj, body_obj, rig_obj, kd_body, MACRO_KEYS + FACE_BEARD_KEYS)

    # 4. Overlay: Eye-patch (over right eye, negative X in Blender)
    bm = bmesh.new()
    add_uv_sphere(bm, (-0.032, -0.144, 1.640), 0.022, scale=(1.15, 0.45, 0.95), segments=12, rings=8, mat_index=0)
    add_lathe_profile(bm, [(0.095, 1.655), (0.097, 1.668)], segments=22, center=(0.0, -0.032, 0.0), cap_top=False, mat_index=0, x_scale=1.0, y_scale=1.08)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj = new_mesh_obj("overlay_eyepatch", bm, mat=mat_leather)
    transfer_rig_and_keys(obj, body_obj, rig_obj, kd_scalp, MACRO_KEYS, rigid_bone="head", rigid_anchor=(0.0, -0.03, 1.64))

    # 5. Overlay: Facial scar across left cheek
    bm = bmesh.new()
    add_cylinder(bm, (0.042, -0.138, 1.602), 0.0035, 0.0025, 0.058, segments=8, rot_euler=(0.15, 0.55, 0.25), mat_index=0)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj = new_mesh_obj("overlay_scar", bm, mat=mat_scar)
    transfer_rig_and_keys(obj, body_obj, rig_obj, kd_scalp, MACRO_KEYS, rigid_bone="head", rigid_anchor=(0.0, -0.03, 1.60))

    # 6. Overlay: Exile hood (open-front dark hooded cowl framing the face cleanly)
    bm = bmesh.new()
    hood_prof = [
        (0.118, 1.56),
        (0.128, 1.66),
        (0.120, 1.76),
        (0.068, 1.82),
        (0.022, 1.84),
    ]
    segs = 20
    rings = []
    for r, z in hood_prof:
        ring = []
        for s in range(segs + 1):
            ang = -0.25 * math.pi + (1.50 * math.pi * s) / segs
            x = r * math.cos(ang) * 1.08
            y = r * math.sin(ang) * 1.16 - 0.015
            ring.append(bm.verts.new((x, y, z)))
        rings.append(ring)
    for ri in range(len(rings) - 1):
        for s in range(segs):
            f = bm.faces.new((rings[ri][s], rings[ri][s + 1], rings[ri + 1][s + 1], rings[ri + 1][s]))
            f.material_index = 0
    bmesh.ops.solidify(bm, geom=list(bm.faces), thickness=0.010)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj = new_mesh_obj("overlay_exile_hood", bm, mat=mat_exile)
    transfer_rig_and_keys(obj, body_obj, rig_obj, kd_scalp, MACRO_KEYS, rigid_bone="head", rigid_anchor=(0.0, -0.02, 1.68))

    # 7. Overlay: Prisoner iron bars (rigid on Root in front of character)
    bm = bmesh.new()
    for bx in (-0.34, -0.17, 0.0, 0.17, 0.34):
        add_cylinder(bm, (bx, -0.36, 1.0), 0.012, 0.012, 2.2, segments=8, mat_index=0)
    add_box(bm, (0.0, -0.36, 1.45), (0.80, 0.022, 0.032), mat_index=0)
    add_box(bm, (0.0, -0.36, 0.55), (0.80, 0.022, 0.032), mat_index=0)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj = new_mesh_obj("overlay_prisoner_bars", bm, mat=mat_iron)
    transfer_rig_and_keys(obj, body_obj, rig_obj, kd_body, MACRO_KEYS, rigid_bone="Root", rigid_anchor=(0.0, 0.0, 0.0))


def main():
    args = parse_args()

    body_obj = bpy.data.objects["GezHumanBody"]
    rig_obj = bpy.data.objects["GezHumanRig"]

    kd_body = build_body_kdtree(body_obj)
    kd_scalp = build_body_kdtree(body_obj, group_filter="scalp")

    # Shared materials (Godot can override base colors per character / rank!)
    mat_ott_crimson = make_mat("OttomanCrimson", (0.52, 0.09, 0.11), roughness=0.58)
    mat_ott_blue = make_mat("OttomanBlue", (0.14, 0.24, 0.48), roughness=0.60)
    mat_ott_green = make_mat("OttomanGreen", (0.12, 0.34, 0.22), roughness=0.58)
    mat_gold = make_mat("RegaliaGold", (0.85, 0.66, 0.22), roughness=0.28, metallic=0.85)
    mat_sash_gold = make_mat("SashGold", (0.76, 0.56, 0.20), roughness=0.52)
    mat_fur = make_mat("SableFur", (0.22, 0.14, 0.09), roughness=0.88)
    mat_white = make_mat("ClothWhite", (0.93, 0.91, 0.87), roughness=0.72)
    mat_ming_red = make_mat("MingCrimson", (0.64, 0.12, 0.10), roughness=0.48)
    mat_jade = make_mat("MingJade", (0.72, 0.84, 0.74), roughness=0.22)
    mat_black = make_mat("SilkBlack", (0.10, 0.10, 0.12), roughness=0.55)

    # Build outfits (recolourable in Godot by rank/culture/dynasty)
    build_ottoman_kaftan(body_obj, rig_obj, kd_body, "outfit_ottoman_kaftan", mat_ott_crimson, mat_gold, mat_sash_gold, mat_fur)
    build_papal_vestments(body_obj, rig_obj, kd_body, "outfit_papal", mat_white, mat_ott_crimson, mat_gold)
    build_ming_guanfu(body_obj, rig_obj, kd_body, "outfit_ming_official", mat_ming_red, mat_gold, mat_jade, mat_black)
    build_expanded_outfits(body_obj, rig_obj, kd_body, mat_ott_blue, mat_gold, mat_fur, mat_white, mat_ott_crimson, mat_black)

    # Build headwear, hair, beards, props & overlays
    build_headwear(body_obj, rig_obj, kd_scalp)
    build_expanded_headwear(body_obj, rig_obj, kd_scalp)
    build_hair_and_beards(body_obj, rig_obj, kd_body)
    build_expanded_hair_beards_and_overlays(body_obj, rig_obj, kd_body, kd_scalp)
    build_regalia_props(body_obj, rig_obj, kd_body)

    # Remove the base body mesh from this export (it lives in base_human.glb)
    bpy.data.objects.remove(body_obj, do_unlink=True)

    os.makedirs(os.path.dirname(os.path.abspath(args.out)), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=os.path.abspath(args.out),
        export_format="GLB",
        export_apply=False,
        export_morph=True,
        export_morph_normal=False,
        export_skins=True,
        export_materials="EXPORT",
    )
    size_kb = os.path.getsize(args.out) / 1024.0
    print(f"Exported {args.out}: {len(bpy.data.objects) - 1} wardrobe meshes, {size_kb:.1f} KB")


if __name__ == "__main__":
    main()
