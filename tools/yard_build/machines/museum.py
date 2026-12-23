"""The Museum's hall and its display furniture (systems/museum_hall.gd, systems/camp/machines/museum_model.gd).

A small old-town civic hall the settlers put back up: cream enamel panel walls on a concrete
plinth, a teal steel frame and trusses under a standing-seam roof, a timber floor, and an open front
under a name board and a modest canopy. The hall's depth follows the number of plinth rows
(data/museum.json), so the building is a set of MODULES that the game joins into two meshes: the
hall, and everything overhead (hidden while Lumi is inside, so the camera sees in).

Hall space: the front edge is z 0, the back wall's outside is z -depth, x runs across (17.5 m), y 0
is the yard, the floor is y 0.08. Slices are centred on z 0 and have nothing that varies along z,
so the game stretches them (0.67 to 1.5, mostly far less) to fill any depth with a whole number.

  Front       the two end piers, the two door posts (x +-3.7), the ramp, both benches, the count
              board inside on the left. Fixed.
  FrontTop    overhead: the name board on its girder, the gable's glazing bars, the canopy and its
              rods, the barge boards (z as the hall's).
  Side        a SIDE_M slice of the right wall (x 8.45..8.75): plinth, panels, the window strip.
  SidePost    the column that stands between two slices, and the pier between two windows.
  Back        the back wall, its outside at z 0 (the game puts it at z -depth).
  BackTop     overhead: the back gable and its barge boards (same origin as Back).
  Floor       a FLOOR_M slice of boards between the walls.
  Roof        overhead: a ROOF_M slice of both slopes, purlins, gutters and the ridge.
  Truss       overhead: one truss, at z 0.
  Pendant     overhead: one hanging lamp, origin on the floor line under it.
  Plinth      one plinth, origin on the floor at its middle: 1.0 x 0.9 x 0.9 m (the game's collider),
              its top at 0.9, the name plate on the front at y 0.66 under a picture light.
  PlinthGlass the steel edges of the show glass over a keepsake (the glass itself is the game's).
  Case        a CASE_M slice of the right wall case (x 7.9..8.45): shelves with their tops at
              0.62, 1.22 and 1.82 (MuseumHall.CASE_SHELVES), a lamp strip under the top.
  CasePost    an upright of the case's glass front. CaseEnd: an end cheek. CasePlate: its name plate.
The left wall and case are the right ones turned half round.
"""
from kit import *  # noqa: F401,F403

NAME = "museum"
SEED = 23

WIDTH = 17.5
HW = WIDTH / 2
FLOOR = 0.08
WALL_H = 3.5
WALL_T = 0.3
RIDGE = 1.9
SILL = 2.62
SIDE_M = 2.7
FLOOR_M = 2.2
ROOF_M = 2.4
CASE_M = 2.4
CASE_D = 0.55
CASE_TOP = 2.4
SHELVES = (0.62, 1.22, 1.82)
PLINTH = (1.0, 0.9, 0.9)

SMALL_WIDTH = 11.5   # one world's few finds (MuseumHall.SMALL_WIDTH); its parts end in "S"


def set_width(w: float) -> None:
    """The hall's width for the parts that span it: the whole hall, or the small one."""
    global WIDTH, HW, SLOPE, HALF, RUN, _TAN, POST_X, F
    WIDTH = w
    HW = w / 2
    SLOPE = math.degrees(math.atan2(RIDGE, HW))
    HALF = HW + 0.45
    RUN = HALF / math.cos(math.radians(SLOPE))
    _TAN = math.tan(math.radians(SLOPE))
    POST_X = 3.7 if w >= 17.5 else 1.95   # the door posts (MuseumHall.post_x)
    F = w / 17.5


set_width(17.5)

ENAMEL = "paint:" + CREAM
PANEL = "panel:" + CREAM
DADO = "worn:" + mix(GREEN_L, CREAM, 0.55)   # a sage lower course, as old halls had
JOINT = "paint:" + shade(CREAM_D, 0.82)
FRAME = "paint:" + TEAL
FRAME_D = "paint:" + TEAL_D
CONC = "concrete:" + "b9b5ac"
ZINC = "worn:" + "8fa3a4"
ZINC_D = "worn:" + "71878a"
LINER = "paint:" + "a9b4ad"
BOARD = "paint:" + NAVY
DARK = "paint:" + GRAPHITE
PLATE = "steel:" + STEEL_D
EDGE = "steel:" + STEEL_M
BRASSY = "paint:" + "c9bd9c"   # satin brass: the game writes on it in ink
TIMBER = "cfbfa2"             # oiled oak
BOARDS = "ddd2bc"             # the floor, paler
FELT = "paint:" + mix(GRAPHITE, TEAL_D, 0.3)


def fb(k: Kit, size, pos, mat, faces, rot=(0, 0, 0), keep=None, fit=False) -> None:
    """Only the named faces of a plain box (see Kit.box)."""
    k.box(size, pos, mat, rot, bevel=0, keep=keep, fit=fit, faces=faces)


def tiles(k: Kit, a, b, mat, axis, at, face, n, gap=0.0, keep=None, fit=False, shades=None) -> None:
    """A row of `n` flat pieces between a and b (2D corners in the plane across `axis`), each one a
    single face `face` at `at` along that axis. Split along the plane's first coordinate."""
    (u0, v0), (u1, v1) = a, b
    w = (u1 - u0) / n
    for i in range(n):
        m = mat if shades is None else mat.split(":")[0] + ":" + shade(mat.split(":")[1], shades[i % len(shades)])
        cu, cv = u0 + (i + 0.5) * w, (v0 + v1) / 2
        su, sv = w - gap, (v1 - v0) - gap
        if axis == "x":   # plane (z, y)
            fb(k, (0.02, sv, su), (at, cv, cu), m, face, keep=keep, fit=fit)
        elif axis == "z":  # plane (x, y)
            fb(k, (su, sv, 0.02), (cu, cv, at), m, face, keep=keep, fit=fit)
        else:              # plane (x, z)
            fb(k, (su, 0.02, sv), (cu, at, cv), m, face, keep=keep, fit=fit)


