"""The yard's street lantern (the "lamps" build, the far yards' lamps and the bin bay's post).

An old-town cast-iron post: an eight-sided foot, a pedestal with its bolted door, a reeded shaft,
the lamplighter's ladder arm, and a glazed lantern under a vented hood. Origin on the ground on the
post's axis; +Z is the side the relay box and the pedestal's door face.

What the game relies on and this keeps: the lantern's floor at y 3.51 and its glass drum (0.15 m
radius, 0.24 m high, round y 3.63: YardArt.LAMP_GLASS_Y). THE GLASS IS NOT IN THIS FILE: the game
draws it with its own shader (art/shaders/street_glass.gdshader, see
systems/camp/machines/yard_lamp_model.gd), six panes that meet behind the six glazing bars here
(at 0, 60, ... degrees from +X). The yard's light hangs on the axis under the lantern (y 3.32);
the post's solid is 0.3 m square and 2 m high; signs hang on the shaft at about 2.7 m.

One part, `YardLamp`. Its only lamp is the relay box's pilot light.
"""
import math

from kit import *  # noqa: F401,F403
from kit import _rot_to as kit_rot

NAME = "yard_lamp"

FLOOR = 3.51     # the lantern's floor: the glass stands on it
GLASS_TOP = 3.75
BAR_R = 0.163    # the glazing bars' circle (the glass is at 0.15)
PALE = mix(TEAL, CREAM, 0.36)   # old-town enamel, sun-faded
ENAMEL = "worn:" + PALE
ENAMEL_L = "worn:" + mix(TEAL, CREAM, 0.5)
ENAMEL_R = "rusty:" + mix(TEAL, CREAM, 0.42)


def _ring(k: Kit, r, y, h, mat, out=0.012, seg=16, keep=None) -> None:
    """A band round the post: its two lips and the outside face."""
    k.lathe([(r - out, y), (r, y + h * 0.2), (r, y + h * 0.8), (r - out, y + h)], (0, 0, 0), mat, seg=seg, caps=False, keep=keep, size=0.2 if keep is None else None)


def _foot(k: Kit) -> None:
    iron = "worn:" + shade(GRAPHITE, 1.15)
    # the eight-sided ground plate and plinth (flats to the front), then the round pedestal
    k.lathe([(0.305, 0.0), (0.305, 0.05), (0.28, 0.075), (0.235, 0.085), (0.235, 0.16), (0.21, 0.185)], (0, 0, 0), iron, (0, 22.5, 0), seg=8, crease=20.0, keep=True)
    if k.far:
        k.lathe([(0.19, 0.18), (0.185, 0.56), (0.10, 0.70), (0.07, 0.92)], (0, 0, 0), ENAMEL, seg=8, keep=True, caps=False)
        return
    for a in range(8):
        ang = a * math.tau / 8
        if k.near:
            k.cyl(0.017, 0.016, (math.cos(ang) * 0.262, 0.086, math.sin(ang) * 0.262), "steel:" + STEEL_M, bevel=0.004, seg=6, keep=True)
    k.lathe([(0.195, 0.18), (0.20, 0.20), (0.20, 0.225), (0.185, 0.24), (0.18, 0.50), (0.195, 0.515), (0.195, 0.545), (0.16, 0.565),
        (0.118, 0.62), (0.105, 0.66), (0.128, 0.675), (0.128, 0.70), (0.10, 0.715), (0.082, 0.80), (0.074, 0.90)],
        (0, 0, 0), ENAMEL_R, seg=16, keep=True, caps=False)
    # the pedestal's door: a cast frame, four bolts, a keyhole plate
    k.push((0, 0.37, 0.176))
    k.box((0.15, 0.20, 0.02), (0, 0, 0), ENAMEL_L, bevel=0.006, keep=1)
    k.box((0.115, 0.165, 0.012), (0, 0, 0.009), "panel:" + TEAL, bevel=0.003, fit=True, keep=False)
    if k.near:
        for sx in (-1, 1):
            for sy in (-1, 1):
                k.cyl(0.008, 0.008, (sx * 0.06, sy * 0.085, 0.012), "steel:" + STEEL_M, (90, 0, 0), bevel=0, seg=6, keep=True)
    k.cyl(0.013, 0.008, (0.03, -0.01, 0.017), "steel:" + BRASS, (90, 0, 0), bevel=0, seg=6, keep=False)
    k.pop()


