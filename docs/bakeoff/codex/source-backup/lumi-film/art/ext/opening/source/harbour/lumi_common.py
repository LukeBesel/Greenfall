# Copied from the lumi helper (wip/lumi/lumi_common.py, 8 Dec) so the harbour scripts stand alone. Unchanged below.
"""Greenfall opening, Lumi lookdev: shared code for the Blender (bpy 5.x, Cycles CPU) scripts in this folder.

Imports the in-game model art/models/aurora/aurora.glb UNCHANGED, poses its parts the way
player/patch_model.gd does at runtime (same pivots, ARM_REST, ARM_SCALE, CLAW_SCALE, three fingers
per claw) and replaces its materials with the lookdev materials described in ../material_values.md.
Nothing here writes into the repo outside art/ext/opening/lumi/.
"""
import math
import os
import numpy as np
import bpy
from mathutils import Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", "..", "..", ".."))
OUT = os.path.abspath(os.path.join(HERE, ".."))
GLB = os.path.join(REPO, "art/models/aurora/aurora.glb")
MASKS = os.path.join(REPO, "art/models/aurora/aurora_masks.png")
SCRATCH = os.environ.get("LUMI_SCRATCH", "/tmp/claude-0/s/546101069151/scratchpad/lumi")

# runtime constants copied from player/patch_model.gd (8 Dec)
ARM_REST = (-0.2, -0.75, 0.55)   # shoulder pitch, elbow bend, roll outward
ARM_SCALE = 0.85
CLAW_SCALE = 1.15
HALF_W, HALF_H = 0.30, 0.19      # visor face half size (m)
HEAD_PARTS = ("head", "ears", "visor", "antenna")


def lin(hexs):
    """'#rrggbb' sRGB -> linear RGBA tuple."""
    hexs = hexs.lstrip("#")
    out = []
    for i in (0, 2, 4):
        c = int(hexs[i:i + 2], 16) / 255.0
        out.append(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4)
    return (out[0], out[1], out[2], 1.0)


SHELL = "#d9d2c4"
GRAPHITE = "#2b2d30"
ORANGE = "#d9772b"
CYAN = "#3fd6e6"


# ------------------------------------------------------------------ scene / render
def reset(w=480, h=270, samples=48, threads=1):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = samples
    sc.cycles.use_adaptive_sampling = True
    sc.cycles.adaptive_threshold = 0.02
    sc.cycles.use_denoising = True
    sc.cycles.denoiser = "OPENIMAGEDENOISE"
    sc.cycles.max_bounces = 6
    sc.cycles.diffuse_bounces = 3
    sc.cycles.glossy_bounces = 4
    sc.cycles.transmission_bounces = 4
    sc.cycles.sample_clamp_indirect = 6.0
    sc.cycles.caustics_reflective = False
    sc.cycles.caustics_refractive = False
    sc.render.threads_mode = "FIXED"
    sc.render.threads = threads
    sc.render.resolution_x = w
    sc.render.resolution_y = h
    sc.render.resolution_percentage = 100
    sc.view_settings.view_transform = "AgX"
    sc.view_settings.look = "AgX - Base Contrast"
    sc.render.image_settings.file_format = "PNG"
    if sc.world is None:
        sc.world = bpy.data.worlds.new("World")
    return sc


def render(path):
    sc = bpy.context.scene
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)


def new_mat(name):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    b = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(b.outputs[0], out.inputs[0])
    return m, nt, b


def simple(name, color, rough=0.5, metal=0.0, emit=None, energy=0.0, coat=0.0, coat_rough=0.05, spec=0.5):
    m, nt, b = new_mat(name)
    b.inputs["Base Color"].default_value = lin(color) if isinstance(color, str) else color
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    b.inputs["Coat Weight"].default_value = coat
    b.inputs["Coat Roughness"].default_value = coat_rough
    b.inputs["Specular IOR Level"].default_value = spec
    if emit:
        b.inputs["Emission Color"].default_value = lin(emit) if isinstance(emit, str) else emit
        b.inputs["Emission Strength"].default_value = energy
    return m


