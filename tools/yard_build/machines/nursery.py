"""The Robot Nursery's plot (systems/extras/nursery.gd, planet/sites/yard_site.gd): 5.0 x 3.4 m.

A settlers' robot yard where retired robots tend three flower beds: weathered timber edging round a
soil bed (the grass is the game's MultiMesh, YardArt.nursery_grass), a knee-high welded pipe-and-mesh
fence on the edging, a gate in the +Z side hooked back open (the gap x -0.7..0.7 the old kerbs
left), a charging hutch against the right fence with a contact plate and an amber pilot lamp, a
water trough with a standpipe, a watering can, a cable drum and the name board.

One part, "Nursery", origin at the plot's centre on the ground. What the game hangs on it:
  the NURSERY label at (2.05, 1.0, 1.535): the cream board's face is at z 1.53;
  the hutch's warm light at HUTCH_AT + (-0.1, 0.6, 0) (systems/camp/machines/nursery_model.gd).
The game's flower beds (1.96 x 0.93 m) stand at (-1.25, -0.85), (1.25, -0.85) and (-0.4, 0.75) and the
caretakers walk x -2.05..2.05, z -1.6..1.3: nothing here stands in a bed.
"""
from kit import *  # noqa: F401,F403

NAME = "nursery"
SEED = 23

HX, HZ = 2.5, 1.7
GAP = 0.7  # half the gateway
SOIL_Y = 0.05
EDGE_H = 0.17  # the timber edging's top
RAIL_LO, RAIL_HI = 0.25, 0.66
HUTCH_AT = (1.92, 0.0, 0.52)  # the hutch opens toward -X

TEALISH = mix(shade(GREEN_L, 1.2), TEAL, 0.3)  # the bench's and the lean-to's old-town enamel
ENAMEL = "worn:" + TEALISH
ENAMEL_R = "rusty:" + shade(TEALISH, 1.08)
PLATE = "steel:" + STEEL_D
GALV = "worn:" + "c3c8c9"
GALVD = "steel:" + mix(STEEL_M, STEEL, 0.5)
WIRE = "steel:" + mix(STEEL_M, STEEL, 0.35)
GREY = "c4baa8"
TIMBER = "wood:" + mix(WOODC, GREY, 0.7)
SOIL = "concrete:" + "a47a4a"


def kit_rot(normal) -> tuple:
    x, y, z = normal
    return (math.degrees(math.acos(max(-1.0, min(1.0, y)))), math.degrees(math.atan2(x, z)), 0.0)


def hexbolt(k: Kit, pos, normal=(0, 1, 0), r=0.012) -> None:
    if k.near:
        k.box((r * 1.8, r * 0.9, r * 1.8), pos, "steel:" + STEEL_M, kit_rot(normal), bevel=0, keep=True)


def corrugated(k: Kit, width, length, pos, mat, rot=(0, 0, 0), pitch=0.125, amp=0.015, t=0.007) -> None:
    """A corrugated sheet: the waves across local X, the sheet running along local Z, centred."""
    if k.far:
        k.box((width, 2 * amp + t, length), pos, mat, rot, bevel=0, keep=True)
        return
    if k.low:
        pitch *= 2.4
    n = max(2, round(width / pitch))
    p = width / n
    top = []
    for i in range(n):
        x0 = -width / 2 + i * p
        top += [(x0, amp), (x0 + 0.28 * p, amp), (x0 + 0.5 * p, -amp), (x0 + 0.78 * p, -amp)]
    top.append((width / 2, amp))
    poly = [(x, y - t) for x, y in top] + top[::-1]
    k.prism(poly, length, pos, mat, rot, keep=True, crease=65.0)


def mesh_panel(k: Kit, x0: float, x1: float, y0: float, y1: float, cell=0.14) -> None:
    """Welded wire mesh in the local XY plane (z 0) between two rails and two posts."""
    if k.far:
        return
    w = 0.008 if k.near else 0.012
    step = cell if k.near else cell * 2
    n = max(1, round((x1 - x0) / step))
    for i in range(1, n):
        x = x0 + (x1 - x0) * i / n
        k.box((w, y1 - y0, w), (x, (y0 + y1) / 2, 0), WIRE, bevel=0, keep=True, faces="xXzZ")
    m = max(1, round((y1 - y0) / step))
    for j in range(1, m):
        y = y0 + (y1 - y0) * j / m
        k.box((x1 - x0, w, w), ((x0 + x1) / 2, y, 0), WIRE, bevel=0, keep=True, faces="YzZ" if k.near else "zZ")


