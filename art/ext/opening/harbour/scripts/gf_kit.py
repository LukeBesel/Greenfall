"""Shared kit for the Greenfall opening concept renders (Blender 5.x Python module, Cycles CPU).

Materials follow docs/ART_DIRECTION.md (palette section 2, materials section 3). Everything is
procedural: no image textures, no downloaded assets. Units are metres, Z is up.
"""
import math
import random

import bpy  # isort: skip (bmesh and mathutils load with it)
import bmesh
import numpy as np
from mathutils import Euler, Matrix, Vector


# ---------------------------------------------------------------- colour helpers
def srgb(hexstr, a=1.0):
    """'#rrggbb' (sRGB) -> linear RGBA tuple."""
    h = hexstr.lstrip("#")
    out = []
    for i in (0, 2, 4):
        c = int(h[i:i + 2], 16) / 255.0
        out.append(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4)
    return (out[0], out[1], out[2], a)


HAZE = {"col": srgb("#cda287"), "dist": 260.0, "max": 0.9, "strength": 1.6}


# ---------------------------------------------------------------- scene set-up
def reset(res=(1600, 900), samples=128):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = samples
    sc.cycles.use_adaptive_sampling = True
    sc.cycles.adaptive_threshold = 0.02
    sc.cycles.max_bounces = 6
    sc.cycles.diffuse_bounces = 3
    sc.cycles.glossy_bounces = 4
    sc.cycles.transmission_bounces = 4
    sc.cycles.sample_clamp_indirect = 6.0
    sc.cycles.use_denoising = True
    try:
        sc.cycles.denoiser = "OPENIMAGEDENOISE"
    except Exception as e:  # noqa: BLE001
        print("[kit] no OIDN:", e)
    sc.render.resolution_x, sc.render.resolution_y = res
    sc.render.resolution_percentage = 100
    sc.render.threads_mode = "AUTO"
    for vt in ("AgX", "Filmic", "Standard"):
        try:
            sc.view_settings.view_transform = vt
            break
        except Exception:  # noqa: BLE001
            continue
    for look in ("AgX - Medium High Contrast", "Medium High Contrast", "AgX - Base Contrast"):
        try:
            sc.view_settings.look = look
            break
        except Exception:  # noqa: BLE001
            continue
    print("[kit] view", sc.view_settings.view_transform, "| look", sc.view_settings.look)
    return sc


def render(path, quality=90):
    sc = bpy.context.scene
    sc.render.image_settings.file_format = "JPEG"
    sc.render.image_settings.quality = quality
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print("[kit] wrote", path)


def camera(loc, look, lens=35.0, dof=None, fstop=4.0):
    cam = bpy.data.cameras.new("Cam")
    cam.lens = lens
    cam.clip_start, cam.clip_end = 0.05, 4000.0
    ob = bpy.data.objects.new("Cam", cam)
    bpy.context.scene.collection.objects.link(ob)
    ob.location = loc
    d = Vector(look) - Vector(loc)
    ob.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    if dof:
        cam.dof.use_dof = True
        cam.dof.focus_distance = dof
        cam.dof.aperture_fstop = fstop
    bpy.context.scene.camera = ob
    return ob


def sun_dir(elev_deg, azim_deg):
    """Unit vector pointing AT the sun. Azimuth is measured from +X toward +Y."""
    e, a = math.radians(elev_deg), math.radians(azim_deg)
    return Vector((math.cos(e) * math.cos(a), math.cos(e) * math.sin(a), math.sin(e)))


def sun(elev_deg, azim_deg, strength=4.0, col="#ffb070", angle_deg=2.5):
    d = sun_dir(elev_deg, azim_deg)
    li = bpy.data.lights.new("Sun", "SUN")
    li.energy = strength
    li.color = srgb(col)[:3]
    li.angle = math.radians(angle_deg)
    ob = bpy.data.objects.new("Sun", li)
    bpy.context.scene.collection.objects.link(ob)
    ob.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
    return ob


def sky(elev_deg, azim_deg, horizon="#cda287", zenith="#7f8ea6", strength=1.0, clouds=0.55,
        seed=3.0, glow=6.0):
    """Gradient sky with a warm sun glow and soft layered cloud. The horizon is the brightest band."""
    w = bpy.data.worlds.new("Sky")
    bpy.context.scene.world = w
    w.use_nodes = True
    nt = w.node_tree
    nt.nodes.clear()
    N = nt.nodes.new
    L = nt.links.new
    tc = N("ShaderNodeTexCoord")
    sep = N("ShaderNodeSeparateXYZ")
    L(tc.outputs["Generated"], sep.inputs[0])
    # height gradient
    zc = N("ShaderNodeMath"); zc.operation = "MAXIMUM"; zc.inputs[1].default_value = 0.0
    L(sep.outputs["Z"], zc.inputs[0])
    zp = N("ShaderNodeMath"); zp.operation = "POWER"; zp.inputs[1].default_value = 0.5
    L(zc.outputs[0], zp.inputs[0])
    ramp = N("ShaderNodeValToRGB")
    e = ramp.color_ramp.elements
    hz, zn = srgb(horizon), srgb(zenith)
    e[0].position = 0.0; e[0].color = tuple(c * 1.25 for c in hz[:3]) + (1,)
    e[1].position = 1.0; e[1].color = tuple(c * 0.8 for c in zn[:3]) + (1,)
    m = e.new(0.3); m.color = tuple(a * 0.3 + b * 0.75 for a, b in zip(hz[:3], zn[:3])) + (1,)
    L(zp.outputs[0], ramp.inputs[0])
    # sun glow
    sd = sun_dir(elev_deg, azim_deg)
    dot = N("ShaderNodeVectorMath"); dot.operation = "DOT_PRODUCT"
    nrm = N("ShaderNodeVectorMath"); nrm.operation = "NORMALIZE"
    L(tc.outputs["Generated"], nrm.inputs[0])
    L(nrm.outputs[0], dot.inputs[0]); dot.inputs[1].default_value = sd
    dmax = N("ShaderNodeMath"); dmax.operation = "MAXIMUM"; dmax.inputs[1].default_value = 0.0
    L(dot.outputs["Value"], dmax.inputs[0])
    g1 = N("ShaderNodeMath"); g1.operation = "POWER"; g1.inputs[1].default_value = 90.0
    g2 = N("ShaderNodeMath"); g2.operation = "POWER"; g2.inputs[1].default_value = 6.0
    L(dmax.outputs[0], g1.inputs[0]); L(dmax.outputs[0], g2.inputs[0])
    gs = N("ShaderNodeMath"); gs.operation = "MULTIPLY_ADD"
    gs.inputs[1].default_value = glow; L(g1.outputs[0], gs.inputs[0])
    g2s = N("ShaderNodeMath"); g2s.operation = "MULTIPLY"; g2s.inputs[1].default_value = 0.3
    L(g2.outputs[0], g2s.inputs[0]); L(g2s.outputs[0], gs.inputs[2])
    glowc = N("ShaderNodeMixRGB"); glowc.blend_type = "ADD"; glowc.inputs["Fac"].default_value = 1.0
    gcol = N("ShaderNodeMixRGB"); gcol.blend_type = "MULTIPLY"; gcol.inputs["Fac"].default_value = 1.0
    gcol.inputs["Color1"].default_value = srgb("#ffc08a")
    L(gs.outputs[0], gcol.inputs["Color2"])
    L(ramp.outputs["Color"], glowc.inputs["Color1"]); L(gcol.outputs["Color"], glowc.inputs["Color2"])
    # clouds: project the dome on a plane, two noise layers
    zs = N("ShaderNodeMath"); zs.operation = "ADD"; zs.inputs[1].default_value = 0.16
    L(zc.outputs[0], zs.inputs[0])
    div = N("ShaderNodeVectorMath"); div.operation = "DIVIDE"
    comb = N("ShaderNodeCombineXYZ")
    L(zs.outputs[0], comb.inputs[0]); L(zs.outputs[0], comb.inputs[1]); comb.inputs[2].default_value = 1.0
    flat = N("ShaderNodeCombineXYZ")
    L(sep.outputs["X"], flat.inputs[0]); L(sep.outputs["Y"], flat.inputs[1]); flat.inputs[2].default_value = seed
    L(flat.outputs[0], div.inputs[0]); L(comb.outputs[0], div.inputs[1])
    nz = N("ShaderNodeTexNoise")
    nz.inputs["Scale"].default_value = 0.9
    nz.inputs["Detail"].default_value = 7.0
    nz.inputs["Roughness"].default_value = 0.58
    L(div.outputs[0], nz.inputs["Vector"])
    cr = N("ShaderNodeValToRGB")
    cr.color_ramp.elements[0].position = 0.72 - clouds * 0.5
    cr.color_ramp.elements[1].position = 0.92 - clouds * 0.5
    L(nz.outputs["Fac"], cr.inputs[0])
    # cloud colour: warm where it faces the sun, slate elsewhere
    cc = N("ShaderNodeMixRGB")
    cc.inputs["Color1"].default_value = tuple(c * 0.42 for c in srgb("#5d6478")[:3]) + (1,)
    cc.inputs["Color2"].default_value = tuple(c * 1.5 for c in srgb("#f2b48c")[:3]) + (1,)
    L(g2.outputs[0], cc.inputs["Fac"])
    # fade the cloud into the horizon band
    hf = N("ShaderNodeMapRange")
    hf.inputs["From Min"].default_value = 0.02; hf.inputs["From Max"].default_value = 0.22
    L(zc.outputs[0], hf.inputs["Value"])
    cf = N("ShaderNodeMath"); cf.operation = "MULTIPLY"
    L(cr.outputs["Color"], cf.inputs[0]); L(hf.outputs[0], cf.inputs[1])
    cf2 = N("ShaderNodeMath"); cf2.operation = "MULTIPLY"; cf2.inputs[1].default_value = 0.88
    L(cf.outputs[0], cf2.inputs[0])
    mix = N("ShaderNodeMixRGB")
    L(cf2.outputs[0], mix.inputs["Fac"]); L(glowc.outputs["Color"], mix.inputs["Color1"])
    L(cc.outputs["Color"], mix.inputs["Color2"])
    bg = N("ShaderNodeBackground"); bg.inputs["Strength"].default_value = strength
    L(mix.outputs["Color"], bg.inputs["Color"])
    out = N("ShaderNodeOutputWorld")
    L(bg.outputs[0], out.inputs["Surface"])
    return w


