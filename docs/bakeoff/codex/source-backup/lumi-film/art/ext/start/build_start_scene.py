# Look-dev for the starting scene: the yard where the opening film hands over to play.
# Lumi wakes at 4% beside the Settlers' old workbench, the pod smoking behind, the town dead and quiet.
# Builds the whole set from the repo's own assets (Lumi's aurora.glb, the Poly Haven props and
# textures in art/vendor) plus a few simple props modelled here, and renders one still.
#
#   python3 art/ext/start/build_start_scene.py --look dusk --shot play --out art/ext/start/renders/x.jpg
#   looks: dusk | day | night | fixed (dusk, with the workbench repaired and its lamp on)
#   shots: play | wake | wide
#   --res 1600x900 --samples 96 --seed 7 [--blend out.blend]
#
# Needs the Blender 5.3 Python module (pip install bpy). Cycles on the CPU, no GPU needed.
# Units are metres, Z up. The camera looks toward +Y; the low sun stands behind the town at +Y.
# Colours follow docs/ART_DIRECTION.md (branch art/direction): sections 2 (palette), 4 (accents), 5 (light).
import argparse
import math
import os
import random
import sys

import bpy
import bmesh
from mathutils import Euler, Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
PH = os.path.join(REPO, "art", "vendor", "polyhaven")

ap = argparse.ArgumentParser()
ap.add_argument("--look", default="dusk")
ap.add_argument("--shot", default="play")
ap.add_argument("--out", default=os.path.join(HERE, "renders", "out.jpg"))
ap.add_argument("--res", default="1600x900")
ap.add_argument("--samples", type=int, default=96)
ap.add_argument("--seed", type=int, default=7)
ap.add_argument("--blend", default="")
ap.add_argument("--no-haze", action="store_true")
ap.add_argument("--threads", type=int, default=1)       # round 2: the CPU is shared, one thread
ap.add_argument("--anim", default="")                   # "s10": the hand-off, frame by frame
ap.add_argument("--frames", default="")                 # "a-b" (inclusive) of the animation
ap.add_argument("--frames-dir", default="/tmp/gf2/start/s10")
ap.add_argument("--hold-frames", default="")            # "a-b": after the glide, Lumi's part of the play frame for these frames
ap.add_argument("--hold-dir", default="/tmp/gf2/start/s10_hold")
ap.add_argument("--guide", type=float, default=0.0)     # the amber guide column at the bench in a still (0..1)
ap.add_argument("--fast", action="store_true")
ap.add_argument("--bare", action="store_true")
ap.add_argument("--vol-haze", action="store_true")      # round 1's haze as a real volume (slow); default: haze in the shaders
ap.add_argument("--driver", default="")                 # round 3: a script run inside this file once the yard stands (it builds the crash, the cameras, the frames)
ap.add_argument("--dargs", default="")                  # round 3: "key=value key=value" for the driver
ap.add_argument("--border", default="")                 # x0,y0,x1,y1 (0..1 from the bottom left): render this part only          # animation settings: fewer bounces, coarser volume
A = ap.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:])
R = random.Random(A.seed)


def srgb(h, a=1.0):
    """'#rrggbb' to the linear RGBA Blender wants."""
    h = h.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
    return tuple(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c) + (a,)


# The palette, as written in the art direction page.
P = {
    "asphalt": "#55453d", "asphalt_shade": "#3b3634", "slab": "#8c7671", "brick": "#6b4a40", "stone": "#433939",
    "cardboard": "#a8875f", "rust": "#8a4a2a", "wet_wood": "#4a3c30", "shell": "#d9d2c4", "graphite": "#2b2d30",
    "orange": "#d9772b", "teal": "#6f8f84", "leaf_shade": "#3d5a2a", "leaf_mid": "#5c7a3a",
    "cyan": "#3fd6e6", "amber": "#ffb342", "red": "#e2472f", "hazard": "#b89a3a", "lamp": "#ffc98a",
}

LOOKS = {
    # elev / az: where the key stands (az 0 = straight behind the scene at +Y, positive = to the right).
    # Round 2: every hour is a warm key against a cool sky fill. sky_tint multiplies the sky dome (the fill).
    "dusk": dict(elev=6.5, az=-9, key="#ffb070", key_w=11.0, sky=0.50, sky_tint=(0.80, 0.95, 1.30), exposure=-0.35,
                 haze=0.0015, haze_col="#b9a8a2", cloud_lit="#ffc79a", cloud_dark="#46536e", cover=0.52, air=1.2, dust=1.1,
                 lumi_glow=1.6, win_lit=0.03, win_w=3.0),
    "day": dict(elev=34, az=-128, key="#ffe6c0", key_w=5.2, sky=0.085, sky_tint=(0.85, 0.97, 1.22), exposure=0.10,
                haze=0.0011, haze_col="#c5cbd3", cloud_lit="#fbf3e8", cloud_dark="#c3c8d4", cover=0.50, air=1.0, dust=1.2,
                lumi_glow=2.2, win_lit=0.0, win_w=0.0),
    "night": dict(elev=38, az=-128, key="#7ea2f0", key_w=0.32, sky=0.0, sky_tint=(1, 1, 1), exposure=3.1, wet=0.035,
                  haze=0.0008, haze_col="#3c4d73", cloud_lit="#2a3a5e", cloud_dark="#080d1a", cover=0.45, air=1.0, dust=1.0,
                  lumi_glow=0.085, win_lit=0.035, win_w=0.16, lamps=True),
}
LOOKS["fixed"] = dict(LOOKS["dusk"])
LK = LOOKS[A.look]
FIXED = A.look == "fixed"
NIGHT = A.look == "night"

# ----------------------------------------------------------------------------------------------
# Small helpers
# ----------------------------------------------------------------------------------------------
# Round 2: the real film Lumi (art/ext/opening/lumi/build_lumi.py: the game mesh, shaded to the concept).
# Its assemble() starts from an empty file, so it runs first and the yard is built round her.
sys.path.insert(0, os.path.join(REPO, "art", "ext", "opening", "lumi"))
import build_lumi as BL  # noqa: E402

LUMI_RIG = BL.assemble("rest")
BL.materials(LUMI_RIG, LK["lumi_glow"] * (1.0 if A.look != "fixed" else 1.3))
S = bpy.context.scene
COL = S.collection
STORE = bpy.data.collections.new("store")  # imported originals, never rendered


def new_mat(name):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    return m, nt, nt.nodes["Principled BSDF"]


def node(nt, kind, **kw):
    n = nt.nodes.new(kind)
    for k, v in kw.items():
        if k == "inputs":
            for ik, iv in v.items():
                n.inputs[ik].default_value = iv
        else:
            setattr(n, k, v)
    return n


def math_n(nt, op, a, b=None, c=None, clamp=False):
    """A Math node; a/b/c are sockets or numbers. SMOOTHSTEP(value, edge0, edge1) is a Map Range."""
    if op == "SMOOTHSTEP":
        n = node(nt, "ShaderNodeMapRange", interpolation_type="SMOOTHSTEP")
        for i, v in enumerate((a, b, c)):
            if isinstance(v, (int, float)):
                n.inputs[i].default_value = v
            else:
                nt.links.new(v, n.inputs[i])
        return n.outputs[0]
    n = node(nt, "ShaderNodeMath", operation=op, use_clamp=clamp)
    for i, v in enumerate((a, b, c)):
        if v is None:
            continue
        if isinstance(v, (int, float)):
            n.inputs[i].default_value = v
        else:
            nt.links.new(v, n.inputs[i])
    return n.outputs[0]


def mix_col(nt, fac, a, b, blend="MIX"):
    n = node(nt, "ShaderNodeMix", data_type="RGBA", blend_type=blend)
    for sock, v in ((n.inputs[0], fac), (n.inputs[6], a), (n.inputs[7], b)):
        if isinstance(v, (int, float)):
            sock.default_value = v if sock.type == "VALUE" else (v, v, v, 1)
        elif isinstance(v, tuple):
            sock.default_value = v
        else:
            nt.links.new(v, sock)
    return n.outputs[2]


def ramp(nt, src, stops):
    n = node(nt, "ShaderNodeValToRGB")
    els = n.color_ramp.elements
    while len(els) < len(stops):
        els.new(0.5)
    for e, (pos, colr) in zip(els, stops):
        e.position = pos
        e.color = colr if isinstance(colr, tuple) else (colr, colr, colr, 1)
    nt.links.new(src, n.inputs[0])
    return n.outputs[0]


def noise(nt, scale, detail=6.0, rough=0.55, vec=None, w=None):
    n = node(nt, "ShaderNodeTexNoise", inputs={"Scale": scale, "Detail": detail, "Roughness": rough})
    if vec is not None:
        nt.links.new(vec, n.inputs["Vector"])
    return n.outputs[0]


def world_pos(nt):
    return node(nt, "ShaderNodeNewGeometry").outputs["Position"]


def obj_coord(nt, obj=None):
    n = node(nt, "ShaderNodeTexCoord")
    if obj is not None:
        n.object = obj
    return n.outputs["Object"]


def load_img(path, data=False):
    img = bpy.data.images.load(path, check_existing=True)
    if data:
        img.colorspace_settings.name = "Non-Color"
    return img


def ph_tex(nt, name, scale, vec=None, res="1k"):
    """Poly Haven texture set (diff, arm, nor_gl), box-projected in world space. Returns (colour, rough, normal)."""
    base = os.path.join(PH, "textures", name, "%s_%%s_%s.jpg" % (name, res))
    mp = node(nt, "ShaderNodeMapping", inputs={"Scale": (scale, scale, scale)})
    nt.links.new(vec if vec is not None else world_pos(nt), mp.inputs[0])
    out = []
    for kind, data in (("diff", False), ("arm", True), ("nor_gl", True)):
        t = node(nt, "ShaderNodeTexImage", projection="BOX", projection_blend=0.25, image=load_img(base % kind, data))
        nt.links.new(mp.outputs[0], t.inputs[0])
        out.append(t.outputs[0])
    sep = node(nt, "ShaderNodeSeparateColor")
    nt.links.new(out[1], sep.inputs[0])
    nm = node(nt, "ShaderNodeNormalMap")
    nt.links.new(out[2], nm.inputs["Color"])
    return out[0], sep.outputs[1], nm


def bump_from(nt, colr, strength=0.5, dist=0.02):
    """Relief from a photo's own light and dark. The meshes here have no UVs, so a tangent-space normal map
    has no tangent to stand on (round 1 lit the street by a garbage normal: the 'snow'); a bump needs none."""
    bw = node(nt, "ShaderNodeRGBToBW")
    nt.links.new(colr, bw.inputs[0])
    bn = node(nt, "ShaderNodeBump", inputs={"Strength": strength, "Distance": dist})
    nt.links.new(bw.outputs[0], bn.inputs["Height"])
    return bn


def tint(nt, colr, target_hex, amount=0.7):
    """Pull a photo texture toward a palette colour while keeping its detail (overlay-like)."""
    hsv = node(nt, "ShaderNodeHueSaturation", inputs={"Saturation": 0.0, "Value": 1.0})
    nt.links.new(colr, hsv.inputs["Color"])
    # grey detail (about 0.2 linear mid) times the palette colour, mixed back with the photo
    mul = mix_col(nt, 1.0, hsv.outputs[0], tuple(min(1.0, c * 3.3) for c in srgb(target_hex)[:3]) + (1,), "MULTIPLY")
    return mix_col(nt, amount, colr, mul)


