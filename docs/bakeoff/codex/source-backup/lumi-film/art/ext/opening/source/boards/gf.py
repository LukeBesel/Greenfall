"""Greenfall opening boards: shared blocking kit (Blender 5 as a Python module, Cycles CPU).
Original work for Greenfall. Units: metres, Z up. Lumi (aurora.glb) faces +Y."""
import bpy, bmesh, math, os, random
import numpy as np
from mathutils import Vector, Matrix, Euler
from PIL import Image, ImageFilter

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "../../../../.."))
OUT = REPO + "/art/ext/opening/boards"
SCR = "/tmp/gf/boards"
SMALL = os.environ.get("GF_SMALL", "0") == "1"
W, H = (480, 270) if SMALL else (960, 540)
SAMPLES = 20 if SMALL else int(os.environ.get("GF_SAMPLES", "48"))


_mats = {}


def hexc(h, a=1.0):
    h = h.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(((v / 12.92) if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4) for v in c) + (a,)


# ---------------------------------------------------------------- scene / nodes
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _mats.clear()
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'
    sc.cycles.device = 'CPU'
    sc.render.threads_mode = 'FIXED'
    sc.render.threads = 1
    sc.cycles.samples = SAMPLES
    sc.cycles.use_adaptive_sampling = True
    sc.cycles.adaptive_threshold = 0.05
    sc.cycles.use_denoising = True
    sc.cycles.max_bounces = 4
    sc.cycles.diffuse_bounces = 2
    sc.cycles.glossy_bounces = 3
    sc.cycles.transparent_max_bounces = 6
    sc.cycles.volume_bounces = 0
    sc.cycles.caustics_reflective = False
    sc.cycles.caustics_refractive = False
    sc.cycles.sample_clamp_indirect = 4.0
    sc.render.resolution_x, sc.render.resolution_y = W, H
    sc.render.resolution_percentage = 100
    sc.render.image_settings.file_format = 'PNG'
    sc.view_settings.view_transform = 'AgX'
    try:
        sc.view_settings.look = 'AgX - Medium High Contrast'
    except Exception:
        pass
    w = bpy.data.worlds.new("world")
    sc.world = w
    try:
        w.use_nodes = True
    except Exception:
        pass
    return sc


class NT:
    """Tiny node-building helper."""
    def __init__(self, tree, clear=True):
        self.t = tree
        if clear:
            tree.nodes.clear()

    def node(self, typ, props=None, ins=None):
        n = self.t.nodes.new(typ)
        for k, v in (props or {}).items():
            setattr(n, k, v)
        for k, v in (ins or {}).items():
            self.set(n, k, v)
        return n

    def set(self, n, key, v):
        s = n.inputs[key]
        if isinstance(v, bpy.types.NodeSocket):
            self.t.links.new(v, s)
        else:
            s.default_value = v

    def math(self, op, a, b=None, c=None, clamp=False):
        ins = {0: a}
        if b is not None: ins[1] = b
        if c is not None: ins[2] = c
        return self.node('ShaderNodeMath', {'operation': op, 'use_clamp': clamp}, ins).outputs[0]

    def vmath(self, op, a, b=None, out=0):
        ins = {0: a}
        if b is not None: ins[1] = b
        return self.node('ShaderNodeVectorMath', {'operation': op}, ins).outputs[out]

    def mix(self, f, a, b):
        return self.node('ShaderNodeMix', {'data_type': 'RGBA'}, {0: f, 6: a, 7: b}).outputs[2]

    def ramp(self, f, stops, interp='LINEAR'):
        n = self.node('ShaderNodeValToRGB', None, {0: f})
        cr = n.color_ramp
        cr.interpolation = interp
        while len(cr.elements) < len(stops):
            cr.elements.new(0.5)
        for e, (p, c) in zip(cr.elements, stops):
            e.position = p
            e.color = c if isinstance(c, tuple) else (c, c, c, 1)
        return n.outputs[0]

    def noise(self, vec=None, scale=5.0, detail=4.0, rough=0.55, out=0):
        ins = {'Scale': scale, 'Detail': detail, 'Roughness': rough}
        if vec is not None: ins['Vector'] = vec
        return self.node('ShaderNodeTexNoise', None, ins).outputs[out]

    def coord(self, name='Object'):
        return self.node('ShaderNodeTexCoord').outputs[name]


def new_mat(name):
    m = bpy.data.materials.new(name)
    try:
        m.use_nodes = True
    except Exception:
        pass
    return m, NT(m.node_tree)


def pbr(nt, **ins):
    b = nt.node('ShaderNodeBsdfPrincipled', None, ins)
    o = nt.node('ShaderNodeOutputMaterial')
    nt.t.links.new(b.outputs[0], o.inputs[0])
    return b


def mat(col, rough=0.7, metal=0.0, emit=None, estr=0.0, name=None):
    key = (col, rough, metal, emit, estr)
    if key in _mats and _mats[key].name in bpy.data.materials:
        return _mats[key]
    m, nt = new_mat(name or ("m_" + col))
    ins = {'Base Color': hexc(col), 'Roughness': rough, 'Metallic': metal}
    if emit:
        ins['Emission Color'] = hexc(emit); ins['Emission Strength'] = estr
    pbr(nt, **ins)
    _mats[key] = m
    return m


def emit_mat(col, strength, name="emit"):
    m, nt = new_mat(name)
    e = nt.node('ShaderNodeEmission', None, {'Color': hexc(col), 'Strength': strength})
    o = nt.node('ShaderNodeOutputMaterial')
    nt.t.links.new(e.outputs[0], o.inputs[0])
    return m


