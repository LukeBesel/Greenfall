"""The unified harbour set of the opening film's ground half (S5-S9), round 2.

Blender 5.3 as a module (`import bpy`), Cycles CPU. One set from the best of the two round-1 sets:
round 1's `source/harbour` layout idea (quay, sea on the left looking west, low sun over the cranes)
and `harbour/scripts` buildings (windows set into the brick with sills and lintels), rebuilt lean so
a 960x540 frame renders in seconds.

Layout (Z up, metres). The pod's landing point is the origin and its door faces west (-X).
The quay is dark wet asphalt from y = QUAY_S (the sea wall) to y = KERB_Y, then a kerb and paving up
to the house fronts at y = FRONT_Y. The sea is south (-Y), open to the ocean; a breakwater lies far
out. The quay runs west to a mole at x = MOLE_X that carries the two cranes. The sun is low in the
west-south-west, so looking down the quay is looking into the light.

Use: `import gset; rig = gset.start(...)` FIRST (it resets Blender and builds the real Lumi from
art/ext/opening/lumi/build_lumi.py), then `gset.build(...)`.
"""
import math
import os
import random
import sys

import bpy
import bmesh
import numpy as np
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
OPENING = os.path.abspath(os.path.join(HERE, "..", ".."))
REPO = os.path.abspath(os.path.join(OPENING, "..", "..", ".."))
PH = os.path.join(REPO, "art", "vendor", "polyhaven")
sys.path.insert(0, os.path.join(OPENING, "lumi"))
sys.path.insert(0, os.path.join(OPENING, "source", "shared"))
import build_lumi as BL  # noqa: E402  (the real Lumi; not edited)
import pod as POD        # noqa: E402

SCRATCH = "/tmp/gf2/ground"
LUMI_SCALE = 0.88        # Lumi against the pod: she has to pass its 1.18 m door
QUAY_S = -8.0
KERB_Y = 9.0
FRONT_Y = 15.0
WATER_Z = -1.7
MOLE_X = -150.0
SUN_AZ = math.radians(180 + 14)     # direction TO the sun, from +X counter-clockwise
SUN_EL = math.radians(7.5)


def srgb(h, a=1.0):
    return POD.srgb(h, a)


def sun_vec():
    return Vector((math.cos(SUN_AZ) * math.cos(SUN_EL), math.sin(SUN_AZ) * math.cos(SUN_EL), math.sin(SUN_EL)))


# ------------------------------------------------------------------------------- scene start
def start(res=(960, 540), samples=16, pose="rest", glow=1.0, lumi=True):
    """Reset Blender, build Lumi (or nothing), set the render up. Returns the rig (or None)."""
    rig = None
    if lumi:
        rig = BL.assemble(pose)
        BL.materials(rig, glow)
        rig["root"].scale = (LUMI_SCALE,) * 3
    else:
        bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'
    c = sc.cycles
    c.device = 'CPU'
    c.samples = samples
    c.use_adaptive_sampling = False
    try:
        c.use_light_tree = False
        c.use_fast_gi = True
        c.fast_gi_method = 'REPLACE'
        c.ao_bounces_render = 1
    except Exception as e:
        print('[gset] fast gi:', e)
    c.use_denoising = True
    c.denoiser = 'OPENIMAGEDENOISE'
    try:
        c.denoising_prefilter = 'FAST'
        c.denoising_quality = 'FAST'
    except Exception:
        pass
    c.max_bounces = 3
    c.diffuse_bounces = 1
    c.glossy_bounces = 2
    c.transmission_bounces = 2
    c.transparent_max_bounces = 10
    c.caustics_reflective = False
    c.caustics_refractive = False
    c.sample_clamp_indirect = 4.0
    c.blur_glossy = 0.5
    c.seed = 3
    c.use_animated_seed = False        # same pattern every frame: the denoised noise does not boil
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
    return rig


# ------------------------------------------------------------------------------- sky
def _fbm(n, beta, seed):
    rng = np.random.default_rng(seed)
    f = np.fft.fftfreq(n)
    fx, fy = np.meshgrid(f, f)
    k = np.sqrt(fx * fx + fy * fy)
    k[0, 0] = 1.0
    spec = (rng.normal(size=(n, n)) + 1j * rng.normal(size=(n, n))) / k ** (beta / 2 + 0.5)
    spec[0, 0] = 0
    a = np.real(np.fft.ifft2(spec))
    a = (a - a.mean()) / a.std()
    return a.astype(np.float32)


def _samp(tex, u, v):
    n = tex.shape[0]
    x = (u % 1.0) * n
    y = (v % 1.0) * n
    x0 = np.floor(x).astype(np.int32) % n
    y0 = np.floor(y).astype(np.int32) % n
    x1 = (x0 + 1) % n
    y1 = (y0 + 1) % n
    fx = x - np.floor(x)
    fy = y - np.floor(y)
    return (tex[y0, x0] * (1 - fx) * (1 - fy) + tex[y0, x1] * fx * (1 - fy) + tex[y1, x0] * (1 - fx) * fy + tex[y1, x1] * fx * fy)


def _ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def make_sky(W=2048, cover=0.74, seed=5):
    """Golden low sun through broken cloud: a cool blue-grey upper sky, a bright warm horizon, two
    cloud decks with lit edges. Returns float32 (H, W, 3), row 0 at the bottom (Blender order)."""
    H = W // 2
    u = (np.arange(W, dtype=np.float32) + 0.5) / W
    v = (np.arange(H, dtype=np.float32) + 0.5) / H
    phi = (u - 0.5) * 2 * np.pi
    el = (v - 0.5) * np.pi
    P, E = np.meshgrid(phi, el)
    ce = np.cos(E)
    dx, dy, dz = np.cos(P) * ce, -np.sin(P) * ce, np.sin(E)      # Blender's equirect: u = 0.5 looks down +X
    sd = sun_vec()
    cosang = np.clip(dx * sd.x + dy * sd.y + dz * sd.z, -1, 1)
    ang = np.degrees(np.arccos(cosang))
    elc = np.maximum(np.degrees(E), 0.0)
    # azimuth distance from the sun, 0..1
    az = np.degrees(np.arccos(np.clip((dx * sd.x + dy * sd.y) / np.maximum(np.hypot(dx, dy) * math.hypot(sd.x, sd.y), 1e-5), -1, 1))) / 180.0
    zen = np.array([0.10, 0.17, 0.32], np.float32)
    mid = np.array([0.20, 0.27, 0.40], np.float32)
    hor_sun = np.array([1.0, 0.47, 0.15], np.float32) * 2.1
    hor_far = np.array([0.50, 0.46, 0.47], np.float32) * 0.75
    w_h = np.exp(-(az / 0.40) ** 2)[..., None]
    hor = hor_sun * w_h + hor_far * (1 - w_h)
    t1 = (1 - np.exp(-elc / 11.0))[..., None]
    t2 = _ss(10, 65, elc)[..., None]
    sky = hor * (1 - t1) + (mid * (1 - t2) + zen * t2) * t1
    warm = np.array([1.0, 0.58, 0.27], np.float32)
    glow = (1.0 * np.exp(-ang / 7.0) + 0.35 * np.exp(-ang / 30.0))[..., None] * warm
    sky = sky + glow
    # clouds on a flat deck: the direction's hit point on a plane, so they bunch toward the horizon
    f1 = _fbm(1024, 2.2, seed)
    f2 = _fbm(1024, 2.0, seed + 9)
    f3 = _fbm(512, 1.7, seed + 4)
    zz = np.maximum(dz, 0.0) + 0.05
    px, py = dx / zz, dy / zz
    d1 = _samp(f1, px * 0.11 + 0.13, py * 0.11 + 0.4) + 0.5 * _samp(f2, px * 0.33, py * 0.33) + 0.22 * _samp(f3, px * 1.0, py * 1.0)
    thr = 0.30 - (cover - 0.5) * 2.0
    c1 = _ss(thr, thr + 0.32, d1)                           # the broken lower deck
    thick = _ss(thr + 0.12, thr + 1.15, d1)[..., None]      # dark cores, bright thin rims
    d2 = _samp(f2, px * 0.03 + 0.7, py * 0.09 + 0.2) + 0.3 * _samp(f3, px * 0.3, py * 0.45)
    c2 = _ss(0.3, 1.6, d2) * 0.3                            # thin high streaks
    near = np.exp(-ang / 42.0)[..., None]
    lit = warm * (0.45 + 2.4 * near) + np.array([0.70, 0.64, 0.60], np.float32) * 0.55 * (1 - near)
    body = np.array([0.115, 0.125, 0.16], np.float32) * (0.75 + 0.7 * t2) + warm * 0.32 * near
    ccol = lit * (1 - thick) + body * thick
    hi = lit * 0.45 + mid * 0.55
    sky = sky * (1 - c2[..., None]) + hi * c2[..., None]
    a1 = (c1 * _ss(0.3, 4.0, elc))[..., None]
    sky = sky * (1 - a1) + ccol * a1
    # the sun: a small hard warm-white disc, dimmed where cloud crosses it
    disc = (np.exp(-(ang / 0.9) ** 4) * 34.0)[..., None] * np.array([1.0, 0.86, 0.66], np.float32)
    sky = sky + disc * (1 - 0.8 * a1)
    # low haze band and the ground half
    hz = np.exp(-elc / 1.6)[..., None]
    sky = sky * (1 - 0.5 * hz) + (hor * 0.9 + glow * 0.5) * 0.5 * hz
    below = (np.degrees(E) < 0)[..., None]
    gcol = np.array([0.075, 0.065, 0.06], np.float32) + 0.05 * hor * np.exp(np.minimum(np.degrees(E), 0) / 4.0)[..., None]
    sky = np.where(below, gcol, sky)
    return sky.astype(np.float32)


