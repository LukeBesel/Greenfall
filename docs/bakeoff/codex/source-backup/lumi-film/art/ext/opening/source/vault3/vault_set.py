"""The ark's garden dome (the seed vault) for the opening film, round 3 (shots 2, 4, 5, 8, 9).

Blender 5.3 as a module (`import bpy`), Cycles CPU. After the game's own set (story/space_stage.gd
`_build_vault`, `_build_beds`, `build_tray`, `_build_vault_wind`): a round glass room under white
ribs on the ark's back, the dead planet filling the glass on one side, two crescent planting beds,
a planter table in the middle with the tray of seedlings under a hanging grow lamp, a wall of seed
drawers, and the drop pod in its bay.

Axes: Blender Z up, metres. A game point (x, y, z) (Godot, Y up) is `G(x, y, z)` = (x, -z, y): the
window and the planet are at +Y, the pod bay at -Y. Lumi's front is +Y at yaw 0 (the game's -Z).

Use: `import vault_set as VS; S = VS.build()` FIRST (it resets Blender: build_lumi.assemble does).
`S` holds the objects the shots animate (see `build`).
"""
import math
import os
import random
import sys

import bpy
import bmesh
import numpy as np
from mathutils import Euler, Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
OPENING = os.path.abspath(os.path.join(HERE, "..", ".."))
REPO = os.path.abspath(os.path.join(OPENING, "..", "..", ".."))
PH = os.path.join(REPO, "art", "vendor", "polyhaven", "models")
sys.path.insert(0, os.path.join(OPENING, "lumi"))
sys.path.insert(0, os.path.join(OPENING, "source", "shared"))
import build_lumi as BL  # noqa: E402  (the real film Lumi; not edited)
import pod as POD        # noqa: E402  (THE pod)

LUMI_SCALE = 0.88        # as round 2: she passes the pod's 1.18 m door
R = 5.2                  # dome radius (game VAULT_R)
SY = 0.86                # dome height / radius (game VAULT_SY)
WALL_H = 0.55            # the sill the glass stands on (the game's is 1.0: Lumi could not see over it)
N_MER = 16               # meridian ribs
AZ0 = math.radians(11.25)  # first rib: +Y (the window walk) and the breach pane are pane centres
RINGS = (22.5, 45.0, 67.5)
CROWN = 81.0
TABLE_H = 0.45           # the planter table's top (the game's is 0.81; a robot's table is low)
POD_AT = Vector((0.0, -3.95, 0.0))
BREACH_J = 1             # pane sector (az 33.75..56.25 deg) and band (22.5..45) that breaks:
BREACH_I = 1             # the game's VAULT_HOLE direction (0.62, 0.55, -0.56)
PLANET_DIR = Vector((0.04, 0.50, -0.866)).normalized()
PLANET_ANG = math.radians(66.0)
SUN = Vector((-0.80, -0.05, 0.60)).normalized()   # direction TO the sun, for the planet's shading


def G(x, y, z):
    return Vector((x, -z, y))


def srgb(h, a=1.0):
    return POD.srgb(h, a)


def lin(c):
    return tuple(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c)


# ------------------------------------------------------------------------------- helpers
def link(o, parent=None):
    bpy.context.scene.collection.objects.link(o)
    if parent is not None:
        o.parent = parent
    return o


def obj_from_bm(name, bm, mats=(), smooth=False, parent=None):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for m in mats:
        me.materials.append(m)
    if smooth:
        for p in me.polygons:
            p.use_smooth = True
    o = bpy.data.objects.new(name, me)
    return link(o, parent)


def box(bm, size, mat4=Matrix.Identity(4), mi=0, bevel=0.0):
    r = bmesh.ops.create_cube(bm, size=1.0)
    vs = r["verts"]
    bmesh.ops.scale(bm, vec=size, verts=vs)
    if bevel > 0:
        es = list({e for v in vs for e in v.link_edges})
        rb = bmesh.ops.bevel(bm, geom=es, offset=bevel, segments=2, affect='EDGES', profile=0.5)
        vs = rb["verts"]
    bmesh.ops.transform(bm, matrix=mat4, verts=vs)
    for f in {f for v in vs for f in v.link_faces}:
        f.material_index = mi
    return vs


def cyl(bm, r1, r2, h, mat4=Matrix.Identity(4), mi=0, segs=24, caps=True):
    """A cone/cylinder standing on z = 0 .. h (r1 at the bottom)."""
    r = bmesh.ops.create_cone(bm, cap_ends=caps, segments=segs, radius1=r1, radius2=r2, depth=h)
    vs = r["verts"]
    bmesh.ops.translate(bm, vec=(0, 0, h * 0.5), verts=vs)
    bmesh.ops.transform(bm, matrix=mat4, verts=vs)
    for f in {f for v in vs for f in v.link_faces}:
        f.material_index = mi
        f.smooth = True
    return vs


def T(v):
    return Matrix.Translation(Vector(v))


def sweep(bm, pts, ups, w, d, mi=0, closed=False):
    """A box section (w across, d along `up`) along the points; `ups` are the section's up vectors."""
    n = len(pts)
    rings = []
    for k in range(n):
        a = pts[(k - 1) % n] if (closed or k > 0) else pts[k]
        b = pts[(k + 1) % n] if (closed or k < n - 1) else pts[k]
        t = (Vector(b) - Vector(a)).normalized()
        u = Vector(ups[k]).normalized()
        s = t.cross(u).normalized()
        p = Vector(pts[k])
        rings.append([bm.verts.new(p + s * (sx * w * 0.5) + u * (uy * d)) for sx, uy in ((-1, 0), (1, 0), (1, 1), (-1, 1))])
    m = n if closed else n - 1
    for k in range(m):
        a, b = rings[k], rings[(k + 1) % n]
        for q in range(4):
            f = bm.faces.new((a[q], a[(q + 1) % 4], b[(q + 1) % 4], b[q]))
            f.material_index = mi
    if not closed:
        bm.faces.new(rings[0][::-1]).material_index = mi
        bm.faces.new(rings[-1]).material_index = mi


def dome_pt(az, th, off=0.0):
    """A point of the dome's inner surface: az round Z from +X, th up from the sill (radians)."""
    p = Vector((R * math.cos(th) * math.cos(az), R * math.cos(th) * math.sin(az), WALL_H + R * SY * math.sin(th)))
    if off:
        p += dome_n(az, th) * off
    return p


def dome_n(az, th):
    """Outward normal of the dome there."""
    n = Vector((math.cos(th) * math.cos(az), math.cos(th) * math.sin(az), math.sin(th) / SY))
    return n.normalized()


# ------------------------------------------------------------------------------- materials
class NT:
    def __init__(self, name):
        self.m = bpy.data.materials.new(name)
        self.m.use_nodes = True
        self.t = self.m.node_tree
        self.b = self.t.nodes["Principled BSDF"]
        self.out = self.t.nodes["Material Output"]

    def n(self, kind, **kw):
        x = self.t.nodes.new(kind)
        for k, v in kw.items():
            setattr(x, k, v)
        return x

    def l(self, a, b):
        self.t.links.new(a, b)

    def val(self, sock, v):
        if isinstance(v, (int, float)):
            sock.default_value = v
        elif isinstance(v, (tuple, list, Vector)):
            v = tuple(v)
            sock.default_value = v if len(v) == len(sock.default_value) else (*v[:3], 1.0)[:len(sock.default_value)]
        else:
            self.l(v, sock)

    def set(self, name, v):
        self.val(self.b.inputs[name], v)

    def math(self, op, a, b=None, clamp=False):
        x = self.n("ShaderNodeMath", operation=op, use_clamp=clamp)
        self.val(x.inputs[0], a)
        if b is not None:
            self.val(x.inputs[1], b)
        return x.outputs[0]

    def mix(self, fac, a, b, blend='MIX'):
        x = self.n("ShaderNodeMix", data_type='RGBA', blend_type=blend)
        self.val(x.inputs[0], fac)
        self.val(x.inputs[6], a)
        self.val(x.inputs[7], b)
        return x.outputs[2]

    def ramp(self, v, lo, hi, smooth=False):
        x = self.n("ShaderNodeMapRange", clamp=True)
        if smooth:
            x.interpolation_type = 'SMOOTHSTEP'
        self.val(x.inputs[0], v)
        x.inputs[1].default_value = lo
        x.inputs[2].default_value = hi
        return x.outputs[0]

    def coords(self, kind="Object", scale=(1, 1, 1), loc=(0, 0, 0)):
        tc = self.n("ShaderNodeTexCoord")
        mp = self.n("ShaderNodeMapping")
        mp.inputs["Scale"].default_value = scale
        mp.inputs["Location"].default_value = loc
        self.l(tc.outputs[kind], mp.inputs["Vector"])
        return mp.outputs[0]

    def noise(self, co, scale, detail=3.0, rough=0.55):
        x = self.n("ShaderNodeTexNoise")
        self.l(co, x.inputs["Vector"])
        x.inputs["Scale"].default_value = scale
        x.inputs["Detail"].default_value = detail
        x.inputs["Roughness"].default_value = rough
        return x.outputs["Fac"]

    def bump(self, h, strength=0.3, dist=0.002):
        x = self.n("ShaderNodeBump")
        x.inputs["Strength"].default_value = strength
        x.inputs["Distance"].default_value = dist
        self.l(h, x.inputs["Height"])
        self.set("Normal", x.outputs[0])