# ---------------------------------------------------------------- material helpers
class MatB:
    """Small node-building helper around one Principled material."""

    def __init__(self, name, haze=True):
        self.mat = bpy.data.materials.new(name)
        self.mat.use_nodes = True
        self.nt = self.mat.node_tree
        self.nt.nodes.clear()
        self.bsdf = self.N("ShaderNodeBsdfPrincipled")
        self.out = self.N("ShaderNodeOutputMaterial")
        if haze:
            cd = self.N("ShaderNodeCameraData")
            dv = self.math("DIVIDE", cd.outputs["View Distance"], -HAZE["dist"])
            ex = self.math("EXPONENT", dv)
            inv = self.math("SUBTRACT", 1.0, ex)
            fac = self.math("MULTIPLY", inv, HAZE["max"])
            em = self.N("ShaderNodeEmission")
            em.inputs["Color"].default_value = HAZE["col"]
            em.inputs["Strength"].default_value = HAZE["strength"]
            mx = self.N("ShaderNodeMixShader")
            self.L(fac, mx.inputs[0]); self.L(self.bsdf.outputs[0], mx.inputs[1]); self.L(em.outputs[0], mx.inputs[2])
            self.L(mx.outputs[0], self.out.inputs["Surface"])
        else:
            self.L(self.bsdf.outputs[0], self.out.inputs["Surface"])
        self._tc = None
        self._geo = None

    def N(self, t):
        return self.nt.nodes.new(t)

    def L(self, a, b):
        self.nt.links.new(a, b)

    def _plug(self, sock, v):
        if isinstance(v, (int, float)):
            sock.default_value = v
        elif isinstance(v, (tuple, list)):
            sock.default_value = v
        else:
            self.L(v, sock)

    def math(self, op, a, b=None, c=None, clamp=False):
        n = self.N("ShaderNodeMath"); n.operation = op; n.use_clamp = clamp
        self._plug(n.inputs[0], a)
        if b is not None:
            self._plug(n.inputs[1], b)
        if c is not None:
            self._plug(n.inputs[2], c)
        return n.outputs[0]

    def mix(self, fac, a, b, blend="MIX"):
        n = self.N("ShaderNodeMixRGB"); n.blend_type = blend
        self._plug(n.inputs["Fac"], fac); self._plug(n.inputs["Color1"], a); self._plug(n.inputs["Color2"], b)
        return n.outputs["Color"]

    def ramp(self, fac, stops):
        n = self.N("ShaderNodeValToRGB")
        el = n.color_ramp.elements
        while len(el) < len(stops):
            el.new(0.5)
        for e, (p, c) in zip(el, stops):
            e.position = p
            e.color = c if isinstance(c, tuple) else (c, c, c, 1.0)
        self._plug(n.inputs[0], fac)
        return n.outputs["Color"]

    def coords(self, kind="Object"):
        if self._tc is None:
            self._tc = self.N("ShaderNodeTexCoord")
        return self._tc.outputs[kind]

    def wpos(self):
        if self._geo is None:
            self._geo = self.N("ShaderNodeNewGeometry")
        return self._geo.outputs["Position"]

    def wnormal(self):
        if self._geo is None:
            self._geo = self.N("ShaderNodeNewGeometry")
        return self._geo.outputs["Normal"]

    def sep(self, vec):
        n = self.N("ShaderNodeSeparateXYZ"); self.L(vec, n.inputs[0])
        return n.outputs

    def noise(self, vec, scale, detail=4.0, rough=0.55, out="Fac"):
        n = self.N("ShaderNodeTexNoise")
        n.inputs["Scale"].default_value = scale
        n.inputs["Detail"].default_value = detail
        n.inputs["Roughness"].default_value = rough
        if vec is not None:
            self.L(vec, n.inputs["Vector"])
        return n.outputs[out]

    def voronoi(self, vec, scale, feature="F1", out="Distance", rnd=1.0):
        n = self.N("ShaderNodeTexVoronoi"); n.feature = feature
        n.inputs["Scale"].default_value = scale
        n.inputs["Randomness"].default_value = rnd
        if vec is not None:
            self.L(vec, n.inputs["Vector"])
        return n.outputs[out]

    def scale_vec(self, vec, s):
        n = self.N("ShaderNodeMapping")
        n.inputs["Scale"].default_value = s
        self.L(vec, n.inputs["Vector"])
        return n.outputs[0]

    def bump(self, height, strength=0.3, dist=0.02, normal=None):
        n = self.N("ShaderNodeBump")
        n.inputs["Strength"].default_value = strength
        n.inputs["Distance"].default_value = dist
        self.L(height, n.inputs["Height"])
        if normal is not None:
            self.L(normal, n.inputs["Normal"])
        return n.outputs[0]

    def set(self, **kw):
        names = {"color": "Base Color", "rough": "Roughness", "metal": "Metallic", "normal": "Normal",
                 "emit": "Emission Color", "emit_strength": "Emission Strength", "coat": "Coat Weight",
                 "spec": "Specular IOR Level", "alpha": "Alpha", "trans": "Transmission Weight", "ior": "IOR"}
        for k, v in kw.items():
            self._plug(self.bsdf.inputs[names[k]], v)
        return self


_MATS = {}


def _cached(fn):
    def wrap(*a, **k):
        key = (fn.__name__, a, tuple(sorted(k.items())))
        if key not in _MATS:
            _MATS[key] = fn(*a, **k)
        return _MATS[key]
    return wrap


@_cached
def m_plain(name, col, rough=0.7, metal=0.0, grime=0.25, emit=None, emit_strength=0.0):
    """Flat-colour surface with broad dirt variation so nothing reads as untextured."""
    b = MatB(name)
    p = b.wpos()
    n1 = b.noise(p, 1.3, 5.0, 0.6)
    n2 = b.noise(p, 14.0, 3.0, 0.6)
    base = srgb(col) if isinstance(col, str) else col
    dark = tuple(c * 0.45 for c in base[:3]) + (1,)
    f = b.ramp(n1, [(0.38, 0.0), (0.7, 1.0)])
    c = b.mix(b.math("MULTIPLY", f, grime), base, dark)
    r = b.math("MULTIPLY_ADD", n2, 0.25, rough - 0.12, clamp=True)
    b.set(color=c, rough=r, metal=metal, normal=b.bump(n2, 0.12, 0.01))
    if emit:
        b.set(emit=srgb(emit), emit_strength=emit_strength)
    return b.mat