class NT:
    """Tiny node-graph helper."""

    def __init__(self, nt):
        self.nt = nt

    def n(self, typ, **props):
        node = self.nt.nodes.new(typ)
        for k, v in props.items():
            setattr(node, k, v)
        return node

    def link(self, a, b):
        self.nt.links.new(a, b)

    def val(self, v):
        if isinstance(v, (int, float)):
            node = self.n("ShaderNodeValue")
            node.outputs[0].default_value = v
            return node.outputs[0]
        return v

    def math(self, op, a, b=None, c=None, clamp=False):
        node = self.n("ShaderNodeMath", operation=op, use_clamp=clamp)
        for i, v in enumerate((a, b, c)):
            if v is None:
                continue
            if isinstance(v, (int, float)):
                node.inputs[i].default_value = v
            else:
                self.link(v, node.inputs[i])
        return node.outputs[0]

    def smooth(self, x, lo, hi, a=0.0, b=1.0):
        node = self.n("ShaderNodeMapRange", interpolation_type="SMOOTHSTEP")
        self.link(x, node.inputs["Value"])
        node.inputs["From Min"].default_value = lo
        node.inputs["From Max"].default_value = hi
        node.inputs["To Min"].default_value = a
        node.inputs["To Max"].default_value = b
        return node.outputs[0]

    def mixc(self, fac, a, b, blend="MIX"):
        node = self.n("ShaderNodeMix", data_type="RGBA", blend_type=blend)
        node.clamp_factor = True
        for sock, v in ((node.inputs[0], fac), (node.inputs[6], a), (node.inputs[7], b)):
            if isinstance(v, (int, float)):
                sock.default_value = v
            elif isinstance(v, tuple):
                sock.default_value = v
            else:
                self.link(v, sock)
        return node.outputs[2]

    def mixf(self, fac, a, b):
        node = self.n("ShaderNodeMix", data_type="FLOAT")
        node.clamp_factor = True
        for sock, v in ((node.inputs[0], fac), (node.inputs[2], a), (node.inputs[3], b)):
            if isinstance(v, (int, float)):
                sock.default_value = v
            else:
                self.link(v, sock)
        return node.outputs[0]

    def noise(self, vec, scale, detail=3.0, rough=0.55, dim="3D"):
        node = self.n("ShaderNodeTexNoise", noise_dimensions=dim)
        self.link(vec, node.inputs["Vector"])
        node.inputs["Scale"].default_value = scale
        node.inputs["Detail"].default_value = detail
        node.inputs["Roughness"].default_value = rough
        return node.outputs["Fac"]

    def mapping(self, vec, scale=(1, 1, 1), rot=(0, 0, 0), loc=(0, 0, 0)):
        node = self.n("ShaderNodeMapping")
        self.link(vec, node.inputs["Vector"])
        node.inputs["Scale"].default_value = scale
        node.inputs["Rotation"].default_value = rot
        node.inputs["Location"].default_value = loc
        return node.outputs[0]