def run(k: Kit, a, b, i0: int, end_post=(False, False)) -> None:
    """Edging and fence from a to b (x, z). The corner and gate posts are placed by build()."""
    dx, dz = b[0] - a[0], b[1] - a[1]
    ln = math.hypot(dx, dz)
    k.push((a[0], 0, a[1]), (0, math.degrees(math.atan2(-dz, dx)), 0))
    # the edging: sleepers butted end to end, none quite square to the next
    n = max(1, round(ln / 1.05))
    if k.far:
        k.box((ln, EDGE_H, 0.14), (ln / 2, EDGE_H / 2, 0), TIMBER, bevel=0, keep=True)
    else:
        for i in range(n):
            j = (i0 + i * 3) % 7
            tone = mix(WOODC, GREY, (0.78, 0.62, 0.86, 0.7, 0.58, 0.8, 0.66)[j])
            yaw = (0.9, -0.7, 0.3, -1.1, 0.6, -0.4, 1.0)[j]
            h = EDGE_H + (0.0, -0.008, 0.004, -0.004, 0.006, -0.01, 0.002)[j]
            k.box((ln / n - 0.014, h, 0.14), (ln * (i + 0.5) / n, h / 2, 0), "wood:" + tone, (0, yaw, 0), bevel=0.014, keep=True)
            if i:  # a strap over each butt joint
                x = ln * i / n
                k.box((0.2, 0.006, 0.08), (x, EDGE_H + 0.002, 0), GALVD, bevel=0, keep=False, faces="xXYzZ")
                for sx in (-1, 1):
                    hexbolt(k, (x + sx * 0.07, EDGE_H + 0.008, 0), r=0.011)
            # a steel peg driven in on the outside holds it
            k.box((0.035, 0.2, 0.012), (ln * (i + 0.5) / n + ln / n * (0.3, -0.22, 0.12)[j % 3], 0.085, -0.077), "rust:" + mix(RUST, STEEL, 0.5), bevel=0, keep=False, faces="xXYz")
    # posts between the ends, the two rails, the mesh
    spans = max(1, round(ln / 1.25))
    xs = [ln * i / spans for i in range(spans + 1)]
    for i, x in enumerate(xs):
        if 0 < i < spans:
            post(k, x, 0, 0.70)
    if k.far:
        k.box((ln, 0.04, 0.04), (ln / 2, RAIL_HI, 0), ENAMEL, bevel=0, keep=True)
    else:
        for y, r in ((RAIL_HI, 0.021), (RAIL_LO, 0.017)):
            k.cyl(r, ln, (ln / 2, y, 0), ENAMEL, (0, 0, 90), bevel=0, seg=6, keep=True)
        for i in range(spans):
            mesh_panel(k, xs[i] + 0.02, xs[i + 1] - 0.02, RAIL_LO, RAIL_HI)
    k.pop()


def post(k: Kit, x: float, z: float, top: float, r=0.026, mat=ENAMEL) -> None:
    """A pipe post let into the edging, capped."""
    k.cyl(r, top - EDGE_H, (x, (top + EDGE_H) / 2, z), mat, bevel=0, seg=6, keep=True)
    k.cyl(r + 0.006, 0.012, (x, top + 0.004, z), GALVD, bevel=0, seg=6, keep=False)


def build(k: Kit) -> None:
    k.part("Nursery")
    soil(k)
    fence(k)
    gate(k)
    board(k)
    trough(k)
    reel(k)
    k.push(HUTCH_AT, (0, -90, 0))
    hutch(k)
    k.pop()
    feed(k)


def soil(k: Kit) -> None:
    if k.far:
        k.box((2 * HX - 0.1, 0.06, 2 * HZ - 0.1), (0, 0.02, 0), SOIL, bevel=0, keep=True, faces="Y")
        return
    nx, nz = (5, 3) if k.near else (2, 1)
    w, d = (2 * HX - 0.1) / nx, (2 * HZ - 0.1) / nz
    for i in range(nx):
        for j in range(nz):
            tone = shade("a47a4a", (1.0, 0.93, 1.06, 0.97, 1.03)[(i * 2 + j * 3) % 5])
            k.box((w, 0.06, d), (-HX + 0.05 + (i + 0.5) * w, 0.02, -HZ + 0.05 + (j + 0.5) * d), "concrete:" + tone, bevel=0, keep=True, faces="Y")
    # the worn threshold in the gateway: two planks let into the ground
    for z in (HZ - 0.07, HZ + 0.075):
        k.box((2 * GAP - 0.1, 0.05, 0.135), (0, 0.027, z), "wood:" + mix(WOODC, GREY, 0.5 if z < HZ else 0.68), bevel=0.008, keep=1)


