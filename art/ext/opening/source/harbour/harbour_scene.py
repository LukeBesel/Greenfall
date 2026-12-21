"""Greenfall opening, ground half: the harbour set (Old Town quay) for S5/S6/S8/S9 and the loading art.

    python3 harbour_scene.py PRESET OUT.png [--res 480x270] [--samples 48] [--sky 4096] [--set key=value]
    python3 harbour_scene.py PRESET FRAMEDIR --anim s9_first_steps|s8_first_look|s6_touchdown|s5_harbour   (previz, 12 fps)

One scene, camera presets in PRESETS. Writes OUT.png (AgX beauty) and OUT_depth.png (camera distance,
0..DEPTH_MAX m, linear 8 bit) for harbour_post.py, which adds the haze and writes the JPG.
bpy 5.3 as a module, Cycles CPU, 1 thread. Z up, metres. The sea is to the south (-Y); looking west
(-X) down the quay the ocean is on the left and the town wraps the bay on the right and far ahead.
Everything is built here except: Lumi (art/models/aurora/aurora.glb via lumi_common.py), the junk kit
and the Poly Haven CC0 props and textures (art/vendor/polyhaven).
"""
import math, os, sys, random
import numpy as np
import bpy
from mathutils import Matrix, Vector, Euler

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import harbour_sky
import lumi_common as LC
from lumi_common import lin, NT, new_mat, simple

REPO = LC.REPO
PH = os.path.join(REPO, "art/vendor/polyhaven")
SCRATCH = os.environ.get("HARBOUR_SCRATCH", "/tmp/gf/harbour")
DEPTH_MAX = 400.0

# the bay: the quay edge is an arc of this circle (water inside), open to the sea in the south
BAY_C = (-30.0, -229.0)
BAY_R = 220.0
WATER_Z = -1.35
LAND_T1 = 138.0    # the quay ends here; south and west of it is open sea


def bay_pt(t_deg, r_off=0.0, z=0.0):
    t = math.radians(t_deg)
    return Vector((BAY_C[0] + (BAY_R + r_off) * math.cos(t), BAY_C[1] + (BAY_R + r_off) * math.sin(t), z))


# ------------------------------------------------------------------ small helpers
def link(o):
    bpy.context.scene.collection.objects.link(o)
    return o


def mesh_obj(name, verts, faces, mats, midx=None, smooth=False):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in verts], [], faces)
    for m in mats:
        me.materials.append(m)
    if midx is not None:
        me.polygons.foreach_set("material_index", midx)
    if smooth:
        me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    me.update()
    return link(bpy.data.objects.new(name, me))


class Geo:
    """Collects quads/boxes/tubes with a material index per face."""

    def __init__(self):
        self.v, self.f, self.m = [], [], []

    def quad(self, a, b, c, d, mi):
        n = len(self.v)
        self.v += [a, b, c, d]
        self.f.append((n, n + 1, n + 2, n + 3))
        self.m.append(mi)

    def tri(self, a, b, c, mi):
        n = len(self.v)
        self.v += [a, b, c]
        self.f.append((n, n + 1, n + 2))
        self.m.append(mi)

    def box(self, mn, mx, mi, M=None):
        x0, y0, z0 = mn
        x1, y1, z1 = mx
        P = [Vector(p) for p in ((x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0), (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1))]
        if M is not None:
            P = [M @ p for p in P]
        for a, b, c, d in ((0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7), (4, 5, 6, 7), (3, 2, 1, 0)):
            self.quad(P[a], P[b], P[c], P[d], mi)

    def tube(self, p0, p1, r0, mi, r1=None, seg=10, caps=True):
        p0, p1 = Vector(p0), Vector(p1)
        r1 = r0 if r1 is None else r1
        ax = (p1 - p0).normalized()
        u = ax.orthogonal().normalized()
        w = ax.cross(u)
        ring0, ring1 = [], []
        for i in range(seg):
            a = 2 * math.pi * i / seg
            d = u * math.cos(a) + w * math.sin(a)
            ring0.append(p0 + d * r0)
            ring1.append(p1 + d * r1)
        for i in range(seg):
            j = (i + 1) % seg
            self.quad(ring0[i], ring0[j], ring1[j], ring1[i], mi)
        if caps:
            n = len(self.v)
            self.v += ring1
            self.f.append(tuple(range(n, n + seg)))
            self.m.append(mi)
            n = len(self.v)
            self.v += ring0[::-1]
            self.f.append(tuple(range(n, n + seg)))
            self.m.append(mi)

    def lathe(self, prof, mis, seg=48, M=None):
        """prof: [(r, z)], mis: material index per profile segment."""
        for k in range(len(prof) - 1):
            (r0, z0), (r1, z1) = prof[k], prof[k + 1]
            for i in range(seg):
                a0, a1 = 2 * math.pi * i / seg, 2 * math.pi * (i + 1) / seg
                P = [Vector((r0 * math.cos(a0), r0 * math.sin(a0), z0)), Vector((r0 * math.cos(a1), r0 * math.sin(a1), z0)),
                     Vector((r1 * math.cos(a1), r1 * math.sin(a1), z1)), Vector((r1 * math.cos(a0), r1 * math.sin(a0), z1))]
                if M is not None:
                    P = [M @ p for p in P]
                self.quad(P[0], P[1], P[2], P[3], mis[k])

    def obj(self, name, mats, smooth=False):
        return mesh_obj(name, self.v, self.f, mats, self.m, smooth)


def tex(g, folder, kind, vec, proj="FLAT"):
    path = os.path.join(PH, "textures", folder, "%s_%s_1k.jpg" % (folder, kind))
    n = g.n("ShaderNodeTexImage")
    n.image = bpy.data.images.load(path, check_existing=True)
    if kind != "diff":
        n.image.colorspace_settings.name = "Non-Color"
    n.projection = proj
    if proj == "BOX":
        n.projection_blend = 0.25
    g.link(vec, n.inputs["Vector"])
    return n.outputs["Color"]


def nmap(g, col, strength=1.0):
    n = g.n("ShaderNodeNormalMap")
    g.link(col, n.inputs["Color"])
    if isinstance(strength, (int, float)):
        n.inputs["Strength"].default_value = strength
    else:
        g.link(strength, n.inputs["Strength"])
    return n.outputs[0]


def world_pos(g):
    return g.n("ShaderNodeNewGeometry").outputs["Position"]


def sepxyz(g, v):
    s = g.n("ShaderNodeSeparateXYZ")
    g.link(v, s.inputs[0])
    return s.outputs


# ------------------------------------------------------------------ materials
def rect_mask(g, pos, rect, edge=0.012):
    """rect = (cx, cy, w, h, rot_deg): 1 inside. A crisp edge with a breath of softness."""
    cx, cy, w, h, rot = rect
    mp = g.n("ShaderNodeMapping", vector_type="TEXTURE")
    g.link(pos, mp.inputs["Vector"])
    mp.inputs["Location"].default_value = (cx, cy, 0)
    mp.inputs["Rotation"].default_value = (0, 0, math.radians(rot))
    mp.inputs["Scale"].default_value = (w, h, 1)
    s = sepxyz(g, mp.outputs[0])
    ax = g.math("ABSOLUTE", s[0])
    ay = g.math("ABSOLUTE", s[1])
    return g.math("MULTIPLY", g.smooth(ax, 0.5 - edge / w, 0.5, 1.0, 0.0), g.smooth(ay, 0.5 - edge / h, 0.5, 1.0, 0.0))


def ground_material(clean_rects=(), wet=1.0, paving=False):
    """Wet dark asphalt under a film of pale grime, puddles in the hollows, and the clean patches:
    darker, wetter, mirror-smooth, with a crisp edge."""
    m, nt, b = new_mat("paving" if paving else "asphalt")
    g = NT(nt)
    pos = world_pos(g)
    if paving:
        uv = g.mapping(pos, (1 / 2.4,) * 3)
        base = g.mixc(1.0, tex(g, "concrete_pavement", "diff", uv), lin("#b09a92"), "MULTIPLY")
        nor = tex(g, "concrete_pavement", "nor_gl", uv)
    else:
        uvA = g.mapping(pos, (1 / 2.6,) * 3)
        uvB = g.mapping(pos, (1 / 6.3,) * 3, (0, 0, 0.6))
        a = g.mixc(1.0, tex(g, "asphalt_02", "diff", uvA), lin("#e9d2c2"), "MULTIPLY")
        bb = tex(g, "worn_asphalt", "diff", uvB)
        base = g.mixc(g.smooth(g.noise(pos, 0.11, 4.0), 0.38, 0.62, 0.0, 0.30), a, bb)
        base = g.mixc(1.0, base, (0.36, 0.36, 0.38, 1), "MULTIPLY")
        nor = tex(g, "asphalt_02", "nor_gl", uvA)
    # hollows: puddles, with a damp rim
    pn = g.math("ADD", g.math("MULTIPLY", g.noise(pos, 0.30, 3.0, 0.5), 0.8), g.math("MULTIPLY", g.noise(pos, 1.9, 3.0, 0.6), 0.2))
    thr = 0.575 - 0.03 * (wet - 1.0) + (0.03 if paving else 0.0)
    puddle = g.smooth(pn, thr, thr + 0.018)
    damp = g.smooth(pn, thr - 0.11, thr + 0.01)
    # clean patches
    clean = None
    for r in clean_rects:
        mk = rect_mask(g, pos, r)
        clean = mk if clean is None else g.math("MAXIMUM", clean, mk)
    if clean is not None:
        amt = g.n("ShaderNodeValue", name="CleanAmt")       # previz fades the patch in with this
        amt.outputs[0].default_value = 1.0
        clean = g.math("MULTIPLY", clean, amt.outputs[0])
    notclean = g.math("SUBTRACT", 1.0, clean) if clean is not None else None
    # grime film: pale, dusty, in soft drifts; with sparse crumbs (grit, paper bits) in loose clusters
    gn = g.noise(pos, 0.8, 5.0, 0.62)
    grime = g.smooth(gn, 0.42, 0.62, 0.04, 0.95)
    vor = g.n("ShaderNodeTexVoronoi", feature="F1")
    g.link(pos, vor.inputs["Vector"])
    vor.inputs["Scale"].default_value = 16.0
    vs = g.n("ShaderNodeSeparateColor")
    g.link(vor.outputs["Color"], vs.inputs[0])
    cluster = g.smooth(g.noise(pos, 0.55, 2.0), 0.50, 0.66)
    crumb = g.math("MULTIPLY", g.math("MULTIPLY", g.smooth(vs.outputs[0], 0.90, 0.93), g.smooth(vor.outputs["Distance"], 0.16, 0.20, 1.0, 0.0)), cluster)
    if clean_rects and not paving:
        # the ground round the patch is properly dirty, so its edge reads
        for (cx, cy, w, h, rot) in clean_rects:
            near = rect_mask(g, pos, (cx, cy, w + 3.2, h + 3.2, rot), edge=1.5)
            grime = g.math("MAXIMUM", grime, g.math("MULTIPLY", near, g.smooth(gn, 0.25, 0.6, 0.72, 1.0)))
    if notclean is not None:
        grime = g.math("MULTIPLY", grime, notclean)
        crumb = g.math("MULTIPLY", crumb, notclean)
    gcol = g.mixc(g.noise(pos, 2.5, 3.0), lin("#8f8a82"), lin("#67635d"))
    col = g.mixc(g.math("MULTIPLY", grime, 0.62 if not paving else 0.35), base, gcol)
    col = g.mixc(crumb, col, g.mixc(vs.outputs[1], lin("#b8a98c"), lin("#6c5033")))
    wetdark = g.mixf(damp, g.mixf(grime, 0.72, 1.0), 0.60)
    wetdark = g.mixf(puddle, wetdark, 0.40)
    rough = g.mixf(grime, 0.34, 0.88)
    rough = g.mixf(damp, rough, 0.30)
    rough = g.mixf(puddle, rough, 0.015)
    rough = g.mixf(crumb, rough, 0.8)
    nstr = g.mixf(puddle, 1.0, 0.0)
    if clean is not None:
        wetdark = g.mixf(clean, wetdark, 0.34)
        rough = g.mixf(clean, rough, g.mixf(g.smooth(g.noise(pos, 9.0, 3.0), 0.3, 0.7), 0.06, 0.14))
        nstr = g.mixf(clean, nstr, 0.9)
    darkc = g.n("ShaderNodeCombineColor")
    for i in range(3):
        g.link(wetdark, darkc.inputs[i])
    col = g.mixc(1.0, col, darkc.outputs[0], "MULTIPLY")
    g.link(col, b.inputs["Base Color"])
    g.link(rough, b.inputs["Roughness"])
    g.link(nmap(g, nor, nstr), b.inputs["Normal"])
    b.inputs["Specular IOR Level"].default_value = 0.6
    return m


