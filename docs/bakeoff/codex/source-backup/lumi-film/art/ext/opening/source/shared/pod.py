"""THE escape pod of the opening film (Blender 5.x, `import bpy`), after story/escape_pod.gd.

Same shell as the game: the lathe PROFILE on twelve facets with sharp chines, the door as the exact
missing patch of facets 5-7 (hinged on its bottom edge), the window row over the door, four thruster
blocks round the shoulder and three landing legs at the game's LEG_ANGLES.

Film livery (docs/ext/opening_round2.md): warm white #d9d2c4 shell with wear, graphite heat shield,
ONE orange band (the shield's rim), graphite trim. No cyan anywhere on it (cyan is Lumi's only).

Units and axes: metres, real scale (2.26 m tall, 1.96 m across the heat shield). Blender Z is up.
The door faces -Y. The root's origin is the game's origin: on the ground under the pod's centre when
it stands on its legs (lift 0).

    from pod import build_pod, pose_legs, set_hatch, build_drogue, build_flame
    pod = build_pod()                      # standing, hatch shut
    pod = build_pod(hatch_open=1.0)        # hatch down as a ramp
    pod = build_pod(legs=0.0)              # legs folded against the hull (in the rack, in space)
    set_hatch(pod, 0.6, frame=30)          # keyframes the hatch
    pose_legs(pod, deploy=1.0, lift=0.3, frame=12)   # feet stay 0.3 m under the root's origin

Children by name (pod["parts"] maps short names to objects): Body (shell), Hatch (rotation_euler.x:
0 shut .. +HATCH_OPEN_ANGLE open), Cabin, CabinLight (point lamp, warm), Leg0..2 parts.
Materials are named pod_*; `pod_lamp` is the cabin's warm lamp strip (Emission Strength).

`python3 pod.py` renders a turnaround to /tmp/gf2/ground/pod_turn.jpg.
"""
import math
import os
import sys

import bpy  # first: bmesh and mathutils come with it
import bmesh
from mathutils import Matrix, Vector

# --- the game's numbers (story/escape_pod.gd) ------------------------------------------------
SEGS = 12
DOOR_J0, DOOR_J1 = 5, 8
DOOR_Y0, DOOR_Y1 = 0.42, 1.6
CANOPY_Y0, CANOPY_Y1 = 1.66, 1.94
WALL = 0.07
DOOR_GAP = 0.012
HEIGHT = 2.26
HATCH_OPEN_ANGLE = 1.62
PROFILE = [
    (0.0, 0.05), (0.45, 0.06), (0.75, 0.11), (0.92, 0.19), (0.98, 0.27),
    (0.98, 0.33), (0.9, 0.36), (0.87, DOOR_Y0), (0.86, 0.6), (0.84, 0.8),
    (0.8, 1.0), (0.755, 1.2), (0.7, 1.4), (0.635, DOOR_Y1), (0.58, 1.76),
    (0.52, 1.92), (0.47, 2.04), (0.36, 2.08), (0.36, 2.2), (0.3, 2.24),
    (0.0, HEIGHT),
]
BREAKS = [0.9, 0.908, 1.35, 1.358]
LEG_ANGLES = [0.0, 1.95, -1.95]  # fin yaw in the game: 0 is the back (away from the door)
HIP = (0.66, 0.88)   # (height, radius)
KNEE = (0.36, 1.24)
FOOT = (0.07, 1.30)


def srgb(h, a=1.0):
    h = h.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
    c = [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c]
    return (c[0], c[1], c[2], a)


SHELL = srgb("#d9d2c4")
GRAPHITE = srgb("#2b2d30")
ORANGE = srgb("#d9772b")
STEEL = srgb("#8d8f92")
PAD = srgb("#cdbfa6")
SEAT = srgb("#555a60")
LAMP = srgb("#ffc98a")


# --- geometry helpers ---------------------------------------------------------------------
def _ang(j):
    return (j - 0.5) / SEGS * math.tau - math.pi


def _pt(a, y, r):
    """Game point (sin a * r, y, -cos a * r) in Blender axes: door (a = 0) faces -Y, Z up."""
    return Vector((-math.sin(a) * r, -math.cos(a) * r, y))


def gd(x, y, z):
    """A game-space point (Godot: Y up, door at -Z) in Blender axes."""
    return Vector((-x, z, y))


def _door_r(y):
    if y <= PROFILE[0][1]:
        return PROFILE[0][0]
    for (r0, y0), (r1, y1) in zip(PROFILE, PROFILE[1:]):
        if y0 <= y <= y1:
            return r0 + (r1 - r0) * (y - y0) / max(y1 - y0, 1e-4)
    return 0.0


def _rows():
    ys = sorted([p[1] for p in PROFILE] + BREAKS + [CANOPY_Y0, CANOPY_Y1])
    out = []
    for y in ys:
        if not out or y - out[-1] > 0.001:
            out.append(y)
    return out


def _band(y0, y1):
    """Material slot of a shell row: 0 shell, 1 graphite, 2 orange."""
    m = (y0 + y1) * 0.5
    if m < 0.3:
        return 1          # heat shield
    if m < DOOR_Y0:
        return 2          # THE orange band: the shield's rim
    if (0.9 < m < 0.908) or (1.35 < m < 1.358):
        return 1          # panel seams
    if m > 2.04:
        return 1          # collar seat, docking collar, parachute cap
    return 0


def _facet_angle(j):
    return (_ang(j) + _ang(j + 1)) * 0.5


def facet_point(j, y, out=0.0):
    return _pt(_facet_angle(j), y, _door_r(y) * math.cos(math.pi / SEGS) + out)