def m_plain(name, col, rough=0.5, metal=0.0, coat=0.0, emit=None, es=0.0):
    g = NT(name)
    g.set("Base Color", col)
    g.set("Roughness", rough)
    g.set("Metallic", metal)
    g.set("Coat Weight", coat)
    if emit is not None:
        g.set("Emission Color", emit)
        g.set("Emission Strength", es)
    return g.m


def m_paint(name, col, rough=0.45, wear=1.0, grime=1.0, metal=0.0, coords="Object"):
    """Old painted metal: slow tone change, grime streaks that run down, chips to primer, a little rust."""
    g = NT(name)
    co = g.coords(coords)
    cz = g.coords(coords, scale=(5.0, 5.0, 0.6))
    tone = g.ramp(g.noise(co, 1.3, 3.0), 0.3, 0.7)
    base = g.mix(tone, tuple(c * 0.86 for c in col[:3]), col[:3])
    streak = g.ramp(g.noise(cz, 2.2, 4.0, 0.6), 0.5, 0.78)
    blot = g.ramp(g.noise(co, 3.5, 3.0), 0.45, 0.75)
    gr = g.math('MULTIPLY', g.math('MAXIMUM', streak, g.math('MULTIPLY', blot, 0.6)), 0.55 * grime, clamp=True)
    base = g.mix(gr, base, lin((0.29, 0.235, 0.19)))
    chipn = g.math('ADD', g.math('MULTIPLY', g.noise(co, 38.0, 4.0, 0.6), 0.65), g.math('MULTIPLY', g.noise(co, 4.0, 2.0), 0.35))
    chip = g.ramp(chipn, 0.655 - 0.015 * wear, 0.665 - 0.015 * wear)
    rust = g.ramp(g.noise(co, 21.0, 2.0), 0.5, 0.62)
    base = g.mix(chip, base, g.mix(rust, lin((0.165, 0.15, 0.137)), lin((0.54, 0.29, 0.165))))
    g.set("Base Color", base)
    g.set("Metallic", metal)
    g.set("Roughness", g.math('ADD', rough, g.math('MULTIPLY', g.math('ADD', gr, chip), 0.3), clamp=True))
    g.set("Coat Weight", 0.15)
    g.bump(g.math('SUBTRACT', 1.0, chip), 0.3, 0.002)
    return g.m


def m_deck(name, col, plate=(1.2, 0.6), rough=0.48):
    """Deck plates: seams, scuffs where things roll, a dull metal sheen."""
    g = NT(name)
    co = g.coords("Object")
    br = g.n("ShaderNodeTexBrick")
    g.l(co, br.inputs["Vector"])
    br.inputs["Scale"].default_value = 1.0
    br.inputs["Mortar Size"].default_value = 0.006
    br.inputs["Mortar Smooth"].default_value = 0.2
    br.inputs["Brick Width"].default_value = plate[0]
    br.inputs["Row Height"].default_value = plate[1]
    br.inputs["Color1"].default_value = (1, 1, 1, 1)
    br.inputs["Color2"].default_value = (0.82, 0.82, 0.82, 1)
    br.inputs["Mortar"].default_value = (0.0, 0.0, 0.0, 1)
    seam = br.outputs["Fac"]
    scuff = g.ramp(g.noise(co, 2.4, 4.0, 0.62), 0.35, 0.8)
    fine = g.noise(co, 60.0, 2.0)
    c = g.mix(scuff, tuple(x * 0.72 for x in col[:3]), col[:3])
    c = g.mix(g.math('MULTIPLY', br.outputs["Color"], 1.0), tuple(x * 0.8 for x in col[:3]), c)
    c = g.mix(seam, c, tuple(x * 0.25 for x in col[:3]))
    dust = g.ramp(g.noise(co, 0.9, 3.0), 0.45, 0.8)
    c = g.mix(g.math('MULTIPLY', dust, 0.25), c, lin((0.36, 0.30, 0.25)))
    g.set("Base Color", c)
    g.set("Metallic", 0.55)
    g.set("Roughness", g.math('ADD', rough - 0.1, g.math('ADD', g.math('MULTIPLY', scuff, 0.22), g.math('MULTIPLY', fine, 0.08)), clamp=True))
    g.bump(g.math('SUBTRACT', g.math('MULTIPLY', fine, 0.15), seam), 0.5, 0.004)
    # For the per-frame foreground pass: only a soft-edged patch of floor round Lumi is drawn (her
    # shadow and hover glow on it); the rest is left to the plate. Off (flag 0) = the whole floor.
    geo = g.n("ShaderNodeNewGeometry")
    cx, cy, rad, flag = (g.n("ShaderNodeValue") for _ in range(4))
    rad.outputs[0].default_value = 1.0
    sep = g.n("ShaderNodeSeparateXYZ")
    g.l(geo.outputs["Position"], sep.inputs[0])
    dx = g.math('SUBTRACT', sep.outputs[0], cx.outputs[0])
    dy = g.math('SUBTRACT', sep.outputs[1], cy.outputs[0])
    dist = g.math('SQRT', g.math('ADD', g.math('MULTIPLY', dx, dx), g.math('MULTIPLY', dy, dy)))
    fe = g.n("ShaderNodeMapRange", clamp=True)
    fe.interpolation_type = 'SMOOTHSTEP'
    g.l(g.math('DIVIDE', dist, rad.outputs[0]), fe.inputs[0])
    fe.inputs[1].default_value = 0.45
    fe.inputs[2].default_value = 1.0
    fe.inputs[3].default_value = 1.0
    fe.inputs[4].default_value = 0.0
    fac = g.math('SUBTRACT', 1.0, g.math('MULTIPLY', flag.outputs[0], g.math('SUBTRACT', 1.0, fe.outputs[0])))
    tr = g.n("ShaderNodeBsdfTransparent")
    mx = g.n("ShaderNodeMixShader")
    g.l(fac, mx.inputs[0])
    g.l(tr.outputs[0], mx.inputs[1])
    g.l(g.b.outputs[0], mx.inputs[2])
    g.l(mx.outputs[0], g.out.inputs["Surface"])
    FEATHER.append((cx, cy, rad, flag))
    return g.m


FEATHER = []


def set_feather(flag, x=0.0, y=0.0, r=1.0):
    for cx, cy, rad, fl in FEATHER:
        cx.outputs[0].default_value = x
        cy.outputs[0].default_value = y
        rad.outputs[0].default_value = r
        fl.outputs[0].default_value = flag


def m_soil(name):
    g = NT(name)
    co = g.coords("Object")
    n1 = g.noise(co, 9.0, 5.0, 0.7)
    n2 = g.noise(co, 60.0, 3.0, 0.7)
    c = g.mix(g.ramp(n1, 0.3, 0.7), lin((0.19, 0.135, 0.095)), lin((0.30, 0.215, 0.15)))
    c = g.mix(g.ramp(n2, 0.70, 0.78), c, lin((0.36, 0.28, 0.21)))
    g.set("Base Color", c)
    g.set("Roughness", 0.95)
    g.set("Specular IOR Level", 0.2)
    g.bump(g.math('ADD', n1, g.math('MULTIPLY', n2, 0.5)), 0.9, 0.02)
    return g.m


def m_glass(name, dirt=1.0):
    """Dome glass seen from inside: clear, a thin reflection of the room's lamps, a film of dust
    and wipe marks that the lamps catch."""
    g = NT(name)
    t = g.t
    t.nodes.remove(g.b)
    tr = g.n("ShaderNodeBsdfTransparent")
    tr.inputs[0].default_value = (0.93, 0.96, 0.97, 1)
    gl = g.n("ShaderNodeBsdfGlossy")
    gl.inputs["Roughness"].default_value = 0.03
    gl.inputs["Color"].default_value = (1, 1, 1, 1)
    fr = g.n("ShaderNodeFresnel")
    fr.inputs["IOR"].default_value = 1.33
    fac = g.math('MULTIPLY', g.math('MINIMUM', fr.outputs[0], 0.5), 1.3)
    m1 = g.n("ShaderNodeMixShader")
    g.l(fac, m1.inputs[0])
    g.l(tr.outputs[0], m1.inputs[1])
    g.l(gl.outputs[0], m1.inputs[2])
    co = g.coords("Object")
    cz = g.coords("Object", scale=(3.0, 3.0, 0.5))
    film = g.math('ADD', g.math('MULTIPLY', g.ramp(g.noise(co, 1.6, 4.0, 0.6), 0.4, 0.85), 0.05),
                  g.math('MULTIPLY', g.ramp(g.noise(cz, 5.0, 3.0), 0.55, 0.8), 0.035))
    df = g.n("ShaderNodeBsdfDiffuse")
    df.inputs["Color"].default_value = (0.75, 0.72, 0.66, 1)
    m2 = g.n("ShaderNodeMixShader")
    g.l(g.math('MULTIPLY', film, dirt), m2.inputs[0])
    g.l(m1.outputs[0], m2.inputs[1])
    g.l(df.outputs[0], m2.inputs[2])
    veil = g.n("ShaderNodeEmission")
    veil.inputs[0].default_value = (0.55, 0.62, 0.8, 1)
    veil.inputs[1].default_value = 0.004
    VEIL.append(veil)
    ad = g.n("ShaderNodeAddShader")
    g.l(m2.outputs[0], ad.inputs[0])
    g.l(veil.outputs[0], ad.inputs[1])
    g.l(ad.outputs[0], g.out.inputs["Surface"])
    return g.m