def world(strength=1.0, W=2048, cover=0.74, seed=5, rot_deg=0.0):
    sky = make_sky(W, cover, seed)
    H = W // 2
    img = bpy.data.images.new("gf_sky", W, H, alpha=False, float_buffer=True)
    rgba = np.ones((H, W, 4), np.float32)
    rgba[..., :3] = sky
    img.pixels.foreach_set(rgba.ravel())
    os.makedirs(SCRATCH, exist_ok=True)
    path = os.path.join(SCRATCH, "sky_%d_%d_%d.exr" % (W, int(cover * 100), seed))
    img.filepath_raw = path
    img.file_format = 'OPEN_EXR'
    img.save()
    bpy.data.images.remove(img)
    img = bpy.data.images.load(path)
    w = bpy.data.worlds.new("gf_world")
    w.use_nodes = True
    nt = w.node_tree
    bg = nt.nodes["Background"]
    env = nt.nodes.new("ShaderNodeTexEnvironment")
    env.image = img
    if rot_deg:
        tc = nt.nodes.new("ShaderNodeTexCoord")
        mp = nt.nodes.new("ShaderNodeMapping")
        mp.inputs["Rotation"].default_value = (0, 0, math.radians(rot_deg))
        nt.links.new(tc.outputs["Generated"], mp.inputs["Vector"])
        nt.links.new(mp.outputs["Vector"], env.inputs["Vector"])
    nt.links.new(env.outputs["Color"], bg.inputs["Color"])
    bg.inputs["Strength"].default_value = strength
    bpy.context.scene.world = w
    try:
        w.cycles.sampling_method = 'MANUAL'
        w.cycles.sample_map_resolution = 512
    except Exception:
        pass
    return w


def sun_lamp(strength=4.5, col="#ffb070", angle_deg=3.0):
    d = bpy.data.lights.new("Sun", 'SUN')
    d.energy = strength
    d.color = srgb(col)[:3]
    d.angle = math.radians(angle_deg)
    o = bpy.data.objects.new("Sun", d)
    bpy.context.scene.collection.objects.link(o)
    o.rotation_euler = (-sun_vec()).to_track_quat('-Z', 'Y').to_euler()
    return o


# ------------------------------------------------------------------------------- material kit
class G:
    """A small node-graph helper."""

    def __init__(self, name):
        self.m = bpy.data.materials.new(name)
        self.m.use_nodes = True
        self.t = self.m.node_tree
        self.b = self.t.nodes["Principled BSDF"]

    def n(self, kind, **kw):
        x = self.t.nodes.new(kind)
        for k, v in kw.items():
            setattr(x, k, v)
        return x

    def l(self, a, b):
        self.t.links.new(a, b)

    def _put(self, sock, v):
        if isinstance(v, (int, float)):
            sock.default_value = (v, v, v, 1.0) if sock.type == 'RGBA' else v
        elif isinstance(v, (tuple, list)):
            sock.default_value = tuple(v) if len(v) == 4 else (*v, 1.0)
        else:
            self.l(v, sock)

    def set(self, name, v):
        self._put(self.b.inputs[name], v)

    def math(self, op, a, b=None, clamp=False):
        x = self.n("ShaderNodeMath", operation=op, use_clamp=clamp)
        self._put(x.inputs[0], a)
        if b is not None:
            self._put(x.inputs[1], b)
        return x.outputs[0]

    def mix(self, fac, a, b, blend='MIX'):
        x = self.n("ShaderNodeMix", data_type='RGBA', blend_type=blend)
        self._put(x.inputs[0], fac)
        self._put(x.inputs[6], a)
        self._put(x.inputs[7], b)
        return x.outputs[2]

    def ramp(self, v, lo, hi, a=0.0, b=1.0):
        x = self.n("ShaderNodeMapRange", clamp=True)
        self._put(x.inputs[0], v)
        x.inputs[1].default_value = lo
        x.inputs[2].default_value = hi
        x.inputs[3].default_value = a
        x.inputs[4].default_value = b
        return x.outputs[0]

    def noise(self, vec, scale, detail=3.0, rough=0.55, w=None):
        x = self.n("ShaderNodeTexNoise")
        if w is not None:
            x.noise_dimensions = '4D'
            x.inputs["W"].default_value = w
        if vec is not None:
            self.l(vec, x.inputs["Vector"])
        x.inputs["Scale"].default_value = scale
        x.inputs["Detail"].default_value = detail
        x.inputs["Roughness"].default_value = rough
        return x

    def pos(self):
        return self.n("ShaderNodeNewGeometry").outputs["Position"]

    def obj(self):
        return self.n("ShaderNodeTexCoord").outputs["Object"]

    def img(self, folder, kind, vec, scale, box=False, noncolor=None):
        p = os.path.join(PH, "textures", folder, "%s_%s_1k.jpg" % (folder, kind))
        x = self.n("ShaderNodeTexImage")
        x.image = bpy.data.images.load(p, check_existing=True)
        if noncolor if noncolor is not None else kind != "diff":
            x.image.colorspace_settings.name = 'Non-Color'
        if box:
            x.projection = 'BOX'
            x.projection_blend = 0.15
        mp = self.n("ShaderNodeMapping")
        mp.inputs["Scale"].default_value = (scale, scale, scale)
        self.l(vec, mp.inputs["Vector"])
        self.l(mp.outputs["Vector"], x.inputs["Vector"])
        return x.outputs["Color"]

    def nmap(self, col, strength=1.0):
        x = self.n("ShaderNodeNormalMap")
        x.inputs["Strength"].default_value = strength
        self.l(col, x.inputs["Color"])
        return x.outputs["Normal"]

    def bump(self, h, strength=0.3, dist=0.02, normal=None):
        x = self.n("ShaderNodeBump")
        x.inputs["Strength"].default_value = strength
        x.inputs["Distance"].default_value = dist
        self.l(h, x.inputs["Height"])
        if normal is not None:
            self.l(normal, x.inputs["Normal"])
        return x.outputs["Normal"]


def m_plain(name, col, rough=0.6, metal=0.0, coat=0.0):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    g = G(name)
    g.set("Base Color", col if not isinstance(col, str) else srgb(col))
    g.set("Roughness", rough)
    g.set("Metallic", metal)
    g.set("Coat Weight", coat)
    return g.m