class Batch:
    """Collect many primitives into one mesh per material (fast, few objects)."""
    def __init__(self):
        self.bm = {}

    def _bm(self, m):
        if m not in self.bm:
            self.bm[m] = bmesh.new()
        return self.bm[m]

    def box(self, m, size, loc, rot=(0, 0, 0)):
        M = Matrix.Translation(loc) @ Euler(rot).to_matrix().to_4x4() @ Matrix.Diagonal((*size, 1))
        bmesh.ops.create_cube(self._bm(m), size=1.0, matrix=M)

    def cyl(self, m, r, h, loc, rot=(0, 0, 0), r2=None, seg=16):
        M = Matrix.Translation(loc) @ Euler(rot).to_matrix().to_4x4()
        bmesh.ops.create_cone(self._bm(m), cap_ends=True, segments=seg, radius1=r, radius2=r if r2 is None else r2, depth=h, matrix=M)

    def ball(self, m, size, loc, rot=(0, 0, 0)):
        M = Matrix.Translation(loc) @ Euler(rot).to_matrix().to_4x4() @ Matrix.Diagonal((*size, 1))
        bmesh.ops.create_icosphere(self._bm(m), subdivisions=2, radius=1.0, matrix=M)

    def roof(self, m, w, d, h, loc, yaw, hip=0.35):
        M = Matrix.Translation(loc) @ Euler((0, 0, yaw)).to_matrix().to_4x4() @ Matrix.Diagonal((w, d, 1, 1)) @ Euler((0, 0, math.pi / 4)).to_matrix().to_4x4()
        bmesh.ops.create_cone(self._bm(m), cap_ends=True, segments=4, radius1=0.7071, radius2=0.7071 * hip, depth=h, matrix=M)

    def finish(self, name="batch", parent=None, smooth=False):
        objs = []
        for m, bm in self.bm.items():
            me = bpy.data.meshes.new(name)
            bm.to_mesh(me); bm.free()
            me.materials.append(m)
            if smooth:
                for p in me.polygons: p.use_smooth = True
            o = bpy.data.objects.new(name, me)
            bpy.context.scene.collection.objects.link(o)
            if parent: o.parent = parent
            objs.append(o)
        self.bm = {}
        return objs


def empty(name, loc=(0, 0, 0), rot=(0, 0, 0), scale=1.0):
    e = bpy.data.objects.new(name, None)
    e.location = loc; e.rotation_euler = rot; e.scale = (scale,) * 3
    bpy.context.scene.collection.objects.link(e)
    return e


def import_glb(rel, name):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=REPO + "/" + rel)
    new = set(bpy.data.objects) - before
    root = empty(name)
    for o in new:
        if o.parent is None:
            o.parent = root
    return root


def camera(loc, target, lens=35.0, roll=0.0):
    sc = bpy.context.scene
    cam = sc.camera
    if cam is None:
        cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
        sc.collection.objects.link(cam); sc.camera = cam
    cam.data.sensor_width = 36.0
    cam.data.lens = lens
    cam.data.clip_start = 0.05; cam.data.clip_end = 1e6
    cam.location = loc
    d = Vector(target) - Vector(loc)
    q = d.to_track_quat('-Z', 'Y')
    cam.rotation_euler = (q.to_matrix().to_4x4() @ Matrix.Rotation(roll, 4, 'Z')).to_euler()
    return cam


def sun_lamp(direction_to_sun, strength, col="#ffb070", angle=2.0):
    d = bpy.data.lights.new("sun", 'SUN')
    d.energy = strength; d.color = hexc(col)[:3]; d.angle = math.radians(angle)
    o = bpy.data.objects.new("sun", d)
    o.rotation_euler = Vector(direction_to_sun).normalized().to_track_quat('Z', 'Y').to_euler()
    bpy.context.scene.collection.objects.link(o)
    return o


def point(loc, col, watts, radius=0.1):
    d = bpy.data.lights.new("pt", 'POINT')
    d.energy = watts; d.color = hexc(col)[:3]; d.shadow_soft_size = radius
    o = bpy.data.objects.new("pt", d); o.location = loc
    bpy.context.scene.collection.objects.link(o)
    return o


def sun_dir(az_deg, el_deg):
    """az measured from +Y towards -X (so az=50 is front-left when looking down +Y)."""
    a, e = math.radians(az_deg), math.radians(el_deg)
    return Vector((-math.sin(a) * math.cos(e), math.cos(a) * math.cos(e), math.sin(e)))


# ---------------------------------------------------------------- skies
def dusk_sky(sd, strength=1.0, clouds=0.75, disc=True):
    """Warm low-sun sky: bright warm horizon band, cool zenith, broken cloud lit gold near the sun."""
    nt = NT(bpy.context.scene.world.node_tree)
    d = nt.coord('Generated')
    d = nt.vmath('NORMALIZE', d)
    sep = nt.node('ShaderNodeSeparateXYZ', None, {0: d})
    z = nt.math('MAXIMUM', sep.outputs[2], 0.0)
    hz = nt.math('POWER', nt.math('SUBTRACT', 1.0, z, clamp=True), 5.0)
    sdot = nt.math('MAXIMUM', nt.vmath('DOT_PRODUCT', d, tuple(sd), out=1), 0.0)
    near = nt.math('POWER', sdot, 6.0)
    glow = nt.math('POWER', sdot, 60.0)
    zen = hexc("#7f8ea6"); hor = hexc("#cda287"); gold = hexc("#ffc27a")
    base = nt.mix(hz, tuple(v * 0.9 for v in zen[:3]) + (1,), tuple(v * 1.25 for v in hor[:3]) + (1,))
    base = nt.mix(nt.math('MULTIPLY', near, 0.7), base, tuple(v * 2.2 for v in gold[:3]) + (1,))
    # broken cloud: project direction onto a flat ceiling
    inv = nt.math('DIVIDE', 1.0, nt.math('ADD', z, 0.12))
    cv = nt.node('ShaderNodeCombineXYZ', None, {0: nt.math('MULTIPLY', sep.outputs[0], inv), 1: nt.math('MULTIPLY', sep.outputs[1], inv), 2: 0.0}).outputs[0]
    n = nt.noise(cv, scale=1.3, detail=5.0, rough=0.6)
    cm = nt.ramp(n, [(0.47, 0.0), (0.62, 1.0)])
    cm = nt.math('MULTIPLY', cm, clouds)
    ccol = nt.mix(nt.math('POWER', sdot, 2.5), hexc("#465068"), tuple(v * 1.6 for v in hexc("#f0b07a")[:3]) + (1,))
    ccol = nt.mix(nt.math('MULTIPLY', hz, 0.6), ccol, tuple(v * 1.0 for v in hor[:3]) + (1,))
    col = nt.mix(cm, base, ccol)
    if disc:
        dsk = nt.math('MULTIPLY', nt.math('POWER', sdot, 2500.0), 30.0)
        dsk = nt.math('ADD', dsk, nt.math('MULTIPLY', glow, 1.6))
        dsk = nt.math('MULTIPLY', dsk, nt.math('SUBTRACT', 1.0, nt.math('MULTIPLY', cm, 0.8)))
        col = nt.node('ShaderNodeMix', {'data_type': 'RGBA', 'blend_type': 'ADD'}, {0: dsk, 6: col, 7: hexc("#ffcf96")}).outputs[2]
    bg = nt.node('ShaderNodeBackground', None, {'Color': col, 'Strength': strength})
    o = nt.node('ShaderNodeOutputWorld')
    nt.t.links.new(bg.outputs[0], o.inputs[0])


