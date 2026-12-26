"""Renders Greenfall's planet money: Glass, Salt, Ice and Ingots.

  python tools/render_currency.py <glass|salt|ice|ingots> <out.png> [px] [samples]

Needs the bpy 4.2 package (pip install bpy==4.2.*), or run it with Blender 4.2 or newer:
  blender -b -P tools/render_currency.py -- <the same arguments>

Same view as cube.png (isometric, front corner towards you), same key light from the
top, dark worn metal fittings and one small coloured light, on a transparent background.
"""
import bpy, bmesh, math, random, sys
from mathutils import Vector, Matrix

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
KIND, OUT = args[0], args[1]
PX = int(args[2]) if len(args) > 2 else 1254
SAMPLES = int(args[3]) if len(args) > 3 else 160
rng = random.Random(7)

bpy.ops.wm.read_factory_settings(use_empty=True)
S = bpy.context.scene


# --- materials ---------------------------------------------------------------------------
class Mat:
    def __init__(self, name):
        self.m = bpy.data.materials.new(name)
        self.m.use_nodes = True
        self.t = self.m.node_tree
        self.t.nodes.clear()
        self.out = self.n("ShaderNodeOutputMaterial")

    def n(self, kind, inputs=None, **props):
        node = self.t.nodes.new(kind)
        for k, v in props.items():
            setattr(node, k, v)
        for k, v in (inputs or {}).items():
            if hasattr(v, "is_output"):
                self.t.links.new(v, node.inputs[k])
            else:
                node.inputs[k].default_value = v
        return node

    def coord(self):
        return self.n("ShaderNodeTexCoord").outputs["Object"]

    def noise(self, scale, detail=6.0, rough=0.6):
        return self.n("ShaderNodeTexNoise", {"Vector": self.coord(), "Scale": scale, "Detail": detail, "Roughness": rough}).outputs["Fac"]

    def ramp(self, fac, *stops):
        r = self.n("ShaderNodeValToRGB", {"Fac": fac})
        while len(r.color_ramp.elements) < len(stops):
            r.color_ramp.elements.new(0.5)
        for e, (p, c) in zip(r.color_ramp.elements, stops):
            e.position = p
            e.color = c if len(c) == 4 else (*c, 1)
        return r.outputs["Color"]

    def math(self, op, a, b=0.0, clamp=False):
        return self.n("ShaderNodeMath", {0: a, 1: b}, operation=op, use_clamp=clamp).outputs[0]

    def edges(self, radius=0.02):
        """1 on the edges of a part, 0 on its faces."""
        bev = self.n("ShaderNodeBevel", {"Radius": radius}, samples=6).outputs[0]
        nor = self.n("ShaderNodeNewGeometry").outputs["Normal"]
        dot = self.n("ShaderNodeVectorMath", {0: bev, 1: nor}, operation="DOT_PRODUCT").outputs["Value"]
        return self.math("MULTIPLY", self.math("SUBTRACT", 1.0, dot), 6.0, True)

    def bump(self, height, strength=0.3, dist=0.02):
        return self.n("ShaderNodeBump", {"Height": height, "Strength": strength, "Distance": dist}).outputs[0]

    def mix(self, fac, a, b):
        n = self.n("ShaderNodeMix", {0: fac}, data_type="RGBA")
        for i, v in ((6, a), (7, b)):
            if hasattr(v, "is_output"):
                self.t.links.new(v, n.inputs[i])
            else:
                n.inputs[i].default_value = v if len(v) == 4 else (*v, 1)
        return n.outputs[2]

    def surface(self, shader):
        self.t.links.new(shader, self.out.inputs["Surface"])
        return self.m


def worn_metal(name, base, worn, rough=0.42, grain=0.25):
    m = Mat(name)
    blot = m.noise(3.2)
    fine = m.noise(34.0, 8.0, 0.7)
    wear = m.math("MULTIPLY", m.edges(0.022), m.ramp(m.noise(7.0), (0.36, (0, 0, 0)), (0.62, (1, 1, 1))), True)
    dark = m.mix(blot, tuple(c * 0.55 for c in base), tuple(min(1, c * 1.35) for c in base))
    col = m.mix(wear, dark, worn)
    r = m.math("ADD", rough - 0.14, m.math("MULTIPLY", fine, 0.3))
    return m.surface(m.n("ShaderNodeBsdfPrincipled", {
        "Base Color": col, "Metallic": 0.92, "Roughness": r, "Normal": m.bump(fine, grain, 0.012)}).outputs[0])


def light_mat(name, col, power):
    m = Mat(name)
    return m.surface(m.n("ShaderNodeEmission", {"Color": (*col, 1), "Strength": power}).outputs[0])


STEEL = worn_metal("steel", (0.085, 0.088, 0.098), (0.55, 0.53, 0.50))
DARK = worn_metal("dark", (0.03, 0.031, 0.036), (0.25, 0.23, 0.2), 0.5)
BRASS = worn_metal("brass", (0.30, 0.21, 0.12), (0.7, 0.55, 0.36), 0.36)


