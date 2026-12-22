"""Claude's Juno. blender -b --python juno.py [-- size]   writes ../juno.glb (origin at his centre)"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lib import *

SIZE = int(sys.argv[-1]) if sys.argv[-1].isdigit() else 4096
reset()
T = [text_mask("CRADLE", 1024, 220)]
R = 0.170
rad = math.radians
HM = Helmet((0, 0, 0), (R, R, R), 2.0, (0.131, 0.082), 0.004, 2.9, segs=72)
root = bpy.data.objects.new("juno", None)
bpy.context.scene.collection.objects.link(root)
S = HM.S
G = rad(63)

b = Part("shell", (0, 0, 0))
HM.shell(b, G, n1=5, n2=9, lip=0.005, depth=0.018, gw=0.0026, gd=0.006)
HM.gasket(b, r=0.0058, back=0.0095, inset=0.007, sides=8)
b.tube([e - n * 0.0035 + i * 0.0035 for e, n, i in zip(HM.E, HM.NN, HM.inw)], 0.0024, STEEL, sides=6, closed=True)
# five factory panels and one replacement, standing over a dark inner hull with real gaps between them
lay = [(90, CREAM), (30, CREAM), (150, CREAM), (210, CREAM), (330, PATCH), (270, CREAM)]
for a, m in lay:
    b.patch(S, (rad(a), rad(103)), (rad(28.4), rad(36.5)), 0.0062, m, p=16, bevel=0.022, skirt=0.002, side=S(rad(a), rad(103)), segs=52, rings=5)
Bk = HM.fb(-1)
b.patch(Bk, (0, 0), (0.098, 0.098), 0.0066, CREAM, p=2, bevel=0.003, side=(0, -1, 0), segs=48, rings=3)
b.patch(Bk, (0, 0), (0.066, 0.066), 0.0094, GRAPH, p=2, bevel=0.003, side=(0, -1, 0), segs=44, rings=4)          # speaker grille
b.patch(Bk, (0, 0), (0.015, 0.015), 0.0112, ORANGE, p=2, bevel=0.0015, side=(0, -1, 0), segs=24, rings=2)
# light channels lying in the two upper seams
for a in (60, 120):
    b.patch(S, (rad(a), rad(97)), (rad(0.75), rad(17)), 0.0022, CYAN, p=6, bevel=0.0006, skirt=0.002, side=S(rad(a), rad(97)), segs=16, rings=1)
# brow tab and chin lamp
b.patch(S, (rad(90), rad(52)), (rad(7.5), rad(4.6)), 0.0030, GRAPH, p=6, bevel=0.0012, side=(0, 1, 1), segs=28, rings=2)
b.patch(S, (rad(90), rad(52)), (rad(4.6), rad(2.5)), 0.0046, ORANGE, p=6, bevel=0.0010, side=(0, 1, 1), segs=24, rings=2)
q = S(rad(270), rad(46)); n = HM.N(q)
b.lathe([(0.027, -0.004), (0.027, 0.0035), (0.025, 0.0055), (0.0205, 0.0055), (0.0190, 0.002), (0.0165, 0.0005), (0.012, 0.0042), (0.006, 0.0062), (0.0, 0.0068)],
        [GRAPH, GRAPH, GRAPH, DARK, STEEL, AMBER, AMBER, AMBER], o=q, axis=n, segs=32)
# lift coil at the south pole, the thing the ring hangs from
b.lathe([(0.046, -0.158), (0.046, -0.172), (0.042, -0.177), (0.030, -0.179), (0.028, -0.175), (0.020, -0.176), (0.0, -0.177)],
        [GRAPH, GRAPH, STEEL, DARK, CYAN, CYAN], segs=32)
shell = b.done(root)
visor = HM.glass("visor", back=0.0075, bulge=0.005, inset=0.007, rings=8).done(shell)

ears = []
for s, nm in ((1, "ear_l"), (-1, "ear_r")):
    e = Part(nm, (s * R, 0, 0))
    e.lathe([(0.044, -0.018), (0.044, 0.007), (0.0415, 0.010), (0.037, 0.0112), (0.0355, 0.0095), (0.0325, 0.0095), (0.031, 0.0112), (0.024, 0.0118), (0.0225, 0.0095), (0.013, 0.0085), (0.0115, 0.0112), (0.0, 0.0118)],
            [GRAPH, GRAPH, CREAM, DARK, CYAN, DARK, GRAPH, GRAPH, DARK, STEEL, STEEL], o=(s * R, 0, 0), axis=(s, 0, 0), segs=40)
    e.box((0.0045, 0.014, 0.0035), frame((s * (R + 0.0125), 0, 0), (s, 0, 0), (0, 0, 1)), GRAPH, bevel=0.001, segs=1)
    ears.append(e.done(shell))

ring = Part("ring", (0, 0, -0.222))
ring.lathe([(0.079, -0.2185), (0.0835, -0.2195), (0.0850, -0.222), (0.0835, -0.2245), (0.079, -0.2255), (0.0765, -0.2240), (0.0757, -0.222), (0.0765, -0.2200), (0.079, -0.2185)],
           [CREAM, CREAM, CREAM, CYAN, CYAN, CYAN, CYAN, CREAM], segs=72)
ring_o = ring.done(root)

ALL = [o for o in bpy.context.scene.collection.objects if o.type == 'MESH']
atlas = [o for o in ALL if o != visor]
print("TRIS", tris(ALL), {o.name: tris([o]) for o in ALL})
unwrap(atlas)
VW, VH = 0.272, 0.172
planar_uv(visor, (0, 0, HM.vc), VW, VH)
maps = bake_maps(atlas, SIZE, edge_r=0.006, ao_d=0.035)

def detail(P, N, mid):
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    cr = (mid == CREAM) & (z > -0.2)
    pa = mid == PATCH
    g = np.zeros(len(P), np.float32)
    line = lambda d, w=0.00075: 1 - smooth(w * 0.5, w * 1.5, np.abs(d))
    r = np.maximum(np.linalg.norm(P, axis=1), 1e-4)
    ph = np.arccos(np.clip(y / r, -1, 1))
    th = np.degrees(np.arctan2(z, x)) % 360
    # inset service covers on the side panels, a short seam on the bezel
    def box(ta, pa_, ht, hp, k=6):
        dt = ((th - ta + 180) % 360 - 180) * np.radians(1) * np.sin(ph) * r
        dp = (ph - rad(pa_)) * r
        q = (np.abs(dt / ht) ** k + np.abs(dp / hp) ** k) ** (1 / k)
        return (q - 1) * min(ht, hp), dt, dp
    pts = []
    for ta, pp, ht, hp in ((30, 100, 0.034, 0.036), (150, 100, 0.034, 0.036), (270, 108, 0.040, 0.026)):
        d, _, _ = box(ta, pp, ht, hp)
        g = np.maximum(g, line(d) * cr)
        for sx in (-1, 1):
            for sy in (-1, 1):
                pts.append(S(rad(ta) + sx * (ht - 0.0065) / R, rad(pp) + sy * (hp - 0.0065) / R) * (1 + 0.0062 / R))
    for a in (38, 142, 218, 322):
        g = np.maximum(g, line(((th - a + 180) % 360 - 180) * np.radians(1) * np.sin(ph) * r) * cr * (ph < rad(62)) * (y > 0))
    # the crown panel has one fine cross seam, the replacement is held on by a row of rivets
    g = np.maximum(g, line((ph - rad(118)) * r) * cr * (np.abs(th - 90) < 28))
    for k in range(7):
        t = -24 + k * 8
        for pp in (70.5, 135):
            pts.append(S(rad(330 + t), rad(pp)) * (1 + 0.0062 / R))
    for k in range(5):
        for t in (-25, 25):
            pts.append(S(rad(330 + t), rad(82 + k * 10.5)) * (1 + 0.0062 / R))
    for a in (45, 135, 225, 315):
        pts.append(Bk(0.081 * math.cos(rad(a)), 0.081 * math.sin(rad(a))) + Vector((0, -0.0066, 0)))
    ring_ = np.zeros(len(P), np.float32); dot = ring_.copy()
    for q in pts:
        d = np.sqrt((x - q.x) ** 2 + (y - q.y) ** 2 + (z - q.z) ** 2)
        ring_ = np.maximum(ring_, 1 - smooth(0.0029, 0.0034, d))
        dot = np.maximum(dot, 1 - smooth(0.0021, 0.0026, d))
    # speaker holes in rings
    rr = np.sqrt(x * x + z * z)
    aa = np.arctan2(z, x)
    H = np.zeros(len(P), np.float32)
    sp = (mid == GRAPH) & (y < -0.12) & (rr < 0.062)
    for k in range(1, 8):
        r0 = 0.0135 + k * 0.0064
        nn = round(2 * math.pi * r0 / 0.0068)
        da = (np.abs(((aa / (2 * math.pi) * nn) % 1) - 0.5)) * 2 * math.pi * r0 / nn
        d = np.sqrt(da ** 2 + (rr - r0) ** 2)
        g = np.maximum(g, sp * (1 - smooth(0.0019, 0.0025, d)))
    # brushed grain and old scratches on the replacement plate
    H += pa * (noise(P, (900, 60, 60), 5, 2) - 0.5) * 0.00010
    paint = []
    tn = ((th - 210 + 180) % 360 - 180) * np.radians(1) * np.sin(ph) * r
    st = stamp(T[0], (tn + 0.030) / 0.060, ((ph - rad(104)) * r + 0.0065) / 0.013) * cr
    paint.append((st * 0.88, "#34363a"))
    # small orange ticks by the ears
    for ta in (150, 30):
        d, dt, dp = box(ta, 131, 0.013, 0.0026, 8)
        paint.append(((1 - smooth(-0.0002, 0.0002, d)) * cr, "#cf6f26"))
    ok = np.isin(mid, (CREAM, GRAPH, PATCH))
    return {"height": H, "groove": g, "bolts": (ring_ * ok, dot * ok), "paint": paint, "emit": []}

def scuff(P, N):
    """He rode the pod down on his right side: long scorched scrapes run back from the brow there."""
    d = np.exp(-(((P[:, 0] + 0.115) / 0.055) ** 2 + ((P[:, 2] - 0.085) / 0.045) ** 2))
    return d * (0.05 + 0.40 * smooth(0.48, 0.72, noise(P, (40, 14, 420), 31, 2)))

M = compose(maps, SIZE, detail, -0.19, 0.02, wear=0.95, grime=0.75, seed=9, scuff=scuff)
if SIZE > 2048:
    M = {k: halve(v) for k, v in M.items()}
tmp = os.environ.get("TEXDIR", bpy.app.tempdir)
ims = {k: to_image("juno_" + k, v, os.path.join(tmp, "juno_%s.png" % k), k in ("base", "emit")) for k, v in M.items()}

def face(x, y):
    """Two tall soft eyes and a small lopsided smile."""
    out = np.zeros_like(x)
    for s in (-1, 1):
        X, Y = x - s * 0.046, y - 0.010
        r = (np.abs(X / 0.0135) ** 2.3 + np.abs(Y / 0.0250) ** 2.3) ** (1 / 2.3)
        out = np.maximum(out, 1 - smooth(0.96, 1.0, r))
        out = np.maximum(out, 0.06 * np.exp(-np.maximum(r - 1, 0) * 4))
    X, Y = x - 0.002, y + 0.0235
    c, s_ = math.cos(0.16), math.sin(0.16)
    X, Y = X * c + Y * s_, -X * s_ + Y * c
    d = np.abs(np.sqrt(X ** 2 + (Y - 0.004) ** 2) - 0.0135)
    sm = (1 - smooth(0.0024, 0.0029, d)) * (Y < 0.0005)
    for e in (-1, 1):
        sm = np.maximum(sm, 1 - smooth(0.0024, 0.0029, np.sqrt((X - e * 0.0130) ** 2 + (Y - 0.0005) ** 2)))
    return np.maximum(out, sm)

VM = visor_maps(VW, VH, face, pitch=0.0021, seed=23, dust=0.8)
vims = {k: to_image("juno_visor_" + k, v, os.path.join(tmp, "juno_visor_%s.png" % k), k in ("base", "emit")) for k, v in VM.items()}
sort_materials(ALL, {0: pbr("juno_body", ims, emit=3.2), VISOR: pbr("juno_visor", vims, emit=4.0, coat=1.0)})
export(os.path.join(OUT, "juno.glb"), ALL)
print("DONE", tris(ALL), os.path.getsize(os.path.join(OUT, "juno.glb")) / 1e6, "MB")