@_cached
def m_asphalt(wet=0.5):
    """Dark damp asphalt with puddles, cracks and patches. Detail from cracks and wet, not speckle."""
    b = MatB("asphalt")
    p = b.wpos()
    broad = b.noise(p, 0.07, 4.0, 0.55)
    patch = b.noise(p, 0.5, 3.0, 0.5)
    fine = b.noise(p, 40.0, 2.0, 0.5)
    col = b.mix(b.ramp(patch, [(0.35, 0.0), (0.65, 1.0)]), srgb("#3b3634"), srgb("#55453d"))
    col = b.mix(b.math("MULTIPLY", fine, 0.18), col, srgb("#6a5c54"))
    # cracks
    vd = b.voronoi(b.mix(0.35, p, b.noise(p, 0.6, 3.0, 0.6, "Color")), 0.8, "DISTANCE_TO_EDGE")
    crack = b.math("MULTIPLY", b.ramp(vd, [(0.0, 1.0), (0.02, 0.0)]), b.ramp(b.noise(p, 0.12, 2.0, 0.5), [(0.45, 0.0), (0.6, 1.0)]))
    col = b.mix(crack, col, srgb("#1c1a19"))
    # puddles: low places of a broad noise
    pn = b.noise(p, 0.16, 3.0, 0.45)
    pud = b.ramp(b.math("ADD", pn, (wet - 0.5) * 0.25), [(0.60, 0.0), (0.635, 1.0)])
    damp = b.ramp(b.math("ADD", pn, (wet - 0.5) * 0.25), [(0.46, 0.0), (0.62, 1.0)])
    col = b.mix(b.math("MULTIPLY", damp, 0.55), col, srgb("#1f1d1d"))
    rough = b.mix(pud, b.math("MULTIPLY_ADD", damp, -0.4, 0.93), (0.03, 0.03, 0.03, 1))
    h = b.math("ADD", b.math("MULTIPLY", fine, 0.4), b.math("MULTIPLY", crack, -1.0))
    nrm = b.bump(b.math("MULTIPLY", h, b.math("SUBTRACT", 1.0, pud)), 0.35, 0.01)
    b.set(color=col, rough=rough, normal=nrm, spec=0.5)
    return b.mat


@_cached
def m_ground(wet=0.5, dirt_from=0.12):
    """The crash town's ground: asphalt on the flat, packed trash and dirt where the heaps rise."""
    b = MatB("ground")
    p = b.wpos()
    z = b.sep(p)["Z"]
    broad = b.noise(p, 0.5, 3.0, 0.5)
    fine = b.noise(p, 40.0, 2.0, 0.5)
    col = b.mix(b.ramp(broad, [(0.35, 0.0), (0.65, 1.0)]), srgb("#2a2726"), srgb("#40352f"))
    vd = b.voronoi(b.mix(0.35, p, b.noise(p, 0.6, 3.0, 0.6, "Color")), 0.8, "DISTANCE_TO_EDGE")
    crack = b.math("MULTIPLY", b.ramp(vd, [(0.0, 1.0), (0.02, 0.0)]), b.ramp(b.noise(p, 0.12, 2.0, 0.5), [(0.45, 0.0), (0.6, 1.0)]))
    col = b.mix(crack, col, srgb("#1c1a19"))
    pn = b.noise(p, 0.16, 3.0, 0.45)
    pw = b.math("ADD", pn, (wet - 0.5) * 0.25)
    pud = b.ramp(pw, [(0.60, 0.0), (0.635, 1.0)])
    damp = b.ramp(pw, [(0.44, 0.0), (0.6, 1.0)])
    col = b.mix(b.math("MULTIPLY", damp, 0.55), col, srgb("#1f1d1d"))
    # heap: beige / grey / brown scraps packed in dirt
    cell = b.voronoi(p, 15.0, "F1", "Color")
    cellv = b.sep(cell)["X"]
    scrap = b.ramp(cellv, [(0.0, srgb("#241f1c")), (0.45, srgb("#332a24")), (0.7, srgb("#3d3732")),
                           (0.9, srgb("#584b3c")), (0.98, srgb("#5c5954"))])
    big = b.noise(p, 0.35, 4.0, 0.6)
    scrap = b.mix(b.math("MULTIPLY", b.ramp(big, [(0.35, 0.0), (0.65, 1.0)]), 0.6), scrap, srgb("#2a2624"))
    dn = b.noise(p, 2.2, 5.0, 0.6)
    scrap = b.mix(b.ramp(dn, [(0.4, 0.0), (0.62, 1.0)]), scrap, srgb("#3a302a"))
    edge_n = b.noise(p, 0.9, 4.0, 0.6)
    heap = b.ramp(b.math("ADD", z, b.math("MULTIPLY_ADD", edge_n, 0.3, -0.15)),
                  [(dirt_from, 0.0), (dirt_from + 0.12, 1.0)])
    col = b.mix(heap, col, scrap)
    torn = b.ramp(z, [(-0.3, 1.0), (-0.04, 0.0)])  # ploughed ground: dark torn earth
    col = b.mix(torn, col, b.mix(dn, srgb("#1d1815"), srgb("#3a2e26")))
    nheap = b.math("SUBTRACT", 1.0, heap)
    pudf = b.math("MULTIPLY", b.math("MULTIPLY", pud, nheap), b.math("SUBTRACT", 1.0, torn))
    rough_flat = b.math("MULTIPLY_ADD", damp, -0.4, 0.93)
    rough = b.mix(pudf, b.mix(heap, rough_flat, (0.85, 0.85, 0.85, 1)), (0.03, 0.03, 0.03, 1))
    cd = b.voronoi(p, 15.0, "F1", "Distance")
    h_flat = b.math("ADD", b.math("MULTIPLY", fine, 0.3), b.math("MULTIPLY", crack, -1.0))
    h_heap = b.math("ADD", b.math("MULTIPLY", b.noise(p, 9.0, 6.0, 0.7), 1.6), b.math("ADD", b.math("MULTIPLY", dn, 2.0), b.math("MULTIPLY", cd, 0.8)))
    h = b.mix(b.math("MAXIMUM", heap, torn), h_flat, h_heap)
    nrm = b.bump(b.math("MULTIPLY", h, b.math("SUBTRACT", 1.0, pudf)), 0.4, 0.012)
    b.set(color=col, rough=rough, normal=nrm)
    return b.mat


@_cached
def m_brick(tone=0.0, name="brick"):
    """Real-size brick (21 cm), low saturation, mortar depth, grime from the ground up."""
    b = MatB(name)
    o = b.sep(b.coords("Object"))
    u = b.math("ADD", o["X"], o["Y"])
    cv = b.N("ShaderNodeCombineXYZ")
    b.L(u, cv.inputs[0]); b.L(o["Z"], cv.inputs[1])
    br = b.N("ShaderNodeTexBrick")
    br.inputs["Scale"].default_value = 1.0
    br.inputs["Brick Width"].default_value = 0.225
    br.inputs["Row Height"].default_value = 0.075
    br.inputs["Mortar Size"].default_value = 0.009
    br.inputs["Mortar Smooth"].default_value = 0.3
    br.inputs["Bias"].default_value = -0.2
    c1, c2 = srgb("#6b4a40"), srgb("#4d3c37")
    t = 1.0 + tone
    br.inputs["Color1"].default_value = tuple(c * t for c in c1[:3]) + (1,)
    br.inputs["Color2"].default_value = tuple(c * t for c in c2[:3]) + (1,)
    br.inputs["Mortar"].default_value = srgb("#7a6c64")
    b.L(cv.outputs[0], br.inputs["Vector"])
    p = b.wpos()
    stain = b.noise(p, 0.35, 5.0, 0.6)
    col = b.mix(b.math("MULTIPLY", b.ramp(stain, [(0.4, 0.0), (0.7, 1.0)]), 0.45), br.outputs["Color"], srgb("#2e2826"))
    low = b.ramp(o["Z"], [(0.0, 1.0), (2.2, 0.0)])
    col = b.mix(b.math("MULTIPLY", low, 0.55), col, srgb("#2b2624"))
    fine = b.noise(p, 30.0, 2.0, 0.5)
    h = b.math("ADD", b.math("MULTIPLY", br.outputs["Fac"], -1.0), b.math("MULTIPLY", fine, 0.25))
    b.set(color=col, rough=0.86, normal=b.bump(h, 0.6, 0.012))
    return b.mat


@_cached
def m_farblock():
    """Distant town block: brick tone with a plain window grid, for the haze only."""
    b = MatB("farblock")
    o = b.sep(b.coords("Object"))
    u = b.math("FRACT", b.math("DIVIDE", b.math("ADD", o["X"], o["Y"]), 2.7))
    v = b.math("FRACT", b.math("DIVIDE", o["Z"], 3.2))
    wu = b.math("MULTIPLY", b.math("GREATER_THAN", u, 0.3), b.math("LESS_THAN", u, 0.7))
    wv = b.math("MULTIPLY", b.math("GREATER_THAN", v, 0.3), b.math("LESS_THAN", v, 0.82))
    win = b.math("MULTIPLY", wu, wv)
    n = b.noise(b.wpos(), 0.05, 3.0, 0.5)
    base = b.mix(n, srgb("#5a443c"), srgb("#463c3a"))
    b.set(color=b.mix(win, base, srgb("#15171a")), rough=b.math("MULTIPLY_ADD", win, -0.6, 0.85))
    return b.mat


