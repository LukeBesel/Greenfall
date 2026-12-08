"""Greenfall opening "Landfall": storyboard panels S1-S10 as fast blocking renders.
Usage:  python3 shots.py s05 [s06 ...]      (GF_SMALL=1 for 480x270 tests in the scratch dir)
Cameras follow docs/ext/opening_storyboard.md: the lens is a full-frame equivalent and the sensor is fitted
vertically (24 mm), so the vertical field of view equals Godot's Camera3D.fov for that shot.
World set: metres, Z up, ocean on -X, quay edge along Y, landing point (6, 0), workbench (16.5, 42)."""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
import numpy as np
from mathutils import Vector, Matrix, Euler
from bpy_extras.object_utils import world_to_camera_view
from PIL import Image, ImageFilter, ImageDraw
import gf
from gf import hexc, mat, emit_mat, new_mat, Batch, W, H

os.makedirs(gf.OUT, exist_ok=True)
os.makedirs(gf.SCR, exist_ok=True)
BAR = round((H - W / 2.39) / 2)          # 2.39:1 letterbox, as in the film (letterbox_px)
SUN = gf.sun_dir(38, 8.5)                 # low sun ahead-left over the water for every ground shot
POD = (6.0, 0.0, 0.0)
BENCH = (16.5, 42.0)
# heaps (x, y, radius, pieces): clear lanes between them, denser towards the water's edge
HEAPS = [(2.6, 3.5, 1.3, 16), (3.4, 9.5, 1.6, 22), (1.9, 15.5, 1.2, 14), (9.6, 8.5, 1.0, 12), (11.8, 14.0, 1.5, 18),
         (3.2, 22.0, 1.8, 22), (8.6, 20.5, 0.9, 9), (12.2, 25.0, 1.3, 14), (2.4, 30.5, 1.5, 16), (7.4, 33.0, 1.1, 11),
         (11.5, 37.0, 1.6, 16), (3.0, 41.0, 1.4, 14), (10.4, -3.5, 1.2, 14), (2.2, -5.0, 1.5, 16), (12.5, 3.0, 0.8, 8),
         (2.8, 52.0, 2.0, 18), (9.0, 58.0, 1.6, 14), (4.0, 68.0, 2.2, 18), (11.0, 78.0, 1.8, 14)]


# ------------------------------------------------------------------ helpers
def cam(loc, target, lens, roll=0.0):
    c = gf.camera(loc, target, lens, roll)
    c.data.sensor_fit = 'VERTICAL'
    c.data.sensor_height = 24.0
    return c


def cam_pitch(loc, yaw_deg, pitch_deg, lens):
    """yaw 0 looks down +Y, positive yaw turns towards -X (left); pitch negative looks down."""
    a, p = math.radians(yaw_deg), math.radians(pitch_deg)
    d = Vector((-math.sin(a) * math.cos(p), math.cos(a) * math.cos(p), math.sin(p)))
    return cam(loc, Vector(loc) + d * 10, lens)


def px(p):
    sc = bpy.context.scene
    bpy.context.view_layer.update()
    v = world_to_camera_view(sc, sc.camera, Vector(p))
    return v.x * W, (1 - v.y) * H, v.z


def load(path):
    return np.asarray(Image.open(path).convert("RGB")).astype(np.float32) / 255.0


def blob(img, xy, rx, ry, col, strength, mode="screen", angle=0.0):
    """Soft elliptical glow/dust painted in screen space."""
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    dx, dy = xx - xy[0], yy - xy[1]
    if angle:
        c, s = math.cos(angle), math.sin(angle)
        dx, dy = dx * c + dy * s, -dx * s + dy * c
    a = np.exp(-((dx / rx) ** 2 + (dy / ry) ** 2))[..., None] * strength
    c3 = np.array([int(col[i:i + 2], 16) / 255 for i in (1, 3, 5)], np.float32)
    if mode == "screen":
        return 1 - (1 - img) * (1 - np.clip(a * c3, 0, 1))
    a = np.clip(a, 0, 1)
    return img * (1 - a) + c3 * a


def finish(path, img=None, bars=1.0, name=None):
    """Letterbox + save. bars: 1 = full 2.39:1 bars, 0 = open (the play view)."""
    if img is None:
        img = load(path)
    img = np.clip(img, 4 / 255, 250 / 255)
    if not gf.SMALL and name:
        Image.fromarray((img * 255 + 0.5).astype(np.uint8)).save(f"{gf.SCR}/{name}_nobars.jpg", quality=92)
    b = int(round(BAR * bars))
    if b > 0:
        img = img.copy()
        img[:b] = 6 / 255
        img[H - b:] = 6 / 255
    out = Image.fromarray((img * 255 + 0.5).astype(np.uint8))
    out.save(path, quality=90, subsampling=0)
    g = np.asarray(out.convert("L"))[b:H - b if b else H]
    print(f"[panel] {path}: mean {g.mean():.1f} crushed {100 * (g <= 0).mean():.2f}% clipped {100 * (g >= 255).mean():.2f}%", flush=True)