def sheet_y(x: float) -> float:
    """The middle of the roof sheet's thickness over hall x."""
    return WALL_H + RIDGE + 0.06 - _TAN * abs(x)


PARTS = []


SPANS = []  # the parts that span the hall's width: made again for the small hall


def part(fn):
    PARTS.append(fn)
    return fn


def spans(fn):
    SPANS.append(fn)
    return part(fn)


def build(k: Kit) -> None:
    """Each part is shaded on its own: the modules share an origin in the file, not in the hall."""
    subs = []
    for w in (17.5, SMALL_WIDTH):
        set_width(w)
        for i, fn in enumerate(PARTS):
            if w < 17.5 and fn not in SPANS:
                continue  # walls, cases and plinths are the same in both halls: the game shifts them
            sub = Kit(k.lod, seed=SEED + i)
            fn(sub)
            if w < 17.5:
                sub.parts = {name + "S": p for name, p in sub.parts.items()}
            subs.append(sub)
    set_width(17.5)

    def bake() -> dict:
        out = {}
        for sub in subs:
            out.update(sub.bake())
        return out
    k.bake = bake


# --- The front ----------------------------------------------------------------------------------

@spans
def front(k: Kit) -> None:
    k.part("Front")
    # The ramp: a slope, not a step (the game's collider is this slab).
    n = 1 if k.far else (5 if k.low else 15)
    w = (WIDTH - 1.0) / n
    for i in range(n):
        x = -(WIDTH - 1.0) / 2 + (i + 0.5) * w
        fb(k, (w, 0.3, 1.1), (x, FLOOR - 0.2, 0.62), CONC, "YZ", (5.5, 0, 0), keep=True)
    for s in (-1, 1):
        fb(k, (0.02, 0.3, 1.1), (s * (HW - 0.5), FLOOR - 0.2, 0.62), CONC, "X" if s > 0 else "x", (5.5, 0, 0), keep=1)
    fb(k, (WIDTH - 1.0, 0.02, 0.1), (0, FLOOR + 0.004, 0.02), PLATE, "YZ", keep=1)  # the threshold strip
    if not k.far:  # a tread-plate mat between the door posts
        tiles(k, (-POST_X + 0.4, -0.62), (POST_X - 0.4, -0.06), "tread:" + STEEL_D, "y", FLOOR - 0.006, "Y", 2 if k.low else 6, keep=True)
    for s in (-1, 1):
        # End pier: a concrete foot, cream panels in a steel edge, a teal cap.
        px = s * (HW - 0.49)
        fb(k, (1.14, 0.4, 0.56), (px, 0.2, -0.2), CONC, "xXzZY", keep=True)
        if k.far:
            fb(k, (1.02, WALL_H - 0.4, 0.42), (px, (WALL_H + 0.4) / 2, -0.2), ENAMEL, "xXzZY", keep=True)
        else:
            fb(k, (1.02, WALL_H - 0.4, 0.42), (px, (WALL_H + 0.4) / 2, -0.2), JOINT, "xXzZ", keep=True)
            for j in range(3):
                y0 = 0.43 + j * 1.0
                fb(k, (0.94, 0.96, 0.02), (px, y0 + 0.48, 0.006), PANEL if j else DADO, "Z", keep=True, fit=bool(j))
                fb(k, (0.94, 0.96, 0.02), (px, y0 + 0.48, -0.406), ENAMEL if j else DADO, "z", keep=True)
                fb(k, (0.02, 0.96, 0.36), (px - s * 0.506, y0 + 0.48, -0.2), ENAMEL if j else DADO, "x" if s > 0 else "X", keep=True)
                fb(k, (0.02, 0.96, 0.36), (px + s * 0.506, y0 + 0.48, -0.2), PANEL if j else DADO, "X" if s > 0 else "x", keep=True, fit=bool(j))
        k.box((1.12, 0.12, 0.54), (px, WALL_H - 0.06, -0.2), FRAME, bevel=0.02, keep=True)
        if not k.far:  # a bulkhead lantern on the pier's face
            k.box((0.2, 0.3, 0.035), (px, 2.2, 0.03), FRAME_D, bevel=0.008, keep=1)
            k.box((0.22, 0.03, 0.16), (px, 2.34, 0.09), FRAME_D, bevel=0.006, keep=1)
            k.box((0.14, 0.2, 0.09), (px, 2.21, 0.085), "lamp:" + WARM, bevel=0.012, keep=1)
            k.box((0.18, 0.025, 0.13), (px, 2.095, 0.08), FRAME_D, bevel=0, keep=False)
            for bx in (-0.078, 0.078):
                k.box((0.012, 0.22, 0.012), (px + bx, 2.21, 0.135), FRAME_D, bevel=0, keep=False)
        # Door post: an H section on a bolted plate.
        x = s * POST_X
        h = 2.9 - FLOOR
        if k.far:
            fb(k, (0.2, h, 0.2), (x, FLOOR + h / 2, -0.2), FRAME, "xXzZ", keep=True)
        else:
            for f in (-1, 1):
                fb(k, (0.2, h, 0.025), (x, FLOOR + h / 2, -0.2 + f * 0.0875), FRAME, "xXzZ", keep=True)
            fb(k, (0.025, h, 0.15), (x, FLOOR + h / 2, -0.2), FRAME, "xX", keep=True)
            k.box((0.36, 0.03, 0.36), (x, FLOOR + 0.015, -0.2), PLATE, bevel=0.006, keep=1)
            for bx in (-1, 1):
                for bz in (-1, 1):
                    k.cyl(0.016, 0.014, (x + bx * 0.14, FLOOR + 0.037, -0.2 + bz * 0.14), "steel:" + STEEL_M, seg=6, bevel=0, keep=False)
            k.box((0.26, 0.05, 0.26), (x, 2.875, -0.2), PLATE, bevel=0.008, keep=False)  # the cap plate the girder sits on
        # A bench outside each end: steel legs, three timber slats.
        bx = s * (HW - 2.75)
        for kx in (-0.75, 0.75):
            if k.far:
                continue
            if k.low:
                fb(k, (0.05, 0.40, 0.4), (bx + kx, 0.2, 1.5), FRAME_D, "xXzZ", keep=True)
                continue
            k.box((0.05, 0.40, 0.05), (bx + kx, 0.2, 1.33), FRAME_D, bevel=0, keep=True)
            k.box((0.05, 0.40, 0.05), (bx + kx, 0.2, 1.67), FRAME_D, bevel=0, keep=True)
            k.box((0.06, 0.04, 0.42), (bx + kx, 0.385, 1.5), FRAME_D, bevel=0, keep=True)
            k.box((0.12, 0.012, 0.44), (bx + kx, 0.006, 1.5), PLATE, bevel=0, keep=False)
        if k.far:
            fb(k, (1.9, 0.46, 0.44), (bx, 0.23, 1.5), "wood:" + TIMBER, "ZY", keep=True)
        for j in range(3):
            k.box((1.9, 0.05, 0.13), (bx, 0.43, 1.36 + j * 0.15), "wood:" + shade(TIMBER, 0.92 + 0.06 * j), bevel=0.012, keep=1)
    # The board that counts the collection (the game writes on its face at z -0.49).
    bx, bz = 2.35 - HW, -0.52
    if k.far:
        fb(k, (2.0, 1.5, 0.05), (bx, 1.62, bz), BOARD, "zZ", keep=True)
        return
    fb(k, (2.0, 1.5, 0.05), (bx, 1.62, bz), BOARD, "xXyYz", keep=True)
    fb(k, (0.98, 1.44, 0.02), (bx - 0.495, 1.62, bz + 0.015), BOARD, "Z", keep=True)
    fb(k, (0.98, 1.44, 0.02), (bx + 0.495, 1.62, bz + 0.015), BOARD, "Z", keep=True)
    for sx in (-1, 1):
        k.box((0.05, 1.56, 0.075), (bx + sx * 1.0, 1.62, bz), FRAME, bevel=0.01, keep=1)
        k.box((0.07, 0.86, 0.07), (bx + sx * 0.9, 0.51, bz), FRAME_D, bevel=0, keep=1)
        k.box((0.22, 0.02, 0.3), (bx + sx * 0.9, FLOOR + 0.01, bz), PLATE, bevel=0, keep=False)
    for sy in (-1, 1):
        k.box((2.05, 0.05, 0.075), (bx, 1.62 + sy * 0.765, bz), FRAME, bevel=0.01, keep=1)
    fb(k, (1.9, 0.035, 0.02), (bx, 2.13, bz + 0.018), "paint:" + ORANGE, "Z", keep=1)