def m_ground(clean=None):
    """Dark wet asphalt with a dusty grime film, damp patches and puddles that mirror the sky.
    clean: (x0, y0, x1, y1) of the cell Lumi cleans; the material then carries a Value node
    "clean_r" (0 = dirty .. about 1.2 = the whole cell clean) that a shot keyframes."""
    g = G("gf_asphalt")
    P = g.pos()
    diff = g.img("asphalt_02", "diff", P, 0.42)
    nor = g.img("asphalt_02", "nor_gl", P, 0.42)
    big = g.noise(P, 0.42, 2.0, 0.6).outputs["Fac"]          # puddles
    med = g.noise(P, 0.7, 2.0, 0.62).outputs["Fac"]          # grime film
    fine = g.noise(P, 14.0, 0.0, 0.5).outputs["Fac"]         # grit flecks
    pud = g.ramp(big, 0.60, 0.62)
    damp = g.ramp(big, 0.46, 0.60)
    grime = g.ramp(med, 0.42, 0.66)
    if clean:
        x0, y0, x1, y1 = clean
        s = g.n("ShaderNodeSeparateXYZ")
        g.l(P, s.inputs[0])
        cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
        ex = g.math('SUBTRACT', (x1 - x0) / 2, g.math('ABSOLUTE', g.math('SUBTRACT', s.outputs[0], cx)))
        ey = g.math('SUBTRACT', (y1 - y0) / 2, g.math('ABSOLUTE', g.math('SUBTRACT', s.outputs[1], cy)))
        inside = g.ramp(g.math('MINIMUM', ex, ey), 0.0, 0.012)          # a crisp edge
        val = g.n("ShaderNodeValue")
        val.name = "clean_r"
        val.outputs[0].default_value = 0.0
        dist = g.n("ShaderNodeVectorMath", operation='DISTANCE')
        g.l(P, dist.inputs[0])
        dist.inputs[1].default_value = (cx, cy, 0.0)
        wob = g.math('ADD', dist.outputs["Value"], g.math('MULTIPLY', g.math('SUBTRACT', fine, 0.5), 0.10))
        wipe = g.ramp(g.math('SUBTRACT', val.outputs[0], wob), 0.0, 0.05)
        cl = g.math('MULTIPLY', inside, wipe)
        nearc = g.ramp(dist.outputs["Value"], 0.9, 3.6, 1.0, 0.0)       # the cell lies in a dusty stretch
        pud = g.math('MULTIPLY', pud, g.math('SUBTRACT', 1.0, g.ramp(dist.outputs["Value"], 1.2, 2.2, 1.0, 0.0)))
        grime = g.math('MAXIMUM', grime, g.math('MULTIPLY', nearc, g.ramp(med, 0.2, 0.6, 0.55, 1.0)))
        damp = g.math('MULTIPLY', damp, g.math('SUBTRACT', 1.0, g.math('MULTIPLY', nearc, 0.7)))
        film_k = g.math('ADD', 0.55, g.math('MULTIPLY', nearc, 0.35))
    else:
        cl = None
        film_k = 0.55
    grime = g.math('MULTIPLY', grime, g.math('SUBTRACT', 1.0, pud))
    a = g.mix(1.0, diff, (0.50, 0.49, 0.50), 'MULTIPLY')                 # asphalt, a touch cool
    a = g.mix(g.math('MULTIPLY', damp, 0.55), a, (0.035, 0.036, 0.04), 'MIX')
    dusty = g.mix(g.ramp(fine, 0.55, 0.75), (0.105, 0.085, 0.068), (0.22, 0.18, 0.135))
    gr_amt = g.math('MULTIPLY', grime, film_k)
    base_film = g.math('ADD', gr_amt, 0.10, clamp=True)                   # a thin film everywhere
    base_film = g.math('MULTIPLY', base_film, g.math('SUBTRACT', 1.0, pud))
    rough = g.math('ADD', g.ramp(damp, 0.0, 1.0, 0.50, 0.16), g.math('MULTIPLY', grime, 0.42))
    rough = g.mix(pud, rough, 0.012)
    if cl is not None:
        base_film = g.math('MULTIPLY', base_film, g.math('SUBTRACT', 1.0, cl))
        a = g.mix(g.math('MULTIPLY', cl, 0.75), a, (0.018, 0.02, 0.024))
        rough_s = g.mix(cl, rough, g.ramp(fine, 0.3, 0.8, 0.035, 0.12))
    else:
        rough_s = rough
    col = g.mix(base_film, a, dusty)
    col = g.mix(pud, col, (0.20, 0.23, 0.28))                          # puddles: a mirror for the sky
    g.set("Base Color", col)
    g.set("Metallic", g.math('MULTIPLY', pud, 0.7))
    g.set("Roughness", rough_s)
    nstr = g.math('MULTIPLY', g.math('SUBTRACT', 1.0, pud), 1.1)
    if cl is not None:
        nstr = g.math('MULTIPLY', nstr, g.math('SUBTRACT', 1.0, g.math('MULTIPLY', cl, 0.55)))
    nm = g.n("ShaderNodeNormalMap")
    g.l(nor, nm.inputs["Color"])
    g.l(nstr, nm.inputs["Strength"])
    g.set("Normal", nm.outputs["Normal"])
    g.set("Specular IOR Level", 0.6)
    return g.m


def m_paving():
    g = G("gf_paving")
    P = g.pos()
    diff = g.img("concrete_pavement", "diff", P, 0.3)
    nor = g.img("concrete_pavement", "nor_gl", P, 0.3)
    big = g.noise(P, 0.16, 4.0, 0.6).outputs["Fac"]
    damp = g.ramp(big, 0.45, 0.62)
    col = g.mix(1.0, diff, (0.62, 0.55, 0.52), 'MULTIPLY')
    col = g.mix(g.math('MULTIPLY', damp, 0.5), col, (0.05, 0.048, 0.05))
    g.set("Base Color", col)
    g.set("Roughness", g.ramp(damp, 0, 1, 0.7, 0.18))
    g.set("Normal", g.nmap(nor, 0.8))
    return g.m


def m_brick(name, tint, scale=0.55, folder="red_brick", windows=False):
    g = G(name)
    O = g.obj()
    diff = g.img(folder, "diff", O, scale, box=True)
    nor = g.img(folder, "nor_gl", O, scale, box=True)
    s = g.n("ShaderNodeSeparateXYZ")
    g.l(g.pos(), s.inputs[0])
    soot = g.noise(O, 0.35, 1.0, 0.65).outputs["Fac"]
    col = g.mix(1.0, diff, tint, 'MULTIPLY')
    col = g.mix(g.ramp(soot, 0.45, 0.75, 0.0, 0.55), col, (0.035, 0.03, 0.03))
    low = g.ramp(s.outputs[2], 0.0, 2.2, 0.5, 0.0)                       # damp and dirt climb from the street
    col = g.mix(low, col, (0.03, 0.028, 0.026))
    rough = 0.82
    if windows:
        # plain far blocks: a window grid painted on the walls (no geometry), so they are not bare boxes
        so = g.n("ShaderNodeSeparateXYZ")
        g.l(O, so.inputs[0])
        sn = g.n("ShaderNodeSeparateXYZ")
        g.l(g.n("ShaderNodeTexCoord").outputs["Normal"], sn.inputs[0])
        along = g.mix(g.ramp(g.math('ABSOLUTE', sn.outputs[0]), 0.45, 0.55), so.outputs[0], so.outputs[1])
        fx = g.math('FRACT', g.math('DIVIDE', g.math('ADD', along, 100.0), 3.1))
        fz = g.math('FRACT', g.math('DIVIDE', so.outputs[2], 3.2))
        wx = g.math('MULTIPLY', g.ramp(fx, 0.30, 0.32), g.ramp(fx, 0.68, 0.70, 1.0, 0.0))
        wz = g.math('MULTIPLY', g.ramp(fz, 0.28, 0.30), g.ramp(fz, 0.80, 0.82, 1.0, 0.0))
        wall = g.ramp(g.math('ABSOLUTE', sn.outputs[2]), 0.3, 0.4, 1.0, 0.0)
        win = g.math('MULTIPLY', g.math('MULTIPLY', wx, wz), wall)
        col = g.mix(win, col, (0.012, 0.014, 0.018))
        rough = g.ramp(win, 0.0, 1.0, 0.82, 0.12)
    g.set("Base Color", col)
    g.set("Roughness", rough)
    g.set("Normal", g.nmap(nor, 1.0))
    return g.m


def m_stone():
    g = G("gf_stone")
    O = g.obj()
    n = g.noise(O, 3.0, 4.0, 0.6).outputs["Fac"]
    g.set("Base Color", g.mix(n, (0.20, 0.165, 0.14), (0.34, 0.28, 0.24)))
    g.set("Roughness", 0.8)
    g.set("Normal", g.bump(n, 0.2, 0.02))
    return g.m


def m_glass_window():
    g = G("gf_window")
    n = g.noise(g.obj(), 0.8, 2.0, 0.5).outputs["Fac"]
    g.set("Base Color", (0.012, 0.014, 0.017))
    g.set("Roughness", g.ramp(n, 0.4, 0.7, 0.04, 0.35))                  # dusty panes, some still bright
    g.set("Specular IOR Level", 0.8)
    return g.m