@_cached
def m_concrete(col="#8c7671", name="concrete", slab=0.0):
    b = MatB(name)
    p = b.wpos()
    n1 = b.noise(p, 0.6, 5.0, 0.6)
    n2 = b.noise(p, 22.0, 3.0, 0.55)
    base = srgb(col)
    c = b.mix(b.ramp(n1, [(0.35, 0.0), (0.7, 1.0)]), base, tuple(x * 0.5 for x in base[:3]) + (1,))
    drip = b.noise(b.scale_vec(p, (6.0, 6.0, 0.4)), 1.0, 3.0, 0.5)
    c = b.mix(b.math("MULTIPLY", b.ramp(drip, [(0.5, 0.0), (0.7, 1.0)]), 0.35), c, srgb("#3b3634"))
    h = n2
    if slab > 0.0:
        o = b.sep(p)
        cv = b.N("ShaderNodeCombineXYZ"); b.L(o["X"], cv.inputs[0]); b.L(o["Y"], cv.inputs[1])
        br = b.N("ShaderNodeTexBrick")
        br.inputs["Scale"].default_value = 1.0
        br.inputs["Brick Width"].default_value = slab * 1.5
        br.inputs["Row Height"].default_value = slab
        br.inputs["Mortar Size"].default_value = 0.012
        br.inputs["Color1"].default_value = (1, 1, 1, 1); br.inputs["Color2"].default_value = (0.82, 0.82, 0.82, 1)
        br.inputs["Mortar"].default_value = (0.25, 0.25, 0.25, 1)
        b.L(cv.outputs[0], br.inputs["Vector"])
        c = b.mix(1.0, c, br.outputs["Color"], "MULTIPLY")
        h = b.math("ADD", b.math("MULTIPLY", br.outputs["Fac"], -3.0), n2)
    b.set(color=c, rough=b.math("MULTIPLY_ADD", n1, -0.3, 0.9), normal=b.bump(h, 0.3, 0.01))
    return b.mat


@_cached
def m_painted(col="#d9d2c4", name="shell", chip=0.35, dirt_h=0.8, rough=0.5, soot=0.0):
    """Painted metal: chips to dark primer and steel, dirt climbing from the ground, optional soot."""
    b = MatB(name)
    p = b.wpos()
    o = b.coords("Object")
    n = b.noise(o, 2.4, 5.0, 0.62)
    t = 0.80 - chip * 0.24  # sparse ragged patches, never a speckle
    chipm = b.ramp(n, [(t, 0.0), (t + 0.025, 1.0)])
    n2 = b.noise(o, 5.0, 4.0, 0.6)
    rustm = b.math("MULTIPLY", chipm, b.ramp(n2, [(0.3, 0.0), (0.5, 1.0)]))
    col_ = b.mix(chipm, srgb(col), srgb("#4a3328"))
    col_ = b.mix(rustm, col_, srgb("#8a4a2a"))
    z = b.sep(o)["Z"]
    dn = b.noise(p, 2.5, 4.0, 0.6)
    dirt = b.ramp(b.math("ADD", z, b.math("MULTIPLY", dn, -dirt_h)), [(-dirt_h * 0.3, 1.0), (dirt_h * 0.7, 0.0)])
    col_ = b.mix(b.math("MULTIPLY", dirt, 0.75), col_, srgb("#3a302a"))
    if soot > 0.0:
        sn = b.noise(o, 1.4, 5.0, 0.65)
        sm = b.ramp(sn, [(0.6 - soot * 0.3, 0.0), (0.85 - soot * 0.2, 1.0)])
        col_ = b.mix(b.math("MULTIPLY", sm, 0.85), col_, srgb("#1d1b1a"))
    r = b.math("MULTIPLY_ADD", chipm, 0.25, rough)
    b.set(color=col_, rough=r, metal=b.math("MULTIPLY", chipm, 0.6),
          normal=b.bump(b.math("MULTIPLY", chipm, -1.0), 0.2, 0.004))
    return b.mat


@_cached
def m_rust(name="rust"):
    b = MatB(name)
    o = b.coords("Object")
    n = b.noise(o, 4.0, 6.0, 0.7)
    c = b.ramp(n, [(0.3, srgb("#43291d")), (0.5, srgb("#7a4429")), (0.7, srgb("#573728")), (0.85, srgb("#3a3432"))])
    b.set(color=c, rough=0.8, metal=0.3, normal=b.bump(n, 0.4, 0.01))
    return b.mat


@_cached
def m_metal(col="#2b2d30", name="graphite", rough=0.42, metal=0.85):
    b = MatB(name)
    n = b.noise(b.coords("Object"), 12.0, 4.0, 0.6)
    base = srgb(col)
    c = b.mix(b.math("MULTIPLY", n, 0.35), base, tuple(x * 0.5 for x in base[:3]) + (1,))
    b.set(color=c, rough=b.math("MULTIPLY_ADD", n, 0.2, rough - 0.1), metal=metal)
    return b.mat


@_cached
def m_rubber():
    b = MatB("rubber")
    n = b.noise(b.coords("Object"), 6.0, 4.0, 0.6)
    b.set(color=b.mix(b.math("MULTIPLY", n, 0.5), srgb("#1a1a1b"), srgb("#2d2a28")), rough=0.9)
    return b.mat


@_cached
def m_glass(lit=0.0, name="glass"):
    b = MatB(name)
    n = b.noise(b.wpos(), 1.2, 4.0, 0.6)
    c = b.mix(b.math("MULTIPLY", n, 0.5), srgb("#0d1114"), srgb("#2a2623"))
    b.set(color=c, rough=b.math("MULTIPLY_ADD", n, 0.18, 0.04), spec=0.8)
    if lit > 0.0:
        b.set(emit=srgb("#ffc98a"), emit_strength=lit)
    return b.mat


@_cached
def m_wood(wet=True, name="wetwood"):
    b = MatB(name)
    o = b.coords("Object")
    g = b.noise(b.scale_vec(o, (18.0, 18.0, 1.2)), 1.0, 4.0, 0.6)
    c = b.ramp(g, [(0.3, srgb("#2f2620")), (0.55, srgb("#4a3c30")), (0.8, srgb("#5e4c3c"))])
    z = b.sep(b.wpos())["Z"]
    algae = b.ramp(z, [(-1.2, 1.0), (-0.55, 0.0)])
    c = b.mix(b.math("MULTIPLY", algae, 0.7), c, srgb("#2c3a24"))
    b.set(color=c, rough=0.45 if wet else 0.8, normal=b.bump(g, 0.5, 0.01))
    return b.mat


@_cached
def m_cardboard(name="cardboard", col="#9c8463"):
    b = MatB(name)
    p = b.wpos()
    n = b.noise(p, 3.0, 5.0, 0.6)
    base = srgb(col)
    c = b.mix(b.ramp(n, [(0.35, 0.0), (0.7, 1.0)]), base, srgb("#6c5033"))
    z = b.sep(b.coords("Object"))["Z"]
    wet = b.ramp(b.math("ADD", z, b.math("MULTIPLY", n, 0.2)), [(-0.05, 1.0), (0.18, 0.0)])
    c = b.mix(b.math("MULTIPLY", wet, 0.7), c, srgb("#3d2f22"))
    b.set(color=c, rough=0.92, normal=b.bump(n, 0.2, 0.01))
    return b.mat


@_cached
def m_plastic(col="#b8a98c", name="oldplastic", rough=0.45):
    b = MatB(name)
    p = b.wpos()
    n = b.noise(p, 5.0, 5.0, 0.65)
    base = srgb(col)
    c = b.mix(b.math("MULTIPLY", b.ramp(n, [(0.4, 0.0), (0.7, 1.0)]), 0.6), base, srgb("#5a4c40"))
    b.set(color=c, rough=b.math("MULTIPLY_ADD", n, 0.3, rough - 0.1))
    return b.mat


@_cached
def m_bottle():
    b = MatB("bottle")
    b.set(color=srgb("#9fb0aa"), rough=0.12, trans=0.85, ior=1.4)
    return b.mat