def fence(k: Kit) -> None:
    run(k, (-HX, -HZ), (HX, -HZ), 0)
    run(k, (-HX, HZ), (-HX, -HZ), 2)
    run(k, (HX, -HZ), (HX, HZ), 4)
    run(k, (-GAP, HZ), (-HX, HZ), 1)
    run(k, (HX, HZ), (GAP, HZ), 5)
    for sx in (-1, 1):
        for sz in (-1, 1):
            post(k, sx * HX, sz * HZ, 0.76, r=0.032)
    # the gate posts: square tube set in the ground, capped
    for sx in (-1, 1):
        x = sx * (GAP + 0.01)
        k.box((0.075, 0.96, 0.075), (x, 0.48, HZ), ENAMEL, bevel=0.01, keep=True)
        k.box((0.13, 0.11, 0.13), (x, 0.055, HZ), "concrete:" + CREAM_D, bevel=0.012, keep=1)
        k.box((0.09, 0.012, 0.09), (x, 0.965, HZ), PLATE, bevel=0, keep=False)
        k.box((0.086, 0.2, 0.086), (x, 0.24, HZ), ENAMEL_R, bevel=0, keep=False)
    # the striker the gate's bolt closes into, on the right post
    k.box((0.012, 0.1, 0.05), (GAP - 0.033, 0.6, HZ + 0.02), PLATE, bevel=0, keep=False)


def gate(k: Kit) -> None:
    """One leaf on the left post, swung right back against the fence and held by its drop bolt."""
    open_deg = 166.0
    k.push((-GAP - 0.035, 0, HZ + 0.065), (0, -open_deg, 0))
    x0, x1, y0, y1 = 0.03, 1.36, 0.13, 0.80
    if k.far:
        for y in (y0, y1):
            k.box((x1 - x0, 0.04, 0.04), ((x0 + x1) / 2, y, 0), ENAMEL, bevel=0, keep=True, faces="yYzZ")
        k.pop()
        return
    xm = (x0 + x1) / 2
    k.tube([(xm, y0, 0), (x1, y0, 0), (x1, y1, 0), (x0, y1, 0), (x0, y0, 0), (xm, y0, 0)], 0.021, ENAMEL, seg=6, keep=True, bend=0.05)
    k.cyl(0.015, y1 - y0, (xm, (y0 + y1) / 2, 0), ENAMEL, bevel=0, seg=6, keep=1)  # the middle stile
    # a flat brace from the low hinge corner up to the latch corner
    ln = math.hypot(x1 - x0, y1 - y0)
    k.box((ln - 0.08, 0.035, 0.006), (xm, (y0 + y1) / 2, 0.012), ENAMEL_R, (0, 0, math.degrees(math.atan2(y1 - y0, x1 - x0))), bevel=0, keep=1)
    mesh_panel(k, x0 + 0.02, xm - 0.015, y0 + 0.02, y1 - 0.02)
    mesh_panel(k, xm + 0.015, x1 - 0.02, y0 + 0.02, y1 - 0.02)
    for y in (0.24, 0.70):  # hinges: a pin on the post, an eye on the leaf
        k.cyl(0.016, 0.07, (-0.012, y, 0), "steel:" + STEEL_M, bevel=0, seg=8, keep=False)
        k.box((0.06, 0.03, 0.008), (0.0, y, -0.03), PLATE, (0, 30, 0), bevel=0, keep=False)
    # the slide bolt with its orange knob, and the drop bolt that holds the leaf open
    k.box((0.2, 0.05, 0.008), (x1 - 0.13, 0.6, 0.024), PLATE, bevel=0, keep=False)
    k.cyl(0.009, 0.24, (x1 - 0.1, 0.6, 0.036), "steel:" + STEEL, (0, 0, 90), bevel=0, seg=6, keep=False)
    k.cyl(0.016, 0.03, (x1 - 0.14, 0.6, 0.055), "paint:" + ORANGE, (90, 0, 0), bevel=0, seg=8, keep=False)
    k.tube([(x1 - 0.06, 0.5, 0.03), (x1 - 0.02, 0.5, 0.03), (x1 - 0.02, 0.015, 0.03)], 0.009, "steel:" + STEEL, seg=6, keep=False, bend=0.02)
    for y in (0.2, 0.4):
        k.box((0.03, 0.03, 0.012), (x1 - 0.02, y, 0.027), PLATE, bevel=0, keep=False)
    k.pop()


