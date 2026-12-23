"""The lean-to over the landing yard's workbench (YardArt.dress_board, planet/sites/yard_site.gd).

An old-town shelter: square steel posts in chipped teal enamel on bolted base plates, rafters in
saddles, timber purlins, lapped corrugated sheets that fall to a gutter at the back, a boarded back
wall and a corrugated half wall on the left. It opens toward +Z; the settlers' workbench stands
under it at z -0.65 (assets/yard/workbench.glb: x -1.17..1.33, z -1.12..-0.06, 2.15 m tall).

Three parts, each in the space of the game node that holds it:
  Shelter      the "Frame" node (the shack's origin, on the ground): posts at x +-1.6, z 1.0 and -1.1
               (the game's post colliders), the back wall at z -1.15 (BackBody), the roof.
  ShelterSide  the "Side" node at (-1.62, 0.8, -0.45): the half wall, 1.6 m high (SideBody).
  ShelterBulb  the "Bulb" node at (0, 2.15, -0.4): the work lamp under the purlin (lamp surface).
The roof's raised front edge is at y 2.54, z 1.3: the workbench's picture sign stands on it
(YardSite.SIGN_ON_ROOF).
"""
from kit import *  # noqa: F401,F403

NAME = "shelter"
SEED = 11

TEALISH = mix(shade(GREEN_L, 1.2), TEAL, 0.3)  # the bench's old-town enamel, sun-faded
ENAMEL = "worn:" + TEALISH
ENAMEL_R = "rusty:" + shade(TEALISH, 1.08)
PLATE = "steel:" + STEEL_D
GALV = "worn:" + "c3c8c9"
GREY = "b3aa9a"  # sun-bleached timber
TIMBER = "wood:" + mix(WOODC, GREY, 0.62)

# The roof's plane (the top of the purlins): through (0, ROOF_Y, 0), rising 6 degrees to the front.
ROOF_Y = 2.36
PITCH = 6.0
_S, _C = math.sin(math.radians(PITCH)), math.cos(math.radians(PITCH))
RAFTER_H = 0.12
PURLIN_H = 0.09
PURLINS = (-1.30, -0.407, 0.45, 1.22)  # along the slope; the second carries the lamp
SIDE_AT = (-1.62, 0.8, -0.45)
BULB_AT = (0.0, 2.15, -0.4)


def rp(x: float, yr: float, zr: float) -> tuple:
    """A point of the roof's space in the shelter's."""
    return (x, ROOF_Y + yr * _C + zr * _S, -yr * _S + zr * _C)


def under(z: float, yr: float) -> float:
    """The height, above shelter z, of the roof-space level yr."""
    zr = (z + yr * _S) / _C
    return ROOF_Y + yr * _C + zr * _S


def bar(k: Kit, a, b, mat, w=0.045, t=0.012, keep=None, bevel=0.0) -> None:
    """A flat bar from a to b, its face square to the plane it leans in."""
    a, b = np.asarray(a, dtype=float), np.asarray(b, dtype=float)
    d = b - a
    ln = float(np.linalg.norm(d))
    yaw = math.degrees(math.atan2(d[0], d[2]))
    pitch = math.degrees(math.atan2(-d[1], math.hypot(d[0], d[2])))
    k.box((t, w, ln), tuple((a + b) / 2), mat, (pitch, yaw, 0), bevel=bevel, keep=keep)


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


def screw(k: Kit, pos, normal=(0, 1, 0), r=0.011) -> None:
    if k.near:
        k.cyl(r, 0.012, pos, "steel:" + STEEL_M, kit_rot(normal), bevel=0, seg=4, keep=True)


def hexbolt(k: Kit, pos, normal=(0, 1, 0), r=0.013) -> None:
    if k.near:
        k.cyl(r, r * 0.9, pos, "steel:" + STEEL_M, kit_rot(normal), bevel=0, seg=6, keep=True)


