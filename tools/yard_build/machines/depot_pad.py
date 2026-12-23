"""The depot's weigh plate and its scale post (automation/depot.gd), beside the chest incinerator.

Three parts, each in its own frame:

`Plate`     the weigh plate, origin at its centre on the ground. 3.23 m square (Depot.PAD_RADIUS
            1.7 x 1.9, as YardArt.depot_pad made it) and nowhere higher than 0.105 m: bales and
            robots roll over it, and the game's green deposit border floats at 0.112 m.
`ScalePost` the dial post, origin at its foot, the dial facing +Z. The dial's centre is at
            (0, 1.45, 0) (YardArt.SCALE_DIAL_Y); the game hangs its "kg" label at z 0.125 and the
            needle's pivot at z 0.13, so the face is behind both and the bezel stands in front. The
            post's solid is a 0.12 m cylinder 1.4 m high; the lamp sits where the old one did
            (y 1.82) and the game's small light shines from (0, 1.87, 0.1).
`Needle`    the hand, origin on its pivot, turning round Z. It rests pointing up (the dial's zero
            is at the top, like a hanging scale) and swings clockwise when a bale is weighed.
"""
import math

from kit import *  # noqa: F401,F403
from kit import _rot_to as kit_rot

NAME = "depot_pad"
SEED = 31

S = 3.23            # the plate's side
H = S / 2
TOP = 0.07          # the frame's top
DECK = 0.088        # top of the tread plates
SLOPE = 0.05        # the roll-on edge's width
DECK_H = 1.40       # half the deck inside its retaining frame
CELL = DECK_H * 2 / 3
DRAIN = 0.25        # half the drain's opening
DIAL_Y = 1.45
FACE_Z = 0.118

YELLOW = mix(OCHRE, "e8c860", 0.55)


def _stud(k: Kit, pos, normal=(0, 1, 0), r=0.014) -> None:
    """A plain bolt head (near only)."""
    if k.near:
        k.cyl(r, r * 0.7, pos, "steel:" + STEEL_M, kit_rot(normal), bevel=0, seg=6, keep=True)