VEIL = []


def m_emit(name, col, strength, base=0.5):
    g = NT(name)
    g.set("Base Color", tuple(c * base for c in col[:3]))
    g.set("Roughness", 0.4)
    g.set("Emission Color", col[:3])
    g.set("Emission Strength", strength)
    return g.m


def set_emit(mat, strength):
    mat.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = strength


def m_leaf(name, col, col2):
    g = NT(name)
    co = g.coords("Object")
    rnd = g.n("ShaderNodeObjectInfo")
    c = g.mix(rnd.outputs["Random"], col[:3], col2[:3])
    c = g.mix(g.ramp(g.noise(co, 300.0, 2.0), 0.3, 0.8), c, tuple(x * 0.8 for x in col[:3]))
    g.set("Base Color", c)
    g.set("Roughness", 0.45)
    g.set("Subsurface Weight", 0.0)
    g.set("Transmission Weight", 0.0)
    return g.m


# ------------------------------------------------------------------------------- render setup
def setup(res=(960, 540), samples=24):
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'
    c = sc.cycles
    c.device = 'CPU'
    c.samples = samples
    c.use_adaptive_sampling = False
    c.use_denoising = True
    c.denoiser = 'OPENIMAGEDENOISE'
    try:
        c.denoising_prefilter = 'FAST'
        c.denoising_quality = 'FAST'
    except Exception:
        pass
    c.max_bounces = 4
    c.diffuse_bounces = 2
    c.glossy_bounces = 2
    c.transmission_bounces = 2
    c.transparent_max_bounces = 12
    c.caustics_reflective = False
    c.caustics_refractive = False
    c.sample_clamp_indirect = 3.0
    c.sample_clamp_direct = 0.0
    c.blur_glossy = 0.6
    c.seed = 7
    c.use_animated_seed = False
    sc.render.threads_mode = 'FIXED'
    sc.render.threads = 1
    sc.render.use_persistent_data = True
    sc.render.resolution_x, sc.render.resolution_y = res
    sc.render.resolution_percentage = 100
    sc.render.fps = 24
    sc.render.image_settings.file_format = 'PNG'
    sc.render.image_settings.color_mode = 'RGB'
    sc.render.image_settings.compression = 20
    sc.view_settings.view_transform = 'AgX'
    sc.view_settings.look = 'AgX - Medium High Contrast'
    sc.view_settings.exposure = 0.0
    return sc


# ------------------------------------------------------------------------------- outside
def build_world(S):
    sc = bpy.context.scene
    w = bpy.data.worlds.new("space")
    sc.world = w
    w.use_nodes = True
    nt = w.node_tree
    bg = nt.nodes["Background"]
    env = nt.nodes.new("ShaderNodeTexEnvironment")
    env.image = bpy.data.images.load(os.path.join(OPENING, "skybox", "space_stars.exr"))
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Rotation"].default_value = (0.4, 0.2, 1.1)
    tc = nt.nodes.new("ShaderNodeTexCoord")
    nt.links.new(tc.outputs["Generated"], mp.inputs[0])
    nt.links.new(mp.outputs[0], env.inputs[0])
    lp = nt.nodes.new("ShaderNodeLightPath")
    mul = nt.nodes.new("ShaderNodeMix")
    mul.data_type = 'RGBA'
    mul.inputs[6].default_value = (0.010, 0.011, 0.014, 1)
    ped = nt.nodes.new("ShaderNodeMix")
    ped.data_type = 'RGBA'
    ped.blend_type = 'ADD'
    ped.inputs[0].default_value = 1.0
    ped.inputs[7].default_value = (0.0065, 0.007, 0.009, 1)   # space is never a clipped black   # what the room gets from space: nearly nothing
    nt.links.new(lp.outputs["Is Camera Ray"], mul.inputs[0])
    nt.links.new(env.outputs[0], ped.inputs[6])
    nt.links.new(ped.outputs[2], mul.inputs[7])
    nt.links.new(mul.outputs[2], bg.inputs[0])
    bg.inputs[1].default_value = 1.6
    S["world_bg"] = bg


def build_planet(S):
    """Verdance below the dome: an unlit sphere whose shader does the sun's shading, the haze at the
    limb and the cloud, so it costs nothing and has no noise. A thin shell gives the air's edge."""
    dist = 60000.0
    rad = dist * math.sin(PLANET_ANG)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=192, ring_count=96, radius=rad, location=PLANET_DIR * dist)
    p = bpy.context.active_object
    p.name = "Planet"
    for f in p.data.polygons:
        f.use_smooth = True
    p.rotation_euler = (0.5, 0.35, 2.2)
    g = NT("planet")
    g.t.nodes.remove(g.b)
    alb = g.n("ShaderNodeTexImage", image=bpy.data.images.load(os.path.join(OPENING, "textures", "verdance_albedo.jpg")))
    cl = g.n("ShaderNodeTexImage", image=bpy.data.images.load(os.path.join(OPENING, "textures", "verdance_clouds.png")))
    cl.image.colorspace_settings.name = 'Non-Color'
    geo = g.n("ShaderNodeNewGeometry")
    sun = g.n("ShaderNodeCombineXYZ")
    for i in range(3):
        sun.inputs[i].default_value = SUN[i]
    dot = g.n("ShaderNodeVectorMath", operation='DOT_PRODUCT')
    g.l(geo.outputs["Normal"], dot.inputs[0])
    g.l(sun.outputs[0], dot.inputs[1])
    lit = g.ramp(dot.outputs["Value"], -0.12, 0.75, smooth=True)
    fd = g.n("ShaderNodeVectorMath", operation='DOT_PRODUCT')
    g.l(geo.outputs["Normal"], fd.inputs[0])
    g.l(geo.outputs["Incoming"], fd.inputs[1])
    facing = g.math('MAXIMUM', fd.outputs["Value"], 0.0)
    rim = g.math('POWER', g.math('SUBTRACT', 1.0, facing), 8.0)
    # a little fine detail the 4k map does not have at this height
    co = g.coords("Object", scale=(1 / rad,) * 3)
    det = g.ramp(g.noise(co, 55.0, 4.0, 0.62), 0.25, 0.8)
    hsv = g.n("ShaderNodeHueSaturation")
    hsv.inputs["Saturation"].default_value = 0.92
    hsv.inputs["Value"].default_value = 0.85
    g.l(alb.outputs[0], hsv.inputs["Color"])
    bc = g.n("ShaderNodeBrightContrast")
    bc.inputs["Contrast"].default_value = 0.22
    g.l(hsv.outputs[0], bc.inputs["Color"])
    col = g.mix(0.7, bc.outputs[0], g.mix(det, (0.5, 0.46, 0.42), (1.3, 1.24, 1.16)), 'MULTIPLY')
    cloud = g.math('MULTIPLY', g.ramp(cl.outputs[0], 0.04, 0.6), 0.9)
    col = g.mix(cloud, col, (0.74, 0.68, 0.61))
    haze = (0.60, 0.36, 0.20)
    col = g.mix(g.math('ADD', g.math('MULTIPLY', rim, 0.9), 0.03, clamp=True), col, haze)
    em = g.n("ShaderNodeEmission")
    g.l(col, em.inputs[0])
    g.l(g.math('ADD', g.math('MULTIPLY', lit, 0.8), 0.012), em.inputs[1])
    g.l(em.outputs[0], g.out.inputs["Surface"])
    p.data.materials.append(g.m)
    p.visible_shadow = False
    p.visible_diffuse = False
    S["planet"] = p
    S["planet_emit"] = em
    # the air's edge
    bpy.ops.mesh.primitive_uv_sphere_add(segments=192, ring_count=96, radius=rad * 1.006, location=PLANET_DIR * dist)
    a = bpy.context.active_object
    a.name = "Air"
    for f in a.data.polygons:
        f.use_smooth = True
    g = NT("air")
    g.t.nodes.remove(g.b)
    geo = g.n("ShaderNodeNewGeometry")
    sun = g.n("ShaderNodeCombineXYZ")
    for i in range(3):
        sun.inputs[i].default_value = SUN[i]
    dot = g.n("ShaderNodeVectorMath", operation='DOT_PRODUCT')
    g.l(geo.outputs["Normal"], dot.inputs[0])
    g.l(sun.outputs[0], dot.inputs[1])
    lit = g.ramp(dot.outputs["Value"], -0.2, 0.6, smooth=True)
    fd = g.n("ShaderNodeVectorMath", operation='DOT_PRODUCT')
    g.l(geo.outputs["Normal"], fd.inputs[0])
    g.l(geo.outputs["Incoming"], fd.inputs[1])
    facing = g.math('MAXIMUM', fd.outputs["Value"], 0.0)
    edge = math.sqrt(1 - (1 / 1.006) ** 2)
    up = g.math('POWER', g.math('DIVIDE', facing, edge, clamp=True), 1.6)
    down = g.math('POWER', g.math('DIVIDE', edge, g.math('MAXIMUM', facing, edge)), 2.0)
    al = g.math('MULTIPLY', g.math('MULTIPLY', g.math('MINIMUM', up, down), 0.75), g.math('ADD', g.math('MULTIPLY', lit, 0.94), 0.06))
    al = g.math('MULTIPLY', al, g.math('SUBTRACT', 1.0, geo.outputs["Backfacing"]))
    em = g.n("ShaderNodeEmission")
    em.inputs[0].default_value = (1.0, 0.66, 0.40, 1)
    em.inputs[1].default_value = 1.5
    tr = g.n("ShaderNodeBsdfTransparent")
    mx = g.n("ShaderNodeMixShader")
    g.l(al, mx.inputs[0])
    g.l(tr.outputs[0], mx.inputs[1])
    g.l(em.outputs[0], mx.inputs[2])
    g.l(mx.outputs[0], g.out.inputs["Surface"])
    a.data.materials.append(g.m)
    a.visible_shadow = False
    a.visible_diffuse = False
    S["air"] = a