def bolts4(k: Kit, c, du, dv, normal, r=0.013) -> None:
    c, du, dv = (np.asarray(q, dtype=float) for q in (c, du, dv))
    for su in (-1, 1):
        for sv in (-1, 1):
            hexbolt(k, c + su * du + sv * dv, normal, r)


def kit_rot(normal) -> tuple:
    x, y, z = normal
    return (math.degrees(math.acos(max(-1.0, min(1.0, y)))), math.degrees(math.atan2(x, z)), 0.0)


def post(k: Kit, x: float, z: float) -> None:
    """A 110 mm square post on a bolted base plate, up into the rafter's saddle."""
    top = under(z, -(PURLIN_H + RAFTER_H)) - 0.004
    k.box((0.27, 0.018, 0.27), (x, 0.009, z), PLATE, bevel=0.004, keep=1)
    bolts4(k, (x, 0.024, z), (0.1, 0, 0), (0, 0, 0.1), (0, 1, 0), 0.015)
    k.box((0.11, top - 0.2, 0.11), (x, top / 2 + 0.1, z), ENAMEL, bevel=0.012, keep=True)
    k.box((0.122, 0.24, 0.122), (x, 0.24, z), ENAMEL_R, bevel=0.01)  # the repainted, rusting foot sleeve
    if k.near:
        # stiffeners at the foot
        k.prism([(0, 0), (0.055, 0), (0, 0.1)], 0.008, (x + 0.061, 0.018, z), ENAMEL_R, keep=True)
        k.prism([(0, 0), (0, 0.1), (-0.055, 0)], 0.008, (x - 0.061, 0.018, z), ENAMEL_R, keep=True)


def build(k: Kit) -> None:
    shelter(k)
    side(k)
    bulb(k)