def facet_frame(j, y, out=0.0):
    """4x4 matrix on facet j at height y: local X along the facet, Y up the slope, Z outward."""
    a = _facet_angle(j)
    e = 0.02
    slope = (_door_r(y + e) - _door_r(y - e)) / (2 * e)
    n = Vector((-math.sin(a), -math.cos(a), -slope)).normalized()
    t = Vector((-math.cos(a), math.sin(a), 0.0))
    u = n.cross(t).normalized()
    m = Matrix((t, u, n)).transposed().to_4x4()
    m.translation = facet_point(j, y, out)
    return m


def _new_obj(name, bm, coll, parent=None, mats=(), smooth=False):
    me = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(me)
    bm.free()
    for m in mats:
        me.materials.append(m)
    if smooth:
        for p in me.polygons:
            p.use_smooth = True
    ob = bpy.data.objects.new(name, me)
    coll.objects.link(ob)
    if parent is not None:
        ob.parent = parent
    return ob


def _box(bm, size, mat4, mi=0, bevel=0.0):
    r = bmesh.ops.create_cube(bm, size=1.0)
    vs = r["verts"]
    bmesh.ops.scale(bm, vec=Vector(size), verts=vs)
    if bevel > 0.0:
        es = list({e for v in vs for e in v.link_edges})
        rb = bmesh.ops.bevel(bm, geom=es, offset=bevel, segments=2, affect='EDGES', profile=0.6)
        vs = list({v for f in rb["faces"] for v in f.verts} | {v for v in vs if v.is_valid})
    fs = {f for v in vs for f in v.link_faces}
    for f in fs:
        f.material_index = mi
        f.smooth = bevel > 0.0
    bmesh.ops.transform(bm, matrix=mat4, verts=vs)


def _cyl(bm, r, h, mat4, mi=0, segs=20, r2=None):
    rr = bmesh.ops.create_cone(bm, cap_ends=True, segments=segs, radius1=r, radius2=r if r2 is None else r2, depth=h)
    vs = rr["verts"]
    for f in {f for v in vs for f in v.link_faces}:
        f.material_index = mi
        f.smooth = len(f.verts) == 4
    bmesh.ops.transform(bm, matrix=mat4, verts=vs)


def _between(a, b):
    """Matrix putting a unit Z cylinder (centred) between points a and b."""
    a, b = Vector(a), Vector(b)
    d = b - a
    q = d.to_track_quat('Z', 'Y')
    m = q.to_matrix().to_4x4()
    m.translation = (a + b) * 0.5
    return m, d.length


def _pipe(bm, a, b, r, mi=0, segs=12):
    m, ln = _between(a, b)
    _cyl(bm, r, ln, m, mi, segs)


# --- materials ----------------------------------------------------------------------------
def _mat(name):
    old = bpy.data.materials.get(name)
    if old is not None:
        return old, False
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    return m, True


def mat_plain(name, col, rough=0.5, metal=0.0, coat=0.0):
    m, new = _mat(name)
    if new:
        b = m.node_tree.nodes["Principled BSDF"]
        b.inputs["Base Color"].default_value = col
        b.inputs["Roughness"].default_value = rough
        b.inputs["Metallic"].default_value = metal
        b.inputs["Coat Weight"].default_value = coat
    return m


def mat_paint(name, col, soot_top=0.75, chip=1.0, rough=0.42):
    """Painted hull panel with wear: chips down to dark primer, grime streaks that run down, soot
    and dust climbing from the bottom (object space, so it does not swim when the pod moves)."""
    m, new = _mat(name)
    if not new:
        return m
    nt = m.node_tree
    N, L = nt.nodes, nt.links
    b = N["Principled BSDF"]
    tc = N.new("ShaderNodeTexCoord")
    sep = N.new("ShaderNodeSeparateXYZ")
    L.new(tc.outputs["Object"], sep.inputs[0])
    # chips
    n1 = N.new("ShaderNodeTexNoise")
    n1.inputs["Scale"].default_value = 26.0
    n1.inputs["Detail"].default_value = 5.0
    n1.inputs["Roughness"].default_value = 0.62
    L.new(tc.outputs["Object"], n1.inputs["Vector"])
    r1 = N.new("ShaderNodeValToRGB")
    r1.color_ramp.elements[0].position = 0.685 - 0.03 * chip
    r1.color_ramp.elements[1].position = 0.70 - 0.03 * chip
    L.new(n1.outputs["Fac"], r1.inputs["Fac"])
    # streaks: noise stretched along Z
    mp = N.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (9.0, 9.0, 0.7)
    L.new(tc.outputs["Object"], mp.inputs["Vector"])
    n2 = N.new("ShaderNodeTexNoise")
    n2.inputs["Scale"].default_value = 1.6
    n2.inputs["Detail"].default_value = 4.0
    L.new(mp.outputs["Vector"], n2.inputs["Vector"])
    r2 = N.new("ShaderNodeValToRGB")
    r2.color_ramp.elements[0].position = 0.45
    r2.color_ramp.elements[1].position = 0.78
    L.new(n2.outputs["Fac"], r2.inputs["Fac"])
    # large blotches
    n3 = N.new("ShaderNodeTexNoise")
    n3.inputs["Scale"].default_value = 2.3
    n3.inputs["Detail"].default_value = 3.0
    L.new(tc.outputs["Object"], n3.inputs["Vector"])
    # soot from the bottom
    mr = N.new("ShaderNodeMapRange")
    mr.inputs["From Min"].default_value = 0.25
    mr.inputs["From Max"].default_value = 0.25 + soot_top
    mr.inputs["To Min"].default_value = 1.0
    mr.inputs["To Max"].default_value = 0.0
    L.new(sep.outputs["Z"], mr.inputs["Value"])
    sm = N.new("ShaderNodeMath")
    sm.operation = 'MULTIPLY'
    L.new(mr.outputs["Result"], sm.inputs[0])
    L.new(n3.outputs["Fac"], sm.inputs[1])
    sm2 = N.new("ShaderNodeMath")
    sm2.operation = 'MULTIPLY'
    sm2.inputs[1].default_value = 1.15
    sm2.use_clamp = True
    L.new(sm.outputs[0], sm2.inputs[0])
    # colour stack
    base = N.new("ShaderNodeMixRGB")
    base.inputs["Color1"].default_value = col
    base.inputs["Color2"].default_value = (col[0] * 0.80, col[1] * 0.76, col[2] * 0.70, 1)
    L.new(n3.outputs["Fac"], base.inputs["Fac"])
    st = N.new("ShaderNodeMixRGB")
    st.blend_type = 'MULTIPLY'
    st.inputs["Color2"].default_value = (0.50, 0.42, 0.34, 1)
    sf = N.new("ShaderNodeMath")
    sf.operation = 'MULTIPLY'
    sf.inputs[1].default_value = 0.55
    L.new(r2.outputs["Color"], sf.inputs[0])
    L.new(sf.outputs[0], st.inputs["Fac"])
    L.new(base.outputs[0], st.inputs["Color1"])
    so = N.new("ShaderNodeMixRGB")
    so.inputs["Color2"].default_value = (0.085, 0.07, 0.058, 1)
    L.new(sm2.outputs[0], so.inputs["Fac"])
    L.new(st.outputs[0], so.inputs["Color1"])
    ch = N.new("ShaderNodeMixRGB")
    ch.inputs["Color2"].default_value = (0.03, 0.027, 0.025, 1)
    L.new(r1.outputs["Color"], ch.inputs["Fac"])
    L.new(so.outputs[0], ch.inputs["Color1"])
    L.new(ch.outputs[0], b.inputs["Base Color"])
    # roughness: paint satin, soot and streaks matt
    rm = N.new("ShaderNodeMapRange")
    rm.inputs["To Min"].default_value = rough
    rm.inputs["To Max"].default_value = 0.85
    L.new(sm2.outputs[0], rm.inputs["Value"])
    L.new(rm.outputs["Result"], b.inputs["Roughness"])
    b.inputs["Coat Weight"].default_value = 0.25
    b.inputs["Coat Roughness"].default_value = 0.25
    bp = N.new("ShaderNodeBump")
    bp.inputs["Strength"].default_value = 0.25
    bp.inputs["Distance"].default_value = 0.004
    L.new(r1.outputs["Color"], bp.inputs["Height"])
    bp.invert = True
    L.new(bp.outputs["Normal"], b.inputs["Normal"])
    return m