def m_water(t=0.0):
    """The sea: grey-green, always reflecting the sky. Value node "t" moves the waves."""
    g = G("gf_water")
    P = g.pos()
    val = g.n("ShaderNodeValue")
    val.name = "t"
    val.outputs[0].default_value = t
    mp = g.n("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (1.0, 2.2, 1.0)                   # wave crests lie along the quay
    g.l(P, mp.inputs["Vector"])
    # two wave trains sliding across each other (3D noise moved in Z: cheap, and it never repeats)
    def train(scale, speed, detail):
        c = g.n("ShaderNodeCombineXYZ")
        g.l(g.math('MULTIPLY', val.outputs[0], speed), c.inputs[2])
        add = g.n("ShaderNodeVectorMath", operation='ADD')
        g.l(mp.outputs["Vector"], add.inputs[0])
        g.l(c.outputs[0], add.inputs[1])
        return g.noise(add.outputs[0], scale, detail, 0.55)
    n1 = train(0.55, 0.5, 1.0)
    n2 = train(2.4, 1.1, 0.0)
    h = g.math('ADD', n1.outputs["Fac"], g.math('MULTIPLY', n2.outputs["Fac"], 0.35))
    g.set("Base Color", (0.035, 0.062, 0.066))                         # grey-green body under the sky's mirror
    g.set("Roughness", 0.07)
    g.set("Specular IOR Level", 0.8)
    g.set("Normal", g.bump(h, 0.55, 0.12))
    return g.m


def m_wood():
    g = G("gf_wetwood")
    O = g.obj()
    mp = g.n("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (8.0, 8.0, 0.6)
    g.l(O, mp.inputs["Vector"])
    n = g.noise(mp.outputs["Vector"], 2.0, 4.0, 0.6).outputs["Fac"]
    g.set("Base Color", g.mix(n, (0.028, 0.022, 0.018), (0.10, 0.075, 0.055)))
    g.set("Roughness", g.ramp(n, 0.3, 0.7, 0.25, 0.7))
    g.set("Normal", g.bump(n, 0.5, 0.02))
    return g.m


def m_rust(name="gf_rust", teal=0.0):
    g = G(name)
    O = g.obj()
    n = g.noise(O, 5.0, 5.0, 0.65).outputs["Fac"]
    paint = (0.10, 0.20, 0.19) if teal else (0.07, 0.065, 0.06)
    g.set("Base Color", g.mix(g.ramp(n, 0.40, 0.62), paint, (0.21, 0.075, 0.03)))
    g.set("Roughness", 0.75)
    g.set("Metallic", 0.3)
    g.set("Normal", g.bump(n, 0.3, 0.01))
    return g.m


def m_card(name, col):
    g = G(name)
    n = g.noise(g.obj(), 3.0, 3.0, 0.6).outputs["Fac"]
    c = srgb(col)
    g.set("Base Color", g.mix(n, (c[0] * 0.45, c[1] * 0.42, c[2] * 0.4), c[:3]))
    g.set("Roughness", 0.8)
    return g.m


def m_ivy():
    g = G("gf_ivy")
    oi = g.n("ShaderNodeObjectInfo")
    n = g.noise(g.obj(), 9.0, 2.0, 0.5).outputs["Fac"]
    g.set("Base Color", g.mix(n, srgb("#22331a")[:3], srgb("#4f6a32")[:3]))
    g.set("Roughness", 0.85)
    g.set("Specular IOR Level", 0.2)
    return g.m


def m_haze(name, col, alpha, top=70.0):
    """A camera-only sheet of air: emission mixed with transparency, thinning with height."""
    g = G(name)
    for nn in list(g.t.nodes):
        g.t.nodes.remove(nn)
    out = g.n("ShaderNodeOutputMaterial")
    s = g.n("ShaderNodeSeparateXYZ")
    g.l(g.n("ShaderNodeNewGeometry").outputs["Position"], s.inputs[0])
    a = g.ramp(s.outputs[2], 0.0, top, alpha, 0.0)
    em = g.n("ShaderNodeEmission")
    em.inputs["Color"].default_value = (*col, 1)
    em.inputs["Strength"].default_value = 1.0
    tr = g.n("ShaderNodeBsdfTransparent")
    mx = g.n("ShaderNodeMixShader")
    g.l(a, mx.inputs[0])
    g.l(tr.outputs[0], mx.inputs[1])
    g.l(em.outputs[0], mx.inputs[2])
    g.l(mx.outputs[0], out.inputs["Surface"])
    return g.m


# ------------------------------------------------------------------------------- mesh kit
class Geo:
    def __init__(self):
        self.bm = bmesh.new()

    def quad(self, a, b, c, d, mi=0):
        try:
            f = self.bm.faces.new([self.bm.verts.new(p) for p in (a, b, c, d)])
            f.material_index = mi
        except ValueError:
            pass

    def box(self, lo, hi, mi=0, M=None):
        x0, y0, z0 = lo
        x1, y1, z1 = hi
        P = [Vector(p) for p in ((x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0), (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1))]
        if M is not None:
            P = [M @ p for p in P]
        for a, b, c, d in ((0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7), (4, 5, 6, 7), (3, 2, 1, 0)):
            self.quad(P[a], P[b], P[c], P[d], mi)

    def cyl(self, a, b, r, mi=0, segs=10, r2=None):
        m, ln = POD._between(a, b)
        POD._cyl(self.bm, r, ln, m, mi, segs, r2)

    def obj(self, name, mats, smooth=False, parent=None):
        me = bpy.data.meshes.new(name)
        bmesh.ops.remove_doubles(self.bm, verts=self.bm.verts, dist=0.0005)
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        self.bm.to_mesh(me)
        self.bm.free()
        for m in mats:
            me.materials.append(m)
        if smooth:
            for p in me.polygons:
                p.use_smooth = True
        o = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(o)
        if parent is not None:
            o.parent = parent
        return o


def inst(src, loc, yaw=0.0, scale=1.0, name=None):
    o = bpy.data.objects.new(name or src.name + "_i", src.data)
    bpy.context.scene.collection.objects.link(o)
    o.location = loc
    o.rotation_euler = (0, 0, yaw)
    o.scale = (scale,) * 3 if isinstance(scale, (int, float)) else scale
    return o


# ------------------------------------------------------------------------------- buildings
def facade_mesh(name, w, floors, depth, rng, M, shop=True, gable=False, detail=True):
    """A brick house, origin at the middle of its front foot, front facing -Y. Windows are real
    holes 0.22 m deep with stone sills and lintels; the ground floor has doors and shop openings.
    Slots: 0 brick, 1 stone, 2 glass, 3 dark (inside), 4 roof, 5 boards, 6 awning."""
    g = Geo()
    fh = 3.2
    H = floors * fh
    bays = max(2, int(round(w / 3.1)))
    bw = w / bays
    x0 = -w / 2
    rec = 0.22
    if not detail:
        g.box((x0, 0, 0), (x0 + w, depth, H), 0)
    else:
        for fl in range(floors):
            z0 = fl * fh
            for b in range(bays):
                bx = x0 + b * bw
                ground = fl == 0
                if ground and shop:
                    door = rng.random() < 0.3
                    ww, wh, sill = (1.1, 2.3, 0.0) if door else (bw - 0.9, 2.2, 0.55)
                else:
                    ww, wh, sill = 1.15, 1.75, 0.85
                    if fl == floors - 1:
                        wh = 1.45
                a, bq = bx + (bw - ww) / 2, bx + (bw + ww) / 2
                s, t = z0 + sill, z0 + sill + wh
                # wall round the hole
                g.quad((bx, 0, z0), (a, 0, z0), (a, 0, z0 + fh), (bx, 0, z0 + fh), 0)
                g.quad((bq, 0, z0), (bx + bw, 0, z0), (bx + bw, 0, z0 + fh), (bq, 0, z0 + fh), 0)
                if sill > 0:
                    g.quad((a, 0, z0), (bq, 0, z0), (bq, 0, s), (a, 0, s), 0)
                g.quad((a, 0, t), (bq, 0, t), (bq, 0, z0 + fh), (a, 0, z0 + fh), 0)
                # reveals
                g.quad((a, 0, s), (a, rec, s), (a, rec, t), (a, 0, t), 0)
                g.quad((bq, rec, s), (bq, 0, s), (bq, 0, t), (bq, rec, t), 0)
                g.quad((a, rec, t), (bq, rec, t), (bq, 0, t), (a, 0, t), 0)
                g.quad((a, 0, s), (bq, 0, s), (bq, rec, s), (a, rec, s), 1)
                # what is in the hole: glass, boards, or a dark gap
                r = rng.random()
                mi = 2 if r < 0.72 else (5 if r < 0.86 else 3)
                g.quad((a, rec, s), (bq, rec, s), (bq, rec, t), (a, rec, t), mi)
                if mi == 2:      # a frame cross
                    g.box((a, rec - 0.04, s), (a + 0.06, rec, t), 1)
                    g.box((bq - 0.06, rec - 0.04, s), (bq, rec, t), 1)
                    g.box(((a + bq) / 2 - 0.03, rec - 0.04, s), ((a + bq) / 2 + 0.03, rec, t), 1)
                    g.box((a, rec - 0.04, s + wh * 0.55), (bq, rec, s + wh * 0.55 + 0.05), 1)
                # sill and lintel standing proud
                if sill > 0:
                    g.box((a - 0.1, -0.09, s - 0.1), (bq + 0.1, 0.02, s), 1)
                g.box((a - 0.14, -0.04, t), (bq + 0.14, 0.02, t + 0.24), 1)
                if ground and shop and not (ww < 1.2) and rng.random() < 0.45:
                    # a sagging awning over the shop window
                    az = t + 0.3
                    drop = rng.uniform(0.5, 0.8)
                    g.quad((a - 0.2, 0.0, az), (bq + 0.2, 0.0, az), (bq + 0.2, -1.3, az - drop), (a - 0.2, -1.3, az - drop), 6)
                    g.quad((a - 0.2, -1.3, az - drop), (bq + 0.2, -1.3, az - drop), (bq + 0.2, -1.3, az - drop - 0.22), (a - 0.2, -1.3, az - drop - 0.22), 6)
            # a stone string course between floors
            if fl > 0:
                g.box((x0, -0.05, z0 - 0.08), (x0 + w, 0.0, z0 + 0.06), 1)
        # sides, back
        g.quad((x0, depth, 0), (x0, 0, 0), (x0, 0, H), (x0, depth, H), 0)
        g.quad((x0 + w, 0, 0), (x0 + w, depth, 0), (x0 + w, depth, H), (x0 + w, 0, H), 0)
        g.quad((x0 + w, depth, 0), (x0, depth, 0), (x0, depth, H), (x0 + w, depth, H), 0)
        # plinth
        g.box((x0, -0.06, 0), (x0 + w, 0.0, 0.5), 1)
    # cornice and roof
    g.box((x0 - 0.12, -0.2, H), (x0 + w + 0.12, depth + 0.05, H + 0.3), 1)
    if gable:
        rz = H + 0.3
        rh = min(depth * 0.32, 3.2)
        g.quad((x0 - 0.2, -0.3, rz), (x0 + w + 0.2, -0.3, rz), (x0 + w + 0.2, depth / 2, rz + rh), (x0 - 0.2, depth / 2, rz + rh), 4)
        g.quad((x0 + w + 0.2, depth + 0.1, rz), (x0 - 0.2, depth + 0.1, rz), (x0 - 0.2, depth / 2, rz + rh), (x0 + w + 0.2, depth / 2, rz + rh), 4)
        for sx in (x0, x0 + w):
            f = g.bm.faces.new([g.bm.verts.new(p) for p in ((sx, 0, rz), (sx, depth, rz), (sx, depth / 2, rz + rh))])
            f.material_index = 0
    else:
        g.box((x0, 0.0, H + 0.3), (x0 + w, depth, H + 0.75), 0)       # parapet block
        g.box((x0 + 0.3, 0.3, H + 0.72), (x0 + w - 0.3, depth - 0.3, H + 0.76), 4)
        if rng.random() < 0.6:
            sx = rng.uniform(x0 + 1.5, x0 + w - 3.5)
            g.box((sx, depth * 0.4, H + 0.7), (sx + 2.2, depth * 0.4 + 2.6, H + 2.9), 0)   # stair head
    for _ in range(rng.randint(1, 3)):
        cx = rng.uniform(x0 + 0.8, x0 + w - 1.4)
        cy = rng.uniform(depth * 0.35, depth * 0.7)
        top = H + (3.6 if gable else 2.2) + rng.uniform(0, 0.8)
        g.box((cx, cy, H), (cx + 0.7, cy + 0.9, top), 0)
        g.box((cx - 0.06, cy - 0.06, top), (cx + 0.76, cy + 0.96, top + 0.12), 1)
    return g.obj(name, M)


def ivy_mesh(name, mat, rng, w=5.0, h=7.0, n=1700):
    """A hanging mass of ivy: small tilted leaves, thick in the middle, ragged at the edge."""
    g = Geo()
    for _ in range(n):
        u = rng.gauss(0, 0.33)
        v = rng.random() ** 0.7
        width = (0.35 + 0.65 * math.sin(min(v * 1.25, 1.0) * math.pi) ** 0.6)
        x = u * w * 0.5 * width + 0.5 * math.sin(v * 9 + u * 4) * 0.3
        z = v * h
        s = rng.uniform(0.09, 0.2)
        M = Matrix.Translation((x, -rng.uniform(0.02, 0.14), z)) @ Matrix.Rotation(rng.uniform(-0.9, 0.9), 4, 'X') @ Matrix.Rotation(rng.uniform(0, 6.28), 4, 'Y') @ Matrix.Rotation(rng.uniform(-0.7, 0.7), 4, 'Z')
        g.quad(M @ Vector((-s, 0, -s)), M @ Vector((s, 0, -s * 0.6)), M @ Vector((s * 0.7, 0, s)), M @ Vector((-s * 0.7, 0, s * 0.8)), 0)
    me = bpy.data.meshes.new(name)
    g.bm.to_mesh(me)
    g.bm.free()
    me.materials.append(mat)
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    return o


def town(M, rng, x_from=45.0, x_to=-235.0, rows=1, back_rows=3, far=False):
    """The house row along the quay, with taller blocks behind and (far=True) the whole town for
    the aerial. Returns nothing; everything is instanced from a few meshes."""
    bricks = [M["brick_a"], M["brick_b"], M["brick_c"]]
    kinds = []
    for k in range(7):
        w = rng.choice((9.4, 12.5, 12.5, 15.6, 18.7))
        fl = rng.choice((3, 3, 4, 4, 5))
        mats = [bricks[k % 3], M["stone"], M["window"], M["dark"], M["roof"], M["boards"], M["awning_a"] if k % 2 else M["awning_b"]]
        o = facade_mesh("house%d" % k, w, fl, rng.choice((10.0, 12.0)), rng, mats, shop=True, gable=(k % 3 == 1))
        o.hide_render = True
        kinds.append((o, w, fl))
    simple = []
    for k in range(5):
        w = rng.choice((12.0, 16.0, 20.0, 26.0))
        fl = rng.choice((3, 4, 5, 6))
        mats = [M["brick_far" if k % 2 else "brick_far2"], M["stone"], M["window"], M["dark"], M["roof"], M["boards"], M["awning_a"]]
        o = facade_mesh("block%d" % k, w, fl, 14.0, rng, mats, detail=False, gable=(k % 2 == 0))
        o.hide_render = True
        simple.append((o, w, fl))
    ivy = [ivy_mesh("ivy%d" % k, M["ivy"], rng, rng.uniform(4, 7), rng.uniform(6, 10)) for k in range(3)]
    for o in ivy:
        o.hide_render = True
    # front row
    x = x_from
    n = 0
    while x > x_to:
        o, w, fl = rng.choice(kinds)
        if rng.random() < 0.07 and x < -30:
            x -= rng.uniform(4.0, 7.0)           # a lane between houses
        c = inst(o, (x - w / 2, FRONT_Y, 0.0), 0.0, name="h%d" % n)
        if rng.random() < 0.4 and x > -120:
            iv = rng.choice(ivy)
            inst(iv, (x - rng.uniform(1.5, w - 1.5), FRONT_Y - 0.02, 0.0), 0.0, (1, 1, min(1.0, fl * 3.2 / 10.0)))
        x -= w + 0.02
        n += 1
    # rows behind: plain blocks, only their upper floors and roofs show
    for r in range(back_rows if not far else 16):
        y = FRONT_Y + 22.0 + r * 26.0
        x = x_from + 30 + rng.uniform(0, 8)
        while x > x_to - 60:
            o, w, fl = rng.choice(simple)
            if rng.random() < 0.18:
                x -= rng.uniform(5, 14)
            inst(o, (x - w / 2, y + rng.uniform(-2, 2), 0.0), rng.choice((0.0, math.pi)), (1, 1, rng.uniform(0.9, 1.25)))
            x -= w + 0.05
    return kinds, simple, ivy


# ------------------------------------------------------------------------------- props and heaps
class Props:
    """Nameable junk: the game's junk kit (junk_kit.glb) and Poly Haven CC0 props, instanced."""

    PH_BIG = ["cardboard_box_01", "plastic_crate_01", "wooden_crate_02", "Television_01", "trashbag", "old_tyre",
              "Barrel_01", "metal_jerrycan", "vintage_microwave"]
    PH_SMALL = ["plastic_bottle_gallon", "can_rusted", "classic_laptop"]

    def __init__(self, ph=True):
        self.lib = {}
        self._kit()
        if ph:
            for n in self.PH_BIG + self.PH_SMALL:
                try:
                    self._ph(n)
                except Exception as e:      # a missing vendor model is not worth a failed shot
                    print("[gset] no", n, e)

    def _reg(self, name, objs):
        bpy.context.view_layer.update()
        mn = Vector((1e9,) * 3)
        mx = Vector((-1e9,) * 3)
        for o in objs:
            for c in o.bound_box:
                p = o.matrix_world @ Vector(c)
                mn = Vector(map(min, mn, p))
                mx = Vector(map(max, mx, p))
        off = Matrix.Translation((-(mn.x + mx.x) / 2, -(mn.y + mx.y) / 2, -mn.z))
        parts = []
        for o in objs:
            parts.append((o, off @ o.matrix_world))
            o.hide_render = True
        self.lib[name] = (parts, mx - mn)

    def _kit(self):
        d = os.path.join(REPO, "art", "models", "junk")
        g = G("junk_kit")
        uv = g.n("ShaderNodeTexCoord").outputs["UV"]

        def im(fn, nc):
            x = g.n("ShaderNodeTexImage")
            x.image = bpy.data.images.load(os.path.join(d, fn), check_existing=True)
            if nc:
                x.image.colorspace_settings.name = 'Non-Color'
            g.l(uv, x.inputs["Vector"])
            return x.outputs["Color"]
        g.set("Base Color", im("junk_kit_albedo.png", False))
        orm = g.n("ShaderNodeSeparateColor")
        g.l(im("junk_kit_orm.png", True), orm.inputs[0])
        g.set("Roughness", orm.outputs[1])
        g.set("Metallic", orm.outputs[2])
        g.set("Normal", g.nmap(im("junk_kit_normal.png", True), 1.0))
        self.kitmat = g.m
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=os.path.join(d, "junk_kit.glb"))
        for o in set(bpy.data.objects) - before:
            if o.type == 'MESH' and o.name.endswith("_lod0"):
                o.data.materials.clear()
                o.data.materials.append(g.m)
                self._reg("kit_" + o.name[:-5], [o])
            else:
                o.hide_render = True

    def _ph(self, name):
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=os.path.join(PH, "models", name, name + "_1k.gltf"))
        new = [o for o in set(bpy.data.objects) - before]
        self._reg(name, sorted([o for o in new if o.type == 'MESH'], key=lambda o: o.name))
        for o in new:
            o.hide_render = True

    def size(self, name):
        return self.lib[name][1]

    def place(self, name, M, mat=None):
        out = []
        for o, local in self.lib[name][0]:
            c = bpy.data.objects.new(o.name + "_p", o.data)
            if mat is not None:
                c.data = o.data.copy()
                c.data.materials.clear()
                c.data.materials.append(mat)
            bpy.context.scene.collection.objects.link(c)
            c.matrix_world = M @ local
            out.append(c)
        return out