def stars(seed=5, n=420, gain=1.0):
    rnd = np.random.RandomState(seed)
    img = np.zeros((H, W, 3), np.float32)
    xs, ys = rnd.randint(0, W, n), rnd.randint(0, H, n)
    br = rnd.rand(n) ** 5
    tint = np.stack([0.9 + 0.1 * rnd.rand(n), 0.9 + 0.08 * rnd.rand(n), 0.92 + 0.08 * rnd.rand(n)], 1)
    img[ys, xs] = (0.10 + 0.9 * br)[:, None] * tint
    big = np.asarray(Image.fromarray((img * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.7))).astype(np.float32) / 255
    return np.clip((img * 0.6 + big * 1.6) * gain, 0, 1)


def ground_light(strength=3.0, sky=0.85, clouds=0.6):
    gf.dusk_sky(SUN, strength=sky, clouds=clouds)
    gf.sun_lamp(SUN, strength, "#ffb070", angle=3.0)


def quay(aerial=False, heaps=HEAPS, seed=3):
    bench = gf.harbour(aerial=aerial)
    gf.trash(heaps if aerial else [(x, y, r, max(4, n // 2)) for (x, y, r, n) in heaps], seed=seed)
    if not aerial:
        kit_heaps(heaps, per=1.7)
    return bench


_KIT = {}
CLEAR = []          # (x, y, r): keep the kit's junk off these spots (the can and its clean patch)
def kit_heaps(heaps, seed=2, per=1.0):
    """The game's own junk models (monitor, PC case, keyboard, crates, boxes, bottles, cans, tarp) dropped on the heaps."""
    if _KIT.get("scene") != bpy.context.scene.as_pointer() or "objs" not in _KIT:
        _KIT["scene"] = bpy.context.scene.as_pointer()
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=gf.REPO + "/art/models/junk/junk_kit.glb")
        new = [o for o in set(bpy.data.objects) - before]
        m, nt = new_mat("junk_kit")
        tex = nt.node('ShaderNodeTexImage')
        tex.image = bpy.data.images.load(gf.REPO + "/art/models/junk/junk_kit_albedo.png")
        gf.pbr(nt, **{'Base Color': tex.outputs[0], 'Roughness': 0.6})
        src = []
        for o in new:
            if o.type == 'MESH' and o.name.endswith("lod0"):
                o.data.materials.clear(); o.data.materials.append(m)
                o.hide_render = True
                src.append(o)
            elif o.type == 'MESH':
                o.hide_render = True
        _KIT["objs"] = sorted(src, key=lambda o: o.name)
    src = {o.name.replace("_lod0", ""): o for o in _KIT["objs"]}
    rnd = random.Random(seed)
    bag = ["crt_monitor"] * 4 + ["pc_case"] * 3 + ["keyboard"] * 2 + ["box_open"] * 4 + ["box_crushed"] * 4 + ["crate_parts"] * 3 + \
          ["bottle_pet"] * 4 + ["can_crushed"] * 3 + ["paper_pile"] * 3 + ["ewaste_pile"] * 3 + ["tarp_heap"] * 1
    for (hx, hy, R, n) in heaps:
        for i in range(int(n * per)):
            k = rnd.choice(bag)
            if k not in src:
                continue
            r = abs(rnd.gauss(0, R * 0.5)); a = rnd.random() * 6.28
            if any(math.hypot(hx + math.cos(a) * r - cx, hy + math.sin(a) * r - cy) < cr for cx, cy, cr in CLEAR):
                continue
            o = src[k].copy()
            bpy.context.scene.collection.objects.link(o)
            o.hide_render = False
            o.parent = None
            big = k in ("crt_monitor", "pc_case", "box_open", "crate_parts", "tarp_heap", "ewaste_pile")
            o.location = (hx + math.cos(a) * r, hy + math.sin(a) * r, (0.12 * rnd.random() if r < R * 0.3 and not big else 0.0) - 0.015)
            o.rotation_euler = (rnd.uniform(-0.12, 0.12), rnd.uniform(-0.12, 0.12), rnd.random() * 6.28)
            o.scale = (rnd.uniform(1.0, 1.35),) * 3


def rail_and_piles():
    """Rusted railing and pilings on the water side (the left edge of the ground shots)."""
    b = Batch()
    rust, wood = mat("#8a4a2a", 0.7), mat("#4a3c30", 0.85)
    for y0 in (11.0, 26.0):
        for i in range(4):
            b.cyl(rust, 0.035, 1.05, (0.45, y0 + i * 1.6, 0.52), (0.06 * (i % 2), 0, 0), seg=6)
        for z in (0.55, 1.0):
            b.cyl(rust, 0.03, 4.9, (0.45, y0 + 2.4, z), (math.pi / 2, 0, 0), seg=6)
    rnd = random.Random(11)
    for i in range(14):
        b.cyl(wood, 0.17, 3.0, (-1.2 - rnd.random() * 3.5, 2 + i * 4.2 + rnd.random() * 2, -0.3 + rnd.random() * 0.5), (rnd.uniform(-.08, .08), rnd.uniform(-.08, .08), 0), seg=8)
    b.finish("rail")


def amber_column(loc, h=7.0):
    """S10: the ONE guide. A thin, soft amber light column at the workbench; no ring."""
    m, nt = new_mat("amber_col")
    g = nt.node('ShaderNodeSeparateXYZ', None, {0: nt.coord('Generated')}).outputs[2]
    lw = nt.node('ShaderNodeLayerWeight', None, {'Blend': 0.5}).outputs['Facing']
    core = nt.math('POWER', nt.math('SUBTRACT', 1.0, lw, clamp=True), 2.0)
    fall = nt.math('POWER', nt.math('SUBTRACT', 1.0, g, clamp=True), 1.6)
    e = nt.node('ShaderNodeEmission', None, {'Color': hexc("#ffb342"), 'Strength': 9.0})
    t = nt.node('ShaderNodeBsdfTransparent')
    mx = nt.node('ShaderNodeMixShader', None, {0: nt.math('MULTIPLY', nt.math('MULTIPLY', core, fall), 0.85)})
    nt.t.links.new(t.outputs[0], mx.inputs[1]); nt.t.links.new(e.outputs[0], mx.inputs[2])
    o = nt.node('ShaderNodeOutputMaterial'); nt.t.links.new(mx.outputs[0], o.inputs[0])
    b = Batch()
    b.cyl(m, 0.16, h, (loc[0], loc[1], loc[2] + h / 2), seg=16)
    for ob in b.finish("guide_col"):
        ob.visible_shadow = False; ob["no_depth"] = True
    gf.point((loc[0], loc[1], loc[2] + 0.5), "#ffb342", 160, 0.2)


def scoop_beam(p0, p1, r0=0.02, r1=0.06):
    m, nt = new_mat("beam")
    lw = nt.node('ShaderNodeLayerWeight', None, {'Blend': 0.5}).outputs['Facing']
    core = nt.math('POWER', nt.math('SUBTRACT', 1.0, lw, clamp=True), 1.5)
    e = nt.node('ShaderNodeEmission', None, {'Color': hexc("#3fd6e6"), 'Strength': 1.1})
    t = nt.node('ShaderNodeBsdfTransparent')
    mx = nt.node('ShaderNodeMixShader', None, {0: nt.math('MULTIPLY', core, 0.8)})
    nt.t.links.new(t.outputs[0], mx.inputs[1]); nt.t.links.new(e.outputs[0], mx.inputs[2])
    o = nt.node('ShaderNodeOutputMaterial'); nt.t.links.new(mx.outputs[0], o.inputs[0])
    p0, p1 = Vector(p0), Vector(p1)
    d = p1 - p0
    b = Batch()
    b.cyl(m, r0, d.length, (p0 + p1) / 2, d.to_track_quat('Z', 'Y').to_euler(), r2=r1, seg=14)
    for ob in b.finish("beam"):
        ob.visible_shadow = False; ob["no_depth"] = True
    gf.point(p1 + Vector((0, 0, 0.05)), "#3fd6e6", 3.0, 0.08)


def clean_patch(at, size=(0.8, 0.9)):
    """S9: the clean cell. Darker, wetter asphalt that mirrors the sky, with a crisp edge."""
    bpy.ops.mesh.primitive_plane_add(size=1.0, location=(at[0], at[1], 0.007))
    o = bpy.context.object; o.scale = (size[0], size[1], 1); o.rotation_euler = (0, 0, 0.12)
    o.data.materials.append(gf.asphalt_mat(clean=True))


def grime(at, r=3.2):
    """A matt, paler film of dirt and paper scraps round the spot, so the clean patch has something to be cleaner than."""
    m, nt = new_mat("grime")
    g = nt.node('ShaderNodeNewGeometry').outputs['Position']
    n = nt.noise(g, scale=1.6, detail=5.0, rough=0.65)
    d = nt.vmath('DISTANCE', g, (at[0], at[1], 0.0), out=1)
    a = nt.math('MULTIPLY', nt.ramp(n, [(0.3, 0.55), (0.6, 1.0)]), nt.ramp(nt.math('DIVIDE', d, r), [(0.55, 1.0), (1.0, 0.0)]))
    col = nt.mix(nt.noise(g, scale=7.0, detail=3.0), hexc("#5f5247"), hexc("#7a6b5c"))
    gf.pbr(nt, **{'Base Color': col, 'Roughness': 0.92, 'Alpha': a})
    bpy.ops.mesh.primitive_plane_add(size=1.0, location=(at[0], at[1], 0.004))
    o = bpy.context.object; o.scale = (r * 2, r * 2, 1); o.data.materials.append(m)
    o.visible_shadow = False
    rnd = random.Random(4)
    b = Batch(); pm = [mat("#b8a98c", 0.85), mat("#a8906f", 0.85), mat("#8a7d6c", 0.85)]
    for (ca, cr, n) in ((0.6, 1.5, 7), (2.3, 2.1, 6), (3.9, 1.3, 5), (5.2, 2.4, 6)):      # a few loose clusters, not a carpet
        cx, cy = at[0] + math.cos(ca) * cr, at[1] + math.sin(ca) * cr
        for i in range(n):
            s_ = rnd.uniform(0.05, 0.2)
            b.box(rnd.choice(pm), (s_, s_ * rnd.uniform(0.35, 0.9), 0.006), (cx + rnd.gauss(0, 0.3), cy + rnd.gauss(0, 0.3), 0.01), (0, 0, rnd.random() * 3))
    b.finish("scraps")


def crushed_can(loc, yaw=0.4, lying=True):
    b = Batch()
    red, steel = mat("#a83a2c", 0.35, 0.5), mat("#b9b3a6", 0.3, 0.8)
    rot = (math.pi / 2 if lying else 0.3, 0.15, yaw)
    R = Euler(rot).to_matrix()
    b.cyl(red, 0.033, 0.105, loc, rot, r2=0.029, seg=10)
    b.cyl(steel, 0.031, 0.006, Vector(loc) + R @ Vector((0, 0, 0.055)), rot, seg=10)
    b.cyl(steel, 0.027, 0.006, Vector(loc) + R @ Vector((0, 0, -0.055)), rot, seg=10)
    b.finish("can")


def gull(loc, yaw=0.0, span=0.9):
    """A gull lifting off: body and two raised, swept wings. Blocking only."""
    m = mat("#cfc9bd", 0.7); dk = mat("#4a4644", 0.7)
    R = Euler((0, 0, yaw)).to_matrix()
    bm = bmesh.new()
    def tri(pts):
        bm.faces.new([bm.verts.new(Vector(loc) + R @ Vector(p)) for p in pts])
    h = span / 2
    for s_ in (-1, 1):
        tri([(0, 0.07, 0.02), (0, -0.07, 0.02), (s_ * h * 0.55, -0.02, 0.2), (s_ * h * 0.55, 0.08, 0.2)])
        tri([(s_ * h * 0.55, 0.08, 0.2), (s_ * h * 0.55, -0.02, 0.2), (s_ * h, -0.12, 0.26)])
    me = bpy.data.meshes.new("gullw"); bm.to_mesh(me); bm.free(); me.materials.append(m)
    o = bpy.data.objects.new("gullw", me); bpy.context.scene.collection.objects.link(o)
    b = Batch()
    b.ball(m, (0.05, 0.15, 0.05), loc, (0.15, 0, yaw))
    b.ball(dk, (0.025, 0.04, 0.025), Vector(loc) + R @ Vector((0, 0.17, 0.03)))
    b.finish("gull")


# ------------------------------------------------------------------ S1
def s01():
    img = stars(gain=0.30)
    path = f"{gf.SCR}/s01_black_small.jpg" if gf.SMALL else f"{gf.OUT}/s01_black.jpg"
    finish(path, img, name="s01_black")


# ------------------------------------------------------------------ S2 LIMB, 135 mm
def s02():
    sc = gf.reset()
    gf.flat_sky("#0a0c10", 0.02)
    R, D = 2000.0, 6000.0
    lim = math.degrees(math.asin(R / D))                    # 19.47 deg
    def ray(az, el):
        a, e = math.radians(az), math.radians(el)
        return Vector((math.sin(a) * math.cos(e), math.cos(a) * math.cos(e), math.sin(e)))
    C = Vector((0, -D, 0))
    # a thin lit crescent: the key comes from 15 deg "over" the limb (cheated; the visible sun sits on the limb)
    key = ray(-14, lim + 15)
    gf.planet(R, key, atmo=1.0)
    gf.sun_lamp(key, 3.6, "#ffe6c8", angle=0.6)
    gf.sun_lamp(-key, 0.1, "#7f8ea6", angle=90)            # night side: dark but readable
    sun_p = C + ray(-2.9, lim + 0.30) * 50000
    cam(C, C + ray(0.0, lim + 0.5) * 100, 135.0)
    # the ark: small and dark against the planet, low in the right third, drifting left
    gf.ark(C + ray(3.6, lim - 0.42) * 2500, (math.radians(10), math.radians(-6), math.radians(76)), 1.0)
    path = gf.render("s02_limb", bloom=0.5, bloom_thr=0.7, vignette=0.12)
    img = load(path)
    st = stars(seed=9, n=260, gain=0.55)
    dark = (img.max(axis=2) < 0.03)[..., None] & (np.mgrid[0:H, 0:W][0] < px(C + ray(0, lim) * 5000)[1] + H * 0.02)[..., None]
    img = np.where(dark, np.maximum(img, st), img)
    x, y, _ = px(sun_p)
    img = blob(img, (x, y), W / 26, W / 26, "#ffc890", 0.5)
    img = blob(img, (x, y), W / 6.5, W / 70, "#ffb070", 0.35)     # along the limb
    img = blob(img, (x, y), W / 170, W / 170, "#fff4e2", 1.3)
    finish(path, img, name="s02_limb")


# ------------------------------------------------------------------ S3 KEEL, 28 mm
def s03(v="a"):
    sc = gf.reset()
    gf.flat_sky("#0a0c10", 0.02)
    R, alt = 6000.0, 110.0
    key = Vector((-0.80, 0.42, 0.36))
    gf.planet(R, key, atmo=0.9, k=5.0)
    for o in list(bpy.data.objects):
        if o.type == 'MESH' and o.parent is None:
            o.location = (0, 0, -(R + alt))
    gf.sun_lamp(key, 3.6, "#ffe6c8", angle=0.6)
    gf.sun_lamp(Vector((0.1, 0.2, -1.0)), 1.6, "#e0a878", angle=60)        # the planet's warm light from below
    gf.ark((0, 0, 0), (0, 0, 0), 1.0)
    # clamp rack under the keel
    b = Batch(); g = mat("#2b2d30", 0.5, 0.4); s = mat("#8a8780", 0.5, 0.6)
    py = 4.0
    b.box(g, (2.4, 2.4, 0.6), (0, py, -7.8))
    ang = 0.0 if v == "a" else 0.9
    for sx in (-1, 1):
        b.box(s, (0.22, 0.5, 1.1), (sx * (0.95 + 0.45 * math.sin(ang)), py, -8.5 + 0.2 * math.sin(ang)), (0, sx * ang, 0))
    b.finish("clamp")
    drop = 0.0 if v == "a" else 9.0
    gf.pod((0.03 * drop, py + 0.10 * drop, -8.1 - 2.75 - drop), (math.radians(0.6 * drop), math.radians(-0.9 * drop), math.radians(25 + 2 * drop)), legs=False)
    c = (3.4, -16.0, -9.9)
    if v == "a":
        cam_pitch(c, 8.0, -3.5, 28.0)
    else:
        cam_pitch(c, 7.0, -19.0, 28.0)
    path = gf.render(f"s03_keel_{v}", bloom=0.3, vignette=0.15)
    img = load(path)
    dp = f"{gf.SCR}/s03_{v}_sky.png"
    gf._depth_pass(dp, 1e7)                                   # white = open space
    sky = (np.asarray(Image.open(dp).convert("L")) > 128)[..., None]
    lum = (img * np.array([0.3, 0.59, 0.11], np.float32)).sum(axis=2, keepdims=True)
    img = img * 0.62 + lum * np.array([0.37, 0.38, 0.40], np.float32)      # space stays cool and nearly colourless
    img = np.where(sky, np.maximum(img, stars(seed=14 if v == "a" else 15, n=240, gain=0.5)), img)
    finish(path, img, name=f"s03_keel_{v}")


# ------------------------------------------------------------------ S4 DESCENT, 24 mm
def coast_ground(at=(0, 0)):
    m, nt = new_mat("coast")
    co = nt.node('ShaderNodeNewGeometry').outputs['Position']
    sep = nt.node('ShaderNodeSeparateXYZ', None, {0: co})
    n1 = nt.noise(co, scale=0.00016, detail=8.0, rough=0.6)
    f = nt.math('ADD', nt.math('ADD', nt.math('MULTIPLY', nt.math('SUBTRACT', sep.outputs[0], at[0]), 0.00011), 0.5), nt.math('MULTIPLY', nt.math('SUBTRACT', n1, 0.5), 0.55))
    land = nt.ramp(f, [(0.495, 0.0), (0.505, 1.0)])
    shore = nt.ramp(f, [(0.5, 1.0), (0.56, 0.0)])
    lc = nt.ramp(nt.noise(co, scale=0.0007, detail=6.0, rough=0.7), [(0.3, hexc("#4e463f")), (0.5, hexc("#7a6248")), (0.72, hexc("#96784e"))])
    v = nt.node('ShaderNodeTexVoronoi', {'feature': 'F1'}, {'Vector': co, 'Scale': 0.0022})
    towns = nt.math('MULTIPLY', nt.ramp(v.outputs['Distance'], [(0.0, 1.0), (0.45, 0.0)]), shore)
    lc = nt.mix(nt.math('MULTIPLY', towns, 0.9), lc, hexc("#8a7d74"))
    col = nt.mix(land, hexc("#33414e"), lc)
    gf.pbr(nt, **{'Base Color': col, 'Roughness': nt.math('ADD', nt.math('MULTIPLY', land, 0.3), 0.6)})
    bpy.ops.mesh.primitive_plane_add(size=1.0, location=(0, 0, 0))
    o = bpy.context.object; o.scale = (400000, 400000, 1); o.data.materials.append(m)


def cloud_deck(z0, gap_xy, gap_r, layers=13, dz=28.0, cover=0.5):
    """Stacked alpha sheets: the threshold rises with height, so each puff reads as a dome."""
    for i in range(layers):
        m, nt = new_mat(f"cloud{i}")
        g = nt.node('ShaderNodeNewGeometry').outputs['Position']
        xy = nt.node('ShaderNodeVectorMath', {'operation': 'MULTIPLY'}, {0: g, 1: (1, 1, 0)}).outputs[0]
        n = nt.noise(xy, scale=0.00075, detail=6.0, rough=0.58)
        dist = nt.vmath('DISTANCE', xy, (gap_xy[0], gap_xy[1], 0), out=1)
        hole = nt.ramp(nt.math('DIVIDE', dist, gap_r * 2), [(0.32, 0.0), (0.75, 1.0)])
        thr = (1 - cover) + 0.0095 * i
        a = nt.math('MULTIPLY', nt.ramp(n, [(thr, 0.0), (thr + 0.05, 0.9)]), hole)
        t = 1 - i / (layers - 1)
        c = tuple(v * (0.55 + 0.45 * (1 - t)) for v in hexc("#dcdad6")[:3]) + (1,)
        gf.pbr(nt, **{'Base Color': c, 'Roughness': 1.0, 'Alpha': a, 'Subsurface Weight': 0.0})
        bpy.ops.mesh.primitive_plane_add(size=1.0, location=(0, 0, z0 + i * dz))
        o = bpy.context.object; o.scale = (160000, 160000, 1); o.data.materials.append(m)
        o.visible_shadow = False


def s04(v="b"):
    sc = gf.reset()
    sc.cycles.transparent_max_bounces = 24
    sd = gf.sun_dir(38, 14)
    gf.dusk_sky(sd, strength=1.0, clouds=0.0)
    gf.sun_lamp(sd, 3.2, "#ffe0c0", angle=2.0)
    P = Vector((0, 0, 7200.0))
    vel = Vector((0.30, 0.52, -0.80)).normalized()           # falling forward and down, shield first
    rot = (-vel).to_track_quat('Z', 'Y').to_euler()
    heat = 0.55 if v == "a" else 1.0
    gf.pod(P, rot, legs=False, heat=heat)
    # thin grey smoke trail, up and behind
    m, nt = new_mat("smoke")
    n = nt.noise(nt.coord('Object'), scale=0.6, detail=4.0)
    gz = nt.node('ShaderNodeSeparateXYZ', None, {0: nt.coord('Generated')}).outputs[2]
    a = nt.math('MULTIPLY', nt.math('MULTIPLY', nt.ramp(n, [(0.3, 0.25), (0.7, 0.8)]), nt.math('SUBTRACT', 1.0, gz, clamp=True)), 0.32)
    gf.pbr(nt, **{'Base Color': hexc("#8f8a84"), 'Roughness': 1.0, 'Alpha': a})
    b = Batch()
    L = 60.0
    b.cyl(m, 0.55, L, P - vel * (L / 2 + 2.6), rot, r2=1.7, seg=14)
    for ob in b.finish("trail"):
        ob.visible_shadow = False
    side = vel.cross(Vector((0, 0, 1))).normalized()
    ang = math.radians(-3 if v == "a" else 3)                # the 6 deg drift around the pod
    offs = (-side * 12.5 - vel * 2.0 + Vector((0, 0, 4.2)))
    offs = Matrix.Rotation(ang, 3, 'Z') @ offs
    aim = P + Vector((vel.x, vel.y, 0)) * 4.0 + Vector((0, 0, -1.4))
    c = cam(P + offs, aim, 24.0)
    bpy.context.view_layer.update()
    # the gap opens where the lens looks: right of centre, low in the frame
    ray = c.matrix_world.to_3x3() @ Vector((0.17 * 24 * 16 / 9 / 24.0, -0.14 * 24 / 24.0, -1.0))
    hit = c.location + ray * (c.location.z / -ray.z)
    deck = c.location + ray * ((c.location.z - (P.z - 700.0)) / -ray.z)
    cloud_deck(P.z - 900.0, (deck.x, deck.y), 620.0 if v == "b" else 150.0, cover=0.56 if v == "b" else 0.62)
    coast_ground((hit.x, hit.y))
    path = gf.render(f"s04_descent_{v}", haze=0.8, haze_scale=7500.0, haze_col="#b9a898", bloom=0.5, bloom_thr=0.72, vignette=0.2)
    img = load(path)
    x, y, _ = px(P + vel * 1.6)
    img = blob(img, (x, y), W / 9, W / 13, "#ff8a3c", 0.30 * heat)
    finish(path, img, name=f"s04_descent_{v}")


# ------------------------------------------------------------------ S5 HARBOUR, 50 mm
def s05():
    sc = gf.reset()
    ground_light(clouds=0.22)
    rnd = random.Random(21)
    heaps = []
    for y in range(-150, 330, 9):
        x0 = gf.coast_x(y)
        heaps.append((x0 + rnd.uniform(2.5, 12), y + rnd.uniform(-3, 3), rnd.uniform(2.2, 4.6), 7))
        if rnd.random() < 0.6:
            heaps.append((x0 + rnd.uniform(16, 22), y + rnd.uniform(-3, 3), rnd.uniform(1.8, 3.4), 5))
    heaps = [h for h in heaps if math.hypot(h[0] - POD[0], h[1] - POD[1]) > 9]
    quay(aerial=True, heaps=heaps)
    # the town thins out inland: plain far blocks, so the land behind the quay rows is not a bare plain
    b = Batch(); walls = [mat(c, 0.85) for c in ("#5e443c", "#55403a", "#4a3b39", "#75645c", "#6a5a50")]
    roof = mat("#3b3634", 0.7)
    for i in range(1100):
        dx = rnd.uniform(165, 1000); y = rnd.uniform(-250, 690)
        if rnd.random() > (1 - (dx - 165) / 835) ** 1.6 * 0.9:
            continue
        x = gf.coast_x(min(y, 520)) + dx
        w, d, hh = rnd.uniform(9, 20), rnd.uniform(9, 16), rnd.uniform(5, 14)
        yaw = rnd.choice((0.0, 0.2, -0.15, 0.5))
        b.box(rnd.choice(walls), (w, d, hh), (x, y, hh / 2), (0, 0, yaw))
        b.roof(roof, w + 0.6, d + 0.6, 2.2, (x, y, hh + 1.1), yaw)
    b.finish("far_town")
    h = 30.0
    gf.pod((POD[0], POD[1], h), (0.05, 0.03, 0.6), chute=True, thrust=1.0)
    # late in the descending push (it starts 120 m up and 200 m out): low enough to hold the horizon band,
    # looking up the coast so the far quay and its cranes stand against the light
    cam_pitch((-70.0, -190.0, 70.0), -11.0, -8.5, 50.0)
    path = gf.render("s05_harbour", haze=0.68, haze_scale=640.0, bloom=0.4, vignette=0.18)
    img = load(path)
    x, y, _ = px((POD[0], POD[1], h - 0.6))
    img = blob(img, (x, y + 3), W / 110, W / 80, "#ffb070", 0.8)
    img = blob(img, (x, y + 1), W / 320, W / 260, "#fff0d8", 1.0)
    finish(path, img, name="s05_harbour")


# ------------------------------------------------------------------ S6 TOUCHDOWN, 40 mm
def s06():
    sc = gf.reset()
    ground_light()
    CLEAR[:] = [(POD[0], POD[1], 3.0)]
    quay()
    rail_and_piles()
    gf.pod(POD, (0, 0, 0))
    c = Vector((11.63, -10.6, 0.6))                              # 12 m from the pod, 0.6 m up
    # foreground heap with the gull lifting off it
    gf.trash([(11.5, -6.9, 0.7, 12)], seed=4)
    gull((7.6, -5.6, 1.75), yaw=2.0, span=0.85)
    aim = Vector((POD[0] - 0.9, POD[1] + 0.4, 1.3))
    cam(c, aim, 40.0)
    path = gf.render("s06_touchdown", haze=0.75, haze_scale=230.0, bloom=0.4, vignette=0.2)
    img = load(path)
    # warm grey dust rolling out low, and one thin steam wisp at a vent
    x, y, _ = px((POD[0], POD[1], 0.25))
    xl, _, _ = px((POD[0], POD[1] + 6.5, 0.2)); xr, _, _ = px((POD[0], POD[1] - 6.5, 0.2))
    half = abs(xr - xl) / 2
    img = blob(img, (x, y - H / 60), half * 0.75, H / 17, "#b0a092", 0.74, mode="mix")
    img = blob(img, (x - half * 0.62, y - H / 45), half * 0.36, H / 13, "#b8a898", 0.58, mode="mix")
    img = blob(img, (x + half * 0.66, y - H / 50), half * 0.34, H / 15, "#b8a898", 0.55, mode="mix")
    img = blob(img, (x - half * 1.15, y - H / 90), half * 0.3, H / 24, "#b8a898", 0.4, mode="mix")
    img = blob(img, (x + half * 1.2, y - H / 90), half * 0.3, H / 26, "#b8a898", 0.38, mode="mix")
    img = blob(img, (x + half * 0.2, y - H / 16), half * 0.3, H / 12, "#a8988a", 0.34, mode="mix")
    sx, sy, _ = px((POD[0] + 0.9, POD[1] - 1.0, 2.3))
    img = blob(img, (sx + 8, sy - 26), W / 120, H / 16, "#d8cfc4", 0.30, mode="mix", angle=0.25)
    finish(path, img, name="s06_touchdown")


# ------------------------------------------------------------------ S7 EYES, 65 mm
def s07(v="b"):
    sc = gf.reset()
    gf.flat_sky("#20242a", 0.012)
    g = mat("#2b2d30", 0.55, 0.2); g2 = mat("#3a3c40", 0.6, 0.2); strap = mat("#4a4034", 0.8); steel = mat("#8a8780", 0.4, 0.7)
    b = Batch()
    b.box(g, (2.6, 0.1, 2.6), (0, -0.85, 1.2))               # back wall
    b.box(g, (0.1, 4.0, 2.6), (-1.3, 0.8, 1.2)); b.box(g, (0.1, 4.0, 2.6), (1.3, 0.8, 1.2))
    b.box(g, (2.6, 4.0, 0.1), (0, 0.8, -0.08)); b.box(g, (2.6, 4.0, 0.1), (0, 0.8, 2.3))
    for x in (-0.95, 0.95):                                    # wall ribs
        b.box(g2, (0.12, 0.14, 2.4), (x, -0.76, 1.2))
    for z in (0.35, 1.75):
        b.box(g2, (2.5, 0.12, 0.1), (0, -0.76, z))
    b.box(g2, (1.15, 0.16, 1.5), (0, -0.7, 0.8))              # seat back
    b.box(g2, (1.15, 0.7, 0.12), (0, -0.38, 0.0))
    for sx in (-1, 1):                                         # harness: two shoulder straps and buckles
        b.box(strap, (0.085, 0.03, 1.0), (sx * 0.235, 0.26, 0.42), (math.radians(-9), math.radians(sx * 13), 0))
        b.box(strap, (0.085, 0.62, 0.03), (sx * 0.34, -0.26, 1.02), (math.radians(28), 0, math.radians(sx * 6)))
        b.box(steel, (0.11, 0.035, 0.07), (sx * 0.2, 0.3, 0.42), (math.radians(-9), 0, 0))
    b.box(strap, (0.62, 0.03, 0.075), (0, 0.33, 0.2))
    # the hatch (right of frame): a thin warm line of daylight at its seam
    seam = emit_mat("#ffc98a", 12.0, "seam")
    b.box(seam, (0.006, 0.02, 1.25), (0.72, -0.79, 1.1)); b.box(seam, (0.5, 0.02, 0.006), (0.97, -0.79, 1.72))
    b.finish("cabin")
    gf.point((0.9, -0.55, 1.2), "#ffc98a", 1.6, 0.05)
    fill = gf.point((-0.6, 2.6, 2.0), "#7f8ea6", 45.0, 0.8)
    fill.data.specular_factor = 0.0             # faint cool fill so the cabin's shapes read
    on = v == "b"
    gf.lumi((0, 0, 0.06), 0.0, glow=False, eyes=0.75 if on else 0.0, lights=0.0)
    if on:
        spill = gf.point((0, 0.42, 0.98), "#3fd6e6", 0.55, 0.12)
        spill.visible_camera = False                           # Cycles draws point lights as spheres: keep it out of the frame
        spill.visible_glossy = False
    cam((0.0, 4.0, 1.0), (0.0, 0.0, 0.93), 65.0)
    path = gf.render(f"s07_eyes_{v}", bloom=0.3, bloom_thr=0.75, vignette=0.3, lift=7)
    finish(path, name=f"s07_eyes_{v}")


# ------------------------------------------------------------------ S8 FIRST LOOK, 24 mm
LUMI8 = (6.0, 6.0, 0.06)

def s08(v="b"):
    sc = gf.reset()
    ground_light()
    CLEAR[:] = [(LUMI8[0], LUMI8[1], 1.2)]
    bench = quay()
    rail_and_piles()
    gf.lumi(LUMI8, 0.0)
    if v == "a":       # over the shoulder: 1.5 m behind, 0.9 m above
        cam((LUMI8[0] + 0.5, LUMI8[1] - 1.6, 0.9 + 1.0), (LUMI8[0] - 0.55, LUMI8[1] + 6.0, 0.95), 24.0)
    else:              # top of the crane: Lumi in the lower third, horizon in the upper third
        gf.pod(POD, (0, 0, 0), hatch_open=True)
        c = Vector((LUMI8[0] + 0.3, LUMI8[1] - 8.0, 5.2))
        cam_pitch(c, 3.0, -13.0, 24.0)
    path = gf.render(f"s08_first_look_{v}", haze=0.8, haze_scale=210.0, bloom=0.4, vignette=0.2)
    finish(path, name=f"s08_first_look_{v}")


# ------------------------------------------------------------------ S9 FIRST STEPS, 35 mm
def s09(v="b"):
    sc = gf.reset()
    ground_light()
    CLEAR[:] = [(6.4, 12.0, 1.5), (8.4, 11.8, 2.2)]
    quay()
    rail_and_piles()
    can = Vector((6.4, 12.2, 0.0))
    ly = can.y - (1.9 if v == "a" else 0.62)
    gf.lumi((can.x, ly, 0.06), 0.0)
    if v == "a":
        crushed_can((can.x, can.y, 0.034))
    else:
        crushed_can((can.x, can.y - 0.12, 0.36), yaw=0.9, lying=False)
        scoop_beam((can.x, ly + 0.3, 0.52), (can.x, can.y - 0.12, 0.33))
        # the clean patch: darker, wetter asphalt with a crisp edge
        clean_patch((can.x, can.y))
    # grime and small litter round the can, so the patch has something to be cleaner than
    kit_heaps([(can.x - 1.9, can.y + 1.9, 0.6, 6)], seed=5)
    grime((can.x, can.y))
    if v == "a":
        cam((can.x + 4.2, can.y - 0.9, 0.35), (can.x, can.y - 0.9, 0.68), 35.0)
    else:              # slowed, a little closer, tilted 6 deg down onto the patch
        cam((can.x + 3.6, can.y - 0.2, 0.42), (can.x, can.y - 0.2, 0.52), 35.0)
    path = gf.render(f"s09_first_steps_{v}", haze=0.7, haze_scale=200.0, bloom=0.45, bloom_thr=0.75, vignette=0.22)
    finish(path, name=f"s09_first_steps_{v}")


# ------------------------------------------------------------------ S10 HAND-OFF (play camera: fov 70, 6.2 m, pitch -0.32)
def s10(v="b"):
    sc = gf.reset()
    ground_light()
    CLEAR[:] = [(6.4, 12.0, 1.5)]
    bench = quay()
    rail_and_piles()
    L = Vector((6.4, 12.6, 0.06))
    # Lumi faces the workbench
    d = Vector((BENCH[0] - L.x, BENCH[1] - L.y, 0)).normalized()
    yaw = math.atan2(-d.x, d.y)
    gf.lumi(L, yaw)
    clean_patch((6.4, 12.2)); grime((6.4, 12.2))
    tgt = L + Vector((0, 0, 0.9))
    if v == "a":       # mid-glide: rising and swinging round from the side
        side = Vector((d.y, -d.x, 0))
        c = tgt - d * 2.6 + side * 2.4 + Vector((0, 0, 0.35))
        cam(c, tgt + d * 2.5, 12.0 / math.tan(math.radians(27)))
        bars = 0.6
    else:              # the game camera: SphereCam follow, distance 6.2, pitch -0.32 rad, fov 70
        amber_column((BENCH[0], BENCH[1] - 0.9, 0.18))
        p = 0.32
        c = tgt - d * (6.2 * math.cos(p)) + Vector((0, 0, 6.2 * math.sin(p)))
        cam(c, tgt, 12.0 / math.tan(math.radians(35)))
        bars = 0.0
    path = gf.render(f"s10_handoff_{v}", haze=0.8, haze_scale=210.0, bloom=0.4, vignette=0.18)
    finish(path, name=f"s10_handoff_{v}", bars=bars)


SHOTS = {"s01": [s01], "s02": [s02], "s03a": [lambda: s03("a")], "s03b": [lambda: s03("b")],
         "s04a": [lambda: s04("a")], "s04b": [lambda: s04("b")], "s05": [s05], "s06": [s06],
         "s07a": [lambda: s07("a")], "s07b": [lambda: s07("b")], "s08a": [lambda: s08("a")], "s08b": [lambda: s08("b")],
         "s09a": [lambda: s09("a")], "s09b": [lambda: s09("b")], "s10a": [lambda: s10("a")], "s10b": [lambda: s10("b")]}

if __name__ == "__main__":
    import time
    for k in (sys.argv[1:] or list(SHOTS)):
        t = time.time()
        for f in SHOTS[k]:
            f()
        print(f"[time] {k}: {time.time() - t:.0f} s", flush=True)