# ------------------------------------------------------------------ worn paint
def paint_material(name, base=SHELL, wear=1.0, dust=1.0, coat=0.22, base_rough=0.40, debug=None):
    """Warm off-white painted shell: chips to graphite primer on bevel edges (mask atlas G), a few
    clustered flakes on the flats, grime in cavities (atlas B, 1 - AO) with short downward streaks,
    dust climbing from below (world Z), fine two-direction micro-scratches (mostly in roughness)."""
    m, nt, b = new_mat(name)
    g = NT(nt)
    tc = g.n("ShaderNodeTexCoord")
    obj = tc.outputs["Object"]
    img = g.n("ShaderNodeTexImage")
    img.image = bpy.data.images.load(MASKS, check_existing=True)
    img.image.colorspace_settings.name = "Non-Color"
    g.link(tc.outputs["UV"], img.inputs["Vector"])
    sep = g.n("ShaderNodeSeparateColor")
    g.link(img.outputs["Color"], sep.inputs[0])
    ao, edge, cav = sep.outputs[0], sep.outputs[1], sep.outputs[2]
    geo = g.n("ShaderNodeNewGeometry")
    sepp = g.n("ShaderNodeSeparateXYZ")
    g.link(geo.outputs["Position"], sepp.inputs[0])
    wz = sepp.outputs[2]

    # --- chips: edge mask broken up by two noises; low-frequency "where it got knocked" mask
    n_big = g.noise(obj, 7.0, 2.0)
    n_mid = g.noise(obj, 38.0, 4.0, 0.6)
    n_fine = g.noise(obj, 150.0, 3.0, 0.6)
    knocked = g.smooth(n_big, 0.42, 0.62)
    e1 = g.math("MULTIPLY", edge, g.math("ADD", g.math("MULTIPLY", knocked, 0.55), 0.55))
    chip_sig = g.math("ADD", g.math("MULTIPLY", e1, 1.05), g.math("ADD", g.math("MULTIPLY", n_mid, 0.75), g.math("MULTIPLY", n_fine, 0.25)))
    chip_edge = g.smooth(chip_sig, 1.12 - 0.10 * wear, 1.17 - 0.10 * wear)
    # flakes on the flats: irregular blobs from a warped voronoi, only inside sparse clusters
    warp = g.n("ShaderNodeMixRGB")  # vector add of noise
    nz = g.n("ShaderNodeTexNoise")
    g.link(obj, nz.inputs["Vector"])
    nz.inputs["Scale"].default_value = 55.0
    nz.inputs["Detail"].default_value = 2.0
    vadd = g.n("ShaderNodeVectorMath", operation="SCALE")
    g.link(nz.outputs["Color"], vadd.inputs[0])
    vadd.inputs["Scale"].default_value = 0.012
    vsum = g.n("ShaderNodeVectorMath", operation="ADD")
    g.link(obj, vsum.inputs[0])
    g.link(vadd.outputs[0], vsum.inputs[1])
    nt.nodes.remove(warp)
    vor = g.n("ShaderNodeTexVoronoi", feature="F1")
    g.link(vsum.outputs[0], vor.inputs["Vector"])
    vor.inputs["Scale"].default_value = 34.0
    vor.inputs["Randomness"].default_value = 1.0
    cell_r = g.n("ShaderNodeSeparateColor")
    g.link(vor.outputs["Color"], cell_r.inputs[0])
    # each cell gets its own flake radius (most cells: none)
    rad = g.smooth(cell_r.outputs[0], 0.80, 1.0, 0.0, 0.33)
    cluster = g.smooth(g.noise(obj, 3.2, 2.0), 0.50, 0.60)
    flake = g.math("MULTIPLY", g.smooth(g.math("SUBTRACT", rad, vor.outputs["Distance"]), 0.0, 0.035), cluster)
    chip = g.math("MAXIMUM", chip_edge, g.math("MULTIPLY", flake, min(wear, 1.0)))
    # thin bright rim of bare undercoat around chips (lighter, rougher), from a wider threshold
    chip_wide = g.smooth(chip_sig, 1.05 - 0.10 * wear, 1.13 - 0.10 * wear)

    # --- micro scratches: stretched noise in two directions, thresholded to thin lines
    s1 = g.noise(g.mapping(obj, (260, 9, 9), (0.3, 0.5, 0.2)), 1.0, 2.0, 0.5)
    s2 = g.noise(g.mapping(obj, (8, 8, 230), (0.2, -0.4, 0.9)), 1.0, 2.0, 0.5)
    sl1 = g.smooth(g.math("ABSOLUTE", g.math("SUBTRACT", s1, 0.5)), 0.0, 0.012, 1.0, 0.0)
    sl2 = g.smooth(g.math("ABSOLUTE", g.math("SUBTRACT", s2, 0.5)), 0.0, 0.010, 1.0, 0.0)
    scr_zone = g.smooth(g.noise(obj, 5.0, 2.0), 0.45, 0.65)
    scratch = g.math("MULTIPLY", g.math("MAXIMUM", sl1, sl2), g.math("ADD", g.math("MULTIPLY", scr_zone, 0.8), 0.2))

    # --- grime: cavities and occluded folds, broken by noise; short streaks running down from seams
    occl = g.smooth(ao, 0.25, 0.95, 1.0, 0.0)
    streak_n = g.noise(g.mapping(obj, (55, 55, 2.2)), 1.0, 3.0, 0.6)
    streak = g.math("MULTIPLY", g.smooth(streak_n, 0.52, 0.72), g.smooth(g.noise(obj, 4.5, 2.0), 0.40, 0.62))
    gr_n = g.noise(obj, 16.0, 4.0, 0.65)
    grime = g.math("ADD", g.math("MULTIPLY", occl, 0.75), g.math("MULTIPLY", cav, 0.25))
    grime = g.math("MULTIPLY", grime, g.math("ADD", gr_n, 0.45))
    grime = g.math("ADD", grime, g.math("MULTIPLY", streak, 0.22), clamp=True)
    # broad faint staining so large panels are not one flat value
    stain = g.smooth(g.noise(obj, 2.6, 4.0, 0.6), 0.35, 0.75)

    # --- dust from below: world height ramp, lifted by noise, stronger on up-facing ledges
    sepn = g.n("ShaderNodeSeparateXYZ")
    g.link(geo.outputs["Normal"], sepn.inputs[0])
    dust_h = g.smooth(g.math("ADD", wz, g.math("MULTIPLY", g.noise(obj, 6.0, 3.0), -0.30)), -0.05, 0.50, 1.0, 0.0)
    ledge = g.smooth(sepn.outputs[2], 0.55, 0.95, 0.0, 0.25)
    dustm = g.math("MULTIPLY", g.math("ADD", g.math("MULTIPLY", dust_h, 0.60 * dust), g.math("MULTIPLY", ledge, 0.5 * dust)),
                   g.smooth(g.noise(obj, 26.0, 4.0, 0.7), 0.25, 0.8, 0.45, 1.0), clamp=True)

    # --- colour stack
    col = g.mixc(g.math("MULTIPLY", stain, 0.16), lin(base), lin("#bfb3a0"))
    col = g.mixc(g.math("MULTIPLY", grime, 0.80), col, lin("#4a4038"), "MIX")
    col = g.mixc(g.math("MULTIPLY", scratch, 0.22), col, lin("#efe9dc"))
    col = g.mixc(dustm, col, lin("#8f7f6c"))
    col = g.mixc(g.math("MULTIPLY", chip_wide, 0.55), col, lin("#8d8a84"))
    col = g.mixc(chip, col, lin(GRAPHITE))
    rough = g.mixf(g.smooth(g.noise(obj, 9.0, 3.0), 0.3, 0.7), base_rough - 0.07, base_rough + 0.09)
    rough = g.mixf(g.math("MULTIPLY", scratch, 0.7), rough, 0.62)
    rough = g.mixf(grime, rough, 0.78)
    rough = g.mixf(dustm, rough, 0.88)
    rough = g.mixf(chip, rough, 0.58)
    coatw = g.math("MULTIPLY", g.math("SUBTRACT", 1.0, g.math("MAXIMUM", chip, g.math("MAXIMUM", dustm, grime)), clamp=True), coat)
    # --- bump: chips sit below the paint, a breath of orange peel
    h = g.math("ADD", g.math("MULTIPLY", chip, -1.0), g.math("MULTIPLY", n_fine, 0.06))
    h = g.math("ADD", h, g.math("MULTIPLY", scratch, -0.25))
    bump = g.n("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.35
    bump.inputs["Distance"].default_value = 0.0015
    g.link(h, bump.inputs["Height"])
    g.link(bump.outputs[0], b.inputs["Normal"])
    g.link(col, b.inputs["Base Color"])
    g.link(rough, b.inputs["Roughness"])
    g.link(coatw, b.inputs["Coat Weight"])
    b.inputs["Coat Roughness"].default_value = 0.12
    b.inputs["Specular IOR Level"].default_value = 0.5
    if debug:
        em = g.n("ShaderNodeEmission")
        src = {"ao": ao, "edge": edge, "cav": cav, "chip": chip, "grime": grime, "dust": dustm, "scratch": scratch}[debug]
        g.link(src, em.inputs[0])
        g.link(em.outputs[0], nt.nodes["Material Output"].inputs[0])
    return m


def metal_material(name, color, rough, metal=1.0, wear_color=None, dust=0.6, aniso=0.0):
    """Graphite / steel parts: roughness breakup, dust from below, grime in folds (same atlas)."""
    m, nt, b = new_mat(name)
    g = NT(nt)
    tc = g.n("ShaderNodeTexCoord")
    obj = tc.outputs["Object"]
    img = g.n("ShaderNodeTexImage")
    img.image = bpy.data.images.load(MASKS, check_existing=True)
    img.image.colorspace_settings.name = "Non-Color"
    sep = g.n("ShaderNodeSeparateColor")
    g.link(img.outputs["Color"], sep.inputs[0])
    ao, edge = sep.outputs[0], sep.outputs[1]
    geo = g.n("ShaderNodeNewGeometry")
    sepp = g.n("ShaderNodeSeparateXYZ")
    g.link(geo.outputs["Position"], sepp.inputs[0])
    dust_h = g.smooth(g.math("ADD", sepp.outputs[2], g.math("MULTIPLY", g.noise(obj, 6.0, 3.0), -0.30)), -0.05, 0.50, 1.0, 0.0)
    dustm = g.math("MULTIPLY", g.math("MULTIPLY", dust_h, dust), g.smooth(g.noise(obj, 26.0, 4.0, 0.7), 0.25, 0.8, 0.4, 1.0), clamp=True)
    occl = g.math("MULTIPLY", g.smooth(ao, 0.25, 0.95, 1.0, 0.0), g.math("ADD", g.noise(obj, 16.0, 4.0), 0.3))
    col = lin(color) if isinstance(color, str) else color
    c = g.mixc(g.math("MULTIPLY", occl, 0.5), col, lin("#1a1715"))
    if wear_color:
        ew = g.smooth(g.math("ADD", edge, g.math("MULTIPLY", g.noise(obj, 45.0, 3.0), 0.6)), 1.05, 1.25)
        c = g.mixc(g.math("MULTIPLY", ew, 0.7), c, lin(wear_color))
    c = g.mixc(g.math("MULTIPLY", dustm, 0.75), c, lin("#857565"))
    r = g.mixf(g.smooth(g.noise(obj, 12.0, 3.0), 0.3, 0.7), rough - 0.06, rough + 0.08)
    r = g.mixf(dustm, r, 0.85)
    g.link(c, b.inputs["Base Color"])
    g.link(r, b.inputs["Roughness"])
    g.link(g.mixf(dustm, metal, metal * 0.3), b.inputs["Metallic"])
    b.inputs["Anisotropic"].default_value = aniso
    return m


# ------------------------------------------------------------------ face
def eye_image(res=(1536, 972)):
    """R = eye core (crescent + catch dot), G = tight halo, B = broad glow inside the visor."""
    w, h = res
    xs = (np.arange(w) + 0.5) / w * 2 * HALF_W - HALF_W       # object x (viewer's right is -x)
    ys = (np.arange(h) + 0.5) / h * 2 * HALF_H - HALF_H       # up
    X, Y = np.meshgrid(xs, ys)
    R = 0.53 * HALF_H
    gd = np.array([-0.70, 0.71])
    gd /= np.linalg.norm(gd)
    aa = 0.0016
    core = np.zeros_like(X)
    halo = np.zeros_like(X)
    wide = np.zeros_like(X)
    for cx in (0.71 * HALF_H, -0.71 * HALF_H):
        cy = 0.02 * HALF_H
        dx, dy = X - cx, Y - cy
        r = np.hypot(dx, dy)
        disc = np.clip((R - r) / aa * 0.5 + 0.5, 0, 1)
        # crescent: the dark pupil is a smaller disc pushed toward the upper right (concept portrait)
        hr = 0.64 * R
        hx, hy = gd * 0.24 * R
        rh = np.hypot(dx - hx, dy - hy)
        hole = np.clip((hr - rh) / aa * 0.5 + 0.5, 0, 1)
        cres = disc * (1 - hole)
        # brighter along the thick middle of the crescent, slightly lower at its rims
        shade = 0.82 + 0.18 * np.clip(np.minimum(R - r, rh - hr) / (0.16 * R), 0, 1)
        gx, gy = gd * 0.50 * R
        dot = np.clip((0.085 * R - np.hypot(dx - gx, dy - gy)) / aa * 0.5 + 0.5, 0, 1)
        core += cres * shade + dot * 1.1
        d_out = np.maximum(r - R, 0)
        d_in = np.maximum(hr - rh, 0)
        halo += np.exp(-(d_out / (0.10 * R)) ** 2) * (1 - disc) * 0.6 + np.exp(-(d_in / (0.10 * R)) ** 2) * hole * 0.45
        wide += np.exp(-(r / (1.9 * R)) ** 2)
    px = np.zeros((h, w, 4), np.float32)
    px[..., 0] = np.clip(core, 0, 1.2)
    px[..., 1] = np.clip(halo, 0, 1)
    px[..., 2] = np.clip(wide, 0, 1)
    px[..., 3] = 1
    im = bpy.data.images.new("lumi_eyes", w, h, alpha=False, float_buffer=True)
    im.colorspace_settings.name = "Non-Color"
    im.pixels.foreach_set(px.ravel())
    im.pack()
    return im


def face_material(energy=1.0):
    """Glossy deep-black visor glass with the two cyan crescents behind it.
    Custom properties on the material drive the animation: nodes 'EyeEnergy' and 'EyeOpen'."""
    m, nt, b = new_mat("face")
    g = NT(nt)
    tc = g.n("ShaderNodeTexCoord")
    sep = g.n("ShaderNodeSeparateXYZ")
    g.link(tc.outputs["Object"], sep.inputs[0])
    en = g.n("ShaderNodeValue", name="EyeEnergy")
    en.outputs[0].default_value = energy
    op = g.n("ShaderNodeValue", name="EyeOpen")
    op.outputs[0].default_value = 1.0
    cz = 0.02 * HALF_H
    u = g.math("ADD", g.math("DIVIDE", sep.outputs[0], 2 * HALF_W), 0.5)
    zz = g.math("ADD", g.math("DIVIDE", g.math("SUBTRACT", sep.outputs[2], cz), g.math("MAXIMUM", op.outputs[0], 0.03)), cz)
    v = g.math("ADD", g.math("DIVIDE", zz, 2 * HALF_H), 0.5)
    comb = g.n("ShaderNodeCombineXYZ")
    g.link(u, comb.inputs[0])
    g.link(v, comb.inputs[1])
    img = g.n("ShaderNodeTexImage", extension="CLIP", interpolation="Cubic")
    img.image = eye_image()
    g.link(comb.outputs[0], img.inputs["Vector"])
    ch = g.n("ShaderNodeSeparateColor")
    g.link(img.outputs["Color"], ch.inputs[0])
    sn = g.n("ShaderNodeSeparateXYZ")
    g.link(tc.outputs["Normal"], sn.inputs[0])
    front = g.smooth(sn.outputs[1], 0.55, 0.8)
    # a nearly shut eye dims (the lid line), like the game's blink
    lid = g.smooth(op.outputs[0], 0.03, 0.30, 0.25, 1.0)
    e = g.math("ADD", g.math("MULTIPLY", ch.outputs[0], 2.6), g.math("ADD", g.math("MULTIPLY", ch.outputs[1], 0.30), g.math("MULTIPLY", ch.outputs[2], 0.035)))
    e = g.math("MULTIPLY", g.math("MULTIPLY", e, front), g.math("MULTIPLY", en.outputs[0], lid))
    b.inputs["Base Color"].default_value = (0.004, 0.005, 0.007, 1)
    b.inputs["Roughness"].default_value = 0.045
    b.inputs["IOR"].default_value = 1.52
    b.inputs["Coat Weight"].default_value = 0.6
    b.inputs["Coat Roughness"].default_value = 0.02
    b.inputs["Emission Color"].default_value = lin(CYAN)
    g.link(e, b.inputs["Emission Strength"])
    return m


def build_materials(eye_energy=1.0, glow=1.0, debug=None):
    M = {}
    M["paint"] = paint_material("paint", debug=debug)
    M["plate"] = paint_material("plate", base="#d3ccbf", wear=0.8, coat=0.15, base_rough=0.46)
    M["claw"] = paint_material("claw", base="#b9b3a8", wear=1.25, coat=0.08, base_rough=0.50)
    M["trim"] = metal_material("trim", "#3a3c40", 0.50, metal=0.25, wear_color="#77766f")
    M["dark"] = metal_material("dark", "#232528", 0.36, metal=0.85, wear_color="#6c6a66")
    M["steel"] = metal_material("steel", "#8b8a86", 0.30, metal=1.0, dust=0.5, aniso=0.5)
    M["fin"] = metal_material("fin", "#2f3a3d", 0.42, metal=0.6, wear_color="#70777a", dust=0.2)
    M["cable"] = simple("cable", "#131314", rough=0.62)
    M["screen"] = simple("screen", (0.004, 0.005, 0.007, 1), rough=0.07, coat=0.5, coat_rough=0.03)
    M["face"] = face_material(eye_energy)
    M["glow"] = simple("glow", "#0d3338", rough=0.35, emit=CYAN, energy=2.2 * glow)
    M["glow_soft"] = simple("glow_soft", "#0d3338", rough=0.35, emit=CYAN, energy=2.6 * glow)
    M["thruster"] = simple("thruster", "#0d3338", rough=0.35, emit=CYAN, energy=3.0 * glow)
    M["thruster_core"] = simple("thruster_core", "#0d3338", rough=0.35, emit="#8fe9f2", energy=3.4 * glow)
    # the one service-orange band of the bible: painted, with a faint lamp behind it
    M["accent"] = simple("accent", ORANGE, rough=0.45, coat=0.2, emit=ORANGE, energy=0.0)
    M["latch"] = simple("latch", ORANGE, rough=0.38, coat=0.3, emit="#f07a1c", energy=0.55)
    M["lamp_accent"] = simple("lamp_accent", "#d98a1e", rough=0.3, coat=0.4, emit="#f5a019", energy=0.8)
    M["paddle"] = paint_material("paddle", base="#d99a2b", wear=0.7, dust=0.2, coat=0.3, base_rough=0.38)
    M["paddle_edge"] = simple("paddle_edge", "#e9b860", rough=0.35, emit="#f2b64e", energy=0.5)
    return M


# ------------------------------------------------------------------ model
_C = np.array([[1, 0, 0, 0], [0, 0, -1, 0], [0, 1, 0, 0], [0, 0, 0, 1]], float)   # glTF (y up) -> Blender (z up)


def _rot(axis, a):
    c, s = math.cos(a), math.sin(a)
    m = np.eye(4)
    i, j = {"x": (1, 2), "y": (2, 0), "z": (0, 1)}[axis]
    m[i, i], m[i, j], m[j, i], m[j, j] = c, -s, s, c
    return m


def _xf(pos=(0, 0, 0), r=(0, 0, 0), s=1.0):
    m = _rot("y", r[1]) @ _rot("x", r[0]) @ _rot("z", r[2])   # Godot's YXZ euler order
    m[:3, :3] *= s
    m[:3, 3] = pos
    return m


def load_parts(mats):
    """Import aurora.glb once; returns {part name: template object} (hidden from render)."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=GLB)
    parts = {}
    for o in set(bpy.data.objects) - before:
        if o.type != "MESH":
            continue
        for slot in o.material_slots:
            nm = slot.material.name.split(".")[0]
            slot.material = mats[nm]
        for p in o.data.polygons:
            p.use_smooth = True
        o["pivot"] = [o.location.x, o.location.z, -o.location.y]   # back to glTF space
        o.hide_render = True
        o.hide_viewport = True
        parts[o.name] = o
    return parts


def place(parts, root=None, head=(0, 0, 0), arm_r=None, arm_l=None, tag="lumi"):
    """Instance the posed robot. root: Blender-space Matrix. head: (pitch, yaw, roll) rad, Godot axes
    (yaw + turns his face toward his own left). arm_*: (shoulder pitch, shoulder roll, elbow bend),
    None = the game's idle rest. Returns the list of new objects."""
    root = root or Matrix.Identity(4)
    P = {n: np.array(o["pivot"], float) for n, o in parts.items()}
    out = [(_xf(), "body"), (_xf(), "thruster"), (_xf(P["hatch"]), "hatch"), (_xf(P["icon_recycle"]), "icon_recycle")]
    turn = _xf(P["head"]) @ _xf(r=head) @ _xf(-P["head"])
    for n in HEAD_PARTS:
        out.append((turn @ _xf(P[n]), n))
    for side, sfx, arm in ((1.0, "_r", arm_r), (-1.0, "_l", arm_l)):
        sp, ep, wp = P["arm_shoulder" + sfx], P["arm_elbow" + sfx], P["arm_wrist" + sfx]
        a3 = arm or (ARM_REST[0], side * ARM_REST[2], ARM_REST[1])
        sh = _xf(sp, (a3[0], 0, a3[1]), ARM_SCALE)
        el = sh @ _xf(ep - sp, (a3[2], 0, 0))
        wr = el @ _xf(wp - ep)
        out += [(sh, "arm_shoulder" + sfx), (el, "arm_elbow" + sfx), (wr, "arm_wrist" + sfx)]
        for k in range(3):
            a = 2 * math.pi * k / 3.0 + math.pi * 0.5
            d = (math.cos(a), math.sin(a))
            f = wr @ _xf((d[0] * 0.036, d[1] * 0.036, -0.058), (-d[1] * 0.12, d[0] * 0.12, 0), CLAW_SCALE) @ _xf(r=(0, 0, a - math.pi * 0.5))
            out.append((f, "finger"))
            out.append((f @ _xf((0, 0, -0.05), (-0.35, 0, 0)), "finger_tip"))
    objs = []
    col = bpy.context.scene.collection
    for mg, name in out:
        o = parts[name].copy()
        o.name = "%s_%s" % (tag, name)
        o.hide_render = False
        o.hide_viewport = False
        col.objects.link(o)
        o.matrix_world = root @ Matrix((_C @ mg @ _C.T).tolist())
        objs.append(o)
    return objs


def hover_light(root=None, power=3.0, radius=0.12):
    """The soft cyan pool under the hover unit (a small downward spot; no volumetric cone)."""
    root = root or Matrix.Identity(4)
    ld = bpy.data.lights.new("hover", "SPOT")
    ld.color = lin(CYAN)[:3]
    ld.energy = power
    ld.spot_size = math.radians(140)
    ld.spot_blend = 1.0
    ld.shadow_soft_size = radius
    o = bpy.data.objects.new("hover", ld)
    bpy.context.scene.collection.objects.link(o)
    o.matrix_world = root @ Matrix.Translation((0, 0, 0.105))
    return o


def area(name, loc, target, size, power, color=(1, 1, 1), size_y=None, visible=True):
    ld = bpy.data.lights.new(name, "AREA")
    ld.energy = power
    ld.color = color[:3]
    ld.size = size
    if size_y:
        ld.shape = "RECTANGLE"
        ld.size_y = size_y
    o = bpy.data.objects.new(name, ld)
    bpy.context.scene.collection.objects.link(o)
    o.location = loc
    aim(o, target)
    o.visible_camera = visible
    return o


def aim(o, target):
    from mathutils import Vector
    d = Vector(target) - Vector(o.location)
    o.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()


def camera(loc, target, lens=85, ortho=None, fstop=None, focus=None):
    cd = bpy.data.cameras.new("cam")
    o = bpy.data.objects.new("cam", cd)
    bpy.context.scene.collection.objects.link(o)
    o.location = loc
    aim(o, target)
    if ortho:
        cd.type = "ORTHO"
        cd.ortho_scale = ortho
    else:
        cd.lens = lens
    if fstop:
        cd.dof.use_dof = True
        cd.dof.aperture_fstop = fstop
        cd.dof.focus_distance = focus
    cd.clip_end = 500
    bpy.context.scene.camera = o
    return o


def stats(path):
    from PIL import Image
    a = np.asarray(Image.open(path).convert("RGB")).astype(float)
    l = a.mean(axis=2)
    return "mean %.1f  crushed(0) %.2f%%  clipped(255) %.2f%%" % (l.mean(), 100 * (a.max(axis=2) <= 0).mean(), 100 * (a.min(axis=2) >= 255).mean())