def box_material(name, folder, tint, scale=1.5, rough=0.8, ivy=0.0, wet_base=True, nstr=1.0):
    """World-space box-projected CC0 texture, tinted into the palette; dirt and damp climb from the
    ground; optional ivy (olive, broken leaf speckle) climbing in patches."""
    m, nt, b = new_mat(name)
    g = NT(nt)
    pos = world_pos(g)
    uv = g.mapping(pos, (1 / scale,) * 3)
    col = g.mixc(1.0, tex(g, folder, "diff", uv, "BOX"), lin(tint) if isinstance(tint, str) else tint, "MULTIPLY")
    col = g.mixc(g.smooth(g.noise(pos, 0.35, 3.0), 0.3, 0.75, 0.0, 0.35), col, g.mixc(1.0, col, (0.55, 0.52, 0.52, 1), "MULTIPLY"))
    z = sepxyz(g, pos)[2]
    r = g.val(rough)
    if wet_base:
        low = g.smooth(g.math("ADD", z, g.math("MULTIPLY", g.noise(pos, 0.6, 3.0), -2.5)), -1.2, 1.6, 1.0, 0.0)
        col = g.mixc(g.math("MULTIPLY", low, 0.55), col, lin("#2e2a28"))
        r = g.mixf(low, rough, 0.45)
    if ivy > 0:
        hfall = g.smooth(z, 2.0, 15.0, 0.22, -0.10)
        iv = g.math("ADD", g.math("ADD", g.noise(pos, 0.16, 2.0, 0.5), g.math("MULTIPLY", g.noise(pos, 1.3, 3.0, 0.6), 0.22)), hfall)
        mask = g.smooth(iv, 0.80 - ivy * 0.2, 0.83 - ivy * 0.2)
        vor = g.n("ShaderNodeTexVoronoi", feature="F1")
        g.link(pos, vor.inputs["Vector"])
        vor.inputs["Scale"].default_value = 9.0
        vs = g.n("ShaderNodeSeparateColor")
        g.link(vor.outputs["Color"], vs.inputs[0])
        leaf = g.mixc(vs.outputs[0], lin("#2f4522"), lin("#5c7a3a"))
        leaf = g.mixc(g.smooth(vor.outputs["Distance"], 0.0, 0.07, 0.6, 0.0), leaf, lin("#1c2616"))
        col = g.mixc(mask, col, leaf)
        r = g.mixf(mask, r, 0.5)
    g.link(col, b.inputs["Base Color"])
    g.link(r, b.inputs["Roughness"])
    g.link(nmap(g, tex(g, folder, "nor_gl", uv, "BOX"), nstr), b.inputs["Normal"])
    return m


def water_material(kind="dusk", t=0.0):
    """Grey-green sea that mirrors the sky. t in 0..1 loops the swell (4D noise on a circle is not
    needed: two wave layers slide by whole periods)."""
    m, nt, b = new_mat("water")
    g = NT(nt)
    pos = world_pos(g)
    b.inputs["Base Color"].default_value = lin({"dusk": "#27313a", "dawn": "#2c363c", "night": "#0c1420"}[kind])
    b.inputs["Roughness"].default_value = 0.06
    b.inputs["IOR"].default_value = 1.33
    h = None
    for sc, rot, amp, det, spd in ((0.085, 0.35, 1.0, 2.0, 1.0), (0.31, -0.5, 0.42, 3.0, 2.0), (1.9, 1.2, 0.10, 3.0, 3.0)):
        mp = g.mapping(pos, (sc, sc * 2.6, sc), (0, 0, rot), (t * spd * 1.0, 0.37 * spd, 0))
        nz = g.noise(mp, 1.0, det, 0.55)
        hh = g.math("MULTIPLY", nz, amp)
        h = hh if h is None else g.math("ADD", h, hh)
    bump = g.n("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.55
    bump.inputs["Distance"].default_value = 0.6
    g.link(h, bump.inputs["Height"])
    g.link(bump.outputs[0], b.inputs["Normal"])
    return m


def glass_material(name, lit=None, energy=0.0):
    m, nt, b = new_mat(name)
    g = NT(nt)
    b.inputs["Base Color"].default_value = (0.012, 0.014, 0.017, 1)
    b.inputs["Roughness"].default_value = 0.07
    b.inputs["Specular IOR Level"].default_value = 1.0
    if lit:
        pos = world_pos(g)
        var = g.smooth(g.noise(pos, 0.9, 2.0), 0.3, 0.7, 0.45, 1.0)
        b.inputs["Emission Color"].default_value = lin(lit)
        g.link(g.math("MULTIPLY", var, energy), b.inputs["Emission Strength"])
        b.inputs["Base Color"].default_value = (0.2, 0.14, 0.08, 1)
        b.inputs["Roughness"].default_value = 0.3
    return m


def noise_paint(name, c1, c2, rough=0.5, scale=2.0, metal=0.0, dirt_from_below=0.0, scorch=0.0):
    m, nt, b = new_mat(name)
    g = NT(nt)
    obj = g.n("ShaderNodeTexCoord").outputs["Object"]
    pos = world_pos(g)
    n = g.smooth(g.noise(obj, scale, 5.0, 0.62), 0.35, 0.70)
    col = g.mixc(n, lin(c1), lin(c2))
    r = g.mixf(n, rough - 0.06, rough + 0.12)
    if dirt_from_below > 0:
        z = sepxyz(g, pos)[2]
        low = g.smooth(g.math("ADD", z, g.math("MULTIPLY", g.noise(obj, 3.0, 4.0), -1.4 * dirt_from_below)), -0.7 * dirt_from_below, 0.9 * dirt_from_below, 1.0, 0.0)
        col = g.mixc(g.math("MULTIPLY", low, 0.85), col, lin("#4d443c" if scorch <= 0 else "#2a2624"))
        r = g.mixf(low, r, 0.8)
    if scorch > 0:
        st = g.noise(g.mapping(obj, (14, 14, 0.5)), 1.0, 3.0, 0.6)
        z = sepxyz(g, pos)[2]
        sm = g.math("MULTIPLY", g.smooth(st, 0.45, 0.75), g.smooth(z, 0.4, 2.6, 0.75 * scorch, 0.0))
        col = g.mixc(sm, col, lin("#3a332e"))
    g.link(col, b.inputs["Base Color"])
    g.link(r, b.inputs["Roughness"])
    b.inputs["Metallic"].default_value = metal
    return m


def emit(name, color, energy):
    m, nt, b = new_mat(name)
    b.inputs["Base Color"].default_value = (0.02, 0.02, 0.02, 1)
    b.inputs["Emission Color"].default_value = lin(color)
    b.inputs["Emission Strength"].default_value = energy
    return m


def cabin_material(energy):
    """The pod's cabin seen through the hatch: a warm padded wall, brightest under the ceiling lamp,
    falling off to the floor and the sides, with panel seams. Not a flat light box."""
    m, nt, b = new_mat("pod_cabin")
    g = NT(nt)
    obj = g.n("ShaderNodeTexCoord").outputs["Object"]
    s = sepxyz(g, obj)
    up = g.smooth(s[2], 0.75, 1.95, 0.16, 1.0)
    side = g.smooth(g.math("ABSOLUTE", s[0]), 0.05, 0.62, 1.0, 0.35)
    br = g.n("ShaderNodeTexBrick")
    g.link(g.mapping(obj, (1, 1, 1), (math.radians(90), 0, 0)), br.inputs["Vector"])
    br.offset = 0.0
    br.inputs["Scale"].default_value = 2.3
    br.inputs["Mortar Size"].default_value = 0.035
    br.inputs["Mortar Smooth"].default_value = 0.4
    seams = g.mixf(br.outputs["Fac"], 1.0, 0.30)
    e = g.math("MULTIPLY", g.math("MULTIPLY", up, side), g.math("MULTIPLY", seams, energy))
    b.inputs["Base Color"].default_value = (0.02, 0.02, 0.02, 1)
    b.inputs["Emission Color"].default_value = lin("#ffb870")
    g.link(e, b.inputs["Emission Strength"])
    return m


def beam_material(energy=6.0):
    """Thin soft cyan scoop beam: emission, brightest on the axis, fading to nothing at the rim."""
    m = bpy.data.materials.new("beam")
    m.use_nodes = True
    nt = m.node_tree
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    g = NT(nt)
    out = g.n("ShaderNodeOutputMaterial")
    lw = g.n("ShaderNodeLayerWeight")
    lw.inputs["Blend"].default_value = 0.5
    core = g.math("POWER", g.math("SUBTRACT", 1.0, lw.outputs["Facing"]), 2.2)
    em = g.n("ShaderNodeEmission")
    em.inputs["Color"].default_value = lin(LC.CYAN)
    em.inputs["Strength"].default_value = energy
    tr = g.n("ShaderNodeBsdfTransparent")
    mix = g.n("ShaderNodeMixShader")
    g.link(g.math("MULTIPLY", core, 0.40), mix.inputs[0])
    g.link(tr.outputs[0], mix.inputs[1])
    g.link(em.outputs[0], mix.inputs[2])
    g.link(mix.outputs[0], out.inputs[0])
    return m


# ------------------------------------------------------------------ props
class Props:
    def __init__(self):
        self.lib = {}
        self.kitmat = None

    def _register(self, name, objs):
        mn = Vector((1e9,) * 3)
        mx = Vector((-1e9,) * 3)
        for o in objs:
            for c in o.bound_box:
                p = o.matrix_world @ Vector(c)
                mn = Vector(map(min, mn, p))
                mx = Vector(map(max, mx, p))
        off = Matrix.Translation((-(mn.x + mx.x) / 2, -(mn.y + mx.y) / 2, -mn.z))
        ent = []
        for o in objs:
            ent.append((o, off @ o.matrix_world))
            o.hide_render = True
            o.hide_viewport = True
        self.lib[name] = dict(parts=ent, size=mx - mn)

    def load_ph(self, name, split=False, only=None):
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=os.path.join(PH, "models", name, name + "_1k.gltf"))
        new = [o for o in set(bpy.data.objects) - before]
        bpy.context.view_layer.update()
        meshes = sorted([o for o in new if o.type == "MESH"], key=lambda o: o.name)
        if only:
            meshes = [o for o in meshes if any(k in o.name for k in only)]
        if split:
            for i, o in enumerate(meshes):
                self._register("%s#%d" % (name, i), [o])
        else:
            self._register(name, meshes)

    def load_kit(self):
        m, nt, b = new_mat("junk_kit")
        g = NT(nt)
        d = os.path.join(REPO, "art/models/junk")
        uv = g.n("ShaderNodeTexCoord").outputs["UV"]

        def im(fn, nc):
            n = g.n("ShaderNodeTexImage")
            n.image = bpy.data.images.load(os.path.join(d, fn), check_existing=True)
            if nc:
                n.image.colorspace_settings.name = "Non-Color"
            g.link(uv, n.inputs["Vector"])
            return n.outputs["Color"]
        g.link(im("junk_kit_albedo.png", False), b.inputs["Base Color"])
        orm = g.n("ShaderNodeSeparateColor")
        g.link(im("junk_kit_orm.png", True), orm.inputs[0])
        g.link(orm.outputs[1], b.inputs["Roughness"])
        g.link(orm.outputs[2], b.inputs["Metallic"])
        g.link(nmap(g, im("junk_kit_normal.png", True), 1.0), b.inputs["Normal"])
        self.kitmat = m
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=os.path.join(d, "junk_kit.glb"))
        bpy.context.view_layer.update()
        for o in set(bpy.data.objects) - before:
            if o.type == "MESH" and o.name.endswith("_lod0"):
                o.data.materials.clear()
                o.data.materials.append(m)
                self._register("kit_" + o.name[:-5], [o])
            else:
                o.hide_render = True
                o.hide_viewport = True

    def place(self, name, M, mat=None):
        out = []
        for o, local in self.lib[name]["parts"]:
            c = o.copy()
            if mat is not None:
                c.data = o.data.copy()
                c.data.materials.clear()
                c.data.materials.append(mat)
            c.hide_render = False
            c.hide_viewport = False
            link(c)
            c.matrix_world = M @ local
            out.append(c)
        return out

    def size(self, name):
        return self.lib[name]["size"]