# --- geometry ----------------------------------------------------------------------------
def obj(name, bm, mat, bevel=0.0, seg=2, xf=None, smooth=False):
    me = bpy.data.meshes.new(name)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    S.collection.objects.link(o)
    o.data.materials.append(mat)
    if xf:
        o.matrix_world = xf
    if bevel:
        b = o.modifiers.new("b", "BEVEL")
        b.width, b.segments, b.limit_method, b.angle_limit = bevel, seg, "ANGLE", 0.6
    if smooth:
        for p in me.polygons:
            p.use_smooth = True
        me.set_sharp_from_angle(angle=0.6)
    return o


def box(size, at, mat, bevel=0.012, rot=None, name="box"):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    return obj(name, bm, mat, bevel, xf=Matrix.Translation(at) @ (rot or Matrix()))


def prism(pts, z0, z1, mat, bevel=0.01, xf=None, top=1.0, name="prism"):
    """A flat outline (x, y) pulled from z0 to z1; `top` scales its upper end."""
    bm = bmesh.new()
    a = [bm.verts.new((x, y, z0)) for x, y in pts]
    b = [bm.verts.new((x * top, y * top, z1)) for x, y in pts]
    bm.faces.new(a)
    bm.faces.new(b)
    for i in range(len(pts)):
        j = (i + 1) % len(pts)
        bm.faces.new((a[i], a[j], b[j], b[i]))
    return obj(name, bm, mat, bevel, xf=xf)


def ring(r0, r1, z0, z1, mat, bevel=0.012, n=96, a0=0.0, a1=math.tau):
    bm = bmesh.new()
    full = abs(a1 - a0 - math.tau) < 1e-4
    rows = []
    for i in range(n if full else n + 1):
        a = a0 + (a1 - a0) * i / n
        c, s = math.cos(a), math.sin(a)
        rows.append([bm.verts.new((c * r, s * r, z)) for r, z in ((r0, z0), (r1, z0), (r1, z1), (r0, z1))])
    for i in range(n):
        p, q = rows[i], rows[(i + 1) % len(rows)]
        for k in range(4):
            bm.faces.new((p[k], p[(k + 1) % 4], q[(k + 1) % 4], q[k]))
    if not full:
        bm.faces.new(rows[0])
        bm.faces.new(rows[-1])
    return obj("ring", bm, mat, bevel, smooth=True)


def facing(at, normal, up=Vector((0, 0, 1))):
    """A frame whose z points out along `normal`."""
    z = Vector(normal).normalized()
    x = up.cross(z)
    x = x.normalized() if x.length > 1e-3 else Vector((1, 0, 0))
    y = z.cross(x)
    return Matrix.Translation(at) @ Matrix((x, y, z)).transposed().to_4x4()


def ngon(n, r, turn=0.0):
    return [(math.cos(math.tau * i / n + turn) * r, math.sin(math.tau * i / n + turn) * r) for i in range(n)]


def bolt(at, normal, r=0.04, mat=None):
    f = facing(at, normal)
    prism(ngon(20, r * 1.35), -0.01, 0.012, DARK, 0.004, f)
    prism(ngon(6, r, rng.random()), 0.0, r * 0.75, mat or STEEL, 0.006, f)


def vents(at, normal, n, w, h, gap, up=Vector((0, 0, 1))):
    f = facing(at, normal, up)
    for i in range(n):
        x = (i - (n - 1) / 2) * gap
        box((w, h, 0.02), (0, 0, 0), DARK, 0.004).matrix_world = f @ Matrix.Translation((x, 0, 0.004)) @ Matrix.Rotation(-0.45, 4, "Z")


def greeble(at, normal, w, h, n, up=Vector((0, 0, 1)), mats=None):
    """Small machine parts packed on a patch w by h."""
    f = facing(at, normal, up)
    for _ in range(n):
        sx, sy = rng.uniform(0.03, 0.12), rng.uniform(0.03, 0.10)
        p = Matrix.Translation((rng.uniform(-w, w) / 2, rng.uniform(-h, h) / 2, 0.0))
        box((sx, sy, rng.uniform(0.02, 0.07)), (0, 0, 0), rng.choice(mats or [STEEL, DARK, DARK, BRASS]), 0.005).matrix_world = f @ p