@spans
def front_top(k: Kit) -> None:
    k.part("FrontTop")
    k.ground_ao = False
    span = WIDTH - 1.9
    # The girder and the name board (the game writes the name at z 0.07).
    fb(k, (span, 0.62, 0.12), (0, WALL_H - 0.31, -0.04), FRAME_D, "yzZ", keep=True)
    n = 1 if k.far else (4 if k.low else 12)
    tiles(k, (-span / 2 + 0.02, WALL_H - 0.56), (span / 2 - 0.02, WALL_H - 0.05), BOARD, "z", 0.05, "Z", n, gap=0.0 if k.far else 0.025, keep=True)
    k.box((span + 0.04, 0.05, 0.2), (0, WALL_H - 0.025, -0.02), FRAME, bevel=0.012, keep=1)
    fb(k, (span, 0.04, 0.18), (0, WALL_H - 0.6, -0.02), "paint:" + ORANGE, "yzZY", keep=True)
    if not k.far:  # a hooded strip lights the name
        k.box((span - 1.2, 0.03, 0.11), (0, WALL_H + 0.012, 0.115), DARK, bevel=0, keep=1)
        k.lamp((span - 1.6, 0.012, 0.05), (0, WALL_H - 0.008, 0.13), "lamp:" + WARM, keep=1)
    # The gable's glazing bars (the glass is the game's, at z -0.2) and its sill.
    fb(k, (WIDTH - 0.3, 0.07, 0.1), (0, WALL_H + 0.035, -0.2), FRAME, "YzZ", keep=1)
    for i in range(9):
        x = (i - 4) * WIDTH / 10.0
        hgt = RIDGE * (1.0 - abs(x) / HW)
        if k.far and i != 4:
            continue
        fb(k, (0.06, hgt, 0.08), (x, WALL_H + hgt / 2, -0.2), FRAME, "xXzZ", keep=1 if i % 2 else True)
    # Barge boards at the roof's front edge.
    for s in (-1, 1):
        k.push((s * HALF / 2, sheet_y(HALF / 2), 0.6), (0, 0, -s * SLOPE))
        fb(k, (RUN, 0.22, 0.07), (0, -0.09, 0), FRAME, "yzZ", keep=True)
        k.pop()
    # The canopy over the middle bay: a steel tray hung on two rods, braced off the door posts.
    cw, c0, c1, cy = POST_X * 2 + 1.2, 0.07, 1.2, 2.76
    if k.far:
        fb(k, (cw, 0.12, c1 - c0), (0, cy, (c0 + c1) / 2), FRAME, "xXyYZ", keep=True)
        return
    k.box((cw, 0.12, 0.07), (0, cy, c1 - 0.035), FRAME, bevel=0.012, keep=True)
    for s in (-1, 1):
        k.box((0.07, 0.12, c1 - c0 - 0.06), (s * (cw / 2 - 0.035), cy, (c0 + c1) / 2 - 0.03), FRAME, bevel=0.012, keep=True)
    n = 4 if k.low else 8
    tiles(k, (-cw / 2 + 0.07, c0), (cw / 2 - 0.07, c1 - 0.07), ZINC, "y", cy + 0.03, "Y", n, keep=True)
    tiles(k, (-cw / 2 + 0.07, c0), (cw / 2 - 0.07, c1 - 0.07), ENAMEL, "y", cy - 0.04, "y", n, gap=0.02, keep=True)
    fb(k, (cw - 0.14, 0.02, c1 - c0 - 0.07), (0, cy - 0.015, (c0 + c1) / 2 - 0.035), JOINT, "y", keep=1)
    for i in range(n + 1):  # the tray's ribs show as standing seams
        fb(k, (0.03, 0.03, c1 - c0 - 0.08), (-cw / 2 + 0.07 + i * (cw - 0.14) / n, cy + 0.045, (c0 + c1) / 2 - 0.035), ZINC_D, "xXY", keep=False)
    k.box((cw - 1.0, 0.025, 0.07), (0, cy - 0.062, c1 - 0.16), DARK, bevel=0, keep=1)
    k.lamp((cw - 1.3, 0.012, 0.045), (0, cy - 0.078, c1 - 0.16), "lamp:" + WARM, keep=1)
    for s in (-1, 1):
        x = s * POST_X
        k.tube([(x, WALL_H - 0.04, 0.07), (x, cy + 0.07, c1 - 0.1)], 0.016, "steel:" + STEEL_M, seg=6, keep=1)
        k.box((0.1, 0.06, 0.012), (x, WALL_H - 0.05, 0.066), PLATE, bevel=0, keep=False)
        k.box((0.1, 0.012, 0.1), (x, cy + 0.066, c1 - 0.1), PLATE, bevel=0, keep=False)
        dy, dz = 0.5, 1.0
        ln = math.hypot(dy, dz)
        k.box((0.05, 0.05, ln), (x, cy - 0.06 - dy / 2, -0.07 + dz / 2), FRAME_D, (-math.degrees(math.asin(dy / ln)), 0, 0), bevel=0, keep=1)