LIE = {"kit_bottle_pet": 0.03, "plastic_bottle_gallon": 0.07, "old_tyre": 0.1, "can_rusted": 0.045, "kit_can_crushed": 0.03}
FLAT = {"kit_paper_pile", "kit_ewaste_pile", "kit_keyboard", "classic_laptop", "trashbag", "kit_tarp_heap"}
THEMES = {
    "ewaste": (["kit_crt_monitor", "kit_pc_case", "Television_01", "kit_crt_monitor", "kit_pc_case", "vintage_microwave"], ["kit_keyboard", "kit_ewaste_pile", "classic_laptop", "kit_keyboard"]),
    "boxes": (["kit_box_open", "kit_box_crushed", "cardboard_box_01", "wooden_crate_02", "kit_crate_parts", "kit_box_open"], ["kit_paper_pile", "kit_bottle_pet", "kit_can_crushed", "kit_paper_pile"]),
    "yard": (["plastic_crate_01", "old_tyre", "Barrel_01", "metal_jerrycan", "trashbag", "kit_tarp_heap", "trashbag"], ["plastic_bottle_gallon", "can_rusted", "kit_bottle_pet", "kit_can_crushed"]),
}


def heap(P, cx, cy, r, seed, theme="ewaste", density=1.0, M=None):
    """A heap you can name the things in: big items packed in the middle (some stacked on others),
    small ones spilling round the skirt, flat cardboard under and beside it. No mound: the ground
    stays asphalt right up to the things, and the ground past ~1.2 r is left clear."""
    rng = random.Random(seed)
    big, small = THEMES[theme]
    big = [b for b in big if b in P.lib]
    small = [s for s in small if s in P.lib]
    placed = []

    def put(name, x, y, z=0.0, lean=True):
        sz = P.size(name)
        R = Matrix.Rotation(rng.uniform(0, 6.28), 4, 'Z')
        lift = 0.0
        if name in LIE:
            R = R @ Matrix.Rotation(math.pi / 2 + rng.uniform(-0.1, 0.1), 4, 'X')
            lift = LIE[name]
        elif name not in FLAT and lean and rng.random() < 0.3:
            R = R @ Matrix.Rotation(math.pi / 2 * rng.choice((-1, 1)), 4, rng.choice("XY")) @ Matrix.Translation((0, 0, -sz.z / 2))
            lift = min(sz.x, sz.y) / 2
        elif name not in FLAT:
            R = Matrix.Rotation(rng.uniform(0.0, 0.16), 4, Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), 0)).normalized()) @ R
        s = rng.uniform(0.95, 1.12)
        P.place(name, Matrix.Translation((cx + x, cy + y, z + lift - rng.uniform(0.0, 0.015))) @ R @ Matrix.Scale(s, 4))
        return sz

    n_big = int((4 + r * r * 4.2) * density)
    tries = 0
    while len(placed) < n_big and tries < 600 and big:
        tries += 1
        name = rng.choice(big)
        d = r * 0.7 * rng.random() ** 0.75
        a = rng.uniform(0, 6.28)
        x, y = d * math.cos(a) * 1.25, d * math.sin(a) * 0.85
        rad = max(P.size(name).x, P.size(name).y) * 0.5
        if any(math.hypot(x - px, y - py) < (rad + pr) * 0.72 for px, py, pr, _ in placed):
            continue
        sz = put(name, x, y)
        placed.append((x, y, rad, sz.z))
    # a second layer on the biggest things in the middle
    for px, py, pr, ph in sorted(placed, key=lambda q: math.hypot(q[0], q[1]))[:max(2, int(n_big * 0.45))]:
        if ph > 0.2 and pr > 0.2 and big:
            name = rng.choice(big)
            if P.size(name).x < pr * 2.6:
                put(name, px + rng.uniform(-0.08, 0.08), py + rng.uniform(-0.08, 0.08), ph * 0.92, lean=False)
    for _ in range(int((6 + r * r * 5.0) * density)):
        if not small:
            break
        name = rng.choice(small)
        d = r * (0.3 + 0.9 * rng.random() ** 0.9)
        a = rng.uniform(0, 6.28)
        put(name, d * math.cos(a) * 1.25, d * math.sin(a) * 0.85)
    # flattened cardboard and paper on the ground
    if M is not None:
        g = Geo()
        for _ in range(int(3 + r * 2.5)):
            d = r * (0.2 + 1.0 * rng.random())
            a = rng.uniform(0, 6.28)
            w, h = rng.uniform(0.3, 0.8), rng.uniform(0.25, 0.6)
            Mx = Matrix.Translation((cx + d * math.cos(a) * 1.25, cy + d * math.sin(a) * 0.85, 0.006 + rng.random() * 0.01)) @ Matrix.Rotation(rng.uniform(0, 6.28), 4, 'Z')
            mi = rng.choice((0, 0, 1))
            g.box((-w / 2, -h / 2, 0), (w / 2, h / 2, 0.006), mi, Mx)
        g.obj("flats", [M["card"], M["paper"]])


