# Round 3 polish ("when he lands the ground hardly has trash on it"): the start yard and the town round it, buried.
# Run by land.py inside build_start_scene.py's namespace, after the crash is built: dress_trash(state).
#
# What it builds (art/concept/world_target.jpg; opening_brief.md "Junk"):
#   - big nameable heaps (bags, boxes, screens, tyres, appliances, bottles) against walls, in corners and at the pad's
#     edges: a low core of packed rubbish (Voronoi fragments in the palette) under real props, sunk a little, the props
#     lying on the slope, a second layer on top, the small things spilling at the foot;
#   - drifts and single pieces across the pad and the streets (more toward the edges, never an even carpet);
#   - procedural pieces: paper and cardboard sheets, cables, mattresses, fridges, washing machines, wrecked cars;
#   - clear ground: the pod's ring and furrow, the path from the pod to the bench, the bench, and the lines from the
#     plate cameras to Lumi (her layer is rendered alone and laid over the plate, so nothing may stand in front of her).
#   - state=before: the trash lies where the pod will plough; state=after: the same pieces pushed to the furrow's lips.
import bmesh as _bm
import zlib

RT = random.Random(9177)
TR = {"n": 0, "tpl": {}, "dims": {}}
KIT_PATH = os.path.join(REPO, "art", "models", "junk", "junk_kit.glb")
PH_OK = set(os.listdir(os.path.join(PH, "models")))


# ---------------------------------------------------------------------------------------------------------------
# templates
# ---------------------------------------------------------------------------------------------------------------
def kit_material():
    if "junkkit" in bpy.data.materials:
        return bpy.data.materials["junkkit"]
    m, nt, b = new_mat("junkkit")
    d = os.path.join(REPO, "art", "models", "junk")
    alb = node(nt, "ShaderNodeTexImage", image=load_img(os.path.join(d, "junk_kit_albedo.png")))
    orm = node(nt, "ShaderNodeTexImage", image=load_img(os.path.join(d, "junk_kit_orm.png"), True))
    nor = node(nt, "ShaderNodeTexImage", image=load_img(os.path.join(d, "junk_kit_normal.png"), True))
    sep = node(nt, "ShaderNodeSeparateColor")
    nt.links.new(orm.outputs[0], sep.inputs[0])
    hs = node(nt, "ShaderNodeHueSaturation", inputs={"Saturation": 0.8, "Value": 0.8})
    nt.links.new(alb.outputs[0], hs.inputs["Color"])
    nt.links.new(hs.outputs[0], b.inputs["Base Color"])
    nt.links.new(sep.outputs[1], b.inputs["Roughness"])
    nt.links.new(sep.outputs[2], b.inputs["Metallic"])
    nm = node(nt, "ShaderNodeNormalMap")
    nt.links.new(nor.outputs[0], nm.inputs["Color"])
    nt.links.new(nm.outputs[0], b.inputs["Normal"])
    return m


def kit_templates():
    if TR.get("kit_done"):
        return
    TR["kit_done"] = True
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=KIT_PATH)
    mat = kit_material()
    for o in [o for o in bpy.data.objects if o not in before]:
        if o.type != "MESH" or not o.name.endswith("_lod0"):
            bpy.data.objects.remove(o, do_unlink=True)
            continue
        o.data.materials.clear()
        o.data.materials.append(mat)
        o.matrix_world = Matrix.Identity(4)
        for c in list(o.users_collection):
            c.objects.unlink(o)
        STORE.objects.link(o)
        TR["tpl"]["kit:" + o.name[:-5]] = o


def tpl_of(name):
    if name in TR["tpl"]:
        return TR["tpl"][name]
    if name.startswith("kit:"):
        kit_templates()
        return TR["tpl"][name]
    t = template(os.path.join(PH, "models", name, "%s_1k.gltf" % name))
    TR["tpl"][name] = t
    return t


def bbox_of(name):
    if name not in TR["dims"]:
        t = tpl_of(name)
        cs = [Vector(c) for c in t.bound_box]
        TR["dims"][name] = (Vector((min(c.x for c in cs), min(c.y for c in cs), min(c.z for c in cs))),
                            Vector((max(c.x for c in cs), max(c.y for c in cs), max(c.z for c in cs))))
    return TR["dims"][name]


def place(name, x, y, zsurf, yaw, tilt=(0.0, 0.0), scale=1.0, sink=0.0, lying=None):
    """An instance resting on zsurf (its lowest corner after the rotation), pushed `sink` metres into it."""
    if name.startswith("proc:"):
        return PROC[name[5:]](x, y, zsurf, yaw, tilt, scale, sink)
    tpl = tpl_of(name)
    lo, hi = bbox_of(name)
    rot = Euler((tilt[0], tilt[1], yaw)).to_matrix()
    if lying is not None:
        rot = rot @ Euler(lying).to_matrix()
    corners = [rot @ Vector((cx, cy, cz)) * scale for cx in (lo.x, hi.x) for cy in (lo.y, hi.y) for cz in (lo.z, hi.z)]
    zmin = min(c.z for c in corners)
    top = max(c.z for c in corners) - zmin
    o = bpy.data.objects.new("trash_" + name.replace(":", "_"), tpl.data)
    o.matrix_world = Matrix.Translation((x, y, zsurf - zmin - sink)) @ rot.to_4x4() @ Matrix.Scale(scale, 4)
    COL.objects.link(o)
    TR["n"] += 1
    return o, top - sink