def board(k: Kit) -> None:
    """The name board inside the front-right fence. Its face (z 1.53) carries the game's label."""
    cx, z = HX - 0.45, HZ - 0.2
    for sx in (-1, 1):
        k.cyl(0.021, 1.2 - SOIL_Y, (cx + sx * 0.4, (1.2 + SOIL_Y) / 2, z - 0.045), GALV, bevel=0, seg=8, keep=True)
        k.cyl(0.027, 0.012, (cx + sx * 0.4, 1.204, z - 0.045), PLATE, bevel=0, seg=8, keep=False)
        for y in (0.88, 1.12):  # saddle clamps
            k.box((0.075, 0.03, 0.01), (cx + sx * 0.4, y, z - 0.07), PLATE, bevel=0, keep=False)
    for y in (0.88, 1.12):
        k.box((0.9, 0.03, 0.02), (cx, y, z - 0.012), PLATE, bevel=0, keep=False)
    k.box((0.96, 0.4, 0.05), (cx, 1.0, z + 0.005), "paint:" + CREAM, bevel=0.012, keep=True)
    # a pressed teal rim: four strips standing just proud of the face's edge
    for sy in (-1, 1):
        k.box((0.98, 0.028, 0.062), (cx, 1.0 + sy * 0.196, z + 0.005), "worn:" + TEAL, bevel=0.006, keep=1)
    for sx in (-1, 1):
        k.box((0.028, 0.42, 0.062), (cx + sx * 0.486, 1.0, z + 0.005), "worn:" + TEAL, bevel=0.006, keep=1)
        for sy in (-1, 1):
            hexbolt(k, (cx + sx * 0.435, 1.0 + sy * 0.15, z + 0.03), (0, 0, 1), 0.008)


def trough(k: Kit) -> None:
    """A galvanised trough along the left fence, a standpipe and tap over it, the watering can."""
    x, z, w, h, ln, t = -HX + 0.36, 0.78, 0.38, 0.36, 0.95, 0.012
    y0 = SOIL_Y
    if k.far:
        k.box((w, h, ln), (x, y0 + h / 2, z), GALV, bevel=0, keep=True)
        return
    for sx in (-1, 1):
        k.box((t, h, ln), (x + sx * (w - t) / 2, y0 + h / 2, z), GALV, bevel=0, keep=True)
        k.box((0.03, 0.02, ln + 0.03), (x + sx * (w / 2), y0 + h - 0.006, z), GALV, bevel=0, keep=False)  # the rolled rim
    for sz in (-1, 1):
        k.box((w - 2 * t, h, t), (x, y0 + h / 2, z + sz * (ln - t) / 2), GALV, bevel=0, keep=True)
        k.box((w + 0.03, 0.02, 0.03), (x, y0 + h - 0.006, z + sz * (ln / 2)), GALV, bevel=0, keep=False)
    k.box((w - 2 * t, 0.01, ln - 2 * t), (x, y0 + h - 0.075, z), "rubber:" + mix(NAVY, RUBBER, 0.5), bevel=0, keep=True, faces="Y")  # the water
    for dz in (-0.3, 0.3):  # two timber bearers under it
        k.box((w + 0.08, 0.035, 0.08), (x, y0 + 0.012, z + dz), TIMBER, bevel=0, keep=False)
    k.box((0.012, h * 0.7, 0.05), (x + w / 2 + 0.002, y0 + h * 0.5, z), "rusty:" + CREAM_D, bevel=0, keep=False)  # a seam strap
    # the standpipe up a timber stake at the trough's back end, its tap over the water
    sx_, sz_ = x - 0.05, z - ln / 2 - 0.09
    k.box((0.06, 0.82, 0.06), (sx_ - 0.055, y0 + 0.41, sz_), TIMBER, bevel=0.008, keep=1)
    k.tube([(sx_, y0, sz_), (sx_, 0.72, sz_), (sx_, 0.72, sz_ + 0.2)], 0.016, "steel:" + COPPER, seg=8, keep=1, bend=0.04)
    for y in (0.3, 0.6):
        k.box((0.012, 0.03, 0.06), (sx_ - 0.02, y, sz_ + 0.012), PLATE, bevel=0, keep=False)
    k.cyl(0.022, 0.06, (sx_, 0.72, sz_ + 0.21), "steel:" + BRASS, (90, 0, 0), bevel=0, seg=8, keep=False)
    k.cyl(0.011, 0.05, (sx_, 0.692, sz_ + 0.23), "steel:" + BRASS, bevel=0, seg=6, keep=False)
    k.cyl(0.006, 0.03, (sx_, 0.75, sz_ + 0.21), "steel:" + STEEL_M, bevel=0, seg=5, keep=False)
    k.box((0.07, 0.008, 0.016), (sx_, 0.768, sz_ + 0.21), "paint:" + ORANGE, (0, 25, 0), bevel=0, keep=False)
    # the watering can by the gateway: galvanised, a long spout with a rose, a hoop handle
    cx, cz = -HX + 0.62, HZ - 0.36
    k.push((cx, y0, cz), (0, 35, 0))
    k.lathe([(0.1, 0.0), (0.108, 0.012), (0.108, 0.2), (0.1, 0.215), (0.09, 0.215), (0.09, 0.205), (0.0, 0.205)], (0, 0, 0), GALV, seg=12, keep=1, crease=30.0)
    k.cyl(0.11, 0.012, (0, 0.11, 0), "steel:" + STEEL_M, bevel=0, seg=12, keep=False)
    k.tube([(0.09, 0.05, 0), (0.3, 0.24, 0)], 0.016, GALV, seg=6, keep=1, bend=0)
    k.cyl(0.04, 0.025, (0.31, 0.249, 0), "steel:" + BRASS, (0, 0, -48), bevel=0, seg=8, r_top=0.03, keep=False)
    k.tube([(-0.1, 0.06, 0), (-0.2, 0.1, 0), (-0.2, 0.24, 0), (-0.06, 0.3, 0), (0.07, 0.21, 0)], 0.009, GALV, seg=5, keep=False, bend=0.05)
    k.pop()


