"""Claude's Lumi (LM-1). blender -b --python lumi.py [-- size]   writes ../lumi.glb"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lib import *

SIZE = int(sys.argv[-1]) if sys.argv[-1].isdigit() else 4096
reset()
T = [text_mask("LM-1")]
C = Vector((0, -0.005, 0.925))
A, B, Hh = 0.352, 0.305, 0.312
HM = Helmet(C, (A, B, Hh), 2.75, (0.283, 0.187), -0.012, 3.6, segs=76)

root = bpy.data.objects.new("lumi", None)
bpy.context.scene.collection.objects.link(root)

# ------------------------------------------------------------ body
def bw(z):   # half width of the torso
    pts = [(0.235, 0.105), (0.27, 0.150), (0.31, 0.186), (0.37, 0.212), (0.45, 0.228), (0.52, 0.226), (0.565, 0.205), (0.592, 0.160), (0.602, 0.100)]
    for (a, x), (b, y) in zip(pts, pts[1:]):
        if z <= b:
            t = max(0, (z - a) / (b - a))
            return x + (y - x) * t
    return pts[-1][1]
def bws(z):
    return sum(bw(z + d) for d in (-0.012, -0.006, 0, 0.006, 0.012)) / 5 if 0.247 < z < 0.59 else bw(z)
BP, BD = 3.0, 0.80
def body_fb(sign):
    def f(x, z):
        w = bws(z)
        return Vector((x, sign * w * BD * max(1 - abs(x / w) ** BP, 1e-4) ** (1 / BP), z))
    return f
def body_side(sign):
    def f(y, z):
        w = bws(z)
        return Vector((sign * w * max(1 - abs(y / (w * BD)) ** BP, 1e-4) ** (1 / BP), y, z))
    return f

body = Part("body", (0, 0, 0.42))
zs = [0.235, 0.25, 0.27, 0.29, 0.306, 0.309, 0.313, 0.318, 0.322, 0.345, 0.375, 0.41, 0.445, 0.48, 0.51, 0.535, 0.555, 0.572, 0.585, 0.594, 0.602]
rows, mids = [], []
for i, z in enumerate(zs):
    w = bws(z) - (0.007 if 0.309 <= z <= 0.313 else 0) + (0.006 if 0.318 <= z < 0.58 else 0)
    rows.append([(x * w, y * w * BD, z) for x, y in (sup(2 * math.pi * j / 56, BP) for j in range(56))])
    mids.append(GRAPH if z < 0.306 else DARK if z < 0.313 else CREAM if z < 0.585 else GRAPH)
rows = [[(0, 0, 0.235)] * 56] + rows + [[(0, 0, 0.602)] * 56]
body.grid(rows, [GRAPH] + mids[:-1] + [GRAPH], ref=(0, 0, 0.42))
F, K = body_fb(1), body_fb(-1)
body.patch(F, (0, 0.437), (0.112, 0.104), 0.012, GRAPH, p=7, bevel=0.004, side=(0, 1, 0), segs=44, rings=3)          # hatch frame
for s in (-1, 1):
    body.patch(F, (s * 0.142, 0.442), (0.012, 0.046), 0.017, ORANGE, p=5, bevel=0.004, side=(0, 1, 0), segs=20, rings=2)  # latches
    body.patch(body_side(s), (-0.006, 0.40), (0.078, 0.048), 0.012, CREAM, p=5, bevel=0.005, side=(s, 0, 0), segs=28, rings=2)  # hip plate
body.patch(F, (0, 0.565), (0.082, 0.0065), 0.011, CYAN, p=5, bevel=0.002, side=(0, 1, 0), segs=20, rings=1)
# keel: a dark skid pan with a drain, so the underside is a machine
body.patch(F, (0, 0.283), (0.055, 0.020), 0.010, STEEL, p=5, bevel=0.003, side=(0, 1, 0), segs=20, rings=2)
# seed port on his back: the seedling he carried down from the ark. The play camera sees this all game.
pz, py = 0.452, K(0, 0.452).y
body.patch(K, (0, pz), (0.112, 0.106), 0.012, GRAPH, p=6, bevel=0.004, side=(0, -1, 0), segs=40, rings=3)
body.lathe([(0.0, 0.0), (0.061, 0.0), (0.066, 0.004), (0.066, 0.014), (0.070, 0.024), (0.076, 0.027), (0.082, 0.026), (0.086, 0.020), (0.087, 0.004)],
           [DARK, DARK, DARK, STEEL, CYAN, CYAN, STEEL, STEEL], o=(0, py + 0.002, pz), axis=(0, -1, 0), segs=40)
body.lathe([(0.0, 0.020), (0.052, 0.018), (0.061, 0.004), (0.0, 0.004)], [SOIL, SOIL, SOIL], o=(0, py - 0.002, pz - 0.052), axis=(0, 0, 1), segs=14) if False else None
# neck: rubber bellows and two damper rods
prof = [(0.085, 0.590)]
for i in range(5):
    prof += [(0.098, 0.597 + i * 0.013), (0.086, 0.6035 + i * 0.013)]
prof += [(0.09, 0.665)]
body.lathe(prof, RUBBER, segs=36)
for s in (-1, 1):
    body.tube([(s * 0.118, -0.03, 0.575), (s * 0.118, -0.03, 0.64)], 0.012, STEEL, sides=10)
    body.tube([(s * 0.118, -0.03, 0.57), (s * 0.118, -0.03, 0.606)], 0.019, GRAPH, sides=12)
body_o = body.done(root)

# the seedling: two seed leaves and a first true leaf in a soil cup, under glass
seed = Part("seedling", (0, py, pz - 0.05), angle=80)
seed.lathe([(0.0, 0.0), (0.040, 0.0), (0.043, 0.006), (0.036, 0.020), (0.0, 0.026)], [GRAPH, GRAPH, SOIL, SOIL], o=(0, py - 0.010, pz - 0.058), segs=14)
# a warm grow light under the top of the port
seed.tube([(-0.030, py - 0.014, pz + 0.056), (0.030, py - 0.014, pz + 0.056)], 0.0035, AMBER, sides=8)
stem = [(0, py - 0.012, pz - 0.036), (0.003, py - 0.013, pz - 0.018), (-0.001, py - 0.014, pz + 0.002), (0.001, py - 0.014, pz + 0.014)]
seed.tube(stem, 0.0024, LEAF, sides=6)
def leaf(base, tip, wide, lift=0.006):
    a, b = Vector(base), Vector(tip)
    d = b - a
    side = d.cross(Vector((0, -1, 0))).normalized()
    for off in (0, 1):
        rows = []
        for i in range(7):
            t = i / 6
            w = wide * math.sin(math.pi * min(1, t * 0.94 + 0.03)) ** 0.8
            c = a + d * t + Vector((0, -lift * math.sin(math.pi * t) + off * 0.0008, 0))
            rows.append([c + side * w, c + Vector((0, 0.0022, 0)), c - side * w])
        seed.grid(rows, LEAF, ref=(0, py + (0.5 if off == 0 else -0.5), pz), close=False)
leaf(stem[2], (0.036, py - 0.012, pz + 0.020), 0.013)
leaf(stem[2], (-0.037, py - 0.012, pz + 0.014), 0.012)
leaf(stem[3], (0.010, py - 0.016, pz + 0.048), 0.011)
leaf(stem[3], (-0.018, py - 0.010, pz + 0.040), 0.008)
seed_o = seed.done(body_o)
dome = Part("seed_glass", (0, py, pz), angle=180)
dome.lathe([(0.069, 0.022), (0.062, 0.034), (0.048, 0.043), (0.026, 0.049), (0.0, 0.051)], GLASS, o=(0, py + 0.002, pz), axis=(0, -1, 0), segs=28)
dome_o = dome.done(body_o)

# chest hatch, its own part, hinged at the bottom
hatch = Part("hatch", F(0, 0.36) + Vector((0, 0.012, 0)))
hatch.patch(F, (0, 0.437), (0.094, 0.087), 0.026, CREAM, p=7, bevel=0.006, side=(0, 1, 0), segs=40, rings=4, skirt=-0.008)
for s in (-1, 1):
    y = F(s * 0.05, 0.352).y + 0.017
    hatch.tube([(s * 0.05 - 0.018, y, 0.349), (s * 0.05 + 0.018, y, 0.349)], 0.0075, STEEL, sides=10)
hatch_o = hatch.done(body_o)

# ------------------------------------------------------------ hover ring
thr = Part("thruster", (0, 0, 0.19))
thr.lathe([(0.0, 0.246), (0.060, 0.246), (0.056, 0.226), (0.092, 0.216), (0.142, 0.206), (0.155, 0.199), (0.158, 0.190), (0.157, 0.183), (0.157, 0.176), (0.152, 0.170),
           (0.128, 0.164), (0.104, 0.160), (0.100, 0.152), (0.098, 0.144), (0.088, 0.139), (0.060, 0.143), (0.0, 0.146)],
          [GRAPH, GRAPH, GRAPH, CREAM, CREAM, GRAPH, CYAN, CYAN, GRAPH, GRAPH, GRAPH, STEEL, STEEL, STEEL, CYAN, CYAN], segs=52)
for i in range(4):
    a = math.pi / 4 + i * math.pi / 2
    d = Vector((math.cos(a), math.sin(a), 0))
    thr.box((0.016, 0.050, 0.020), frame(d * 0.113 + Vector((0, 0, 0.212)), (0, 0, 1), d.cross(Vector((0, 0, 1)))), GRAPH, bevel=0.004, segs=1)
thr_o = thr.done(body_o)

# ------------------------------------------------------------ head
head = Part("head", (0, -0.01, 0.645))
G = math.radians(100)
HM.shell(head, G, n1=7, n2=15)
HM.gasket(head, r=0.0105)
Hf, Hb = HM.fb(1), HM.fb(-1)
S = lambda t, p: HM.S(t, p)
# cheek lamps
for s, t0 in ((1, 0.0), (-1, math.pi)):
    head.patch(S, (t0 - s * 0.03, math.radians(62.5)), (0.17, 0.030), 0.007, AMBER, p=4, bevel=0.003, side=(s, 0, 0), segs=20, rings=2)
    head.patch(S, (t0 - s * 0.03, math.radians(62.5)), (0.21, 0.046), 0.0035, GRAPH, p=4, bevel=0.002, side=(s, 0, 0), segs=24, rings=2)
# crown: a raised service lid with a dark intake slot
def top(x, y):
    k = max(1 - abs(x / A) ** 2.75 - abs((y - C.y) / B) ** 2.75, 1e-4)
    return Vector((x, y, C.z + Hh * k ** (1 / 2.75)))
head.patch(top, (0, 0.075), (0.105, 0.062), 0.007, CREAM, p=5, bevel=0.004, side=(0, 0, 1), segs=36, rings=3)
head.patch(top, (0, 0.088), (0.066, 0.013), 0.010, DARK, p=4, bevel=0.002, side=(0, 0, 1), segs=24, rings=1)
# back: vent housing, the one orange band, a dark lower tray
head.patch(Hb, (0, 0.118), (0.178, 0.034), 0.010, GRAPH, p=5, bevel=0.005, side=(0, -1, 0), segs=40, rings=3)
for i in range(3):
    head.box((0.31, 0.006, 0.007), frame(Hb(0, 0.118) + Vector((0, -0.0125 + 0.0008 * i, -0.016 + 0.016 * i)), (0, -0.45, 1)), STEEL if i == 1 else GRAPH, bevel=0.002, segs=1) if False else None
head.patch(Hb, (0, 0.028), (0.205, 0.040), 0.009, ORANGE, p=6, bevel=0.005, side=(0, -1, 0), segs=44, rings=4)
head.patch(Hb, (0, -0.165), (0.150, 0.050), 0.006, GRAPH, p=4, bevel=0.004, side=(0, -1, 0), segs=36, rings=3)
for s in (-1, 1):
    head.patch(Hb, (s * 0.232, 0.028), (0.010, 0.018), 0.008, RED, p=2.6, bevel=0.003, side=(0, -1, 0), segs=16, rings=2)
# neck collar under the chin
head.lathe([(0.0, 0.612), (0.112, 0.612), (0.120, 0.618), (0.150, 0.640), (0.150, 0.66), (0.0, 0.66)], [GRAPH, GRAPH, GRAPH, GRAPH, GRAPH], segs=40)
head_o = head.done(root)
visor_o = HM.glass("visor", back=0.015, bulge=0.013).done(head_o)

# ears
ears = []
for s, nm in ((1, "ear_l"), (-1, "ear_r")):
    e = Part(nm, (s * 0.335, -0.02, 0.915))
    e.lathe([(0.158, -0.055), (0.158, 0.006), (0.154, 0.016), (0.146, 0.021), (0.137, 0.021), (0.135, 0.019), (0.127, 0.019), (0.125, 0.021),
             (0.112, 0.022), (0.106, 0.014), (0.076, 0.010), (0.072, 0.015), (0.062, 0.016), (0.058, 0.010), (0.034, 0.008), (0.031, 0.017), (0.022, 0.021), (0.0, 0.022)],
            [GRAPH, GRAPH, GRAPH, GRAPH, DARK, CYAN, DARK, GRAPH, GRAPH, DARK, STEEL, STEEL, STEEL, DARK, STEEL, STEEL, STEEL],
            o=(s * 0.335, -0.02, 0.915), axis=(s, 0, 0), segs=52)
    ears.append(e.done(head_o))

# antenna: one swept fin, sensor paddle and a beacon
ant = Part("antenna", (0, -0.075, 1.225))
tz = top(0, -0.09).z
ant.patch(top, (0, -0.09), (0.036, 0.050), 0.014, GRAPH, p=3.4, bevel=0.005, side=(0, 0, 1), segs=28, rings=2)
path = [(0, -0.078, tz + 0.006), (0, -0.096, tz + 0.040), (0, -0.122, tz + 0.078), (0, -0.140, tz + 0.106), (0, -0.138, tz + 0.122)]
rows = []
for i, q in enumerate(path):
    t = i / 4
    a, b = Vector(path[max(0, i - 1)]), Vector(path[min(4, i + 1)])
    d = (b - a).normalized()
    f = d.cross(Vector((1, 0, 0))).normalized()
    w, l = 0.0135 - 0.004 * t, 0.030 - 0.010 * t
    rows.append([Vector(q) + Vector((1, 0, 0)) * x * w + f * y * l for x, y in (sup(2 * math.pi * j / 18, 3) for j in range(18))])
ant.grid([[path[0]] * 18] + rows + [[path[-1]] * 18], GRAPH, ref=(0, -0.112, tz + 0.06))
ant.box((0.058, 0.150, 0.017), frame((0, -0.076, tz + 0.133), (0, -0.16, 1)), ORANGE, bevel=0.0075, segs=3)
ant.box((0.036, 0.088, 0.006), frame((0, -0.056, tz + 0.1455), (0, -0.16, 1)), GRAPH, bevel=0.002, segs=1)
ant.lathe([(0.013, 0.0), (0.013, 0.006), (0.010, 0.013), (0.0, 0.016)], [STEEL, RED, RED], o=(0, -0.132, tz + 0.131), axis=(0, -0.16, 1), segs=16)
ant_o = ant.done(head_o)

# ------------------------------------------------------------ arms
def section_loft(part, o, ax, secs, mid, p=3.0, segs=24, xdir=(1, 0, 0)):
    m = frame(o, ax, xdir)
    rows = [[m @ Vector((x * a, y * b, h)) for x, y in (sup(2 * math.pi * j / segs, p) for j in range(segs))] for a, b, h in secs]
    c0, c1 = m @ Vector((0, 0, secs[0][2])), m @ Vector((0, 0, secs[-1][2]))
    part.grid([[c0] * segs] + rows + [[c1] * segs], mid, ref=(c0 + c1) / 2)

arms = []
for s, sd in ((1, "l"), (-1, "r")):
    X = Vector((s, 0, 0))
    sh, el, wr = Vector((s * 0.262, -0.004, 0.520)), Vector((s * 0.334, 0.006, 0.408)), Vector((s * 0.352, 0.128, 0.332))
    a = Part("arm_upper_" + sd, sh)
    a.lathe([(0.0, -0.045), (0.036, -0.045), (0.036, -0.012), (0.050, -0.010), (0.052, 0.0), (0.050, 0.012), (0.0, 0.012)], [GRAPH, GRAPH, STEEL, STEEL, STEEL, GRAPH], o=sh, axis=X, segs=28)
    a.lathe([(0.060, 0.004), (0.063, 0.012), (0.060, 0.030), (0.048, 0.047), (0.030, 0.056), (0.0, 0.059)], CREAM, o=sh, axis=(s, 0, 0.38), segs=28)
    a.lathe([(0.0, 0.004), (0.060, 0.004)], DARK, o=sh, axis=(s, 0, 0.38), segs=28)
    d = el - (sh + X * 0.028)
    a.tube([sh + X * 0.028, el], 0.021, RUBBER, sides=12)
    section_loft(a, sh + X * 0.028 + d * 0.34, d, [(0.029, 0.029, 0), (0.032, 0.032, 0.005), (0.031, 0.031, 0.036), (0.027, 0.027, 0.041)], GRAPH, p=2.2, segs=18)
    ao_ = a.done(body_o)
    f = Part("arm_fore_" + sd, el)
    f.lathe([(0.0, -0.030), (0.026, -0.030), (0.034, -0.024), (0.034, 0.024), (0.026, 0.030), (0.0, 0.030)], [STEEL, STEEL, GRAPH, STEEL, STEEL], o=el, axis=X, segs=24)
    d = wr - el
    L = d.length
    section_loft(f, el, d, [(0.024, 0.024, 0.022), (0.036, 0.036, 0.030), (0.044, 0.043, 0.050), (0.049, 0.047, L * 0.62), (0.047, 0.045, L * 0.86), (0.040, 0.038, L * 0.93)], CREAM, p=3.2, segs=26)
    f.lathe([(0.0, L * 0.90), (0.034, L * 0.90), (0.034, L * 1.0), (0.030, L * 1.04), (0.0, L * 1.04)], [RUBBER] * 4, o=el, axis=d, segs=20)
    fo = f.done(ao_)
    # hand: a palm block and three jointed fingers with rubber tips
    n = d.normalized()
    h = Part("hand_" + sd, wr)
    pm = frame(wr + n * 0.034, n, X)
    h.box((0.060, 0.046, 0.044), pm, GRAPH, bevel=0.010, segs=2)
    h.box((0.040, 0.010, 0.028), pm @ Matrix.Translation((0, 0.024, 0)), CREAM, bevel=0.004, segs=1)
    ho = h.done(fo)
    arms += [ao_, fo, ho]
    for i, (ox, oy, dirx, diry) in enumerate(((0.021, 0.013, 0.30, 0.42), (-0.021, 0.013, -0.30, 0.42), (0.0, -0.017, 0.0, -0.62))):
        base = pm @ Vector((ox, oy, 0.022))
        R = pm.to_3x3()
        d1 = (R @ Vector((dirx, diry, 1))).normalized()
        d2 = (R @ Vector((dirx * 0.15, -diry * 0.55, 1))).normalized()
        g = Part("finger_%s%d" % (sd, i), base)
        k = base + d1 * 0.034
        g.box((0.021, 0.021, 0.036), frame(base + d1 * 0.017, d1, X), GRAPH, bevel=0.004, segs=1)
        g.tube([k - X * 0.0125, k + X * 0.0125], 0.0112, STEEL, sides=12)
        g.box((0.019, 0.019, 0.036), frame(k + d2 * 0.020, d2, X), GRAPH, bevel=0.004, segs=1, taper=0.86)
        g.box((0.0195, 0.0195, 0.018), frame(k + d2 * 0.041, d2, X), RUBBER, bevel=0.005, segs=2, taper=0.72)
        arms.append(g.done(ho))

ALL = [o for o in bpy.context.scene.collection.objects if o.type == 'MESH']
atlas = [o for o in ALL if o not in (visor_o, dome_o)]
print("TRIS", tris(ALL), {o.name: tris([o]) for o in ALL})
unwrap(atlas)
planar_uv(visor_o, HM.C + Vector((0, 0, HM.vc)), 0.60, 0.40)
maps = bake_maps(atlas, SIZE)

# ------------------------------------------------------------ surface detail
HEADTOP = C.z + Hh
def detail(P, N, mid):
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    cr = mid == CREAM
    hd = z > 0.645
    g = np.zeros(len(P), np.float32)
    def line(d, w=0.0014):
        return 1 - smooth(w * 0.55, w * 1.45, np.abs(d))
    ax_ = np.abs(x)
    up = hd & cr & (N[:, 2] > -0.55)
    # helmet: two long seams front to back over the crown, a cross seam, a low skirt seam all round the back
    g = np.maximum(g, line(ax_ - 0.186) * up * (N[:, 2] > 0.05) * (y < 0.27))
    g = np.maximum(g, line(y + 0.175) * up * (ax_ < 0.186) * (N[:, 2] > 0.3))
    g = np.maximum(g, line(z - 0.775) * up * (y < -0.055))
    g = np.maximum(g, line(ax_ - 0.225) * up * (y < -0.10) * (z > 0.775) * (N[:, 2] < 0.05))
    g = np.maximum(g, line(ax_ - 0.095) * hd * cr * (y < 0) * (z < 0.775) * (N[:, 2] > -0.8))
    # brow and chin seams by the visor corners
    g = np.maximum(g, line(ax_ - 0.150) * hd * cr * (y > 0.05) * (z < 0.75))
    # body: shoulder line and flank seam
    g = np.maximum(g, line(z - 0.515) * (~hd) * cr * (ax_ > 0.155) * (ax_ < 0.245) * (np.abs(y) < 0.2))
    g = np.maximum(g, line(y - 0.02) * (~hd) * cr * (ax_ > 0.20) * (ax_ < 0.245) * (z > 0.515))
    # fasteners
    pts = []
    for sx in (-1, 1):
        for q in ((0.205, 0.10), (0.205, -0.02), (0.205, -0.14)):
            pts.append(top(sx * q[0], q[1]))
        pts += [HM.fb(-1)(sx * 0.247, 0.10), HM.fb(-1)(sx * 0.247, -0.08), HM.fb(-1)(sx * 0.19, 0.028) + Vector((0, -0.009, 0)), HM.fb(-1)(sx * 0.13, -0.165) + Vector((0, -0.006, 0))]
        pts += [F(sx * 0.080, 0.437 + k * 0.073) + Vector((0, 0.026, 0)) for k in (-1, 1)]
        pts += [K(sx * 0.097, pz + k * 0.090) + Vector((0, -0.012, 0)) for k in (-1, 1)]
        pts += [body_side(sx)(yy, 0.40) + Vector((sx * 0.012, 0, 0)) for yy in (-0.066, 0.054)]
        pts += [top(sx * 0.088, 0.045) + Vector((0, 0, 0.007))]
    ring = np.zeros(len(P), np.float32); dot = ring.copy()
    for q in pts:
        d = np.sqrt((x - q.x) ** 2 + (y - q.y) ** 2 + (z - q.z) ** 2)
        ring = np.maximum(ring, 1 - smooth(0.0062, 0.0072, d))
        dot = np.maximum(dot, 1 - smooth(0.0048, 0.0056, d))
    # vent slats and tray ribs on the back of the helmet, slots on the crown and thruster
    H = np.zeros(len(P), np.float32)
    back = hd & (y < -0.2) & (mid == GRAPH)
    v1 = back & (np.abs(z - (C.z + 0.118)) < 0.026) & (ax_ < 0.165)
    sl = smooth(0.25, 0.42, np.abs(((z - (C.z + 0.118)) / 0.0105) % 1 - 0.5) * 1.0)
    g = np.maximum(g, v1 * (1 - sl) * (np.abs(((x + 0.055) / 0.11) % 1 - 0.5) < 0.46))
    v2 = back & (z < 0.80) & (ax_ < 0.12) & (z > 0.735)
    g = np.maximum(g, v2 * (1 - smooth(0.2, 0.36, np.abs((x / 0.016) % 1 - 0.5))) * 0.9)
    # speaker holes in the ear faces
    er = np.sqrt((y + 0.02) ** 2 + (z - 0.915) ** 2)
    a = np.arctan2(z - 0.915, y + 0.02)
    face = hd & (ax_ > 0.335) & (er > 0.080) & (er < 0.103)
    g = np.maximum(g, face * (1 - smooth(0.16, 0.26, np.abs((a / (2 * math.pi) * 36) % 1 - 0.5))) * smooth(0.082, 0.085, er) * (1 - smooth(0.098, 0.101, er)))
    # recycling mark, lit, on the hatch; stencils
    onh = (~hd) & (y > 0.15) & cr & (ax_ < 0.090)
    rec = recycle_sdf(-x, z - 0.434, 0.066) * onh
    paint = []
    sb = stamp(T[0], (x + 0.060) / 0.120, (z - (C.z + 0.028 - 0.0165)) / 0.033) * (hd & (y < -0.2) & (mid == ORANGE))
    paint.append((sb * 0.92, "#e4ddcf"))
    # a thin orange pinstripe low on the helmet sides, broken by the seams, and hazard ticks by the forearm cuff
    paint.append((line(z - 0.757, 0.0030) * hd * cr * (y < -0.05) * (ax_ > 0.10) * 0.0, "#cf6f26"))
    return {"height": H, "groove": g, "bolts": (ring * (1 - 0) * np.isin(mid, (CREAM, GRAPH, ORANGE)), dot * np.isin(mid, (CREAM, GRAPH, ORANGE))),
            "paint": paint, "emit": [(rec, (0.03, 0.50, 0.66))]}


def scuff(P, N):
    """The crash: he came down on his left side, so that shoulder and cheek are worst."""
    d1 = np.exp(-(((P[:, 0] - 0.27) / 0.10) ** 2 + ((P[:, 2] - 1.14) / 0.08) ** 2 + ((P[:, 1] - 0.10) / 0.16) ** 2))
    d2 = np.exp(-(((P[:, 0] + 0.24) / 0.09) ** 2 + ((P[:, 2] - 0.72) / 0.07) ** 2 + ((P[:, 1] + 0.12) / 0.14) ** 2))
    st = noise(P, (18, 26, 230), 77, 2)
    return (d1 + 0.7 * d2) * (0.10 + 0.34 * smooth(0.45, 0.75, st))


M = compose(maps, SIZE, detail, 0.14, 0.62, wear=1.0, grime=0.95, seed=4, scuff=scuff)
if SIZE > 2048:
    M = {k: halve(v) for k, v in M.items()}
tmp = os.environ.get("TEXDIR", bpy.app.tempdir)
ims = {k: to_image("lumi_" + k, v, os.path.join(tmp, "lumi_%s.png" % k), k in ("base", "emit")) for k, v in M.items()}


def face(x, y):
    """Two round eyes, each a lit ring that thickens to one side with a small lid cut, so he looks up and a little worried."""
    out = 0
    for s in (-1, 1):
        cx, cy = s * 0.125, 0.002
        X, Y = x - cx, y - cy
        r = np.sqrt((X / 0.062) ** 2 + (Y / 0.074) ** 2)
        iris = 1 - smooth(0.97, 1.0, r)
        r2 = np.sqrt(((X + 0.010) / 0.041) ** 2 + ((Y - 0.012) / 0.049) ** 2)
        hole = 1 - smooth(0.96, 1.0, r2)
        gl = 1 - smooth(0.90, 1.0, np.sqrt(((X + 0.022) / 0.0125) ** 2 + ((Y - 0.030) / 0.0135) ** 2))
        lid = smooth(0.0, 0.003, 0.064 - Y - s * X * 0.20)
        out = np.maximum(out, np.maximum(iris * (1 - hole), gl) * lid)
        halo = np.exp(-np.maximum(r - 1, 0) * 9) * 0.07
        out = np.maximum(out, halo * (1 - hole * iris))
    m = np.abs(np.sqrt((x / 0.024) ** 2 + ((y + 0.066) / 0.020) ** 2) - 1)
    return out


VM = visor_maps(0.60, 0.40, face, seed=11)
vims = {k: to_image("lumi_visor_" + k, v, os.path.join(tmp, "lumi_visor_%s.png" % k), k in ("base", "emit")) for k, v in VM.items()}
mats = {0: pbr("lumi_body", ims, emit=3.2), VISOR: pbr("lumi_visor", vims, emit=4.0, coat=1.0), GLASS: glass_mat("lumi_glass")}
sort_materials(ALL, mats)
export(os.path.join(OUT, "lumi.glb"), ALL)
print("DONE", tris(ALL), os.path.getsize(os.path.join(OUT, "lumi.glb")) / 1e6, "MB")