# --- the four ----------------------------------------------------------------------------
def glass():
    """A long brick of melted amber glass, still warm inside, in a bolted steel cradle."""
    X, Y, Z = 1.12, 0.62, 0.56
    m = Mat("glass")
    wave = m.n("ShaderNodeTexNoise", {"Vector": m.coord(), "Scale": 1.7, "Detail": 1.5}).outputs["Fac"]
    nor = m.bump(wave, 0.22, 0.08)
    body = m.n("ShaderNodeBsdfPrincipled", {"Base Color": (1.0, 0.60, 0.20, 1), "Roughness": 0.05, "IOR": 1.5,
                                           "Transmission Weight": 1.0, "Normal": nor}).outputs[0]
    m.surface(body)
    vol = m.n("ShaderNodeVolumeAbsorption", {"Color": (1.0, 0.50, 0.12, 1), "Density": 0.55}).outputs[0]
    m.t.links.new(vol, m.out.inputs["Volume"])
    box((2 * X, 2 * Y, 2 * Z), (0, 0, 0), m.m, 0.09)
    # The pressed heart of the brick: diamond studs, lit from within, slag drifting through.
    r = Mat("heart")
    n1 = r.n("ShaderNodeTexNoise", {"Vector": r.n("ShaderNodeNewGeometry").outputs["Position"], "Scale": 1.5, "Detail": 7.0, "Roughness": 0.62, "Distortion": 1.6}).outputs["Fac"]
    heat = r.ramp(n1, (0.34, (0.03, 0.006, 0.001)), (0.46, (0.42, 0.07, 0.006)), (0.56, (1.0, 0.30, 0.03)), (0.66, (1.0, 0.72, 0.28)))
    glow = r.n("ShaderNodeEmission", {"Color": heat, "Strength": 2.0}).outputs[0]
    skin = r.n("ShaderNodeBsdfPrincipled", {"Base Color": (0.22, 0.09, 0.02, 1), "Roughness": 0.12}).outputs[0]
    r.surface(r.n("ShaderNodeMixShader", {0: 0.45, 1: skin, 2: glow}).outputs[0])
    hx, hy, hz, cell = 0.87, 0.40, 0.36, 0.145
    box((2 * hx, 2 * hy, 2 * hz), (0, 0, -0.02), r.m, 0.03, name="heart")
    for normal, up, w, h, off in (((0, -1, 0), (0, 0, 1), hx, hz, hy), ((1, 0, 0), (0, 0, 1), hy, hz, hx), ((0, 0, 1), (0, 1, 0), hx, hy, hz)):
        nw, nh = round(w / cell), round(h / cell)
        cw, ch = w / nw, h / nh
        for i in range(nw):
            for j in range(nh):
                f = facing(Vector(normal) * off + Vector((0, 0, -0.02)), normal, Vector(up))
                q, p = cw * 0.92, ch * 0.92
                prism([(-q, -p), (q, -p), (q, p), (-q, p)], 0, 0.10, r.m, 0.012,
                      f @ Matrix.Translation(((2 * i - nw + 1) * cw, (2 * j - nh + 1) * ch, 0)), 0.42)
    # Air caught in the melt.
    air = Mat("air")
    air.surface(air.n("ShaderNodeBsdfGlass", {"Color": (1, 0.9, 0.7, 1), "IOR": 0.7, "Roughness": 0.0}).outputs[0])
    for _ in range(46):
        bm = bmesh.new()
        bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=10, radius=rng.uniform(0.008, 0.026))
        side = rng.random()
        at = (rng.uniform(-0.95, 0.95), -rng.uniform(0.40, 0.55), rng.uniform(-0.4, 0.4)) if side < 0.4 else \
            (rng.uniform(-0.95, 0.95), rng.uniform(-0.4, 0.4), rng.uniform(0.38, 0.5))
        obj("air", bm, air.m, xf=Matrix.Translation(at), smooth=True)
    # Clamps on the corners only, so it stays a brick and not a crate.
    th = 0.05
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1):
                c = 0.27 if sz < 0 else 0.21
                k = c * rng.uniform(1.0, 1.25)
                box((k, th, c), (sx * (X - k / 2 + th), sy * (Y + th / 2), sz * (Z - c / 2 + th)), STEEL, 0.014)
                box((th, c, c), (sx * (X + th / 2), sy * (Y - c / 2 + th), sz * (Z - c / 2 + th)), STEEL, 0.014)
                box((k, c, th), (sx * (X - k / 2 + th), sy * (Y - c / 2 + th), sz * (Z + th / 2)), STEEL, 0.014)
                bolt((sx * (X - k * 0.45), sy * (Y + th), sz * (Z - c * 0.38)), (0, sy, 0), 0.034)
                bolt((sx * (X + th), sy * (Y - c * 0.40), sz * (Z - c * 0.38)), (sx, 0, 0), 0.034)
                bolt((sx * (X - k * 0.45), sy * (Y - c * 0.40), sz * (Z + th)), (0, 0, sz), 0.034)
    # The cradle it was poured in: a low rail with small works, and one warm lamp.
    lamp = light_mat("lamp", (1.0, 0.62, 0.18), 12)
    z = -Z - 0.005
    for sy in (-1, 1):
        box((2 * X, 0.09, 0.13), (0, sy * (Y + 0.012), z), DARK, 0.018)
        greeble((0, sy * (Y + 0.055), z), (0, sy, 0), 1.5, 0.05, 26)
    for sx in (-1, 1):
        box((0.09, 2 * Y, 0.13), (sx * (X + 0.012), 0, z), DARK, 0.018)
        greeble((sx * (X + 0.055), 0, z), (sx, 0, 0), 0.7, 0.05, 12)
    prism(ngon(24, 0.030), 0, 0.03, lamp, 0.004, facing((0.52, -Y - 0.075, z), (0, -1, 0)))
    return 1.70