# ------------------------------------------------------------------------------- the room
def pane_patch(bm, j, i, n=6, mi=0, off=0.0):
    a0 = AZ0 + j * math.tau / N_MER
    a1 = a0 + math.tau / N_MER
    ths = [0.0] + [math.radians(x) for x in RINGS] + [math.radians(CROWN)]
    t0, t1 = ths[i], ths[i + 1]
    grid = [[bm.verts.new(dome_pt(a0 + (a1 - a0) * u / n, t0 + (t1 - t0) * v / n, off)) for u in range(n + 1)] for v in range(n + 1)]
    for v in range(n):
        for u in range(n):
            f = bm.faces.new((grid[v][u], grid[v][u + 1], grid[v + 1][u + 1], grid[v + 1][u]))
            f.material_index = mi
            f.smooth = True


def pane_uv(u, v, off=0.0):
    """The breach pane's surface, (u, v) in 0..1."""
    a0 = AZ0 + BREACH_J * math.tau / N_MER
    t0 = math.radians(([0.0] + list(RINGS))[BREACH_I])
    t1 = math.radians((list(RINGS) + [CROWN])[BREACH_I])
    return dome_pt(a0 + math.tau / N_MER * u, t0 + (t1 - t0) * v, off)


def hole_point():
    return pane_uv(0.5, 0.5)


def build_dome(S, M):
    # glass, all panes but the one that breaks
    bm = bmesh.new()
    for i in range(4):
        for j in range(N_MER):
            if (i, j) == (BREACH_I, BREACH_J):
                continue
            pane_patch(bm, j, i)
    glass = obj_from_bm("Glass", bm, [M["glass"]], smooth=True)
    glass.visible_shadow = False
    S["glass"] = glass
    bm = bmesh.new()
    pane_patch(bm, BREACH_J, BREACH_I)
    pane = obj_from_bm("PaneWhole", bm, [M["glass"]], smooth=True)
    pane.visible_shadow = False
    S["pane"] = pane
    # ribs
    bm = bmesh.new()
    top = math.radians(CROWN)
    for j in range(N_MER):
        az = AZ0 + j * math.tau / N_MER
        ths = [top * k / 28 for k in range(29)]
        sweep(bm, [dome_pt(az, t, 0.02) for t in ths], [-dome_n(az, t) for t in ths], 0.085, 0.15, 0)
        # a foot at the sill and a gusset at every ring
        m = Matrix.Translation(dome_pt(az, 0.0, -0.06)) @ Matrix.Rotation(az, 4, 'Z')
        box(bm, (0.2, 0.2, 0.16), m @ T((0, 0, 0.08)), 0, 0.012)
        for rg in RINGS:
            t = math.radians(rg)
            n = dome_n(az, t)
            tang = Vector((-math.sin(az), math.cos(az), 0))
            upv = n.cross(tang).normalized()
            fr = Matrix((tang, upv, n)).transposed().to_4x4()
            fr.translation = dome_pt(az, t, -0.135)
            box(bm, (0.24, 0.24, 0.018), fr, 0, 0.004)
            for sx in (-1, 1):
                for sy2 in (-1, 1):
                    cyl(bm, 0.012, 0.012, 0.012, fr @ T((sx * 0.085, sy2 * 0.085, -0.016)), 1, 8)
    for rg in RINGS:
        t = math.radians(rg)
        azs = [math.tau * k / 96 for k in range(96)]
        sweep(bm, [dome_pt(a, t, 0.02) for a in azs], [-dome_n(a, t) for a in azs], 0.07, 0.11, 0, closed=True)
    azs = [math.tau * k / 48 for k in range(48)]
    sweep(bm, [dome_pt(a, top, 0.02) for a in azs], [-dome_n(a, top) for a in azs], 0.2, 0.2, 0, closed=True)
    # the crown: a hub plate the pendant hangs from
    cz = dome_pt(0, top).z
    cr = R * math.cos(top)
    cyl(bm, cr + 0.04, cr + 0.04, 0.05, T((0, 0, cz + 0.12)), 1, 48)
    cyl(bm, 0.16, 0.1, 0.16, T((0, 0, cz - 0.04)), 1, 20)
    for k in range(4):
        a = k * math.pi / 2 + 0.3
        sweep(bm, [Vector((math.cos(a) * 0.1, math.sin(a) * 0.1, cz + 0.06)), Vector((math.cos(a) * cr, math.sin(a) * cr, cz + 0.06))],
              [Vector((0, 0, 1))] * 2, 0.05, 0.06, 1)
    ribs = obj_from_bm("Ribs", bm, [M["rib"], M["trim"]])
    S["ribs"] = ribs
    S["crown_z"] = cz - 0.04


def build_floor(S, M):
    bm = bmesh.new()
    # deck: a disc with the pod bay's hole cut in it
    seg = 96
    hole_r = 1.46
    cyl(bm, R + 0.5, R + 0.5, 0.2, T((0, 0, -0.2)), 0, seg)
    floor = obj_from_bm("Floor", bm, [M["deck"], M["deck2"]])
    cut_bm = bmesh.new()
    cyl(cut_bm, hole_r, hole_r, 1.0, T((POD_AT.x, POD_AT.y, -0.6)), 0, 64)
    cutter = obj_from_bm("cut", cut_bm, [])
    md = floor.modifiers.new("hole", 'BOOLEAN')
    md.operation = 'DIFFERENCE'
    md.object = cutter
    bpy.context.view_layer.objects.active = floor
    bpy.ops.object.modifier_apply(modifier="hole")
    bpy.data.objects.remove(cutter)
    for p in floor.data.polygons:
        p.use_smooth = False
    # walkway: lighter plates from the window to the bay, and a round of them about the table
    bm = bmesh.new()
    box(bm, (1.5, 2.2, 0.02), T((0, 3.35, 0.004)), 0, 0.004)
    box(bm, (1.5, 0.85, 0.02), T((0, -2.05, 0.004)), 0, 0.004)
    cyl(bm, 1.95, 1.95, 0.014, T((0, 0, 0.0)), 0, 64)
    walk = obj_from_bm("Walk", bm, [M["deck2"]])
    for p in walk.data.polygons:
        p.use_smooth = False
    # a thin dim light strip round the middle deck (the game's ring; warm white here: cyan is Lumi's)
    bm = bmesh.new()
    azs = [math.tau * k / 96 for k in range(96)]
    sweep(bm, [Vector((math.cos(a) * 1.98, math.sin(a) * 1.98, 0.002)) for a in azs], [Vector((0, 0, 1))] * 96, 0.035, 0.016, 0, closed=True)
    obj_from_bm("FloorStrip", bm, [M["strip"]])
    # the sill wall, its cap rail, the seed drawers
    bm = bmesh.new()
    bay = math.radians(270)
    gap = 0.34
    azs = [bay + gap + (math.tau - 2 * gap) * k / 120 for k in range(121)]
    sweep(bm, [Vector((math.cos(a) * (R + 0.11), math.sin(a) * (R + 0.11), 0.0)) for a in azs], [Vector((0, 0, 1))] * 121, 0.22, WALL_H, 0)
    sweep(bm, [Vector((math.cos(a) * (R + 0.06), math.sin(a) * (R + 0.06), WALL_H)) for a in azs], [Vector((0, 0, 1))] * 121, 0.36, 0.05, 1)
    wall = obj_from_bm("Sill", bm, [M["wallp"], M["trim"]])
    rng = random.Random(11)
    bm = bmesh.new()
    lit = bmesh.new()
    lit2 = bmesh.new()
    for row in range(2):
        for colk in range(104):
            a = math.tau * (colk + (row % 2) * 0.5) / 104
            d = abs((a - bay + math.pi) % math.tau - math.pi)
            if d < gap + 0.04:
                continue
            m = T((math.cos(a) * (R - 0.012), math.sin(a) * (R - 0.012), 0.15 + row * 0.2)) @ Matrix.Rotation(a + math.pi / 2, 4, 'Z')
            box(bm, (0.27, 0.03, 0.16), m, 0, 0.006)
            box(bm, (0.09, 0.016, 0.014), m @ T((0, 0.02, 0.03)), 1, 0.004)
            pick = rng.random()
            if pick < 0.2:
                box(lit if pick < 0.14 else lit2, (0.05, 0.008, 0.012), m @ T((-0.07, 0.016, -0.045)))
    obj_from_bm("Drawers", bm, [M["drawer"], M["trim"]])
    S["tells"] = [obj_from_bm("Tell1", lit, [M["tell1"]]), obj_from_bm("Tell2", lit2, [M["tell2"]])]
    for o in S["tells"]:
        o.visible_shadow = False
    S["floor"] = floor