def far_dressing(M, seed):
    """For the aerial: pale drifts of trash in the streets and on the quay (instanced clumps of
    boxes, so they read as heaps from 100 m, not confetti), and a second breakwater beyond the mole."""
    rng = random.Random(seed + 40)
    clumps = []
    for k in range(5):
        g = Geo()
        r = rng.uniform(1.5, 2.6)
        for _ in range(int(14 + r * 12)):
            d = r * rng.random() ** 0.9
            a = rng.uniform(0, 6.28)
            sx, sy, sz = rng.uniform(0.5, 1.3), rng.uniform(0.4, 1.1), rng.uniform(0.3, 1.1) * (1.25 - d / r)
            Mx = Matrix.Translation((d * math.cos(a) * 1.3, d * math.sin(a) * 0.8, 0)) @ Matrix.Rotation(rng.uniform(0, 6.28), 4, 'Z')
            g.box((-sx / 2, -sy / 2, 0), (sx / 2, sy / 2, sz), rng.choice((0, 0, 1, 1, 2, 3)), Mx)
        o = g.obj("drift%d" % k, [M["card"], M["paper"], M["pale"], M["rust"]])
        o.hide_render = True
        clumps.append(o)
    n = 0
    for _ in range(420):
        x = rng.uniform(-420, 180)
        if rng.random() < 0.3:
            y = rng.uniform(QUAY_S + 1.5, KERB_Y - 1.0)          # on the quay
            if -75 < x < 20:
                continue                                         # the hand-placed heaps live here
        else:
            row = rng.randint(0, 14)
            y = FRONT_Y + 12.0 + row * 26.0 + rng.uniform(-3.0, 4.0)   # in the streets between the rows
        inst(rng.choice(clumps), (x, y, 0.0), rng.uniform(0, 6.28), rng.uniform(0.7, 1.5), name="drift_i%d" % n)
        n += 1
    g = Geo()
    x, y = -330.0, -88.0
    while x > -760:
        w = rng.uniform(9, 16)
        g.box((x - w, y - 6 + rng.uniform(-1.5, 1.5), WATER_Z - 2), (x, y + 6 + rng.uniform(-1.5, 1.5), WATER_Z + rng.uniform(2.0, 3.4)), 0)
        x -= w * 0.8
        y -= w * 0.22
    g.cyl((-340, -90, WATER_Z), (-340, -90, 13.0), 2.0, 0, 8, 1.4)
    g.obj("breakwater2", [M["rock"]])


def litter(P, M, seed, n=110, keep=((-9.0, -1.6, 1.0, 1.6),)):
    """Single things lying between the heaps: a can, a bottle, a sheet of paper. Sparse, so the
    asphalt between heaps still reads as clear ground. `keep` boxes (x0, y0, x1, y1) stay empty."""
    rng = random.Random(seed)
    names = [n_ for n_ in ("kit_can_crushed", "kit_bottle_pet", "kit_paper_pile", "can_rusted", "kit_bottle_pet", "kit_keyboard") if n_ in P.lib]
    g = Geo()
    for _ in range(n):
        x = rng.uniform(-70, 16)
        y = rng.uniform(QUAY_S + 1.2, KERB_Y - 0.5)
        if any(x0 <= x <= x1 and y0 <= y <= y1 for x0, y0, x1, y1 in keep) or math.hypot(x, y) < 2.6:
            continue
        if rng.random() < 0.35:
            w, h = rng.uniform(0.2, 0.5), rng.uniform(0.15, 0.4)
            Mx = Matrix.Translation((x, y, 0.004)) @ Matrix.Rotation(rng.uniform(0, 6.28), 4, 'Z')
            g.box((-w / 2, -h / 2, 0), (w / 2, h / 2, 0.004), rng.choice((0, 1)), Mx)
            continue
        name = rng.choice(names)
        R = Matrix.Rotation(rng.uniform(0, 6.28), 4, 'Z')
        lift = 0.0
        if name in LIE:
            R = R @ Matrix.Rotation(math.pi / 2, 4, 'X')
            lift = LIE[name]
        P.place(name, Matrix.Translation((x, y, lift)) @ R)
    g.obj("litter_flats", [M["card"], M["paper"]])