def salt():
    """A pressed drum of sea salt, chipped at the rim, with crystals grown on top."""
    R, H = 0.80, 0.74
    m = Mat("salt")
    cells = m.n("ShaderNodeTexVoronoi", {"Vector": m.coord(), "Scale": 38.0}, distance="CHEBYCHEV")
    layers = m.n("ShaderNodeTexWave", {"Vector": m.coord(), "Scale": 2.6, "Distortion": 1.6, "Detail": 4.0}, bands_direction="Z").outputs["Fac"]
    cloud = m.noise(2.3)
    fine = m.noise(60, 8, 0.8)
    col = m.mix(m.ramp(cloud, (0.35, (0, 0, 0)), (0.68, (1, 1, 1))), (0.20, 0.25, 0.29), (0.52, 0.57, 0.60))
    col = m.mix(m.math("MULTIPLY", cells.outputs["Distance"], 1.5, True), (0.70, 0.74, 0.76), col)
    col = m.mix(m.math("MULTIPLY", m.ramp(layers, (0.0, (1, 1, 1)), (0.35, (0, 0, 0))), 0.55), col, (0.13, 0.17, 0.20))
    h = m.math("ADD", m.math("MULTIPLY", cells.outputs["Distance"], 1.0), m.math("MULTIPLY", fine, 0.35))
    m.surface(m.n("ShaderNodeBsdfPrincipled", {
        "Base Color": col, "Roughness": 0.42, "Subsurface Weight": 0.10, "Subsurface Radius": (0.12, 0.14, 0.16),
        "Subsurface Scale": 0.4, "Normal": m.bump(h, 0.6, 0.03)}).outputs[0])
    from mathutils import noise
    bm = bmesh.new()
    n, rows = 260, []
    prof = [(0, H)] + [(R * k / 26, H) for k in range(1, 26)] + [(R - 0.035, H - 0.004), (R - 0.008, H - 0.03)] \
        + [(R, H - 0.06 - (2 * H - 0.12) * k / 40) for k in range(41)] + [(R - 0.03, -H), (0, -H)]
    chips = [(-math.pi / 4 + 0.62, 0.44, 0.36), (-math.pi / 4 - 0.75, 0.32, 0.26), (1.9, 0.2, 0.2), (-math.pi / 4 - 0.12, 0.12, 0.10)]
    for i in range(n):
        a = math.tau * i / n
        row = []
        for r, z in prof:
            p = Vector((math.cos(a) * r, math.sin(a) * r, z))
            q = p + Vector((1, 1, 1)) * 0.0
            out = Vector((math.cos(a), math.sin(a), 0))
            for ca, size, depth in chips:
                e = Vector((math.cos(ca) * R, math.sin(ca) * R, H))
                d = (p - e).length + noise.noise(p * 5.0) * 0.10
                if d < size:
                    bite = (1 - (d / size) ** 2) * depth
                    step = round(bite * 14) / 14 * 0.6 + bite * 0.4
                    q -= (out * 0.75 + Vector((0, 0, 0.75))) * step
            q += p.normalized() * noise.noise(p * 9.0) * 0.012
            row.append(bm.verts.new(q))
        rows.append(row)
    for i in range(n):
        p, q = rows[i], rows[(i + 1) % n]
        for k in range(len(prof) - 1):
            bm.faces.new((p[k], p[k + 1], q[k + 1], q[k]))
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    obj("drum", bm, m.m, smooth=True)
    # Crystals: salt grows in cubes.
    c = Mat("crystal")
    c.surface(c.n("ShaderNodeBsdfPrincipled", {
        "Base Color": c.mix(c.edges(0.03), c.mix(c.ramp(c.noise(5.0, 7, 0.7), (0.42, (0, 0, 0)), (0.66, (1, 1, 1))), (0.42, 0.60, 0.72), (0.88, 0.95, 0.98)), (1.0, 1.0, 1.0)),
        "Roughness": 0.05, "Transmission Weight": 0.80, "IOR": 1.54,
        "Normal": c.bump(c.n("ShaderNodeTexVoronoi", {"Vector": c.coord(), "Scale": 9.0}, distance="CHEBYCHEV").outputs["Distance"], 0.35, 0.03)}).outputs[0])

    def crystal(at, s, turn):
        rot = Matrix.Rotation(turn[0], 4, "Z") @ Matrix.Rotation(turn[1], 4, "X") @ Matrix.Rotation(turn[2], 4, "Y")
        o = box((s, s * rng.uniform(0.85, 1.1), s * rng.uniform(0.85, 1.15)), at, c.m, s * 0.035, rot)
        return o
    for at, s, t in [((0.05, 0.10, H + 0.16), 0.52, (0.25, 0.16, -0.12)), ((-0.30, 0.28, H + 0.10), 0.36, (0.9, -0.2, 0.2)),
                     ((0.38, 0.32, H + 0.08), 0.32, (0.5, 0.25, 0.15)), ((-0.22, -0.20, H + 0.05), 0.27, (0.1, 0.2, 0.3)),
                     ((0.34, -0.14, H + 0.04), 0.22, (0.7, -0.2, 0.1)), ((0.10, -0.33, H + 0.02), 0.16, (0.4, 0.3, 0.2))]:
        crystal(at, s, t)
    for _ in range(60):
        a, r = rng.uniform(0, math.tau), rng.uniform(0.2, 0.66)
        crystal((math.cos(a) * r, math.sin(a) * r, H + 0.005), rng.uniform(0.03, 0.085), [rng.uniform(-0.6, 0.6) for _ in range(3)])
    for ca, size, depth in chips[:2]:
        for _ in range(26):
            a, rr = ca + rng.uniform(-0.32, 0.32), R - rng.uniform(0.06, 0.24)
            crystal((math.cos(a) * rr, math.sin(a) * rr, H - rng.uniform(0.10, 0.34)), rng.uniform(0.06, 0.19), [rng.uniform(-0.6, 0.6) for _ in range(3)])
    # Two steel hoops and the clasp.
    for z in (-0.52, -0.06):
        ring(R - 0.02, R + 0.05, z - 0.09, z + 0.09, STEEL, 0.014)
        ring(R - 0.02, R + 0.065, z - 0.012, z + 0.012, DARK, 0.004)
        for i in range(28):
            a = math.tau * i / 28
            bolt((math.cos(a) * (R + 0.05), math.sin(a) * (R + 0.05), z + (0.05 if i % 2 else -0.05)), (math.cos(a), math.sin(a), 0), 0.018, BRASS if i % 7 == 0 else STEEL)
    ring(R - 0.02, R + 0.05, -H - 0.03, -H + 0.05, DARK, 0.014)
    a = -math.pi / 4 + 0.10
    out = Vector((math.cos(a), math.sin(a), 0))
    f = facing(out * (R + 0.06), out)
    box((0.28, 0.66, 0.08), (0, 0, 0), STEEL, 0.02).matrix_world = f @ Matrix.Translation((0, -0.29, 0.0))
    box((0.18, 0.30, 0.05), (0, 0, 0), DARK, 0.012).matrix_world = f @ Matrix.Translation((0, -0.29, 0.05))
    greeble(out * (R + 0.11) + Vector((0, 0, -0.29)), out, 0.16, 0.26, 14)
    for y in (-0.03, -0.55):
        for x in (-0.10, 0.10):
            bolt((f @ Vector((x, y, 0.04)))[:], out, 0.026)
    lamp = light_mat("lamp", (0.55, 0.88, 1.0), 12)
    prism(ngon(24, 0.026), 0.0, 0.03, lamp, 0.004, f @ Matrix.Translation((0, -0.035, 0.04)))
    return 1.55