def box(name, size, loc=(0, 0, 0), bevel=0.0, mat=None, rot=(0, 0, 0), segs=2, parent=None):
    """A box with its centre at loc; bevel in metres."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    if bevel > 0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=segs, affect="EDGES", profile=0.5)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    o.location = loc
    o.rotation_euler = rot
    COL.objects.link(o)
    if bevel > 0:
        # Round 2: only the bevel strips are smooth. With every face smooth, a slab's flat top took its corners'
        # leaning normals and a low sun drew a false dark band across each slab.
        for p in me.polygons:
            p.use_smooth = max(abs(c) for c in p.normal) < 0.999
    if mat:
        me.materials.append(mat)
    if parent:
        o.parent = parent
    return o


def cyl(name, r, h, loc=(0, 0, 0), mat=None, rot=(0, 0, 0), segs=24, r2=None, bevel=0.0, parent=None):
    """A cylinder (or cone, r2 at the top) standing on loc."""
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=segs, radius1=r, radius2=r if r2 is None else r2, depth=h)
    bmesh.ops.translate(bm, vec=(0, 0, h / 2), verts=bm.verts)
    if bevel > 0:
        bmesh.ops.bevel(bm, geom=[e for e in bm.edges if abs(e.verts[0].co.z - e.verts[1].co.z) < 1e-5],
                        offset=bevel, segments=2, affect="EDGES")
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    o = bpy.data.objects.new(name, me)
    o.location = loc
    o.rotation_euler = rot
    COL.objects.link(o)
    if mat:
        me.materials.append(mat)
    if parent:
        o.parent = parent
    return o


def empty(name, loc=(0, 0, 0), rot=(0, 0, 0), parent=None):
    e = bpy.data.objects.new(name, None)
    e.location = loc
    e.rotation_euler = rot
    COL.objects.link(e)
    if parent:
        e.parent = parent
    return e


_TPL = {}


def template(path):
    """Import a glTF once and join it into one hidden mesh used for instances."""
    if path in _TPL:
        return _TPL[path]
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]
    meshes = [o for o in new if o.type == "MESH"]
    bpy.ops.object.select_all(action="DESELECT")
    for o in meshes:
        o.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    if len(meshes) > 1:
        bpy.ops.object.join()
    tpl = bpy.context.view_layer.objects.active
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    for o in new:
        try:
            if o != tpl and o.type != "MESH":
                bpy.data.objects.remove(o)
        except ReferenceError:
            pass
    # Pull every vendor prop into the palette: trash is beige, grey and brown first, with a few faded reds and blues.
    for slot in tpl.material_slots:
        m = slot.material
        if m is None or m.get("muted"):
            continue
        m["muted"] = True
        nt = m.node_tree
        b = nt.nodes.get("Principled BSDF")
        if b and b.inputs["Base Color"].is_linked:
            src = b.inputs["Base Color"].links[0].from_socket
            # (periwinkle's flowers are violet, and violet is not in this world: they go to a pale grey)
            hs = node(nt, "ShaderNodeHueSaturation", inputs={"Saturation": 0.55 if "periwinkle" not in path else 0.12, "Value": 0.88})
            nt.links.new(src, hs.inputs["Color"])
            nt.links.new(hs.outputs[0], b.inputs["Base Color"])
    for c in list(tpl.users_collection):
        c.objects.unlink(tpl)
    STORE.objects.link(tpl)
    _TPL[path] = tpl
    return tpl


def prop(name, loc, rz=0.0, scale=1.0, tilt=(0, 0), parent=None):
    """An instance of a Poly Haven model by folder name."""
    tpl = template(os.path.join(PH, "models", name, "%s_1k.gltf" % name))
    o = bpy.data.objects.new(name, tpl.data)
    o.location = loc
    o.rotation_euler = (tilt[0], tilt[1], rz)
    o.scale = (scale,) * 3
    COL.objects.link(o)
    if parent:
        o.parent = parent
    if name.startswith("street_lamp"):
        o.visible_shadow = False   # a lit lamp's light must get out of its own lantern
    return o


# ----------------------------------------------------------------------------------------------
# Materials (the eight of the art direction page, section 3)
# ----------------------------------------------------------------------------------------------
def ground_mat(name, tex, scale, colour, puddles, puddle_scale, damp=0.8, tint_amt=0.75, rim=0.22, dark=1.0,
               dry=(0.74, 0.96), stains=0.5):
    """Concrete and asphalt: dark, damp, with puddles that mirror the sky.
    Round 2: dry ground is truly rough (dry = roughness range), so at a low angle it no longer mirrors the bright
    horizon as a pale sheet (the round-1 'snow' at night). The wet look comes from three clear states: dry and
    matt, damp and dark with a soft sheen, and standing water that is a real mirror. Old stains break the plane."""
    m, nt, b = new_mat(name)
    colr, rough, nm = ph_tex(nt, tex, scale)
    nm.space = "WORLD"   # a floor: the map's up is the world's up (no UVs here, so no tangent space)
    colr = tint(nt, colr, colour, tint_amt)
    if dark != 1.0:
        colr = mix_col(nt, 1.0, colr, (dark, dark, dark, 1), "MULTIPLY")
    wp = world_pos(nt)
    # stains: oil and old run-off, large soft shapes, darker and a little warmer or cooler than the ground
    st = ramp(nt, noise(nt, 0.11, 4.0, 0.62, wp, w=3.1), [(0.50, 0.0), (0.70, 1.0)])
    colr = mix_col(nt, math_n(nt, "MULTIPLY", st, stains), colr, mix_col(nt, 1.0, colr, (0.42, 0.37, 0.34, 1), "MULTIPLY"))
    st2 = ramp(nt, noise(nt, 0.9, 5.0, 0.7, wp, w=9.7), [(0.60, 0.0), (0.74, 1.0)])
    colr = mix_col(nt, math_n(nt, "MULTIPLY", st2, stains * 0.8), colr, mix_col(nt, 1.0, colr, (0.30, 0.29, 0.30, 1), "MULTIPLY"))
    big = noise(nt, puddle_scale, 3.0, 0.5, wp)
    small = noise(nt, puddle_scale * 5.0, 2.0, 0.5, wp)
    field = math_n(nt, "ADD", math_n(nt, "MULTIPLY", big, 0.8), math_n(nt, "MULTIPLY", small, 0.2))
    pud = ramp(nt, field, [(puddles, 0.0), (puddles + 0.015, 1.0)])
    wet = ramp(nt, field, [(puddles - 0.075, 0.0), (puddles - 0.015, 1.0)])  # the dark damp rim round each puddle
    colr = mix_col(nt, math_n(nt, "MULTIPLY", wet, 0.62), colr, (0.010, 0.010, 0.011, 1))
    nt.links.new(colr, b.inputs["Base Color"])
    r = node(nt, "ShaderNodeMapRange", inputs={"From Min": 0.2, "From Max": 0.9, "To Min": dry[0], "To Max": dry[1]})
    nt.links.new(rough, r.inputs[0])
    r = math_n(nt, "MULTIPLY", r.outputs[0], damp)
    r = mix_col(nt, wet, r, rim)
    r = mix_col(nt, pud, r, 0.012)
    nt.links.new(r, b.inputs["Roughness"])
    nt.links.new(mix_col(nt, wet, 0.18, 0.5), b.inputs["Specular IOR Level"])
    nt.links.new(math_n(nt, "SUBTRACT", 1.0, math_n(nt, "MAXIMUM", pud, math_n(nt, "MULTIPLY", wet, 0.6))), nm.inputs["Strength"])
    nt.links.new(nm.outputs[0], b.inputs["Normal"])
    return m


def enamel(name, colour, rough=0.5, chips=0.5, dirt=0.6, dirt_h=0.55, metal_under=True, soot=0.0):
    """Painted metal: chips at edges show dark primer then rust, dirt climbs from the ground."""
    m, nt, b = new_mat(name)
    oc = obj_coord(nt)
    wp = world_pos(nt)
    n1 = noise(nt, 9.0, 8.0, 0.65, oc)
    n2 = noise(nt, 2.2, 4.0, 0.6, oc)
    bev = node(nt, "ShaderNodeBevel", samples=4, inputs={"Radius": 0.03})
    geo = node(nt, "ShaderNodeNewGeometry")
    dot = node(nt, "ShaderNodeVectorMath", operation="DOT_PRODUCT")
    nt.links.new(bev.outputs[0], dot.inputs[0])
    nt.links.new(geo.outputs["Normal"], dot.inputs[1])
    edge = math_n(nt, "SUBTRACT", 1.0, dot.outputs["Value"], clamp=True)
    edge = math_n(nt, "MULTIPLY", edge, 6.0, clamp=True)
    chip_src = math_n(nt, "ADD", math_n(nt, "MULTIPLY", edge, 0.55), math_n(nt, "MULTIPLY", n1, 0.75))
    lo = 0.84 - chips * 0.32
    chip = ramp(nt, chip_src, [(lo, 0.0), (lo + 0.03, 1.0)])
    rust = ramp(nt, chip_src, [(lo + 0.05, 0.0), (lo + 0.11, 1.0)])
    z = node(nt, "ShaderNodeSeparateXYZ")
    nt.links.new(wp, z.inputs[0])
    climb = math_n(nt, "ADD", z.outputs["Z"], math_n(nt, "MULTIPLY", n2, -dirt_h * 0.9))
    grime = math_n(nt, "MULTIPLY", ramp(nt, climb, [(0.0, 1.0), (max(0.05, dirt_h * 0.6), 0.0)]), dirt)
    base = mix_col(nt, math_n(nt, "MULTIPLY", n2, 0.25), srgb(colour), tuple(c * 0.72 for c in srgb(colour)[:3]) + (1,))
    base = mix_col(nt, chip, base, srgb(P["graphite"]))
    base = mix_col(nt, rust, base, mix_col(nt, n1, srgb(P["rust"]), srgb("#5a3320")))
    base = mix_col(nt, grime, base, srgb("#3a302a"))
    if soot > 0:
        s = ramp(nt, math_n(nt, "ADD", n2, math_n(nt, "MULTIPLY", z.outputs["Z"], -0.22)), [(0.25 - soot * 0.3, 1.0), (0.62, 0.0)])
        base = mix_col(nt, math_n(nt, "MULTIPLY", s, soot), base, (0.012, 0.011, 0.010, 1))
    nt.links.new(base, b.inputs["Base Color"])
    r = mix_col(nt, rust, rough, 0.85)
    r = mix_col(nt, grime, r, 0.8)
    nt.links.new(r, b.inputs["Roughness"])
    if metal_under:
        nt.links.new(math_n(nt, "MULTIPLY", chip, math_n(nt, "SUBTRACT", 1.0, rust)), b.inputs["Metallic"])
    bump = node(nt, "ShaderNodeBump", inputs={"Strength": 0.25, "Distance": 0.004})
    nt.links.new(math_n(nt, "ADD", chip, rust), bump.inputs["Height"])
    nt.links.new(bump.outputs[0], b.inputs["Normal"])
    return m


def plain(name, colour, rough=0.5, metal=0.0, emit=None, strength=0.0, bump=0.0):
    m, nt, b = new_mat(name)
    b.inputs["Base Color"].default_value = srgb(colour) if isinstance(colour, str) else colour
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if emit:
        b.inputs["Emission Color"].default_value = srgb(emit)
        b.inputs["Emission Strength"].default_value = strength
    if bump > 0:
        bn = node(nt, "ShaderNodeBump", inputs={"Strength": bump, "Distance": 0.003})
        nt.links.new(noise(nt, 40.0, 6.0, 0.6, obj_coord(nt)), bn.inputs["Height"])
        nt.links.new(bn.outputs[0], b.inputs["Normal"])
        rr = ramp(nt, noise(nt, 6.0, 5.0, 0.6, obj_coord(nt)), [(0.3, rough * 0.8), (0.7, min(1.0, rough * 1.25))])
        nt.links.new(rr, b.inputs["Roughness"])
    return m


def tex_mat(name, tex, scale, colour, tint_amt=0.7, rough_mul=1.0, grime_h=0.0):
    """Brick, wood, soil: a Poly Haven set pulled to the palette, with staining from the ground up."""
    m, nt, b = new_mat(name)
    colr, rough, nm = ph_tex(nt, tex, scale)
    nm = bump_from(nt, colr, 0.55, 0.025)
    colr = tint(nt, colr, colour, tint_amt)
    if grime_h > 0:
        z = node(nt, "ShaderNodeSeparateXYZ")
        nt.links.new(world_pos(nt), z.inputs[0])
        n = noise(nt, 0.6, 5.0, 0.6, world_pos(nt))
        g = ramp(nt, math_n(nt, "ADD", z.outputs["Z"], math_n(nt, "MULTIPLY", n, -grime_h)), [(0.0, 0.7), (grime_h, 0.0)])
        colr = mix_col(nt, g, colr, srgb("#2c2623"))
        stm = node(nt, "ShaderNodeMapping", inputs={"Scale": (1, 1, 0.05)})
        nt.links.new(world_pos(nt), stm.inputs[0])
        streak = ramp(nt, noise(nt, 0.9, 6.0, 0.7, stm.outputs[0]), [(0.52, 0.0), (0.7, 0.35)])
        colr = mix_col(nt, streak, colr, srgb("#2c2623"))
    nt.links.new(colr, b.inputs["Base Color"])
    nt.links.new(math_n(nt, "MULTIPLY", rough, rough_mul, clamp=True), b.inputs["Roughness"])
    nt.links.new(nm.outputs[0], b.inputs["Normal"])
    return m


M = {}


def build_materials():
    # At night a damp street mirrors the whole sky at a low angle and reads as snow, so the night look keeps it drier.
    M["asphalt"] = ground_mat("asphalt", "worn_asphalt", 0.22, "#51443e", 0.625 - LK.get("wet", 0.0), 0.17, damp=1.0, tint_amt=0.95, rim=0.36, dark=1.45)
    M["slab"] = ground_mat("slab", "concrete_pavement", 0.3, "#75625d", 0.60 - LK.get("wet", 0.0), 0.27, damp=1.0, tint_amt=0.85, rim=0.32,
                           dry=(0.62, 0.9), stains=0.7)
    M["kerb"] = tex_mat("kerb", "dirty_concrete", 0.45, "#7c6a64", 0.6, 0.85, 0.0)
    M["brick_a"] = tex_mat("brick_a", "red_brick", 0.42, P["brick"], 0.72, 1.0, 2.2)
    M["brick_b"] = tex_mat("brick_b", "brick_wall_02", 0.42, "#5b4640", 0.72, 1.0, 2.2)
    M["brick_c"] = tex_mat("brick_c", "red_brick", 0.36, "#59423b", 0.8, 1.0, 2.6)
    M["stone"] = tex_mat("stone", "concrete_wall_008", 0.3, "#6a5d57", 0.7, 1.0, 1.6)
    M["roof"] = plain("roof", "#2e2a29", 0.9)
    M["soil"] = tex_mat("soil", "brown_mud_dry", 0.5, "#4a3a2e", 0.55, 1.0)
    M["wood"] = tex_mat("wood", "rusty_metal_03", 1.3, P["wet_wood"], 0.85, 1.0)
    M["teal"] = enamel("teal_enamel", P["teal"], 0.5, 0.62, 0.7, 0.5)
    M["teal_fixed"] = enamel("teal_enamel_fixed", P["teal"], 0.5, 0.45, 0.35, 0.3)
    M["shell"] = enamel("shell_white", P["shell"], 0.5, 0.3, 0.55, 0.4)
    M["shell_soot"] = enamel("shell_soot", P["shell"], 0.55, 0.42, 0.7, 0.6, soot=0.5)
    M["orange"] = enamel("service_orange", P["orange"], 0.5, 0.4, 0.6, 0.5)
    M["orange_soot"] = enamel("service_orange_soot", P["orange"], 0.55, 0.45, 0.6, 0.5, soot=0.4)
    M["graphite"] = plain("graphite", P["graphite"], 0.45, 0.0, bump=0.15)
    M["heat"] = plain("heat_shield", "#1d1a19", 0.8, 0.0, bump=0.5)
    M["steel"] = plain("steel", "#8d8a86", 0.38, 1.0, bump=0.2)
    M["steel_dark"] = plain("steel_dark", "#4a4744", 0.45, 1.0, bump=0.25)
    M["rubber"] = plain("rubber", "#1c1b1b", 0.9)
    M["glass"] = plain("glass_dark", "#06080a", 0.06)
    M["glass"].node_tree.nodes["Principled BSDF"].inputs["Coat Weight"].default_value = 0.4
    M["window"] = plain("window", "#0b0e12", 0.12)
    M["win_lit_a"] = plain("win_lit_a", "#3a2a18", 0.6, emit=P["lamp"], strength=LK.get("win_w", 0.0))
    M["win_lit_b"] = plain("win_lit_b", "#3a2a18", 0.6, emit="#ffb070", strength=LK.get("win_w", 0.0) * 0.55)
    M["board"] = plain("sign_board", "#b8a98c", 0.7, bump=0.3)
    M["cloth"] = plain("cloth", "#8f7a66", 0.95, bump=0.6)
    M["cable"] = plain("cable", "#151516", 0.6)
    M["lamp_off"] = plain("lamp_off", "#3a3835", 0.25)
    M["lamp_on"] = plain("lamp_on", "#fff2dc", 0.3, emit=P["lamp"], strength=28.0 if not NIGHT else 1.2)
    M["hazard"] = hazard_mat()


def hazard_mat():
    """Hazard stripes are paint (dull yellow and black), worn, not an accent."""
    m, nt, b = new_mat("hazard_paint")
    wp = world_pos(nt)
    s = node(nt, "ShaderNodeSeparateXYZ")
    nt.links.new(wp, s.inputs[0])
    d = math_n(nt, "MULTIPLY", math_n(nt, "ADD", s.outputs[0], s.outputs[1]), 2.2)
    stripe = math_n(nt, "GREATER_THAN", math_n(nt, "FRACT", d), 0.5)
    wear = ramp(nt, noise(nt, 7.0, 7.0, 0.7, wp), [(0.42, 0.0), (0.62, 1.0)])
    colr = mix_col(nt, stripe, srgb("#252322"), srgb(P["hazard"]))
    conc, rough, nm = ph_tex(nt, "dirty_concrete", 0.45)
    nm = bump_from(nt, conc, 0.5, 0.02)
    colr = mix_col(nt, wear, colr, tint(nt, conc, "#7c6a64", 0.6))
    nt.links.new(colr, b.inputs["Base Color"])
    nt.links.new(rough, b.inputs["Roughness"])
    nt.links.new(nm.outputs[0], b.inputs["Normal"])
    return m


# ----------------------------------------------------------------------------------------------
# Ground, the pad
# ----------------------------------------------------------------------------------------------
PAD = (-7.5, -9.0, 7.5, 9.0)  # x0, y0, x1, y1
PAD_Z = 0.12


def build_ground():
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=420)
    me = bpy.data.meshes.new("ground")
    bm.to_mesh(me)
    bm.free()
    g = bpy.data.objects.new("ground", me)
    COL.objects.link(g)
    me.materials.append(M["asphalt"])
    # The pad: 3 m slabs with a real joint, each a hair off level so the puddles and joints catch light.
    x0, y0, x1, y1 = PAD
    nx, ny = int((x1 - x0) / 3), int((y1 - y0) / 3)
    for i in range(nx):
        for j in range(ny):
            cx, cy = x0 + 1.5 + i * 3, y0 + 1.5 + j * 3
            o = box("slab", (2.975, 2.975, 0.3), (cx, cy, PAD_Z - 0.15 + R.uniform(-0.004, 0.004)), 0.012, M["slab"], segs=1)
            o.rotation_euler = (R.uniform(-0.002, 0.002), R.uniform(-0.002, 0.002), 0)
    # Kerb stones round it, the camera side painted with worn hazard stripes.
    for (ax, ay, bx, by) in ((x0, y0, x1, y0), (x1, y0, x1, y1), (x1, y1, x0, y1), (x0, y1, x0, y0)):
        n = int(math.hypot(bx - ax, by - ay) / 1.5)
        for k in range(n):
            t = (k + 0.5) / n
            cx, cy = ax + (bx - ax) * t, ay + (by - ay) * t
            horiz = abs(by - ay) < 0.01
            off = 0.14
            ox = 0 if horiz else (off if ax > 0 else -off)
            oy = (off if ay > 0 else -off) if horiz else 0
            size = (1.48, 0.26, 0.3) if horiz else (0.26, 1.48, 0.3)
            box("kerb", size, (cx + ox, cy + oy, PAD_Z - 0.15 + R.uniform(-0.006, 0.003)), 0.02,
                M["hazard"] if (not horiz and ax > 0) or (horiz and ay > 0 and 0 < cx < 6) else M["kerb"], segs=1)
    # A drain grate and a manhole: things a yard has.
    prop("water_manhole_cover", (4.4, -1.6, PAD_Z + 0.003), 0.3)
    prop("water_manhole_cover", (-11.5, -3.0, 0.004), 1.3)


# ----------------------------------------------------------------------------------------------
# The Settlers' workbench
# ----------------------------------------------------------------------------------------------
BENCH_AT = (1.7, 3.3)
BENCH_YAW = math.radians(-9)


def build_bench():
    root = empty("bench", (BENCH_AT[0], BENCH_AT[1], PAD_Z), (0, 0, BENCH_YAW))
    teal = M["teal_fixed"] if FIXED else M["teal"]
    k = dict(parent=root)
    # Two drawer pedestals on steel feet, a kick space between: you can see how it stands.
    for sx in (-0.72, 0.72):
        box("ped", (0.62, 0.74, 0.7), (sx, 0, 0.47), 0.03, teal, **k)
        for j, dz in enumerate((0.2, 0.44, 0.67)):
            box("drawer", (0.54, 0.03, 0.2), (sx, -0.375, dz + 0.02), 0.012, teal, **k)
            box("pull", (0.2, 0.025, 0.03), (sx, -0.4, dz + 0.07), 0.008, M["steel_dark"], **k)
        for fx in (-0.24, 0.24):
            for fy in (-0.3, 0.3):
                cyl("foot", 0.035, 0.12, (sx + fx, fy, 0.0), M["steel_dark"], segs=12, **k)
                cyl("pad", 0.06, 0.02, (sx + fx, fy, 0.0), M["rubber"], segs=12, **k)
    # One drawer left hanging open, as someone left it.
    box("drawer_open", (0.54, 0.34, 0.2), (0.72, -0.5, 0.46), 0.012, teal, **k)
    box("drawer_dark", (0.5, 0.3, 0.02), (0.72, -0.5, 0.555), 0, M["graphite"], **k)
    box("rail", (1.0, 0.05, 0.05), (0, -0.2, 0.2), 0.01, M["steel_dark"], **k)
    box("shelf", (0.86, 0.66, 0.03), (0, 0, 0.3), 0.008, M["steel_dark"], **k)
    # Worktop: thick scarred wood on a steel apron with one service-orange edge band.
    box("apron", (2.12, 0.8, 0.06), (0, 0, 0.85), 0.012, M["steel_dark"], **k)
    box("top", (2.16, 0.84, 0.07), (0, 0, 0.915), 0.014, M["wood"], **k)
    box("band", (2.165, 0.02, 0.05), (0, -0.415, 0.85), 0.006, M["orange"], **k)
    # Back panel with a dead screen, a tool rail and the arm lamp.
    box("back", (2.12, 0.05, 0.62), (0, 0.39, 1.26), 0.012, teal, **k)
    for px in (-1.03, 1.03):
        box("post", (0.06, 0.07, 0.72), (px, 0.39, 1.25), 0.012, M["steel_dark"], **k)
    box("screen_case", (0.56, 0.07, 0.4), (-0.6, 0.345, 1.3), 0.02, M["graphite"], **k)
    box("screen", (0.48, 0.01, 0.32), (-0.6, 0.306, 1.3), 0.004,
        plain("screen_on", "#0a0c0d", 0.1, emit=P["amber"], strength=1.6) if FIXED else M["glass"], **k)
    box("tool_rail", (0.9, 0.02, 0.04), (0.45, 0.355, 1.42), 0.006, M["steel"], **k)
    for i, (tx, th) in enumerate(((0.12, 0.26), (0.26, 0.2), (0.4, 0.3), (0.58, 0.22), (0.76, 0.18))):
        box("tool", (0.035, 0.018, th), (tx, 0.34, 1.42 - th / 2), 0.006, M["steel"] if i % 2 else M["steel_dark"], **k)
        box("grip", (0.045, 0.026, 0.1), (tx, 0.34, 1.42 - th + 0.02), 0.01, M["rubber"] if i % 2 else M["orange"], **k)
    # Vise.
    box("vise_base", (0.2, 0.22, 0.06), (-0.8, -0.2, 0.98), 0.012, M["steel_dark"], **k)
    box("vise_jaw_a", (0.18, 0.05, 0.14), (-0.8, -0.14, 1.07), 0.012, M["steel_dark"], **k)
    box("vise_jaw_b", (0.18, 0.05, 0.14), (-0.8, -0.27, 1.07), 0.012, M["steel_dark"], **k)
    cyl("vise_screw", 0.014, 0.3, (-0.8, -0.5, 1.04), M["steel"], rot=(math.radians(-90), 0, 0), segs=10, **k)
    cyl("vise_bar", 0.008, 0.2, (-0.9, -0.5, 1.04), M["steel"], rot=(0, math.radians(90), 0), segs=8, **k)
    # Arm lamp: base, two arms, a shade you can see the bulb in. Off until the bench is fixed.
    lamp = empty("lamp", (0.95, 0.3, 0.95), parent=root)
    cyl("lamp_base", 0.07, 0.03, (0, 0, 0), M["steel_dark"], parent=lamp)
    a1 = math.radians(18 if not (FIXED or NIGHT) else 12)
    cyl("lamp_arm1", 0.012, 0.55, (0, 0, 0.03), M["steel"], rot=(a1, 0, 0), segs=10, parent=lamp)
    j = Vector((0, -math.sin(a1) * 0.55, 0.03 + math.cos(a1) * 0.55))
    a2 = math.radians(105 if not (FIXED or NIGHT) else 78)
    cyl("lamp_arm2", 0.012, 0.5, j, M["steel"], rot=(a2, 0, 0), segs=10, parent=lamp)
    cyl("lamp_knuckle", 0.022, 0.05, j + Vector((-0.025, 0, 0)), M["steel_dark"], rot=(0, math.radians(90), 0), segs=10, parent=lamp)
    h = j + Vector((0, -math.sin(a2) * 0.5, math.cos(a2) * 0.5))
    droop = math.radians(200 if not (FIXED or NIGHT) else 168)
    shade = cyl("lamp_shade", 0.05, 0.14, h + Vector((0, 0, 0.02)), teal, rot=(droop, 0, 0), segs=20, r2=0.11, parent=lamp)
    bulb = cyl("lamp_bulb", 0.04, 0.03, (0, 0, 0.1), M["lamp_on"] if (FIXED or NIGHT) else M["lamp_off"], segs=14, parent=shade)
    if FIXED or NIGHT:
        l = bpy.data.lights.new("bench_lamp", "SPOT")
        l.energy = 420 if FIXED else 18.0
        l.color = srgb(P["lamp"])[:3]
        l.spot_size = math.radians(115)
        l.spot_blend = 0.6
        l.shadow_soft_size = 0.05
        lo = bpy.data.objects.new("bench_lamp", l)
        COL.objects.link(lo)
        lo.parent = shade
        lo.location = (0, 0, 0.17)
        lo.rotation_euler = (math.radians(180), 0, 0)
    # What is left on it: named things, few.
    prop("metal_toolbox", (0.25, 0.05, 0.95), 0.5, parent=root)
    prop("oil_tin", (-0.25, 0.15, 0.95), 1.9, parent=root)
    prop("garden_gloves_01", (0.7, -0.18, 0.955), 2.2, parent=root)
    prop("tire_pump", (-1.35, 0.25, 0.0), 0.7, parent=root)
    prop("metal_jerrycan", (1.4, 0.2, 0.0), -0.5, parent=root)
    prop("small_lpg_tank", (0.05, 0.05, 0.32), 0.3, 0.9, parent=root)
    # A rag over the edge.
    rag = box("rag", (0.2, 0.012, 0.22), (-0.25, -0.428, 0.82), 0.005, plain("rag", "#5e5248", 0.95, bump=0.6), parent=root)
    rag.rotation_euler = (0.03, 0, 0.06)
    # Power cable from the bench to a utility box on a post behind: dead, and visibly so.
    cable([(1.06, 0.3, 0.5), (1.35, 0.55, 0.03), (2.2, 1.3, 0.02), (2.6, 2.6, 0.03), (2.9, 4.6, 0.02), (3.0, 5.2, 0.6)], root)
    cyl("util_post", 0.05, 1.5, (3.0, 5.3, 0), M["steel_dark"], segs=12, parent=root)
    prop("utility_box_01", (3.0, 5.25, 0.75), math.pi, 0.8, parent=root)
    return root


def cable(pts, parent=None, r=0.014):
    cu = bpy.data.curves.new("cable", "CURVE")
    cu.dimensions = "3D"
    cu.bevel_depth = r
    cu.bevel_resolution = 3
    sp = cu.splines.new("NURBS")
    sp.points.add(len(pts) - 1)
    for p, c in zip(sp.points, pts):
        p.co = (c[0], c[1], c[2], 1)
    sp.use_endpoint_u = True
    sp.order_u = 3
    o = bpy.data.objects.new("cable", cu)
    COL.objects.link(o)
    cu.materials.append(M["cable"])
    if parent:
        o.parent = parent
    return o


# ----------------------------------------------------------------------------------------------
# Lumi (art/models/aurora/aurora.glb, the game's own mesh) with look-dev materials
# ----------------------------------------------------------------------------------------------
def lumi_face_mat(root, glow, lids):
    """Black visor with the two cyan C-ring eyes drawn in Lumi's own space. glow: Bloom Core level
    (0.04 at the wake); lids: 0 open, 1 half shut."""
    m, nt, b = new_mat("lumi_face")
    b.inputs["Base Color"].default_value = (0.004, 0.005, 0.006, 1)
    b.inputs["Roughness"].default_value = 0.07
    b.inputs["Coat Weight"].default_value = 0.5
    oc = obj_coord(nt, root)  # root here is the head pivot, so the eyes ride with the head
    s = node(nt, "ShaderNodeSeparateXYZ")
    nt.links.new(oc, s.inputs[0])
    ex, ez, rad, th = 0.142, 0.905 - 0.64, 0.098, 0.021
    dx = math_n(nt, "SUBTRACT", math_n(nt, "ABSOLUTE", s.outputs[0]), ex)
    dz = math_n(nt, "SUBTRACT", s.outputs[2], ez)
    d = math_n(nt, "SQRT", math_n(nt, "ADD", math_n(nt, "MULTIPLY", dx, dx), math_n(nt, "MULTIPLY", dz, dz)))
    ring = math_n(nt, "SUBTRACT", 1.0, math_n(nt, "SMOOTHSTEP", math_n(nt, "ABSOLUTE", math_n(nt, "SUBTRACT", d, rad)), th * 0.75, th), clamp=True)
    # the gap of the C: low and toward the nose
    gx, gz = -0.55, -0.83
    along = math_n(nt, "DIVIDE", math_n(nt, "ADD", math_n(nt, "MULTIPLY", dx, gx), math_n(nt, "MULTIPLY", dz, gz)), math_n(nt, "MAXIMUM", d, 0.001))
    ring = math_n(nt, "MULTIPLY", ring, math_n(nt, "SUBTRACT", 1.0, math_n(nt, "SMOOTHSTEP", along, 0.86, 0.91)))
    if lids > 0:
        ring = math_n(nt, "MULTIPLY", ring, math_n(nt, "SUBTRACT", 1.0, math_n(nt, "SMOOTHSTEP", dz, rad * (1.0 - 1.6 * lids), rad * (1.0 - 1.6 * lids) + 0.012)))
    front = math_n(nt, "GREATER_THAN", s.outputs[1], 0.0)
    ring = math_n(nt, "MULTIPLY", ring, front)
    b.inputs["Emission Color"].default_value = srgb(P["cyan"])
    nt.links.new(math_n(nt, "MULTIPLY", ring, glow), b.inputs["Emission Strength"])
    return m


LUMI_HOVER = 0.16   # the film model's own hover height (build_lumi.stage)
LUMI = {}


def build_lumi(at, yaw, pose):
    """The film Lumi (LUMI_RIG, assembled at the top of the file) set down in the yard. yaw 0 faces +Y."""
    root = empty("lumi_at", (at[0], at[1], PAD_Z + LUMI_HOVER), (0, 0, yaw + LUMI_FRONT))
    r = LUMI_RIG["root"]
    r.parent = root
    r.matrix_parent_inverse = Matrix.Identity(4)
    r.location = (0, 0, 0)
    # The hover ring's light on the ground: small, cyan, hers alone.
    l = bpy.data.lights.new("hover", "POINT")
    l.energy = LK.get("hover_w", 2.2 * LK["lumi_glow"])
    l.color = srgb(P["cyan"])[:3]
    l.shadow_soft_size = 0.14
    lo = bpy.data.objects.new("hover", l)
    COL.objects.link(lo)
    lo.parent = root
    lo.location = (0, 0, -0.05)
    lo.visible_glossy = False   # the light is felt, not seen: no glowing ball in the puddles
    LUMI.update(root=root, rig=LUMI_RIG, light=lo)
    return root


LUMI_FRONT = 0.0  # the glb's front after import, against this file's +Y


# ----------------------------------------------------------------------------------------------
# The pod, down hard at the edge of the yard
# ----------------------------------------------------------------------------------------------
POD_AT = (-6.6, 14.2)


def build_pod():
    """Round 2: THE pod (art/ext/opening/source/shared/pod.py, after story/escape_pod.gd), hatch down, standing
    a little off level in broken asphalt. Its door (-Y) is turned toward the yard."""
    sys.path.insert(0, os.path.join(REPO, "art", "ext", "opening", "source", "shared"))
    import pod as POD
    root = POD.build_pod(COL, hatch_open=1.0)
    root.location = (POD_AT[0], POD_AT[1], -0.03)
    root.rotation_euler = (0.045, 0.03, math.radians(24))
    light = bpy.data.objects.get(root.get("cabin_light", ""))
    if light is not None:
        light.data.energy *= LK.get("cabin_k", 1.0)
    # The furrow: a berm of thrown-up dirt and broken asphalt behind and beside it.
    px, py = POD_AT
    back = Vector((-0.83, 0.55, 0))
    side = Vector((-back.y, back.x, 0))
    for i in range(36):
        t = R.random()
        along = -1.0 + t * 15.0
        off = (1.4 + R.uniform(-0.3, 0.5) + along * 0.03) * R.choice((-1, 1)) if along > 0.5 else R.uniform(-1.8, 1.8)
        if along < 0.5:
            along = R.uniform(-2.2, 0.2)
        p = Vector((px, py, 0)) + back * along + side * off
        if PAD[0] - 0.5 < p.x < PAD[2] + 0.5 and PAD[1] - 0.5 < p.y < PAD[3] + 0.5:
            continue
        s = R.uniform(0.25, 0.7) * (1.0 - t * 0.5)
        clod(p, s)
    # scorched ground under and in front
    for i in range(7):
        p = Vector((px, py, 0)) + back * R.uniform(0.5, 12) + side * R.uniform(-0.7, 0.7)
        if not (PAD[0] - 0.5 < p.x < PAD[2] + 0.5 and PAD[1] - 0.5 < p.y < PAD[3] + 0.5):
            prop("namaqualand_rocks_01", (p.x, p.y, -0.05), R.uniform(0, 6), R.uniform(0.25, 0.5))
    # A thin smoke column.
    if not FIXED:
        smoke(Vector((px - 0.2, py + 0.2, 2.0)))
    return root


def clod(p, s):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.0)
    for v in bm.verts:
        v.co *= 1.0 + R.uniform(-0.28, 0.28)
        v.co.z *= 0.32
    me = bpy.data.meshes.new("clod")
    bm.to_mesh(me)
    bm.free()
    for f in me.polygons:
        f.use_smooth = R.random() < 0.6
    o = bpy.data.objects.new("clod", me)
    o.location = (p.x, p.y, -0.06 * s)
    o.scale = (s * R.uniform(0.8, 1.5), s * R.uniform(0.8, 1.5), s * R.uniform(0.7, 1.1))
    o.rotation_euler = (R.uniform(-0.15, 0.15), R.uniform(-0.15, 0.15), R.uniform(0, 6))
    me.materials.append(M["soil"] if R.random() < 0.75 else M["asphalt"])
    COL.objects.link(o)


def smoke(base):
    m = bpy.data.materials.new("smoke")
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.remove(nt.nodes["Principled BSDF"])
    vol = node(nt, "ShaderNodeVolumePrincipled", inputs={"Color": (0.10, 0.095, 0.09, 1), "Anisotropy": 0.2})
    oc = obj_coord(nt)
    s = node(nt, "ShaderNodeSeparateXYZ")
    nt.links.new(oc, s.inputs[0])
    # drifts downwind as it rises, thins with height
    sh = node(nt, "ShaderNodeCombineXYZ")
    zz = s.outputs[2]
    nt.links.new(math_n(nt, "SUBTRACT", s.outputs[0], math_n(nt, "MULTIPLY", math_n(nt, "POWER", math_n(nt, "MAXIMUM", zz, 0.0), 1.6), 0.035)), sh.inputs[0])
    nt.links.new(s.outputs[1], sh.inputs[1])
    nt.links.new(zz, sh.inputs[2])
    s2 = node(nt, "ShaderNodeSeparateXYZ")
    nt.links.new(sh.outputs[0], s2.inputs[0])
    rr = math_n(nt, "SQRT", math_n(nt, "ADD", math_n(nt, "MULTIPLY", s2.outputs[0], s2.outputs[0]), math_n(nt, "MULTIPLY", s2.outputs[1], s2.outputs[1])))
    width = math_n(nt, "ADD", 0.3, math_n(nt, "MULTIPLY", math_n(nt, "MAXIMUM", zz, 0.0), 0.085))
    core = math_n(nt, "SUBTRACT", 1.0, math_n(nt, "DIVIDE", rr, width), clamp=True)
    smp = node(nt, "ShaderNodeMapping", inputs={"Scale": (1, 1, 0.35)})
    nt.links.new(sh.outputs[0], smp.inputs[0])
    n = noise(nt, 1.6, 5.0, 0.6, smp.outputs[0])
    dens = math_n(nt, "MULTIPLY", math_n(nt, "MULTIPLY", core, ramp(nt, n, [(0.35, 0.0), (0.7, 1.0)])),
                  ramp(nt, math_n(nt, "DIVIDE", zz, 15.0), [(0.0, 1.0), (1.0, 0.0)]))
    nt.links.new(math_n(nt, "MULTIPLY", dens, 3.2), vol.inputs["Density"])
    out = nt.nodes["Material Output"]
    nt.links.new(vol.outputs[0], out.inputs["Volume"])
    o = box("smoke", (9, 5, 16), (base.x + 3.2, base.y, base.z + 8), 0, m)
    # the shader works in the box's own space: put its origin at the plume's foot
    o.data.transform(Matrix.Translation((0, 0, 0)))
    for v in o.data.vertices:
        v.co.x += 3.2 - 3.2
    o.location = (base.x, base.y, base.z)
    for v in o.data.vertices:
        v.co += Vector((3.2, 0, 8))
    o.visible_shadow = False


# ----------------------------------------------------------------------------------------------
# The town: low brick and stone, windows set in, nothing lit
# ----------------------------------------------------------------------------------------------
RW = random.Random(A.seed * 31 + 5)   # windows and ivy draw from their own stream, so the layout stays put
_IVY = {}


def ivy_mat(seed):
    """Ivy on a wall, seen from the yard: a ragged olive mass that climbs from the ground, thick low and
    thinning upward, with leaf-sized light and dark. One quad per patch; the shape is in the shader."""
    if seed in _IVY:
        return _IVY[seed]
    m, nt, b = new_mat("ivy%d" % seed)
    oc = obj_coord(nt)
    wp = world_pos(nt)
    s = node(nt, "ShaderNodeSeparateXYZ")
    nt.links.new(oc, s.inputs[0])
    u = math_n(nt, "MULTIPLY", math_n(nt, "ABSOLUTE", s.outputs[0]), 2.0)   # 0 centre .. 1 edge
    v = s.outputs[2]                                                       # 0 ground .. 1 top
    off = node(nt, "ShaderNodeVectorMath", operation="ADD", inputs={1: (seed * 13.7, seed * 5.1, 0)})
    nt.links.new(wp, off.inputs[0])
    big = noise(nt, 0.35, 4.0, 0.6, off.outputs[0])
    leaf = noise(nt, 7.0, 3.0, 0.6, off.outputs[0])
    shape = math_n(nt, "MULTIPLY", math_n(nt, "SUBTRACT", 1.0, math_n(nt, "POWER", v, 1.6)), math_n(nt, "SUBTRACT", 1.0, math_n(nt, "POWER", u, 2.5)))
    field = math_n(nt, "ADD", math_n(nt, "ADD", shape, math_n(nt, "MULTIPLY", math_n(nt, "SUBTRACT", big, 0.5), 1.5)),
                   math_n(nt, "MULTIPLY", math_n(nt, "SUBTRACT", leaf, 0.5), 0.5))
    alpha = math_n(nt, "GREATER_THAN", field, 0.42)
    colr = ramp(nt, leaf, [(0.3, srgb("#26381c")), (0.55, srgb(P["leaf_shade"])), (0.8, srgb(P["leaf_mid"]))])
    colr = mix_col(nt, ramp(nt, big, [(0.4, 0.0), (0.7, 0.35)]), colr, srgb("#6a5a2c"))   # some of it dead and brown
    nt.links.new(colr, b.inputs["Base Color"])
    nt.links.new(alpha, b.inputs["Alpha"])
    b.inputs["Roughness"].default_value = 0.55
    bn = node(nt, "ShaderNodeBump", inputs={"Strength": 1.0, "Distance": 0.12})
    nt.links.new(leaf, bn.inputs["Height"])
    nt.links.new(bn.outputs[0], b.inputs["Normal"])
    _IVY[seed] = m
    return m


def ivy(base, ux, n_out, width, height, parent):
    """base: on the wall at the ground, the patch's middle. Object space: X along the wall (-0.5..0.5), Z up (0..1)."""
    bm = bmesh.new()
    vs = [bm.verts.new(c) for c in ((-0.5, 0, 0), (0.5, 0, 0), (0.5, 0, 1), (-0.5, 0, 1))]
    bm.faces.new(vs)
    me = bpy.data.meshes.new("ivy")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(ivy_mat(RW.randint(0, 3)))
    o = bpy.data.objects.new("ivy", me)
    COL.objects.link(o)
    o.parent = parent
    o.location = base
    o.rotation_euler = (0, 0, math.atan2(ux.y, ux.x))
    o.scale = (width, 1, height)
    o.visible_shadow = False
    return o