def _shaft(k: Kit) -> None:
    r0, y0, r1, y1 = 0.066, 0.92, 0.050, 2.60
    if k.far:
        k.lathe([(0.066, 0.90), (0.045, 3.36), (0.075, 3.40)], (0, 0, 0), ENAMEL, seg=6, keep=True, caps=False)
        k.box((0.72, 0.035, 0.035), (0, 2.96, 0), ENAMEL, bevel=0, keep=True, faces="yzYZ")
        return
    k.lathe([(0.074, 0.90), (r0, y0), (r1, y1)], (0, 0, 0), ENAMEL_R, seg=16 if k.near else 8, keep=True, caps=False)
    # the reeds: eight cast ribs up the lower shaft, leaning in with its taper
    ln = y1 - y0 - 0.10
    tilt = math.degrees(math.atan((r0 - r1) / (y1 - y0)))
    for i in range(8):
        k.push((0, (y0 + y1) / 2, 0), (0, 22.5 + i * 45.0, 0))
        k.box((0.018, ln, 0.022), ((r0 + r1) / 2 + 0.001, 0, 0), ENAMEL_L, (0, 0, tilt), bevel=0, keep=1 if i % 2 == 0 else False, faces="xzXZ")
        k.pop()
    _ring(k, 0.086, 0.905, 0.045, "worn:" + STEEL_D, keep=1)
    # the knop where the shaft changes, the plain upper length, the neck under the lantern
    k.lathe([(0.052, 2.58), (0.074, 2.60), (0.08, 2.625), (0.074, 2.65), (0.058, 2.665), (0.07, 2.685), (0.07, 2.70), (0.048, 2.72), (0.041, 3.30)],
        (0, 0, 0), ENAMEL, seg=12, keep=True, caps=False)
    k.lathe([(0.041, 3.29), (0.066, 3.315), (0.072, 3.34), (0.066, 3.365), (0.046, 3.38), (0.046, 3.43)], (0, 0, 0), ENAMEL_R, seg=12, keep=1, caps=False)
    # the ladder arm: a boss on the shaft, a bar each way, a turned knob on each end
    ay = 2.96
    k.lathe([(0.044, ay - 0.05), (0.062, ay - 0.035), (0.062, ay + 0.035), (0.044, ay + 0.05)], (0, 0, 0), "worn:" + STEEL_D, seg=12, keep=1, caps=False)
    k.cyl(0.015, 0.62, (0, ay, 0), ENAMEL, (0, 0, 90), bevel=0, seg=8, keep=True)
    for sx in (-1, 1):
        k.lathe([(0.015, 0.0), (0.026, 0.012), (0.03, 0.03), (0.022, 0.05), (0.0, 0.058)], (sx * 0.31, ay, 0), "steel:" + BRASS, (0, 0, -90 * sx), seg=8, keep=1, size=0.1)
        k.lathe([(0.015, 0.0), (0.024, 0.01), (0.015, 0.02)], (sx * 0.075, ay, 0), "worn:" + STEEL_D, (0, 0, -90 * sx), seg=8, keep=False, caps=False)


def _relay(k: Kit) -> None:
    """Strapped on later: a relay box with its pilot light, a stub aerial, the lead down to the ground."""
    if k.far:
        return
    k.box((0.17, 0.27, 0.10), (0, 1.35, 0.112), "worn:" + CREAM, bevel=0.016, keep=1)
    k.box((0.13, 0.19, 0.01), (0, 1.335, 0.165), "panel:" + CREAM_D, bevel=0.003, fit=True, keep=False)
    k.box((0.19, 0.012, 0.125), (0, 1.492, 0.118), "worn:" + STEEL_D, (9, 0, 0), bevel=0, keep=False)
    k.cyl(0.012, 0.01, (0.045, 1.445, 0.166), "steel:" + STEEL_D, (90, 0, 0), bevel=0, seg=8, keep=False)
    k.lamp((0.016, 0.016, 0.008), (0.045, 1.445, 0.172), "pilot:" + AMBER, keep=1)
    k.cyl(0.009, 0.014, (-0.045, 1.30, 0.168), "steel:" + STEEL_M, (90, 0, 0), bevel=0, seg=6, keep=False)
    for y in (1.27, 1.43):
        _ring(k, 0.068, y - 0.014, 0.028, "steel:" + STEEL_M, out=0.006, seg=12, keep=False)
    k.tube([(0.06, 1.48, 0.105), (0.06, 1.92, 0.105)], 0.005, "steel:" + STEEL, seg=5, keep=False)
    k.cyl(0.008, 0.02, (0.06, 1.93, 0.105), "rubber:" + RUBBER, bevel=0, seg=5, keep=False)
    k.cyl(0.017, 0.03, (0, 1.205, 0.125), "steel:" + STEEL_M, bevel=0, seg=6, keep=False)
    # the lead hugs the post, a quarter round from the door, and runs off along the ground
    phi = math.radians(38)
    run = [(0.125, 1.20, 0.0)]
    for y, r in ((1.10, 0.076), (0.93, 0.083), (0.90, 0.098), (0.80, 0.094), (0.715, 0.112), (0.69, 0.14), (0.62, 0.133), (0.56, 0.20), (0.53, 0.208),
            (0.24, 0.20), (0.21, 0.213), (0.175, 0.225), (0.10, 0.25), (0.08, 0.30), (0.03, 0.33), (0.02, 0.52)):
        run.append((r, y, phi))
    pts = [(r * math.sin(a), y, r * math.cos(a)) for r, y, a in run]
    if k.low:
        pts = pts[::2] + [pts[-1]]
    k.tube(pts, 0.011, "rubber:" + RUBBER, seg=5, bend=0.02, keep=1)