def ice():
    """Tall clear shards held upright in a steel collar."""
    m = Mat("ice")
    crack = m.n("ShaderNodeTexVoronoi", {"Vector": m.coord(), "Scale": 3.4}, feature="DISTANCE_TO_EDGE").outputs["Distance"]
    veins = m.ramp(crack, (0.0, (1, 1, 1)), (0.02, (0, 0, 0)))
    frost = m.ramp(m.noise(4.0, 9, 0.7), (0.50, (0, 0, 0)), (0.74, (1, 1, 1)))
    white = m.math("ADD", m.math("MULTIPLY", veins, 0.16), m.math("MULTIPLY", frost, 0.45), True)
    nor = m.bump(m.noise(5.0, 4), 0.25, 0.05)
    clear = m.n("ShaderNodeBsdfPrincipled", {"Base Color": (0.72, 0.90, 1.0, 1), "Roughness": 0.06, "IOR": 1.31,
                                            "Transmission Weight": 1.0, "Normal": nor}).outputs[0]
    rime = m.n("ShaderNodeBsdfPrincipled", {"Base Color": (0.66, 0.84, 0.95, 1), "Roughness": 0.5,
                                           "Normal": m.bump(m.noise(30, 8, 0.8), 0.5, 0.02)}).outputs[0]
    m.surface(m.n("ShaderNodeMixShader", {0: white, 1: clear, 2: rime}).outputs[0])
    vol = m.n("ShaderNodeVolumeAbsorption", {"Color": (0.45, 0.80, 1.0, 1), "Density": 0.5}).outputs[0]
    m.t.links.new(vol, m.out.inputs["Volume"])
    core = Mat("core")
    c_col = core.ramp(core.noise(3.0), (0.35, (0.02, 0.12, 0.30)), (0.62, (0.16, 0.55, 0.90)), (0.8, (0.7, 0.93, 1.0)))
    core.surface(core.n("ShaderNodeEmission", {"Color": c_col, "Strength": 1.5}).outputs[0])

    def shard(at, r, h, lean, turn, sides=6):
        rnd = [rng.uniform(0.82, 1.14) for _ in range(sides)]
        tip = Vector((rng.uniform(-0.2, 0.2) * r, rng.uniform(-0.2, 0.2) * r, h))
        xf = Matrix.Translation(at) @ Matrix.Rotation(lean[0], 4, "X") @ Matrix.Rotation(lean[1], 4, "Y") @ Matrix.Rotation(turn, 4, "Z")

        def build(k, mat, z0, bev):
            bm = bmesh.new()
            levels = []
            for z, w in ((z0, 0.80), (h * 0.62, 1.0)):
                levels.append([bm.verts.new((math.cos(math.tau * i / sides) * r * w * k * rnd[i], math.sin(math.tau * i / sides) * r * w * k * rnd[i],
                                             z * (1 if z < 0.2 else k) + (rng.uniform(-0.12, 0.12) * h if z > 0.2 else 0))) for i in range(sides)])
            t = bm.verts.new(tip * (0.98 if k == 1 else k * 0.94))
            bm.faces.new(levels[0])
            for i in range(sides):
                j = (i + 1) % sides
                bm.faces.new((levels[0][i], levels[0][j], levels[1][j], levels[1][i]))
                bm.faces.new((levels[1][i], levels[1][j], t))
            return obj("shard", bm, mat, bev, xf=xf)
        state = rng.getstate()
        build(1.0, m.m, -0.1, 0.014)
        rng.setstate(state)
        build(0.50, core.m, 0.0, 0.0)
    b = -0.95
    shard((0.0, 0.0, b), 0.50, 2.45, (0.03, 0.03), 0.3)
    shard((-0.40, -0.12, b), 0.32, 1.62, (0.10, -0.24), 0.9)
    shard((0.36, 0.14, b), 0.30, 1.75, (-0.10, 0.20), 0.1)
    shard((0.12, -0.42, b), 0.27, 1.12, (0.26, 0.06), 0.5)
    shard((0.46, -0.24, b), 0.20, 0.86, (0.22, 0.34), 0.2)
    shard((-0.12, 0.42, b), 0.26, 1.30, (-0.22, -0.05), 0.2)
    shard((-0.44, -0.42, b), 0.17, 0.74, (0.36, -0.34), 0.7)
    # The collar: eight sided, open at the top.
    for z0, z1, r, mat in ((-1.22, -1.04, 0.86, DARK), (-1.06, -0.72, 0.80, STEEL), (-0.74, -0.64, 0.86, STEEL)):
        prism(ngon(8, r, math.pi / 8), z0, z1, mat, 0.022)
    prism(ngon(8, 0.74, math.pi / 8), -0.66, -0.62, DARK, 0.01)
    lamp = light_mat("lamp", (0.25, 0.85, 1.0), 9)
    ap = 0.80 * math.cos(math.pi / 8)
    for i in range(8):
        a = math.tau * i / 8
        out = Vector((math.cos(a), math.sin(a), 0))
        side = Vector((-out.y, out.x, 0))
        at = out * ap + Vector((0, 0, -0.89))
        if i % 2:
            box((0.34, 0.20, 0.05), (0, 0, 0), STEEL, 0.014).matrix_world = facing(at, out)
            vents(out * (ap + 0.026) + Vector((0, 0, -0.89)), out, 5, 0.022, 0.12, 0.052)
        else:
            greeble(at, out, 0.40, 0.18, 22)
            box((0.26, 0.022, 0.012), (0, 0, 0), lamp, 0.0).matrix_world = facing(out * (ap + 0.06) + Vector((0, 0, -0.80)), out)
        for s in (-1, 1):
            bolt((out * ap + side * 0.25 * s + Vector((0, 0, -0.80 if i % 2 else -0.98)))[:], out, 0.026)
        # Claws that hold the shards.
        a2 = a + math.pi / 8
        o2 = Vector((math.cos(a2), math.sin(a2), 0))
        box((0.13, 0.10, 0.30), (0, 0, 0), STEEL, 0.02).matrix_world = Matrix.Translation(o2 * 0.76 + Vector((0, 0, -0.55))) @ Matrix.Rotation(a2 + math.pi / 2, 4, "Z") @ Matrix.Rotation(-0.35, 4, "X")
    # Chips of ice lying in the collar.
    for _ in range(40):
        a, r = rng.uniform(0, math.tau), rng.uniform(0.35, 0.68)
        s = rng.uniform(0.04, 0.11)
        prism(ngon(5, s), 0, s * 1.3, m.m, 0.004, Matrix.Translation((math.cos(a) * r, math.sin(a) * r, -0.64)) @ Matrix.Rotation(rng.uniform(-1, 1), 4, "X"), 0.4)
    return 1.80