# ------------------------------------------------------------------------------- big set pieces
def crane(M, base, yaw, h=30.0, jib=36.0, luff=0.6):
    """An old harbour portal crane: four legs, a cab, a lattice jib. A silhouette against the sun."""
    g = Geo()
    s = 5.0
    for sx in (-1, 1):
        for sy in (-1, 1):
            g.cyl((sx * s, sy * s, 0), (sx * s * 0.45, sy * s * 0.45, h * 0.55), 0.45, 0, 6)
        g.cyl((sx * s, -s, h * 0.2), (sx * s, s, h * 0.2), 0.25, 0, 5)
        g.cyl((-s, sx * s, h * 0.2), (s, sx * s, h * 0.2), 0.25, 0, 5)
        g.cyl((sx * s, -s, 0.5), (sx * s * 0.7, s * 0.7, h * 0.3), 0.15, 0, 4)
    g.box((-3, -3, h * 0.55), (3, 3, h * 0.55 + 1.0), 0)
    g.box((-2.6, -3.4, h * 0.55 + 1.0), (2.6, 4.5, h * 0.55 + 5.0), 0)       # machine house
    g.box((1.2, -4.6, h * 0.55 + 1.6), (3.0, -3.4, h * 0.55 + 4.2), 0)       # cab
    top = Vector((0, -1.0, h * 0.55 + 5.0))
    tip = top + Vector((0, -jib * math.cos(luff), jib * math.sin(luff)))
    for sx in (-0.9, 0.9):
        g.cyl(top + Vector((sx, 0, 0)), tip + Vector((sx * 0.3, 0, 0)), 0.22, 0, 5)
        g.cyl(top + Vector((sx, 0, 2.2)), tip + Vector((sx * 0.3, 0, 0.4)), 0.18, 0, 5)
    for k in range(9):
        t0, t1 = k / 9, (k + 1) / 9
        a = top.lerp(tip, t0) + Vector((0, 0, 2.2 * (1 - t0) + 0.4 * t0))
        b = top.lerp(tip, t1)
        g.cyl(a, b, 0.1, 0, 4)
    apex = top + Vector((0, 3.0, 9.0))
    g.cyl(top + Vector((0, 4.0, 0)), apex, 0.25, 0, 5)
    g.cyl(top, apex, 0.25, 0, 5)
    g.cyl(apex, tip, 0.06, 0, 4)
    g.cyl(tip, tip + Vector((0, 0, -jib * 0.35)), 0.05, 0, 4)
    g.box((tip.x - 0.4, tip.y - 0.4, tip.z - jib * 0.35 - 1.2), (tip.x + 0.4, tip.y + 0.4, tip.z - jib * 0.35), 0)
    o = g.obj("crane", [M["rust_dark"]])
    o.location = base
    o.rotation_euler = (0, 0, yaw)
    return o


def workbench(M, loc, yaw=0.0):
    """The old teal workbench, far off on the paved square (the game's first goal)."""
    g = Geo()
    g.box((-1.1, -0.45, 0.78), (1.1, 0.45, 0.9), 1)
    g.box((-1.0, -0.4, 0.12), (1.0, 0.4, 0.78), 0)
    for sx in (-1.0, 0.92):
        for sy in (-0.4, 0.32):
            g.box((sx, sy, 0), (sx + 0.08, sy + 0.08, 0.12), 0)
    g.box((-1.1, 0.38, 0.9), (1.1, 0.45, 1.7), 0)                           # back board
    g.box((-0.3, 0.2, 0.9), (0.1, 0.36, 1.15), 1)
    g.cyl((0.6, 0.1, 0.9), (0.6, 0.1, 1.25), 0.1, 1, 8)
    o = g.obj("workbench", [M["teal"], M["wood"]])
    o.location = loc
    o.rotation_euler = (0, 0, yaw)
    return o


def haze_cards(cam_pos, look_dir, dists=(55, 110, 190), col=(0.70, 0.44, 0.24), alpha=0.17, top=24.0, width=1400.0):
    """Sheets of air across the view, camera-only: cheap aerial perspective. The far sheets hold
    the warm low sky; near ones are thin."""
    out = []
    d = Vector((look_dir[0], look_dir[1], 0)).normalized()
    side = Vector((-d.y, d.x, 0))
    for k, dist in enumerate(dists):
        m = m_haze("gf_haze%d" % k, col, alpha * (0.7 + 0.25 * k), top * (0.6 + 0.45 * k))
        g = Geo()
        c = Vector((cam_pos[0], cam_pos[1], 0)) + d * dist
        a, b = c - side * width / 2, c + side * width / 2
        z0, z1 = WATER_Z - 1.0, top * (0.6 + 0.45 * k)
        g.quad((a.x, a.y, z0), (b.x, b.y, z0), (b.x, b.y, z1), (a.x, a.y, z1), 0)
        o = g.obj("haze%d" % k, [m])
        for attr in ("visible_diffuse", "visible_glossy", "visible_transmission", "visible_volume_scatter", "visible_shadow"):
            setattr(o, attr, False)
        out.append(o)
    return out


def depth_haze(col=(0.6, 0.5, 0.44), d0=60.0, d1=520.0, amount=0.8, skip=(), only=None):
    """Aerial perspective without sheets or volumes: every surface fades toward the colour of the
    low sky with its distance from the camera (camera rays only). Continuous, so it suits the high
    shot, where sheets of air would cut visible lines across the sea. Call after everything is built."""
    for m in bpy.data.materials:
        if not m.use_nodes or m.name in skip or m.name.startswith("gf_haze"):
            continue
        if only is not None and m.name not in only:
            continue
        nt = m.node_tree
        out = next((n for n in nt.nodes if n.type == 'OUTPUT_MATERIAL' and n.is_active_output), None)
        if out is None or not out.inputs["Surface"].links:
            continue
        src = out.inputs["Surface"].links[0].from_socket
        cd = nt.nodes.new("ShaderNodeCameraData")
        mr = nt.nodes.new("ShaderNodeMapRange")
        mr.interpolation_type = 'SMOOTHSTEP'
        nt.links.new(cd.outputs["View Distance"], mr.inputs[0])
        mr.inputs[1].default_value = d0
        mr.inputs[2].default_value = d1
        mr.inputs[3].default_value = 0.0
        mr.inputs[4].default_value = amount
        lp = nt.nodes.new("ShaderNodeLightPath")
        mu = nt.nodes.new("ShaderNodeMath")
        mu.operation = 'MULTIPLY'
        nt.links.new(mr.outputs[0], mu.inputs[0])
        nt.links.new(lp.outputs["Is Camera Ray"], mu.inputs[1])
        em = nt.nodes.new("ShaderNodeEmission")
        em.inputs["Color"].default_value = (*col, 1)
        mx = nt.nodes.new("ShaderNodeMixShader")
        nt.links.new(mu.outputs[0], mx.inputs[0])
        nt.links.new(src, mx.inputs[1])
        nt.links.new(em.outputs[0], mx.inputs[2])
        nt.links.new(mx.outputs[0], out.inputs["Surface"])


def set_materials(clean=None):
    M = {
        "ground": m_ground(clean),
        "paving": m_paving(),
        "brick_a": m_brick("gf_brick_a", (0.62, 0.50, 0.46)),
        "brick_b": m_brick("gf_brick_b", (0.42, 0.36, 0.36)),
        "brick_c": m_brick("gf_brick_c", (0.74, 0.56, 0.44), folder="brick_wall_02"),
        "brick_far": m_brick("gf_brick_far", (0.5, 0.42, 0.40), windows=True),
        "brick_far2": m_brick("gf_brick_far2", (0.38, 0.34, 0.35), folder="brick_wall_02", windows=True),
        "stone": m_stone(),
        "window": m_glass_window(),
        "dark": m_plain("gf_dark", (0.008, 0.008, 0.009), 0.9),
        "roof": m_plain("gf_roof", (0.035, 0.034, 0.038), 0.55),
        "boards": m_wood(),
        "awning_a": m_card("gf_awning_a", "#6f8f84"),
        "awning_b": m_card("gf_awning_b", "#a8875f"),
        "wood": m_wood(),
        "rust": m_rust("gf_rust"),
        "rust_dark": m_plain("gf_crane", (0.018, 0.016, 0.016), 0.7, 0.2),
        "teal": m_rust("gf_teal", teal=1.0),
        "card": m_card("gf_card", "#8a6a45"),
        "paper": m_card("gf_paper", "#b8a98c"),
        "ivy": m_ivy(),
        "water": m_water(),
        "rock": m_stone(),
        "concrete": m_plain("gf_concrete", (0.16, 0.14, 0.125), 0.8),
        "pale": m_plain("gf_pale", srgb("#b8a98c"), 0.7),
    }
    return M