# --- Walls --------------------------------------------------------------------------------------

@part
def side(k: Kit) -> None:
    k.part("Side")
    m = SIDE_M
    xo, xi = HW, HW - WALL_T
    if k.far:
        fb(k, (WALL_T, 1.5, m), (HW - WALL_T / 2, 0.75, 0), DADO, "xX", keep=True)
        fb(k, (WALL_T, SILL - 1.5, m), (HW - WALL_T / 2, (SILL + 1.5) / 2, 0), ENAMEL, "xXY", keep=True)
        fb(k, (WALL_T, 0.2, m), (HW - WALL_T / 2, WALL_H - 0.1, 0), FRAME, "xXy", keep=True)
        return
    n = 1 if k.low else 3
    # Apron and plinth.
    tiles(k, (-m / 2, 0.0), (m / 2, 0.04), CONC, "x", xo + 0.25, "X", 1, keep=1)
    fb(k, (0.25, 0.02, m), (xo + 0.125, 0.03, 0), CONC, "Y", keep=1)
    tiles(k, (-m / 2, 0.0), (m / 2, 0.4), CONC, "x", xo + 0.05, "X", n, keep=True)
    fb(k, (0.1, 0.02, m), (xo + 0.01, 0.39, 0), CONC, "Y", keep=True)
    # The wall: joints show between the panels.
    fb(k, (WALL_T - 0.04, SILL - 0.08, m), (HW - WALL_T / 2, SILL / 2 + 0.04, 0), JOINT, "xX", keep=True)
    np_ = 1 if k.low else 3
    tiles(k, (-m / 2, 0.42), (m / 2, 1.5), DADO, "x", xo - 0.01, "X", np_, gap=0.02, keep=True)
    tiles(k, (-m / 2, 1.5), (m / 2, SILL - 0.03), PANEL if k.near else ENAMEL, "x", xo - 0.01, "X", np_, gap=0.02, keep=True, fit=k.near)
    tiles(k, (-m / 2, FLOOR), (m / 2, 1.0), DADO, "x", xi + 0.01, "x", np_, gap=0.02, keep=True)
    tiles(k, (-m / 2, 1.0), (m / 2, SILL - 0.03), ENAMEL, "x", xi + 0.01, "x", np_, gap=0.02, keep=True)
    fb(k, (0.016, 0.14, m), (xi - 0.008, FLOOR + 0.07, 0), FRAME_D, "xY", keep=1)  # skirting
    # The window strip: a sill, two bars to a slice and the eaves beam.
    fb(k, (WALL_T + 0.12, 0.09, m), (HW - WALL_T / 2, SILL, 0), FRAME, "xXyY", keep=True)
    fb(k, (WALL_T, 0.2, m), (HW - WALL_T / 2, WALL_H - 0.1, 0), FRAME, "xXy", keep=True)
    for z in (-m / 6, m / 6):
        fb(k, (0.05, WALL_H - SILL - 0.2, 0.04), (HW - WALL_T / 2, (WALL_H + SILL) / 2 - 0.06, z), FRAME, "xXzZ", keep=1)