def ring_block(bm, r0, r1, a0, a1, z0, z1, segs=40, mi=0, rsegs=1, zfun=None):
    grid = []
    for k in range(segs + 1):
        a = a0 + (a1 - a0) * k / segs
        row = []
        for q in range(rsegs + 1):
            r = r0 + (r1 - r0) * q / rsegs
            x, y = math.cos(a) * r, math.sin(a) * r
            z = z1 + (zfun(x, y, q / rsegs, k / segs) if zfun else 0.0)
            row.append(bm.verts.new((x, y, z)))
        grid.append(row)
    for k in range(segs):
        for q in range(rsegs):
            f = bm.faces.new((grid[k][q], grid[k][q + 1], grid[k + 1][q + 1], grid[k + 1][q]))
            f.material_index = mi
            f.smooth = zfun is not None
    # sides down to z0
    def skirt(line):
        low = [bm.verts.new((v.co.x, v.co.y, z0)) for v in line]
        for k in range(len(line) - 1):
            bm.faces.new((line[k], line[k + 1], low[k + 1], low[k])).material_index = mi
    skirt([grid[k][0] for k in range(segs + 1)])
    skirt([grid[k][rsegs] for k in range(segs + 1)])
    skirt(grid[0])
    skirt(grid[segs])


def load_plants():
    """Poly Haven plants (CC0), each variant as a mesh with its base at the origin."""
    kinds = {}
    names = ["fern_02", "shrub_02", "nettle_plant", "grass_medium_01", "celandine_01", "periwinkle_plant",
             "weed_plant_02", "wild_rooibos_bush", "shrub_01"]
    for nm in names:
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=os.path.join(PH, nm, nm + "_1k.gltf"))
        bpy.context.view_layer.update()
        out = []
        for o in [o for o in bpy.data.objects if o not in before]:
            if o.type != 'MESH':
                continue
            me = o.data
            me.transform(o.matrix_world)
            co = np.empty(len(me.vertices) * 3, np.float32)
            me.vertices.foreach_get("co", co)
            co = co.reshape(-1, 3)
            lo, hi = co.min(0), co.max(0)
            base = np.array(((lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2, lo[2]), np.float32)
            # the stem's foot: the middle of the lowest tenth
            low = co[co[:, 2] < lo[2] + 0.1 * (hi[2] - lo[2])]
            if len(low) > 3:
                base[:2] = low[:, :2].mean(0)
            co -= base
            me.vertices.foreach_set("co", co.ravel())
            me.update()
            out.append((me, float(hi[2] - lo[2]), float(max(hi[0] - lo[0], hi[1] - lo[1]))))
        for o in [o for o in bpy.data.objects if o not in before]:
            bpy.data.objects.remove(o)
        kinds[nm] = out
    # olive and moss, never lime: pull every plant material's colour down and toward yellow-green
    for m in bpy.data.materials:
        if not m.use_nodes or not any(m.name.startswith(n) for n in names):
            continue
        b = m.node_tree.nodes.get("Principled BSDF")
        if b is None:
            continue
        s = b.inputs["Base Color"]
        if s.links:
            src = s.links[0].from_socket
            hs = m.node_tree.nodes.new("ShaderNodeHueSaturation")
            hs.inputs["Hue"].default_value = 0.488
            hs.inputs["Saturation"].default_value = 0.80
            hs.inputs["Value"].default_value = 1.15
            m.node_tree.links.new(src, hs.inputs["Color"])
            m.node_tree.links.new(hs.outputs[0], s)
        b.inputs["Roughness"].default_value = 0.55
        for l in list(b.inputs["Roughness"].links) + list(b.inputs["Metallic"].links):
            m.node_tree.links.remove(l)
        b.inputs["Metallic"].default_value = 0.0
    return kinds


def build_beds(S, M):
    kinds = load_plants()
    rng = random.Random(41)
    nrg = np.random.default_rng(3)
    ph = nrg.uniform(0, 6.28, 8)

    def soil_z(x, y, q, k):
        edge = min(q, 1 - q) * 2
        return 0.05 * edge ** 0.5 + 0.02 * math.sin(x * 3.1 + ph[0]) * math.sin(y * 2.7 + ph[1]) + 0.012 * math.sin(x * 9 + ph[2] + y * 7)

    plants = []
    root = bpy.data.objects.new("Beds", None)
    link(root)
    for side in (0, 1):
        mid = side * math.pi
        a0, a1 = mid - 1.06, mid + 1.06
        bm = bmesh.new()
        ring_block(bm, 2.36, 2.46, a0, a1, 0.0, 0.34, 48, 0)               # inner kerb
        ring_block(bm, 4.84, 4.94, a0, a1, 0.0, 0.34, 48, 0)               # outer kerb
        ring_block(bm, 2.36, 4.94, a0 - 0.022, a0, 0.0, 0.34, 2, 0)
        ring_block(bm, 2.36, 4.94, a1, a1 + 0.022, 0.0, 0.34, 2, 0)
        ring_block(bm, 2.33, 2.49, a0 - 0.03, a1 + 0.03, 0.34, 0.37, 48, 2)  # cap rail
        ring_block(bm, 2.46, 4.84, a0, a1, 0.0, 0.27, 56, 1, rsegs=10, zfun=soil_z)
        obj_from_bm("Bed%d" % side, bm, [M["bedp"], M["soil"], M["trim"]], parent=root)
        # planting: tall at the back (by the glass), low and spilling at the front
        rows = (("back", 13, (4.05, 4.6), ("shrub_02", "shrub_02", "wild_rooibos_bush", "shrub_01", "nettle_plant"), (0.85, 1.5)),
                ("mid", 15, (3.2, 3.95), ("fern_02", "nettle_plant", "periwinkle_plant", "wild_rooibos_bush", "fern_02", "shrub_01"), (0.45, 0.8)),
                ("front", 18, (2.62, 3.15), ("grass_medium_01", "celandine_01", "weed_plant_02", "fern_02", "periwinkle_plant", "grass_medium_01"), (0.22, 0.42)))
        for _row, count, (r0, r1), names, (h0, h1) in rows:
            for i in range(count):
                a = a0 + 0.06 + (a1 - a0 - 0.12) * (i + rng.uniform(-0.35, 0.35)) / (count - 1)
                r = rng.uniform(r0, r1)
                nm = rng.choice(names)
                me, h, wd = rng.choice(kinds[nm])
                want = rng.uniform(h0, h1)
                sc = min(want / max(h, 0.08), 1.25 / max(wd, 0.2))
                if nm == "fern_02":
                    sc = min(sc * 1.6, 1.3 / max(wd, 0.2))
                o = bpy.data.objects.new("plant", me)
                link(o, root)
                o.location = (math.cos(a) * r, math.sin(a) * r, 0.27)
                o.rotation_euler = (0, 0, rng.uniform(0, math.tau))
                o.scale = (sc,) * 3
                plants.append({"o": o, "rest": o.rotation_euler.copy(), "ph": rng.uniform(0, math.tau), "h": want})
    S["plants"] = plants
    S["plant_kinds"] = kinds
    # two warm garden lamps standing in the beds (the game's)
    lamps = []
    for k, at in enumerate((G(-2.95, 0, -1.55), G(2.8, 0, 1.75))):
        bm = bmesh.new()
        cyl(bm, 0.045, 0.03, 1.5, T((at.x, at.y, 0.2)), 0, 10)
        cyl(bm, 0.16, 0.2, 0.035, T((at.x, at.y, 1.84)), 0, 16)
        cyl(bm, 0.06, 0.05, 0.06, T((at.x, at.y, 1.66)), 0, 12)
        obj_from_bm("LampPost%d" % k, bm, [M["trim"]], smooth=False)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=10, radius=0.105, location=(at.x, at.y, 1.75))
        gl = bpy.context.active_object
        gl.name = "LampGlobe%d" % k
        for f in gl.data.polygons:
            f.use_smooth = True
        gl.data.materials.append(M["bulb"])
        gl.visible_shadow = False
        d = bpy.data.lights.new("GardenLamp%d" % k, 'POINT')
        d.color = lin((1.0, 0.80, 0.55))
        d.energy = 110.0
        d.shadow_soft_size = 0.11
        lo = link(bpy.data.objects.new("GardenLamp%d" % k, d))
        lo.location = (at.x, at.y, 1.75)
        lamps.append((lo, 110.0))
    S["garden_lamps"] = lamps
    # grow bars hung over the beds
    bars = []
    bm = bmesh.new()
    bme = bmesh.new()
    for side in (0, 1):
        for da in (-0.66, 0.0, 0.66):
            a = side * math.pi + da
            r = 3.65
            c = Vector((math.cos(a) * r, math.sin(a) * r, 2.05))
            m = T(c) @ Matrix.Rotation(a + math.pi / 2, 4, 'Z')
            box(bm, (1.0, 0.16, 0.05), m, 0, 0.012)
            box(bme, (0.9, 0.09, 0.008), m @ T((0, 0, -0.028)))
            for sx in (-0.42, 0.42):
                p0 = m @ Vector((sx, 0, 0.02))
                th = math.acos(min(1.0, math.hypot(p0.x, p0.y) / R))
                ztop = WALL_H + R * SY * math.sin(th) - 0.1
                cyl(bm, 0.005, 0.005, ztop - p0.z, T(p0), 0, 5)
            d = bpy.data.lights.new("GrowBar", 'AREA')
            d.shape = 'RECTANGLE'
            d.size = 0.9
            d.size_y = 0.09
            d.color = lin((1.0, 0.80, 0.56))
            d.energy = 150.0
            d.spread = math.radians(140)
            lo = link(bpy.data.objects.new("GrowBar", d))
            lo.location = c + Vector((0, 0, -0.04))
            lo.rotation_euler = (0, 0, a + math.pi / 2)
            bars.append((lo, 150.0))
    obj_from_bm("GrowBars", bm, [M["trim"]])
    eb = obj_from_bm("GrowBarLamps", bme, [M["bar"]])
    eb.visible_shadow = False
    S["grow_bars"] = bars


