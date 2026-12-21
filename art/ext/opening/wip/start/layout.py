"""Greenfall start yard: the shared layout (metres). Blender axes: +X east, +Y north, +Z up.
Godot site-local (x, z) -> here (x, -z). Anchors copied from VerdanceSite.START_YARD_ANCHORS."""
import math, random

PAD_HALF = 10.5                 # the 21 m landing pad (planet/sites/outpost_pad.gd)
QUAY_X = -11.3                  # the quay's edge: the pad's west side is the quay kerb; water beyond
WATER_Z = -1.25
BENCH = (-7.35, -7.5)           # the old workbench; faces east (+X), long axis north-south
POD = (0.0, -9.8)
DEPOT = (-8.0, -2.0)
BIN = (-8.0, 1.3)
LAMP_SW = (-10.2, -10.2)        # lamps_2: the old yard lamp at the pad corner (dark at the start)
BOT_BAY = (8.0, -7.6)           # built later
LOCKER = (8.5, -0.2)            # built later
SIGNAL = (9.4, 7.5)             # built later
LUMI = (-0.5, -1.0)             # where the play frames stand her (pad centre is the spawn)

MAP_X0, MAP_Y0, MAP_SIZE, MAP_PX = -21.0, -22.0, 36.0, 4096

def view(lumi=LUMI, back=6.5, up=3.6):
    """Play camera: behind Lumi on the line bench -> Lumi. Returns cam xyz, unit dir d, right r."""
    dx, dy = BENCH[0] - lumi[0], BENCH[1] - lumi[1]
    n = math.hypot(dx, dy)
    d = (dx / n, dy / n)
    r = (d[1], -d[0])           # screen right
    return (lumi[0] - d[0] * back, lumi[1] - d[1] * back, up), d, r

def ts(t, s, lumi=LUMI):
    """A ground point t metres ahead of the play camera and s metres to screen right."""
    c, d, r = view(lumi)
    return (c[0] + d[0] * t + r[0] * s, c[1] + d[1] * t + r[1] * s)

# Heaps: (x, y, radius, kind). Kinds pick the things in them (see build_scene.py HEAP_KINDS).
HEAPS = [
    (*ts(4.6, -3.3), 1.5, "screens"),     # foreground left: monitors, cases, boxes
    (*ts(5.6, 3.7), 1.3, "boxes"),        # foreground right: cardboard, crate, bottles
    (*ts(10.2, -4.8), 1.5, "tyres"),      # mid left: tyres, bags
    (*ts(10.0, 2.9), 1.2, "bottles"),     # mid right
    (*ts(13.6, -2.3), 1.0, "boxes"),      # by the bench (swept in clean_after)
    (*ts(14.6, 2.3), 0.9, "screens"),     # by the bench (swept in clean_after)
    (*ts(17.5, 3.4), 1.1, "tyres"),       # at the kerb behind the bench
    (-3.6, -12.6, 1.6, "boxes"), (4.5, -13.5, 1.8, "tyres"), (-8.5, -14.5, 1.5, "screens"),
    (9.0, -11.5, 1.4, "bottles"), (-2.5, -17.5, 2.0, "boxes"), (6.0, -18.5, 1.8, "screens"),
    (13.0, -15.0, 2.0, "tyres"), (-7.0, -19.5, 1.6, "bottles"), (1.5, -21.0, 1.5, "tyres"),
    (-9.0, 5.5, 1.3, "boxes"), (-4.0, 6.5, 1.2, "bottles"),
]

def sweep_strokes():
    """The first swept patch round the bench: lanes 0.85 m wide, run east from the kerb. Each is
    (y, x_from, x_to). Rounded ends of unequal length give the patch its made-by-a-tool edge."""
    rng = random.Random(7)
    out = []
    y = -12.1
    while y < -2.9:
        edge = 0.0 if -11.2 < y < -3.9 else -1.2
        out.append((y, -10.45, -3.6 + edge + rng.uniform(-0.9, 0.9)))
        y += 0.8
    return out

def to_px(x, y, n=MAP_PX):
    return ((x - MAP_X0) / MAP_SIZE * n, (1.0 - (y - MAP_Y0) / MAP_SIZE) * n)