def reel(k: Kit) -> None:
    """A timber cable drum on its flanges by the back fence: the hutch's feed comes off it."""
    x, z, r = 0.0, -HZ + 0.3, 0.26
    y = SOIL_Y + r
    mat = "wood:" + mix(WOODC, GREY, 0.45)
    for sx in (-1, 1):
        k.cyl(r, 0.028, (x + sx * 0.135, y, z), mat, (0, 0, 90), bevel=0, seg=14, keep=True)
        k.cyl(0.05, 0.012, (x + sx * 0.153, y, z), PLATE, (0, 0, 90), bevel=0, seg=8, keep=False)
    k.cyl(0.185, 0.24, (x, y, z), "rubber:" + RUBBER, (0, 0, 90), bevel=0, seg=12, keep=1)
    if k.near:  # the lay of the cable: a few turns standing proud
        for dx in (-0.07, 0.0, 0.07):
            k.lathe([(0.191, -0.014), (0.191, 0.014)], (x + dx, y, z), "rubber:" + shade(GRAPHITE, 1.15), (0, 0, 90), seg=12, keep=True, caps=False)
    for sx in (-1, 1):  # chocks
        k.prism([(0, 0), (0.1, 0), (0, 0.06)], 0.05, (x + sx * 0.135, SOIL_Y, z + 0.2), TIMBER, (0, -90, 0), keep=False)


def feed(k: Kit) -> None:
    """The cable off the drum: along the back edging, up the right side, into the hutch's back."""
    if not k.near:
        return
    y = SOIL_Y + 0.014
    bx = HUTCH_AT[0] + 0.445  # behind the hutch's back boards
    k.tube([(0.1, SOIL_Y + 0.08, -HZ + 0.12), (0.3, y, -HZ + 0.14), (1.2, y, -HZ + 0.17), (bx - 0.1, y, -HZ + 0.15), (bx, y, -HZ + 0.4), (bx + 0.01, y, -0.02),
        (bx, y, HUTCH_AT[2] + 0.36), (bx, 0.3, HUTCH_AT[2] + 0.38), (bx, 0.74, HUTCH_AT[2] + 0.38)], 0.013, "rubber:" + RUBBER, seg=5, keep=False, bend=0.06)
    for z in (-0.9, -0.1):  # staples
        k.box((0.05, 0.012, 0.02), (bx + 0.005, y + 0.012, z), PLATE, bevel=0, keep=False)