BIG = ["kit_crt_monitor", "kit_pc_case", "kit_box_open", "kit_box_crushed", "kit_crate_parts", "Television_01", "cardboard_box_01",
       "plastic_crate_01", "trashbag", "wooden_crate_02", "vintage_microwave", "Barrel_01", "cement_bag", "kit_tarp_heap",
       "industrial_pastic_container", "old_tyre", "metal_jerrycan", "boombox", "plastic_monobloc_chair_01"]
SMALL = ["kit_bottle_pet", "kit_can_crushed", "kit_keyboard", "kit_paper_pile", "kit_ewaste_pile", "plastic_bottle_gallon", "can_rusted",
         "classic_laptop", "wine_bottles_01#0", "wine_bottles_01#3", "kit_bottle_pet", "kit_paper_pile", "kit_can_crushed"]
LIE = {"kit_bottle_pet": 0.03, "wine_bottles_01#0": 0.04, "wine_bottles_01#3": 0.04, "plastic_bottle_gallon": 0.07, "old_tyre": 0.08,
       "can_rusted": 0.06, "kit_can_crushed": 0.03}
UPRIGHT_ONLY = {"kit_paper_pile", "kit_ewaste_pile", "kit_keyboard", "cement_bag", "kit_tarp_heap", "classic_laptop", "trashbag"}


def heap(P, mound_mat, cx, cy, r, seed, n_big=None, n_small=None, big=None, small=None, h=None):
    """A heap: a low mound of dirt and rubble, big nameable things sunk into it, small ones spilling
    down its skirt. Clear ground is left outside ~1.25 r."""
    rng = random.Random(seed)
    h = h if h is not None else 0.16 * r + 0.08
    n_big = n_big if n_big is not None else int(3 + r * r * 1.6)
    n_small = n_small if n_small is not None else int(5 + r * r * 2.6)
    # mound
    G = Geo()
    seg, rings = 28, 7
    ph = [rng.uniform(0, 6.28) for _ in range(4)]

    def mh(x, y):
        d = math.hypot(x, y) / (r * 1.12)
        a = math.atan2(y, x)
        wob = 1 + 0.13 * math.sin(2 * a + ph[0]) + 0.09 * math.sin(3 * a + ph[1]) + 0.05 * math.sin(5 * a + ph[2])
        d = d / wob
        return max(0.0, h * (1 - d * d)) if d < 1 else 0.0
    prev = None
    for k in range(rings + 1):
        rr = r * 1.3 * k / rings
        ring = []
        for i in range(seg):
            a = 2 * math.pi * i / seg
            x, y = rr * math.cos(a), rr * math.sin(a)
            ring.append(Vector((cx + x, cy + y, mh(x, y) + 0.004 * (k < rings) - 0.01 * (k == rings))))
        if prev is not None:
            for i in range(seg):
                j = (i + 1) % seg
                G.quad(prev[i], prev[j], ring[j], ring[i], 0)
        prev = ring
    G.obj("mound", [mound_mat], smooth=True)
    placed = []

    def put(name, d, a, top=0.0):
        x, y = d * math.cos(a), d * math.sin(a)
        z = mh(x, y)
        sz = P.size(name)
        yaw = rng.uniform(0, 6.28)
        R = Matrix.Rotation(yaw, 4, "Z")
        lift = 0.0
        if name in LIE:
            R = R @ Matrix.Rotation(math.pi / 2 + rng.uniform(-0.1, 0.1), 4, "X")
            lift = LIE[name]
            sink = rng.uniform(0.005, 0.02)
        elif name not in UPRIGHT_ONLY and rng.random() < 0.28:
            R = R @ Matrix.Rotation(math.pi / 2 * rng.choice((-1, 1)), 4, rng.choice("XY")) @ Matrix.Translation((0, 0, -sz.z / 2))
            lift = min(sz.x, sz.y) / 2
            sink = rng.uniform(0.02, 0.06)
        else:
            tilt = rng.uniform(0.0, 0.22) if name not in UPRIGHT_ONLY else rng.uniform(0, 0.06)
            R = Matrix.Rotation(tilt, 4, Vector((math.cos(a + 1.57), math.sin(a + 1.57), 0))) @ R
            sink = rng.uniform(0.02, 0.07) if sz.z > 0.15 else 0.004
        s = rng.uniform(0.92, 1.08)
        M = Matrix.Translation((cx + x, cy + y, z + lift - sink + top)) @ R @ Matrix.Scale(s, 4)
        P.place(name, M)
        placed.append((x, y, max(sz.x, sz.y) * 0.5))

    big = big or BIG
    small = small or SMALL
    tries = 0
    nb = 0
    while nb < n_big and tries < 400:
        tries += 1
        name = rng.choice(big)
        d = r * 0.72 * math.sqrt(rng.random())
        a = rng.uniform(0, 6.28)
        x, y = d * math.cos(a), d * math.sin(a)
        rad = max(P.size(name).x, P.size(name).y) * 0.5
        if any(math.hypot(x - px, y - py) < (rad + pr) * 0.80 for px, py, pr in placed):
            continue
        put(name, d, a)
        nb += 1
    for _ in range(n_small):
        name = rng.choice(small)
        d = r * (0.35 + 0.85 * rng.random() ** 0.8)
        put(name, d, rng.uniform(0, 6.28))