def building(name, x, y, w, d, floors, mat, yaw=0.0, shop=True, floor_h=3.2, cornice=True, ivy_ok=None):
    """A block with real window reveals. x, y: centre of the footprint."""
    root = empty(name, (x, y, 0), (0, 0, yaw))
    h = floors * floor_h + 0.9
    bm = bmesh.new()
    glass, frames = [], []
    wall_i, glass_i, stone_i = 0, 1, 2

    def facade(origin, ux, length, n_out):
        """Wall along ux from origin, facing n_out, as a grid with windows pushed in 0.2 m."""
        bay = 2.6 if length > 9 else length / max(1, int(length / 2.4))
        nb = max(1, int(length / bay))
        bay = length / nb
        xs = [0.0]
        for b in range(nb):
            ww = 1.15 if (b + int(origin.x)) % 5 else 1.45
            xs += [b * bay + (bay - ww) / 2, b * bay + (bay + ww) / 2]
        xs.append(length)
        zs = [0.0]
        for f in range(floors):
            z0 = f * floor_h
            if f == 0 and shop:
                zs += [z0 + 0.45, z0 + 2.75]
            else:
                zs += [z0 + 1.0, z0 + 2.5]
        zs.append(h)
        for i in range(len(xs) - 1):
            for j in range(len(zs) - 1):
                p = [origin + ux * xs[i] + Vector((0, 0, zs[j])), origin + ux * xs[i + 1] + Vector((0, 0, zs[j])),
                     origin + ux * xs[i + 1] + Vector((0, 0, zs[j + 1])), origin + ux * xs[i] + Vector((0, 0, zs[j + 1]))]
                is_win = i % 2 == 1 and j % 2 == 1
                if is_win and j == 1 and shop and (i // 2) % 3 == 1:
                    is_win = True
                if not is_win:
                    f = bm.faces.new([bm.verts.new(q) for q in p])
                    f.material_index = stone_i if (j == 0 and shop) or j == len(zs) - 2 and False else wall_i
                    continue
                q = [v - n_out * 0.2 for v in p]
                f = bm.faces.new([bm.verts.new(v) for v in q])
                f.material_index = glass_i
                if lit_ok and j > 1 and RW.random() < LK.get("win_lit", 0.0):
                    f.material_index = 4 + RW.randint(0, 1)   # someone's lamp, or a fire: very few
                for a in range(4):
                    b2 = (a + 1) % 4
                    f = bm.faces.new([bm.verts.new(v) for v in (p[a], p[b2], q[b2], q[a])])
                    f.material_index = stone_i
                # sill, lintel and the frame's cross bars
                cx = origin + ux * (xs[i] + xs[i + 1]) / 2
                ww = xs[i + 1] - xs[i]
                frames.append((cx + Vector((0, 0, zs[j] - 0.04)) + n_out * 0.02, (ww + 0.16, 0.14, 0.08), ux, "stone"))
                frames.append((cx + Vector((0, 0, zs[j + 1] + 0.09)) - n_out * 0.02, (ww + 0.2, 0.1, 0.18), ux, "stone"))
                frames.append((cx + Vector((0, 0, (zs[j] + zs[j + 1]) / 2)) - n_out * 0.17, (0.05, 0.05, zs[j + 1] - zs[j]), ux, "graphite"))
                frames.append((cx + Vector((0, 0, zs[j] + (zs[j + 1] - zs[j]) * 0.62)) - n_out * 0.17, (ww, 0.05, 0.05), ux, "graphite"))
    hw, hd = w / 2, d / 2
    lit_ok = name.startswith(("back", "side", "mid"))
    if ivy_ok is None:
        ivy_ok = name.startswith(("back", "side"))
    if ivy_ok:
        sides = [(Vector((-hw, -hd, 0)), Vector((1, 0, 0)), w, Vector((0, -1, 0))), (Vector((hw, -hd, 0)), Vector((0, 1, 0)), d, Vector((1, 0, 0))),
                 (Vector((hw, hd, 0)), Vector((-1, 0, 0)), w, Vector((0, 1, 0))), (Vector((-hw, hd, 0)), Vector((0, -1, 0)), d, Vector((-1, 0, 0)))]
        for (og, ux, ln, no) in sides:
            if RW.random() < 0.62:
                iw = RW.uniform(3.0, min(8.0, ln * 0.7))
                ih = RW.uniform(0.45, 0.95) * h
                at = RW.choice((iw / 2 - 0.4, ln - iw / 2 + 0.4, RW.uniform(iw / 2, ln - iw / 2)))
                ivy(og + ux * at + no * 0.07, ux, no, iw, ih, root)
            if RW.random() < 0.7:   # a downpipe near a corner
                px = RW.choice((0.35, ln - 0.35))
                c = og + ux * px + no * 0.09
                cyl("downpipe", 0.055, h - 0.5, (c.x, c.y, 0.0), M["steel_dark"], segs=8, parent=root)
    facade(Vector((-hw, -hd, 0)), Vector((1, 0, 0)), w, Vector((0, -1, 0)))
    facade(Vector((hw, -hd, 0)), Vector((0, 1, 0)), d, Vector((1, 0, 0)))
    facade(Vector((hw, hd, 0)), Vector((-1, 0, 0)), w, Vector((0, 1, 0)))
    facade(Vector((-hw, hd, 0)), Vector((0, -1, 0)), d, Vector((-1, 0, 0)))
    f = bm.faces.new([bm.verts.new(v) for v in ((-hw, -hd, h - 0.5), (hw, -hd, h - 0.5), (hw, hd, h - 0.5), (-hw, hd, h - 0.5))])
    f.material_index = 3
    bmesh.ops.recalc_face_normals(bm, faces=[f for f in bm.faces if f.material_index != 3])
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for mm in (mat, M["window"], M["stone"], M["roof"], M["win_lit_a"], M["win_lit_b"]):
        me.materials.append(mm)
    o = bpy.data.objects.new(name, me)
    COL.objects.link(o)
    o.parent = root
    # frames, sills and lintels joined in one mesh per building
    fb = bmesh.new()
    for (c, size, ux, mname) in frames:
        geo = bmesh.ops.create_cube(fb, size=1.0)["verts"]
        bmesh.ops.scale(fb, vec=size, verts=geo)
        bmesh.ops.rotate(fb, cent=(0, 0, 0), matrix=Matrix.Rotation(math.atan2(ux.y, ux.x), 3, "Z"), verts=geo)
        bmesh.ops.translate(fb, vec=c, verts=geo)
        for v in geo:
            for f in v.link_faces:
                f.material_index = 0 if mname == "stone" else 1
    fme = bpy.data.meshes.new(name + "_frames")
    fb.to_mesh(fme)
    fb.free()
    fme.materials.append(M["stone"])
    fme.materials.append(M["graphite"])
    fo = bpy.data.objects.new(name + "_frames", fme)
    COL.objects.link(fo)
    fo.parent = root
    if cornice:
        box("cornice", (w + 0.3, d + 0.3, 0.28), (0, 0, h - 0.14), 0.03, M["stone"], parent=root)
        box("band", (w + 0.12, d + 0.12, 0.16), (0, 0, floor_h + 0.02), 0.02, M["stone"], parent=root)
    # roof clutter that says people lived here: a tank or a stack, never a spike
    if floors >= 3 and R.random() < 0.7:
        cyl("tank", 1.1, 1.8, (R.uniform(-hw * 0.5, hw * 0.5), R.uniform(-hd * 0.4, hd * 0.4), h - 0.5 + 1.2), M["wood"], segs=14, parent=root)
    if R.random() < 0.6:
        box("stack", (0.9, 0.9, 2.2), (R.uniform(-hw * 0.7, hw * 0.7), R.uniform(-hd * 0.5, hd * 0.5), h + 0.5), 0.03, mat, parent=root)
    return root


def road_paint():
    """Old road paint: off-white, mostly worn through."""
    m, nt, b = new_mat("road_paint")
    wp = world_pos(nt)
    wear = ramp(nt, noise(nt, 5.0, 8.0, 0.75, wp), [(0.38, 0.0), (0.6, 1.0)])
    b.inputs["Base Color"].default_value = srgb("#a39c8e")
    b.inputs["Roughness"].default_value = 0.8
    nt.links.new(math_n(nt, "SUBTRACT", 1.0, wear), b.inputs["Alpha"])
    return m


def awning(x, y, w, yaw, colour):
    m = plain("awning_" + colour, colour, 0.95, bump=0.5)
    o = box("awning", (w, 1.3, 0.04), (x, y, 2.75), 0.01, m, rot=(math.radians(-22), 0, yaw))
    return o


def build_town():
    mats = [M["brick_a"], M["brick_b"], M["brick_c"], M["stone"]]
    # Back row beyond the yard, with one street running away toward the low sun.
    back = [(-34, 50, 16, 12, 3, 0), (-17.5, 50, 13, 12, 3, 1), (4.5, 50, 15, 11, 2, 2), (22, 52, 15, 13, 4, 0), (42, 50, 16, 12, 3, 1)]
    for i, (x, y, w, d, fl, mi) in enumerate(back):
        building("back%d" % i, x, y, w, d, fl, mats[mi], yaw=R.uniform(-0.03, 0.03))
    awning(4.5, 43.9, 9.0, 0, "#5f6f6a")
    awning(-17.5, 43.4, 6.0, 0, "#7a5a48")
    # The street behind: two more rows, further and hazier.
    for i, (x, y, w, d, fl, mi) in enumerate([(-26, 78, 18, 14, 4, 2), (6, 80, 12, 14, 4, 1), (26, 82, 18, 14, 4, 0), (-50, 80, 20, 14, 3, 3),
                                              (-32, 114, 16, 16, 5, 0), (8, 116, 14, 16, 4, 2), (34, 114, 18, 16, 6, 1), (60, 86, 18, 16, 4, 2)]):
        building("mid%d" % i, x, y, w, d, fl, mats[mi], cornice=False)
    # Sides: the yard is a square in the town, open and low.
    for i, (x, y, w, d, fl, mi) in enumerate([(-33, 8, 12, 18, 3, 1), (-35, -14, 12, 16, 4, 0), (31, 10, 12, 16, 4, 2), (33, -10, 13, 16, 3, 3),
                                              (-30, -38, 16, 14, 4, 2), (4, -44, 22, 14, 4, 0), (32, -36, 14, 14, 3, 1)]):
        building("side%d" % i, x, y, w, d, fl, mats[mi])
    # Round 2: the game camera is wide (fov 70): close the left and right of the square too.
    for i, (x, y, w, d, fl, mi) in enumerate([(-50, 30, 16, 20, 3, 2), (-56, 6, 14, 18, 4, 0), (-70, 54, 18, 14, 4, 1), (-58, -18, 14, 16, 3, 3),
                                              (52, 28, 16, 18, 3, 0), (56, 4, 14, 20, 4, 1), (64, 56, 18, 14, 3, 2)]):
        building("sideb%d" % i, x, y, w, d, fl, mats[mi], cornice=True)
    # The street the sun sets in ends in more town, not in a bright horizon: nothing here may read as open water.
    building("street_end", -30, 176, 96, 14, 4, mats[1], shop=False, cornice=False)
    heap(-6.0, 66.0, 2.4, 9, 4)
    heap(-9.5, 92.0, 2.6, 9, 3)
    prop("covered_car", (-10.5, 58.0, 0), 0.1)
    prop("covered_car", (-4.5, 101.0, 0), 3.0)
    # Towers only in the far haze.
    for i, (x, y, w, fl) in enumerate([(-70, 210, 22, 16), (-56, 275, 20, 19), (30, 230, 24, 13), (85, 250, 22, 18), (-120, 240, 26, 11), (140, 200, 24, 9)]):
        building("far%d" % i, x, y, w, w * 0.8, fl, mats[i % 3], shop=False, cornice=False)
    # Pavements along the fronts, a worn centre line down the street the sun sets in, and a few big named things.
    for (cx, cy, sx, sy) in ((-28.5, 42.4, 35, 3.6), (23.5, 42.4, 53, 3.6), (-25.4, -3, 3.2, 46), (23.4, 0, 3.2, 40)):
        box("pavement", (sx, sy, 0.16), (cx, cy, 0.08), 0.02, M["slab"], segs=1)
        n = int(max(sx, sy) / 1.5)
        for k in range(n):  # joints: a kerb stone every 1.5 m on the street side
            if sx > sy:
                box("kerb", (1.47, 0.22, 0.2), (cx - sx / 2 + (k + 0.5) * sx / n, cy - sy / 2 - 0.1, 0.07), 0.02, M["kerb"], segs=1)
            else:
                box("kerb", (0.22, 1.47, 0.2), (cx + (sx / 2 + 0.1) * (1 if cx < 0 else -1), cy - sy / 2 + (k + 0.5) * sy / n, 0.07), 0.02, M["kerb"], segs=1)
    paint = road_paint()
    for k in range(18):
        y = 13.0 + k * 6.0
        x = -4.9 - 0.045 * (y - 13.0)
        box("dash", (0.14, 2.6, 0.004), (x, y, 0.003), 0, paint, rot=(0, 0, 0.045))
    for k in range(5):  # parking bays in front of the right-hand block
        box("bay", (0.12, 4.4, 0.004), (10.0 + k * 2.7, 37.6, 0.003), 0, paint)
    prop("covered_car", (13.0, 37.4, 0), 0.04)
    prop("covered_car", (-19.5, 25.0, 0), 1.2)
    prop("old_military_compressor", (18.2, 20.0, 0), 0.9)
    prop("concrete_road_barrier", (-12.5, 31.0, 0), 0.5)
    prop("concrete_road_barrier", (-0.5, 33.5, 0), -0.3)
    # Street furniture: the Settlers' lamps (dead), poles, a dead tree, a sign that names the place.
    prop("street_lamp_01", (8.6, -2.5, 0), 1.6)
    prop("street_lamp_01", (-8.7, 3.5, 0), -1.4)
    prop("street_lamp_02", (9.0, 16.0, 0), 0.2)
    prop("street_lamp_01", (-10.2, 40.0, 0), 0.0)
    prop("street_lamp_01", (-3.8, 62.0, 0), 3.1)
    prop("fire_hydrant", (8.4, 10.2, 0), 0.4)
    prop("concrete_road_barrier", (-9.2, -5.5, 0), 1.45)
    prop("concrete_road_barrier_02", (-9.6, -2.2, 0), 1.7)
    prop("dead_tree_trunk", (15.5, 13.0, 0), 0.5, 1.3)
    prop("tree_stump_01", (-14.5, 2.0, 0), 0.0, 1.2)
    sign = empty("sign", (5.2, 10.3, 0), (0, 0, math.radians(-6)))
    for sx in (-1.25, 1.25):
        cyl("sign_post", 0.045, 2.5, (sx, 0, 0), M["steel_dark"], segs=10, parent=sign)
    box("sign_board", (2.9, 0.04, 0.62), (0, -0.05, 2.1), 0.008, enamel("sign_enamel", P["teal"], 0.55, 0.7, 0.0, 0.1), parent=sign)
    cu = bpy.data.curves.new("sign_text", "FONT")
    cu.body = "LANDING YARD 1"
    cu.align_x = "CENTER"
    cu.align_y = "CENTER"
    cu.size = 0.27
    cu.space_character = 1.12
    cu.extrude = 0.002
    t = bpy.data.objects.new("sign_text", cu)
    COL.objects.link(t)
    t.parent = sign
    t.location = (0, -0.073, 2.1)
    t.rotation_euler = (math.radians(90), 0, 0)
    cu.materials.append(plain("sign_paint", "#d9d2c4", 0.7))


# ----------------------------------------------------------------------------------------------
# Trash: named things in heaps, with clear ground between. Beige, grey and brown first.
# ----------------------------------------------------------------------------------------------
HEAP_BIG = ["Television_01", "cardboard_box_01", "cardboard_box_01", "plastic_crate_01", "wooden_crate_02", "old_tyre", "trashbag",
            "trashbag", "vintage_microwave", "Barrel_01", "cement_bag", "classic_laptop", "boombox", "industrial_pastic_container",
            "plastic_jerrycan", "electric_stove", "compost_bag_02", "rusted_wheel_rim_01"]
HEAP_SMALL = ["can_rusted", "plastic_bottle_gallon", "russian_food_cans_01", "circuit_board", "jug_01", "can_rusted",
              "wine_bottles_01", "clipboard", "long_life_food", "russian_food_cans_01"]
WEEDS = ["grass_medium_01", "grass_medium_02", "weed_plant_02", "dandelion_01", "nettle_plant", "periwinkle_plant"]


def on_pad(x, y, margin=0.0):
    return PAD[0] - margin < x < PAD[2] + margin and PAD[1] - margin < y < PAD[3] + margin


THEMES = {
    # each heap is one kind of thing first, so it has a name: "the monitors", "the boxes", "the tyres", "the bags"
    "screens": (["Television_01", "Television_01", "vintage_microwave", "classic_laptop", "boombox", "Television_01", "electric_stove"],
                ["circuit_board", "circuit_board", "clipboard", "can_rusted"]),
    "boxes": (["cardboard_box_01", "cardboard_box_01", "cardboard_box_01", "wooden_crate_02", "plastic_crate_01", "cement_bag"],
              ["long_life_food", "russian_food_cans_01", "jug_01", "can_rusted"]),
    "tyres": (["old_tyre", "old_tyre", "old_tyre", "rusted_wheel_rim_01", "Barrel_01", "plastic_jerrycan", "rusted_wheel_rim_02"],
              ["can_rusted", "plastic_bottle_gallon", "jug_01"]),
    "bags": (["trashbag", "trashbag", "trashbag", "compost_bag_02", "cardboard_box_01", "industrial_pastic_container"],
             ["plastic_bottle_gallon", "wine_bottles_01", "can_rusted", "russian_food_cans_01"]),
}
THEMES["mixed"] = (HEAP_BIG, HEAP_SMALL)


def heap(cx, cy, radius, n_big, n_small, z=0.0, theme="mixed"):
    """A pile: big things packed close and leaning on each other, a second layer on top in the middle, the small
    things at its foot. Nothing strays far: the ground between heaps stays clear."""
    bigs, smalls = THEMES[theme]
    placed = []
    for i in range(n_big):
        for _try in range(30):
            a, r = R.uniform(0, math.tau), radius * math.sqrt(R.random()) * 0.72
            x, y = cx + math.cos(a) * r, cy + math.sin(a) * r
            if all(math.hypot(x - px, y - py) > 0.5 for px, py in placed):
                break
        placed.append((x, y))
        name = R.choice(bigs)
        tilt = (R.uniform(-0.16, 0.16), R.uniform(-0.16, 0.16))
        if name in ("old_tyre", "Barrel_01") and R.random() < 0.3:
            tilt = (R.uniform(-0.05, 0.05), R.uniform(-0.05, 0.05))
        prop(name, (x, y, z - R.uniform(0.01, 0.04)), R.uniform(0, math.tau), R.uniform(0.95, 1.2), tilt)
    for i in range(max(1, n_big // 4)):   # the top layer
        a, r = R.uniform(0, math.tau), radius * 0.25 * R.random()
        name = R.choice([b for b in bigs if b not in ("Barrel_01", "electric_stove", "industrial_pastic_container")])
        prop(name, (cx + math.cos(a) * r, cy + math.sin(a) * r, z + R.uniform(0.32, 0.42)), R.uniform(0, math.tau), R.uniform(0.9, 1.05),
             (R.uniform(-0.3, 0.3), R.uniform(-0.3, 0.3)))
    for i in range(n_small):
        a, r = R.uniform(0, math.tau), radius * (0.55 + 0.5 * R.random())
        x, y = cx + math.cos(a) * r, cy + math.sin(a) * r
        lying = R.random() < 0.6
        prop(R.choice(smalls), (x, y, z + (0.035 if lying else 0.0)), R.uniform(0, math.tau), R.uniform(0.9, 1.2),
             (math.radians(90) if lying else R.uniform(-0.1, 0.1), R.uniform(-0.1, 0.1)))


def drain(x, y, rz=0.0, z=0.0):
    """A cast-iron gully grate at the kerb: a frame, bars, and a black pit under them."""
    root = empty("drain", (x, y, z), (0, 0, rz))
    box("drain_pit", (0.52, 0.36, 0.02), (0, 0, 0.002), 0, plain("pit", "#020202", 0.9), parent=root, segs=1)
    for sx in (-0.27, 0.27):
        box("drain_frame", (0.04, 0.42, 0.03), (sx, 0, 0.012), 0.004, M["steel_dark"], parent=root, segs=1)
    for sy in (-0.2, 0.2):
        box("drain_frame", (0.58, 0.04, 0.03), (0, sy, 0.012), 0.004, M["steel_dark"], parent=root, segs=1)
    for k in range(7):
        box("drain_bar", (0.03, 0.38, 0.025), (-0.21 + k * 0.07, 0, 0.011), 0.003, M["steel_dark"], parent=root, segs=1)


def build_trash_and_weeds():
    # Round 2: fewer, bigger, denser heaps, each of one kind, with bare ground between. Two stand on the slab in
    # the foreground of the play camera, left and right of the lane from Lumi to the bench.
    for (cx, cy, r, nb, ns, th) in [(-10.5, -1.0, 2.0, 13, 8, "bags"), (10.4, 4.2, 1.9, 12, 8, "boxes"), (5.6, 13.6, 2.2, 14, 9, "screens"),
                                    (12.5, 12.0, 1.7, 9, 6, "tyres"), (-12.5, -9.5, 2.2, 12, 8, "mixed"), (10.5, -8.5, 2.0, 11, 7, "bags"),
                                    (-17.0, 12.5, 2.3, 13, 7, "boxes"), (17.5, -1.0, 2.0, 10, 6, "screens"), (-1.5, 22.5, 2.5, 15, 8, "tyres"),
                                    (12.5, 23.5, 2.1, 12, 6, "bags"), (-13.5, 23.0, 2.3, 13, 6, "screens"), (21.0, 18.0, 2.0, 10, 5, "boxes"),
                                    (-21.5, -2.0, 2.2, 11, 5, "tyres"), (0.5, -13.5, 2.2, 11, 7, "boxes"), (-4.0, 34.0, 2.4, 13, 6, "bags"),
                                    (7.0, 31.0, 2.0, 10, 5, "mixed")]:
        heap(cx, cy, r, nb, ns, 0.0, th)
    heap(-4.4, -1.2, 1.25, 8, 7, PAD_Z, "screens")
    heap(4.3, -2.9, 1.15, 7, 6, PAD_Z, "boxes")
    heap(-5.3, 5.8, 1.1, 6, 4, PAD_Z, "tyres")
    # A little on the slab: what the wind brought. Singles, far apart.
    for (x, y, n) in ((-1.9, 2.6, "can_rusted"), (1.2, -3.6, "plastic_bottle_gallon"), (-2.6, 6.9, "clipboard"), (6.3, 0.6, "can_rusted"),
                      (0.4, 7.6, "jug_01"), (-6.4, 1.9, "russian_food_cans_01")):
        prop(n, (x, y, PAD_Z + 0.035), R.uniform(0, 6), 1.0, (math.radians(90), 0))
    prop("hand_truck", (4.3, 4.4, PAD_Z), 2.4)
    prop("plastic_monobloc_chair_01", (5.6, 6.2, PAD_Z), 2.5)
    prop("metal_trash_can", (3.9, 2.7, PAD_Z), 0.3)
    prop("WetFloorSign_01", (-5.9, -3.9, PAD_Z + 0.02), 1.0, 1.0, (math.radians(84), 0))
    drain(-8.05, 2.2, math.pi / 2)
    drain(2.4, 9.55, 0.0)
    drain(8.05, -4.6, math.pi / 2)
    drain(-6.0, 41.0, 0.0)
    # Weeds: in the joints at the pad's edge and round the bench's feet. Olive and moss, in clumps.
    spots = []
    for i in range(70):
        side = R.choice("NSEW")
        if side in "NS":
            x, y = R.uniform(PAD[0], PAD[2]), (PAD[3] + 0.35 if side == "N" else PAD[1] - 0.35) + R.uniform(-0.12, 0.3)
        else:
            x, y = (PAD[2] + 0.35 if side == "E" else PAD[0] - 0.35) + R.uniform(-0.12, 0.3), R.uniform(PAD[1], PAD[3])
        spots.append((x, y, 0.0))
    for i in range(9):
        a = R.uniform(0, math.tau)
        spots.append((BENCH_AT[0] + math.cos(a) * R.uniform(0.9, 1.3) * 1.2, BENCH_AT[1] + 0.2 + math.sin(a) * 0.55, PAD_Z))
    for i in range(44):  # along slab joints: weeds in the cracks
        if R.random() < 0.5:
            spots.append((PAD[0] + 3 * R.randint(1, 4) + R.uniform(-0.02, 0.02), R.uniform(PAD[1], PAD[3]), PAD_Z - 0.01))
        else:
            spots.append((R.uniform(PAD[0], PAD[2]), PAD[1] + 3 * R.randint(1, 5) + R.uniform(-0.02, 0.02), PAD_Z - 0.01))
    for i in range(60):  # out on the asphalt, near heaps and walls
        x, y = R.uniform(-26, 26), R.uniform(-16, 28)
        if not on_pad(x, y, 0.6):
            spots.append((x, y, 0.0))
    lx, ly = LUMI_AT
    for (x, y, z) in spots:
        if math.hypot(x - lx, y - ly) < 1.3 or math.hypot(x + 0.2, y - 2.6) < 0.9:
            continue
        prop(R.choice(WEEDS), (x, y, z), R.uniform(0, 6), R.uniform(0.6, 1.15))
    for i in range(14):
        x, y = R.uniform(-22, 22), R.uniform(-12, 26)
        if not on_pad(x, y, 1.0):
            prop("moss_01", (x, y, 0.0), R.uniform(0, 6), R.uniform(0.8, 1.6))


# ---------- the one amber guide (art direction 4: amber = the next step). A thin soft column of light, no ring.
GUIDE = {}


def build_guide(level):
    m = bpy.data.materials.new("guide")
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.remove(nt.nodes["Principled BSDF"])
    em = node(nt, "ShaderNodeEmission", inputs={"Color": srgb(P["amber"]), "Strength": LK.get("guide_w", 6.0)})
    tr = node(nt, "ShaderNodeBsdfTransparent")
    mx = node(nt, "ShaderNodeMixShader")
    lw = node(nt, "ShaderNodeLayerWeight", inputs={"Blend": 0.5})
    soft = math_n(nt, "POWER", math_n(nt, "SUBTRACT", 1.0, lw.outputs["Facing"]), 2.2)   # bright down the middle, gone at the edge
    s = node(nt, "ShaderNodeSeparateXYZ")
    nt.links.new(obj_coord(nt), s.inputs[0])
    fade = ramp(nt, math_n(nt, "DIVIDE", s.outputs[2], GUIDE_H), [(0.0, 0.0), (0.05, 1.0), (0.3, 0.55), (1.0, 0.0)])
    val = node(nt, "ShaderNodeValue")
    val.outputs[0].default_value = level
    fac = math_n(nt, "MULTIPLY", math_n(nt, "MULTIPLY", soft, fade), val.outputs[0], clamp=True)
    nt.links.new(fac, mx.inputs[0])
    nt.links.new(tr.outputs[0], mx.inputs[1])
    nt.links.new(em.outputs[0], mx.inputs[2])
    nt.links.new(mx.outputs[0], nt.nodes["Material Output"].inputs["Surface"])
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=False, segments=32, radius1=0.105, radius2=0.07, depth=GUIDE_H)
    bmesh.ops.translate(bm, vec=(0, 0, GUIDE_H / 2), verts=bm.verts)
    me = bpy.data.meshes.new("guide")
    bm.to_mesh(me)
    bm.free()
    for f in me.polygons:
        f.use_smooth = True
    me.materials.append(m)
    o = bpy.data.objects.new("guide", me)
    COL.objects.link(o)
    o.location = (BENCH_AT[0] - 0.25, BENCH_AT[1] - 0.05, PAD_Z + 0.96)
    o.visible_shadow = False
    o.visible_diffuse = False
    lo = warm_lamp("guide_light", (BENCH_AT[0] - 0.25, BENCH_AT[1] - 0.35, PAD_Z + 1.5), 0.0, 0.25, colour=P["amber"])
    GUIDE.update(val=val.outputs[0], light=lo.data, watts=LK.get("guide_light_w", 26.0))
    set_guide(level)


GUIDE_H = 7.5


def set_guide(level):
    GUIDE["val"].default_value = level
    GUIDE["light"].energy = GUIDE["watts"] * level


# ----------------------------------------------------------------------------------------------
# Light: one warm key, a cool fill from the sky, warm bounce from the ground (art direction 5)
# ----------------------------------------------------------------------------------------------
def sun_dir():
    el, az = math.radians(LK["elev"]), math.radians(LK["az"])
    return Vector((math.sin(az) * math.cos(el), math.cos(az) * math.cos(el), math.sin(el)))


def build_light():
    d = sun_dir()
    sun = bpy.data.lights.new("key", "SUN")
    sun.energy = LK["key_w"]
    sun.color = srgb(LK["key"])[:3]
    sun.angle = math.radians(1.2 if not NIGHT else 1.0)
    so = bpy.data.objects.new("key", sun)
    COL.objects.link(so)
    so.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    w = bpy.data.worlds.new("sky")
    w.use_nodes = True
    S.world = w
    nt = w.node_tree
    bg = nt.nodes["Background"]
    geo = node(nt, "ShaderNodeNewGeometry")
    view = geo.outputs["Incoming"]  # for the world this is the direction looked along, reversed
    neg = node(nt, "ShaderNodeVectorMath", operation="SCALE", inputs={"Scale": -1.0})
    nt.links.new(view, neg.inputs[0])
    dirv = neg.outputs[0]
    sep = node(nt, "ShaderNodeSeparateXYZ")
    nt.links.new(dirv, sep.inputs[0])
    up = math_n(nt, "MAXIMUM", sep.outputs[2], 0.0)
    if NIGHT:
        # Round 2: a deep blue night. The horizon is no longer a bright band for the ground to mirror.
        skyc = ramp(nt, up, [(0.0, srgb("#1b2944")), (0.18, srgb("#101a30")), (1.0, srgb("#070b16"))])
        strength = 0.02
    else:
        sky = node(nt, "ShaderNodeTexSky", sky_type="MULTIPLE_SCATTERING", sun_disc=True, sun_intensity=0.015 if A.look != "day" else 0.004,
                   sun_elevation=math.radians(LK["elev"]), sun_rotation=math.radians(LK["az"]) + math.pi * 0,
                   air_density=LK["air"], aerosol_density=LK["dust"], ozone_density=2.0)
        sky.sun_size = math.radians(1.6)
        # the sky texture measures sun_rotation from +Y clockwise seen from above
        skyc = mix_col(nt, 1.0, sky.outputs[0], tuple(LK["sky_tint"]) + (1,), "MULTIPLY")  # a cooler fill
        strength = LK["sky"]
    # Broken cloud: a sheet at one height, seen in perspective, lit from the sun's side.
    plane = node(nt, "ShaderNodeCombineXYZ")
    inv = math_n(nt, "DIVIDE", 1.0, math_n(nt, "ADD", up, 0.06))
    nt.links.new(math_n(nt, "MULTIPLY", sep.outputs[0], inv), plane.inputs[0])
    nt.links.new(math_n(nt, "MULTIPLY", sep.outputs[1], inv), plane.inputs[1])
    cn = node(nt, "ShaderNodeTexNoise", inputs={"Scale": 0.55, "Detail": 5.0, "Roughness": 0.58, "Distortion": 0.35})
    stretch = node(nt, "ShaderNodeMapping", inputs={"Scale": (0.55, 1.0, 1.0), "Rotation": (0, 0, 0.5)})
    nt.links.new(plane.outputs[0], stretch.inputs[0])
    nt.links.new(stretch.outputs[0], cn.inputs["Vector"])
    cover = LK["cover"]
    mask = ramp(nt, cn.outputs[0], [(1.0 - cover - 0.08, 0.0), (1.0 - cover + 0.14, 1.0)])
    mask = math_n(nt, "MULTIPLY", mask, ramp(nt, up, [(0.0, 0.0), (0.07, 1.0)]))
    sd = node(nt, "ShaderNodeVectorMath", operation="DOT_PRODUCT")
    nt.links.new(dirv, sd.inputs[0])
    sd.inputs[1].default_value = d
    toward = ramp(nt, sd.outputs["Value"], [(0.2, 0.0), (1.0, 1.0)])
    thick = ramp(nt, cn.outputs[0], [(1.0 - cover, 1.0), (1.0 - cover + 0.3, 0.0)])  # thin edges catch the light
    lit = srgb(LK["cloud_lit"])
    dark = srgb(LK["cloud_dark"])
    k_lit, k_dark = (2.4, 0.42) if A.look in ("dusk", "fixed") else ((1.5, 1.25) if A.look == "day" else (0.03, 0.006))
    cl = mix_col(nt, math_n(nt, "MULTIPLY", toward, thick), tuple(c * k_dark for c in dark[:3]) + (1,), tuple(c * k_lit for c in lit[:3]) + (1,))
    if NIGHT:
        cl = mix_col(nt, thick, tuple(c * 0.25 for c in dark[:3]) + (1,), tuple(c * 0.5 for c in lit[:3]) + (1,))
    final = mix_col(nt, math_n(nt, "MULTIPLY", mask, 0.92), skyc, cl)
    nt.links.new(final, bg.inputs["Color"])
    bg.inputs["Strength"].default_value = strength if not NIGHT else 1.0
    if NIGHT:
        # the sky is too dark to fill at night: a soft cool fill stands in for it (moonlit cloud)
        bg.inputs["Strength"].default_value = 0.5
    # Haze: takes the far town to the horizon colour and gives the low sun its shafts.
    if A.vol_haze and not A.no_haze:
        m = bpy.data.materials.new("haze")
        m.use_nodes = True
        mt = m.node_tree
        mt.nodes.remove(mt.nodes["Principled BSDF"])
        vs = node(mt, "ShaderNodeVolumeScatter", inputs={"Color": srgb(LK["haze_col"]), "Density": LK["haze"], "Anisotropy": 0.55})
        z = node(mt, "ShaderNodeSeparateXYZ")
        mt.links.new(world_pos(mt), z.inputs[0])
        fall = ramp(mt, math_n(mt, "DIVIDE", z.outputs[2], 60.0), [(0.0, 1.0), (1.0, 0.12)])
        # (round 2: one density, no fall-off with height: a homogeneous volume costs Cycles far less per frame)
        mt.links.new(vs.outputs[0], mt.nodes["Material Output"].inputs["Volume"])
        # Round 2: the box's floor is well under the ground. In round 1 it lay exactly in the street's plane, and
        # Cycles then lit the asphalt as if it were inside thick fog: that was the 'snow' at night and the glare at dusk.
        hz = box("haze", (800, 800, 60), (0, 60, 18.0), 0, m)
        hz.visible_shadow = False


# look: (haze away from the sun, its level, haze toward the sun, its level, density multiplier)
FOG = {"dusk": ("#727080", 0.50, "#ffb88a", 1.45, 1.3), "day": ("#aebdd2", 1.0, "#e6e2da", 1.4, 1.6), "night": ("#1c2b4a", 0.40, "#22345a", 0.5, 2.4)}
FOG["fixed"] = FOG["dusk"]


def add_shader_haze():
    """Aerial perspective without a volume: every surface fades toward the haze colour with its distance from the
    camera (1 - exp(-k d)). A full-frame scattering volume cost Cycles more than everything else in the frame;
    this costs nothing, so the animation can be rendered frame by frame. What it cannot do: shafts of light."""
    if A.no_haze or A.vol_haze:
        return
    hex_a, lev_a, hex_s, lev_s, kmul = FOG[A.look]
    col_a = tuple(c * lev_a for c in srgb(hex_a)[:3]) + (1,)
    col_s = tuple(c * lev_s for c in srgb(hex_s)[:3]) + (1,)
    sd = sun_dir()
    k = LK["haze"] * kmul
    for m in list(bpy.data.materials):
        nt = m.node_tree
        if nt is None or m.name.startswith(("haze", "smoke", "guide")):
            continue
        out = next((n for n in nt.nodes if n.type == "OUTPUT_MATERIAL" and n.is_active_output), None)
        if out is None or not out.inputs["Surface"].is_linked:
            continue
        src = out.inputs["Surface"].links[0].from_socket
        cd = node(nt, "ShaderNodeCameraData")
        fac = math_n(nt, "SUBTRACT", 1.0, math_n(nt, "POWER", math.e, math_n(nt, "MULTIPLY", cd.outputs["View Distance"], -k)), clamp=True)
        # haze glows toward the sun and is dim and cool away from it, as a real scattering haze is
        geo = node(nt, "ShaderNodeNewGeometry")
        dt = node(nt, "ShaderNodeVectorMath", operation="DOT_PRODUCT")
        nt.links.new(geo.outputs["Incoming"], dt.inputs[0])
        dt.inputs[1].default_value = -sd
        toward = math_n(nt, "POWER", math_n(nt, "MAXIMUM", dt.outputs["Value"], 0.0), 4.0)
        em = node(nt, "ShaderNodeEmission", inputs={"Strength": 1.0})
        nt.links.new(mix_col(nt, toward, col_a, col_s), em.inputs["Color"])
        mx = node(nt, "ShaderNodeMixShader")
        nt.links.new(fac, mx.inputs[0])
        nt.links.new(src, mx.inputs[1])
        nt.links.new(em.outputs[0], mx.inputs[2])
        nt.links.new(mx.outputs[0], out.inputs["Surface"])


def warm_lamp(name, loc, watts, size=0.12, spot=None, parent=None, colour=None, aim=None):
    """A lamp that is on: a small warm source (#ffc98a) and the light it throws."""
    l = bpy.data.lights.new(name, "SPOT" if spot else "POINT")
    l.energy = watts
    l.color = srgb(colour or P["lamp"])[:3]
    l.shadow_soft_size = size
    if spot:
        l.spot_size = math.radians(spot)
        l.spot_blend = 0.7
    lo = bpy.data.objects.new(name, l)
    COL.objects.link(lo)
    lo.location = loc
    if aim is not None:
        lo.rotation_euler = (Vector(aim) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    if parent:
        lo.parent = parent
    return lo


def build_lamps():
    """Night only: a few lamps the yard has brought back. Three pools of warm light in a blue town."""
    if not LK.get("lamps"):
        return
    k = LK.get("lamp_k", 1.0)
    for (x, y, kind, w) in STREET_LAMPS_ON:
        tpl = template(os.path.join(PH, "models", kind, "%s_1k.gltf" % kind))
        h = max(v[2] for v in tpl.bound_box) * 0.92
        print("lamp", kind, "bbox", [tuple(round(c, 2) for c in v) for v in tpl.bound_box][::7], "h", round(h, 2))
        glow = plain("lamp_glow", "#fff2dc", 0.3, emit=P["lamp"], strength=0.9 * k)
        bm = bmesh.new()
        bmesh.ops.create_uvsphere(bm, u_segments=12, v_segments=8, radius=0.13)
        me = bpy.data.meshes.new("lamp_glow")
        bm.to_mesh(me)
        bm.free()
        me.materials.append(glow)
        o = bpy.data.objects.new("lamp_glow", me)
        o.location = (x, y, h)
        o.visible_shadow = False
        COL.objects.link(o)
        warm_lamp("street_light", (x, y, h - 0.25), w * k, 0.2)


STREET_LAMPS_ON = [(-8.7, 3.5, "street_lamp_01", 150.0), (8.6, -2.5, "street_lamp_01", 110.0), (-10.2, 40.0, "street_lamp_01", 130.0)]


# ----------------------------------------------------------------------------------------------
# Cameras
# ----------------------------------------------------------------------------------------------
LUMI_AT = (-0.35, -1.5)
LUMI_YAW = math.radians(-7)   # heading, turned from +Y toward +X by 7 degrees (the bench is ahead right)
CAM_FOV, CAM_DIST, CAM_PITCH, CAM_FOCUS_H = 70.0, 6.2, -0.32, 1.1


def game_cam_pose(at=LUMI_AT, yaw=LUMI_YAW):
    """Where sphere_cam.gd puts the follow camera for a Lumi standing at `at` with heading `yaw`. (pos, look)"""
    fwd = Vector((-math.sin(yaw), math.cos(yaw), 0))
    focus = Vector((at[0], at[1], PAD_Z + CAM_FOCUS_H))
    pos = focus - fwd * CAM_DIST * math.cos(CAM_PITCH) + Vector((0, 0, 1)) * CAM_DIST * math.sin(-CAM_PITCH)
    return pos, focus


SHOTS = {
    # where play begins: behind Lumi, the bench ahead, the pod to the left, the street running to the sun
    # Round 2: the game's own follow camera (planet/sphere/sphere_cam.gd): fov 70 (vertical), 6.2 m from the focus
    # 1.1 m above Lumi's feet, pitched 0.32 rad down, straight behind her.
    "play": dict(game_cam=True, fstop=11.0, lumi=(LUMI_AT, LUMI_YAW, "up")),
    "play_r1": dict(pos=(0.5, -6.8, 2.15), look=(0.25, 4.0, 1.75), lens=28, fstop=8.0, focus=(-0.3, -1.4, 0.8),
                 lumi=((-0.35, -1.5), math.radians(8), "up")),
    # the wake: on the slab beside the bench, seen low, the sun behind
    "wake": dict(ev=0.35, pos=(1.55, -0.75, 0.4), look=(0.1, 2.6, 0.72), lens=35, fstop=2.2, focus=(-0.2, 2.4, 0.8),
                 lumi=((-0.2, 2.6), math.radians(207), "wake")),
    # the whole yard
    "pod": dict(pos=(-3.0, 8.5, 1.5), look=(-6.6, 14.2, 1.0), lens=35, fstop=8.0, focus=(-6.6, 14.2, 1.0), lumi=((-0.2, 2.6), math.radians(207), "wake")),
    "wide": dict(ev=0.25, pos=(10.5, -15.5, 8.0), look=(-1.5, 6.5, 3.2), lens=30, fstop=11.0, focus=(0.3, 2.0, 0.8),
                 lumi=(LUMI_AT, LUMI_YAW, "up")),
}


def build_camera(shot):
    cam = bpy.data.cameras.new("cam")
    cam.sensor_width = 36
    cam.clip_start = 0.1
    cam.clip_end = 2000
    cam.dof.use_dof = True
    cam.dof.aperture_fstop = shot["fstop"]
    o = bpy.data.objects.new("cam", cam)
    COL.objects.link(o)
    if shot.get("game_cam"):
        pos, look = game_cam_pose()
        cam.sensor_fit = "VERTICAL"
        cam.sensor_height = 24
        cam.lens = 12.0 / math.tan(math.radians(CAM_FOV) / 2)   # Godot's fov is the vertical angle
        focus = look
    else:
        pos, look, focus = Vector(shot["pos"]), Vector(shot["look"]), Vector(shot["focus"])
        cam.lens = shot["lens"]
    o.location = pos
    o.rotation_euler = (look - pos).to_track_quat("-Z", "Y").to_euler()
    cam.dof.focus_distance = (focus - pos).length
    S.camera = o
    return o


# ----------------------------------------------------------------------------------------------
# S10 HAND-OFF (docs/ext/opening_storyboard.md): 4.0 s at 24 fps. The camera rises and swings behind Lumi into the
# exact play camera (2.2 s glide, inout cubic). Lumi turns from the clean patch to the bench, with weight.
# The letterbox and the hold on the play camera are put together in art/ext/opening/source/start/s10_post.py.
# ----------------------------------------------------------------------------------------------
S10_FPS, S10_FRAMES = 24, 96
S10_GLIDE = (0.20, 2.40)          # seconds: the camera's move
S10_BARS = (2.30, 3.40)           # seconds: the 2.39:1 letterbox opens (s10_post.py draws it)
S10_TURN = (0.10, 1.50)           # seconds: Lumi's turn to the bench
S10_TURN_FROM = math.radians(-64)  # she starts turned this far to her right: toward the camera, so the shot opens on her face
S10_LOOK = (2.75, 3.30)           # seconds: her head turns to the guide
S10_LOOK_SIGN = -1.0              # head yaw toward the bench (her right)
S10_HOLD_BORDER = (0.44, 0.30, 0.60, 0.58)   # the part of the play frame Lumi, her light and her near shadow touch
S10_START = dict(angle=math.radians(98), dist=3.3, height=0.82, look_h=0.86, fov=46.4)   # where S9 leaves the camera


def ease_cubic(u):
    u = min(1.0, max(0.0, u))
    return 4 * u * u * u if u < 0.5 else 1 - (-2 * u + 2) ** 3 / 2


def ease_back(u, c1=0.75):
    """In-out with a small wind-up and a small overshoot: a body with weight."""
    u = min(1.0, max(0.0, u))
    c2 = c1 * 1.525
    if u < 0.5:
        return ((2 * u) ** 2 * ((c2 + 1) * 2 * u - c2)) / 2
    return ((2 * u - 2) ** 2 * ((c2 + 1) * (u * 2 - 2) + c2) + 2) / 2


def s10_state(f):
    """Everything that moves, at frame f. The last frame of the glide is the game camera, to the number."""
    t = f / S10_FPS
    e = ease_cubic((t - S10_GLIDE[0]) / (S10_GLIDE[1] - S10_GLIDE[0]))
    end = dict(angle=math.pi, dist=CAM_DIST * math.cos(CAM_PITCH), height=CAM_FOCUS_H + CAM_DIST * math.sin(-CAM_PITCH), look_h=CAM_FOCUS_H, fov=CAM_FOV)
    k = {n: S10_START[n] + (end[n] - S10_START[n]) * e for n in end}
    # the rise runs a little behind the swing, so the path is an arc and not a straight line
    e_h = ease_cubic((t - S10_GLIDE[0] - 0.12) / (S10_GLIDE[1] - S10_GLIDE[0] - 0.12))
    k["height"] = S10_START["height"] + (end["height"] - S10_START["height"]) * e_h
    turn = ease_back((t - S10_TURN[0]) / (S10_TURN[1] - S10_TURN[0]))
    yaw = LUMI_YAW + S10_TURN_FROM * (1.0 - turn)
    # the head leads the body into the turn and settles after it
    u = (t - S10_TURN[0]) / (S10_TURN[1] - S10_TURN[0] + 0.45)
    head = -math.radians(13) * math.sin(math.pi * min(1.0, max(0.0, u)) ** 0.8) if 0 < u < 1 else 0.0
    # in the hold she notices the guide: the head turns to the bench (ahead right) and stays there
    head += S10_LOOK_SIGN * math.radians(14) * ease_cubic((t - S10_LOOK[0]) / (S10_LOOK[1] - S10_LOOK[0]))
    # the game's own hover bob (player/patch_model.gd: sin(t * 2.4) * 0.022 at rest); it never stops
    bob = 0.022 * math.sin(2.4 * t)
    return dict(t=t, e=e, cam=k, yaw=yaw, head=head, bob=bob)


def s10_apply(cam, st):
    k = st["cam"]
    base = LUMI_YAW   # the camera's orbit is measured in the frame of her final heading
    fwd = Vector((-math.sin(base), math.cos(base), 0))
    right = Vector((fwd.y, -fwd.x, 0))
    feet = Vector((LUMI_AT[0], LUMI_AT[1], PAD_Z))
    # angle pi = straight behind; angle pi/2 = at her right side
    off = -fwd * (-math.cos(k["angle"])) + right * math.sin(k["angle"])
    pos = feet + off * k["dist"] + Vector((0, 0, k["height"]))
    look = feet + Vector((0, 0, k["look_h"]))
    cam.location = pos
    cam.rotation_euler = (look - pos).to_track_quat("-Z", "Y").to_euler()
    cam.data.sensor_fit = "VERTICAL"
    cam.data.sensor_height = 24
    cam.data.lens = 12.0 / math.tan(math.radians(k["fov"]) / 2)
    cam.data.dof.focus_distance = (look - pos).length
    s10_apply_lumi(st)


def s10_apply_lumi(st):
    root = LUMI["root"]
    root.rotation_euler = (0, 0, st["yaw"] + LUMI_FRONT)
    root.location.z = PAD_Z + LUMI_HOVER + st["bob"]
    LUMI["rig"]["head"].rotation_euler = (0, 0, st["head"])


def anim_s10_hold(cam, keep):
    """The hold on the play camera (the frames after the glide): only Lumi moves (bob, head), so only the part
    of the frame she touches is rendered, at the plate's own size and samples, plus one frame 'ref' with her as she
    stands in the plate. s10_post.py adds (frame - ref) to the plate."""
    import time
    a, b = (int(v) for v in A.hold_frames.split("-"))
    os.makedirs(A.hold_dir, exist_ok=True)
    cam.location, cam.rotation_euler = keep["loc"], keep["rot"]
    cam.data.sensor_fit, cam.data.sensor_height, cam.data.lens = keep["fit"], keep["sh"], keep["lens"]
    cam.data.dof.focus_distance = keep["focus"]
    S.render.resolution_x, S.render.resolution_y = 1920, 1080
    S.cycles.samples = 20
    S.render.use_border = True
    S.render.use_crop_to_border = True
    x0, y0, x1, y1 = S10_HOLD_BORDER
    S.render.border_min_x, S.render.border_min_y, S.render.border_max_x, S.render.border_max_y = x0, y0, x1, y1
    for f in ["ref"] + list(range(a, b + 1)):
        out = os.path.join(A.hold_dir, "h_ref.png" if f == "ref" else "h_%04d.png" % f)
        if os.path.exists(out):
            continue
        t1 = time.time()
        if f == "ref":
            LUMI["root"].rotation_euler, LUMI["root"].location.z = keep["lrot"], keep["lz"]
            LUMI["rig"]["head"].rotation_euler = keep["hrot"]
        else:
            s10_apply_lumi(s10_state(f))
        S.render.filepath = out
        bpy.ops.render.render(write_still=True)
        print("s10 hold %s  %.1f s" % (f, time.time() - t1), flush=True)


def anim_s10(cam, build_s):
    import time
    keep = dict(loc=cam.location.copy(), rot=cam.rotation_euler.copy(), fit=cam.data.sensor_fit, sh=cam.data.sensor_height,
                lens=cam.data.lens, focus=cam.data.dof.focus_distance, lrot=LUMI["root"].rotation_euler.copy(),
                lz=LUMI["root"].location.z, hrot=LUMI["rig"]["head"].rotation_euler.copy())
    if "," in A.frames:
        todo = [int(v) for v in A.frames.split(",")]
    else:
        a, b = (int(v) for v in A.frames.split("-")) if A.frames else (0, S10_FRAMES - 1)
        todo = list(range(a, b + 1))
    os.makedirs(A.frames_dir, exist_ok=True)
    S.render.use_persistent_data = True   # keep the BVH and the textures between frames: only the camera and Lumi move
    S.render.image_settings.file_format = "PNG"
    S.render.image_settings.color_mode = "RGB"
    S.render.image_settings.compression = 15
    for f in todo:
        out = os.path.join(A.frames_dir, "f_%04d.png" % f)
        if os.path.exists(out):
            continue
        t1 = time.time()
        s10_apply(cam, s10_state(f))
        # under the closed letterbox only the 2.39:1 band is seen: render that band and no more
        boxed = f / S10_FPS <= S10_BARS[0]
        S.render.use_border = boxed
        S.render.use_crop_to_border = False
        if boxed:
            bar = (1.0 - (16 / 9) / 2.39) / 2 - 0.004
            S.render.border_min_x, S.render.border_max_x, S.render.border_min_y, S.render.border_max_y = 0.0, 1.0, bar, 1.0 - bar
        S.render.filepath = out
        bpy.ops.render.render(write_still=True)
        print("s10 frame %d  %.1f s  (build %.0f s)" % (f, time.time() - t1, build_s), flush=True)
    if A.hold_frames:
        anim_s10_hold(cam, keep)


# ----------------------------------------------------------------------------------------------
def main():
    import time
    t0 = time.time()
    shot = SHOTS[A.shot]
    build_materials()
    build_ground()
    build_lumi(*shot["lumi"])
    if not A.bare:   # --bare: ground, Lumi and light only (a quick light test)
        build_bench()
        before = set(bpy.data.objects) if A.driver else None
        build_pod()
        if before is not None:
            # round 3: the driver builds its own crashed pod. Round 2's standing pod is built and taken away again,
            # so the random stream (and with it every heap in the yard) stays as it was.
            for o in [o for o in bpy.data.objects if o not in before]:
                bpy.data.objects.remove(o, do_unlink=True)
        build_town()
        build_trash_and_weeds()
    build_light()
    build_lamps()
    build_guide(A.guide)
    add_shader_haze()
    cam = build_camera(shot)

    S.render.engine = "CYCLES"
    c = S.cycles
    c.device = "CPU"
    c.samples = A.samples
    c.use_adaptive_sampling = True
    c.adaptive_threshold = 0.02
    c.use_denoising = True
    c.max_bounces = 4
    c.diffuse_bounces = 1
    c.glossy_bounces = 2
    c.transmission_bounces = 2
    c.transparent_max_bounces = 6
    c.volume_bounces = 0
    c.volume_step_rate = 4.0
    c.sample_clamp_indirect = 6.0
    c.caustics_reflective = False
    c.caustics_refractive = False
    c.seed = A.seed
    S.render.threads_mode = "FIXED"
    S.render.threads = A.threads
    w, h = (int(v) for v in A.res.split("x"))
    S.render.resolution_x, S.render.resolution_y = w, h
    S.render.resolution_percentage = 100
    S.view_settings.view_transform = "AgX"
    try:
        S.view_settings.look = "AgX - Medium High Contrast" if not NIGHT else "AgX - Base Contrast"
    except TypeError:
        pass
    S.view_settings.exposure = LK["exposure"] + shot.get("ev", 0.0)
    out = os.path.abspath(A.out)
    os.makedirs(os.path.dirname(out), exist_ok=True)
    S.render.image_settings.file_format = "JPEG" if out.lower().endswith(".jpg") else "PNG"
    S.render.image_settings.quality = 92
    S.render.filepath = out
    if A.blend:
        bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(A.blend))
    if A.border:
        x0, y0, x1, y1 = (float(v) for v in A.border.split(","))
        S.render.use_border = True
        S.render.use_crop_to_border = False
        S.render.border_min_x, S.render.border_min_y, S.render.border_max_x, S.render.border_max_y = x0, y0, x1, y1
    if A.driver:
        g = globals()
        g.update(CAM=cam, BUILD_T0=t0)
        exec(compile(open(A.driver).read(), A.driver, "exec"), g)
        return
    if A.anim == "s10":
        anim_s10(cam, time.time() - t0)
        return
    t1 = time.time()
    bpy.ops.render.render(write_still=True)
    print("wrote %s (build %.0f s, render %.0f s)" % (out, t1 - t0, time.time() - t1))


main()