def build(M, seed=11, far=False, heaps=True, props=None, east=False, skip=(), third_crane=False):
    """Everything that does not move. Returns a dict of handles (props, ...)."""
    rng = random.Random(seed)
    H = {}
    # quay asphalt (also under the paving and houses, so no edge ever shows)
    g = Geo()
    if far:        # to the horizon: the aerial must never show where the ground stops
        g.quad((-9000, QUAY_S, 0), (4000, QUAY_S, 0), (4000, 9000, 0), (-9000, 9000, 0), 0)
    else:
        g.quad((-900, QUAY_S, 0), (500, QUAY_S, 0), (500, 900, 0), (-900, 900, 0), 0)
    H["ground"] = g.obj("quay", [M["ground"]])
    # paving with a kerb
    g = Geo()
    g.box((-600, KERB_Y, 0.0), (300, FRONT_Y + 2, 0.16), 0)
    g.box((-600, KERB_Y - 0.25, 0.0), (300, KERB_Y, 0.18), 1)
    g.obj("paving", [M["paving"], M["stone"]])
    # sea wall and the sea
    g = Geo()
    xa, xb = (-9000, 4000) if far else (-900, 500)
    g.box((xa, QUAY_S - 0.6, WATER_Z - 3), (xb, QUAY_S, 0.0), 0)
    g.box((xa, QUAY_S - 0.75, -0.02), (xb, QUAY_S + 0.5, 0.22), 1)        # coping stones
    g.obj("seawall", [M["concrete"], M["stone"]])
    g = Geo()
    g.quad((-9000, -9000, WATER_Z), (4000, -9000, WATER_Z), (4000, QUAY_S, WATER_Z), (-9000, QUAY_S, WATER_Z), 0)
    H["water"] = g.obj("sea", [M["water"]])
    # the mole with the cranes, closing the quay in the west
    g = Geo()
    g.box((MOLE_X - 26, -95, WATER_Z - 3), (MOLE_X, QUAY_S, 0.0), 0)
    g.box((MOLE_X - 40, -70, 0), (MOLE_X - 28, -30, 7.5), 2)                  # a long shed
    for (ya, yb) in ((-70, -30),):
        a, b, top = MOLE_X - 40.4, MOLE_X - 27.6, 11.0
        g.quad((a, ya - 0.4, 7.5), (a, yb + 0.4, 7.5), ((a + b) / 2, yb + 0.4, top), ((a + b) / 2, ya - 0.4, top), 3)
        g.quad((b, yb + 0.4, 7.5), (b, ya - 0.4, 7.5), ((a + b) / 2, ya - 0.4, top), ((a + b) / 2, yb + 0.4, top), 3)
        for yy in (ya, yb):
            f = g.bm.faces.new([g.bm.verts.new(p) for p in ((a + 0.4, yy, 7.5), (b - 0.4, yy, 7.5), ((a + b) / 2, yy, top))])
            f.material_index = 2
    for k in range(5):
        y0 = -66 + k * 7.5
        g.box((MOLE_X - 27.95, y0, 0), (MOLE_X - 27.9, y0 + 4.0, 5.0), 4)         # dark doors
    g.box((MOLE_X - 22, -24, 0), (MOLE_X - 10, -12, 5.2), 2)                 # a small store by the quay
    g.obj("mole", [M["concrete"], M["stone"], M["brick_far"], M["roof"], M["dark"]])
    crane(M, (MOLE_X - 10, -38, 0), math.radians(100), h=30, jib=36, luff=0.62)
    crane(M, (MOLE_X - 14, -78, 0), math.radians(60), h=27, jib=32, luff=0.9)
    if third_crane:      # the aerial's narrow lens loses the outer crane; one more near the quay keeps two in frame
        crane(M, (MOLE_X - 13, -14.5, 0), math.radians(75), h=26, jib=30, luff=0.8)
    # breakwater far out, with a gap and a small dark light tower
    g = Geo()
    rr = random.Random(seed + 2)
    for x0, x1 in ((-900, -330), (-250, 260)):
        x = x0
        while x < x1:
            w = rr.uniform(8, 16)
            g.box((x, -262 + rr.uniform(-2, 2), WATER_Z - 2), (x + w, -250 + rr.uniform(-2, 2), WATER_Z + rr.uniform(1.8, 3.2)), 0)
            x += w * 0.8
    g.cyl((-256, -256, WATER_Z), (-256, -256, 12.0), 2.0, 0, 8, 1.4)
    g.cyl((-256, -256, 12.0), (-256, -256, 14.5), 1.7, 0, 8)
    g.obj("breakwater", [M["rock"]])
    # pilings of the old pier and a rusted railing along the edge
    g = Geo()
    rr = random.Random(seed + 3)
    for row, y in enumerate((QUAY_S - 2.2, QUAY_S - 5.2)):
        for k in range(26):
            x = 8 - k * 3.4 + rr.uniform(-0.3, 0.3)
            if rr.random() < 0.22:
                continue
            top = rr.uniform(-0.5, 0.9) - row * 0.3
            lean = Vector((rr.uniform(-0.12, 0.12), rr.uniform(-0.12, 0.12), 0))
            g.cyl(Vector((x, y, WATER_Z - 2.0)), Vector((x, y, top)) + lean, 0.17, 0, 8, 0.14)
    g.obj("pilings", [M["wood"]], smooth=True)
    g = Geo()
    x = 30.0
    while x > -140:
        seg = 2.2
        if rr.random() < 0.25:            # a missing or fallen bay
            x -= seg * rr.choice((1, 2))
            continue
        y = QUAY_S + 0.25
        sag = rr.uniform(-0.06, 0.02)
        g.cyl((x, y, 0.2), (x, y, 1.1), 0.035, 0, 6)
        g.cyl((x, y, 1.08), (x - seg, y, 1.08 + sag), 0.03, 0, 6)
        g.cyl((x, y, 0.62), (x - seg, y, 0.62 + sag), 0.022, 0, 6)
        x -= seg
    g.obj("railing", [M["rust"]], smooth=True)
    # bollards
    g = Geo()
    for k in range(14):
        x = 22 - k * 13.0
        g.cyl((x, QUAY_S + 1.0, 0.0), (x, QUAY_S + 1.0, 0.42), 0.2, 0, 10, 0.16)
        g.cyl((x, QUAY_S + 1.0, 0.42), (x, QUAY_S + 1.0, 0.52), 0.27, 0, 10)
    g.obj("bollards", [M["rust"]], smooth=True)
    town(M, rng, x_from=190.0 if far else (150.0 if east else 45.0), x_to=-520.0 if far else -235.0, far=far)
    if far:
        far_dressing(M, seed)
    workbench(M, (-46.0, KERB_Y + 2.6, 0.16), math.radians(8))
    if heaps:
        P = props or Props()
        H["props"] = P
        H["heaps"] = HEAPS
        for k, (x, y, r, th) in enumerate(HEAPS + (HEAPS_EAST if (east or far) else [])):
            if k in skip:
                continue
            heap(P, x, y, r, seed * 7 + k, th, M=M)
        litter(P, M, seed + 5)
    return H


# Heaps as (x, y, radius, theme): placed by hand so the lane Lumi takes stays clear and each heap
# reads on its own against clear asphalt.
HEAPS = [
    (-9.5, -4.6, 1.5, "ewaste"), (-11.0, 4.6, 1.4, "boxes"), (-15.5, 0.6, 0.9, "yard"),
    (-19.0, -5.2, 1.7, "yard"), (-21.0, 5.6, 1.6, "ewaste"), (-27.0, -1.2, 1.3, "boxes"),
    (-30.5, 6.2, 1.8, "yard"), (-33.0, -5.4, 1.6, "ewaste"), (-40.0, 1.0, 1.7, "boxes"),
    (-44.0, -5.0, 1.4, "yard"), (-50.0, 5.0, 2.0, "ewaste"), (-58.0, -2.0, 2.0, "boxes"),
    (-66.0, 4.5, 2.2, "yard"), (-76.0, -4.0, 2.3, "ewaste"), (-88.0, 2.0, 2.5, "boxes"),
    (-102.0, -3.0, 2.6, "yard"), (-118.0, 3.5, 2.8, "ewaste"),
    (4.5, 5.6, 1.3, "boxes"), (6.5, -5.2, 1.2, "boxes"), (14.0, 2.0, 1.6, "ewaste"),
]


HEAPS_EAST = [(21.0, -4.5, 1.8, "boxes"), (27.0, 4.0, 2.0, "yard"), (36.0, -2.0, 2.2, "ewaste"), (47.0, 3.5, 2.4, "boxes"),
              (60.0, -3.5, 2.6, "yard"), (76.0, 2.0, 2.8, "ewaste"), (95.0, -2.0, 3.0, "boxes"), (118.0, 3.0, 3.0, "yard")]


def camera(name="Cam", lens=24.0, clip=(0.05, 4000.0)):
    cd = bpy.data.cameras.new(name)
    cd.lens = lens
    cd.sensor_width = 36.0
    cd.clip_start, cd.clip_end = clip
    o = bpy.data.objects.new(name, cd)
    bpy.context.scene.collection.objects.link(o)
    bpy.context.scene.camera = o
    return o


def aim(o, target, roll=0.0):
    d = Vector(target) - o.location
    o.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()


def key_cam(cam, frame, loc, target):
    cam.location = loc
    aim(cam, target)
    cam.keyframe_insert("location", frame=frame)
    cam.keyframe_insert("rotation_euler", frame=frame)


def bezier(obj, handle='AUTO_CLAMPED'):
    """All of an object's keys to bezier with eased handles (nothing linear)."""
    ad = obj.animation_data
    if not ad or not ad.action:
        return
    for fc in fcurves(ad.action):
        for k in fc.keyframe_points:
            k.interpolation = 'BEZIER'
            k.handle_left_type = handle
            k.handle_right_type = handle
        fc.update()


def fcurves(action):
    """F-curves of an action in Blender 4.4+ (slotted actions) and before."""
    try:
        return list(action.fcurves)
    except AttributeError:
        out = []
        for layer in action.layers:
            for strip in layer.strips:
                for bag in strip.channelbags:
                    out.extend(bag.fcurves)
        return out


def stats(path):
    from PIL import Image
    a = np.asarray(Image.open(path).convert("RGB")).astype(np.float32)
    lum = a.mean(axis=2)
    return dict(mean=float(lum.mean()), crushed=float((a.max(axis=2) <= 2).mean() * 100), clipped=float((a.min(axis=2) >= 253).mean() * 100),
                r=float(a[..., 0].mean()), g=float(a[..., 1].mean()), b=float(a[..., 2].mean()))