@part
def side_post(k: Kit) -> None:
    k.part("SidePost")
    x = HW + 0.07
    if k.far:
        fb(k, (0.16, WALL_H - 0.3, 0.22), (x, WALL_H / 2 + 0.15, 0), FRAME, "XzZ", keep=True)
        return
    # The column outside: a boxed steel post on a shoe.
    if k.near:
        k.box((0.16, WALL_H - 0.42, 0.2), (x, (WALL_H + 0.42) / 2, 0), FRAME, bevel=0.02, keep=True)
        fb(k, (0.22, 0.1, 0.3), (x, 0.45, 0), FRAME_D, "XzZY", keep=True)
        fb(k, (0.2, 0.06, 0.26), (x, WALL_H - 0.03, 0), FRAME_D, "XzZy", keep=True)
    else:
        fb(k, (0.16, WALL_H - 0.42, 0.2), (x, (WALL_H + 0.42) / 2, 0), FRAME, "XzZ", keep=True)
    # The pier between two windows, panelled both sides.
    fb(k, (WALL_T, WALL_H - SILL - 0.24, 0.4), (HW - WALL_T / 2, (WALL_H + SILL) / 2 - 0.075, 0), JOINT, "zZ", keep=1)
    fb(k, (0.02, WALL_H - SILL - 0.28, 0.36), (HW - 0.008, (WALL_H + SILL) / 2 - 0.075, 0), ENAMEL, "X", keep=1)
    fb(k, (0.02, WALL_H - SILL - 0.28, 0.36), (HW - WALL_T + 0.008, (WALL_H + SILL) / 2 - 0.075, 0), ENAMEL, "x", keep=1)
    # A slim pilaster inside, down to the skirting.
    fb(k, (0.012, SILL - FLOOR - 0.05, 0.09), (HW - WALL_T - 0.006, (SILL + FLOOR) / 2, 0), FRAME, "xzZ", keep=False)


@spans
def back(k: Kit) -> None:
    k.part("Back")
    if k.far:
        fb(k, (WIDTH, WALL_H, WALL_T), (0, WALL_H / 2, WALL_T / 2), ENAMEL, "zZ", keep=True)
        fb(k, (WIDTH + 0.1, 0.4, 0.06), (0, 0.2, -0.03), CONC, "zY", keep=True)
        return
    n_out = 5 if k.low else 19
    tiles(k, (-HW - 0.25, 0.0), (HW + 0.25, 0.04), CONC, "z", -0.25, "z", 1, keep=1)
    fb(k, (WIDTH + 0.5, 0.02, 0.25), (0, 0.03, -0.125), CONC, "Y", keep=1)
    tiles(k, (-HW - 0.05, 0.0), (HW + 0.05, 0.4), CONC, "z", -0.05, "z", 4 if k.low else 16, keep=True)
    fb(k, (WIDTH + 0.1, 0.02, 0.1), (0, 0.39, -0.01), CONC, "Y", keep=True)
    fb(k, (WIDTH, WALL_H - 0.04, WALL_T - 0.04), (0, WALL_H / 2 + 0.02, WALL_T / 2), JOINT, "zZ", keep=True)
    # Outside: a dado course and two courses of framed panels between four steel pilasters.
    tiles(k, (-HW, 0.42), (HW, 1.5), DADO, "z", 0.01, "z", n_out, gap=0.02, keep=True)
    for j in range(2):
        tiles(k, (-HW, 1.5 + j * 1.0), (HW, 2.5 + j * 1.0), PANEL, "z", 0.01, "z", n_out, gap=0.02, keep=True, fit=not k.low)
    for x in (-5.83 * F, -2.92 * F, 0.0, 2.92 * F, 5.83 * F):
        k.box((0.2, WALL_H - 0.42, 0.14), (x, (WALL_H + 0.42) / 2, -0.07), FRAME, bevel=0.02, keep=True)
        k.box((0.3, 0.1, 0.2), (x, 0.45, -0.09), FRAME_D, bevel=0.015, keep=False)
    fb(k, (WIDTH, 0.2, 0.06), (0, WALL_H - 0.1, -0.03), FRAME, "yz", keep=1)
    # Inside: flat, so the records and photos hang true (the game's, at z 0.32 and 0.33).
    wi = HW - WALL_T
    n_in = 4 if k.low else 16
    tiles(k, (-wi, FLOOR), (wi, 1.0), DADO, "z", WALL_T - 0.01, "Z", n_in, gap=0.02, keep=True)
    tiles(k, (-wi, 1.0), (wi, 2.25), ENAMEL, "z", WALL_T - 0.01, "Z", n_in, gap=0.02, keep=True)
    tiles(k, (-wi, 2.25), (wi, WALL_H), ENAMEL, "z", WALL_T - 0.01, "Z", n_in, gap=0.02, keep=True)
    fb(k, (wi * 2, 0.14, 0.016), (0, FLOOR + 0.07, WALL_T + 0.008), FRAME_D, "YZ", keep=1)
    fb(k, (wi * 2, 0.05, 0.012), (0, 1.0, WALL_T + 0.006), FRAME, "yYZ", keep=False)  # dado rail
    k.box((9.4, 0.045, 0.03), (0, 1.3, WALL_T + 0.015), FRAME, bevel=0, keep=1)  # the rail under the records
    for x in (-4.6, 4.6):
        k.box((0.06, 0.09, 0.036), (x, 1.3, WALL_T + 0.018), PLATE, bevel=0, keep=False)
    fb(k, (1.7, 0.2, 0.012), (0, 1.16, WALL_T + 0.006), BRASSY, "xXyYZ", keep=1)  # the CD wall's name plate
    for s in (-1, 1):  # downpipes from the gutters, round the corner columns
        x = s * (HW + 0.2)
        k.tube([(s * (HW + 0.47), WALL_H - 0.1, 0.5), (s * (HW + 0.47), WALL_H - 0.3, 0.5), (x, WALL_H - 0.55, 0.5), (x, 0.22, 0.5), (s * (HW + 0.32), 0.1, 0.5)], 0.04, "worn:" + TEAL_D, seg=6, bend=0.0, keep=1)
        for y in (0.9, 2.6):
            k.box((0.1, 0.035, 0.11), (x - s * 0.02, y, 0.5), PLATE, bevel=0, keep=False)