def ingots():
    """Three cast iron bars, stacked and strapped, the stamps still hot from the mould."""
    m = Mat("iron")
    pits = m.n("ShaderNodeTexVoronoi", {"Vector": m.coord(), "Scale": 17.0}).outputs["Distance"]
    pit = m.ramp(pits, (0.05, (0, 0, 0)), (0.20, (1, 1, 1)))
    fine = m.noise(26, 8, 0.7)
    rust = m.ramp(m.noise(3.6, 8, 0.7), (0.50, (0, 0, 0)), (0.70, (1, 1, 1)))
    col = m.mix(rust, (0.56, 0.51, 0.47), (0.24, 0.125, 0.07))
    wear = m.math("MULTIPLY", m.edges(0.035), m.ramp(m.noise(6), (0.3, (0, 0, 0)), (0.5, (1, 1, 1))), True)
    col = m.mix(wear, col, (0.88, 0.80, 0.72))
    rough = m.math("ADD", 0.26, m.math("MULTIPLY", rust, 0.35))
    hh = m.math("ADD", m.math("MULTIPLY", pit, 0.6), m.math("MULTIPLY", fine, 0.6))
    m.surface(m.n("ShaderNodeBsdfPrincipled", {"Base Color": col, "Metallic": 0.88, "Roughness": rough, "Normal": m.bump(hh, 0.28, 0.025)}).outputs[0])
    hot = Mat("hot")
    hc = hot.ramp(hot.noise(4.5), (0.32, (0.9, 0.10, 0.01)), (0.6, (1.0, 0.36, 0.05)), (0.8, (1.0, 0.72, 0.30)))
    hot.surface(hot.n("ShaderNodeEmission", {"Color": hc, "Strength": 2.6}).outputs[0])
    L, W, T, H = 1.12, 0.47, 0.33, 0.62     # half length, half foot, half top, height

    def bar(at, turn):
        xf = Matrix.Translation(at) @ Matrix.Rotation(turn, 4, "Z")
        bm = bmesh.new()
        slope = W - T
        lo = [bm.verts.new((sx * L, sy * W, 0)) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        hi = [bm.verts.new((sx * (L - slope), sy * T, H)) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        bm.faces.new(lo)
        for i in range(4):
            j = (i + 1) % 4
            bm.faces.new((lo[i], lo[j], hi[j], hi[i]))
        top = bm.faces.new(hi)
        # The sunken panel cast into the top.
        bmesh.ops.inset_region(bm, faces=[top], thickness=0.085)
        bmesh.ops.translate(bm, vec=(0, 0, -0.07), verts=top.verts)
        obj("bar", bm, m.m, 0.035, 3, xf)
        # Hot marks in the panel, and a raised plate between them.
        box((0.56, 0.30, 0.06), (0, 0, 0), m.m, 0.014).matrix_world = xf @ Matrix.Translation((0, 0, H - 0.05))
        for sx in (-1, 1):
            for k in range(3):
                box((0.055, 0.36, 0.03), (0, 0, 0), hot.m, 0.008).matrix_world = xf @ Matrix.Translation((sx * (0.42 + k * 0.13), 0, H - 0.066)) @ Matrix.Rotation(-0.4 * sx, 4, "Z")
        box((0.34, 0.035, 0.03), (0, 0, 0), hot.m, 0.006).matrix_world = xf @ Matrix.Translation((0, 0, H - 0.028))
        # The end stamp.
        n = Vector((H, 0, slope)).normalized()
        f = xf @ facing((L - slope * 0.5, 0, H * 0.5), n)
        prism(ngon(6, 0.20), -0.02, 0.016, m.m, 0.008, f)
        prism(ngon(6, 0.145), 0.0, 0.021, DARK, 0.004, f)
        for k in range(3):
            box((0.17 - 0.045 * abs(k - 1), 0.030, 0.012), (0, 0, 0), hot.m, 0.003).matrix_world = f @ Matrix.Translation((0, (k - 1) * 0.062, 0.022))
    z = -0.64
    bar((0.02, -0.50, z), 0.015)
    bar((-0.03, 0.50, z), -0.02)
    bar((0.0, 0.0, z + H + 0.005), 0.03)
    # Timber-thin steel skid below and a strap over the stack.
    for x in (-0.72, 0.72):
        box((0.20, 2.10, 0.12), (x, 0, z - 0.07), DARK, 0.02)
        for s in (-1, 1):
            bolt((x, s * 1.05, z - 0.07), (0, s, 0), 0.035)
    zt = z + 2 * H
    path = [(-1.02, z - 0.02), (-0.86, z + H + 0.03), (-0.49, z + H + 0.05), (-0.36, zt + 0.035), (0.36, zt + 0.035), (0.49, z + H + 0.05), (0.86, z + H + 0.03), (1.02, z - 0.02)]
    for x in (0.0,):
        for (y0, z0), (y1, z1) in zip(path, path[1:]):
            d = Vector((0, y1 - y0, z1 - z0))
            mid = Vector((x, (y0 + y1) / 2, (z0 + z1) / 2))
            r = Matrix.Rotation(math.atan2(d.z, d.y), 4, "X")
            box((0.17, d.length + 0.035, 0.035), mid, STEEL, 0.010, r)
        bolt((x, -0.27, zt + 0.05), (0, 0, 1), 0.035)
        bolt((x, 0.27, zt + 0.05), (0, 0, 1), 0.035)
        box((0.26, 0.24, 0.09), (x, 0, zt + 0.07), STEEL, 0.02)
        greeble((x, 0, zt + 0.115), (0, 0, 1), 0.16, 0.14, 9, Vector((0, 1, 0)))
    return 1.72


extent = {"glass": glass, "salt": salt, "ice": ice, "ingots": ingots}[KIND]()

# --- camera, light, render ---------------------------------------------------------------
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
S.collection.objects.link(cam)
S.camera = cam
view = Vector((1, -1, 0.80)).normalized()
cam.location = view * 12
cam.rotation_euler = (-view).to_track_quat("-Z", "Y").to_euler()
cam.data.type = "ORTHO"
bpy.context.view_layer.update()
# Frame it like the cube: the art fills the square.
dg = bpy.context.evaluated_depsgraph_get()
inv = cam.matrix_world.inverted()
xs, ys = [], []
for o in S.objects:
    if o.type == "MESH":
        for v in o.bound_box:
            pass
        me = o.evaluated_get(dg).to_mesh()
        for v in me.vertices:
            p = inv @ (o.matrix_world @ v.co)
            xs.append(p.x)
            ys.append(p.y)
        o.evaluated_get(dg).to_mesh_clear()
cx, cy = (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2
cam.location += cam.matrix_world.to_3x3() @ Vector((cx, cy, 0))
cam.data.ortho_scale = max(max(xs) - min(xs), max(ys) - min(ys)) * 1.03


def area(at, size, power, col):
    d = bpy.data.lights.new("a", "AREA")
    d.size, d.energy, d.color = size, power, col
    o = bpy.data.objects.new("a", d)
    S.collection.objects.link(o)
    o.location = at
    o.rotation_euler = (-Vector(at)).to_track_quat("-Z", "Y").to_euler()


area((1.5, 3.5, 5.5), 2.5, 620, (0.95, 0.97, 1.0))     # key, from above and behind
area((-4.5, -3.0, 2.5), 2.5, 190, (0.80, 0.88, 1.0))   # cool, on the left faces
area((4.5, -1.0, 1.6), 4.0, 130, (1.0, 0.95, 0.90))    # soft, on the right faces
area((2.6, -2.6, 5.0), 1.2, 90, (1, 1, 1))
w = bpy.data.worlds.new("w")
S.world = w
w.use_nodes = True
nt = w.node_tree
bg = nt.nodes["Background"]
tc = nt.nodes.new("ShaderNodeTexCoord")
sep = nt.nodes.new("ShaderNodeSeparateXYZ")
rp = nt.nodes.new("ShaderNodeValToRGB")
nt.links.new(tc.outputs["Generated"], sep.inputs[0])
nt.links.new(sep.outputs["Z"], rp.inputs[0])
rp.color_ramp.elements[0].position, rp.color_ramp.elements[0].color = 0.0, (0.03, 0.035, 0.045, 1)
rp.color_ramp.elements[1].position, rp.color_ramp.elements[1].color = 1.0, (0.45, 0.5, 0.58, 1)
nt.links.new(rp.outputs[0], bg.inputs[0])
bg.inputs[1].default_value = 0.8

S.render.engine = "CYCLES"
S.cycles.device = "CPU"
S.cycles.samples = SAMPLES
S.cycles.use_adaptive_sampling = True
S.cycles.adaptive_threshold = 0.02
S.cycles.max_bounces = 14
S.cycles.transmission_bounces = 12
S.cycles.sample_clamp_indirect = 6
try:
    S.cycles.use_denoising = True
    S.cycles.denoiser = "OPENIMAGEDENOISE"
except TypeError:
    S.cycles.use_denoising = False
    print("NO DENOISER")
S.render.film_transparent = True
S.render.resolution_x = S.render.resolution_y = PX
S.render.image_settings.file_format = "PNG"
S.render.image_settings.color_mode = "RGBA"
S.view_settings.view_transform = "AgX"
S.view_settings.look = "AgX - Medium High Contrast"
S.view_settings.exposure = 0.25
S.render.filepath = OUT
bpy.ops.render.render(write_still=True)