def _plate(k: Kit) -> None:
    k.part("Plate")
    frame = "worn:" + shade(STEEL_D, 1.25)
    inner = H - SLOPE
    if k.far:
        k.box((S, TOP, S), (0, TOP / 2, 0), frame, bevel=0, keep=True, faces="xzXYZ")
        k.box((DECK_H * 2, DECK - TOP, DECK_H * 2), (0, (DECK + TOP) / 2, 0), "tread:" + shade(STEEL_M, 1.3), bevel=0, keep=True, faces="xzXYZ")
        for side in range(4):
            k.push((0, TOP, 0), (0, side * 90, 0))
            k.hazard((2.79, 0.13), (0, 0, 1.495), (-90, 0, 0), keep=True)
            k.box((0.2, 0.105, 0.2), (H - 0.1, 0.0525 - TOP, H - 0.1), "chipped:" + ORANGE, bevel=0, keep=True, faces="xzXYZ")
            k.pop()
        return
    # The frame: four pieces round the drain pit, a sloped roll-on edge all round.
    w = (inner * 2 - DRAIN * 2) / 2
    for s in (-1, 1):
        k.box((inner * 2, TOP, w), (0, TOP / 2, s * (DRAIN + w / 2)), frame, bevel=0, keep=True, faces="xzXYZ")
        k.box((w, TOP, DRAIN * 2), (s * (DRAIN + w / 2), TOP / 2, 0), frame, bevel=0, keep=True, faces="xXYZ")
    for side in range(4):
        k.push((0, 0, 0), (0, side * 90, 0))
        k.prism([(inner, 0), (H, 0), (H, 0.022), (inner, TOP)], S, (0, 0, 0), frame, keep=True)
        # hazard band, the deck's retaining angle, a worn bright strip where things roll on
        k.hazard((2.79, 0.13), (0, TOP, 1.495), (-90, 0, 0), keep=True)
        k.box((DECK_H * 2 + 0.06, DECK - TOP, 0.03), (0, (DECK + TOP) / 2, DECK_H + 0.015), "worn:" + STEEL_M, bevel=0, keep=True, faces="xzXYZ")
        # corner bumper: a low cast block, bolted down
        c = H - 0.1
        k.box((0.2, 0.105, 0.2), (c, 0.0525, c), "chipped:" + ORANGE, bevel=0.028, keep=True)
        _stud(k, (c, 0.102, c), r=0.022)
        if k.near:  # the frame's hold-down bolts, between the stripes and the edge
            for i in range(5):
                _stud(k, (-1.2 + i * 0.6, TOP + 0.003, H - SLOPE - 0.012), r=0.011)
        k.pop()
    # The deck: eight tread plates round the drain, each screwed down at its corners.
    shades = (1.5, 1.34, 1.44, 1.3, 0.0, 1.48, 1.38, 1.52, 1.32)
    kinds = ("tread", "tread", "tread", "tread", "", "tread", "tread", "tread", "tread")
    tint = {2: mix(STEEL_M, RUST, 0.22), 6: mix(STEEL_M, GREEN, 0.3)}  # two plates came off other machines
    size = CELL - 0.018
    for iz in range(3):
        for ix in range(3):
            i = iz * 3 + ix
            cx, cz = (ix - 1) * CELL, (iz - 1) * CELL
            if i == 4:
                continue
            k.box((size, DECK - TOP, size), (cx, (DECK + TOP) / 2, cz), kinds[i] + ":" + shade(tint.get(i, mix(STEEL_M, "6a6660", 0.5)), shades[i]), bevel=0.004, keep=True, faces="xzXYZ" if k.low else "xyzXYZ")
            if k.near:
                d = size / 2 - 0.05
                for sx in (-1, 1):
                    for sz in (-1, 1):
                        _stud(k, (cx + sx * d, DECK + 0.003, cz + sz * d), r=0.017)
    # The drain: a stained surround, a dark pit, a bar grate flush with the deck.
    sw = (size - DRAIN * 2) / 2
    sur = "plate:" + shade(STEEL_M, 1.1)
    for s in (-1, 1):
        k.box((size, DECK - TOP, sw), (0, (DECK + TOP) / 2, s * (DRAIN + sw / 2)), sur, bevel=0, keep=True, faces="xzXYZ")
        k.box((sw, DECK - TOP, DRAIN * 2), (s * (DRAIN + sw / 2), (DECK + TOP) / 2, 0), sur, bevel=0, keep=True, faces="xXYZ")
        _stud(k, (s * (DRAIN + sw / 2), DECK + 0.002, DRAIN + sw / 2), r=0.013)
        _stud(k, (s * (DRAIN + sw / 2), DECK + 0.002, -DRAIN - sw / 2), r=0.013)
    k.box((DRAIN * 2, 0.012, DRAIN * 2), (0, 0.012, 0), "steel:" + shade(IRON, 0.55), bevel=0, keep=True, faces="Y", ao=0.6)
    if k.near:
        k.cyl(0.07, 0.006, (0.06, 0.021, -0.04), "steel:" + shade(IRON, 0.3), bevel=0, seg=10, keep=True)
        for z in (-0.14, 0.14):  # the bearers under the bars
            k.box((DRAIN * 2, 0.03, 0.03), (0, 0.05, z), "steel:" + shade(IRON, 0.8), bevel=0, keep=True, faces="zYZ")
    bars = 8 if k.near else 4
    pitch = DRAIN * 2 / bars
    for i in range(bars):
        k.box((pitch * 0.5, 0.026, DRAIN * 2), (-DRAIN + pitch * (i + 0.5), DECK - 0.013, 0), "steel:" + shade(STEEL_M, 1.15), bevel=0, keep=True, faces="xXYZ")
    # Painted on the tread: three chevrons on the far plate and an arrow on the near one, towards +X as the old marks (the far yards' bin stands that way).
    paint = "worn:" + YELLOW
    lift = DECK + 0.0025
    for i in range(3):
        y0 = -0.21 + i * 0.16
        k.prism([(-0.30, y0), (-0.30 + 0.085, y0), (0, y0 + 0.13), (0.30 - 0.085, y0), (0.30, y0), (0, y0 + 0.2)], 0.004,
            (0, lift, -CELL), paint, (-90, -90, 0), keep=1)
    k.prism([(-0.07, -0.24), (0.07, -0.24), (0.07, 0.02), (0.2, 0.02), (0, 0.25), (-0.2, 0.02), (-0.07, 0.02)], 0.004,
        (0, lift, CELL), paint, (-90, -90, 0), keep=1)
    if k.near:
        # Four load-cell covers (the plate is a scale) and two lifting sockets.
        for sx in (-1, 1):
            for sz in (-1, 1):
                k.cyl(0.075, 0.008, (sx * (CELL + 0.2), DECK + 0.003, sz * (CELL + 0.2)), "steel:" + shade(STEEL, 0.95), bevel=0.003, seg=12, keep=True)
                k.box((0.09, 0.004, 0.018), (sx * (CELL + 0.2), DECK + 0.008, sz * (CELL + 0.2)), "steel:" + shade(IRON, 0.7), (0, 45 * sx * sz, 0), bevel=0, keep=True)
        for sx in (-1, 1):
            k.box((0.16, 0.006, 0.06), (sx * CELL, DECK + 0.002, 0.3), "steel:" + shade(IRON, 0.6), bevel=0, keep=True)