@spans
def back_top(k: Kit) -> None:
    k.part("BackTop")
    k.ground_ao = False
    n = 2 if k.far else (4 if k.low else 16)
    w = WIDTH / n
    for i in range(n):  # the gable, in boards
        x0, x1 = -HW + i * w, -HW + (i + 1) * w
        h0, h1 = RIDGE * (1 - abs(x0) / HW), RIDGE * (1 - abs(x1) / HW)
        poly = [(x0, WALL_H), (x1, WALL_H), (x1, WALL_H + h1), (x0, WALL_H + h0)]
        poly = [q for j, q in enumerate(poly) if j < 2 or q[1] > WALL_H + 1e-6]
        k.prism(poly, 0.2, (0, 0, 0.12), "paint:" + shade(CREAM, 0.97 + 0.03 * (i % 2)), keep=True, crease=1.0)
    fb(k, (WIDTH, 0.08, 0.26), (0, WALL_H + 0.02, 0.11), FRAME, "zZy", keep=1)
    for s in (-1, 1):
        k.push((s * HALF / 2, sheet_y(HALF / 2), -0.4), (0, 0, -s * SLOPE))
        fb(k, (RUN, 0.22, 0.07), (0, -0.09, 0), FRAME, "yzZ", keep=True)
        k.pop()


# --- Floor and roof -----------------------------------------------------------------------------

@spans
def floor(k: Kit) -> None:
    k.part("Floor")
    m = FLOOR_M
    if k.far:
        fb(k, (WIDTH - 0.6, 0.02, m), (0, FLOOR - 0.01, 0), "wood:" + BOARDS, "Y", keep=True, fit=True)
        return
    lines = 1 if k.low else 8
    per = 8 if k.low else 16
    wz = m / lines
    wi = HW - WALL_T + 0.01
    for j in range(lines):
        off = (0.0, 0.55, 0.25, 0.8, 0.4, 0.1, 0.65, 0.3)[j % 8] if not k.low else 0.0
        edges = [-wi] + [e for e in (-HW + off + i * (WIDTH / per) for i in range(per + 1)) if -wi + 0.05 < e < wi - 0.05] + [wi]
        for a, b in zip(edges[:-1], edges[1:]):
            tone = 0.95 + 0.09 * float(k._rng.random())
            fb(k, (b - a, 0.02, wz), ((a + b) / 2, FLOOR - 0.01, -m / 2 + (j + 0.5) * wz), "wood:" + shade(BOARDS, tone), "Y", keep=True)


@spans
def roof(k: Kit) -> None:
    k.part("Roof")
    k.ground_ao = False
    m = ROOF_M
    pans = 1 if k.far else (2 if k.low else 4)
    segs = 1 if k.far else (2 if k.low else 6)
    for s in (-1, 1):
        k.push((s * HALF / 2, sheet_y(HALF / 2), 0), (0, 0, -s * SLOPE))
        for p in range(pans):
            for q in range(segs):
                x = -RUN / 2 + (q + 0.5) * RUN / segs
                fb(k, (RUN / segs, 0.02, m / pans), (x, 0.025, -m / 2 + (p + 0.5) * m / pans), ("worn:" + "7e9293") if k.far else (ZINC if (p + q) % 2 else "worn:" + "879c9d"), "Y", keep=True, fit=k.far)
            if not k.far:
                fb(k, (RUN, 0.05, 0.035), (0, 0.06, -m / 2 + p * m / pans), ZINC_D, "YzZ", keep=True)
        fb(k, (RUN, 0.02, m), (0, -0.025, 0), LINER, "y", keep=True)
        fb(k, (0.02, 0.07, m), (s * RUN / 2, 0, 0), ZINC_D, "X" if s > 0 else "x", keep=False)
        if not k.far:
            for px in (-3.6 * F, -0.5 * F, 2.6 * F):  # purlins
                fb(k, (0.07, 0.1, m), (s * px, -0.085, 0), FRAME_D, "xXy", keep=False)
        k.pop()
        fb(k, (0.13, 0.12, m), (s * (HALF + 0.02), WALL_H - 0.06, 0), FRAME, "xXyY" if k.near else "Xy", keep=1)  # gutter
        k.push((s * 0.14, WALL_H + RIDGE + 0.1, 0), (0, 0, -s * SLOPE))
        fb(k, (0.3, 0.02, m), (0, 0.0, 0), ZINC_D, "Y", keep=1)  # ridge flashing
        k.pop()
    if not k.far:
        k.cyl(0.035, m, (0, WALL_H + RIDGE + 0.125, 0), ZINC_D, (90, 0, 0), seg=6, bevel=0, keep=False)