# ------------------------------------------------------------------ town
def building(name, cx, cy, w, d, floors, yaw, mats, seed, roof="flat", lit=0.07, detail=True):
    """A brick or stone harbour house: real window recesses with sills, a taller ground floor with
    shutters and doors, string courses, a cornice, a flat roof behind a parapet or a gable roof.
    mats = [wall, trim, glass, glass_lit, roof, shutter]. The front faces local -Y."""
    rng = random.Random(seed)
    G = Geo()
    gh, fh = 3.9, 3.15
    eave = gh + (floors - 1) * fh + 0.5
    sides = [((-w / 2, -d / 2), (1, 0), w), ((w / 2, -d / 2), (0, 1), d), ((w / 2, d / 2), (-1, 0), w), ((-w / 2, d / 2), (0, -1), d)]
    for si, (st, a, L) in enumerate(sides):
        a = Vector((a[0], a[1], 0))
        n = a.cross(Vector((0, 0, 1)))
        st = Vector((st[0], st[1], 0))

        def P(u, z, dep=0.0):
            return st + a * u - n * dep + Vector((0, 0, z))
        if si == 2 and not detail:
            G.quad(P(0, 0), P(L, 0), P(L, eave), P(0, eave), 0)
            continue
        bays = max(1, int(round(L / rng.choice((1.9, 2.2, 2.5)))))
        bw = L / bays
        for k in range(floors):
            z0 = 0 if k == 0 else gh + (k - 1) * fh
            z1 = gh if k == 0 else z0 + fh
            if k == floors - 1:
                z1 = eave
            for i in range(bays):
                u0, u1 = i * bw, (i + 1) * bw
                blind = rng.random() < (0.10 if si in (0, 2) else 0.35)
                if blind:
                    G.quad(P(u0, z0), P(u1, z0), P(u1, z1), P(u0, z1), 0)
                    continue
                if k == 0:
                    door = rng.random() < 0.3
                    ww = bw * (0.50 if door else 0.66)
                    s0, s1 = (0.12, 2.75) if door else (0.95, 2.95)
                else:
                    ww = min(1.15, bw * 0.48)
                    s0, s1 = z0 - (0 if k else 0) + 0.85, z0 + 0.85 + 1.75
                    s0, s1 = s0, min(s1, z1 - 0.3)
                a0, a1 = (u0 + u1) / 2 - ww / 2, (u0 + u1) / 2 + ww / 2
                dep = 0.24
                G.quad(P(u0, z0), P(a0, z0), P(a0, z1), P(u0, z1), 0)
                G.quad(P(a1, z0), P(u1, z0), P(u1, z1), P(a1, z1), 0)
                G.quad(P(a0, z0), P(a1, z0), P(a1, s0), P(a0, s0), 0)
                G.quad(P(a0, s1), P(a1, s1), P(a1, z1), P(a0, z1), 0)
                # reveals
                G.quad(P(a0, s0), P(a0, s0, dep), P(a0, s1, dep), P(a0, s1), 0)
                G.quad(P(a1, s0, dep), P(a1, s0), P(a1, s1), P(a1, s1, dep), 0)
                G.quad(P(a0, s1, dep), P(a1, s1, dep), P(a1, s1), P(a0, s1), 0)
                G.quad(P(a0, s0), P(a1, s0), P(a1, s0, dep), P(a0, s0, dep), 1)
                if k == 0:
                    mi = 5 if rng.random() < 0.7 else 2
                else:
                    mi = 3 if rng.random() < lit else 2
                G.quad(P(a0, s0, dep), P(a1, s0, dep), P(a1, s1, dep), P(a0, s1, dep), mi)
                if detail and k > 0:
                    # sill, lintel, and a glazing bar
                    for (zz0, zz1, ex, pr) in ((s0 - 0.10, s0, 0.10, 0.07), (s1, s1 + 0.16, 0.06, 0.03)):
                        b0, b1 = a0 - ex, a1 + ex
                        G.quad(P(b0, zz0, -pr), P(b1, zz0, -pr), P(b1, zz1, -pr), P(b0, zz1, -pr), 1)
                        G.quad(P(b0, zz1, -pr), P(b1, zz1, -pr), P(b1, zz1), P(b0, zz1), 1)
                        G.quad(P(b0, zz0), P(b1, zz0), P(b1, zz0, -pr), P(b0, zz0, -pr), 1)
                        G.quad(P(b0, zz0), P(b0, zz0, -pr), P(b0, zz1, -pr), P(b0, zz1), 1)
                        G.quad(P(b1, zz0, -pr), P(b1, zz0), P(b1, zz1), P(b1, zz1, -pr), 1)
                    um = (a0 + a1) / 2
                    zm = s0 + (s1 - s0) * 0.58
                    G.quad(P(um - 0.03, s0, dep - 0.03), P(um + 0.03, s0, dep - 0.03), P(um + 0.03, s1, dep - 0.03), P(um - 0.03, s1, dep - 0.03), 1)
                    G.quad(P(a0, zm - 0.03, dep - 0.03), P(a1, zm - 0.03, dep - 0.03), P(a1, zm + 0.03, dep - 0.03), P(a0, zm + 0.03, dep - 0.03), 1)
        # string course above the ground floor and the cornice
        for (zz0, zz1, pr) in ((gh - 0.28, gh, 0.07), (eave - 0.42, eave - 0.12, 0.16)):
            G.quad(P(-pr, zz0, -pr), P(L + pr, zz0, -pr), P(L + pr, zz1, -pr), P(-pr, zz1, -pr), 1)
            G.quad(P(-pr, zz1, -pr), P(L + pr, zz1, -pr), P(L, zz1), P(0, zz1), 1)
            G.quad(P(0, zz0), P(L, zz0), P(L + pr, zz0, -pr), P(-pr, zz0, -pr), 1)
    if roof == "flat":
        G.quad(Vector((-w / 2, -d / 2, eave - 0.35)), Vector((w / 2, -d / 2, eave - 0.35)), Vector((w / 2, d / 2, eave - 0.35)), Vector((-w / 2, d / 2, eave - 0.35)), 4)
        top = eave
    else:
        rh = d * 0.32
        o = 0.25
        A, B = Vector((-w / 2 - o, -d / 2 - o, eave - 0.1)), Vector((w / 2 + o, -d / 2 - o, eave - 0.1))
        C, D = Vector((w / 2 + o, d / 2 + o, eave - 0.1)), Vector((-w / 2 - o, d / 2 + o, eave - 0.1))
        E, F = Vector((-w / 2 - o, 0, eave + rh)), Vector((w / 2 + o, 0, eave + rh))
        G.quad(A, B, F, E, 4)
        G.quad(C, D, E, F, 4)
        G.tri(Vector((w / 2, -d / 2, eave)), Vector((w / 2, d / 2, eave)), Vector((w / 2, 0, eave + rh * 0.96)), 0)
        G.tri(Vector((-w / 2, d / 2, eave)), Vector((-w / 2, -d / 2, eave)), Vector((-w / 2, 0, eave + rh * 0.96)), 0)
        top = eave + rh
    for _ in range(rng.choice((1, 1, 2, 3))):
        x = rng.uniform(-w / 2 + 0.8, w / 2 - 0.8)
        y = rng.uniform(-d * 0.3, d * 0.3)
        G.box((x - 0.35, y - 0.3, eave - 0.4), (x + 0.35, y + 0.3, top + rng.uniform(0.6, 1.3)), 0)
    o = G.obj(name, mats)
    o.matrix_world = Matrix.Translation((cx, cy, 0)) @ Matrix.Rotation(yaw, 4, "Z")
    return o


def town(M, seed=11):
    rng = random.Random(seed)
    walls = [M["brick_a"], M["brick_b"], M["brick_c"], M["stone"], M["brick_a"], M["brick_b"]]
    n = 0
    for row, (roff, t0, t1, fl) in enumerate(((34 + 7, 28.0, 136.0, (2, 4)), (34 + 27, 26.0, 137.0, (3, 5)), (34 + 50, 30.0, 137.0, (3, 6)))):
        t = t0
        rr = BAY_R + roff
        while t < t1:
            w = rng.uniform(8.5, 16.0)
            d = rng.uniform(11.0, 14.0)
            floors = rng.randint(*fl)
            dt = math.degrees(w / rr)
            tm = t + dt / 2
            c = bay_pt(tm, roff + rng.uniform(-0.8, 0.8))
            if tm > 118:
                floors = min(floors, 3)
            # the front (local -Y) faces the bay centre
            tr = math.radians(tm)
            yaw = math.atan2(math.sin(tr), math.cos(tr)) - math.pi / 2
            near = (c - Vector((0, 0, 0))).length < 150
            wall = rng.choice(walls)
            mats = [wall, M["trim"], M["glass"], M["glass_lit"], M["roof"], M["shutter"]]
            building("house_%d" % n, c.x, c.y, w, d, floors, yaw, mats, rng.randint(0, 99999), roof=rng.choice(("flat", "gable", "gable")),
                     lit=0.09, detail=near or row == 0)
            n += 1
            t += dt + (math.degrees(rng.uniform(4.0, 7.0) / rr) if rng.random() < 0.22 else math.degrees(0.15 / rr))