@_cached
def m_water(col="#3c4658", wave=1.0):
    """Sea water: always shows the sky. Two wave scales, darker and glossier than the land."""
    b = MatB("water")
    p = b.wpos()
    w1 = b.noise(b.scale_vec(p, (0.35, 0.9, 1.0)), 1.0, 3.0, 0.5)
    w2 = b.noise(b.scale_vec(p, (2.2, 3.5, 1.0)), 1.0, 3.0, 0.55)
    w3 = b.noise(p, 11.0, 2.0, 0.5)
    h = b.math("ADD", b.math("MULTIPLY", w1, 1.0), b.math("ADD", b.math("MULTIPLY", w2, 0.28), b.math("MULTIPLY", w3, 0.05)))
    base = srgb(col)
    c = b.mix(w1, tuple(x * 0.35 for x in base[:3]) + (1,), tuple(x * 0.6 for x in base[:3]) + (1,))
    b.set(color=c, rough=0.06, spec=0.9, normal=b.bump(h, 0.5 * wave, 0.25))
    return b.mat


@_cached
def m_leaf(name="leaf"):
    b = MatB(name)
    p = b.wpos()
    n = b.noise(p, 5.0, 4.0, 0.6)
    c = b.ramp(n, [(0.3, srgb("#3d5a2a")), (0.55, srgb("#5c7a3a")), (0.8, srgb("#8fa24e"))])
    fine = b.noise(p, 45.0, 2.0, 0.6)
    b.set(color=c, rough=0.7, normal=b.bump(fine, 0.9, 0.03))
    return b.mat


@_cached
def m_emit(col, strength, name="lamp"):
    b = MatB(name, haze=False)
    b.set(color=(0, 0, 0, 1), emit=srgb(col), emit_strength=strength)
    return b.mat


@_cached
def m_cloth(col="#6f8f84", name="cloth"):
    b = MatB(name)
    p = b.wpos()
    n = b.noise(p, 2.0, 5.0, 0.6)
    o = b.sep(b.coords("Object"))
    stripe = b.math("FRACT", b.math("MULTIPLY", o["X"], 2.2))
    sm = b.ramp(stripe, [(0.48, 0.0), (0.52, 1.0)])
    base = srgb(col)
    c = b.mix(b.math("MULTIPLY", sm, 0.5), base, srgb("#b8a98c"))
    c = b.mix(b.math("MULTIPLY", b.ramp(n, [(0.35, 0.0), (0.7, 1.0)]), 0.6), c, srgb("#3b3634"))
    b.set(color=c, rough=0.95)
    return b.mat