def seed_leaf(bm, L, m, mi=0, n=6):
    rows = []
    for i in range(n + 1):
        u = i / n
        hw = 0.36 * math.sin(math.pi * u ** 0.8)
        z = 0.06 * math.sin(math.pi * u) - 0.16 * u * u
        rows.append([bm.verts.new(m @ Vector((u * L, -hw * L, (z + 0.35 * hw * hw) * L))),
                     bm.verts.new(m @ Vector((u * L, 0, z * L))),
                     bm.verts.new(m @ Vector((u * L, hw * L, (z + 0.35 * hw * hw) * L)))])
    for i in range(n):
        a, b = rows[i], rows[i + 1]
        for q in range(2):
            f = bm.faces.new((a[q], a[q + 1], b[q + 1], b[q]))
            f.material_index = mi
            f.smooth = True


def build_tray(S, M):
    """The tray of seedlings, after SpaceStage.build_tray: a worn white tray, dark soil, a dozen
    young plants with two seed leaves each, a few a little further on. Origin: under its middle."""
    tray = bpy.data.objects.new("Tray", None)
    link(tray)
    W, D, H = 0.50, 0.34, 0.075
    bm = bmesh.new()
    box(bm, (W, D, H), T((0, 0, H / 2)), 0, 0.018)
    box(bm, (W + 0.02, D + 0.02, 0.014), T((0, 0, H - 0.004)), 0, 0.005)
    for sx in (-1, 1):
        box(bm, (0.012, 0.1, 0.022), T((sx * (W / 2 + 0.012), 0, H - 0.022)), 0, 0.004)
    obj_from_bm("TrayBody", bm, [M["tray"]], parent=tray)
    bm = bmesh.new()
    g = [[bm.verts.new(((-0.5 + u / 14) * (W - 0.04), (-0.5 + v / 10) * (D - 0.04),
                        H + 0.004 + 0.004 * math.sin(u * 2.3) * math.cos(v * 1.9))) for u in range(15)] for v in range(11)]
    for v in range(10):
        for u in range(14):
            bm.faces.new((g[v][u], g[v][u + 1], g[v + 1][u + 1], g[v + 1][u])).smooth = True
    obj_from_bm("TraySoil", bm, [M["soil2"]], parent=tray)
    rng = random.Random(5)
    seedlings = []
    for i in range(4):
        for j in range(3):
            big = (i + j * 2) % 5 == 1
            h = rng.uniform(0.075, 0.105) * (1.45 if big else 1.0)
            bm = bmesh.new()
            # stem: a few bent segments
            lean = Vector((rng.uniform(-0.1, 0.1), rng.uniform(-0.1, 0.1), 0))
            pts = [Vector((0, 0, 0)) + lean * h * (k / 4) ** 2 + Vector((0, 0, h * k / 4)) for k in range(5)]
            for k in range(4):
                d = pts[k + 1] - pts[k]
                m = T(pts[k]) @ d.to_track_quat('Z', 'Y').to_matrix().to_4x4()
                cyl(bm, 0.003, 0.0025, d.length, m, 0, 6, caps=False)
            top = pts[-1]
            yaw = rng.uniform(0, math.tau)
            L = rng.uniform(0.040, 0.052) * (1.15 if big else 1.0)
            for s in (0, 1):
                m = T(top) @ Matrix.Rotation(yaw + s * math.pi + rng.uniform(-0.15, 0.15), 4, 'Z') @ Matrix.Rotation(-rng.uniform(0.15, 0.4), 4, 'Y')
                seed_leaf(bm, L, m, 1)
            if big:
                for s in (0, 1):
                    m = (T(top + Vector((0, 0, 0.006))) @ Matrix.Rotation(yaw + math.pi / 2 + s * math.pi, 4, 'Z')
                         @ Matrix.Rotation(-0.75, 4, 'Y'))
                    seed_leaf(bm, L * 0.55, m, 1)
            o = obj_from_bm("Seedling", bm, [M["stem"], M["leaf"]], parent=tray)
            o.location = ((-0.15 + i * 0.1) + rng.uniform(-0.01, 0.01), (-0.09 + j * 0.09) + rng.uniform(-0.01, 0.01), H + 0.004)
            seedlings.append({"o": o, "ph": rng.uniform(0, math.tau), "big": big})
    S["tray"] = tray
    S["seedlings"] = seedlings
    S["tray_size"] = (W, D, H)


def build_table(S, M):
    bm = bmesh.new()
    cyl(bm, 0.36, 0.26, TABLE_H - 0.06, T((0, 0, 0)), 0, 32)
    cyl(bm, 0.42, 0.40, 0.03, T((0, 0, 0)), 1, 32)
    cyl(bm, 0.50, 0.54, 0.06, T((0, 0, TABLE_H - 0.06)), 0, 40)
    azs = [math.tau * k / 48 for k in range(48)]
    sweep(bm, [Vector((math.cos(a) * 0.545, math.sin(a) * 0.545, TABLE_H - 0.012)) for a in azs], [Vector((0, 0, 1))] * 48, 0.02, 0.024, 1, closed=True)
    S["table"] = obj_from_bm("Table", bm, [M["tablep"], M["trim"]])
    bm = bmesh.new()
    for (px, py, sc2, soil) in ((0.30, -0.22, 1.0, True), (0.36, -0.05, 0.85, False), (0.17, -0.33, 0.7, True)):
        m = T((px, py, TABLE_H)) @ Matrix.Scale(sc2, 4)
        cyl(bm, 0.045, 0.062, 0.095, m, 0, 20)
        cyl(bm, 0.066, 0.066, 0.016, m @ T((0, 0, 0.095)), 0, 20)
        if soil:
            cyl(bm, 0.056, 0.056, 0.004, m @ T((0, 0, 0.108)), 1, 16)
    # a hand trowel lying by them
    tm = T((-0.34, -0.20, TABLE_H + 0.012)) @ Matrix.Rotation(0.9, 4, 'Z')
    box(bm, (0.11, 0.024, 0.022), tm, 2, 0.008)
    box(bm, (0.05, 0.008, 0.008), tm @ T((0.08, 0, 0)), 3)
    box(bm, (0.12, 0.06, 0.004), tm @ T((0.165, 0, -0.004)), 3, 0.0015)
    obj_from_bm("TableThings", bm, [m_plain("v_pot", srgb("#a5603f"), 0.75), S["M"]["soil2"], m_plain("v_handle", srgb("#6c5033"), 0.6), m_plain("v_steel", srgb("#8d8f92"), 0.35, 1.0)])
    # the pendant grow lamp over it, on a cable from the crown; its pivot is at the crown
    piv = bpy.data.objects.new("Pendant", None)
    link(piv)
    piv.location = (0.0, 0.0, S["crown_z"])
    lz = 2.35 - S["crown_z"]
    bm = bmesh.new()
    cyl(bm, 0.006, 0.006, -lz - 0.1, T((0, 0, lz + 0.1)), 0, 6)
    cyl(bm, 0.24, 0.06, 0.13, T((0, 0, lz)), 1, 28)
    cyl(bm, 0.05, 0.035, 0.07, T((0, 0, lz + 0.13)), 0, 12)
    S["pendant_objs"] = [obj_from_bm("PendantShade", bm, [M["trim"], M["rib"]], parent=piv)]
    bm = bmesh.new()
    cyl(bm, 0.2, 0.2, 0.008, T((0, 0, lz - 0.004)), 0, 24)
    pb = obj_from_bm("PendantBulb", bm, [M["bulb2"]], parent=piv)
    pb.visible_shadow = False
    S["pendant_objs"].append(pb)
    d = bpy.data.lights.new("PendantLight", 'SPOT')
    d.color = lin((1.0, 0.84, 0.62))
    d.energy = 520.0
    d.spot_size = math.radians(104)
    d.spot_blend = 0.7
    d.shadow_soft_size = 0.16
    lo = link(bpy.data.objects.new("PendantLight", d), piv)
    lo.location = (0, 0, lz - 0.03)
    S["pendant"] = piv
    S["pendant_light"] = (lo, 520.0)
    # a watering can by the bed, as in the game
    try:
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=os.path.join(PH, "watering_can_metal_01", "watering_can_metal_01_1k.gltf"))
        for o in [o for o in bpy.data.objects if o not in before]:
            if o.type == 'MESH':
                o.location = G(-1.72, 0.0, 1.25)
                o.rotation_euler = (o.rotation_euler.x, o.rotation_euler.y, 2.2)
                o.scale = (1.7,) * 3
                S["can"] = o
    except Exception as e:  # the can is set dressing
        print("[vault] no watering can:", e)