def mat_shield(name="pod_shield"):
    m, new = _mat(name)
    if not new:
        return m
    nt = m.node_tree
    N, L = nt.nodes, nt.links
    b = N["Principled BSDF"]
    tc = N.new("ShaderNodeTexCoord")
    n = N.new("ShaderNodeTexNoise")
    n.inputs["Scale"].default_value = 7.0
    n.inputs["Detail"].default_value = 6.0
    L.new(tc.outputs["Object"], n.inputs["Vector"])
    r = N.new("ShaderNodeValToRGB")
    r.color_ramp.elements[0].position = 0.3
    r.color_ramp.elements[0].color = (0.018, 0.018, 0.02, 1)
    r.color_ramp.elements[1].position = 0.75
    r.color_ramp.elements[1].color = (0.075, 0.062, 0.052, 1)   # scorched, a little brown
    L.new(n.outputs["Fac"], r.inputs["Fac"])
    L.new(r.outputs["Color"], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.72
    bp = N.new("ShaderNodeBump")
    bp.inputs["Strength"].default_value = 0.3
    bp.inputs["Distance"].default_value = 0.01
    L.new(n.outputs["Fac"], bp.inputs["Height"])
    L.new(bp.outputs["Normal"], b.inputs["Normal"])
    return m


def mat_emit(name, col, strength):
    m, new = _mat(name)
    if new:
        b = m.node_tree.nodes["Principled BSDF"]
        b.inputs["Base Color"].default_value = (col[0] * 0.6, col[1] * 0.6, col[2] * 0.6, 1)
        b.inputs["Emission Color"].default_value = col
        b.inputs["Emission Strength"].default_value = strength
    return m


def mat_glass(name="pod_glass"):
    m, new = _mat(name)
    if new:
        b = m.node_tree.nodes["Principled BSDF"]
        b.inputs["Base Color"].default_value = (0.012, 0.016, 0.02, 1)
        b.inputs["Roughness"].default_value = 0.06
        b.inputs["Coat Weight"].default_value = 1.0
        b.inputs["Coat Roughness"].default_value = 0.03
    return m


def materials():
    return {
        "shell": mat_paint("pod_shell", SHELL),
        "graphite": mat_plain("pod_graphite", GRAPHITE, 0.55, 0.3),
        "shield": mat_shield(),
        "orange": mat_paint("pod_orange", ORANGE, soot_top=0.5, chip=1.4, rough=0.45),
        "steel": mat_plain("pod_steel", STEEL, 0.38, 0.9),
        "rubber": mat_plain("pod_rubber", srgb("#141516"), 0.8),
        "pad": mat_plain("pod_pad", PAD, 0.85),
        "seat": mat_plain("pod_seat", SEAT, 0.7),
        "floor": mat_plain("pod_floor", srgb("#3a3836"), 0.75),
        "lamp": mat_emit("pod_lamp", LAMP, 6.0),
        "glass": mat_glass(),
    }


# --- the shell ----------------------------------------------------------------------------
def _shell_bm(door_only, gap=0.0):
    """Outer skin: slots 0 shell, 1 graphite/shield, 2 orange."""
    bm = bmesh.new()
    rows = _rows()
    cache = {}

    def v(a, y):
        k = (round(a, 5), round(y, 5))
        if k not in cache:
            cache[k] = bm.verts.new(_pt(a, y, _door_r(y)))
        return cache[k]

    ag = gap / 0.78
    for i in range(len(rows) - 1):
        y0, y1 = rows[i], rows[i + 1]
        band = _band(y0, y1)
        for j in range(SEGS):
            door = DOOR_J0 <= j < DOOR_J1 and y0 >= DOOR_Y0 - 0.001 and y1 <= DOOR_Y1 + 0.001
            if door != door_only:
                continue
            a0, a1 = _ang(j), _ang(j + 1)
            q0, q1 = y0, y1
            if door_only and gap > 0.0:
                a0 = max(a0, _ang(DOOR_J0) + ag)
                a1 = min(a1, _ang(DOOR_J1) - ag)
                q0 = max(y0, DOOR_Y0 + gap)
                q1 = min(y1, DOOR_Y1 - gap)
            vs = [v(a0, q0), v(a1, q0), v(a1, q1), v(a0, q1)]
            vs = [x for n, x in enumerate(vs) if x not in vs[:n]]
            if len(vs) < 3:
                continue
            try:
                f = bm.faces.new(vs)
            except ValueError:
                continue
            f.material_index = band
            f.smooth = True
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    # sharp chines round the pod, smooth up the profile; band edges sharp as well
    for e in bm.edges:
        a, b = e.verts
        vertical = abs(a.co.z - b.co.z) > 1e-4
        mats = {f.material_index for f in e.link_faces}
        if (vertical and a.co.z > 0.045 and b.co.z > 0.045) or len(mats) > 1:
            e.smooth = False
    return bm


def _solid(ob, thick, mat_off):
    md = ob.modifiers.new("wall", 'SOLIDIFY')
    md.thickness = thick
    md.offset = -1.0
    md.use_even_offset = True
    md.material_offset = mat_off
    md.material_offset_rim = 0
    return md


# --- parts --------------------------------------------------------------------------------
def _build_body(coll, root, M):
    bm = _shell_bm(False)
    # the shield slot differs from trim graphite: split slot 1 by height
    for f in bm.faces:
        if f.material_index == 1 and f.calc_center_median().z < 0.31:
            f.material_index = 3
    body = _new_obj("Body", bm, coll, root, [M["shell"], M["graphite"], M["orange"], M["shield"],
                                             M["pad"], M["pad"], M["pad"], M["floor"]])
    _solid(body, WALL, 4)
    return body


def _build_hatch(coll, root, M):
    """The door: the missing patch of the shell with thickness, a porthole and inner padding.
    Its origin is the hinge: the middle of its bottom edge."""
    hinge = _pt(0.0, DOOR_Y0, _door_r(DOOR_Y0) * math.cos(math.pi / SEGS))
    bm = _shell_bm(True, DOOR_GAP)
    for f in bm.faces:
        f.material_index = 0
    back = Matrix.Translation(-hinge)
    bmesh.ops.transform(bm, matrix=back, verts=bm.verts)
    hatch = _new_obj("Hatch", bm, coll, root, [M["shell"], M["graphite"], M["pad"], M["graphite"]])
    hatch.location = hinge
    md = _solid(hatch, 0.055, 2)
    md.material_offset_rim = 1
    # porthole and trim, in the hatch's frame
    bm = bmesh.new()
    fm = back @ facet_frame(6, 1.2, 0.0)
    _cyl(bm, 0.2, 0.03, fm @ Matrix.Translation((0, 0, 0.004)), 0, 24)
    _cyl(bm, 0.155, 0.012, fm @ Matrix.Translation((0, 0, 0.02)), 1, 24)
    # tread strips on the inside (it is a ramp when open) and a handle outside
    for k in range(5):
        fi = back @ facet_frame(6, 0.56 + k * 0.2, -0.06)
        _box(bm, (0.36, 0.035, 0.012), fi, 0, 0.004)
    fh = back @ facet_frame(6, 0.72, 0.0)
    _box(bm, (0.2, 0.035, 0.03), fh @ Matrix.Translation((0, 0, 0.022)), 2, 0.01)
    # hinge barrels
    for sx in (-0.2, 0.2):
        _cyl(bm, 0.028, 0.14, Matrix.Translation((sx, -0.01, 0.0)) @ Matrix.Rotation(math.pi / 2, 4, 'Y'), 0, 12)
    trim = _new_obj("HatchTrim", bm, coll, hatch, [M["graphite"], M["glass"], M["steel"]])
    return hatch, trim


def _build_details(coll, root, M):
    bm = bmesh.new()
    # window row over the door: three dark panes in graphite frames
    ym = (CANOPY_Y0 + CANOPY_Y1) * 0.5
    for j in (5, 6, 7):
        f = facet_frame(j, ym, 0.0)
        w = 2 * _door_r(ym) * math.sin(math.pi / SEGS) * 0.9
        _box(bm, (w * 0.9, 0.24, 0.02), f @ Matrix.Translation((0, 0, 0.004)), 0, 0.006)
        _box(bm, (w * 0.9 - 0.05, 0.19, 0.012), f @ Matrix.Translation((0, 0, 0.014)), 1, 0.004)
    # door frame: a graphite gasket round the opening
    for j in (5, 6, 7):
        for y in (DOOR_Y0 + 0.0, DOOR_Y1):
            f = facet_frame(j, y, 0.0)
            w = 2 * _door_r(y) * math.sin(math.pi / SEGS)
            _box(bm, (w, 0.03, 0.018), f @ Matrix.Translation((0, 0.0, 0.004)), 0)
    for jc in (DOOR_J0, DOOR_J1):
        a = _ang(jc)
        ys = [y for y in _rows() if DOOR_Y0 - 0.001 <= y <= DOOR_Y1 + 0.001]
        for y0, y1 in zip(ys, ys[1:]):
            _pipe(bm, _pt(a, y0, _door_r(y0) + 0.002), _pt(a, y1, _door_r(y1) + 0.002), 0.016, 0, 8)
    # raised panels and a louvred vent, as on the game's pod
    for j in (2, 10):
        f = facet_frame(j, 1.12, 0.0)
        _box(bm, (0.3, 0.42, 0.016), f @ Matrix.Translation((0, 0, 0.006)), 3, 0.006)
    for j in (1, 11):
        f = facet_frame(j, 0.62, 0.0)
        _box(bm, (0.26, 0.16, 0.02), f @ Matrix.Translation((0, 0, 0.008)), 0, 0.005)
        for s in range(4):
            _box(bm, (0.22, 0.012, 0.008), f @ Matrix.Translation((0, -0.055 + s * 0.037, 0.02)), 2)
    # four thruster blocks round the shoulder (between facets, not over the door)
    for j in (1, 4, 8, 11):
        f = facet_frame(j, 1.8, 0.0)
        _box(bm, (0.2, 0.15, 0.1), f @ Matrix.Translation((0, 0, 0.035)), 0, 0.02)
        for sx in (-1, 1):
            _cyl(bm, 0.03, 0.05, f @ Matrix.Translation((sx * 0.11, 0, 0.045)) @ Matrix.Rotation(math.pi / 2, 4, 'Y'), 2, 10, 0.04)
        _cyl(bm, 0.03, 0.04, f @ Matrix.Translation((0, 0, 0.095)), 2, 10, 0.042)
    # handrails either side of the door
    for j, sx in ((4, 1), (8, -1)):
        f0 = facet_frame(j, 0.95, 0.06)
        f1 = facet_frame(j, 1.4, 0.06)
        _pipe(bm, f0.translation, f1.translation, 0.014, 2, 8)
        for f in (f0, f1):
            _pipe(bm, f.translation, f.translation - f.col[2].xyz * 0.06, 0.012, 2, 8)
    # docking collar ribs and the parachute cap's lugs
    for k in range(6):
        a = k / 6 * math.tau
        p = Vector((math.cos(a) * 0.37, math.sin(a) * 0.37, 2.14))
        _box(bm, (0.05, 0.03, 0.1), Matrix.Translation(p) @ Matrix.Rotation(a + math.pi / 2, 4, 'Z'), 2, 0.006)
    # three retro nozzles in the heat shield, between the legs
    for la in LEG_ANGLES:
        a = la + math.pi / 3 * 1.0
        p = Vector((-math.sin(a) * 0.6, math.cos(a) * 0.6, 0.075))
        _cyl(bm, 0.085, 0.07, Matrix.Translation(p), 0, 14, 0.06)
    return _new_obj("Details", bm, coll, root, [M["graphite"], M["glass"], M["steel"], M["shell"]])


def _build_cabin(coll, root, M, cradle=True):
    bm = bmesh.new()
    fr = (_door_r(DOOR_Y0) - WALL) * math.cos(math.pi / SEGS) - 0.004
    _cyl(bm, fr, 0.05, Matrix.Translation((0, 0, DOOR_Y0 - 0.02)), 0, SEGS * 2)
    for i in range(4):
        _box(bm, (0.7, 0.025, 0.008), Matrix.Translation(gd(0, DOOR_Y0 + 0.012, -0.2 + i * 0.13)), 3)
    if cradle:
        # the cradle at the back wall: pedestal, cushion, backrest, headrest, bolsters, harness
        _box(bm, (0.3, 0.26, 0.3), Matrix.Translation(gd(0, 0.57, 0.36)), 3, 0.03)
        _box(bm, (0.48, 0.38, 0.11), Matrix.Translation(gd(0, 0.78, 0.34)), 1, 0.04)
        _box(bm, (0.46, 0.1, 0.62), Matrix.Translation(gd(0, 1.13, 0.55)) @ Matrix.Rotation(math.radians(4), 4, 'X'), 1, 0.04)
        _box(bm, (0.3, 0.1, 0.15), Matrix.Translation(gd(0, 1.53, 0.53)) @ Matrix.Rotation(math.radians(8), 4, 'X'), 1, 0.04)
        for sx in (-1, 1):
            _box(bm, (0.08, 0.36, 0.15), Matrix.Translation(gd(sx * 0.27, 0.9, 0.39)), 1, 0.03)
            # harness straps hanging from the headrest, pushed aside
            _box(bm, (0.045, 0.014, 0.56), Matrix.Translation(gd(sx * 0.2, 1.1, 0.49)) @ Matrix.Rotation(math.radians(sx * 5), 4, 'Y'), 2, 0.004)
            _box(bm, (0.07, 0.03, 0.05), Matrix.Translation(gd(sx * 0.215, 0.83, 0.475)), 4, 0.008)
    # quilted wall pads
    for j in (1, 2, 10, 11):
        for y in (0.86, 1.28):
            f = facet_frame(j, y, -WALL - 0.03)
            _box(bm, (0.24, 0.34, 0.05), f, 2, 0.02)
    # a small instrument panel on the side wall: a dark screen, two amber tell-tales
    f = facet_frame(9, 1.2, -WALL - 0.04)
    _box(bm, (0.3, 0.24, 0.05), f, 3, 0.012)
    f = facet_frame(3, 1.2, -WALL - 0.04)
    _box(bm, (0.26, 0.3, 0.06), f, 3, 0.012)
    cabin = _new_obj("Cabin", bm, coll, root, [M["floor"], M["seat"], M["pad"], M["graphite"], M["steel"]])
    # warm lamp strip round the back half, under the shoulder
    bm = bmesh.new()
    for j in (0, 1, 2, 10, 11):
        f = facet_frame(j, 1.62, -WALL - 0.018)
        w = 2 * _door_r(1.62) * math.sin(math.pi / SEGS) * 0.7
        _box(bm, (w, 0.03, 0.02), f, 0, 0.005)
    lamps = _new_obj("CabinLamps", bm, coll, root, [M["lamp"]])
    lamps.visible_shadow = False
    ld = bpy.data.lights.new("CabinLight", 'POINT')
    ld.color = LAMP[:3]
    ld.energy = 14.0
    ld.shadow_soft_size = 0.12
    lo = bpy.data.objects.new("CabinLight", ld)
    coll.objects.link(lo)
    lo.parent = root
    lo.location = (0.0, 0.05, 1.55)
    return cabin, lamps, lo


def _leg_points(i, deploy, lift):
    """Hip, knee and foot of leg i in the root's frame. Feet sit `lift` metres under the origin
    plane when deployed (the root rides `lift` above the ground it stands on)."""
    a = LEG_ANGLES[i]
    out = Vector((-math.sin(a), math.cos(a), 0.0))
    up = Vector((0, 0, 1))
    hip = out * HIP[1] + up * HIP[0]
    foot_d = out * FOOT[1] + up * (FOOT[0] - lift)
    foot_f = out * 0.77 + up * 1.40             # folded: straight up the hull over the hip
    t = deploy * deploy * (3 - 2 * deploy)
    foot = foot_f.lerp(foot_d, t)
    # two-bone knee: upper 0.47 m, lower 0.30 m, bending outward
    l1, l2 = 0.47, 0.30
    d = foot - hip
    dist = max(min(d.length, l1 + l2 - 1e-3), abs(l1 - l2) + 1e-3)
    dn = d.normalized()
    x = (l1 * l1 - l2 * l2 + dist * dist) / (2 * dist)
    h = math.sqrt(max(l1 * l1 - x * x, 0.0))
    side = (out - dn * out.dot(dn))
    if side.length < 1e-4:
        side = up - dn * up.dot(dn)
    side.normalize()
    knee = hip + dn * x + side * h
    foot = hip + dn * dist
    return hip, knee, foot


def _strut_matrix(a, b):
    d = b - a
    m = d.to_track_quat('Z', 'Y').to_matrix().to_4x4()
    m.translation = a
    return m


def _build_legs(coll, root, M):
    parts = {}
    for i in range(3):
        a = LEG_ANGLES[i]
        yaw = Matrix.Rotation(a, 4, 'Z')
        # hip housing fixed on the hull (graphite: the pod has ONE orange band)
        bm = bmesh.new()
        f = Matrix.Translation(gd(0, 0.66, 0.84)) @ Matrix.Rotation(math.radians(8), 4, 'X')
        _box(bm, (0.3, 0.14, 0.26), f, 0, 0.025)
        _box(bm, (0.2, 0.06, 0.1), Matrix.Translation(gd(0, 0.5, 0.86)), 1, 0.01)
        hipo = _new_obj("LegHip%d" % i, bm, coll, root, [M["graphite"], M["steel"]])
        hipo.matrix_local = yaw
        # upper strut: unit length along +Z from its origin, with a slimmer shock rod beside it
        bm = bmesh.new()
        _cyl(bm, 0.055, 1.0, Matrix.Translation((0, 0, 0.5)), 0, 14)
        _cyl(bm, 0.03, 0.8, Matrix.Translation((0, -0.07, 0.42)), 1, 10)
        up = _new_obj("LegUpper%d" % i, bm, coll, root, [M["graphite"], M["steel"]])
        bm = bmesh.new()
        _cyl(bm, 0.042, 1.0, Matrix.Translation((0, 0, 0.5)), 1, 12)
        lo = _new_obj("LegLower%d" % i, bm, coll, root, [M["graphite"], M["steel"]])
        bm = bmesh.new()
        _box(bm, (0.15, 0.15, 0.13), Matrix.Identity(4), 0, 0.03)
        kn = _new_obj("LegKnee%d" % i, bm, coll, root, [M["graphite"], M["steel"]])
        bm = bmesh.new()
        _cyl(bm, 0.2, 0.05, Matrix.Translation((0, 0, -0.01)), 0, 18)
        _cyl(bm, 0.17, 0.035, Matrix.Translation((0, 0, -0.052)), 2, 18)
        _cyl(bm, 0.06, 0.06, Matrix.Translation((0, 0, 0.03)), 1, 10)
        pad = _new_obj("LegPad%d" % i, bm, coll, root, [M["graphite"], M["steel"], M["rubber"]])
        for o in (up, lo, kn, pad):
            o.rotation_mode = 'QUATERNION'
        parts[i] = (up, lo, kn, pad)
    return parts


def pose_legs(root, deploy=1.0, lift=0.0, frame=None):
    """Pose the three legs. deploy 0 folded .. 1 down. lift: how far the root's origin rides above
    the ground the feet stand on (0 = the game's stance, heat shield 5 cm off the ground; about
    0.45 = hanging free in flight; touchdown compresses toward 0.1 and rests near 0.2).
    With `frame`, keyframes are inserted."""
    for i in range(3):
        up, lo, kn, pad = (bpy.data.objects[n] for n in root["legs"][i])
        hip, knee, foot = _leg_points(i, deploy, lift)
        for o, a, b in ((up, hip, knee), (lo, knee, foot)):
            m = _strut_matrix(a, b)
            o.location = a
            o.rotation_quaternion = m.to_quaternion()
            o.scale = (1, 1, (b - a).length)
        kn.location = knee
        kn.rotation_quaternion = _strut_matrix(hip, knee).to_quaternion()
        pad.location = foot + Vector((0, 0, 0.07 - FOOT[0])) + Vector((0, 0, FOOT[0]))
        # pad flat on the ground when down, flat on the hull when folded
        a = LEG_ANGLES[i]
        tilt = (1.0 - deploy) * math.radians(80)
        q = Matrix.Rotation(a, 4, 'Z') @ Matrix.Rotation(-tilt, 4, 'X')
        pad.rotation_quaternion = q.to_quaternion()
        if frame is not None:
            for o in (up, lo, kn, pad):
                o.keyframe_insert("location", frame=frame)
                o.keyframe_insert("rotation_quaternion", frame=frame)
                o.keyframe_insert("scale", frame=frame)
    root["leg_deploy"] = deploy
    root["leg_lift"] = lift


def set_hatch(root, t, frame=None):
    """t 0 shut .. 1 open (the door swings down on its bottom edge into a ramp)."""
    h = bpy.data.objects[root["hatch"]]
    h.rotation_euler = (HATCH_OPEN_ANGLE * t, 0.0, 0.0)
    if frame is not None:
        h.keyframe_insert("rotation_euler", frame=frame)
    root["hatch_open"] = t


def build_pod(collection=None, hatch_open=0.0, legs=1.0, lift=0.0, cradle=True, name="Pod"):
    """Build the pod and return its root (an empty at the game's origin). See the module text."""
    coll = collection or bpy.context.scene.collection
    M = materials()
    root = bpy.data.objects.new(name, None)
    root.empty_display_size = 0.3
    coll.objects.link(root)
    body = _build_body(coll, root, M)
    hatch, trim = _build_hatch(coll, root, M)
    det = _build_details(coll, root, M)
    cabin, lamps, light = _build_cabin(coll, root, M, cradle)
    lg = _build_legs(coll, root, M)
    root["hatch"] = hatch.name
    root["body"] = body.name
    root["cabin_light"] = light.name
    root["legs"] = [[o.name for o in lg[i]] for i in range(3)]
    set_hatch(root, hatch_open)
    pose_legs(root, legs, lift)
    return root


# --- extras the shots share ----------------------------------------------------------------
def build_drogue(collection=None, radius=1.9, lines=3.4, name="Drogue"):
    """A drogue chute: a ribbed cream canopy with a vent, lines to one point. The root's origin is
    the attach point (put it on the pod's parachute cap, z = 2.26)."""
    coll = collection or bpy.context.scene.collection
    root = bpy.data.objects.new(name, None)
    coll.objects.link(root)
    gores = 16
    bm = bmesh.new()
    rings = 7
    vs = []
    for k in range(rings + 1):
        t = k / rings
        ph = math.radians(8 + 82 * t)          # from the vent to the skirt
        row = []
        for g in range(gores * 2):
            a = g / (gores * 2) * math.tau
            puff = 1.0 + (0.045 * math.sin(ph) if g % 2 else 0.0)
            r = radius * math.sin(ph) * puff
            z = lines + radius * 0.75 * (math.cos(ph)) * (puff if g % 2 else 1.0)
            row.append(bm.verts.new((math.cos(a) * r, math.sin(a) * r, z)))
        vs.append(row)
    n = gores * 2
    for k in range(rings):
        for g in range(n):
            f = bm.faces.new((vs[k][g], vs[k][(g + 1) % n], vs[k + 1][(g + 1) % n], vs[k + 1][g]))
            f.material_index = 1 if ((g // 2) % 4 == 0) else 0
            f.smooth = True
    cloth = mat_plain("pod_chute", srgb("#d6cdb8"), 0.9)
    cloth2 = mat_plain("pod_chute_grey", srgb("#b9ad96"), 0.9)
    for m in (cloth, cloth2):
        b = m.node_tree.nodes["Principled BSDF"]
        b.inputs["Subsurface Weight"].default_value = 0.0
        b.inputs["Transmission Weight"].default_value = 0.0
    can = _new_obj(name + "Canopy", bm, coll, root, [cloth, cloth2])
    md = can.modifiers.new("t", 'SOLIDIFY')
    md.thickness = 0.01
    bm = bmesh.new()
    for g in range(gores):
        a = (g * 2) / (gores * 2) * math.tau
        ph = math.radians(90)
        p = Vector((math.cos(a) * radius, math.sin(a) * radius, lines))
        _pipe(bm, (0, 0, 0.0), p, 0.006, 0, 4)
    _new_obj(name + "Lines", bm, coll, root, [mat_plain("pod_line", srgb("#b8a98c"), 0.8)])
    return root


def build_flame(collection=None, length=1.6, radius=0.16, name="Retro"):
    """One retro flame pointing down -Z from its origin: white core, orange edge (emission, no
    volume, cheap). Scale Z to throttle. Returns the object; put three under the pod with
    retro_points()."""
    coll = collection or bpy.context.scene.collection
    bm = bmesh.new()
    rings = 10
    prev = None
    for k in range(rings + 1):
        t = k / rings
        r = radius * (0.55 + 1.2 * t) * (1.0 - t) ** 0.6 + 0.002
        row = [bm.verts.new((math.cos(g / 12 * math.tau) * r, math.sin(g / 12 * math.tau) * r, -length * t)) for g in range(12)]
        if prev:
            for g in range(12):
                f = bm.faces.new((prev[g], prev[(g + 1) % 12], row[(g + 1) % 12], row[g]))
                f.smooth = True
        prev = row
    m, new = _mat("pod_flame")
    if new:
        m.use_nodes = True
        nt = m.node_tree
        N, L = nt.nodes, nt.links
        for nn in list(N):
            N.remove(nn)
        out = N.new("ShaderNodeOutputMaterial")
        tc = N.new("ShaderNodeTexCoord")
        sep = N.new("ShaderNodeSeparateXYZ")
        L.new(tc.outputs["Object"], sep.inputs[0])
        mr = N.new("ShaderNodeMapRange")
        mr.inputs["From Min"].default_value = 0.0
        mr.inputs["From Max"].default_value = -length
        L.new(sep.outputs["Z"], mr.inputs["Value"])
        lw = N.new("ShaderNodeLayerWeight")
        lw.inputs["Blend"].default_value = 0.35
        ramp = N.new("ShaderNodeValToRGB")
        ramp.color_ramp.elements[0].color = (1.0, 0.86, 0.62, 1)
        ramp.color_ramp.elements[1].color = (1.0, 0.32, 0.06, 1)
        L.new(mr.outputs["Result"], ramp.inputs["Fac"])
        em = N.new("ShaderNodeEmission")
        em.name = "Emission"
        em.inputs["Strength"].default_value = 7.0
        L.new(ramp.outputs["Color"], em.inputs["Color"])
        tr = N.new("ShaderNodeBsdfTransparent")
        # alpha: solid at the nozzle and facing, fading to the tip and the rim
        a1 = N.new("ShaderNodeMath")
        a1.operation = 'SUBTRACT'
        a1.inputs[0].default_value = 1.0
        L.new(mr.outputs["Result"], a1.inputs[1])
        a2 = N.new("ShaderNodeMath")
        a2.operation = 'MULTIPLY'
        L.new(a1.outputs[0], a2.inputs[0])
        L.new(lw.outputs["Facing"], a2.inputs[1])
        a3 = N.new("ShaderNodeMath")
        a3.operation = 'MULTIPLY'
        a3.inputs[1].default_value = 1.6
        a3.use_clamp = True
        L.new(a2.outputs[0], a3.inputs[0])
        inv = N.new("ShaderNodeMath")
        inv.operation = 'SUBTRACT'
        inv.inputs[0].default_value = 1.0
        inv.use_clamp = True
        L.new(lw.outputs["Facing"], inv.inputs[1])
        a4 = N.new("ShaderNodeMath")
        a4.operation = 'MULTIPLY'
        L.new(a1.outputs[0], a4.inputs[0])
        L.new(inv.outputs[0], a4.inputs[1])
        mix = N.new("ShaderNodeMixShader")
        L.new(a4.outputs[0], mix.inputs["Fac"])
        L.new(tr.outputs[0], mix.inputs[1])
        L.new(em.outputs[0], mix.inputs[2])
        L.new(mix.outputs[0], out.inputs["Surface"])
    ob = _new_obj(name, bm, coll, None, [m])
    ob.visible_shadow = False
    return ob


def retro_points():
    """Where the three retro nozzles are, in the root's frame (flames point down -Z)."""
    out = []
    for la in LEG_ANGLES:
        a = la + math.pi / 3
        out.append(Vector((-math.sin(a) * 0.6, math.cos(a) * 0.6, 0.04)))
    return out


# --- turnaround -----------------------------------------------------------------------------
def _turnaround(out_path):
    from PIL import Image
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'
    sc.cycles.samples = 48
    sc.cycles.use_denoising = True
    sc.render.threads_mode = 'FIXED'
    sc.render.threads = 1
    sc.render.resolution_x, sc.render.resolution_y = 480, 480
    sc.view_settings.view_transform = 'AgX'
    w = bpy.data.worlds.new("w")
    sc.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.30, 0.36, 0.46, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.7
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", 'SUN'))
    sun.data.energy = 3.5
    sun.data.color = (1.0, 0.78, 0.55)
    sun.data.angle = math.radians(3)
    sun.rotation_euler = (math.radians(68), 0, math.radians(-40))
    sc.collection.objects.link(sun)
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=30)
    g = _new_obj("ground", bm, sc.collection, None, [mat_plain("g", srgb("#4a4440"), 0.6)])
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.lens = 50
    sc.collection.objects.link(cam)
    sc.camera = cam
    views = [("closed", 0.0, 1.0, 0.0, -35, 8), ("open", 1.0, 1.0, 0.0, -25, 8), ("side", 0.5, 1.0, 0.25, -90, 5),
             ("back", 0.0, 1.0, 0.0, 150, 14), ("folded", 0.0, 0.0, 0.9, 30, -12), ("inside", 1.0, 1.0, 0.0, 0, 6)]
    pod = build_pod()
    tiles = []
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    only = sys.argv[sys.argv.index("--views") + 1].split(",") if "--views" in sys.argv else None
    for name, hatch, legs, lift, az, el in views:
        if only and name not in only:
            continue
        set_hatch(pod, hatch)
        pose_legs(pod, legs, lift)
        pod.location.z = lift
        dist = 3.2 if name == "inside" else 6.4
        a, e = math.radians(az), math.radians(el)
        tgt = Vector((0, 0, 1.05 + lift))
        cam.location = tgt + Vector((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e))) * dist
        cam.rotation_euler = (tgt - cam.location).to_track_quat('-Z', 'Y').to_euler()
        g.hide_render = name == "folded"
        p = out_path.replace(".jpg", "_%s.png" % name)
        sc.render.filepath = p
        bpy.ops.render.render(write_still=True)
        tiles.append(Image.open(p).convert("RGB"))
    if only:
        return
    sheet = Image.new("RGB", (480 * 3, 480 * 2))
    for k, t in enumerate(tiles):
        sheet.paste(t, ((k % 3) * 480, (k // 3) * 480))
    sheet.save(out_path, quality=90)
    print("wrote", out_path)


if __name__ == "__main__":
    _turnaround(sys.argv[sys.argv.index("--out") + 1] if "--out" in sys.argv else "/tmp/gf2/ground/pod_turn.jpg")