def hutch(k: Kit) -> None:
    """The charging hutch in its own space: 1.4 m wide (X), 0.9 m deep, open toward +Z."""
    pitch = 11.0
    s, c = math.sin(math.radians(pitch)), math.cos(math.radians(pitch))
    roof_y = 1.3

    def under(z: float, yr: float) -> float:
        zr = (z + yr * s) / c
        return roof_y + yr * c + zr * s

    px, pz = 0.63, 0.36
    # a cast slab, its front edge worn
    k.box((1.42, 0.07, 0.92), (0, SOIL_Y + 0.02, 0), "concrete:" + CREAM_D, bevel=0.012, keep=True)
    for x in (-px, px):
        for z in (-pz, pz):
            top = under(z, -0.11) - 0.004
            k.box((0.07, top - 0.09, 0.07), (x, (top + 0.09) / 2, z), ENAMEL, bevel=0.009, keep=True)
            k.box((0.15, 0.012, 0.15), (x, 0.096, z), PLATE, bevel=0, keep=False)
            for bx in (-1, 1):
                hexbolt(k, (x + bx * 0.052, 0.105, z + bx * 0.052), r=0.009)
            k.box((0.08, 0.16, 0.08), (x, 0.2, z), ENAMEL_R, bevel=0, keep=False)
    # the roof: rafters on the posts, two timber purlins, two lapped sheets
    k.push((0, roof_y, 0), (-pitch, 0, 0))
    for x in (-px, px):
        k.box((0.05, 0.07, 1.04), (x, -0.075, 0), ENAMEL, bevel=0, keep=True)
    for i, z in enumerate((-0.36, 0.38)):
        k.box((1.5, 0.04, 0.05), (0.01 if i else -0.01, -0.02, z), TIMBER, bevel=0, keep=1)
    corrugated(k, 0.8, 1.1, (-0.37, 0.022, 0), "rusty:" + shade(TEALISH, 1.05), pitch=0.16)
    corrugated(k, 0.8, 1.08, (0.37, 0.032, -0.01), GALV, pitch=0.16)
    k.box((1.56, 0.012, 0.08), (0, 0.05, 0.535), PLATE, bevel=0, keep=1)  # flashing on the high edge
    k.box((1.56, 0.09, 0.02), (0, -0.04, 0.565), "worn:" + CREAM_D, bevel=0.005, keep=True)  # the fascia board
    k.pop()
    # knee braces on the front posts
    ftop = under(pz, -0.11) - 0.02
    for sx in (-1, 1):
        a = (sx * px, ftop - 0.26, pz + 0.04)
        ln = math.hypot(0.24, 0.24)
        k.box((ln, 0.035, 0.008), (sx * (px - 0.12), ftop - 0.14, pz + 0.039), ENAMEL_R, (0, 0, sx * -45), bevel=0, keep=False)
        hexbolt(k, (a[0], a[1], pz + 0.046), (0, 0, 1), 0.01)
    k.box((1.19, 0.06, 0.04), (0, ftop - 0.03, pz), ENAMEL, bevel=0, keep=1)  # the front header
    # the back wall: boards on two girts
    wz = -pz - 0.047
    for y in (0.3, 0.98):
        k.box((1.33, 0.05, 0.035), (0, y, -pz - 0.018), ENAMEL, bevel=0, keep=False)
    if k.far:
        k.box((1.3, 1.0, 0.022), (0, 0.61, wz), TIMBER, bevel=0, keep=True)
    else:
        n = 8 if k.near else 3
        w = 1.3 / n
        for i in range(n):
            hgt = 1.0 + (0.02, -0.015, 0.03, 0.0, -0.03, 0.015, 0.025, -0.01)[i % 8]
            tone = mix(WOODC, GREY, (0.74, 0.6, 0.84, 0.66, 0.55, 0.78, 0.64)[(i * 3) % 7])
            mat = "wood:" + tone
            if k.near and i == 5:
                mat = "worn:" + CREAM_D  # one board from somewhere else
            k.box((w + 0.004, hgt, 0.022), (-0.65 + (i + 0.5) * w, 0.11 + hgt / 2, wz - 0.003 * (i % 2)), mat, bevel=0, keep=True)
    # the left end: a corrugated half wall keeps the weather off the shelf
    k.box((0.035, 0.04, 0.66), (-px, 0.74, 0), ENAMEL, bevel=0, keep=False)
    k.box((0.035, 0.04, 0.66), (-px, 0.2, 0), ENAMEL, bevel=0, keep=False)
    if k.far:
        k.box((0.02, 0.68, 0.66), (-px - 0.03, 0.47, 0), "rusty:" + shade(TEALISH, 0.95), bevel=0, keep=True)
    else:
        corrugated(k, 0.66, 0.68, (-px - 0.03, 0.47, 0), "rusty:" + shade(TEALISH, 0.95), (-90, 90, 0), pitch=0.165)
    # --- the charging plate: a steel ring let into the slab, a rubber mat, an amber ring that glows ---
    py = SOIL_Y + 0.055
    k.cyl(0.4, 0.03, (0.12, py + 0.012, 0.02), "steel:" + STEEL_D, bevel=0.008, seg=16, keep=True)
    k.cyl(0.33, 0.012, (0.12, py + 0.03, 0.02), "tread:" + STEEL_M, bevel=0, seg=16, keep=1)
    ring = [(0.325, 0.0), (0.325, 0.008), (0.378, 0.008), (0.378, 0.0)]
    k.lathe(ring, (0.12, py + 0.024, 0.02), "lamp:" + WARM, seg=16, keep=True, caps=False, crease=20.0)
    if k.near:
        for a in range(3):  # contact studs
            ang = math.radians(90 + 120 * a)
            k.cyl(0.03, 0.014, (0.12 + 0.2 * math.cos(ang), py + 0.04, 0.02 + 0.2 * math.sin(ang)), "steel:" + COPPER, bevel=0.004, seg=8, keep=True)
    # --- the charger on the back wall: a cream enamel box, an amber pilot lamp, a lead on its hook ---
    cx, cy, cz = 0.4, 0.78, -pz - 0.036 + 0.065
    k.box((0.3, 0.38, 0.13), (cx, cy, cz), "paint:" + CREAM, bevel=0.014, keep=True)
    k.box((0.25, 0.22, 0.01), (cx, cy - 0.055, cz + 0.066), "panel:" + CREAM_D, bevel=0, fit=True, keep=False)
    k.box((0.3, 0.02, 0.15), (cx, cy + 0.195, cz + 0.008), "worn:" + TEAL, bevel=0, keep=False)  # a drip hood
    k.cyl(0.024, 0.014, (cx - 0.07, cy + 0.12, cz + 0.07), "steel:" + STEEL_D, (90, 0, 0), bevel=0, seg=10, keep=False)
    k.dome(0.018, (cx - 0.07, cy + 0.12, cz + 0.074), "pilot:" + AMBER, (90, 0, 0), seg=8, rings=3, keep=1)
    k.box((0.07, 0.045, 0.006), (cx + 0.055, cy + 0.12, cz + 0.068), "steel:" + shade(IRON, 0.8), bevel=0, keep=False)  # a meter window
    k.vent(0.16, 0.05, (cx, cy - 0.15, cz + 0.066), "paint:" + CREAM_D, slats=2, depth=0.014)
    k.tube([(cx + 0.1, cy - 0.19, cz), (cx + 0.1, 0.16, cz), (cx + 0.1, 0.105, cz + 0.08), (0.34, 0.1, 0.02 - 0.3)], 0.014, "steel:" + STEEL_M, seg=5, keep=1, bend=0.04)
    # the hand lead: orange grip on a hook, its rubber cable looping down from the box
    hx_ = cx - 0.22
    k.tube([(hx_, cy + 0.06, cz - 0.05), (hx_, cy + 0.06, cz + 0.03), (hx_, cy + 0.1, cz + 0.03)], 0.007, "steel:" + STEEL, seg=5, keep=False, bend=0.012)
    k.cyl(0.02, 0.12, (hx_, cy - 0.01, cz + 0.03), "paint:" + ORANGE, bevel=0.005, seg=8, keep=1)
    k.cyl(0.013, 0.05, (hx_, cy - 0.09, cz + 0.03), "steel:" + BRASS, bevel=0, seg=6, keep=False)
    k.tube([(hx_, cy + 0.05, cz + 0.03), (hx_ - 0.02, cy + 0.1, cz + 0.035), (hx_ - 0.08, cy - 0.3, cz + 0.02), (hx_ + 0.04, cy - 0.42, cz), (cx - 0.1, cy - 0.3, cz - 0.02), (cx - 0.1, cy - 0.19, cz)],
        0.009, "rubber:" + RUBBER, seg=5, keep=False, bend=0.05)
    # the bulkhead lamp under the front purlin is the pilot's big brother: caged, amber
    k.push((0, under(0.3, -0.045), 0.3), (-pitch, 0, 0))
    k.box((0.16, 0.02, 0.1), (0, -0.01, 0), PLATE, bevel=0, keep=False)
    k.box((0.12, 0.045, 0.07), (0, -0.04, 0), "lamp:" + WARM, bevel=0, keep=True)
    if k.near:
        for x in (-0.03, 0.03):
            k.box((0.006, 0.05, 0.08), (x, -0.042, 0), PLATE, bevel=0, keep=True)
        k.box((0.13, 0.006, 0.08), (0, -0.066, 0), PLATE, bevel=0, keep=True, faces="xXzZ")
    k.pop()
    # --- the shelf on the back wall: toolbox, oil can, parts tray ---
    sy, sz = 0.66, -pz + 0.085
    k.box((0.78, 0.028, 0.24), (-0.22, sy, sz), "wood:" + shade(WOODC, 0.92), bevel=0.006, keep=1)
    for x in (-0.52, 0.08):
        k.prism([(0, 0), (0.2, 0), (0, -0.2)], 0.008, (x, sy - 0.014, -pz - 0.035 + 0.02), PLATE, (0, -90, 0), keep=False)
    ty = sy + 0.014
    # the toolbox: teal enamel, a lid seam, two latches, a fold-down handle
    k.push((-0.36, ty, sz), (0, 4, 0))
    k.box((0.38, 0.13, 0.17), (0, 0.065, 0), "chipped:" + TEAL, bevel=0.01, keep=1)
    k.box((0.39, 0.035, 0.18), (0, 0.143, 0), "worn:" + TEAL_D, bevel=0, keep=False)
    for x in (-0.12, 0.12):
        k.box((0.035, 0.05, 0.008), (x, 0.115, 0.091), "steel:" + STEEL, bevel=0, keep=False)
    k.tube([(-0.08, 0.16, 0), (-0.08, 0.185, 0.03), (0.08, 0.185, 0.03), (0.08, 0.16, 0)], 0.007, "steel:" + STEEL, seg=5, keep=False, bend=0.015)
    k.pop()
    # the oil can: a squat drum, a cone, a long thin spout, a thumb pump
    k.push((-0.06, ty, sz + 0.01), (0, -30, 0))
    k.lathe([(0.05, 0.0), (0.055, 0.008), (0.055, 0.07), (0.05, 0.08), (0.012, 0.125), (0.012, 0.14), (0.0, 0.14)], (0, 0, 0), "rusty:" + ORANGE, seg=10, keep=False, crease=30.0)
    k.tube([(0, 0.135, 0), (0.03, 0.2, 0), (0.17, 0.23, 0)], 0.005, "steel:" + BRASS, seg=5, keep=False, bend=0.02)
    k.tube([(-0.03, 0.1, 0), (-0.075, 0.13, 0), (-0.075, 0.05, 0)], 0.005, "steel:" + STEEL, seg=5, keep=False, bend=0.015)
    k.pop()
    # the parts tray: a pressed steel pan with what came off the last robot
    k.push((0.06, ty, sz + 0.01), (0, -8, 0))
    k.box((0.2, 0.008, 0.15), (0, 0.004, 0), "steel:" + STEEL_M, bevel=0, keep=False)
    for sx in (-1, 1):
        k.box((0.008, 0.035, 0.15), (sx * 0.1, 0.0175, 0), "steel:" + STEEL_M, bevel=0, keep=False)
        k.box((0.2, 0.035, 0.008), (0, 0.0175, sx * 0.075), "steel:" + STEEL_M, bevel=0, keep=False)
    k.cyl(0.03, 0.012, (-0.04, 0.016, 0.02), "steel:" + BRASS, bevel=0, seg=8, keep=False)  # a gear blank
    k.cyl(0.018, 0.03, (0.04, 0.025, -0.02), "steel:" + STEEL, bevel=0, seg=6, keep=False)  # a bush
    k.cyl(0.012, 0.06, (0.03, 0.02, 0.04), "steel:" + COPPER, (0, 20, 90), bevel=0, seg=6, keep=False)
    k.pop()
    # a rag on a nail, a broom of offcuts leaning in the corner would be clutter: one folded cloth
    k.box((0.14, 0.03, 0.1), (-0.52, ty + 0.145 + 0.03, sz), "cloth:" + mix(CREAM, WOODC, 0.3), (0, 12, 0), bevel=0, keep=False)