def build_bay(S, M):
    """The pod bay: a hooded alcove in the wall, a round lift plate the pod stands on, the shaft
    under it, and the pod with its hatch open as a ramp into the room."""
    cx, cy = POD_AT.x, POD_AT.y
    bm = bmesh.new()
    Rb, top, front = 1.56, 2.78, cy + 1.02
    # back half-cylinder and straight sides, as one swept wall
    pts = [Vector((cx - Rb, front, 0))]
    for k in range(25):
        a = math.pi + math.pi * k / 24
        pts.append(Vector((cx + math.cos(a) * Rb, cy - 0.12 + math.sin(a) * Rb * 0.86, 0)))
    pts.append(Vector((cx + Rb, front, 0)))
    n = len(pts)
    for k in range(n - 1):
        a, b = pts[k], pts[k + 1]
        f = bm.faces.new((bm.verts.new(a), bm.verts.new(b), bm.verts.new(b + Vector((0, 0, top))), bm.verts.new(a + Vector((0, 0, top)))))
        f.material_index = 0
    roof = bm.faces.new([bm.verts.new(p + Vector((0, 0, top))) for p in pts])
    roof.material_index = 0
    # ribs of padding on the wall, and three dim strips
    for k in range(2, n - 2, 3):
        a = pts[k]
        d = (Vector((cx, cy, 0)) - a).normalized()
        box(bm, (0.07, 0.05, top - 0.1), T(a + d * 0.03 + Vector((0, 0, top / 2))) @ Matrix.Rotation(math.atan2(d.y, d.x) + math.pi / 2, 4, 'Z'), 1, 0.01)
    # the portal frame toward the room
    for sx in (-1, 1):
        box(bm, (0.22, 0.26, top + 0.1), T((cx + sx * (Rb + 0.02), front, (top + 0.1) / 2)), 2, 0.03)
    box(bm, (2 * Rb + 0.5, 0.3, 0.3), T((cx, front, top + 0.12)), 2, 0.04)
    box(bm, (1.2, 0.05, 0.1), T((cx, front + 0.16, top + 0.12)), 1, 0.01)
    hood = obj_from_bm("BayHood", bm, [M["bayp"], M["trim"], M["rib"]])
    S["hood"] = hood
    # amber strips up the two posts: the one "go here" light in the room
    bm = bmesh.new()
    for sx in (-1, 1):
        box(bm, (0.035, 0.012, top - 0.5), T((cx + sx * (Rb + 0.02), front + 0.135, top / 2 + 0.05)))
    st = obj_from_bm("BayStrips", bm, [M["amber"]])
    st.visible_shadow = False
    S["bay_strips"] = st
    # lift plate (moves with the pod), and the shaft
    lift = bpy.data.objects.new("Lift", None)
    link(lift)
    lift.location = POD_AT
    bm = bmesh.new()
    cyl(bm, 1.43, 1.43, 0.12, T((0, 0, -0.12)), 0, 64)
    azs = [math.tau * k / 64 for k in range(64)]
    sweep(bm, [Vector((math.cos(a) * 1.36, math.sin(a) * 1.36, 0.0)) for a in azs], [Vector((0, 0, 1))] * 64, 0.07, 0.006, 1, closed=True)
    for k in range(3):
        a = POD.LEG_ANGLES[k] + math.pi / 2
        box(bm, (0.3, 0.3, 0.012), T((math.cos(a) * 1.2, math.sin(a) * 1.2, 0.004)) @ Matrix.Rotation(a, 4, 'Z'), 1, 0.004)
    obj_from_bm("LiftPlate", bm, [M["deck2"], M["trim"]], parent=lift)
    bm = bmesh.new()
    cyl(bm, 1.47, 1.47, 6.0, T((cx, cy, -6.2)), 0, 48, caps=False)
    cyl(bm, 1.6, 1.6, 0.1, T((cx, cy, -6.3)), 0, 24)
    for f in bm.faces:
        f.normal_flip()
    sh = obj_from_bm("Shaft", bm, [M["bayp"]])
    S["shaft"] = sh
    bm = bmesh.new()
    for k in range(4):
        a = k * math.pi / 2 + 0.6
        box(bm, (0.05, 0.02, 4.5), T((cx + math.cos(a) * 1.45, cy + math.sin(a) * 1.45, -2.5)) @ Matrix.Rotation(a + math.pi / 2, 4, 'Z'))
    ss = obj_from_bm("ShaftStrips", bm, [M["amber2"]])
    ss.visible_shadow = False
    S["shaft_strips"] = ss
    pod = POD.build_pod(hatch_open=1.0, legs=1.0)
    pod.parent = lift
    pod.rotation_euler = (0, 0, math.pi)     # the door faces the room (+Y)
    d = bpy.data.lights.new("BayLamp", 'AREA')
    d.shape = 'DISK'
    d.size = 0.7
    d.color = lin((1.0, 0.72, 0.42))
    d.energy = 60.0
    lo = link(bpy.data.objects.new("BayLamp", d))
    lo.location = (cx, cy + 0.75, top - 0.06)
    lo.rotation_euler = (math.radians(12), 0, 0)
    S["bay_lamp"] = (lo, 60.0)
    S["pod"] = pod
    S["lift"] = lift
    S["bay_front"] = front


def build_lights(S, M):
    def area(name, loc, target, sx, sy2, energy, col, shape='RECTANGLE'):
        d = bpy.data.lights.new(name, 'AREA')
        d.shape = shape
        d.size = sx
        d.size_y = sy2
        d.energy = energy
        d.color = col
        o = link(bpy.data.objects.new(name, d))
        o.location = loc
        o.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
        return o

    # the planet's warm shine through the glass (the glass casts no shadow)
    ps = area("PlanetShine", (0.5, 9.0, 1.3), (0, 0, 1.5), 10.0, 4.0, 1500.0, lin((0.98, 0.68, 0.44)))
    ps.data.spread = math.radians(120)
    S["planet_shine"] = (ps, 1500.0)
    # starlight and the ark's own deck lights from behind: a dim cool fill
    cf = area("CoolFill", (-3.0, -6.0, 7.0), (0, 0, 0.8), 7.0, 5.0, 420.0, lin((0.55, 0.64, 0.80)))
    S["cool_fill"] = (cf, 420.0)
    # the alarm: four red beacons on the ribs and the red light they throw
    bm = bmesh.new()
    alarms = []
    for k in range(4):
        az = AZ0 + (k * 4 + 1) * math.tau / N_MER
        t = math.radians(RINGS[0])
        p = dome_pt(az, t, -0.2)
        n = -dome_n(az, t)
        m = T(p) @ n.to_track_quat('Z', 'Y').to_matrix().to_4x4()
        cyl(bm, 0.07, 0.045, 0.07, m, 0, 14)
        d = bpy.data.lights.new("Alarm%d" % k, 'POINT')
        d.color = lin((0.886, 0.20, 0.13))
        d.energy = 0.0
        d.shadow_soft_size = 0.2
        o = link(bpy.data.objects.new("Alarm%d" % k, d))
        o.location = p + n * 0.25
        alarms.append(o)
    bc = obj_from_bm("Beacons", bm, [M["alarm"]])
    bc.visible_shadow = False
    S["alarm_lights"] = alarms
    S["alarm_mat"] = M["alarm"]
    # a streak's light from outside (the omen); off unless a shot turns it on
    d = bpy.data.lights.new("StreakLight", 'POINT')
    d.color = lin((1.0, 0.74, 0.48))
    d.energy = 0.0
    d.shadow_soft_size = 0.5
    S["streak_light"] = link(bpy.data.objects.new("StreakLight", d))
    S["streak_light"].location = (0, 9, 6)