def shelter(k: Kit) -> None:
    k.part("Shelter")
    sx_posts = (-1.6, 1.6)
    for x in sx_posts:
        post(k, x, 1.0)
        post(k, x, -1.1)
    # --- the roof's own space: rafters, saddles, purlins, sheets ---------------------------------
    k.push((0, ROOF_Y, 0), (-PITCH, 0, 0))
    ry = -(PURLIN_H + RAFTER_H / 2)
    for x in sx_posts:
        k.box((0.06, RAFTER_H, 2.84), (x, ry, -0.03), ENAMEL, bevel=0.01, keep=True)
        k.box((0.085, 0.012, 2.84), (x, ry - RAFTER_H / 2 - 0.004, -0.03), ENAMEL, bevel=0.003, keep=False)  # its flange
        for zp in (1.0, -1.1):  # the saddle a post carries it in: a seat plate and two bolted cheeks
            zr = (zp - (PURLIN_H + RAFTER_H) * _S) / _C
            k.box((0.17, 0.014, 0.19), (x, ry - RAFTER_H / 2 - 0.012, zr), PLATE, bevel=0)
            for sx in (-1, 1):
                k.box((0.01, RAFTER_H * 0.8, 0.16), (x + sx * 0.036, ry - 0.012, zr), PLATE, bevel=0, keep=False)
                hexbolt(k, (x + sx * 0.044, ry - 0.012, zr), (sx, 0, 0), 0.012)
    for i, zr in enumerate(PURLINS):
        k.box((3.84, PURLIN_H, 0.06), (0.02 if i % 2 else -0.02, -PURLIN_H / 2, zr), TIMBER if i != 2 else "wood:" + mix(WOODC, CREAM_D, 0.15), bevel=0.008, keep=1)
        for x in sx_posts:  # angle cleats down to the rafters
            k.box((0.05, 0.06, 0.008), (x, -PURLIN_H + 0.03, zr + 0.034), PLATE, bevel=0.002, keep=False)
    # Sheets from three jobs, lapped one wave over the next, the front edge ragged.
    sheets = ((-1.27, 2.80, -0.05, GALV, 0.022), (0.0, 2.84, -0.035, "rusty:" + shade(TEALISH, 1.05), 0.034), (1.27, 2.78, -0.06, "worn:" + "aeb4b3", 0.022))
    for x, ln, zc, mat, y in sheets:
        corrugated(k, 1.36, ln, (x, y, zc), mat)
    if not k.far:
        corrugated(k, 0.72, 0.92, (0.95, 0.049, 0.55), "rust:" + mix(RUST, STEEL_M, 0.25), (0, 3, 0))  # the patch
    for zr in PURLINS:  # roofing screws on the purlin lines
        for j in range(7):
            x = -1.74 + j * 0.58
            screw(k, (x, 0.05 if abs(x) < 0.6 else 0.04, zr))
    for x in (0.66, 1.24):
        for zr in (0.14, 0.96):
            screw(k, (x, 0.066, zr))
    # A flashing strip along the high front edge and barge boards down the two sides.
    k.box((3.92, 0.012, 0.09), (0, 0.062, 1.335), PLATE, bevel=0, keep=1)
    k.box((3.96, 0.12, 0.022), (0, -0.135, 1.40), TIMBER, bevel=0.005, keep=True)  # the fascia board on the rafter ends
    for x in (-1.6, 1.6):
        screw(k, (x, -0.135, 1.413), (0, 0, 1))
    for (x, z, yaw) in ((0.78, 0.82, 14), (1.16, 0.3, -8)):  # bricks keep the patch down
        k.box((0.215, 0.065, 0.1), (x, 0.097, z), "concrete:" + mix(RUST, WOODC, 0.5), (0, yaw, 0), bevel=0.006, keep=1)
    for sx in (-1, 1):
        k.box((0.022, 0.11, 2.84), (sx * 1.955, -0.01, -0.05), TIMBER, bevel=0.005, keep=1)
    # The gutter under the low back edge, on three straps.
    gz, gy = -1.50, -0.075
    k.box((3.96, 0.008, 0.10), (0, gy - 0.035, gz), GALV, bevel=0, keep=1)
    k.box((3.96, 0.075, 0.008), (0, gy, gz - 0.05), GALV, bevel=0, keep=True)
    k.box((3.96, 0.06, 0.008), (0, gy - 0.008, gz + 0.05), GALV, bevel=0, keep=1)
    for sx in (-1, 1):
        k.box((0.008, 0.07, 0.10), (sx * 1.98, gy - 0.004, gz), GALV, bevel=0)
    for x in (-1.3, 0.0, 1.3):
        k.box((0.03, 0.012, 0.2), (x, gy + 0.045, gz + 0.06), PLATE, bevel=0)
    # The solar panel on its tilt frame (what powers the lamp).
    k.push((-0.72, 0.04, -0.2), (-12, 0, 0))
    k.box((1.3, 0.035, 0.86), (0, 0.19, 0), "steel:" + STEEL, bevel=0.008, keep=True)
    k.box((1.23, 0.01, 0.79), (0, 0.209, 0), "rubber:" + mix(NAVY, RUBBER, 0.35), bevel=0, keep=1)
    for i in range(3):
        k.box((0.008, 0.006, 0.79), (-0.3075 + i * 0.3075, 0.214, 0), "steel:" + STEEL_M, bevel=0, keep=False)
    k.box((1.23, 0.006, 0.008), (0, 0.214, 0), "steel:" + STEEL_M, bevel=0, keep=False)
    k.pop()
    for x in (-1.28, -0.16):  # its legs: short at the back, long at the front
        k.box((0.03, 0.10, 0.03), (x, 0.085, -0.56), PLATE, bevel=0)
        k.box((0.03, 0.25, 0.03), (x, 0.16, 0.16), PLATE, bevel=0, keep=1)
        k.box((0.05, 0.01, 0.9), (x, 0.045, -0.2), PLATE, bevel=0)
    k.pop()
    # --- front: the header between the posts, knee braces ----------------------------------------
    ftop = under(1.0, -(PURLIN_H + RAFTER_H)) - 0.03
    k.box((3.09, 0.12, 0.06), (0, ftop - 0.06, 1.0), ENAMEL, bevel=0.01, keep=True)
    k.box((3.09, 0.012, 0.085), (0, ftop - 0.126, 1.0), ENAMEL, bevel=0.003, keep=False)
    for sx in (-1, 1):
        k.box((0.012, 0.15, 0.10), (sx * 1.539, ftop - 0.06, 1.0), PLATE, bevel=0)  # end cleat
        bar(k, (sx * 1.56, ftop - 0.48, 1.036), (sx * 1.18, ftop - 0.10, 1.036), ENAMEL_R, keep=1)
        k.box((0.13, 0.13, 0.008), (sx * 1.24, ftop - 0.07, 1.034), PLATE, bevel=0)  # gussets
        k.box((0.008, 0.13, 0.10), (sx * 1.541, ftop - 0.46, 1.0), PLATE, bevel=0, keep=False)
        hexbolt(k, (sx * 1.2, ftop - 0.085, 1.046), (0, 0, 1), 0.011)
        hexbolt(k, (sx * 1.565, ftop - 0.475, 1.046), (0, 0, 1), 0.011)
        # along the sides: post to rafter, front and back
        for z0, dz in ((0.945, -0.36), (-1.045, 0.36)):
            ytop = under(z0 + dz, -(PURLIN_H + RAFTER_H)) - 0.012
            bar(k, (sx * 1.6, ytop - 0.36, z0), (sx * 1.6, ytop, z0 + dz), ENAMEL_R, keep=1)
    # --- the back wall: boards on three girts bolted behind the posts ------------------------------
    for y, h in ((1.95, 0.07), (1.08, 0.06), (0.16, 0.07)):
        k.box((3.34, h, 0.05), (0, y, -1.181), ENAMEL, bevel=0.008, keep=1)
        for sx in (-1, 1):
            hexbolt(k, (sx * 1.6, y, -1.21), (0, 0, -1), 0.012)
    if k.far:
        k.box((3.09, 1.95, 0.024), (0, 1.045, -1.142), TIMBER, bevel=0, keep=True)
    else:
        n = 15 if k.near else 5
        w = 3.09 / n
        for i in range(n):
            x = -1.545 + (i + 0.5) * w
            hgt = 1.94 + (0.03, -0.02, 0.05, 0.0, -0.035, 0.02, 0.04)[i % 7]
            tone = mix(WOODC, GREY, (0.62, 0.45, 0.72, 0.52, 0.38, 0.66, 0.5)[(i * 3) % 7])
            mat = "wood:" + tone
            if k.near and i in (3, 11):  # two boards replaced with painted ones from somewhere else
                mat = ("worn:" + GREEN_L) if i == 3 else ("worn:" + CREAM_D)
            k.box((w + 0.004, hgt, 0.024), (x, 0.07 + hgt / 2, -1.142 - 0.003 * (i % 2)), mat, bevel=0, keep=True)  # lapped: no light between them
    # A riveted sheet patch low on the outside, and the hole it covers.
    k.box((0.62, 0.5, 0.008), (0.55, 0.62, -1.16), "panel:" + GREEN_L, (0, 180, 2), bevel=0.002, fit=True, keep=1)
    # --- power: the panel's lead to a junction box on the back-left post, conduit to the lamp ------
    jx = -1.6 + 0.055
    k.box((0.07, 0.24, 0.13), (jx + 0.035, 1.42, -1.065), "paint:" + CREAM_D, bevel=0.012, keep=1)
    k.box((0.01, 0.18, 0.09), (jx + 0.073, 1.42, -1.065), "worn:" + CREAM, bevel=0.003)
    k.lamp((0.008, 0.022, 0.022), (jx + 0.08, 1.49, -1.04), "pilot:" + AMBER, keep=False)
    k.cyl(0.012, 0.02, (jx + 0.081, 1.37, -1.065), "steel:" + STEEL_D, (0, 0, 90), bevel=0.003, seg=6)
    lamp_y = -PURLIN_H - 0.012
    cx = jx + 0.02
    k.tube([(cx, 1.54, -1.03), (cx, under(-1.03, -0.2) - 0.03, -1.03), rp(cx, -0.15, -0.9),
        rp(cx, -0.15, PURLINS[1] + 0.07), rp(cx, lamp_y, PURLINS[1]), rp(-0.06, lamp_y, PURLINS[1])], 0.013, "steel:" + STEEL_M, seg=6, keep=1, bend=0.05)
    for x in (-1.0, -0.45):
        k.box((0.04, 0.008, 0.05), rp(x, lamp_y - 0.012, PURLINS[1]), PLATE, (-PITCH, 0, 0), bevel=0)
    k.tube([rp(-1.2, 0.14, -0.6), rp(-1.45, 0.06, -0.95), rp(-1.5, 0.05, -1.46), rp(-1.5, -0.02, -1.58), rp(-1.5, -0.16, -1.57),
        (-1.5, 2.05, -1.2), (-1.5, 1.92, -1.1), (jx + 0.05, 1.54, -1.09)], 0.011, "rubber:" + RUBBER, seg=5, keep=False, bend=0.03)
    # --- rain: the downpipe from the gutter into a butt by the back-right corner --------------------
    bx, bz = 1.98, -1.42
    g0 = rp(1.9, gy - 0.05, gz)
    k.cyl(0.04, 0.07, (g0[0], g0[1] - 0.02, g0[2]), GALV, seg=8, bevel=0.004)
    k.tube([(g0[0], g0[1] - 0.04, g0[2]), (g0[0], 1.3, g0[2]), (bx, 1.08, bz), (bx, 0.9, bz)], 0.032, GALV, seg=8, keep=1, bend=0.07)
    k.box((0.012, 0.03, 0.11), (g0[0] - 0.02, 1.7, g0[2] + 0.03), PLATE, bevel=0.002)
    k.lathe([(0.25, 0.0), (0.27, 0.03), (0.272, 0.25), (0.285, 0.265), (0.285, 0.295), (0.272, 0.31), (0.272, 0.54), (0.285, 0.555),
        (0.285, 0.585), (0.272, 0.60), (0.27, 0.83), (0.28, 0.85), (0.265, 0.86), (0.25, 0.79), (0.0, 0.79)], (bx, 0, bz), "rusty:" + mix(TEAL, NAVY, 0.3), seg=14, keep=True, crease=30.0)
    k.cyl(0.25, 0.01, (bx, 0.78, bz), "rubber:" + mix(NAVY, RUBBER, 0.5), seg=14, bevel=0, keep=1)  # the water
    # Two crates of bench stock against the right side.
    for (cx, cy, cz), (w2, h2, d2), yaw, tone in (((2.1, 0.0, -0.36), (0.56, 0.42, 0.44), 0, 0.35), ((2.07, 0.42, -0.38), (0.44, 0.32, 0.36), 13, 0.2)):
        k.push((cx, cy, cz), (0, yaw, 0))
        k.box((w2, h2, d2), (0, h2 / 2, 0), "wood:" + mix(WOODC, GREY, tone + 0.4), bevel=0.012, keep=True)
        for sx in (-1, 1):
            for sz in (-1, 1):
                k.box((0.05, h2 + 0.012, 0.02), (sx * (w2 / 2 - 0.025), h2 / 2, sz * (d2 / 2 + 0.008)), "wood:" + mix(WOODC, GREY, 0.3), bevel=0)
            k.box((0.02, 0.05, d2 * 0.86), (sx * (w2 / 2 + 0.008), h2 * 0.74, 0), "wood:" + mix(WOODC, GREY, 0.3), bevel=0)
        k.pop()