def _dial(k: Kit) -> None:
    """The round dial cabinet: its axis along Z, the face at FACE_Z."""
    body = "worn:" + CREAM
    trim = "paint:" + TEAL_D
    k.push((0, DIAL_Y, 0), (90, 0, 0))  # local +Y is now +Z (the front)
    if k.far:
        k.lathe([(0.27, -0.1), (0.27, 0.15)], (0, 0, 0), body, seg=30, keep=True, crease=50)
        k.lathe([(0.288, 0.08), (0.288, 0.15), (0.216, 0.15)], (0, 0, 0), trim, seg=30, keep=True, caps=False, crease=50)
        k.pop()
        return
    k.lathe([(0.20, -0.105), (0.25, -0.098), (0.27, -0.078), (0.27, 0.082)], (0, 0, 0), body, seg=28, keep=True, caps=False)
    k.lathe([(0.27, 0.078), (0.29, 0.09), (0.29, 0.136), (0.276, 0.15), (0.232, 0.15), (0.216, FACE_Z)], (0, 0, 0), "steel:" + STEEL, seg=28, keep=True, caps=False)
    # the face, its chapter ring, the scale's last quarter marked in orange
    k.lathe([(0.2165, FACE_Z - 0.001), (0.0, FACE_Z - 0.001)], (0, 0, 0), "paint:efe9da", seg=28, keep=True, caps=False)
    k.lathe([(0.203, FACE_Z), (0.196, FACE_Z)], (0, 0, 0), "paint:" + GRAPHITE, seg=28, keep=1, caps=False)
    k.lathe([(0.03, FACE_Z + 0.003), (0.0, FACE_Z + 0.003)], (0, 0, 0), "steel:" + STEEL_D, seg=10, keep=1, caps=False)
    # back cover with its screws, a cable gland underneath
    k.lathe([(0.0, -0.109), (0.205, -0.109)], (0, 0, 0), "worn:" + CREAM_D, seg=28, keep=True, caps=False)
    k.lathe([(0.205, -0.109), (0.205, -0.1)], (0, 0, 0), "worn:" + CREAM_D, seg=28, keep=False, caps=False)
    k.pop()
    if k.near:
        k.push((0, DIAL_Y, 0))
        for i in range(36):  # ticks: zero at the top, clockwise
            a = math.radians(i * 10)
            major = i % 3 == 0
            r = 0.178 if major else 0.184
            k.box((0.009 if major else 0.005, 0.03 if major else 0.018, 0.002), (math.sin(a) * r, math.cos(a) * r, FACE_Z + 0.001),
                "paint:" + GRAPHITE, (0, 0, -i * 10), bevel=0, keep=True, faces="Z")
        for i in range(8):  # the overload band, from 250 to 330 degrees
            a = math.radians(255 + i * 10)
            k.box((0.03, 0.012, 0.002), (math.sin(a) * 0.152, math.cos(a) * 0.152, FACE_Z + 0.001), "paint:" + ORANGE, (0, 0, -math.degrees(a)), bevel=0, keep=True, faces="Z")
        k.prism([(-0.014, 0.135), (0.014, 0.135), (0, 0.158)], 0.002, (0, 0, FACE_Z + 0.001), "paint:" + ORANGE, keep=True)  # the zero mark
        for i in range(6):
            a = math.radians(30 + i * 60)
            _stud(k, (math.sin(a) * 0.17, math.cos(a) * 0.17, -0.111), (0, 0, -1), r=0.011)
            _stud(k, (math.sin(a) * 0.254, math.cos(a) * 0.254, 0.151), (0, 0, 1), r=0.009)
        k.quad((0.11, 0.045), (0.0, 0.07, -0.110), "paint:ffffff@label", (0, 180, 0), keep=True)
        k.pop()
    # a short rain hood over the top of the face
    k.push((0, DIAL_Y, 0), (0, 0, 160))
    k.lathe([(0.298, 0.03), (0.298, 0.185)], (0, 0, 0), trim, (90, 0, 0), seg=14, keep=1, caps=False, sweep=140)
    k.lathe([(0.291, 0.185), (0.291, 0.03)], (0, 0, 0), "paint:" + shade(TEAL_D, 0.7), (90, 0, 0), seg=14, keep=1, caps=False, sweep=140)
    if k.near:
        k.lathe([(0.298, 0.185), (0.291, 0.185)], (0, 0, 0), trim, (90, 0, 0), seg=14, keep=True, caps=False, sweep=140)
    k.pop()
    # the zero-adjust knob on the side
    k.cyl(0.024, 0.03, (0.283, DIAL_Y - 0.06, 0.0), "paint:" + ORANGE, (0, 0, 90), bevel=0.006, seg=10)
    k.cyl(0.012, 0.03, (0.275, DIAL_Y - 0.06, 0.0), "steel:" + STEEL_D, (0, 0, 90), bevel=0, seg=6, keep=False)