def crane(M, base, yaw, h=30.0, jib=34.0, luff=0.75):
    """An old level-luffing harbour crane, read as a silhouette: portal legs, a machinery house,
    an A-frame, a lattice jib."""
    G = Geo()
    s = 4.5
    for sx in (-1, 1):
        for sy in (-1, 1):
            G.tube((sx * s, sy * s, 0), (sx * s * 0.55, sy * s * 0.55, h * 0.36), 0.38, 0, seg=6)
    G.box((-s * 0.7, -s * 0.7, h * 0.36), (s * 0.7, s * 0.7, h * 0.40), 0)
    G.tube((0, 0, h * 0.40), (0, 0, h * 0.46), 1.6, 0, seg=12)
    G.box((-2.6, -4.2, h * 0.46), (2.6, 3.4, h * 0.60), 0)
    G.box((-1.6, 3.0, h * 0.60), (1.6, 3.4, h * 0.62), 0)
    apex = Vector((0, -1.0, h * 0.86))
    for sx in (-1, 1):
        G.tube((sx * 2.2, 2.6, h * 0.60), apex, 0.22, 0, seg=6)
        G.tube((sx * 2.2, -3.8, h * 0.60), apex, 0.22, 0, seg=6)
    foot = Vector((0, 3.2, h * 0.58))
    tip = foot + Vector((0, math.cos(luff) * jib, math.sin(luff) * jib))
    side = Vector((1, 0, 0))
    up = (tip - foot).normalized().cross(side)
    N = 9
    prevs = None
    for k in range(N + 1):
        f = k / N
        c = foot.lerp(tip, f)
        wd = 1.3 * (1 - f) + 0.25
        dp = 1.5 * math.sin(math.pi * min(1.0, f * 1.4 + 0.15)) * 0.8 + 0.2
        pts = [c + side * wd, c - side * wd, c + up * dp]
        if prevs:
            for a, b in zip(prevs, pts):
                G.tube(a, b, 0.11, 0, seg=5, caps=False)
            G.tube(prevs[0], pts[1], 0.07, 0, seg=4, caps=False)
            G.tube(prevs[1], pts[2], 0.07, 0, seg=4, caps=False)
            G.tube(prevs[2], pts[0], 0.07, 0, seg=4, caps=False)
        prevs = pts
    G.tube(apex, foot.lerp(tip, 0.62) + up * 1.0, 0.07, 0, seg=4)
    G.tube(tip, tip - Vector((0, 0, jib * 0.35)), 0.05, 0, seg=4)
    G.box((tip.x - 0.4, tip.y - 0.4, tip.z - jib * 0.35 - 1.0), (tip.x + 0.4, tip.y + 0.4, tip.z - jib * 0.35), 0)
    o = G.obj("crane", [M["crane"]])
    o.matrix_world = Matrix.Translation(base) @ Matrix.Rotation(yaw, 4, "Z")
    return o


def pod(M, loc, yaw, hatch_light=60.0, hatch_open=True):
    """The landed escape pod: a squat capsule on four legs. Warm white, graphite, ONE orange band,
    scorched from the base up; the hatch (local -Y) stands open with a warm cabin behind it."""
    G = Geo()
    prof = [(0.0, 0.42), (0.75, 0.46), (1.22, 0.62), (1.36, 0.86), (1.36, 1.02), (1.33, 1.02), (1.33, 1.20), (1.30, 1.20), (0.82, 2.62), (0.74, 2.72), (0.62, 2.72), (0.62, 2.86), (0.0, 2.90)]
    mis = [1, 1, 1, 1, 0, 2, 0, 0, 0, 1, 1, 1]
    G.lathe(prof, mis, seg=56)
    for k in range(4):
        a = math.pi / 4 + k * math.pi / 2
        c, s = math.cos(a), math.sin(a)
        G.tube((c * 1.25, s * 1.25, 1.05), (c * 2.0, s * 2.0, 0.10), 0.075, 3, seg=10)
        G.tube((c * 1.05, s * 1.05, 0.55), (c * 2.0, s * 2.0, 0.12), 0.05, 3, seg=8)
        G.tube((c * 2.0, s * 2.0, 0.0), (c * 2.0, s * 2.0, 0.07), 0.24, 1, seg=14)
        G.tube((c * 1.28, s * 1.28, 1.15), (c * 1.20, s * 1.20, 0.85), 0.12, 1, seg=10)
    # hatch tunnel (local -Y): a graphite frame standing proud of the hull, the cabin glow behind
    yo = -1.02
    G.box((-0.62, yo - 0.42, 0.72), (-0.50, yo + 0.3, 1.98), 1)
    G.box((0.50, yo - 0.42, 0.72), (0.62, yo + 0.3, 1.98), 1)
    G.box((-0.62, yo - 0.42, 1.88), (0.62, yo + 0.3, 2.00), 1)
    G.box((-0.62, yo - 0.42, 0.70), (0.62, yo + 0.3, 0.80), 1)
    if hatch_open:
        G.quad(Vector((-0.5, yo - 0.34, 0.8)), Vector((0.5, yo - 0.34, 0.8)), Vector((0.5, yo - 0.34, 1.9)), Vector((-0.5, yo - 0.34, 1.9)), 4)
        # the door, swung up
        Md = Matrix.Translation((0, yo - 0.42, 2.0)) @ Matrix.Rotation(math.radians(-18), 4, "X")
        G.box((-0.6, -1.18, -0.03), (0.6, 0.0, 0.05), 0, Md)
        G.box((-0.45, -1.0, -0.06), (0.45, -0.15, -0.03), 1, Md)
        # the ramp
        Mr = Matrix.Translation((0, yo - 0.40, 0.72)) @ Matrix.Rotation(math.radians(-20.5), 4, "X")
        G.box((-0.52, -2.0, -0.04), (0.52, 0.0, 0.02), 3, Mr)
        for x in (-0.5, 0.5):
            G.box((x - 0.03, -2.0, 0.02), (x + 0.03, 0.0, 0.06), 1, Mr)
    else:
        # shut for the descent and the touchdown: the door lies in its frame
        G.box((-0.5, yo - 0.40, 0.8), (0.5, yo - 0.34, 1.9), 0)
        G.box((-0.38, yo - 0.42, 1.0), (0.38, yo - 0.40, 1.7), 1)
    # a plain stencil plate and two small vents
    for a in (math.radians(35), math.radians(145)):
        c, s = math.cos(a), math.sin(a)
        Mv = Matrix.Translation((c * 1.17, s * 1.17, 1.55)) @ Matrix.Rotation(a, 4, "Z") @ Matrix.Rotation(math.radians(-18.7), 4, "Y")
        G.box((-0.02, -0.22, -0.12), (0.03, 0.22, 0.12), 1, Mv)
    o = G.obj("pod", [M["pod_paint"], M["pod_graphite"], M["pod_band"], M["pod_steel"], M["pod_cabin"]])
    o.data.polygons.foreach_set("use_smooth", [p.material_index in (0, 2) and len(p.vertices) == 4 for p in o.data.polygons])
    Mw = Matrix.Translation(loc) @ Matrix.Rotation(yaw, 4, "Z")
    o.matrix_world = Mw
    if hatch_light > 0 and hatch_open:
        # the cabin's spill onto the ramp and the ground: a small spot tucked under the lintel, where the
        # camera cannot see the lamp itself (the glow in the doorway is the cabin wall's own emission)
        ld = bpy.data.lights.new("cabin", "SPOT")
        ld.energy = hatch_light * 2.0
        ld.color = lin("#ffc98a")[:3]
        ld.shadow_soft_size = 0.03
        ld.spot_size = math.radians(150)
        ld.spot_blend = 0.8
        lo = link(bpy.data.objects.new("cabin", ld))
        lo.matrix_world = Mw @ Matrix.Translation((0, yo - 0.37, 1.84)) @ Matrix.Rotation(math.radians(40), 4, "X")
    return o


def workbench(M, loc, yaw):
    G = Geo()
    G.box((-0.95, -0.38, 0.12), (0.95, 0.38, 0.86), 0)
    G.box((-1.02, -0.44, 0.86), (1.02, 0.44, 0.93), 1)
    for x in (-0.85, 0.85):
        for y in (-0.3, 0.3):
            G.box((x - 0.05, y - 0.05, 0.0), (x + 0.05, y + 0.05, 0.12), 2)
    for x in (-0.62, 0.0, 0.62):
        G.box((x - 0.27, -0.40, 0.22), (x + 0.27, -0.38, 0.78), 3)
    G.box((-0.9, 0.30, 0.93), (0.9, 0.34, 1.45), 0)
    G.box((0.35, -0.2, 0.93), (0.7, 0.1, 1.1), 2)
    o = G.obj("workbench", [M["teal"], M["wood"], M["iron"], M["teal_dark"]])
    o.matrix_world = Matrix.Translation(loc) @ Matrix.Rotation(yaw, 4, "Z")
    return o