def side(k: Kit) -> None:
    """The half wall on the left (its own node: far bases show the lean-to without it at first)."""
    k.part("ShelterSide")
    z0, z1 = -0.595, 0.63  # from the back-left post to its own stub post
    k.box((0.08, 1.62, 0.08), (0, 0.01, 0.67), ENAMEL, bevel=0.01, keep=True)
    k.box((0.2, 0.014, 0.2), (0, -0.793, 0.67), PLATE, bevel=0.003, keep=1)
    bolts4(k, (0, -0.783, 0.67), (0.07, 0, 0), (0, 0, 0.07), (0, 1, 0), 0.012)
    zc, ln = (z0 + z1) / 2, z1 - z0
    for y, h in ((0.74, 0.05), (-0.02, 0.04), (-0.70, 0.05)):
        k.box((0.05, h, ln), (0, y, zc), ENAMEL, bevel=0.008, keep=1)
    # the sheet stands on the outside of the rails: its waves run up and down
    if k.far:
        k.box((0.03, 1.46, ln - 0.02), (-0.035, 0.02, zc), "rusty:" + shade(TEALISH, 0.95), bevel=0, keep=True)
    else:
        corrugated(k, ln - 0.02, 1.46, (-0.036, 0.02, zc), "rusty:" + shade(TEALISH, 0.95), (-90, 90, 0))
    for y in (0.74, -0.02, -0.70):
        for j in range(4):
            screw(k, (-0.051, y, z0 + 0.12 + j * 0.33), (-1, 0, 0), r=0.01)
    # a timber ledge along the top, and what collects on one
    k.box((0.15, 0.03, ln + 0.1), (0.01, 0.782, zc - 0.01), "wood:" + shade(WOODC, 0.9), bevel=0.008, keep=1)
    k.cyl(0.055, 0.12, (0.02, 0.857, -0.3), "worn:" + CREAM_D, seg=12, bevel=0.008)
    k.cyl(0.057, 0.012, (0.02, 0.921, -0.3), "steel:" + STEEL_M, seg=12, bevel=0.003)
    k.cyl(0.042, 0.09, (0.025, 0.842, -0.14), "rusty:" + ORANGE, seg=10, bevel=0.006)
    k.box((0.11, 0.035, 0.2), (0.015, 0.815, 0.28), "cloth:" + mix(CREAM, WOODC, 0.3), (0, 6, 0), bevel=0.012)
    # inside: a hook plate with a coil of rope
    k.box((0.012, 0.06, 0.3), (0.031, 0.5, 0.1), PLATE, bevel=0.003)
    for z in (0.0, 0.2):
        k.tube([(0.03, 0.5, z), (0.085, 0.5, z), (0.085, 0.54, z)], 0.007, "steel:" + STEEL, seg=5, bend=0.012)
    if not k.far:
        seg = 10 if k.near else 8
        for i, (r, x) in enumerate(((0.17, 0.062), (0.158, 0.082))):
            pts = [(x, 0.33 + r * math.cos(a) * 1.15, 0.0 + 0.004 * i + r * math.sin(a)) for a in (2 * math.pi * j / seg for j in range(seg + 1))]
            k.tube(pts, 0.014, "cloth:" + mix(WOODC, CREAM, 0.45), seg=5, keep=1 if i == 1 else False, bend=0.0)