def _post(k: Kit) -> None:
    k.part("ScalePost")
    col = "paint:" + TEAL
    dark = "steel:" + STEEL_D
    # foot plate, anchor bolts, a welded socket with gussets
    k.box((0.34, 0.03, 0.34), (0, 0.015, 0), "worn:" + shade(STEEL_D, 1.2), bevel=0.006, keep=True)
    for sx in (-1, 1):
        for sz in (-1, 1):
            if k.near:
                k.cyl(0.02, 0.018, (sx * 0.125, 0.039, sz * 0.125), "steel:" + STEEL_M, bevel=0, seg=6, keep=True)
                k.cyl(0.011, 0.02, (sx * 0.125, 0.05, sz * 0.125), "steel:" + STEEL, bevel=0, seg=6, keep=True)
    k.cyl(0.082, 0.11, (0, 0.085, 0), dark, bevel=0.012, seg=14, keep=1)
    if not k.far:
        for i in range(4):
            k.push((0, 0.03, 0), (0, 45 + i * 90, 0))
            k.prism([(0.07, 0), (0.17, 0), (0.07, 0.14)], 0.012, (0, 0, 0), dark, keep=k.near)
            k.pop()
    # the column, a clamp with the orange collar under the head
    k.lathe([(0.062, 0.06), (0.062, 0.22), (0.062, 1.09), (0.062, 1.18)], (0, 0, 0), col, seg=14, keep=True, caps=False)  # rings, so the shade of the ends stays at the ends
    k.cyl(0.072, 0.05, (0, 1.06, 0), "paint:" + ORANGE, bevel=0.008, seg=14, keep=1)
    k.cyl(0.07, 0.035, (0, 0.24, 0), "steel:" + STEEL_M, bevel=0.006, seg=12)
    # the cradle the cabinet sits in
    k.cyl(0.09, 0.03, (0, 1.165, 0), dark, bevel=0.006, seg=14, keep=1)
    k.box((0.30, 0.06, 0.15), (0, 1.2, -0.005), "paint:" + TEAL_D, bevel=0.012, keep=1)
    for sx in (-1, 1):
        k.box((0.05, 0.07, 0.13), (sx * 0.15, 1.235, -0.005), "paint:" + TEAL_D, (0, 0, sx * 34), bevel=0.01, keep=1)
        _stud(k, (sx * 0.15, 1.205, 0.071), (0, 0, 1), r=0.012)
    _dial(k)
    # the lamp on top: a base, an amber lens under a wire guard and cap
    lz = -0.015
    k.cyl(0.062, 0.05, (0, DIAL_Y + 0.29, lz), dark, bevel=0.01, seg=12, keep=True)
    k.lathe([(0.05, DIAL_Y + 0.315), (0.052, DIAL_Y + 0.37), (0.046, DIAL_Y + 0.415), (0.03, DIAL_Y + 0.435)], (0, 0, lz), "lamp:" + AMBER, seg=12, keep=True, crease=80)
    k.cyl(0.036, 0.014, (0, DIAL_Y + 0.44, lz), dark, bevel=0.004, seg=10, keep=1)
    if k.near:
        for i in range(4):
            a = math.radians(45 + i * 90)
            cx, cz = math.sin(a), math.cos(a)
            k.tube([(cx * 0.06, DIAL_Y + 0.31, lz + cz * 0.06), (cx * 0.062, DIAL_Y + 0.40, lz + cz * 0.062), (cx * 0.03, DIAL_Y + 0.44, lz + cz * 0.03)],
                0.004, "steel:" + STEEL_M, seg=4, keep=True, bend=0.02)
    # the signal cable: out of the cabinet's back, down the post in conduit, into the plate's edge
    # (in three runs: a tube shades whatever is inside its bounding box)
    cable = "rubber:" + RUBBER
    k.tube([(0, DIAL_Y - 0.2, -0.105), (0, DIAL_Y - 0.26, -0.15), (0, 1.12, -0.08), (0, 1.0, -0.08)], 0.014, cable, seg=6, keep=1, bend=0.05, ao=0.9)
    k.tube([(0, 1.0, -0.08), (0, 0.2, -0.08)], 0.014, cable, seg=6, keep=1)
    k.tube([(0, 0.2, -0.08), (0, 0.16, -0.08), (0, 0.045, -0.1), (-0.1, 0.04, -0.14), (-0.2, 0.04, -0.14)], 0.014, cable, seg=6, keep=1, bend=0.05)
    # a terminal box on the back of the post, the conduit running through it
    k.box((0.13, 0.19, 0.075), (0, 0.72, -0.1), "worn:" + CREAM, bevel=0.012, keep=1)
    k.box((0.105, 0.165, 0.01), (0, 0.72, -0.14), "panel:" + CREAM_D, bevel=0, keep=False, fit=True, faces="z")
    k.lamp((0.018, 0.018, 0.006), (0.04, 0.79, -0.139), "pilot:" + AMBER, keep=False)
    if k.near:
        k.cyl(0.022, 0.03, (0, DIAL_Y - 0.205, -0.108), "steel:" + STEEL_M, (62, 0, 0), bevel=0.004, seg=8, keep=True)
        for y in (0.3, 0.5, 0.95, 1.1):
            k.box((0.05, 0.022, 0.03), (0, y, -0.072), "steel:" + STEEL_M, bevel=0, keep=True)
        k.box((0.06, 0.05, 0.07), (-0.2, 0.035, -0.14), "steel:" + STEEL_D, bevel=0.008, keep=True)


def _needle(k: Kit) -> None:
    k.part("Needle")
    if k.far:
        return
    red = "paint:c23a1c"
    k.prism([(-0.011, -0.055), (0.011, -0.055), (0.0075, 0.0), (0.0022, 0.168), (-0.0022, 0.168), (-0.0075, 0.0)], 0.005, (0, 0, 0), red, keep=True)
    k.cyl(0.02, 0.005, (0, -0.052, 0), red, (90, 0, 0), bevel=0, seg=10, keep=False)
    k.cyl(0.024, 0.011, (0, 0, 0), "steel:" + STEEL_D, (90, 0, 0), bevel=0.003, seg=10, keep=True)
    k.cyl(0.009, 0.014, (0, 0, 0), "steel:" + STEEL, (90, 0, 0), bevel=0, seg=6, keep=False)


def build(k: Kit) -> None:
    _plate(k)
    _post(k)
    _needle(k)