def space_sky(star=1.0, ambient=0.0015):
    nt = NT(bpy.context.scene.world.node_tree)
    d = nt.coord('Generated')
    v = nt.node('ShaderNodeTexVoronoi', {'feature': 'F1'}, {'Vector': d, 'Scale': 140.0})
    s = nt.ramp(v.outputs['Distance'], [(0.0, 1.0), (0.035, 0.0)])
    tw = nt.noise(d, scale=40.0, detail=0.0)
    s = nt.math('MULTIPLY', s, nt.ramp(tw, [(0.45, 0.0), (0.7, 1.0)]))
    s = nt.math('ADD', nt.math('MULTIPLY', s, star * 0.35), ambient)
    bg = nt.node('ShaderNodeBackground', None, {'Color': hexc("#c8d0e0"), 'Strength': s})
    o = nt.node('ShaderNodeOutputWorld')
    nt.t.links.new(bg.outputs[0], o.inputs[0])


def flat_sky(col, strength):
    nt = NT(bpy.context.scene.world.node_tree)
    bg = nt.node('ShaderNodeBackground', None, {'Color': hexc(col), 'Strength': strength})
    o = nt.node('ShaderNodeOutputWorld')
    nt.t.links.new(bg.outputs[0], o.inputs[0])


# ---------------------------------------------------------------- hero props
def _eye_mat(strength):
    """Glossy black visor with two cyan crescent eyes, drawn in the visor's object space (blocking of the game's face shader)."""
    m, nt = new_mat("face_eyes")
    sep = nt.node('ShaderNodeSeparateXYZ', None, {0: nt.coord('Object')})
    ax = nt.math('ABSOLUTE', sep.outputs[0]); z = sep.outputs[2]
    def disc(cx, cz, r, soft=0.008):
        d = nt.math('SQRT', nt.math('ADD', nt.math('POWER', nt.math('SUBTRACT', ax, cx), 2.0), nt.math('POWER', nt.math('SUBTRACT', z, cz), 2.0)))
        return nt.ramp(d, [(max(r - soft, 0.0), 1.0), (r, 0.0)])
    eye = nt.math('MULTIPLY', disc(0.14, 0.0, 0.078), nt.math('SUBTRACT', 1.0, disc(0.118, 0.024, 0.055), clamp=True))
    eye = nt.math('ADD', eye, nt.math('MULTIPLY', disc(0.14, 0.0, 0.115, 0.04), 0.05))
    pbr(nt, **{'Base Color': hexc("#0a0b0d"), 'Roughness': 0.12, 'Emission Color': hexc("#3fd6e6"),
               'Emission Strength': nt.math('MULTIPLY', eye, 3.2 * strength)})
    return m


def lumi(loc=(0, 0, 0), yaw=0.0, glow=True, eyes=1.0, lights=1.0):
    """Import the in-game Lumi (AURORA) and dress it for a blocking render: warm white shell, graphite,
    one orange band, cyan eyes / ear rings / hover glow. yaw=0 faces +Y. Origin at the hover base."""
    root = import_glb("art/models/aurora/aurora.glb", "lumi")
    root.location = loc; root.rotation_euler = (0, 0, yaw)
    shell, graph, steel = mat("#d9d2c4", 0.45), mat("#2b2d30", 0.45, 0.3), mat("#8b8a86", 0.35, 0.8)
    orange = mat("#d9772b", 0.45); amber = mat("#d99a2b", 0.45)
    cy = mat("#0d3338", 0.35, 0.0, "#3fd6e6", 3.0 * lights, name="lumi_cyan") if lights > 0 else graph
    table = {"paint": shell, "plate": shell, "claw": mat("#b9b3a8", 0.5), "trim": graph, "dark": graph, "cable": graph,
             "fin": graph, "steel": steel, "latch": orange, "accent": orange, "lamp_accent": orange, "paddle": amber,
             "paddle_edge": amber, "glow": cy, "glow_soft": cy, "thruster": cy, "thruster_core": cy,
             "screen": mat("#0a0b0d", 0.15), "face": _eye_mat(eyes)}
    for o in root.children_recursive:
        if o.type != 'MESH':
            continue
        if o.name.split(".")[0] in ("finger", "finger_tip"):     # instanced by the game at run time
            o.hide_render = True
            continue
        for sl in o.material_slots:
            k = sl.material.name.split(".")[0] if sl.material else ""
            if k in table:
                sl.material = table[k]
    if glow:
        point((loc[0], loc[1], loc[2] + 0.02), "#3fd6e6", 5.0 * lights, 0.2)
    return root