@spans
def truss(k: Kit) -> None:
    k.part("Truss")
    k.ground_ao = False
    t = 0.09
    fb(k, (WIDTH - 0.5, 0.12, t), (0, WALL_H - 0.06, 0), FRAME, "yYzZ", keep=True)
    if k.far:
        return
    for s in (-1, 1):
        k.push((s * HALF / 2, sheet_y(HALF / 2), 0), (0, 0, -s * SLOPE))
        ln = (HW - 0.2) / math.cos(math.radians(SLOPE))
        fb(k, (ln, 0.14, t), (s * (ln - RUN) / 2 + s * 0.05, -0.21, 0), FRAME, "yYzZ", keep=True)
        k.pop()
    def under(x: float) -> float:
        return sheet_y(x) - 0.28 / math.cos(math.radians(SLOPE))
    fb(k, (0.09, under(0) - WALL_H + 0.1, t - 0.01), (0, (under(0) + WALL_H) / 2 + 0.05, 0), FRAME, "xXzZ", keep=True)
    qx = WIDTH / 4
    for s in (-1, 1):
        fb(k, (0.08, under(qx) - WALL_H + 0.08, t - 0.01), (s * qx, (under(qx) + WALL_H) / 2 + 0.04, 0), FRAME, "xXzZ", keep=True)
        dy = under(qx) - WALL_H - 0.02
        ln = math.hypot(qx, dy)
        ang = math.degrees(math.atan2(dy, qx))
        fb(k, (ln - 0.1, 0.07, t - 0.02), (s * qx / 2, WALL_H + dy / 2 + 0.02, 0), FRAME_D, "yYzZ", (0, 0, s * ang), keep=1)
        # from the queen post's foot out to the rafter
        x1 = qx + 2.3 * F
        dy2 = under(x1) - WALL_H - 0.02
        ln2 = math.hypot(2.3 * F, dy2)
        fb(k, (ln2 - 0.08, 0.06, t - 0.02), (s * (qx + 1.15 * F), WALL_H + dy2 / 2 + 0.02, 0), FRAME_D, "yYzZ", (0, 0, s * math.degrees(math.atan2(dy2, 2.3 * F))), keep=False)
    # Gusset plates at the joints.
    plates = [(0, WALL_H - 0.03, 0.44, 0.2), (0, under(0) - 0.03, 0.5, 0.26)]
    for s in (-1, 1):
        plates += [(s * qx, WALL_H - 0.03, 0.3, 0.2), (s * qx, under(qx) - 0.03, 0.34, 0.24), (s * (HW - 0.55), WALL_H + 0.02, 0.6, 0.26)]
    for x, y, w, h in plates:
        fb(k, (w, h, t + 0.016), (x, y, 0), "steel:" + STEEL_M, "zZ", keep=False)


@part
def pendant(k: Kit) -> None:
    k.part("Pendant")
    k.ground_ao = False
    if k.far:
        fb(k, (0.4, 0.12, 0.4), (0, WALL_H - 0.76, 0), FRAME_D, "xXzZ", keep=True)
        return
    k.cyl(0.012, 0.62, (0, WALL_H - 0.33, 0), "steel:" + STEEL_D, seg=4, bevel=0, keep=True)
    k.cyl(0.05, 0.03, (0, WALL_H - 0.035, 0), PLATE, seg=8, bevel=0, keep=False)
    k.lathe([(0.31, -0.11), (0.3, -0.1), (0.1, 0.06), (0.07, 0.1), (0.05, 0.1)], (0, WALL_H - 0.72, 0), "paint:" + TEAL_D, seg=10, keep=True, caps=False)
    k.lathe([(0.0, 0.0), (0.305, 0.0)], (0, WALL_H - 0.826, 0), ENAMEL, seg=10, keep=False, caps=False)  # the white inside of the shade
    k.lathe([(0.0, 0.0), (0.2, 0.0)], (0, WALL_H - 0.832, 0), "lamp:" + WARM, seg=10, keep=True, caps=False)


# --- Display furniture --------------------------------------------------------------------------

@part
def plinth(k: Kit) -> None:
    k.part("Plinth")
    w, h, d = PLINTH
    if k.far:
        fb(k, (w, h, d), (0, h / 2, 0), ENAMEL, "xXzZ", keep=True)
        fb(k, (w, 0.02, d), (0, h - 0.01, 0), "wood:" + TIMBER, "Y", keep=True)
        return
    # A dark kick, an enamel body in steel corner angles, a timber top.
    fb(k, (w - 0.1, 0.1, d - 0.1), (0, 0.05, 0), DARK, "xXzZ", keep=k.near)
    fb(k, (w - 0.02, h - 0.145, d - 0.02), (0, 0.1 + (h - 0.145) / 2, 0), ENAMEL, "xXzZy" if k.near else "xXzZ", keep=True)
    if k.near:
        k.box((w, 0.045, d), (0, h - 0.0225, 0), "wood:" + TIMBER, bevel=0.01, keep=True)
    else:
        fb(k, (w, 0.045, d), (0, h - 0.0225, 0), "wood:" + TIMBER, "xXzZY", keep=True)
    for sx in (-1, 1):
        for sz in (-1, 1):
            fx = "X" if sx > 0 else "x"
            fz = "Z" if sz > 0 else "z"
            fb(k, (0.055, h - 0.145, 0.055), (sx * (w / 2 - 0.0275), 0.1 + (h - 0.145) / 2, sz * (d / 2 - 0.0275)), FRAME, fx + fz, keep=False)
    fb(k, (w - 0.11, 0.03, 0.02), (0, 0.115, d / 2 - 0.008), FRAME_D, "Z", keep=False)
    # The name plate (the game writes on it at z 0.466) under a hooded picture light.
    fb(k, (0.74, 0.2, 0.012), (0, 0.66, d / 2 + 0.006), BRASSY, "xXyYZ" if k.near else "Z", keep=True)
    fb(k, (0.52, 0.028, 0.06), (0, 0.84, d / 2 + 0.03), DARK, "xXYZ" if k.near else "YZ", keep=1)
    fb(k, (0.46, 0.01, 0.04), (0, 0.822, d / 2 + 0.03), "lamp:" + WARM, "yZ" if k.near else "y", keep=1)