# ------------------------------------------------------------------ the set
def build_static(M, P, kind):
    # ground: an annular sector outside the bay circle
    G = Geo()
    t0, t1, n = 18.0, LAND_T1, 160
    radii = [0.5, 2.0, 6.0, 14.0, 34.0, 80.0, 200.0, 420.0]
    for i in range(n):
        ta, tb = t0 + (t1 - t0) * i / n, t0 + (t1 - t0) * (i + 1) / n
        for k in range(len(radii) - 1):
            G.quad(bay_pt(tb, radii[k]), bay_pt(ta, radii[k]), bay_pt(ta, radii[k + 1]), bay_pt(tb, radii[k + 1]), 0)
        # kerb stones and the quay wall
        G.quad(bay_pt(tb, 0.0, 0.14), bay_pt(ta, 0.0, 0.14), bay_pt(ta, 0.55, 0.14), bay_pt(tb, 0.55, 0.14), 1)
        G.quad(bay_pt(tb, 0.55, 0.14), bay_pt(ta, 0.55, 0.14), bay_pt(ta, 0.55, -0.05), bay_pt(tb, 0.55, -0.05), 1)
        G.quad(bay_pt(ta, 0.0, 0.14), bay_pt(tb, 0.0, 0.14), bay_pt(tb, 0.0, -4.0), bay_pt(ta, 0.0, -4.0), 2)
    G.obj("ground", [M["asphalt"], M["kerb"], M["quaywall"]])
    # the paved square with the old workbench
    G = Geo()
    G.box((-30, 7.5, -0.2), (-11, 23, 0.16), 0)
    G.obj("square", [M["paving"]])
    workbench(M, (-20.5, 12.0, 0.16), math.radians(-25))
    # sea
    G = Geo()
    G.quad(Vector((-3000, -3000, WATER_Z)), Vector((3000, -3000, WATER_Z)), Vector((3000, 400, WATER_Z)), Vector((-3000, 400, WATER_Z)), 0)
    G.obj("sea", [M["water"]])
    # breakwater from the west end of the quay, with a small beacon
    G = Geo()
    a = bay_pt(LAND_T1, 6.0, 0)
    dirb = Vector((-0.30, -0.954, 0))
    side = Vector((-dirb.y, dirb.x, 0))
    Lb = 170.0
    for k in range(42):
        p0, p1 = a + dirb * (Lb * k / 42), a + dirb * (Lb * (k + 1) / 42)
        hh = 1.5 + 0.25 * math.sin(k * 1.7)
        G.quad(p0 - side * 4 + Vector((0, 0, hh)), p1 - side * 4 + Vector((0, 0, hh)), p1 + side * 4 + Vector((0, 0, hh)), p0 + side * 4 + Vector((0, 0, hh)), 0)
        G.quad(p0 - side * 8 + Vector((0, 0, -3)), p1 - side * 8 + Vector((0, 0, -3)), p1 - side * 4 + Vector((0, 0, hh)), p0 - side * 4 + Vector((0, 0, hh)), 0)
        G.quad(p0 + side * 4 + Vector((0, 0, hh)), p1 + side * 4 + Vector((0, 0, hh)), p1 + side * 8 + Vector((0, 0, -3)), p0 + side * 8 + Vector((0, 0, -3)), 0)
    tipb = a + dirb * (Lb - 4)
    G.tube(tipb + Vector((0, 0, 1.5)), tipb + Vector((0, 0, 7.5)), 1.1, 0, r1=0.8, seg=12)
    G.tube(tipb + Vector((0, 0, 7.5)), tipb + Vector((0, 0, 8.6)), 0.6, 1, seg=10)
    G.obj("breakwater", [M["quaywall"], M["lamp_glass"]])
    # two cranes on the far quay
    crane(M, bay_pt(127.5, 9.0), math.radians(35), 30.0, 34.0, 0.80)
    crane(M, bay_pt(134.5, 8.0), math.radians(80), 27.0, 30.0, 0.62)
    town(M)
    # pilings along the quay and the stumps of an old jetty
    rng = random.Random(5)
    G = Geo()
    for t in np.arange(84.0, 100.0, 0.62):
        if rng.random() < 0.25:
            continue
        p = bay_pt(t + rng.uniform(-0.1, 0.1), -rng.uniform(0.9, 1.5))
        top = rng.uniform(-0.5, 0.75)
        lean = Vector((rng.uniform(-0.12, 0.12), rng.uniform(-0.12, 0.12), 0))
        G.tube(p + Vector((0, 0, -4)) - lean * 4, p + Vector((0, 0, top)) + lean * top, 0.17, 0, r1=0.15, seg=9)
    for jx in (-9.0, -11.6):
        for k in range(7):
            if rng.random() < 0.2:
                continue
            p = Vector((jx + rng.uniform(-0.15, 0.15), -13.0 - k * 2.6, 0))
            top = rng.uniform(-0.9, 0.5)
            G.tube(p + Vector((0, 0, -4)), p + Vector((rng.uniform(-0.1, 0.1), rng.uniform(-0.1, 0.1), top)), 0.18, 0, r1=0.15, seg=9)
    G.obj("pilings", [M["wetwood"]])
    # a rusted railing on the kerb, two bays standing, one leaning out
    G = Geo()
    for i, (tt, lean) in enumerate(((91.2, 0.0), (91.75, 0.0), (92.3, 0.06), (92.85, 0.42), (93.4, 0.5))):
        base = bay_pt(tt, 0.25, 0.14)
        out = (Vector((BAY_C[0], BAY_C[1], 0)) - base).normalized()
        topp = base + Vector((0, 0, 1.05 * math.cos(lean))) + out * 1.05 * math.sin(lean)
        G.tube(base, topp, 0.028, 0, seg=7)
        if i:
            for f in (1.0, 0.52):
                G.tube(prev_b.lerp(prev_t, f), base.lerp(topp, f), 0.022, 0, seg=6)
        prev_b, prev_t = base, topp
    # mooring bollards
    for tt in (86.5, 89.6, 94.6, 97.9, 101.5, 105.5):
        Mb = Matrix.Translation(bay_pt(tt, 1.1, 0.0))
        G.lathe([(0.0, 0.0), (0.24, 0.0), (0.20, 0.10), (0.15, 0.34), (0.22, 0.42), (0.22, 0.50), (0.0, 0.54)], [1] * 6, seg=14, M=Mb)
    G.obj("ironwork", [M["rust"], M["iron"]], smooth=False)
    # a buoy out in the bay, street lamps on the promenade
    P.place("ocean_buoy", Matrix.Translation((-34, -34, WATER_Z - 0.15)) @ Matrix.Rotation(0.12, 4, "X"))
    lamp_on = kind in ("dusk", "night", "dawn")
    for i, tt in enumerate((80.0, 86.0, 92.5, 98.5, 104.0, 110.0, 116.0, 124.0, 133.0)):
        p = bay_pt(tt, 31.0)
        P.place("street_lamp_01", Matrix.Translation(p) @ Matrix.Rotation(math.radians(tt + 90), 4, "Z"))
        if lamp_on and i in (1, 3, 4, 6, 8):
            ld = bpy.data.lights.new("lamp", "POINT")
            ld.energy = 260.0 if kind != "night" else 420.0
            ld.color = lin("#ffc98a")[:3]
            ld.shadow_soft_size = 0.12
            lo = link(bpy.data.objects.new("lamp", ld))
            lo.location = p + Vector((0, 0, 3.55))
    for tt in (95.5, 96.0):
        P.place("concrete_road_barrier", Matrix.Translation(bay_pt(tt, 24.0)) @ Matrix.Rotation(math.radians(tt + 3), 4, "Z"))


HEAPS = [
    # x, y, r, seed   (clear ground between them; the lane down the middle of the quay stays open)
    (-6.2, -5.6, 2.1, 1), (-8.5, 3.6, 1.7, 2), (-14.5, -2.2, 2.4, 3), (-3.4, 4.6, 1.0, 4), (-21.0, 3.8, 2.0, 5),
    (-24.0, -6.5, 2.6, 6), (-33.0, 1.0, 2.8, 7), (-41.0, -7.0, 2.2, 8), (-47.0, 5.0, 3.0, 9), (-58.0, -4.0, 3.2, 10),
    (-70.0, 4.0, 3.4, 11), (-36.0, 14.0, 2.4, 12), (-86.0, -6.0, 3.6, 13), (-102.0, -2.0, 4.0, 14), (-55.0, 16.0, 2.6, 15),
    (4.5, -7.2, 1.6, 16), (6.0, 8.0, 2.2, 17), (16.0, -4.0, 2.4, 18), (22.0, 6.0, 2.8, 19), (-12.0, 26.0, 2.0, 20),
    (-4.0, 17.0, 1.8, 21), (-76.0, 14.0, 3.0, 22), (-124.0, -14.0, 4.0, 23),
]


def materials(kind, clean_rects, wet=1.0, water_t=0.0):
    M = {}
    M["asphalt"] = ground_material(clean_rects, wet)
    M["paving"] = ground_material(clean_rects, wet, paving=True)
    M["kerb"] = box_material("kerb", "concrete_pavement", "#b3a39a", 1.6, 0.6, wet_base=False)
    M["quaywall"] = box_material("quaywall", "dirty_concrete", "#8f8278", 3.0, 0.6)
    M["brick_a"] = box_material("brick_a", "red_brick", "#b79488", 1.6, 0.85, ivy=0.55)
    M["brick_b"] = box_material("brick_b", "red_brick", "#8f7d78", 1.6, 0.85, ivy=0.25)
    M["brick_c"] = box_material("brick_c", "brick_wall_02", "#8d6a5c", 1.8, 0.85, ivy=0.75)
    M["stone"] = box_material("stone", "concrete_wall_008", "#a8958a", 3.0, 0.8, ivy=0.35)
    M["trim"] = box_material("trim", "concrete_pavement", "#b5a69a", 2.0, 0.7, wet_base=False, nstr=0.5)
    M["roof"] = noise_paint("roof", "#2e2c2c", "#3f3a38", 0.42, 0.8)
    M["shutter"] = noise_paint("shutter", "#3d4a46", "#5a4a3c", 0.6, 1.4, dirt_from_below=1.0)
    M["glass"] = glass_material("glass")
    M["glass_lit"] = glass_material("glass_lit", "#ffc98a", {"dusk": 2.6, "dawn": 2.0, "night": 2.2}[kind])
    M["water"] = water_material(kind, water_t)
    M["wetwood"] = box_material("wetwood", "rusty_metal_02", "#5b4a3c", 0.8, 0.5, nstr=0.6)
    M["rust"] = box_material("rust", "rusty_metal_02", "#b08060", 0.5, 0.7, wet_base=False)
    M["iron"] = noise_paint("iron", "#2b2d30", "#4a3a30", 0.55, 6.0, metal=0.6)
    M["crane"] = noise_paint("crane", "#3a3432", "#54463c", 0.7, 0.3)
    M["mound"] = box_material("mound", "rubble", "#cdbcae", 1.4, 0.9, wet_base=False)
    M["teal"] = noise_paint("teal", "#3f7f7a", "#6a5a48", 0.5, 5.0, dirt_from_below=0.5)
    M["teal_dark"] = noise_paint("teal_dark", "#356b66", "#5a4a3c", 0.5, 7.0)
    M["wood"] = noise_paint("wood", "#4a3c30", "#6a5440", 0.6, 9.0)
    M["lamp_glass"] = emit("lamp_glass", "#ffc98a", 3.0)
    M["pod_paint"] = noise_paint("pod_paint", "#d9d2c4", "#bdb3a2", 0.42, 3.0, dirt_from_below=0.9, scorch=1.0)
    M["pod_graphite"] = noise_paint("pod_graphite", "#2b2d30", "#3a3632", 0.5, 5.0, metal=0.4)
    M["pod_band"] = noise_paint("pod_band", "#d9772b", "#b8642a", 0.45, 6.0)
    M["pod_steel"] = noise_paint("pod_steel", "#77746e", "#5a5650", 0.38, 8.0, metal=0.9)
    M["pod_cabin"] = cabin_material({"dusk": 6.0, "dawn": 5.0, "night": 0.14}[kind])
    M["beam"] = beam_material(7.0)
    M["can"] = noise_paint("can", "#b23c2c", "#9a4a3a", 0.36, 40.0, metal=0.35)
    return M