def pod(loc=(0, 0, 0), rot=(0, 0, 0), legs=True, hatch_open=False, chute=False, thrust=0.0, heat=0.0):
    """Landing pod: rounded capsule, warm white, graphite shield, ONE orange band. Hatch on local +Y.
    Origin = ground contact (legs) / shield centre. About 2.7 m wide, 3.5 m tall on its legs."""
    root = empty("pod", loc, rot)
    shell, graph, orange = mat("#d9d2c4", 0.45), mat("#2b2d30", 0.5, 0.3), mat("#d9772b", 0.5)
    z0 = 0.75 if legs else 0.0
    b = Batch()
    b.cyl(graph, 1.36, 0.28, (0, 0, z0 + 0.14), r2=1.05, seg=32)           # heat shield (flipped below)
    b.cyl(shell, 1.3, 1.5, (0, 0, z0 + 0.28 + 0.75), seg=32)                # body
    b.cyl(orange, 1.315, 0.24, (0, 0, z0 + 1.35), seg=32)                  # the one band
    b.cyl(shell, 1.3, 0.75, (0, 0, z0 + 1.78 + 0.375), r2=0.72, seg=32)    # shoulder
    b.cyl(graph, 0.72, 0.22, (0, 0, z0 + 2.53 + 0.11), r2=0.6, seg=32)     # docking collar
    b.box(graph, (0.95, 0.12, 1.25), (0, 1.27, z0 + 1.02))                 # hatch aperture (dark)
    b.box(graph, (0.5, 0.06, 0.3), (0.95, -0.02, z0 + 1.2), (0, 0, 0))
    for a in (30, 150, 270):                                               # windows / RCS blocks
        r = math.radians(a)
        b.box(graph, (0.34, 0.1, 0.22), (math.cos(r) * 1.29, math.sin(r) * 1.29, z0 + 1.0), (0, 0, r + math.pi / 2))
    if legs:
        for a in (90 + 60, 90 + 180, 90 + 300):
            r = math.radians(a)
            cx, cy = math.cos(r), math.sin(r)
            b.cyl(graph, 0.07, 1.25, (cx * 1.45, cy * 1.45, 0.52), (0, math.radians(-38), r), seg=10)
            b.cyl(graph, 0.26, 0.08, (cx * 1.85, cy * 1.85, 0.04), seg=14)
    if hatch_open:
        b.box(shell, (1.0, 1.7, 0.08), (0, 2.05, z0 * 0.5 + 0.02), (math.radians(-24), 0, 0))   # ramp
        b.box(shell, (0.1, 0.95, 1.3), (-0.62, 1.75, z0 + 1.02), (0, 0, math.radians(8)))     # swung door
    if chute:
        cm = mat("#d9d2c4", 0.8)
        bmc = bmesh.new()
        bmesh.ops.create_uvsphere(bmc, u_segments=24, v_segments=12, radius=4.2, matrix=Matrix.Translation((0, 0, 13.5)) @ Matrix.Diagonal((1, 1, 0.6, 1)))
        bmesh.ops.delete(bmc, geom=[v for v in bmc.verts if v.co.z < 13.4], context='VERTS')
        me = bpy.data.meshes.new("chute"); bmc.to_mesh(me); bmc.free(); me.materials.append(cm)
        o = bpy.data.objects.new("chute", me); bpy.context.scene.collection.objects.link(o); o.parent = root
        for a in range(0, 360, 60):
            r = math.radians(a)
            p0 = Vector((math.cos(r) * 4.1, math.sin(r) * 4.1, 13.5)); p1 = Vector((0, 0, z0 + 2.7))
            mid = (p0 + p1) / 2; dv = p0 - p1
            b.cyl(graph, 0.03, dv.length, mid, dv.to_track_quat('Z', 'Y').to_euler(), seg=5)
    if thrust > 0:
        fm, nt = new_mat("flame")
        g = nt.node('ShaderNodeTexGradient', None, {'Vector': nt.coord('Generated')})
        e = nt.node('ShaderNodeEmission', None, {'Color': nt.ramp(nt.coord('Generated'), [(0.0, hexc("#ff8a3a")), (1.0, hexc("#fff0d0"))]), 'Strength': 14.0 * thrust})
        o = nt.node('ShaderNodeOutputMaterial'); nt.t.links.new(e.outputs[0], o.inputs[0])
        for a in (0, 120, 240):
            r = math.radians(a)
            b.cyl(fm, 0.02, 1.3 * thrust, (math.cos(r) * 0.6, math.sin(r) * 0.6, z0 - 0.65 * thrust), r2=0.2, seg=10)
        p = point((0, 0, z0 - 1.2), "#ffb070", 900 * thrust, 0.5); p.parent = root
    if heat > 0:
        hm, nt = new_mat("heat")
        lw = nt.node('ShaderNodeLayerWeight', None, {'Blend': 0.35})
        f = nt.math('MULTIPLY', nt.math('SUBTRACT', 1.0, lw.outputs['Facing']), 1.0)
        e = nt.node('ShaderNodeEmission', None, {'Color': nt.ramp(f, [(0.0, hexc("#ff6a1e")), (1.0, hexc("#ffe2b0"))]), 'Strength': 1.8 * heat})
        t = nt.node('ShaderNodeBsdfTransparent')
        mx = nt.node('ShaderNodeMixShader', None, {0: nt.math('MULTIPLY', f, 0.85)})
        nt.t.links.new(t.outputs[0], mx.inputs[1]); nt.t.links.new(e.outputs[0], mx.inputs[2])
        o = nt.node('ShaderNodeOutputMaterial'); nt.t.links.new(mx.outputs[0], o.inputs[0])
        b.ball(hm, (1.75, 1.75, 0.95), (0, 0, z0 - 0.1))
        p = point((0, 0, z0 - 1.6), "#ff7a2a", 900 * heat, 0.8); p.parent = root
    for o in b.finish("pod", root):
        pass
    return root


def ark(loc=(0, 0, 0), rot=(0, 0, 0), scale=1.0):
    """The ark (nose towards local +Y, keel towards -Z), dressed for blocking: worn warm white, graphite,
    one orange band, a few small warm running lights. Nothing on it is cyan: cyan is Lumi's alone."""
    root = import_glb("art/models/ship/ark.glb", "ark")
    root.location = loc; root.rotation_euler = rot; root.scale = (scale,) * 3
    graph = mat("#2b2d30", 0.5, 0.3)
    table = {"paint": mat("#b9b2a5", 0.55), "panel": mat("#8f8b84", 0.55, 0.2), "steel": mat("#77756f", 0.4, 0.7),
             "dark": graph, "trim": graph, "accent": mat("#d9772b", 0.5), "thruster": graph,
             "glass": mat("#15191d", 0.12), "vault_glass": mat("#1d2420", 0.12),
             "glow": mat("#3a3026", 0.4, 0.0, "#ffc98a", 4.0, name="ark_lamp"), "lamp": mat("#3a3026", 0.4, 0.0, "#ffc98a", 6.0, name="ark_lamp2")}
    for o in root.children_recursive:
        if o.type == 'MESH':
            for sl in o.material_slots:
                k = sl.material.name.split(".")[0] if sl.material else ""
                if k in table:
                    sl.material = table[k]
    return root