def bulb(k: Kit) -> None:
    """The work lamp: an enamel shade on a short drop from the purlin (which is 78 mm above)."""
    k.part("ShelterBulb")
    k.box((0.1, 0.014, 0.1), (0, 0.071, 0), PLATE, bevel=0.003)
    k.cyl(0.013, 0.05, (0, 0.043, 0), "steel:" + STEEL_M, seg=6, bevel=0, keep=1)
    k.cyl(0.03, 0.03, (0, 0.022, 0), "rubber:" + IRON, seg=10, bevel=0.006)
    k.lathe([(0.168, -0.062), (0.172, -0.055), (0.06, 0.0), (0.036, 0.012), (0.0, 0.012)], (0, 0, 0), "worn:" + TEALISH, seg=14, keep=True, crease=40.0, caps=False)
    k.lathe([(0.0, -0.012), (0.05, -0.02), (0.168, -0.062)], (0, 0, 0), "paint:" + CREAM, seg=14, keep=True, crease=40.0, caps=False)
    k.cyl(0.022, 0.03, (0, -0.03, 0), "steel:" + BRASS, seg=8, bevel=0.003)
    k.dome(0.04, (0, -0.045, 0), "lamp:" + WARM, (180, 0, 0), seg=10, rings=3, squash=1.25, keep=True)