def make_can(P, M, S, lumi_objs, lift, beam=None, tumble=0.0):
    """The crushed can at its spot, lifted by `lift` m; with the scoop beam from the nearer claw when
    it is off the ground. Returns the objects made (previz deletes and remakes them each frame)."""
    can = S["can"]
    made = []
    cxy = Vector((can["at"][0], can["at"][1], lift))
    if lift <= 0.02:
        Mc = Matrix.Translation((cxy.x, cxy.y, 0.035)) @ Matrix.Rotation(0.6, 4, "Z") @ Matrix.Rotation(math.radians(90), 4, "X") @ Matrix.Scale(1.5, 4) @ Matrix.Translation((0, 0, -0.06))
    else:
        Mc = Matrix.Translation(cxy) @ Matrix.Rotation(0.6 + tumble, 4, "Z") @ Matrix.Rotation(math.radians(64) + tumble * 0.4, 4, "X") @ Matrix.Scale(1.5, 4) @ Matrix.Translation((0, 0, -0.06))
    made += P.place("kit_can_crushed", Mc, mat=M["can"])
    if beam is None:
        beam = lift > 0.02
    if beam:
        wr = [o for o in lumi_objs if "arm_wrist" in o.name]
        hand = min((o.matrix_world.translation.copy() for o in wr), key=lambda p: (p - cxy).length)
        tgt = cxy if lift > 0.02 else Vector((cxy.x, cxy.y, 0.04))
        hand = hand + (tgt - hand).normalized() * 0.09
        G = Geo()
        G.tube(hand, tgt, 0.006, 0, r1=0.034, seg=20, caps=False)
        bo = G.obj("beam", [M["beam"]], smooth=True)
        bo.visible_shadow = False
        ld = bpy.data.lights.new("beamglow", "POINT")
        ld.energy = S.get("beam_glow", 1.6)
        ld.color = lin(LC.CYAN)[:3]
        ld.shadow_soft_size = 0.07
        lo = link(bpy.data.objects.new("beamglow", ld))
        lo.location = tgt + (hand - tgt).normalized() * 0.16 + Vector((0, 0, 0.05))
        made += [bo, lo]
    return made



# ------------------------------------------------------------------ presets
# lumi: (x, y, heading_deg): heading 0 faces +Y, 90 faces -X (west, down the quay)
PRESETS = {
    "first_steps": dict(kind="dusk", sun_az=197.0, lumi=(-3.0, 0.0, -78.0), head=(0.20, -0.35, 0.0), arm_l=(-1.0, -0.9, -0.2),
                        can=dict(at=(-2.52, 0.74), lift=0.40), clean=[(-2.05, 0.47, 1.55, 1.0, 3.0)], skip_heaps=(3,),
                        singles=[("kit_bottle_pet", -0.95, -0.55, 40), ("kit_paper_pile", -1.25, -1.05, 20), ("kit_keyboard", -0.85, 1.55, 70),
                                 ("can_rusted", -1.7, -0.75, 10), ("kit_can_crushed", -3.3, 1.5, 130), ("kit_paper_pile", -3.9, -1.3, 200),
                                 ("kit_ewaste_pile", -2.6, 1.75, 0), ("plastic_bottle_gallon", -4.4, 1.2, 60), ("kit_bottle_pet", -3.2, -1.15, 100),
                                 ("kit_box_crushed", -5.2, -1.9, 30), ("kit_crt_monitor", -5.6, 2.1, 250), ("kit_ewaste_pile", -1.5, 1.35, 90)],
                        cam=dict(loc=(0.60, 0.50, 0.60), target=(-3.0, 0.31, 0.24), lens=28, fstop=5.6, focus=3.5), bounce=(40.0, (2.5, 3.0, 1.3))),
    "first_look": dict(kind="dusk", sun_az=197.0, lumi=(0.0, 0.0, 90.0), head=(0.0, 0.0, 0.0), exposure=0.45,
                       cam=dict(loc=(11.0, 0.8, 4.4), target=(-39.0, -4.5, -2.6), lens=24)),
    "quay_dusk": dict(kind="dusk", sun_az=197.0, lumi=(-9.5, -1.2, 80.0), head=(-0.05, 0.3, 0.0), skip_heaps=(3,), exposure=0.45,
                      cam=dict(loc=(4.0, 0.2, 1.55), target=(-30.0, -3.0, 2.6), lens=28)),
    "pod_night": dict(kind="night", sun_az=140.0, lumi=(5.7, 1.3, 70.0), head=(-0.1, 0.0, 0.0), pod=True, skip_heaps=(16,),
                      cam=dict(loc=(-0.5, -2.4, 1.25), target=(9.0, 2.6, 2.25), lens=30)),
    "horizon": dict(kind="dawn", sun_az=262.0, lumi=(-16.0, -8.4, 172.0), head=(-0.08, 0.0, 0.0), skip_heaps=(2,),
                    cam=dict(loc=(-12.15, 3.17, 3.0), target=(-19.1, -46.3, -1.37), lens=32)),
    "s5_aerial": dict(kind="dusk", sun_az=197.0, lumi=None, pod=True, chute=True, hatch_open=False, exposure=1.5, cam=dict(loc=(128.0, -138.0, 62.0), target=(-110.0, 43.0, 20.0), lens=50)),
    "s6_touchdown": dict(kind="dusk", sun_az=197.0, lumi=None, pod=True, hatch_open=False, exposure=1.35, skip_heaps=(16,), cam=dict(loc=(-1.6, -0.6, 0.6), target=(10.0, 3.0, 2.3), lens=40)),
}
POD_AT = (10.0, 3.0, 0.0)
POD_YAW = math.radians(-72.0)     # the hatch (local -Y) looks west-south-west, toward the camera side


def build(preset, res=(480, 270), samples=48, sky_w=4096, water_t=0.0, overrides=None):
    _DEPTH.clear()
    S = dict(PRESETS[preset])
    if overrides:
        S.update(overrides)
    kind = S["kind"]
    sc = LC.reset(res[0], res[1], samples, threads=1)
    sc.cycles.adaptive_threshold = 0.015
    sc.cycles.sample_clamp_indirect = 8.0
    sc.cycles.sample_clamp_direct = 0.0
    # sky
    az = math.radians(S["sun_az"])
    # Blender's equirect lookup is u = 0.5 - atan2(y, x) / 2pi: half a turn from make_sky's own axis, so
    # the sky is painted with the sun half a turn round and lands where the sun lamp is.
    harbour_sky.SUN_AZ = az + math.pi
    os.makedirs(SCRATCH, exist_ok=True)
    skind = "dusk_gold" if kind == "dusk" else kind
    exr = os.path.join(SCRATCH, "sky2_%s_%d_%d.exr" % (skind, int(S["sun_az"]), sky_w))
    if not os.path.exists(exr):
        harbour_sky.save_exr(harbour_sky.make_sky(skind, sky_w), exr)
    w = sc.world
    w.use_nodes = True
    nt = w.node_tree
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    env = nt.nodes.new("ShaderNodeTexEnvironment")
    env.image = bpy.data.images.load(exr)
    bg = nt.nodes.new("ShaderNodeBackground")
    bg.inputs["Strength"].default_value = S.get("sky_gain", {"dusk": 1.0, "dawn": 1.0, "night": 1.8}[kind])
    wo = nt.nodes.new("ShaderNodeOutputWorld")
    nt.links.new(env.outputs[0], bg.inputs[0])
    nt.links.new(bg.outputs[0], wo.inputs[0])
    el = harbour_sky.PAL[kind]["sun_el"]
    sd = Vector((math.cos(az) * math.cos(el), math.sin(az) * math.cos(el), math.sin(el)))
    sun = bpy.data.lights.new("sun", "SUN")
    sun.energy = S.get("sun", {"dusk": 2.7, "dawn": 1.6, "night": 0.40}[kind])
    sun.color = lin({"dusk": "#ffb070", "dawn": "#ffc08a", "night": "#aebfe0"}[kind])[:3]
    sun.angle = math.radians(2.0 if kind != "night" else 1.0)
    so = link(bpy.data.objects.new("sun", sun))
    so.rotation_euler = sd.to_track_quat("Z", "Y").to_euler()
    sc.view_settings.exposure = S.get("exposure", {"dusk": 0.7, "dawn": 0.25, "night": 2.3}[kind])
    sc.view_settings.look = "AgX - Medium High Contrast" if kind != "night" else "AgX - Base Contrast"

    M = materials(kind, S.get("clean", ()), S.get("wet", 1.0), water_t)
    P = Props()
    H = dict(M=M, P=P, S=S)
    P.load_kit()
    for nm in ("Television_01", "cardboard_box_01", "plastic_crate_01", "trashbag", "wooden_crate_02", "vintage_microwave", "Barrel_01", "cement_bag",
               "industrial_pastic_container", "old_tyre", "metal_jerrycan", "boombox", "plastic_monobloc_chair_01", "plastic_bottle_gallon",
               "can_rusted", "classic_laptop", "ocean_buoy", "street_lamp_01", "concrete_road_barrier"):
        P.load_ph(nm)
    P.load_ph("wine_bottles_01", split=True)
    build_static(M, P, kind)
    skip = set(S.get("skip_heaps", ()))
    for i, (x, y, r, seed) in enumerate(HEAPS):
        if i not in skip:
            heap(P, M["mound"], x, y, r, seed)
    rs = random.Random(77)
    for (name, x, y, yaw) in S.get("singles", ()):
        R = Matrix.Rotation(math.radians(yaw), 4, "Z")
        z = -0.004
        if name in LIE:
            R = R @ Matrix.Rotation(math.pi / 2, 4, "X")
            z = LIE[name] - 0.008
        P.place(name, Matrix.Translation((x, y, z)) @ R)
    if S.get("pod"):
        H["pod"] = pod(M, POD_AT, POD_YAW, hatch_light={"dusk": 80.0, "dawn": 60.0, "night": 240.0}[kind], hatch_open=S.get("hatch_open", True))
    if S.get("chute"):
        # the drogue: a small ribbed canopy (warm white, one orange gore ring) on eight lines
        G = Geo()
        top = Vector((POD_AT[0], POD_AT[1], 2.9))
        R, zc = 2.3, 9.2
        prof = [(R * math.sin(math.radians(a)), zc + R * 0.62 * math.cos(math.radians(a))) for a in (90, 78, 62, 44, 24, 8)]
        G.lathe(prof, [0, 2, 0, 0, 0], seg=24, M=Matrix.Translation((POD_AT[0], POD_AT[1], 0)))
        for k in range(8):
            a = k * math.pi / 4
            G.tube(top, Vector((POD_AT[0] + R * math.cos(a), POD_AT[1] + R * math.sin(a), zc)), 0.012, 1, seg=4, caps=False)
        H["chute"] = G.obj("chute", [M["pod_paint"], M["pod_graphite"], M["pod_band"]], smooth=True)
        H["chute_base"] = H["chute"].matrix_world.copy()
    # Lumi
    if S.get("lumi"):
        lx, ly, hd = S["lumi"]
        LM = LC.build_materials(eye_energy=S.get("eye", 1.0), glow=S.get("glow", 1.0))
        parts = LC.load_parts(LM)
        root = Matrix.Translation((lx, ly, S.get("hover", 0.03))) @ Matrix.Rotation(math.radians(hd), 4, "Z")
        objs = LC.place(parts, root, head=S.get("head", (0, 0, 0)), arm_r=S.get("arm_r"), arm_l=S.get("arm_l"))
        LC.hover_light(root, power=S.get("hover_light", 2.5))
        H["lumi_objs"] = objs
        can = S.get("can")
        if can:
            H["can_objs"] = make_can(P, M, S, objs, can["lift"])
        root_e = link(bpy.data.objects.new("lumi_root", None))
        for o in objs + [o for o in bpy.data.objects if o.name.startswith("hover")]:
            o.parent = root_e
        H["lumi_root"] = root_e
    if S.get("bounce"):
        pw, loc = S["bounce"]
        lx, ly, _ = S["lumi"]
        LC.area("bounce", loc, (lx, ly, 0.8), 2.2, pw, lin("#ffd9b0"), visible=False)
    c = S["cam"]
    cam = LC.camera(c["loc"], c["target"], lens=c.get("lens", 35), fstop=c.get("fstop"), focus=c.get("focus"))
    cam.data.sensor_width = 36.0
    cam.data.clip_start = 0.05
    cam.data.clip_end = 5000
    H["cam"] = cam
    return sc, H