# ---------------------------------------------------------------- planet (orbit shots)
def planet(R=2000.0, sd=(0, 1, 0), atmo=1.0, k=1.0):
    """k > 1 makes the land / cloud features smaller (low-orbit shots)."""
    sd = Vector(sd).normalized()
    m, nt = new_mat("planet")
    co = nt.coord('Object')
    n1 = nt.noise(co, scale=0.0011 * 2000 / R * k, detail=9.0, rough=0.62)
    land = nt.ramp(n1, [(0.49, 0.0), (0.53, 1.0)])
    n2 = nt.noise(co, scale=0.004 * 2000 / R * k, detail=6.0, rough=0.7)
    lc = nt.ramp(n2, [(0.3, hexc("#4e463f")), (0.5, hexc("#7a6248")), (0.72, hexc("#9a7c50"))])
    v = nt.node('ShaderNodeTexVoronoi', {'feature': 'F1'}, {'Vector': co, 'Scale': 0.02 * 2000 / R})
    towns = nt.ramp(v.outputs['Distance'], [(0.0, 1.0), (0.3, 0.0)])
    towns = nt.math('MULTIPLY', towns, nt.ramp(nt.noise(co, scale=0.006 * 2000 / R, detail=2.0), [(0.5, 0.0), (0.6, 1.0)]))
    lc = nt.mix(nt.math('MULTIPLY', towns, 0.8), lc, hexc("#3b3634"))
    col = nt.mix(land, hexc("#16222c"), lc)
    rough = nt.math('ADD', nt.math('MULTIPLY', land, 0.4), 0.5)
    pbr(nt, **{'Base Color': col, 'Roughness': rough})
    bpy.ops.mesh.primitive_uv_sphere_add(segments=192, ring_count=96, radius=R)
    p = bpy.context.object; p.data.materials.append(m)
    for f in p.data.polygons: f.use_smooth = True
    # thin cloud shell
    cm, nt = new_mat("cloud")
    co = nt.coord('Object')
    st = nt.node('ShaderNodeMapping', None, {'Vector': co, 'Scale': (1.0, 1.0, 2.2)}).outputs[0]
    n = nt.noise(st, scale=0.0035 * 2000 / R * k, detail=8.0, rough=0.68)
    a = nt.ramp(n, [(0.5, 0.0), (0.68, 0.85)])
    b = pbr(nt, **{'Base Color': hexc("#cfc6b8"), 'Roughness': 1.0, 'Alpha': a})
    bpy.ops.mesh.primitive_uv_sphere_add(segments=192, ring_count=96, radius=R * 1.0025)
    c = bpy.context.object; c.data.materials.append(cm)
    for f in c.data.polygons: f.use_smooth = True
    c.visible_shadow = False
    # atmosphere: thin dirty amber-brown band, brightest towards the sun
    am, nt = new_mat("atmo")
    lw = nt.node('ShaderNodeLayerWeight', None, {'Blend': 0.5})
    f = nt.math('POWER', nt.math('SUBTRACT', 1.0, lw.outputs['Facing'], clamp=True), 5.0)
    g = nt.node('ShaderNodeNewGeometry')
    sdot = nt.vmath('DOT_PRODUCT', g.outputs['Normal'], tuple(sd), out=1)
    lit = nt.ramp(nt.math('ADD', nt.math('MULTIPLY', sdot, 0.5), 0.5), [(0.38, 0.0), (0.62, 1.0)])
    e = nt.node('ShaderNodeEmission', None, {'Color': nt.ramp(f, [(0.0, hexc("#7a4a26")), (0.7, hexc("#d99a5a")), (1.0, hexc("#ffd9a8"))]),
                                              'Strength': nt.math('MULTIPLY', nt.math('ADD', nt.math('MULTIPLY', lit, 2.6), 0.05), atmo)})
    t = nt.node('ShaderNodeBsdfTransparent')
    mx = nt.node('ShaderNodeMixShader', None, {0: nt.math('MULTIPLY', f, 0.9, clamp=True)})
    nt.t.links.new(t.outputs[0], mx.inputs[1]); nt.t.links.new(e.outputs[0], mx.inputs[2])
    o = nt.node('ShaderNodeOutputMaterial'); nt.t.links.new(mx.outputs[0], o.inputs[0])
    bpy.ops.mesh.primitive_uv_sphere_add(segments=192, ring_count=96, radius=R * 1.012)
    a_ = bpy.context.object; a_.data.materials.append(am)
    for f_ in a_.data.polygons: f_.use_smooth = True
    a_.visible_shadow = False; a_.visible_diffuse = False; a_.visible_glossy = False
    return p


# ---------------------------------------------------------------- harbour set
def coast_x(y):
    """Quay edge: straight by the landing spot, bending left (towards the ocean side) further on."""
    return 0.0 if y < 40 else -((y - 40) ** 2) / 420.0


def coast_tan(y):
    dx = 0.0 if y < 40 else -2 * (y - 40) / 420.0
    return math.atan2(-dx, 1.0)   # yaw so that local +Y follows the quay


def asphalt_mat(clean=False):
    m, nt = new_mat("asphalt_clean" if clean else "asphalt")
    co = nt.coord('Object')
    if clean:
        pbr(nt, **{'Base Color': hexc("#24221f"), 'Roughness': 0.1})
        return m
    n = nt.noise(co, scale=0.22, detail=3.0, rough=0.5)
    pud = nt.ramp(n, [(0.56, 0.0), (0.585, 1.0)])
    dirt = nt.ramp(nt.noise(co, scale=0.9, detail=5.0, rough=0.7), [(0.35, 0.0), (0.75, 1.0)])
    col = nt.mix(dirt, hexc("#35312f"), hexc("#55453d"))
    col = nt.mix(pud, col, hexc("#242322"))
    r = nt.math('ADD', 0.42, nt.math('MULTIPLY', dirt, 0.38))
    r = nt.math('MULTIPLY', r, nt.math('SUBTRACT', 1.0, nt.math('MULTIPLY', pud, 0.92)))
    fine = nt.noise(co, scale=30.0, detail=2.0)
    bump = nt.node('ShaderNodeBump', None, {'Strength': 0.25, 'Distance': 0.02, 'Height': nt.math('MULTIPLY', fine, nt.math('SUBTRACT', 1.0, pud))})
    pbr(nt, **{'Base Color': col, 'Roughness': r, 'Normal': bump.outputs[0]})
    return m


def water_mat():
    m, nt = new_mat("water")
    co = nt.coord('Object')
    st = nt.node('ShaderNodeMapping', None, {'Vector': co, 'Scale': (1.0, 0.35, 1.0)}).outputs[0]
    n = nt.noise(st, scale=0.5, detail=4.0, rough=0.6)
    bump = nt.node('ShaderNodeBump', None, {'Strength': 0.35, 'Distance': 0.15, 'Height': n})
    pbr(nt, **{'Base Color': hexc("#2a3440"), 'Roughness': 0.06, 'Normal': bump.outputs[0]})
    return m


def poly_slab(name, pts, z_top, z_bot, m):
    bm = bmesh.new()
    vs = [bm.verts.new((x, y, z_top)) for x, y in pts]
    f = bm.faces.new(vs)
    if f.normal.z < 0: f.normal_flip()
    ex = bmesh.ops.extrude_face_region(bm, geom=[f])
    bmesh.ops.translate(bm, verts=[v for v in ex['geom'] if isinstance(v, bmesh.types.BMVert)], vec=(0, 0, z_bot - z_top))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free(); me.materials.append(m)
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    return o