# ---------------------------------------------------------------- mesh builder
class Mesh:
    """Collects simple solids into one mesh with material slots."""

    def __init__(self):
        self.bm = bmesh.new()
        self.mats = []

    def _mi(self, mat):
        if mat not in self.mats:
            self.mats.append(mat)
        return self.mats.index(mat)

    def _tag(self, verts, mat, smooth=False):
        mi = self._mi(mat)
        vs = set(verts)
        for f in self.bm.faces:
            if f.verts[0] in vs and all(v in vs for v in f.verts):
                f.material_index = mi
                f.smooth = smooth

    def box(self, size, loc, mat, rot=(0, 0, 0), taper=None):
        M = Matrix.Translation(loc) @ Euler(rot).to_matrix().to_4x4() @ Matrix.Diagonal((*size, 1.0))
        r = bmesh.ops.create_cube(self.bm, size=1.0)
        if taper:  # scale the top face in x,y
            for v in r["verts"]:
                if v.co.z > 0:
                    v.co.x *= taper[0]; v.co.y *= taper[1]
        bmesh.ops.transform(self.bm, matrix=M, verts=r["verts"])
        self._tag(r["verts"], mat)
        return r["verts"]

    def cyl(self, r1, r2, depth, loc, mat, rot=(0, 0, 0), seg=16, smooth=True):
        M = Matrix.Translation(loc) @ Euler(rot).to_matrix().to_4x4()
        r = bmesh.ops.create_cone(self.bm, cap_ends=True, segments=seg, radius1=r1, radius2=r2, depth=depth)
        bmesh.ops.transform(self.bm, matrix=M, verts=r["verts"])
        self._tag(r["verts"], mat, smooth)
        if smooth:
            for f in self.bm.faces:
                if len(f.verts) > 4:
                    f.smooth = False
        return r["verts"]

    def sphere(self, r, loc, mat, scale=(1, 1, 1), seg=20, rot=(0, 0, 0)):
        M = Matrix.Translation(loc) @ Euler(rot).to_matrix().to_4x4() @ Matrix.Diagonal((*scale, 1.0))
        o = bmesh.ops.create_uvsphere(self.bm, u_segments=seg, v_segments=seg // 2, radius=r)
        bmesh.ops.transform(self.bm, matrix=M, verts=o["verts"])
        self._tag(o["verts"], mat, True)
        return o["verts"]

    def ico(self, r, loc, mat, scale=(1, 1, 1), sub=2, jitter=0.0, rng=None):
        M = Matrix.Translation(loc) @ Matrix.Diagonal((*scale, 1.0))
        o = bmesh.ops.create_icosphere(self.bm, subdivisions=sub, radius=r)
        if jitter and rng:
            for v in o["verts"]:
                v.co *= 1.0 + rng.uniform(-jitter, jitter)
        bmesh.ops.transform(self.bm, matrix=M, verts=o["verts"])
        self._tag(o["verts"], mat, True)
        return o["verts"]

    def lathe(self, profile, mat_of, seg=12, loc=(0, 0, 0), smooth=False, skip=None, phase=0.0):
        """Revolve [(r, z), ...] round Z. mat_of(i) -> material for ring i. skip(i, j) drops a face."""
        rings = []
        for (r, z) in profile:
            ring = []
            for j in range(seg):
                a = phase + 2 * math.pi * j / seg
                ring.append(self.bm.verts.new((loc[0] + r * math.cos(a), loc[1] + r * math.sin(a), loc[2] + z)))
            rings.append(ring)
        for i in range(len(rings) - 1):
            mi = self._mi(mat_of(i))
            for j in range(seg):
                if skip and skip(i, j):
                    continue
                a, b_ = rings[i][j], rings[i][(j + 1) % seg]
                c, d = rings[i + 1][(j + 1) % seg], rings[i + 1][j]
                try:
                    f = self.bm.faces.new((a, b_, c, d))
                    f.material_index = mi; f.smooth = smooth
                except ValueError:
                    pass
        for ring, flip in ((rings[0], True), (rings[-1], False)):
            try:
                f = self.bm.faces.new(ring[::-1] if flip else ring)
                f.material_index = self._mi(mat_of(0 if flip else len(rings) - 2))
            except ValueError:
                pass
        return rings

    def to_object(self, name, bevel=0.0, link=True, autosmooth=False):
        me = bpy.data.meshes.new(name)
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        self.bm.to_mesh(me)
        self.bm.free()
        for m in self.mats:
            me.materials.append(m)
        ob = bpy.data.objects.new(name, me)
        if link:
            bpy.context.scene.collection.objects.link(ob)
        if bevel > 0.0:
            md = ob.modifiers.new("bevel", "BEVEL")
            md.width = bevel; md.segments = 2; md.limit_method = "ANGLE"; md.angle_limit = math.radians(40)
            md.harden_normals = False
        return ob


def instance(src, loc, rot=(0, 0, 0), scale=1.0):
    ob = src.copy()
    bpy.context.scene.collection.objects.link(ob)
    ob.location = loc
    ob.rotation_euler = rot
    ob.scale = (scale,) * 3 if isinstance(scale, (int, float)) else scale
    return ob


# ---------------------------------------------------------------- trash you can name
def make_props(rng):
    """Returns {name: (object, rest_height, footprint_radius)}. Objects are unlinked templates."""
    P = {}
    beige = m_plastic("#b8a98c", "beige")
    grey = m_plastic("#8f8a80", "greyplastic")
    dark = m_plastic("#2b2d30", "darkplastic", 0.5)
    glass = m_glass()
    card = m_cardboard()
    card2 = m_cardboard("cardboard2", "#8f7350")

    m = Mesh()  # CRT monitor
    m.box((0.44, 0.40, 0.36), (0, 0, 0.20), beige)
    m.box((0.36, 0.30, 0.28), (0, 0.16, 0.20), beige, taper=(1, 1))
    m.box((0.36, 0.012, 0.27), (0, -0.202, 0.21), glass)
    m.box((0.26, 0.26, 0.03), (0, 0.02, 0.015), beige)
    P["crt"] = (m.to_object("crt", 0.015, link=False), 0.0, 0.3)

    m = Mesh()  # PC tower
    m.box((0.20, 0.44, 0.42), (0, 0, 0.21), grey)
    m.box((0.16, 0.012, 0.05), (0, -0.222, 0.34), dark)
    m.box((0.16, 0.012, 0.05), (0, -0.222, 0.27), dark)
    m.box((0.03, 0.014, 0.03), (0.05, -0.222, 0.12), dark)
    P["tower"] = (m.to_object("tower", 0.008, link=False), 0.0, 0.28)

    m = Mesh()  # keyboard
    m.box((0.44, 0.16, 0.03), (0, 0, 0.015), beige)
    m.box((0.40, 0.12, 0.012), (0, 0, 0.034), grey)
    P["keyboard"] = (m.to_object("keyboard", 0.004, link=False), 0.0, 0.2)

    for nm, mat, s in (("box", card, (0.5, 0.4, 0.34)), ("box2", card2, (0.36, 0.36, 0.3))):
        m = Mesh()  # open carton with flaps
        w, d, h = s
        t = 0.008
        m.box((w, d, t), (0, 0, t / 2), mat)
        m.box((w, t, h), (0, -d / 2, h / 2), mat); m.box((w, t, h), (0, d / 2, h / 2), mat)
        m.box((t, d, h), (-w / 2, 0, h / 2), mat); m.box((t, d, h), (w / 2, 0, h / 2), mat)
        m.box((w, d * 0.48, t), (0, -d / 2 - d * 0.2, h - 0.06), mat, rot=(math.radians(-38), 0, 0))
        m.box((w, d * 0.48, t), (0, d / 2 + d * 0.17, h + 0.08), mat, rot=(math.radians(-55), 0, 0))
        m.box((w * 0.48, d, t), (w / 2 + w * 0.2, 0, h - 0.05), mat, rot=(0, math.radians(30), 0))
        P[nm] = (m.to_object(nm, 0.0, link=False), 0.0, 0.34)

    m = Mesh()  # shut carton, crushed a little
    m.box((0.46, 0.34, 0.26), (0, 0, 0.13), card, taper=(0.92, 0.95))
    m.box((0.05, 0.345, 0.262), (0, 0, 0.13), m_plastic("#8a7a60", "tape", 0.35))
    P["carton"] = (m.to_object("carton", 0.006, link=False), 0.0, 0.3)

    for nm, col in (("crate_b", "#4f6272"), ("crate_r", "#7a4a40")):
        mat = m_plastic(col, nm, 0.5)
        m = Mesh()
        w, d, h, t = 0.56, 0.38, 0.28, 0.02
        m.box((w, d, t), (0, 0, t / 2), mat)
        for y in (-d / 2, d / 2):
            m.box((w, t, 0.07), (0, y, 0.05), mat); m.box((w, t, 0.07), (0, y, h - 0.035), mat)
            for x in (-w / 2 + 0.02, -w / 6, w / 6, w / 2 - 0.02):
                m.box((0.03, t, h), (x, y, h / 2), mat)
        for x in (-w / 2, w / 2):
            m.box((t, d, 0.07), (x, 0, 0.05), mat); m.box((t, d, 0.07), (x, 0, h - 0.035), mat)
            for y in (-d / 4, d / 4):
                m.box((t, 0.03, h), (x, y, h / 2), mat)
        P[nm] = (m.to_object(nm, 0.0, link=False), 0.0, 0.36)

    m = Mesh()  # bottle, on its side
    bt = m_bottle()
    m.cyl(0.04, 0.04, 0.2, (0, 0, 0.04), bt, rot=(math.pi / 2, 0, 0), seg=12)
    m.cyl(0.04, 0.015, 0.05, (0, -0.125, 0.04), bt, rot=(math.pi / 2, 0, 0), seg=12)
    m.cyl(0.017, 0.017, 0.025, (0, -0.16, 0.04), m_plastic("#4f6272", "cap", 0.4), rot=(math.pi / 2, 0, 0), seg=10)
    P["bottle"] = (m.to_object("bottle", 0.0, link=False), 0.0, 0.12)

    m = Mesh()  # can
    m.cyl(0.033, 0.033, 0.12, (0, 0, 0.033), m_painted("#8a3a30", "canred", 0.5, 0.05, 0.35), rot=(math.pi / 2, 0, 0), seg=12)
    P["can"] = (m.to_object("can", 0.0, link=False), 0.0, 0.07)

    m = Mesh()  # oil drum
    rst = m_painted("#5f7a72", "drumteal", 1.6, 0.6, 0.6)
    m.cyl(0.29, 0.29, 0.88, (0, 0, 0.44), rst, seg=20)
    for z in (0.02, 0.30, 0.58, 0.86):
        m.cyl(0.30, 0.30, 0.03, (0, 0, z), rst, seg=20)
    P["drum"] = (m.to_object("drum", 0.0, link=False), 0.0, 0.33)

    m = Mesh()  # fridge
    wh = m_painted("#bdb5a6", "whitegoods", 0.5, 1.0, 0.5)
    m.box((0.62, 0.62, 1.55), (0, 0, 0.775), wh)
    m.box((0.60, 0.02, 0.48), (0, -0.32, 1.28), wh)
    m.box((0.60, 0.02, 0.98), (0, -0.32, 0.52), wh)
    m.box((0.03, 0.04, 0.3), (-0.24, -0.345, 1.2), m_metal("#8f8a80", "handle", 0.4))
    P["fridge"] = (m.to_object("fridge", 0.012, link=False), 0.0, 0.5)

    m = Mesh()  # washing machine
    m.box((0.6, 0.58, 0.84), (0, 0, 0.42), wh)
    m.cyl(0.2, 0.2, 0.03, (0, -0.295, 0.42), dark, rot=(math.pi / 2, 0, 0), seg=20)
    m.cyl(0.15, 0.15, 0.035, (0, -0.3, 0.42), glass, rot=(math.pi / 2, 0, 0), seg=20)
    m.box((0.56, 0.02, 0.1), (0, -0.292, 0.77), grey)
    P["washer"] = (m.to_object("washer", 0.012, link=False), 0.0, 0.45)

    m = Mesh()  # bin bag
    bag = m_plastic("#26272a", "bag", 0.3)
    m.ico(0.3, (0, 0, 0.2), bag, scale=(1.0, 0.9, 0.72), sub=3, jitter=0.07, rng=rng)
    m.ico(0.07, (0.02, 0.0, 0.44), bag, scale=(1, 1, 1.3), sub=1, jitter=0.2, rng=rng)
    P["bag"] = (m.to_object("bag", 0.0, link=False), 0.0, 0.3)

    m = Mesh()  # plank
    m.box((1.8, 0.16, 0.035), (0, 0, 0.02), m_wood(False, "plank"))
    P["plank"] = (m.to_object("plank", 0.004, link=False), 0.0, 0.5)

    # loose sheets: card, pale plastic, grey board, a faded blue tarp scrap
    for nm, mat, s in (("sheet_card", card, (0.55, 0.4)), ("sheet_pale", m_plastic("#a89e8a", "sheetpale", 0.6), (0.45, 0.3)),
                       ("sheet_grey", m_plastic("#6e6a64", "sheetgrey", 0.7), (0.7, 0.45)),
                       ("sheet_blue", m_plastic("#4f6272", "sheetblue", 0.5), (0.9, 0.6))):
        m = Mesh()
        m.box((s[0], s[1], 0.012), (0, 0, 0.02), mat, rot=(0.06, 0.04, 0))
        m.box((s[0] * 0.5, s[1] * 0.6, 0.012), (s[0] * 0.3, s[1] * 0.25, 0.05), mat, rot=(-0.2, 0.25, 0.5))
        P[nm] = (m.to_object(nm, 0.0, link=False), 0.0, 0.3)

    # tyre: a lathe ring lying flat
    m = Mesh()
    prof = []
    for k in range(13):
        a = 2 * math.pi * k / 12
        prof.append((0.24 + 0.085 * math.cos(a) * (1.25 if abs(math.cos(a)) > 0.7 else 1.0), 0.1 + 0.1 * math.sin(a)))
    m.lathe(prof, lambda i: m_rubber(), seg=20, smooth=True)
    P["tyre"] = (m.to_object("tyre", 0.0, link=False), 0.0, 0.34)
    return P


def scatter(P, rng, height_fn, spots, weights=None, sink=0.03, avoid=None):
    """spots: [(cx, cy, radius, count)]. Things lie in heaps with clear ground between them."""
    names = list(P.keys())
    w = [weights.get(n, 0.0) if weights else (0.0 if n.startswith("sheet") else 1.0) for n in names]
    out = []
    for (cx, cy, rad, cnt) in spots:
        for _ in range(cnt):
            r = rad * rng.random() ** 0.8
            a = rng.uniform(0, 2 * math.pi)
            x, y = cx + r * math.cos(a), cy + r * math.sin(a)
            if avoid and avoid(x, y):
                continue
            nm = rng.choices(names, w)[0]
            ob, rest, _ = P[nm]
            z = height_fn(x, y)
            # tilt with the slope plus a random lean; small things tumble more
            e = 0.25
            sx = (height_fn(x + e, y) - height_fn(x - e, y)) / (2 * e)
            sy = (height_fn(x, y + e) - height_fn(x, y - e)) / (2 * e)
            lean = 0.5 if nm in ("bottle", "can", "keyboard", "plank", "tyre") else 0.22
            rx = math.atan(sy) + rng.gauss(0, lean * 0.4)
            ry = -math.atan(sx) + rng.gauss(0, lean * 0.4)
            if nm in ("fridge", "drum", "crt", "tower", "washer") and rng.random() < (0.85 if nm == "fridge" else 0.45):
                rx += math.pi / 2 * rng.choice((-1, 1))
                z += 0.28 if nm in ("fridge", "drum", "washer") else 0.16
            out.append(instance(ob, (x, y, z - sink), (rx, ry, rng.uniform(0, 2 * math.pi)), rng.uniform(0.9, 1.12)))
    return out


# ---------------------------------------------------------------- ground from a height function
def ground(height_fn_np, x0, x1, y0, y1, step, mat, name="Ground"):
    xs = np.arange(x0, x1 + step * 0.5, step)
    ys = np.arange(y0, y1 + step * 0.5, step)
    X, Y = np.meshgrid(xs, ys)
    Z = height_fn_np(X, Y)
    nx, ny = len(xs), len(ys)
    verts = np.stack([X.ravel(), Y.ravel(), Z.ravel()], axis=1)
    idx = np.arange(nx * ny).reshape(ny, nx)
    faces = np.stack([idx[:-1, :-1].ravel(), idx[:-1, 1:].ravel(), idx[1:, 1:].ravel(), idx[1:, :-1].ravel()], axis=1)
    me = bpy.data.meshes.new(name)
    me.vertices.add(len(verts)); me.vertices.foreach_set("co", verts.ravel())
    me.loops.add(faces.size); me.loops.foreach_set("vertex_index", faces.ravel())
    me.polygons.add(len(faces))
    me.polygons.foreach_set("loop_start", np.arange(0, faces.size, 4))
    me.polygons.foreach_set("loop_total", np.full(len(faces), 4))
    me.polygons.foreach_set("use_smooth", np.ones(len(faces), dtype=bool))
    me.update(); me.validate()
    me.materials.append(mat)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


# ---------------------------------------------------------------- town buildings
def building(name, x, y, w, d, floors, rng, yaw=0.0, tone=0.0, lit=0.15, shop=True, faces="SNEW",
             roof="flat", sill_col="#8c7671", awning=None, ruin=None):
    """Brick block: floors of 3.2 m, windows set in 20 cm with sills and lintels, a shop floor, a cornice."""
    fh = 3.2
    h = floors * fh + 0.6
    brick = m_brick(round(tone, 2), f"brick{round(tone, 2)}")
    stone = m_concrete(sill_col, "trim")
    m = Mesh()
    m.box((w, d, h), (0, 0, h / 2), brick)
    body = m.to_object(name, 0.0)
    # window cutters + panes + trim
    cut = Mesh()
    trim = Mesh()
    gl, gl_lit = m_glass(), m_glass(2.2, "glass_lit")
    frame = m_painted("#4a4440", "frame", 0.5, 0.0, 0.6)
    dirty = False

    def side(axis, sign, length):
        nonlocal dirty
        n = max(2, int(length // 2.6))
        pitch = length / n
        for fl in range(floors):
            for i in range(n):
                u = -length / 2 + pitch * (i + 0.5)
                ground_fl = fl == 0 and shop
                ww = min(pitch - 0.7, 2.6) if ground_fl else 1.15
                wh = 2.5 if ground_fl else 1.75
                zc = (0.25 + wh / 2) if ground_fl else (fl * fh + 1.0 + wh / 2)
                depth = 0.22
                if axis == "x":  # wall facing +-Y, runs along X
                    c = (u, sign * (d / 2), zc); s = (ww, depth * 2, wh)
                    pc = (u, sign * (d / 2 - depth + 0.02), zc); ps = (ww, 0.02, wh)
                    sc_ = (u, sign * (d / 2 + 0.04), zc - wh / 2 - 0.05); ss = (ww + 0.24, 0.2, 0.1)
                    lc = (u, sign * (d / 2 + 0.015), zc + wh / 2 + 0.11); ls = (ww + 0.3, 0.1, 0.22)
                    mc = (u, sign * (d / 2 - depth + 0.05), zc); ms = (0.05, 0.05, wh); mh = (ww, 0.05, 0.05)
                else:
                    c = (sign * (w / 2), u, zc); s = (depth * 2, ww, wh)
                    pc = (sign * (w / 2 - depth + 0.02), u, zc); ps = (0.02, ww, wh)
                    sc_ = (sign * (w / 2 + 0.04), u, zc - wh / 2 - 0.05); ss = (0.2, ww + 0.24, 0.1)
                    lc = (sign * (w / 2 + 0.015), u, zc + wh / 2 + 0.11); ls = (0.1, ww + 0.3, 0.22)
                    mc = (sign * (w / 2 - depth + 0.05), u, zc); ms = (0.05, 0.05, wh); mh = (0.05, ww, 0.05)
                cut.box(s, c, brick)
                trim.box(ps, pc, gl_lit if (rng.random() < lit and not ground_fl) else gl)
                trim.box(ms, mc, frame)
                trim.box(mh, (mc[0], mc[1], zc + (0.0 if ground_fl else 0.2)), frame)
                if not ground_fl:
                    trim.box(ss, sc_, stone)
                trim.box(ls, lc, stone)
                dirty = True

    if "S" in faces: side("x", -1, w)
    if "N" in faces: side("x", 1, w)
    if "E" in faces: side("y", 1, d)
    if "W" in faces: side("y", -1, d)
    # cornice, plinth, shop-floor band
    trim.box((w + 0.3, d + 0.3, 0.28), (0, 0, h - 0.14), stone)
    trim.box((w + 0.12, d + 0.12, 0.12), (0, 0, h - 0.5), stone)
    trim.box((w + 0.1, d + 0.1, 0.3), (0, 0, 0.15), stone)
    if shop:
        trim.box((w + 0.14, d + 0.14, 0.22), (0, 0, fh + 0.05), stone)
    # roof clutter: stair hut and chimneys
    for _ in range(rng.randint(1, 3)):
        cx, cy = rng.uniform(-w / 3, w / 3), rng.uniform(-d / 3, d / 3)
        trim.box((0.6, 0.6, rng.uniform(1.0, 1.8)), (cx, cy, h + 0.6), brick)
    if roof == "hut":
        trim.box((2.4, 2.8, 2.2), (w / 5, 0, h + 1.1), brick)
    if awning:
        side_sign, col = awning
        cl = m_cloth(col, f"awn{col}")
        trim.box((min(w * 0.42, 4.2), 1.5, 0.04), (-w / 5, side_sign * (d / 2 + 0.68), 2.95), cl,
                 rot=(side_sign * math.radians(-20), 0, 0))
    cutter = cut.to_object(name + "_cut", 0.0)
    bm_ = body.modifiers.new("win", "BOOLEAN")
    bm_.operation = "DIFFERENCE"; bm_.object = cutter
    try:
        bm_.solver = "EXACT"
    except Exception:  # noqa: BLE001
        pass
    cutter.hide_render = True; cutter.hide_viewport = True
    extra = []
    if ruin:  # a fallen corner: bite the top of the block away with a rough lump
        sx, sy, rad = ruin
        rm = Mesh()
        rm.ico(rad, (sx * w / 2, sy * d / 2, h + rad * 0.15), brick, scale=(1.0, 1.25, 1.0), sub=3, jitter=0.16, rng=rng)
        rc = rm.to_object(name + "_ruin", 0.0)
        rc.hide_render = True; rc.hide_viewport = True
        for target in (body,):
            md = target.modifiers.new("ruin", "BOOLEAN"); md.operation = "DIFFERENCE"; md.object = rc
        extra.append(rc)
    t = trim.to_object(name + "_trim", 0.012)
    if ruin:
        md = t.modifiers.new("ruin", "BOOLEAN"); md.operation = "DIFFERENCE"; md.object = extra[0]
    for ob in (body, cutter, t, *extra):
        ob.location = (x, y, 0.0)
        ob.rotation_euler = (0, 0, yaw)
    return body


def far_block(m, x, y, w, d, h, mat):
    m.box((w, d, h), (x, y, h / 2), mat)


# ---------------------------------------------------------------- the pod (after story/escape_pod.gd)
def pod(name="Pod", condition_soot=0.7):
    """Drop capsule: dark heat shield with an orange rim, squat gumdrop body in twelve facets, flat
    shoulder with a collar and a cap, windows over the door, three stout legs with round pads."""
    pearl = m_painted("#d9d2c4", "pod_pearl", 0.08, 0.9, 0.5, soot=condition_soot)
    orange = m_painted("#d9772b", "pod_orange", 0.1, 0.3, 0.5, soot=condition_soot * 0.6)
    graph = m_metal("#2b2d30", "pod_graphite", 0.5, 0.7)
    shield = m_plain("pod_shield", "#1e1c1b", 0.8, 0.2, 0.5)
    steel = m_metal("#7a7c80", "pod_steel", 0.4, 0.9)
    glass = m_glass(0.0, "pod_glass")
    warm = m_emit("#ff9a4a", 0.55, "pod_cabin")
    seg = 12
    prof = [(0.55, 0.30), (1.18, 0.36), (1.32, 0.50), (1.30, 0.62),   # shield and its rim
            (1.20, 0.66), (1.22, 1.15), (1.10, 1.75), (0.86, 2.18),   # body
            (0.60, 2.30), (0.58, 2.42), (0.36, 2.44), (0.32, 2.62), (0.0, 2.66)]
    mats = [shield, shield, orange, graph, pearl, pearl, pearl, pearl, graph, graph, graph, pearl]
    door = {(4, 6), (4, 7), (5, 6), (5, 7)}
    m = Mesh()
    m.lathe(prof, lambda i: mats[min(i, len(mats) - 1)], seg=seg, smooth=False,
            skip=lambda i, j: (i, j) in door)
    amid = 2 * math.pi * 7 / seg  # the door is facets 6 and 7
    dx, dy = math.cos(amid), math.sin(amid)
    # cabin glow behind the doorway and a dark floor
    m.box((0.9, 0.05, 0.9), (dx * 0.55, dy * 0.55, 1.2), warm, rot=(0, 0, amid - math.pi / 2))
    m.cyl(1.05, 1.05, 0.05, (0, 0, 0.7), graph, seg=12)
    m.box((0.5, 0.3, 0.75), (dx * 0.72, dy * 0.72, 1.05), graph, rot=(0, 0, amid - math.pi / 2))  # the seat
    m.box((0.5, 0.12, 0.5), (dx * 0.66, dy * 0.66, 1.55), graph, rot=(0, 0, amid - math.pi / 2))
    # the door, dropped open as a ramp
    m.box((0.95, 1.1, 0.06), (dx * 1.75, dy * 1.75, 0.42), pearl, rot=(math.radians(-18), 0, amid - math.pi / 2))
    # window row over the door
    for k in (-1, 0, 1):
        a = amid + k * math.radians(22)
        m.box((0.24, 0.05, 0.16), (math.cos(a) * 1.07, math.sin(a) * 1.07, 1.93), glass, rot=(math.radians(-22), 0, a - math.pi / 2))
    # thruster blocks round the shoulder
    for k in range(4):
        a = amid + math.pi / 4 + k * math.pi / 2
        m.box((0.2, 0.2, 0.13), (math.cos(a) * 0.86, math.sin(a) * 0.86, 2.2), graph, rot=(0, 0, a))
    # legs: strut + shock + pad
    for k in range(3):
        a = amid + math.pi / 3 + k * 2 * math.pi / 3
        cx, cy = math.cos(a), math.sin(a)
        m.cyl(0.07, 0.07, 1.1, (cx * 1.45, cy * 1.45, 0.42), steel, rot=(0, math.radians(52), a), seg=10)
        m.cyl(0.045, 0.045, 0.8, (cx * 1.55, cy * 1.55, 0.7), graph, rot=(0, math.radians(75), a), seg=8)
        m.cyl(0.26, 0.3, 0.08, (cx * 1.92, cy * 1.92, 0.04), graph, seg=14)
    ob = m.to_object(name, 0.0)
    return ob, (dx, dy)


def lumi(loc, yaw=0.0, s=1.0):
    """A small stand-in for Lumi (round helmet, black visor, two cyan eyes): for scale, not a model sheet."""
    shell = m_plastic("#e2dccf", "lumi_shell", 0.4)
    visor = m_glass(0.0, "lumi_visor")
    cyan = m_emit("#3fd6e6", 9.0, "lumi_cyan")
    graph = m_metal("#2b2d30", "lumi_graphite", 0.5, 0.6)
    m = Mesh()
    m.sphere(0.2, (0, 0, 0.5), shell, scale=(1.08, 1.0, 0.92))
    m.sphere(0.165, (0, -0.07, 0.5), visor, scale=(1.05, 0.9, 0.78))
    for sx in (-1, 1):
        m.sphere(0.034, (sx * 0.065, -0.213, 0.505), cyan, scale=(1, 0.35, 1.25), seg=12)
        m.cyl(0.055, 0.055, 0.03, (sx * 0.215, 0, 0.5), graph, rot=(0, math.pi / 2, 0), seg=14)
    m.sphere(0.12, (0, 0, 0.24), shell, scale=(1, 0.9, 1.0), seg=16)
    m.cyl(0.07, 0.05, 0.02, (0, 0, 0.1), cyan, seg=14)
    m.cyl(0.006, 0.006, 0.1, (0.05, 0.02, 0.72), graph, seg=6)
    ob = m.to_object("Lumi", 0.0)
    ob.location = loc; ob.rotation_euler = (0, 0, yaw); ob.scale = (s, s, s)
    li = bpy.data.lights.new("LumiGlow", "POINT")
    li.energy = 6.0 * s; li.color = srgb("#3fd6e6")[:3]; li.shadow_soft_size = 0.1
    lo = bpy.data.objects.new("LumiGlow", li)
    bpy.context.scene.collection.objects.link(lo)
    lo.location = (loc[0], loc[1], loc[2] + 0.06 * s)
    return ob


def lamp_post(x, y, lean=(0.0, 0.0), on=True, h=4.2):
    teal = m_painted("#6f8f84", "teal_enamel", 0.7, 0.6, 0.5)
    m = Mesh()
    m.cyl(0.11, 0.08, 0.7, (0, 0, 0.35), teal, seg=10)
    m.cyl(0.055, 0.045, h, (0, 0, h / 2), teal, seg=10)
    m.box((0.7, 0.06, 0.06), (0.3, 0, h - 0.05), teal)
    m.cyl(0.16, 0.1, 0.16, (0.62, 0, h - 0.16), teal, seg=10)
    m.sphere(0.085, (0.62, 0, h - 0.27), m_emit("#ffc98a", 25.0 if on else 0.0, "lamp_on" if on else "lamp_off"), seg=10)
    ob = m.to_object("LampPost", 0.0)
    ob.location = (x, y, 0); ob.rotation_euler = (lean[0], lean[1], 0)
    if on:
        li = bpy.data.lights.new("LampL", "POINT")
        li.energy = 900.0; li.color = srgb("#ffc98a")[:3]; li.shadow_soft_size = 0.12
        lo = bpy.data.objects.new("LampL", li)
        bpy.context.scene.collection.objects.link(lo)
        lo.location = (x + 0.62, y, h - 0.42)
    return ob


def sign_board(text, loc, yaw=0.0, width=3.2, h=2.6):
    """A plain painted sign with real words on two posts."""
    teal = m_painted("#6f8f84", "teal_enamel", 0.7, 0.6, 0.5)
    board = m_painted("#c9c1b0", "signboard", 0.6, 0.2, 0.55)
    m = Mesh()
    for sx in (-1, 1):
        m.cyl(0.05, 0.05, h, (sx * (width / 2 - 0.15), 0, h / 2), teal, seg=8)
    m.box((width, 0.05, 0.62), (0, -0.04, h - 0.4), board)
    ob = m.to_object("Sign", 0.006)
    ob.location = loc; ob.rotation_euler = (0, 0, yaw)
    cu = bpy.data.curves.new("SignText", "FONT")
    cu.body = text; cu.size = 0.34; cu.align_x = "CENTER"; cu.align_y = "CENTER"; cu.extrude = 0.004
    cu.space_character = 1.12
    t = bpy.data.objects.new("SignText", cu)
    bpy.context.scene.collection.objects.link(t)
    t.data.materials.append(m_plain("sign_ink", "#2b2d30", 0.7, 0.0, 0.3))
    t.parent = ob
    t.location = (0, -0.07, h - 0.4); t.rotation_euler = (math.pi / 2, 0, 0)
    return ob


def shrub(m, rng, x, y, z, r=0.5):
    leaf = m_leaf()
    for _ in range(rng.randint(3, 6)):
        rr = r * rng.uniform(0.45, 0.8)
        m.ico(rr, (x + rng.uniform(-r, r) * 0.6, y + rng.uniform(-r, r) * 0.6, z + rr * 0.6 + rng.uniform(0, r * 0.3)),
              leaf, scale=(1, 1, 0.8), sub=2, jitter=0.12, rng=rng)