# ---------------------------------------------------------------------------------------------------------------
# procedural pieces
# ---------------------------------------------------------------------------------------------------------------
def rand_col_mat(name, cols, rough=0.8, bump=0.3, metal=0.0):
    """One material, a colour per object (Object Info random) from the palette list, with grime."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    m, nt, b = new_mat(name)
    oi = node(nt, "ShaderNodeObjectInfo")
    rp = node(nt, "ShaderNodeValToRGB")
    rp.color_ramp.interpolation = "CONSTANT"
    els = rp.color_ramp.elements
    while len(els) < len(cols):
        els.new(0.5)
    for i, (e, c) in enumerate(zip(els, cols)):
        e.position = i / len(cols)
        e.color = srgb(c)
    nt.links.new(oi.outputs["Random"], rp.inputs[0])
    n = noise(nt, 3.0, 5.0, 0.6, obj_coord(nt))
    g = ramp(nt, n, [(0.35, 0.0), (0.75, 0.6)])
    col = mix_col(nt, g, rp.outputs[0], srgb("#2e2722"))
    nt.links.new(col, b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if bump > 0:
        bn = node(nt, "ShaderNodeBump", inputs={"Strength": bump, "Distance": 0.004})
        nt.links.new(noise(nt, 25.0, 6.0, 0.65, obj_coord(nt)), bn.inputs["Height"])
        nt.links.new(bn.outputs[0], b.inputs["Normal"])
    return m


def mesh_obj(name, bm, mats, smooth=False):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for m in mats:
        me.materials.append(m)
    if smooth:
        for p in me.polygons:
            p.use_smooth = True
    o = bpy.data.objects.new(name, me)
    return o


def proc_template(key, maker):
    if key in TR["tpl"]:
        return TR["tpl"][key]
    o = maker()
    STORE.objects.link(o)
    TR["tpl"][key] = o
    return o


def mk_sheet(k):
    def make():
        bm = _bm.new()
        _bm.ops.create_grid(bm, x_segments=5, y_segments=5, size=0.5)
        r = random.Random(30 + k)
        for v in bm.verts:
            v.co.z = 0.02 * r.uniform(-1, 1) + (0.06 * max(0.0, v.co.x - 0.15) * (k % 3) * 3.0)   # a curled edge on some
        _bm.ops.solidify(bm, geom=list(bm.faces), thickness=0.004)
        return mesh_obj("sheet%d" % k, bm, [rand_col_mat("paper_card", ["#a8875f", "#b8a98c", "#6c5033", "#8a7458", "#c4b7a0", "#7a6a55"], 0.85, 0.25)], True)
    return proc_template("sheet%d" % k, make)


def mk_mattress():
    def make():
        bm = _bm.new()
        _bm.ops.create_cube(bm, size=1.0)
        _bm.ops.scale(bm, vec=(1.9, 0.9, 0.2), verts=bm.verts)
        _bm.ops.bevel(bm, geom=list(bm.edges), offset=0.06, segments=3, affect="EDGES", profile=0.5)
        _bm.ops.subdivide_edges(bm, edges=[e for e in bm.edges if abs(e.verts[0].co.z - e.verts[1].co.z) < 1e-4], cuts=3)
        r = random.Random(5)
        for v in bm.verts:
            v.co.z += 0.03 * math.sin(v.co.x * 3.1) * (1 if v.co.z > 0 else 0.4) + r.uniform(-0.008, 0.008)
        return mesh_obj("mattress", bm, [rand_col_mat("mattress", ["#b8a98c", "#a59a86", "#8f846f", "#9a8a7a"], 0.95, 0.5)], True)
    return proc_template("mattress", make)


def white_goods_mat():
    if "wg_shell" not in M:
        M["wg_shell"] = enamel("wg_shell", "#a39a88", 0.5, 0.9, 1.0, 0.7)
        M["wg_rust"] = enamel("wg_rust", "#9a8f7c", 0.6, 1.0, 0.9, 0.6)
    return M["wg_shell"]


def mk_fridge():
    def make():
        wm = white_goods_mat()
        bm = _bm.new()
        _bm.ops.create_cube(bm, size=1.0)
        _bm.ops.scale(bm, vec=(0.62, 0.66, 1.62), verts=bm.verts)
        _bm.ops.translate(bm, vec=(0, 0, 0.81), verts=bm.verts)
        _bm.ops.bevel(bm, geom=list(bm.edges), offset=0.04, segments=2, affect="EDGES", profile=0.5)
        for f in bm.faces:
            f.material_index = 0
        # the door seam and the handle
        for z0, z1 in ((0.05, 1.05), (1.1, 1.57)):
            r = _bm.ops.create_cube(bm, size=1.0)
            vs = r["verts"]
            _bm.ops.scale(bm, vec=(0.03, 0.04, z1 - z0 - 0.2), verts=vs)
            _bm.ops.translate(bm, vec=(0.22, -0.345, (z0 + z1) / 2), verts=vs)
            for f in {f for v in vs for f in v.link_faces}:
                f.material_index = 1
        r = _bm.ops.create_cube(bm, size=1.0)
        _bm.ops.scale(bm, vec=(0.6, 0.012, 0.012), verts=r["verts"])
        _bm.ops.translate(bm, vec=(0, -0.335, 1.075), verts=r["verts"])
        for f in {f for v in r["verts"] for f in v.link_faces}:
            f.material_index = 1
        return mesh_obj("fridge", bm, [wm, M["graphite"]], False)
    return proc_template("fridge", make)


def mk_washer():
    def make():
        wm = white_goods_mat()
        bm = _bm.new()
        _bm.ops.create_cube(bm, size=1.0)
        _bm.ops.scale(bm, vec=(0.6, 0.6, 0.85), verts=bm.verts)
        _bm.ops.translate(bm, vec=(0, 0, 0.425), verts=bm.verts)
        _bm.ops.bevel(bm, geom=list(bm.edges), offset=0.03, segments=2, affect="EDGES", profile=0.5)
        r = _bm.ops.create_cone(bm, cap_ends=True, segments=20, radius1=0.2, radius2=0.18, depth=0.05,
                                matrix=Matrix.Translation((0, -0.31, 0.42)) @ Matrix.Rotation(math.pi / 2, 4, "X"))
        for f in {f for v in r["verts"] for f in v.link_faces}:
            f.material_index = 1
        return mesh_obj("washer", bm, [wm, M["glass"]], False)
    return proc_template("washer", make)


def mk_wreck(k):
    """A wrecked car: rusted shell, no glass, flat tyres, one door gone. Real size (4.1 x 1.7 m)."""
    def make():
        bm = _bm.new()
        r = random.Random(70 + k)
        # body: a box with a pinched nose and tail
        res = _bm.ops.create_cube(bm, size=1.0)
        _bm.ops.scale(bm, vec=(1.7, 4.1, 0.62), verts=res["verts"])
        _bm.ops.translate(bm, vec=(0, 0, 0.62), verts=res["verts"])
        for v in res["verts"]:
            if abs(v.co.y) > 1.5 and v.co.z > 0.7:
                v.co.z -= 0.13
                v.co.x *= 0.94
        _bm.ops.bevel(bm, geom=[e for e in bm.edges if e.verts[0] in res["verts"]], offset=0.12, segments=2, affect="EDGES", profile=0.6)
        # cabin: tapered, set back
        res2 = _bm.ops.create_cube(bm, size=1.0)
        _bm.ops.scale(bm, vec=(1.5, 2.1, 0.52), verts=res2["verts"])
        _bm.ops.translate(bm, vec=(0, -0.2, 1.18), verts=res2["verts"])
        for v in res2["verts"]:
            if v.co.z > 1.2:
                v.co.x *= 0.82
                v.co.y = v.co.y * 0.7 - 0.12
        _bm.ops.bevel(bm, geom=[e for e in bm.edges if e.verts[0] in res2["verts"]], offset=0.05, segments=1, affect="EDGES")
        # dents
        for v in bm.verts:
            v.co += Vector((r.uniform(-0.02, 0.02), r.uniform(-0.02, 0.02), r.uniform(-0.03, 0.01)))
        if k % 2 == 0:
            for v in bm.verts:
                if v.co.y > 1.2 and v.co.z > 0.5:
                    v.co.z -= 0.18 * (v.co.y - 1.2)                 # crushed nose
        for f in bm.faces:
            f.material_index = 0
            c = f.calc_center_median()
            if c.z > 0.98 and abs(f.normal.z) < 0.75 and len(f.verts) == 4 and f.calc_area() > 0.12:
                f.material_index = 1                             # the window holes: black
        # wheels: flat tyres, sunk
        for sx in (-0.78, 0.78):
            for sy in (-1.3, 1.3):
                if k % 3 == 1 and sx > 0 and sy > 0:
                    continue                                     # a wheel gone
                rr = _bm.ops.create_cone(bm, cap_ends=True, segments=14, radius1=0.31, radius2=0.31, depth=0.2,
                                         matrix=Matrix.Translation((sx, sy, 0.26)) @ Matrix.Rotation(math.pi / 2, 4, "Y") @ Matrix.Scale(1.0, 4))
                for v in rr["verts"]:
                    if v.co.z < 0.1:
                        v.co.z = 0.1 + (v.co.z - 0.1) * 0.25     # flat at the bottom
                for f in {f for v in rr["verts"] for f in v.link_faces}:
                    f.material_index = 2
        cols = ["#6e3b2e", "#3c4a5c", "#8c826e", "#4f5a4a"]
        paint = enamel("wreck_paint%d" % k, cols[k % len(cols)], 0.6, 1.25, 1.0, 0.9)
        return mesh_obj("wreck%d" % k, bm, [paint, plain("wreck_hole", "#070606", 0.9), M["rubber"]], False)
    return proc_template("wreck%d" % k, make)


def proc_inst(key, x, y, zsurf, yaw, tilt, scale, sink):
    t = TR["tpl"][key]
    rot = Euler((tilt[0], tilt[1], yaw)).to_matrix()
    cs = [rot @ (Vector(c) * scale) for c in t.bound_box]
    zmin = min(c.z for c in cs)
    o = bpy.data.objects.new("trash_" + key, t.data)
    o.matrix_world = Matrix.Translation((x, y, zsurf - zmin - sink)) @ rot.to_4x4() @ Matrix.Scale(scale, 4)
    COL.objects.link(o)
    TR["n"] += 1
    return o, max(c.z for c in cs) - zmin - sink


def _p_sheet(x, y, z, yaw, tilt, scale, sink):
    rg = stable_rng(x, y, "sheet")
    k = rg.randrange(4)
    mk_sheet(k)
    sx = rg.uniform(0.28, 0.7) * scale
    o, h = proc_inst("sheet%d" % k, x, y, z, yaw, tilt, sx, sink)
    o.scale = (sx, sx * rg.uniform(0.6, 1.0), sx)
    return o, h


def _p_named(key, maker):
    def f(x, y, z, yaw, tilt, scale, sink):
        maker()
        return proc_inst(key, x, y, z, yaw, tilt, scale, sink)
    return f


PROC = {"sheet": _p_sheet, "mattress": _p_named("mattress", mk_mattress), "fridge": _p_named("fridge", mk_fridge),
        "washer": _p_named("washer", mk_washer)}
for _k in range(3):
    PROC["wreck%d" % _k] = _p_named("wreck%d" % _k, (lambda kk: (lambda: mk_wreck(kk)))(_k))


def cable_curve(pts, r=0.008, colour=None):
    cu = bpy.data.curves.new("tcable", "CURVE")
    cu.dimensions = "3D"
    cu.bevel_depth = r
    cu.bevel_resolution = 1
    sp = cu.splines.new("NURBS")
    sp.points.add(len(pts) - 1)
    for p, q in zip(sp.points, pts):
        p.co = (q[0], q[1], q[2], 1)
    sp.order_u = 3
    sp.use_endpoint_u = True
    sp.resolution_u = 4
    if "tcable_mats" not in TR:
        TR["tcable_mats"] = [M["cable"], plain("cable_grey", "#5a5856", 0.55), plain("cable_red", "#6e3b2e", 0.55), plain("cable_blue", "#3c4a5c", 0.55)]
    cu.materials.append(colour or RT.choice(TR["tcable_mats"]))
    o = bpy.data.objects.new("trash_cable", cu)
    COL.objects.link(o)
    TR["n"] += 1
    return o


# ---------------------------------------------------------------------------------------------------------------
# what goes where
# ---------------------------------------------------------------------------------------------------------------
THEMES2 = {
    # (big things, small things): each heap is one kind first, so it has a name
    "bags": (["trashbag"] * 6 + ["compost_bag_02"] * 2 + ["kit:tarp_heap"] * 2 + ["cardboard_box_01", "kit:box_crushed", "cement_bag", "industrial_pastic_container"],
             ["plastic_bottle_gallon", "kit:bottle_pet", "kit:can_crushed", "can_rusted", "wine_bottles_01", "jug_01", "proc:sheet", "bleach_bottle", "kit:paper_pile"]),
    "boxes": (["cardboard_box_01"] * 4 + ["kit:box_open"] * 3 + ["kit:box_crushed"] * 3 + ["wooden_crate_02", "plastic_crate_01", "kit:crate_parts", "cement_bag", "trashbag"],
              ["proc:sheet", "proc:sheet", "kit:paper_pile", "long_life_food", "russian_food_cans_01", "jug_01", "kit:can_crushed", "can_rusted"]),
    "screens": (["Television_01"] * 3 + ["kit:crt_monitor"] * 4 + ["kit:pc_case"] * 3 + ["classic_laptop", "boombox", "vintage_microwave", "kit:box_open", "plastic_crate_01"],
                ["kit:keyboard", "kit:keyboard", "kit:ewaste_pile", "circuit_board", "kit:ewaste_pile", "clipboard", "kit:can_crushed", "proc:sheet"]),
    "tyres": (["old_tyre"] * 6 + ["rusted_wheel_rim_01", "rusted_wheel_rim_02", "Barrel_01", "barrel_03", "plastic_jerrycan", "metal_jerrycan"],
              ["can_rusted", "oil_tin", "plastic_bottle_gallon", "jug_01", "kit:bottle_pet", "lubricant_spray"]),
    "appliances": (["vintage_microwave", "electric_stove", "proc:washer", "proc:fridge", "portable_generator", "metal_toolbox", "Television_01",
                    "kit:pc_case", "small_lpg_tank", "propane_tank", "exterior_aircon_unit"],
                   ["kit:keyboard", "circuit_board", "oil_tin", "spray_paint_bottles", "kit:ewaste_pile", "can_rusted", "tire_pump"]),
    "bottles": (["plastic_crate_01", "plastic_crate_01", "trashbag", "industrial_pastic_container", "plastic_jerrycan", "multi_cleaner_5_litre", "kit:box_open"],
                ["plastic_bottle_gallon", "kit:bottle_pet", "kit:bottle_pet", "wine_bottles_01", "bleach_bottle", "multi_cleaner_bottle", "all_purpose_cleaner",
                 "kit:can_crushed", "can_rusted", "jug_01", "drain_cleaner"]),
}
THEMES2["mixed"] = (sum((v[0][:5] for v in THEMES2.values()), []), sum((v[1][:4] for v in THEMES2.values()), []))
SMALL_ANY = THEMES2["mixed"][1] + ["proc:sheet", "proc:sheet", "kit:paper_pile", "rubber_boots", "garden_gloves_01", "dirty_football"]


def core_mat():
    """The packed rubbish under the props: torn black bag, wet card, grey plastic and grime in broken fragments
    (Voronoi cells, their coordinates stirred by noise so no tiling shows); dark and quiet, so the props read on it."""
    if "trash_core" in bpy.data.materials:
        return bpy.data.materials["trash_core"]
    m, nt, b = new_mat("trash_core")
    wp = world_pos(nt)
    warp = node(nt, "ShaderNodeTexNoise", inputs={"Scale": 1.7, "Detail": 3.0})
    nt.links.new(wp, warp.inputs["Vector"])
    wv = node(nt, "ShaderNodeVectorMath", operation="MULTIPLY_ADD", inputs={1: (0.45, 0.45, 0.45)})
    nt.links.new(warp.outputs["Color"], wv.inputs[0])
    nt.links.new(wp, wv.inputs[2])
    vo = node(nt, "ShaderNodeTexVoronoi", inputs={"Scale": 3.2, "Randomness": 1.0})
    nt.links.new(wv.outputs[0], vo.inputs["Vector"])
    vo2 = node(nt, "ShaderNodeTexVoronoi", feature="DISTANCE_TO_EDGE", inputs={"Scale": 3.2})
    nt.links.new(wv.outputs[0], vo2.inputs["Vector"])
    rp = node(nt, "ShaderNodeValToRGB")
    rp.color_ramp.interpolation = "CONSTANT"
    cols = ["#1c1b1c", "#2a2726", "#3b3634", "#1f1e20", "#4a3c30", "#2b2d30", "#5a4a38", "#1c1b1c", "#33302e", "#4b4846", "#26241f",
            "#6c5033", "#2a2726", "#3a3a3c"]
    els = rp.color_ramp.elements
    while len(els) < len(cols):
        els.new(0.5)
    for i, (e, c) in enumerate(zip(els, cols)):
        e.position = i / len(cols)
        e.color = srgb(c)
    sep = node(nt, "ShaderNodeSeparateColor")
    nt.links.new(vo.outputs["Color"], sep.inputs[0])
    nt.links.new(sep.outputs[0], rp.inputs[0])
    gap = ramp(nt, vo2.outputs["Distance"], [(0.0, 1.0), (0.05, 0.0)])
    col = mix_col(nt, math_n(nt, "MULTIPLY", gap, 0.7), rp.outputs[0], srgb("#100e0e"))
    col = mix_col(nt, ramp(nt, noise(nt, 0.9, 4.0, 0.6, wp), [(0.45, 0.0), (0.7, 0.45)]), col, srgb("#3a302a"))
    nt.links.new(col, b.inputs["Base Color"])
    # black bag shines a little, card and grime do not
    nt.links.new(ramp(nt, sep.outputs[1], [(0.0, 0.35), (0.5, 0.75), (1.0, 0.95)]), b.inputs["Roughness"])
    bn = node(nt, "ShaderNodeBump", inputs={"Strength": 0.45, "Distance": 0.04})
    nt.links.new(math_n(nt, "ADD", math_n(nt, "MULTIPLY", vo2.outputs["Distance"], 1.0),
                        math_n(nt, "MULTIPLY", noise(nt, 9.0, 4.0, 0.6, wp), 0.5)), bn.inputs["Height"])
    nt.links.new(bn.outputs[0], b.inputs["Normal"])
    return m


# clear ground --------------------------------------------------------------------------------------------------
def fr_of(x, y):
    q = Vector((x, y, 0)) - POD
    return q.dot(F2), q.dot(R2)


def uv_of(x, y):
    q = Vector((x, y, 0)) - POD
    return q.dot(BACK), q.dot(SIDE)


def in_furrow(x, y, pad=0.0):
    u, v = uv_of(x, y)
    w = 1.02 * (1.0 - 0.30 * min(1.0, max(0.0, u) / 9.5))
    return (-0.5 < u < 10.6 and abs(v) < w + 0.75 + pad) or math.hypot(u, v) < 2.75 + pad


def clear_level(x, y):
    """0: free; 1: low and flat only (sheets, cans); 2: nothing."""
    f, r = fr_of(x, y)
    wob = 0.25 * mnoise.noise(Vector((x * 0.6, y * 0.6, 3.0)))
    if -0.6 < f < 12.6 and abs(r) < 1.35 + wob:
        return 2 if abs(r) < 0.95 else 1                  # the path, pod to bench
    if (Vector((x, y, 0)) - BENCH).length < 2.6 + wob:
        return 2                                          # round the bench
    if math.hypot(x - END.x, y - END.y) < 2.0:
        return 2
    if STATE == "after" and in_furrow(x, y):
        return 2
    return 0


# Lumi's layers are rendered alone and laid over the plates: nothing may rise into the line from a plate camera to her.
def _lumi_lines():
    out = []
    vc = P3(4.95, 1.35, 0.6)
    out.append((vc, Vector((DOOR.x, DOOR.y, PAD_Z + 0.12))))
    bc = P3(4.3, -5.0, 1.05)
    for k in range(9):
        p = DOOR.lerp(END, k / 8.0)
        out.append((bc, Vector((p.x, p.y, PAD_Z + 0.12))))
    return out


LUMI_LINES = _lumi_lines()


def blocks_lumi(x, y, radius, top):
    p = Vector((x, y))
    for a, b in LUMI_LINES:
        a2, b2 = a.to_2d(), b.to_2d()
        ab = b2 - a2
        t = max(0.0, min(1.0, (p - a2).dot(ab) / ab.length_squared))
        if (a2 + ab * t - p).length < radius + 0.35 and t < 1.02:
            zray = a.z + (b.z - a.z) * t
            if top > zray - 0.05:
                return True
    return False


# the ground and what already stands -----------------------------------------------------------------------------
GROUNDISH = ("ground", "slab", "pavement", "kerb", "dash", "bay", "furrow", "drain", "water_manhole", "moss", "clod", "shard", "lump",
             "grass", "weed", "dandelion", "nettle", "periwinkle", "trash_core")


def probe(x, y):
    """(surface z, ok): drops a ray from above. Not ok on buildings and on tall things already standing."""
    hit, loc, nor, idx, ob, mw = S.ray_cast(TR["dg"], Vector((x, y, 40.0)), Vector((0, 0, -1)), distance=60)
    if not hit:
        return 0.0, True
    if ob.name.startswith(GROUNDISH) or loc.z < 0.02:
        return loc.z, True
    if loc.z < 0.32 and STATE == "after" and ob.name.startswith(("TornPanel",)):
        return loc.z, False
    return loc.z, loc.z < 0.18


def wall_near(x, y, reach=5.0):
    """Distance and direction (unit, toward the wall) of the nearest wall within reach (horizontal rays at 1.6 m)."""
    best = (99.0, None)
    for k in range(16):
        a = k * math.tau / 16
        d = Vector((math.cos(a), math.sin(a), 0))
        hit, loc, nor, idx, ob, mw = S.ray_cast(TR["dg"], Vector((x, y, 1.6)), d, distance=reach)
        if hit and ob.dimensions.z > 2.6:
            dd = (loc - Vector((x, y, 1.6))).length
            if dd < best[0]:
                best = (dd, d)
    return best


# ---------------------------------------------------------------------------------------------------------------
# heaps
# ---------------------------------------------------------------------------------------------------------------
class Mound:
    def __init__(self, cx, cy, ra, rb, hgt, ang, z0):
        self.c, self.ra, self.rb, self.h, self.ang, self.z0 = Vector((cx, cy)), ra, rb, hgt, ang, z0
        self.ca, self.sa = math.cos(ang), math.sin(ang)
        self.seed = RT.uniform(0, 100)

    def q(self, x, y):
        dx, dy = x - self.c.x, y - self.c.y
        a = dx * self.ca + dy * self.sa
        b = -dx * self.sa + dy * self.ca
        return (a / self.ra) ** 2 + (b / self.rb) ** 2

    def height(self, x, y):
        q = self.q(x, y)
        if q >= 1.0:
            return 0.0
        n = mnoise.noise(Vector((x * 0.9 + self.seed, y * 0.9, 0.5)))
        return self.h * (1.0 - q) ** 0.85 * (0.85 + 0.3 * n)

    def normal(self, x, y):
        e = 0.15
        gx = (self.height(x + e, y) - self.height(x - e, y)) / (2 * e)
        gy = (self.height(x, y + e) - self.height(x, y - e)) / (2 * e)
        return Vector((-gx, -gy, 1.0)).normalized()

    def sample(self, qmax=1.0):
        a, r = RT.uniform(0, math.tau), math.sqrt(RT.uniform(0, qmax))
        la, lb = math.cos(a) * r * self.ra, math.sin(a) * r * self.rb
        return self.c.x + la * self.ca - lb * self.sa, self.c.y + la * self.sa + lb * self.ca


def build_core(md, mat, keep=None):
    """The packed rubbish under the props: a grid lifted to 0.8 of the mound and lumped (not a smooth dune)."""
    step = 0.22 if md.ra < 4 else 0.4
    na, nb = int(md.ra * 2 / step) + 2, int(md.rb * 2 / step) + 2
    bm = _bm.new()
    vid = {}
    for i in range(na + 1):
        for j in range(nb + 1):
            la, lb = -md.ra * 1.05 + i * step, -md.rb * 1.05 + j * step
            x, y = md.c.x + la * md.ca - lb * md.sa, md.c.y + la * md.sa + lb * md.ca
            if md.q(x, y) > 1.12:
                continue
            if keep is not None and not keep(x, y):
                continue
            h = md.height(x, y) * 0.9
            h += 0.06 * mnoise.noise(Vector((x * 3.1, y * 3.1, md.seed)))
            vid[(i, j)] = bm.verts.new((x, y, md.z0 + h - 0.06))
    for i in range(na):
        for j in range(nb):
            vs = [vid.get(k) for k in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))]
            if all(vs):
                bm.faces.new(vs)
    if not bm.faces:
        bm.free()
        return None
    o = mesh_obj("trash_core", bm, [mat], True)
    COL.objects.link(o)
    return o


def heap2(cx, cy, ra, rb, hgt, theme="mixed", ang=0.0, dens=1.0, z0=None, spill=1.0, extra=()):
    """A big heap: core, big things on the slope (more at the foot), a layer on top, small things spilling round."""
    global RT
    RT = stable_rng(cx, cy, theme)
    zs, ok = probe(cx, cy)
    if z0 is None:
        z0 = zs if ok else ground_z(cx, cy)
    md = Mound(cx, cy, ra, rb, hgt, ang, z0)
    keep = lambda x, y: clear_level(x, y) == 0
    build_core(md, core_mat(), keep)
    bigs, smalls = THEMES2[theme]
    area = math.pi * ra * rb
    n_big = int(area * 2.0 * dens) + 2
    n_small = int(area * 2.2 * dens * spill) + 2
    for i in range(n_big):
        name = RT.choice(bigs) if RT.random() < 0.8 else RT.choice(THEMES2["mixed"][0])
        if extra and RT.random() < 0.035:
            name = RT.choice(extra)
        x, y = md.sample(1.05)
        put_on(md, name, x, y, heap=True)
    for i in range(n_small):
        name = RT.choice(smalls)
        x, y = md.sample(1.0 + 1.3 * spill)
        put_on(md, name, x, y, heap=False)
    for i in range(int(area * 0.12 * dens) + 1):          # cables out of the heap
        x, y = md.sample(0.9)
        pts = []
        a = RT.uniform(0, math.tau)
        for k in range(6):
            pts.append((x, y, md.z0 + md.height(x, y) * 0.9 + 0.03))
            a += RT.uniform(-1.0, 1.0)
            step = RT.uniform(0.25, 0.5)
            x, y = x + math.cos(a) * step, y + math.sin(a) * step
        if all(clear_level(p[0], p[1]) == 0 for p in pts):
            cable_curve(pts, RT.uniform(0.005, 0.011))
    return md


def stable_rng(x, y, name=""):
    return random.Random((int(x * 1000) * 73856093) ^ (int(y * 1000) * 19349663) ^ zlib.crc32(name.encode()))


def put_on(md, name, x, y, heap=True, lie=None):
    rg = stable_rng(x, y, name)
    lvl = clear_level(x, y)
    if lvl == 2:
        return None
    zs, ok = probe(x, y)
    if not ok:
        return None
    h = md.height(x, y) if md else 0.0
    lo, hi = bbox_of(name) if not name.startswith("proc:") else (Vector((-0.4, -0.4, 0)), Vector((0.4, 0.4, 0.1)))
    size = (hi - lo)
    if lvl == 1 and (size.z > 0.12 and not name.startswith(("kit:can", "kit:bottle", "can_rusted"))):
        return None
    nrm = md.normal(x, y) if (md and h > 0.05) else Vector((0, 0, 1))
    tilt = (math.atan2(-nrm.y, nrm.z) * rg.uniform(0.6, 1.0) + rg.gauss(0, 0.15), math.atan2(nrm.x, nrm.z) * rg.uniform(0.6, 1.0) + rg.gauss(0, 0.15))
    lying = None
    if lie is None:
        lie = size.z > max(size.x, size.y) * 1.1 and rg.random() < (0.55 if heap else 0.75)
    if lie:
        lying = (math.pi / 2 * rg.choice((1, -1)), 0, 0) if rg.random() < 0.5 else (0, math.pi / 2 * rg.choice((1, -1)), 0)
    if name in ("old_tyre", "rusted_wheel_rim_01", "rusted_wheel_rim_02") and rg.random() < 0.7:
        lying = (math.pi / 2, 0, 0)                       # tyres lie flat, mostly
    if heap and h > 0.1 and rg.random() < 0.25:
        tilt = (tilt[0] + rg.uniform(-0.6, 0.6), tilt[1] + rg.uniform(-0.6, 0.6))
    sink = (0.12 + 0.3 * rg.random()) * min(0.5, size.z) if (md and h > 0.05) else rg.uniform(0.01, 0.04)
    top_est = (md.z0 if md else zs) + h + min(size.length * 0.6, 1.2)
    if blocks_lumi(x, y, size.length * 0.45, top_est):
        return None
    zsurf = (md.z0 + h) if (md and h > 0.02) else zs
    sc = rg.uniform(0.9, 1.12)
    return place(name, x, y, zsurf, rg.uniform(0, math.tau), tilt, sc, sink, lying)


def drift(cx, cy, rad, n, pool=None, flat_bias=0.5):
    """A drift: small things the wind and the rain left in a loose patch (no core)."""
    global RT
    RT = stable_rng(cx, cy, "drift")
    pool = pool or SMALL_ANY
    for i in range(n):
        a, r = RT.uniform(0, math.tau), rad * math.sqrt(RT.random())
        x, y = cx + math.cos(a) * r * 1.3, cy + math.sin(a) * r * 0.8
        name = "proc:sheet" if RT.random() < flat_bias * 0.4 else RT.choice(pool)
        put_on(None, name, x, y, heap=False)


def wreck_at(x, y, yaw, k, sink=0.08, tilt=(0.0, 0.0)):
    zs, ok = probe(x, y)
    if clear_level(x, y) or not ok:
        return
    PROC["wreck%d" % k](x, y, zs, yaw, tilt, 1.0, sink)


def single(x, y, name, lie=None):
    return put_on(None, name, x, y, heap=False, lie=lie)


# ---------------------------------------------------------------------------------------------------------------
# the furrow: what the pod ploughed through (before: lying there; after: shoved to the lips, some thrown, some gone)
# ---------------------------------------------------------------------------------------------------------------
def furrow_trash():
    pool = THEMES2["boxes"][0][:6] + THEMES2["bags"][0][:6] + THEMES2["screens"][0][:5] + SMALL_ANY
    rf = random.Random(515)
    items = []
    for i in range(150):
        u, v = rf.uniform(-0.5, 10.5), rf.gauss(0, 1.25)
        items.append((u, v, rf.choice(pool), rf.random(), rf.uniform(0, math.tau)))
    for u, v, name, h, yaw in items:
        if STATE == "before":
            p = POD + BACK * u + SIDE * v
            if math.hypot(p.x - POD.x, p.y - POD.y) < 1.0:
                continue
            single(p.x, p.y, name)
            continue
        if h < 0.42:
            continue                                      # buried in the furrow or thrown far
        w = 1.02 * (1.0 - 0.30 * min(1.0, max(0.0, u) / 9.5))
        s = 1 if v >= 0 else -1
        v2 = s * (w + 0.55 + abs(rf.gauss(0, 0.75)))
        u2 = u - rf.uniform(0.0, 1.2)
        if u2 < 0.6:                                      # into the ring round the pod
            a = math.atan2(v2, u2)
            rr = 2.0 + abs(rf.gauss(0, 0.5))
            u2, v2 = math.cos(a) * rr, math.sin(a) * rr
            if u2 < -1.0:
                continue
        p = POD + BACK * u2 + SIDE * v2
        if not (clear_level(p.x, p.y) == 0 or (clear_level(p.x, p.y) == 2 and in_furrow(p.x, p.y) and not in_furrow(p.x, p.y, -0.7))):
            continue
        z = ground_z(p.x, p.y) + max(0.0, furrow_h(u2, v2))
        lo, hi = bbox_of(name) if not name.startswith("proc:") else (Vector((0, 0, 0)), Vector((0.5, 0.5, 0.1)))
        top = z + (hi - lo).length * 0.6
        if blocks_lumi(p.x, p.y, (hi - lo).length * 0.45, top):
            continue
        place(name, p.x, p.y, z, yaw, (rf.uniform(-0.9, 0.9), rf.uniform(-0.9, 0.9)), rf.uniform(0.9, 1.1), rf.uniform(0.02, 0.12) * (hi - lo).z,
              (rf.choice((0, math.pi / 2, math.pi)), rf.choice((0, math.pi / 2)), 0) if rf.random() < 0.5 else None)


# ---------------------------------------------------------------------------------------------------------------
def town_heaps(region, spacing, far=False):
    """Heaps in the streets of the town: against walls and in corners first, the middle of a street left clear."""
    x0, y0, x1, y1 = region
    rs = random.Random(int(x0 * 7 + y0 * 13 + spacing * 101))
    themes = ["bags", "boxes", "screens", "tyres", "appliances", "bottles", "mixed", "bags", "boxes"]
    y = y0
    n = 0
    while y < y1:
        x = x0
        while x < x1:
            px, py = x + rs.uniform(-0.45, 0.45) * spacing, y + rs.uniform(-0.45, 0.45) * spacing
            x += spacing
            if abs(px) < 22 and -16 < py < 24:
                continue                                  # the yard itself is dressed by hand
            zs, ok = probe(px, py)
            if not ok or zs > 0.4:
                continue
            dw, dirw = wall_near(px, py, 7.0)
            dist = math.hypot(px, py)
            if dirw is not None and dw > 1.2:
                p_take = 0.95
            else:
                p_take = 0.55 if far else 0.12
            if rs.random() > p_take:
                continue
            big = 1.0 if dist < 60 else 1.25
            wall = dirw is not None
            ra = rs.uniform(1.6, 3.2) * big * (1.4 if wall else 1.0)
            rb = rs.uniform(1.1, 2.0) * big * (1.15 if wall else 1.0)
            hgt = rs.uniform(0.9, 1.6) * (1.5 if wall else 1.0)
            ang = rs.uniform(0, math.pi)
            if dirw is not None:
                # against the wall: long side along it, the crest at the wall
                ang = math.atan2(dirw.y, dirw.x) + math.pi / 2
                px, py = px + dirw.x * (dw - rb * 0.45), py + dirw.y * (dw - rb * 0.45)
            dens = 1.0 if dist < 40 else (0.55 if dist < 80 else (0.3 if not far else 0.35))
            heap2(px, py, ra, rb, hgt, rs.choice(themes), ang, dens, spill=0.8)
            n += 1
            if rs.random() < 0.35:
                drift(px + rs.uniform(-4, 4), py + rs.uniform(-4, 4), rs.uniform(1.0, 2.2), int(rs.uniform(5, 14) * dens))
            if rs.random() < 0.06 and dist < 120:
                wreck_at(px + rs.uniform(-3, 3), py + rs.uniform(-3, 3), rs.uniform(0, math.tau), rs.randrange(3), 0.1, (rs.uniform(-0.06, 0.06), rs.uniform(-0.06, 0.06)))
        y += spacing
    return n


def yard_heaps():
    """By hand, round the pad and on it (world metres; pad x -7.5..7.5, y -9..9; pod (0.3, -8.2), bench (1.7, 3.3))."""
    H = [
        # outside the kerbs: the yard is ringed with it, spilling in
        (-9.6, 4.6, 3.4, 1.7, 1.35, "bags", 1.62),
        (-10.6, -4.2, 2.6, 1.6, 1.1, "boxes", 1.45),
        (-9.0, 11.2, 2.8, 1.9, 1.4, "screens", 0.4),
        (-2.0, 12.0, 2.6, 1.5, 1.15, "bags", 0.1),
        (9.4, 8.2, 2.9, 1.7, 1.3, "appliances", 1.5),
        (9.8, -4.8, 3.0, 1.7, 1.25, "tyres", 1.6),
        (5.0, -12.6, 3.2, 1.6, 1.2, "bags", 0.05),
        (-6.0, -13.6, 2.8, 1.7, 1.1, "screens", 0.2),
        (13.5, 1.5, 2.6, 1.8, 1.4, "bottles", 1.4),
        (-14.5, 6.5, 3.0, 2.0, 1.6, "appliances", 1.2),
        (-15.0, -7.0, 2.7, 1.9, 1.3, "bags", 1.8),
        (14.0, -10.5, 3.2, 2.0, 1.5, "boxes", 0.6),
        (2.5, 17.5, 3.4, 2.0, 1.5, "mixed", 0.2),
        (-8.0, 18.0, 3.0, 2.0, 1.6, "tyres", 0.5),
        (15.5, 9.0, 2.4, 1.7, 1.2, "screens", 1.0),
        (-19.0, 1.0, 3.0, 2.2, 1.7, "boxes", 1.6),
        (19.5, 4.5, 3.0, 2.0, 1.7, "bags", 1.5),
        (-3.5, -17.0, 3.4, 2.2, 1.6, "appliances", 0.1),
        (9.0, -17.5, 3.0, 2.0, 1.5, "screens", 0.3),
        (18.0, -16.0, 3.0, 2.0, 1.6, "mixed", 0.8),
        (-17.0, -16.0, 3.2, 2.0, 1.6, "tyres", 0.6),
        (-4.0, 27.5, 3.4, 2.2, 1.7, "boxes", 0.1),
        (10.0, 27.0, 3.0, 2.0, 1.6, "bags", 0.4),
        (20.0, 24.0, 3.0, 2.0, 1.7, "appliances", 0.9),
        (-18.0, 20.0, 3.2, 2.0, 1.8, "screens", 1.3),
        # on the pad: lower heaps, either side of her path
        (-5.0, -4.9, 2.0, 1.3, 0.85, "boxes", 0.5),
        (-5.4, 1.4, 1.9, 1.4, 0.9, "screens", 1.2),
        (-3.6, 6.8, 1.8, 1.2, 0.85, "bags", 0.3),
        (5.6, -5.6, 1.7, 1.2, 0.8, "bottles", 1.0),
        (5.7, 1.2, 1.8, 1.3, 0.95, "appliances", 1.4),
        (5.4, 7.0, 1.8, 1.2, 0.9, "boxes", 0.2),
        (-6.4, -7.6, 1.4, 1.0, 0.7, "bags", 0.6),
    ]
    for (cx, cy, ra, rb, h, th, ang) in H:
        heap2(cx, cy, ra, rb, h, th, ang, 1.0, extra=("proc:mattress", "proc:fridge", "proc:washer"))
    # drifts and singles across the pad: more toward the edges, the path kept
    for i in range(46):
        x, y = RT.uniform(-7.3, 7.3), RT.uniform(-8.8, 8.8)
        edge = min(7.5 - abs(x), 9.0 - abs(y))
        if RT.random() < 0.35 + edge * 0.1:
            continue
        drift(x, y, RT.uniform(0.4, 1.1), RT.randint(3, 9))
    for (x, y, r_, n_) in ((-3.1, -4.4, 0.9, 9), (3.5, -3.9, 1.0, 10), (-2.8, -0.6, 0.8, 7), (3.7, 0.4, 0.9, 8), (-3.4, 3.2, 0.9, 8),
                           (-1.9, -6.6, 0.7, 6), (2.9, -6.9, 0.8, 7)):
        drift(x, y, r_, n_)                               # the game camera's foreground, either side of her path
    for i in range(60):
        x, y = RT.uniform(-7.4, 7.4), RT.uniform(-8.9, 8.9)
        single(x, y, "proc:sheet" if RT.random() < 0.35 else RT.choice(SMALL_ANY))
    # the streets round the yard: drifts in the gutters, singles everywhere
    for i in range(80):
        x, y = RT.uniform(-26, 26), RT.uniform(-24, 36)
        if on_pad(x, y, 0.4):
            continue
        if RT.random() < 0.4:
            drift(x, y, RT.uniform(0.6, 1.6), RT.randint(4, 12))
        else:
            single(x, y, "proc:sheet" if RT.random() < 0.3 else RT.choice(SMALL_ANY))
    # things too big for a heap
    for (x, y, k, yaw, tl) in ((-12.5, 12.0, 0, 0.5, (0.04, -0.05)), (13.2, -6.0, 1, 2.0, (-0.05, 0.03)), (16.5, 15.0, 2, 1.2, (0.0, 0.06)),
                               (-21.0, -10.0, 1, 0.2, (0.05, 0.0)), (6.5, 33.0, 0, 1.6, (0.0, 0.0))):
        wreck_at(x, y, yaw, k, 0.12, tl)
    for (x, y, name, yaw) in ((-8.6, 7.6, "proc:mattress", 1.3), (8.6, -1.2, "proc:fridge", 0.4), (-7.0, -10.4, "proc:washer", 2.2),
                              (11.6, 12.5, "proc:mattress", 0.3), (-11.5, 0.8, "proc:fridge", 1.9), (7.4, 11.0, "proc:washer", 0.9)):
        zs, ok = probe(x, y)
        if ok and not clear_level(x, y):
            lie = (math.pi / 2, 0, 0) if name == "proc:fridge" else None
            PROC[name[5:]](x, y, zs, yaw, (0.08 if not lie else math.pi / 2, RT.uniform(-0.1, 0.1)), 1.0, 0.04)


FLAT = ["proc:sheet", "proc:sheet", "kit:paper_pile", "kit:keyboard", "kit:ewaste_pile", "kit:can_crushed", "kit:bottle_pet", "clipboard",
        "circuit_board", "can_rusted", "russian_food_cans_01", "garden_gloves_01", "kit:box_crushed", "cement_bag", "long_life_food"]


def wedge_litter():
    """litter=1 (the 18 and 19 plates only): low, flat litter between those cameras and her path, under the line to her."""
    rw = random.Random(4242)
    for cam, a, b, n in ((P3(4.3, -5.0, 1.05), DOOR, END, 70), (P3(4.95, 1.35, 0.6), DOOR, DOOR + F2 * 0.5, 25)):
        for i in range(n):
            t, s_ = rw.random(), rw.random() ** 0.7
            p = cam.to_2d().lerp(a.to_2d().lerp(b.to_2d(), t), s_)
            p += Vector((rw.gauss(0, 0.6), rw.gauss(0, 0.6)))
            nm = rw.choice(FLAT)
            single(p.x, p.y, nm, lie=not nm.startswith(("proc:", "kit:paper", "kit:keyboard", "kit:ewaste", "clipboard", "circuit", "garden", "kit:box", "cement")))


def dress_trash(state, region="yard"):
    t0 = time.time()
    bpy.context.view_layer.update()
    TR["dg"] = bpy.context.evaluated_depsgraph_get()
    mats0 = set(bpy.data.materials)
    global RT
    RT = random.Random(9177)
    yard_heaps()
    furrow_trash()
    if DA.get("litter") == "1":
        wedge_litter()
    n1 = TR["n"]
    town_heaps((-80, -58, 82, 135), 9.5)
    if region == "sky":
        town_heaps((-115, -200, 330, 300), 12.0, far=True)
    new = [m for m in bpy.data.materials if m not in mats0 and m.node_tree is not None and not m.get("hazed")]
    for m in new:
        out = next((n for n in m.node_tree.nodes if n.type == "OUTPUT_MATERIAL" and n.is_active_output), None)
        if out is not None and out.inputs["Surface"].is_linked:
            m["hazed"] = 1
            add_haze_to([m])
    print("[trash] %d pieces (yard %d), %d new materials, %.0f s" % (TR["n"], n1, len(new), time.time() - t0), flush=True)