def windowed_building(wall_m, glass_m, w, d, h, loc, yaw, storeys):
    """A box with real window recesses (boolean) and a dark glossy core behind them."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((0, 0, h / 2)) @ Matrix.Diagonal((w, d, h, 1)))
    me = bpy.data.meshes.new("bld"); bm.to_mesh(me); bm.free(); me.materials.append(wall_m)
    o = bpy.data.objects.new("bld", me); bpy.context.scene.collection.objects.link(o)
    cb = bmesh.new()
    sh = h / storeys
    for s in range(storeys):
        zc = s * sh + sh * 0.55
        wh = sh * 0.5 if s else sh * 0.62
        for (L, axis) in ((w, 0), (d, 1)):
            n = max(2, int(L / 2.6))
            for i in range(n):
                t = (i + 0.5) / n * L - L / 2
                for sgn in (-1, 1):
                    if axis == 0:
                        M = Matrix.Translation((t, sgn * d / 2, zc)) @ Matrix.Diagonal((1.15, 0.7, wh, 1))
                    else:
                        M = Matrix.Translation((sgn * w / 2, t, zc)) @ Matrix.Diagonal((0.7, 1.15, wh, 1))
                    bmesh.ops.create_cube(cb, size=1.0, matrix=M)
    cme = bpy.data.meshes.new("cut"); cb.to_mesh(cme); cb.free()
    co = bpy.data.objects.new("cut", cme); bpy.context.scene.collection.objects.link(co)
    md = o.modifiers.new("b", 'BOOLEAN'); md.operation = 'DIFFERENCE'; md.object = co; md.solver = 'EXACT'
    dg = bpy.context.evaluated_depsgraph_get()
    new = bpy.data.meshes.new_from_object(o.evaluated_get(dg))
    o.modifiers.clear(); o.data = new
    bpy.data.objects.remove(co)
    o.location = loc; o.rotation_euler = (0, 0, yaw)
    return o


def harbour(seed=7, detail_y=(-70, 150), aerial=False):
    """The harbour town set. Ocean on -X, quay edge along Y (bending left far off), town on +X.
    Landing spot = (6, 0). Workbench + the ONE amber guide = (16.5, 42)."""
    rnd = random.Random(seed)
    b = Batch()
    asph = asphalt_mat()
    paving = mat("#8c7671", 0.75); stone = mat("#6e625c", 0.8); wood = mat("#4a3c30", 0.8)
    graph = mat("#2b2d30", 0.5, 0.2); rust = mat("#8a4a2a", 0.7)
    ys = list(range(-400, 701, 10))
    # land + quay wall
    pts = [(coast_x(y), y) for y in ys] + [(1400, 700), (1400, -400)]
    poly_slab("land", pts, 0.0, -4.0, asph)
    pts = [(coast_x(y) + 14.0, y) for y in ys] + [(1400, 700), (1400, -400)]
    poly_slab("promenade", pts, 0.18, -0.5, paving)
    # ocean
    bpy.ops.mesh.primitive_plane_add(size=1.0, location=(-2000, 200, -1.4))
    oc = bpy.context.object; oc.scale = (6000, 9000, 1); oc.data.materials.append(water_mat())
    # quay edge stones + bollards (leading line)
    for y in range(-200, 400, 4):
        yaw = coast_tan(y)
        b.box(stone, (0.7, 4.0, 0.22), (coast_x(y) + 0.35, y, 0.08), (0, 0, yaw))
    for y in range(-120, 330, 9):
        b.cyl(graph, 0.2, 0.55, (coast_x(y) + 0.9, y + 2, 0.27), r2=0.26, seg=10)
    # old jetty stumps in the water (foreground interest on the ocean side)
    for i in range(9):
        b.cyl(wood, 0.16, 2.6, (-2.0 - rnd.random() * 5, -8 + i * 6.0 + rnd.random() * 2, -0.6 + rnd.random() * 0.5), seg=8)
    # buildings
    walls = [mat(c, 0.85) for c in ("#6b4a40", "#5e443c", "#55403a", "#4a3b39", "#75645c", "#8a7868")]
    roofs = [mat(c, 0.7) for c in ("#3b3634", "#4a3a34", "#5a4038")]
    glass = mat("#1f262e", 0.15)
    lampw = emit_mat("#ffc98a", 6.0, "litwin")
    for row in range(5):
        y = -260.0 + rnd.random() * 6
        while y < 520:
            w = rnd.uniform(9, 17); d = rnd.uniform(11, 15); st = rnd.choice((3, 3, 4, 4, 5)) if row < 3 else rnd.choice((2, 3, 4))
            h = st * 3.3 + 0.8
            yaw = coast_tan(y + w / 2)
            off = 24.0 + d / 2 + row * 27.0 + (rnd.uniform(-1.5, 1.5) if row else 0)
            nx, ny = math.cos(yaw), math.sin(yaw)       # normal pointing inland
            cx = coast_x(y + w / 2) + nx * off; cy = y + w / 2 + ny * off
            skip = rnd.random() < (0.06 if row == 0 else 0.14)
            if not skip:
                wm = rnd.choice(walls)
                near = detail_y[0] < cy < detail_y[1] and row < (3 if aerial else 2)
                if near:
                    windowed_building(wm, glass, d, w, h, (cx, cy, 0.18), yaw, st)
                    b.box(glass, (d - 0.5, w - 0.5, h - 0.4), (cx, cy, 0.18 + h / 2), (0, 0, yaw))
                    if rnd.random() < 0.3:    # a warm lit window or two (a few warm lamps, no more)
                        s = rnd.randrange(st); sh = h / st
                        b.box(lampw, (0.3, 1.0, sh * 0.42), (cx - nx * (d / 2 - 0.2), cy - ny * (d / 2 - 0.2) + rnd.uniform(-w / 3, w / 3), 0.18 + s * sh + sh * 0.55), (0, 0, yaw))
                else:
                    b.box(wm, (d, w, h), (cx, cy, 0.18 + h / 2), (0, 0, yaw))
                rh = rnd.uniform(1.6, 3.2)
                b.roof(rnd.choice(roofs), d + 0.7, w + 0.7, rh, (cx, cy, 0.18 + h + rh / 2), yaw, hip=rnd.choice((0.3, 0.45, 0.6)))
                if rnd.random() < 0.6:
                    b.box(wm, (0.9, 0.9, 2.6), (cx + rnd.uniform(-2, 2), cy + rnd.uniform(-3, 3), 0.18 + h + 1.3), (0, 0, yaw))
            y += w + (rnd.uniform(0.0, 1.2) if rnd.random() < 0.8 else rnd.uniform(7, 11))
    # street lamps along the kerb; only a few are alive
    lamp_on = emit_mat("#ffc98a", 30.0, "lamp_on")
    for i, y in enumerate(range(-90, 300, 22)):
        x = coast_x(y) + 14.6
        b.cyl(graph, 0.07, 5.0, (x, y, 2.6), seg=8)
        b.box(graph, (0.9, 0.12, 0.1), (x - 0.4, y, 5.1))
        on = i % 3 == 1
        b.ball(lamp_on if on else graph, (0.2, 0.2, 0.14), (x - 0.8, y, 5.0))
        if on and not aerial:
            point((x - 0.8, y, 4.7), "#ffc98a", 260, 0.2)
    # breakwater + light, far out
    bw = [(-150 + 0.0, 40), (-185, 120), (-230, 200), (-290, 270)]
    for (x0, y0), (x1, y1) in zip(bw[:-1], bw[1:]):
        L = math.hypot(x1 - x0, y1 - y0); yaw = math.atan2(-(x1 - x0), y1 - y0)
        b.box(stone, (9.0, L + 4, 3.4), ((x0 + x1) / 2, (y0 + y1) / 2, -0.1), (0, 0, yaw))
    b.cyl(mat("#d9d2c4", 0.6), 1.6, 11.0, (-150, 44, 7.0), r2=1.1, seg=12)
    b.cyl(graph, 1.3, 2.2, (-150, 44, 13.5), seg=12)
    # cranes on the far quay
    for yc in (150, 196, 255):
        yaw = coast_tan(yc); x = coast_x(yc) + 6.0
        cm = rust if yc != 196 else graph
        for dx, dy in ((-3, -4), (3, -4), (-3, 4), (3, 4)):
            c, s = math.cos(yaw), math.sin(yaw)
            b.box(cm, (0.9, 0.9, 24.0), (x + dx * c - dy * s, yc + dx * s + dy * c, 12.0), (0, 0, yaw))
        b.box(cm, (8.0, 10.0, 2.2), (x, yc, 24.5), (0, 0, yaw))
        b.box(cm, (34.0, 1.6, 1.6), (x - 13 * math.cos(yaw), yc - 13 * math.sin(yaw), 27.0), (0, math.radians(-8), yaw))
        b.box(graph, (4.0, 4.0, 3.0), (x + 2.5 * math.cos(yaw), yc + 2.5 * math.sin(yaw), 27.5), (0, 0, yaw))
    # the old workbench, far off, with the one amber guide
    bx, by = 16.5, 42.0
    teal = mat("#5f7f78", 0.6); 
    b.box(teal, (2.6, 1.0, 0.75), (bx, by, 0.18 + 0.55)); b.box(wood, (2.9, 1.2, 0.1), (bx, by, 0.18 + 0.98))
    for dx in (-1.2, 1.2):
        for dy in (-0.4, 0.4):
            b.box(graph, (0.1, 0.1, 0.2), (bx + dx, by + dy, 0.28))
    b.box(wood, (0.08, 0.08, 1.1), (bx - 1.3, by + 0.5, 0.18 + 1.55)); b.box(wood, (0.08, 0.08, 1.1), (bx + 1.3, by + 0.5, 0.18 + 1.55))
    b.box(wood, (2.9, 0.06, 0.7), (bx, by + 0.55, 0.18 + 1.9))
    b.box(rust, (0.5, 0.35, 0.3), (bx + 0.7, by, 0.18 + 1.18)); b.cyl(graph, 0.12, 0.3, (bx - 0.6, by, 0.18 + 1.18), seg=10)
    b.finish("harbour")
    return (bx, by)


def amber_guide(loc, scale=1.0):
    """The ONE next-step marker: a small amber lamp at the foot of the target. No ring, no beam."""
    b = Batch()
    am = emit_mat("#ffb342", 40.0, "amber")
    b.cyl(mat("#2b2d30", 0.5), 0.16 * scale, 0.22 * scale, (loc[0], loc[1], loc[2] + 0.11 * scale), seg=12)
    b.cyl(am, 0.11 * scale, 0.24 * scale, (loc[0], loc[1], loc[2] + 0.34 * scale), seg=12)
    b.finish("guide")
    point((loc[0], loc[1], loc[2] + 0.7 * scale), "#ffb342", 220 * scale, 0.15)


def trash(heaps, seed=3, drifts=True):
    """Nameable junk in heaps with clear ground between: crates/cardboard, monitors, cans, tyres, bags."""
    rnd = random.Random(seed)
    b = Batch()
    card = [mat(c, 0.85) for c in ("#6c5a45", "#a8906f", "#857258")]
    paper = mat("#b8a98c", 0.8); plast = mat("#b9b3a6", 0.5); graph = mat("#2b2d30", 0.45); scr = mat("#1b2024", 0.12)
    rust = mat("#8a4a2a", 0.7); tyre = mat("#1f1f20", 0.8); can = mat("#9a4a3c", 0.35, 0.6)
    for (hx, hy, R, n) in heaps:
        if drifts:
            for _ in range(3):
                a0 = rnd.random() * 6.28; r0 = R * rnd.uniform(0.1, 0.5)
                b.ball(rnd.choice((paper, paper, card[1])), (R * rnd.uniform(0.35, 0.8), R * rnd.uniform(0.2, 0.5), 0.07),
                       (hx + math.cos(a0) * r0, hy + math.sin(a0) * r0, 0.0), (0, 0, rnd.random() * 3))
        for i in range(n):
            r = abs(rnd.gauss(0, R * 0.42)); a = rnd.random() * 6.28
            x, y = hx + math.cos(a) * r, hy + math.sin(a) * r
            zb = max(0.0, (1 - r / R)) * R * 0.22 * rnd.random()
            k = rnd.random(); yaw = rnd.random() * 6.28; tilt = rnd.uniform(-0.25, 0.25)
            if k < 0.34:      # cardboard box / crate
                s = rnd.uniform(0.3, 0.7)
                b.box(rnd.choice(card), (s, s * rnd.uniform(0.7, 1.2), s * rnd.uniform(0.5, 0.9)), (x, y, zb + s * 0.3), (tilt, tilt * 0.5, yaw))
            elif k < 0.5:     # monitor: pale case, dark screen
                s = rnd.uniform(0.38, 0.52)
                R3 = Euler((tilt, 0, yaw)).to_matrix()
                b.box(plast, (s, s * 0.9, s * 0.85), (x, y, zb + s * 0.42), (tilt, 0, yaw))
                b.box(scr, (s * 0.8, 0.02, s * 0.62), Vector((x, y, zb + s * 0.45)) + R3 @ Vector((0, -s * 0.455, 0)), (tilt, 0, yaw))
            elif k < 0.62:    # tyre
                b.cyl(tyre, 0.33, 0.2, (x, y, zb + 0.1), (rnd.choice((0, 0, 1.2)), 0, yaw), seg=14)
            elif k < 0.76:    # bag
                s = rnd.uniform(0.25, 0.45)
                b.ball(rnd.choice((paper, plast, graph)), (s, s * 0.8, s * 0.55), (x, y, zb + s * 0.4), (0, 0, yaw))
            elif k < 0.9:     # can / bottle / drum
                s = rnd.choice((0.035, 0.04, 0.045, 0.05))
                if s > 0.1:
                    b.cyl(rust, s, 0.85, (x, y, zb + 0.42), (tilt, 0, 0), seg=14)
                else:
                    b.cyl(rnd.choice((can, plast)), s, s * 3.4, (x, y, zb + s), (1.57, 0, yaw), seg=8)
            else:             # flat sheet of cardboard / paper
                s = rnd.uniform(0.4, 0.9)
                b.box(rnd.choice(card + [paper]), (s, s * 0.7, 0.015), (x, y, 0.012 + zb * 0.2), (0, 0, yaw))
    b.finish("trash")


# ---------------------------------------------------------------- render + post
def _depth_pass(path, scale):
    sc = bpy.context.scene
    vl = bpy.context.view_layer
    m, nt = new_mat("depth_ovr")
    cd = nt.node('ShaderNodeCameraData')
    f = nt.math('SUBTRACT', 1.0, nt.math('POWER', 2.718281828, nt.math('MULTIPLY', cd.outputs['View Z Depth'], -1.0 / scale)))
    e = nt.node('ShaderNodeEmission', None, {'Color': (1, 1, 1, 1), 'Strength': f})
    o = nt.node('ShaderNodeOutputMaterial'); nt.t.links.new(e.outputs[0], o.inputs[0])
    keep = (sc.world, sc.view_settings.view_transform, sc.view_settings.look, sc.cycles.samples, sc.cycles.use_denoising)
    hidden = [ob for ob in sc.objects if ob.get("no_depth") and not ob.hide_render]
    for ob in hidden: ob.hide_render = True
    w = bpy.data.worlds.new("w1")
    try: w.use_nodes = True
    except Exception: pass
    nt2 = NT(w.node_tree)
    bg = nt2.node('ShaderNodeBackground', None, {'Color': (1, 1, 1, 1), 'Strength': 1.0})
    ow = nt2.node('ShaderNodeOutputWorld'); nt2.t.links.new(bg.outputs[0], ow.inputs[0])
    sc.world = w
    vl.material_override = m
    sc.view_settings.view_transform = 'Raw'
    sc.view_settings.look = 'None'
    sc.cycles.samples = 4; sc.cycles.use_denoising = False
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    vl.material_override = None
    sc.world, sc.view_settings.view_transform, _, sc.cycles.samples, sc.cycles.use_denoising = keep
    try: sc.view_settings.look = keep[2]
    except Exception: pass
    for ob in hidden: ob.hide_render = False
    bpy.data.materials.remove(m)


def render(name, haze=0.0, haze_scale=250.0, haze_col=None, bloom=0.35, bloom_thr=0.8, vignette=0.18, gain=1.0, lift=4, floor_tint=None):
    """Render -> depth haze -> bloom -> vignette -> safe range -> JPG in boards/."""
    sc = bpy.context.scene
    raw = f"{SCR}/{name}_raw{'_s' if SMALL else ''}.png"
    reuse = os.environ.get("GF_REUSE", "0") == "1" and not SMALL       # redo the post only, on the last full render
    if not (reuse and os.path.exists(raw)):
        sc.render.filepath = raw
        bpy.ops.render.render(write_still=True)
    img = np.asarray(Image.open(raw).convert("RGB")).astype(np.float32) / 255.0
    if haze > 0:
        dp = f"{SCR}/{name}_depth{'_s' if SMALL else ''}.png"
        if not (reuse and os.path.exists(dp)):
            _depth_pass(dp, haze_scale)
        f = np.asarray(Image.open(dp).convert("L").filter(ImageFilter.GaussianBlur(0.8))).astype(np.float32) / 255.0
        sky = f > 0.985
        if haze_col is None:
            rows = np.where(sky.any(axis=1))[0]
            if len(rows):
                lo = rows.max(); band = slice(max(0, lo - int(H * 0.06)), lo + 1)
                sel = sky[band]
                hc = img[band][sel].mean(axis=0) if sel.any() else np.array([0.8, 0.64, 0.53])
            else:
                hc = np.array([0.8, 0.64, 0.53])
        else:
            hc = np.array([int(haze_col[i:i + 2], 16) / 255 for i in (1, 3, 5)])
        a = np.where(sky, 0.0, f * haze)[..., None]
        img = img * (1 - a) + hc * a
    img = img * gain
    if bloom > 0:
        lum = img.max(axis=2)
        m = np.clip((lum - bloom_thr) / (1 - bloom_thr), 0, 1)[..., None]
        src = Image.fromarray((np.clip(img * m, 0, 1) * 255).astype(np.uint8))
        acc = np.zeros_like(img)
        for r, wgt in ((W / 160, 0.5), (W / 48, 0.35), (W / 16, 0.25)):
            acc += np.asarray(src.filter(ImageFilter.GaussianBlur(r))).astype(np.float32) / 255.0 * wgt
        img = 1 - (1 - np.clip(img, 0, 1)) * (1 - np.clip(acc * bloom * 2.2, 0, 1))
    if vignette > 0:
        yy, xx = np.mgrid[0:H, 0:W]
        r2 = ((xx - W / 2) / (W / 2)) ** 2 + ((yy - H / 2) / (H / 2)) ** 2
        img = img * (1 - vignette * np.clip(r2 / 2, 0, 1) ** 1.5)[..., None]
    lo, hi = lift / 255.0, 250 / 255.0        # no crushed blacks, no clipped whites
    img = lo + np.clip(img, 0, 1) * (hi - lo)
    out = Image.fromarray((img * 255 + 0.5).astype(np.uint8))
    path = f"{SCR}/{name}_small.jpg" if SMALL else f"{OUT}/{name}.jpg"
    out.save(path, quality=90, subsampling=0)
    a8 = np.asarray(out.convert("L"))
    print(f"[board] {name}: mean {a8.mean():.1f}  crushed {100 * (a8 <= 0).mean():.2f}%  clipped {100 * (a8 >= 255).mean():.2f}%  -> {path}", flush=True)
    return path