_DEPTH = {}


def render(sc, out, depth=True):
    """Beauty, then the depth pass (camera distance as emission, 0..DEPTH_MAX); state is put back."""
    LC.render(out)
    if not depth:
        return
    if "mat" not in _DEPTH:
        m = bpy.data.materials.new("depth")
        m.use_nodes = True
        nt = m.node_tree
        for n in list(nt.nodes):
            nt.nodes.remove(n)
        g = NT(nt)
        o = g.n("ShaderNodeOutputMaterial")
        cd = g.n("ShaderNodeCameraData")
        em = g.n("ShaderNodeEmission")
        g.link(g.math("DIVIDE", cd.outputs["View Distance"], DEPTH_MAX, clamp=True), em.inputs["Color"])
        g.link(em.outputs[0], o.inputs[0])
        _DEPTH["mat"] = m
        w2 = bpy.data.worlds.new("depth_world")
        w2.use_nodes = True
        for n in w2.node_tree.nodes:
            if n.type == "BACKGROUND":
                n.inputs[0].default_value = (1, 1, 1, 1)
                n.inputs[1].default_value = 1.0
        _DEPTH["world"] = w2
    vs, cy, st = sc.view_settings, sc.cycles, sc.render.image_settings
    keep = (sc.world, cy.samples, cy.use_denoising, cy.use_adaptive_sampling, vs.view_transform, vs.look, vs.exposure, st.color_mode, st.color_depth)
    lights = [ob for ob in sc.objects if ob.type == "LIGHT" and not ob.hide_render]
    dofs = [(c, c.dof.use_dof) for c in bpy.data.cameras]
    bpy.context.view_layer.material_override = _DEPTH["mat"]
    sc.world = _DEPTH["world"]
    for ob in lights:
        ob.hide_render = True
    for c, _ in dofs:
        c.dof.use_dof = False
    cy.samples, cy.use_denoising, cy.use_adaptive_sampling = 8, False, False
    vs.view_transform, vs.look, vs.exposure = "Raw", "None", 0.0
    st.color_mode, st.color_depth = "BW", "16"
    LC.render(out[:-4] + "_depth.png")
    bpy.context.view_layer.material_override = None
    for ob in lights:
        ob.hide_render = False
    for c, d in dofs:
        c.dof.use_dof = d
    sc.world, cy.samples, cy.use_denoising, cy.use_adaptive_sampling = keep[0], keep[1], keep[2], keep[3]
    vs.view_transform = keep[4]
    vs.look = keep[5]
    vs.exposure = keep[6]
    st.color_mode, st.color_depth = keep[7], keep[8]


def ease(t):
    t = min(1.0, max(0.0, t))
    return t * t * (3 - 2 * t)


def lerp(a, b, t):
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def animate(sc, H, name, outdir, fps=12, only=None):
    """Previz: one build, then a frame loop. Frames go to outdir/f%04d.png (+ _depth)."""
    S, M, P, cam = H["S"], H["M"], H["P"], H["cam"]
    os.makedirs(outdir, exist_ok=True)

    def aim_cam(loc, target):
        cam.location = loc
        LC.aim(cam, target)

    if name == "s9_first_steps":
        dur = 6.0
        lx, ly, hd = S["lumi"]
        fwd = Vector((-math.sin(math.radians(hd)), math.cos(math.radians(hd)), 0))
        c0, t0 = Vector(S["cam"]["loc"]), Vector(S["cam"]["target"])
        clean_nodes = [n for m in (M["asphalt"], M["paving"]) for n in m.node_tree.nodes if n.name == "CleanAmt"]
    elif name == "s8_first_look":
        dur = 8.0
        c1, t1 = Vector(S["cam"]["loc"]), Vector(S["cam"]["target"])
        c0, t0 = Vector((2.3, 0.62, 1.30)), Vector((-12.0, -1.6, 0.9))
    elif name == "s6_touchdown":
        dur = 3.0
        pod_o = H["pod"]
        base = pod_o.matrix_world.copy()
    elif name == "s5_harbour":
        dur = 6.0
        pod_o = H["pod"]
        base = pod_o.matrix_world.copy()
        c0, c1 = Vector((150.0, -160.0, 108.0)), Vector((128.0, -138.0, 62.0))
    n = int(round(dur * fps))
    for f in range(n):
        if only is not None and f not in only:
            continue
        t = f / fps
        if name == "s9_first_steps":
            glide = 1.0 - ease(t / 2.0)                       # 2 m in the first 2 s
            H["lumi_root"].location = -fwd * 2.0 * glide + Vector((0, 0, 0.012 * math.sin(t * 2.4)))
            bpy.context.view_layer.update()
            for o in H.get("can_objs", []):
                d = o.data
                bpy.data.objects.remove(o)
            lift = S["can"]["lift"] * ease((t - 2.2) / 1.1)   # the beam takes it at 2.0 s
            H["can_objs"] = make_can(P, M, S, H["lumi_objs"], lift, beam=t >= 2.0, tumble=0.5 * ease((t - 2.2) / 3.0))
            for nd in clean_nodes:
                nd.outputs[0].default_value = ease((t - 2.3) / 0.5)
            k = 0.55 * glide
            tilt = ease((t - 4.0) / 2.0)
            aim_cam(c0 - fwd * 2.0 * k, t0 - fwd * 2.0 * k + Vector((0, 0, 0.30 * (1 - tilt))))
        elif name == "s8_first_look":
            k = ease((t - 0.4) / 4.1)                         # the crane tops out at 4.5 s
            dr = 0.012 * max(0.0, t - 4.5)
            aim_cam(c0.lerp(c1, k) + Vector((dr * 2, 0, dr)), t0.lerp(t1, k))
            H["lumi_root"].location = Vector((0.9 * (1 - ease(t / 1.6)), 0, 0.012 * math.sin(t * 2.4)))
        elif name == "s6_touchdown":
            if t < 1.1:
                z = 2.6 * (1 - t / 1.1) ** 1.6
            else:
                u = t - 1.1
                z = -0.30 * math.exp(-u * 5.0) * math.cos(u * 9.0) * (1 if u < 1.2 else 0)   # 0.3 m of compression, a small rebound
                z = max(z, -0.30) * 0.35
            pod_o.matrix_world = Matrix.Translation((0, 0, z)) @ base
        elif name == "s5_harbour":
            k = t / dur
            z = 46.0 * (1 - k) ** 1.15 + 1.5
            pod_o.matrix_world = Matrix.Translation((0, 0, z)) @ base
            if "chute" in H:
                H["chute"].matrix_world = Matrix.Translation((0, 0, z)) @ H["chute_base"]
                H["chute"].hide_render = z < 6.0
            aim_cam(c0.lerp(c1, k), Vector((POD_AT[0] - 120.0, POD_AT[1] + 40.0, 20.0 + z * 0.6)))
        render(sc, os.path.join(outdir, "f%04d.png" % f))


if __name__ == "__main__":
    a = sys.argv[1:]
    preset, out = a[0], a[1]
    res = (480, 270)
    samples = 48
    sky_w = 4096
    wt = 0.0
    ov = {}
    anim = None
    only = None
    border = None
    i = 2
    while i < len(a):
        if a[i] == "--res":
            res = tuple(int(x) for x in a[i + 1].split("x"))
        elif a[i] == "--samples":
            samples = int(a[i + 1])
        elif a[i] == "--sky":
            sky_w = int(a[i + 1])
        elif a[i] == "--water-t":
            wt = float(a[i + 1])
        elif a[i] == "--border":
            border = [float(x) for x in a[i + 1].split(",")]
        elif a[i] == "--anim":
            anim = a[i + 1]
        elif a[i] == "--only":
            only = [int(x) for x in a[i + 1].split(",")]
        elif a[i] == "--set":
            k, v = a[i + 1].split("=", 1)
            ov[k] = eval(v)
        i += 2
    sc, H = build(preset, res, samples, sky_w, wt, ov)
    if border:
        # re-render one region only (x0,y0,x1,y1 in 0..1, y up); the rest of the frame is left empty
        sc.render.use_border = True
        sc.render.use_crop_to_border = False
        sc.render.border_min_x, sc.render.border_min_y, sc.render.border_max_x, sc.render.border_max_y = border
    if anim:
        animate(sc, H, anim, out, only=only)
    else:
        render(sc, out)
    print("done", out)