@part
def plinth_glass(k: Kit) -> None:
    k.part("PlinthGlass")
    k.ground_ao = False
    gw, gh, gd = 0.84, 0.62, 0.74
    y0 = PLINTH[1]
    if k.far:
        return
    t = 0.014
    for sx in (-1, 1):
        for sz in (-1, 1):
            fb(k, (t, gh, t), (sx * (gw / 2), y0 + gh / 2, sz * (gd / 2)), EDGE, ("X" if sx > 0 else "x") + ("Z" if sz > 0 else "z"), keep=True)
    for sz in (-1, 1):
        fz = "Z" if sz > 0 else "z"
        fb(k, (gw + t, t, t), (0, y0 + gh, sz * gd / 2), EDGE, "Y" + fz, keep=False)
        fb(k, (gw + t, 0.02, 0.02), (0, y0 + 0.01, sz * gd / 2), EDGE, "Y" + fz, keep=False)
    for sx in (-1, 1):
        fx = "X" if sx > 0 else "x"
        fb(k, (t, t, gd + t), (sx * gw / 2, y0 + gh, 0), EDGE, "Y" + fx, keep=False)
        fb(k, (0.02, 0.02, gd + t), (sx * gw / 2, y0 + 0.01, 0), EDGE, "Y" + fx, keep=False)


@part
def case(k: Kit) -> None:
    k.part("Case")
    m = CASE_M
    x0 = HW - WALL_T - CASE_D  # the glass front
    xm = x0 + CASE_D / 2
    if k.far:
        fb(k, (CASE_D, CASE_TOP - FLOOR, m), (xm, (CASE_TOP + FLOOR) / 2, 0), FELT, "xY", keep=True)
        return
    # A dark kick, a timber cabinet, the felt back, three shelves and a steel top with a lamp strip.
    fb(k, (CASE_D - 0.05, 0.1, m), (xm + 0.025, FLOOR + 0.05, 0), DARK, "x", keep=True)
    n = 1 if k.low else 2
    tiles(k, (-m / 2, FLOOR + 0.1), (m / 2, 0.57), "wood:" + TIMBER, "x", x0 + 0.01, "x", n, gap=0.0, keep=True, shades=(0.96, 1.03))
    fb(k, (0.012, 0.035, m), (x0 - 0.002, 0.555, 0), FRAME, "xYy", keep=1)
    fb(k, (CASE_D, 0.03, m), (xm, 0.58, 0), FRAME_D, "xY", keep=1)
    fb(k, (0.03, CASE_TOP - 0.58, m), (x0 + CASE_D - 0.02, (CASE_TOP + 0.58) / 2, 0), FELT, "x", keep=True)
    for y in SHELVES:
        fb(k, (CASE_D - 0.08, 0.025, m), (xm + 0.01, y - 0.0125, 0), "paint:" + CREAM_D, "xYy" if k.near else "xY", keep=True)
    fb(k, (CASE_D + 0.02, 0.07, m), (xm - 0.01, CASE_TOP, 0), FRAME, "xYy", keep=True)
    fb(k, (0.07, 0.018, m), (x0 + 0.07, CASE_TOP - 0.044, 0), DARK, "xX", keep=False)
    k.lamp((0.05, 0.012, m), (x0 + 0.07, CASE_TOP - 0.05, 0), "lamp:" + WARM, keep=1)


@part
def case_post(k: Kit) -> None:
    k.part("CasePost")
    x0 = HW - WALL_T - CASE_D
    if k.far:
        return
    fb(k, (0.04, CASE_TOP - 0.63, 0.04), (x0 + 0.02, (CASE_TOP + 0.56) / 2, 0), FRAME, "xzZ", keep=1)
    fb(k, (0.014, 0.47, 0.05), (x0 - 0.003, FLOOR + 0.335, 0), FRAME, "xzZ", keep=False)  # the cabinet's stile
    fb(k, (CASE_D - 0.1, CASE_TOP - 0.63, 0.016), (x0 + CASE_D / 2 + 0.01, (CASE_TOP + 0.56) / 2, 0), "paint:" + CREAM_D, "zZ", keep=False)  # a divider


@part
def case_end(k: Kit) -> None:
    k.part("CaseEnd")
    x0 = HW - WALL_T - CASE_D
    xm = x0 + CASE_D / 2
    if k.far:
        fb(k, (CASE_D, CASE_TOP - FLOOR, 0.04), (xm, (CASE_TOP + FLOOR) / 2, 0), ENAMEL, "zZ", keep=True)
        return
    fb(k, (CASE_D + 0.02, CASE_TOP + 0.035 - FLOOR, 0.05), (xm - 0.01, (CASE_TOP + 0.035 + FLOOR) / 2, 0), FRAME, "xzZY", keep=True)
    for sz in (-1, 1):
        fb(k, (CASE_D - 0.08, 1.0, 0.012), (xm, 1.75, sz * 0.026), ENAMEL, "Z" if sz > 0 else "z", keep=1)
        fb(k, (CASE_D - 0.08, 0.96, 0.012), (xm, 0.68, sz * 0.026), "wood:" + TIMBER, "Z" if sz > 0 else "z", keep=1)


@part
def case_plate(k: Kit) -> None:
    k.part("CasePlate")
    x0 = HW - WALL_T - CASE_D
    fb(k, (0.012, 0.2, 1.7), (x0 - 0.006, 0.4, 0), BRASSY, "xyYzZ" if k.near else "x", keep=True)