def _lantern(k: Kit) -> None:
    hood = "worn:" + mix(TEAL, CREAM, 0.22)
    # the cup that carries the lantern, and its floor (the glass stands on this)
    k.lathe([(0.046, 3.41), (0.07, 3.425), (0.15, 3.465), (0.192, 3.475), (0.205, 3.485), (0.205, FLOOR - 0.003), (0.19, FLOOR), (0.0, FLOOR)],
        (0, 0, 0), ENAMEL, seg=12, keep=True, caps=False)
    # the hood: a rolled rim, the ogee roof, the vent's collar and cap, a brass finial
    k.lathe([(0.0, GLASS_TOP), (0.20, GLASS_TOP), (0.262, 3.758), (0.27, 3.768), (0.266, 3.785), (0.215, 3.815), (0.15, 3.875), (0.118, 3.905),
        (0.112, 3.915)], (0, 0, 0), hood, seg=12, keep=True, caps=False)
    if k.far:
        k.lathe([(0.112, 3.915), (0.04, 3.99)], (0, 0, 0), hood, seg=6, keep=True, caps=False)
        # the glazing bars read as the lantern's corners from far off
        for i in range(0, 6, 2):
            a = i * math.tau / 6
            k.box((0.02, GLASS_TOP - FLOOR, 0.02), (math.cos(a) * BAR_R, (FLOOR + GLASS_TOP) / 2, math.sin(a) * BAR_R), ENAMEL, bevel=0, keep=True, faces="xzXZ")
        return
    k.lathe([(0.098, 3.915), (0.098, 3.95)], (0, 0, 0), "steel:" + shade(IRON, 0.8), seg=12, keep=1, caps=False)  # the vent's dark gap
    k.lathe([(0.105, 3.948), (0.132, 3.95), (0.136, 3.96), (0.06, 3.992), (0.03, 3.998)], (0, 0, 0), hood, seg=12, keep=True)
    k.lathe([(0.03, 3.995), (0.016, 4.012), (0.03, 4.03), (0.026, 4.045), (0.0, 4.07)], (0, 0, 0), "steel:" + BRASS, seg=8, keep=1, caps=False, size=0.1)
    if k.near:
        for i in range(6):  # the vent's posts
            a = (i + 0.5) * math.tau / 6
            k.box((0.014, 0.036, 0.014), (math.cos(a) * 0.105, 3.932, math.sin(a) * 0.105), hood, bevel=0, keep=True)
    # six glazing bars, a foot and a head ring, the band across the panes
    for i in range(6):
        a = i * math.tau / 6
        k.push((math.cos(a) * BAR_R, 0, math.sin(a) * BAR_R), (0, -math.degrees(a), 0))
        k.box((0.02, GLASS_TOP - FLOOR + 0.01, 0.016), (0, (FLOOR + GLASS_TOP) / 2, 0), ENAMEL, bevel=0, keep=True, faces="xzXZ")
        k.pop()
    seg = 12
    _ring(k, 0.176, FLOOR - 0.002, 0.022, ENAMEL_L, out=0.016, seg=seg, keep=1)
    _ring(k, 0.176, GLASS_TOP - 0.02, 0.022, ENAMEL_L, out=0.016, seg=seg, keep=1)
    _ring(k, 0.171, 3.622, 0.014, ENAMEL, out=0.012, seg=seg, keep=1)
    # four scrolled brackets from the neck out under the cup
    for i in range(4):
        k.push((0, 0, 0), (0, 45 + i * 90, 0))
        k.prism([(0.044, 3.30), (0.07, 3.31), (0.115, 3.39), (0.168, 3.455), (0.178, 3.478), (0.12, 3.452), (0.062, 3.43), (0.044, 3.40)], 0.022, (0, 0, 0), ENAMEL_L, keep=1 if i % 2 == 0 else False, crease=30.0)
        k.pop()
    if k.near:  # the door pane's two hinges and its catch, on the +Z side
        a0, a1 = math.radians(60), math.radians(120)
        for y in (3.56, 3.70):
            k.cyl(0.007, 0.03, (math.cos(a0) * BAR_R, y, math.sin(a0) * BAR_R + 0.012), "steel:" + BRASS, bevel=0, seg=5, keep=True)
        k.box((0.022, 0.012, 0.012), (math.cos(a1) * BAR_R, 3.632, math.sin(a1) * BAR_R + 0.012), "steel:" + BRASS, bevel=0, keep=True)


def build(k: Kit) -> None:
    k.part("YardLamp")
    _foot(k)
    _shaft(k)
    _relay(k)
    _lantern(k)