def build_materials():
    M = {}
    M["glass"] = m_glass("v_glass")
    M["rib"] = m_paint("v_rib", srgb("#d9d2c4"), rough=0.42, wear=1.0, grime=0.9)
    M["wallp"] = m_paint("v_wall", srgb("#cfc8bb"), rough=0.5, wear=0.8, grime=1.2)
    M["bedp"] = m_paint("v_bed", srgb("#d3ccbe"), rough=0.5, wear=1.0, grime=1.5)
    M["tablep"] = m_paint("v_table", srgb("#d9d2c4"), rough=0.4, wear=0.8, grime=0.8)
    M["tray"] = m_paint("v_tray", srgb("#dcd6ca"), rough=0.38, wear=0.5, grime=1.0)
    M["bayp"] = m_paint("v_bay", srgb("#3a3c40"), rough=0.5, wear=0.6, grime=0.6, metal=0.3)
    M["drawer"] = m_paint("v_drawer", srgb("#bdb6a8"), rough=0.45, wear=1.0, grime=1.0)
    M["trim"] = m_plain("v_trim", srgb("#2b2d30"), 0.42, 0.7)
    M["deck"] = m_deck("v_deck", srgb("#5a5d62"), (1.3, 0.65))
    M["deck2"] = m_deck("v_deck2", srgb("#777a7e"), (0.75, 0.75), rough=0.5)
    M["soil"] = m_soil("v_soil")
    M["soil2"] = m_soil("v_soil2")
    M["strip"] = m_emit("v_strip", lin((1.0, 0.86, 0.66)), 1.2)
    M["tell1"] = m_emit("v_tell1", lin((1.0, 0.72, 0.36)), 2.5)
    M["tell2"] = m_emit("v_tell2", lin((0.80, 0.95, 0.70)), 1.8)
    M["bulb"] = m_emit("v_bulb", lin((1.0, 0.82, 0.58)), 9.0)
    M["bulb2"] = m_emit("v_bulb2", lin((1.0, 0.86, 0.64)), 8.0)
    M["bar"] = m_emit("v_bar", lin((1.0, 0.82, 0.58)), 7.0)
    M["amber"] = m_emit("v_amber", lin((1.0, 0.70, 0.26)), 3.0)
    M["amber2"] = m_emit("v_amber2", lin((1.0, 0.70, 0.3)), 1.5)
    M["alarm"] = m_emit("v_alarm", lin((0.886, 0.20, 0.13)), 0.0, base=0.06)
    M["leaf"] = m_leaf("v_leaf", srgb("#7c9a42"), srgb("#93a850"))
    M["stem"] = m_plain("v_stem", srgb("#a9b877"), 0.5)
    return M


# Speed: the worn-paint materials (the room's, Lumi's, the pod's) are stacks of noise; a path that
# bounces round the room pays for them at every hit. Only what the camera sees directly needs them:
# every other ray gets a plain colour. In the per-frame pass the static room is a holdout, so there
# its materials are plain for the camera too (flag 1).
CHEAP = {}
SIMPLE_COL = {"paint": "#cfc8ba", "plate": "#c6bfb2", "trim": "#5d6066", "accent": "#d9772b", "claw": "#8f8a84",
              "pod_shell": "#cfc8ba", "pod_shield": "#2b2d30", "pod_orange": "#d9772b", "pod_pad": "#cdbfa6",
              "v_rib": "#cdc6b8", "v_wall": "#c2bbae", "v_bed": "#c0b8aa", "v_table": "#cdc6b8", "v_tray": "#d0cabe",
              "v_bay": "#34363a", "v_drawer": "#b2ab9d", "v_deck": "#4f5256", "v_deck2": "#6c6f73", "v_soil": "#3e2c1f",
              "v_soil2": "#3e2c1f", "v_glass": None}


def cheapen(m):
    nt = m.node_tree
    out = next((n for n in nt.nodes if n.type == 'OUTPUT_MATERIAL' and n.is_active_output), None)
    if out is None or not out.inputs["Surface"].links or m.name in CHEAP:
        return
    heavy = out.inputs["Surface"].links[0].from_socket
    key = m.name.split(".")[0]
    col = SIMPLE_COL.get(key, "#6a6660")
    if col is None:
        simple = nt.nodes.new("ShaderNodeBsdfTransparent")
    else:
        simple = nt.nodes.new("ShaderNodeBsdfPrincipled")
        simple.inputs["Base Color"].default_value = srgb(col)
        simple.inputs["Roughness"].default_value = 0.5
        b = nt.nodes.get("Principled BSDF")
        if b is not None:
            simple.inputs["Metallic"].default_value = b.inputs["Metallic"].default_value
    lp = nt.nodes.new("ShaderNodeLightPath")
    flag = nt.nodes.new("ShaderNodeValue")
    flag.name = "cheap_flag"
    inv = nt.nodes.new("ShaderNodeMath")
    inv.operation = 'SUBTRACT'
    inv.inputs[0].default_value = 1.0
    nt.links.new(lp.outputs["Is Camera Ray"], inv.inputs[1])
    mx = nt.nodes.new("ShaderNodeMath")
    mx.operation = 'MAXIMUM'
    nt.links.new(inv.outputs[0], mx.inputs[0])
    nt.links.new(flag.outputs[0], mx.inputs[1])
    ms = nt.nodes.new("ShaderNodeMixShader")
    nt.links.new(mx.outputs[0], ms.inputs[0])
    nt.links.new(heavy, ms.inputs[1])
    nt.links.new(simple.outputs[0], ms.inputs[2])
    nt.links.new(ms.outputs[0], out.inputs["Surface"])
    CHEAP[m.name] = flag


def cheapen_all():
    for m in list(bpy.data.materials):
        if not m.use_nodes:
            continue
        n = sum(1 for x in m.node_tree.nodes if x.type in ('TEX_NOISE', 'TEX_BRICK'))
        # not the deck (its floor-patch mix) nor the glass: a mix of shaders inside this mix renders black
        if n >= 2 and not m.name.startswith(("v_deck", "v_glass")):
            cheapen(m)
    print("[vault] plain off-camera:", sorted(CHEAP))


def set_cheap(flag, live_objs=()):
    """flag 1: every cheapened material is plain for the camera too, but for the live objects'
    (they get their own copies where they share one with the static room) and the feathered deck."""
    live_mats = set()
    if flag:
        static_mats = {sl.material.name for o in bpy.data.objects if o.type == 'MESH' and o not in live_objs for sl in o.material_slots if sl.material}
        for o in live_objs:
            for sl in o.material_slots:
                m = sl.material
                if m is None or m.name not in CHEAP:
                    continue
                if m.name in static_mats:
                    c = bpy.data.materials.get(m.name + "_live")
                    if c is None:
                        c = m.copy()
                        c.name = m.name + "_live"
                        CHEAP[c.name] = c.node_tree.nodes["cheap_flag"]
                    sl.material = c
                    m = c
                live_mats.add(m.name)
    for name, node in CHEAP.items():
        node.outputs[0].default_value = 1.0 if (flag and name not in live_mats and not name.startswith("v_deck")) else 0.0


def build_lumi(S, pose="rest", glow=1.0):
    rig = BL.assemble(pose)          # resets Blender
    BL.materials(rig, glow)
    rig["root"].scale = (LUMI_SCALE,) * 3
    S["rig"] = rig
    return rig


def lumi_glow(S):
    """Her hover ring's light on what is under her."""
    d = bpy.data.lights.new("LumiHover", 'POINT')
    d.color = BL.CYAN
    d.energy = 1.6
    d.shadow_soft_size = 0.1
    o = link(bpy.data.objects.new("LumiHover", d), S["rig"]["root"])
    o.location = (0, 0, 0.02)
    S["lumi_hover"] = o


def build(res=(960, 540), samples=24, plants=True):
    S = {}
    build_lumi(S)
    setup(res, samples)
    M = build_materials()
    S["M"] = M
    build_world(S)
    build_planet(S)
    build_dome(S, M)
    build_floor(S, M)
    if plants:
        build_beds(S, M)
    else:
        S["plants"] = []
        S["garden_lamps"] = []
        S["grow_bars"] = []
    build_table(S, M)
    build_tray(S, M)
    build_bay(S, M)
    build_lights(S, M)
    lumi_glow(S)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    link(cam)
    cam.data.sensor_fit = 'VERTICAL'
    cam.data.clip_start = 0.05
    cam.data.clip_end = 200000.0
    bpy.context.scene.camera = cam
    S["cam"] = cam
    S["lumi_objs"] = [o for o in S["rig"]["root"].children_recursive if o.type == 'MESH']
    S["tray_objs"] = [o for o in S["tray"].children_recursive if o.type == 'MESH']
    S["pod_objs"] = [o for o in S["lift"].children_recursive if o.type == 'MESH']
    S["outside"] = [S["planet"], S["air"]]
    cheapen_all()
    return S
