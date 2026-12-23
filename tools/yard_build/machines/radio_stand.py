"""The CD player stand (systems/extras/radio.gd, the yard's "radio" build): a settlers' music corner.

A steel-and-wood console with a salvaged CD deck and an amplifier under a plank top, and two
hi-fi speakers that do not match: a tall wooden floor-stander on a welded stand, and a painted
cabinet on blocks with a small bookshelf speaker strapped on top. Cables run from the amplifier to
both, a crate of disc cases sits on the tall one.

Same place and size as the model it replaces (YardArt.radio_stand): front +X, origin on the ground,
the console 0.74 x 0.94 m with its top at y 0.70 (the boombox stands there: x +-0.13, z +-0.39),
a speaker each side at z +-0.74 turned 12 degrees outward, about 1.1 m tall. One part, "Stand".
"""
from kit import *  # noqa: F401,F403

NAME = "radio_stand"
SEED = 23

TOP_Y = 0.70
DISPLAY = "9a4a10"  # warm amber
METER = "c07a30"
OAK = mix(WOODC, "c9a877", 0.55)  # the planks and crates: paler than the kit's red-brown
WALNUT = mix(WOODC, "7a5a3c", 0.6)  # the old floor-stander's veneer
CASES = [TEAL, CREAM, OCHRE, RUST, GREEN_L, NAVY, CREAM_D, ORANGE, TEAL_D, STEEL, GREEN, CREAM]


def _driver(k: Kit, r: float, pos, ring="steel:" + STEEL_M, cap=CREAM_D, keep=1, bolts=False) -> None:
    """A loudspeaker driver facing local +Z at pos: pressed ring, rubber surround, cone, dust cap."""
    prof = [(r, 0.0), (r, 0.010), (r - 0.012, 0.013), (r - 0.016, 0.009)]
    k.lathe(prof, pos, ring, (90, 0, 0), seg=14, keep=keep, caps=False)
    cone = [(r - 0.016, 0.009), (r - 0.030, 0.012), (r - 0.044, 0.006), (r * 0.36, -0.020)]
    k.lathe(cone, pos, "rubber:" + shade(IRON, 0.75), (90, 0, 0), seg=14, keep=keep, caps=False)
    dome = [(r * 0.36, -0.020), (r * 0.27, -0.008), (r * 0.14, -0.002), (0.0, 0.0)]
    k.lathe(dome, pos, "rubber:" + cap, (90, 0, 0), seg=8, keep=False, caps=False)
    if k.near and bolts:
        for i in range(4):
            a = math.radians(45 + 90 * i)
            k.bolt((pos[0] + math.cos(a) * (r - 0.006), pos[1] + math.sin(a) * (r - 0.006), pos[2] + 0.012), r=0.006)


def _knob(k: Kit, r: float, pos, mat="rubber:" + IRON, mark=CREAM) -> None:
    """A turned knob facing local +Z with a skirt and a pointer line."""
    prof = [(r * 1.18, 0.0), (r * 1.18, 0.006), (r, 0.009), (r * 0.94, 0.030), (r * 0.80, 0.034)]
    k.lathe(prof, pos, mat, (90, 0, 0), seg=10)
    k.box((r * 0.16, r * 0.8, 0.004), (pos[0], pos[1] + r * 0.5, pos[2] + 0.035), "paint:" + mark, bevel=0, keep=False)


def _console(k: Kit) -> None:
    frame = "paint:" + TEAL
    wood = "wood:" + OAK
    # --- welded angle frame: four legs on rubber feet, rails, a low shelf ---------------------
    for sx in (-1, 1):
        for sz in (-1, 1):
            k.box((0.045, 0.655, 0.045), (sx * 0.435, 0.3275, sz * 0.325), frame, bevel=0.008, keep=True)
            k.cyl(0.034, 0.03, (sx * 0.435, 0.015, sz * 0.325), "rubber:" + RUBBER, seg=8, bevel=0.006)
            k.box((0.075, 0.05, 0.075), (sx * 0.435, 0.105, sz * 0.325), "paint:" + ORANGE, bevel=0.008)  # shoe
        # side rails top and bottom, and a perforated side sheet between them
        k.box((0.03, 0.045, 0.62), (sx * 0.438, 0.630, 0), frame, bevel=0.006, keep=1)
        k.box((0.03, 0.045, 0.62), (sx * 0.438, 0.130, 0), frame, bevel=0.006, keep=1)
        k.box((0.010, 0.42, 0.56), (sx * 0.440, 0.385, 0), "worn:" + CREAM, bevel=0.003, keep=True)
        k.box((0.006, 0.30, 0.40), (sx * 0.447, 0.395, 0), "panel:" + CREAM_D, bevel=0.002, fit=True, keep=1)
        k.handle(0.20, (sx * 0.448, 0.50, 0), "steel:" + STEEL, (0, sx * 90, 90), stand=0.035, r=0.009)
    for sz in (-1, 1):
        k.box((0.83, 0.045, 0.03), (0, 0.630, sz * 0.328), frame, bevel=0.006, keep=1)
        k.box((0.83, 0.045, 0.03), (0, 0.130, sz * 0.328), frame, bevel=0.006, keep=1)
    k.box((0.84, 0.022, 0.62), (0, 0.160, 0), wood, bevel=0.005, keep=True)  # low shelf
    # --- plank top, three boards, the middle one a different batch ----------------------------
    for i, (z, w, c) in enumerate(((-0.25, 0.235, OAK), (0.0, 0.25, shade(OAK, 0.86)), (0.252, 0.235, mix(OAK, CREAM_D, 0.2)))):
        k.box((0.95 if i != 1 else 0.93, 0.042, w), (0.004 * (i - 1), TOP_Y - 0.021, z), "wood:" + c, bevel=0.008, keep=True)
    for sx in (-1, 1):  # steel end straps screwed over the board ends
        k.box((0.030, 0.006, 0.72), (sx * 0.462, TOP_Y + 0.001, 0), frame, bevel=0.002, keep=False)
        k.box((0.006, 0.048, 0.72), (sx * 0.479, TOP_Y - 0.022, 0), frame, bevel=0.002, keep=1)
        for z in (-0.25, 0.25):
            k.bolt((sx * 0.462, TOP_Y + 0.005, z), (0, 1, 0), r=0.007)
    # a pair of disc cases left on the front corner of the top, clear of the player
    k.box((0.142, 0.011, 0.125), (0.345, TOP_Y + 0.0055, 0.275), "rubber:" + mix(NAVY, STEEL, 0.25), (0, 14, 0), bevel=0.002, keep=False)
    k.box((0.142, 0.011, 0.125), (0.352, TOP_Y + 0.0165, 0.268), "paint:" + CREAM, (0, -9, 0), bevel=0.002, keep=False)
    k.cyl(0.058, 0.0022, (-0.33, TOP_Y + 0.0012, 0.285), "steel:" + shade(STEEL, 1.12), seg=18, bevel=0, keep=False)  # a bare disc
    k.cyl(0.010, 0.0026, (-0.33, TOP_Y + 0.0014, 0.285), "rubber:" + IRON, seg=8, bevel=0, keep=False)

    # --- the CD deck: a cream steel chassis, front-loading tray half out with a disc on it ----
    dy = 0.535
    k.box((0.80, 0.150, 0.58), (0, dy, -0.005), "worn:" + CREAM, bevel=0.012, keep=True)
    k.box((0.80, 0.008, 0.58), (0, dy + 0.079, -0.005), "steel:" + STEEL_D, bevel=0.002, keep=False)  # lid seam plate
    fz = 0.285  # the deck's face
    k.box((0.78, 0.132, 0.014), (0, dy, fz + 0.005), "paint:" + CREAM, bevel=0.004, keep=1)
    # tray mouth and tray
    k.box((0.31, 0.034, 0.012), (-0.20, dy + 0.028, fz + 0.008), "rubber:" + shade(IRON, 0.6), bevel=0.003, keep=1)
    k.box((0.29, 0.014, 0.16), (-0.20, dy + 0.026, fz + 0.045), "rubber:" + IRON, bevel=0.004, keep=1)
    k.box((0.29, 0.022, 0.012), (-0.20, dy + 0.026, fz + 0.128), "paint:" + CREAM_D, bevel=0.003, keep=1)  # tray lip
    k.cyl(0.060, 0.0024, (-0.20, dy + 0.0345, fz + 0.058), "steel:" + shade(STEEL, 1.15), seg=20, bevel=0, keep=1)
    k.cyl(0.011, 0.004, (-0.20, dy + 0.035, fz + 0.058), "rubber:" + RUBBER, seg=8, bevel=0, keep=False)
    k.cyl(0.021, 0.003, (-0.20, dy + 0.0352, fz + 0.058), "paint:" + ORANGE, seg=12, bevel=0, keep=False)  # label ring
    # the display: a small warm amber window in a dark bezel
    k.box((0.27, 0.066, 0.014), (0.195, dy + 0.022, fz + 0.009), "rubber:" + shade(IRON, 0.7), bevel=0.004, keep=1)
    if k.near:  # track and time, in blocks: "00 00:00"
        for i, x in enumerate((-0.090, -0.064, -0.022, 0.004, 0.046, 0.072)):
            k.box((0.019, 0.034, 0.004), (0.195 + x, dy + 0.022, fz + 0.016), "pilot:" + DISPLAY, bevel=0, keep=True, faces="Z")
        for y in (0.012, 0.032):
            k.box((0.005, 0.005, 0.004), (0.195 + 0.025, dy + y, fz + 0.016), "pilot:" + DISPLAY, bevel=0, keep=True, faces="Z")
    else:
        k.lamp((0.19, 0.034, 0.006), (0.195, dy + 0.022, fz + 0.016), "pilot:" + DISPLAY)
    # transport keys under the tray, knobs under the display
    for i in range(5):
        k.box((0.040, 0.020, 0.012), (-0.30 + i * 0.05, dy - 0.034, fz + 0.016), "paint:" + (ORANGE if i == 0 else CREAM_D), bevel=0, keep=False)
    for i, r in enumerate((0.019, 0.019, 0.026)):
        _knob(k, r, (0.105 + i * 0.075, dy - 0.034, fz + 0.012), "steel:" + STEEL_M if i < 2 else "rubber:" + IRON, CREAM if i == 2 else IRON)
    k.lamp((0.012, 0.012, 0.006), (0.345, dy - 0.034, fz + 0.015), "pilot:" + AMBER, keep=False)

    # --- the amplifier under it: a different make, navy, a meter window and one big knob ------
    ay = 0.385
    k.box((0.74, 0.125, 0.54), (0.01, ay, -0.02), "chipped:" + NAVY, bevel=0.010, keep=True)
    k.box((0.76, 0.137, 0.018), (0.01, ay, 0.258), "steel:" + STEEL, bevel=0.005, keep=1)  # brushed face
    k.box((0.20, 0.070, 0.010), (-0.22, ay + 0.012, 0.266), "rubber:" + shade(IRON, 0.7), bevel=0.003, keep=1)
    k.lamp((0.078, 0.046, 0.005), (-0.268, ay + 0.012, 0.272), "pilot:" + METER)  # two level meters
    k.lamp((0.078, 0.046, 0.005), (-0.172, ay + 0.012, 0.272), "pilot:" + METER)
    for mx in (-0.268, -0.172):  # the needles
        k.box((0.003, 0.034, 0.002), (mx + 0.008, ay + 0.008, 0.2755), "rubber:" + RUBBER, (0, 0, -24), bevel=0, keep=False)
    _knob(k, 0.036, (0.25, ay, 0.267), "steel:" + STEEL_D, ORANGE)
    for i in range(3):
        _knob(k, 0.015, (0.01 + i * 0.058, ay + 0.018, 0.267), "rubber:" + IRON)
        k.box((0.022, 0.012, 0.010), (0.01 + i * 0.058, ay - 0.034, 0.270), "paint:" + CREAM_D, bevel=0, keep=False)
    k.cyl(0.010, 0.012, (-0.33, ay - 0.034, 0.270), "rubber:" + RUBBER, (90, 0, 0), seg=8, bevel=0.002, keep=False)  # phones socket
    # under the amplifier, on the low shelf: an open-fronted box of disc cases
    k.box((0.70, 0.150, 0.50), (0.01, 0.246, -0.03), "wood:" + shade(OAK, 0.8), bevel=0.006, keep=True)  # record box
    k.box((0.62, 0.105, 0.012), (0.01, 0.246, 0.222), "rubber:" + shade(IRON, 0.55), bevel=0, keep=1)  # its open mouth
    if not k.far:
        x = -0.285
        i = 0
        while x < 0.30:  # spines of disc cases, some leaning, a gap where one is out
            if i != 7:
                lean = -9 if i in (3, 11) else (7 if i == 8 else 0)
                h = 0.094 if i % 5 else 0.086
                k.box((0.011, h, 0.02), (x, 0.186 + h / 2, 0.226), "paint:" + CASES[i % len(CASES)], (0, 0, lean), bevel=0, keep=1 if i % 2 == 0 else False, faces="Z")
            x += 0.0135 if i % 4 else 0.0165
            i += 1
        k.box((0.012, 0.150, 0.014), (0.01, 0.246, 0.226), "wood:" + shade(OAK, 0.9), bevel=0.002, keep=False)  # divider
        k.quad((0.09, 0.02), (-0.22, 0.182, 0.2292), "paint:fff3d8@label", keep=False)

    # --- the back: service panels, sockets, a vent, a cross brace -----------------------------
    bz = -0.296
    k.vent(0.30, 0.085, (0.18, dy, bz), "paint:" + CREAM_D, (0, 180, 0), slats=4)
    k.box((0.22, 0.10, 0.010), (-0.22, dy, bz - 0.004), "panel:" + CREAM_D, (0, 180, 0), bevel=0.003, fit=True, keep=1)
    k.box((0.50, 0.085, 0.010), (0.0, ay, -0.294), "steel:" + STEEL_D, bevel=0.003, keep=1)
    for i in range(4):  # speaker terminals, red and black in pairs
        k.cyl(0.011, 0.022, (-0.20 + i * 0.045, ay + 0.012, -0.305), "rubber:" + (RUST if i % 2 == 0 else RUBBER), (90, 0, 0), seg=8, bevel=0.003, keep=False)
    k.box((0.07, 0.05, 0.02), (0.19, ay, -0.302), "rubber:" + IRON, bevel=0.004, keep=False)  # mains inlet
    for a in (28, -28):  # flat cross brace
        k.box((0.92, 0.028, 0.006), (0, 0.385, -0.350), "paint:" + TEAL_D, (0, 0, a), bevel=0, keep=1)
    k.bolt((0, 0.385, -0.356), (0, 0, -1), r=0.012)


def _tall_speaker(k: Kit) -> None:
    """The wooden floor-stander on a welded stand. Front local +Z, centred, 0.38 square, top 1.06."""
    wood = "wood:" + WALNUT
    # stand: a plate, four splayed legs, a tie
    for sx in (-1, 1):
        for sz in (-1, 1):
            k.tube([(sx * 0.19, 0.0, sz * 0.19), (sx * 0.15, 0.175, sz * 0.15)], 0.014, "steel:" + STEEL_D, seg=6, keep=1, close_ends=True)
            k.cyl(0.026, 0.014, (sx * 0.19, 0.007, sz * 0.19), "rubber:" + RUBBER, seg=8, bevel=0.003)
    k.box((0.36, 0.014, 0.36), (0, 0.182, 0), "steel:" + STEEL_D, bevel=0.003, keep=True)
    for sz in (-1, 1):
        k.box((0.34, 0.016, 0.016), (0, 0.085, sz * 0.17), "steel:" + STEEL_D, bevel=0, keep=False)
    # cabinet
    k.box((0.36, 0.87, 0.35), (0, 0.625, 0), wood, bevel=0.016, keep=True)
    k.box((0.375, 0.022, 0.365), (0, 1.049, 0), "wood:" + shade(WALNUT, 0.82), bevel=0.008, keep=1)  # cap moulding
    k.box((0.375, 0.030, 0.365), (0, 0.204, 0), "wood:" + shade(WALNUT, 0.82), bevel=0.008, keep=1)  # plinth
    # front baffle: tweeter above, the rest behind a tan cloth grille in a thin frame
    k.box((0.31, 0.82, 0.012), (0, 0.625, 0.176), "rubber:" + shade(IRON, 0.85), bevel=0.003, keep=1)
    _driver(k, 0.042, (0, 0.955, 0.182), cap=STEEL)
    k.box((0.29, 0.66, 0.022), (0, 0.565, 0.186), "cloth:" + mix(CREAM, BRASS, 0.28), bevel=0.008, keep=True)
    for sx in (-1, 1):
        k.box((0.012, 0.67, 0.026), (sx * 0.147, 0.565, 0.187), wood, bevel=0, keep=False)
    for y in (0.232, 0.898):
        k.box((0.305, 0.012, 0.026), (0, y, 0.187), wood, bevel=0, keep=False)
    k.box((0.055, 0.016, 0.004), (0, 0.262, 0.199), "steel:" + BRASS, bevel=0.001, keep=False)  # maker's plate, blank
    # back: a pressed panel, a port, two terminals
    k.box((0.26, 0.56, 0.008), (0, 0.62, -0.177), "panel:" + shade(WALNUT, 0.8), (0, 180, 0), bevel=0.003, fit=True, keep=1)
    k.lathe([(0.040, 0.0), (0.040, 0.008), (0.030, 0.008), (0.028, -0.03)], (0, 0.84, -0.181), "rubber:" + RUBBER, (-90, 0, 0), seg=12, keep=False, caps=False)
    k.box((0.07, 0.05, 0.012), (0, 0.42, -0.183), "rubber:" + IRON, bevel=0.003, keep=False)
    # on top: the crate of disc cases, turned a little
    k.push((0.0, 1.06, 0.0), (0, 17, 0))
    cw, cd, ch = 0.33, 0.25, 0.135
    crate = "wood:" + mix(OAK, CREAM_D, 0.25)
    k.box((cw, 0.012, cd), (0, 0.006, 0), crate, bevel=0.002, keep=1)
    for sz in (-1, 1):
        for y in (0.040, 0.105):  # two slats a side, a gap between them
            k.box((cw, 0.050, 0.012), (0, y, sz * (cd / 2 - 0.006)), crate, bevel=0.003, keep=1)
    for sx in (-1, 1):
        k.box((0.012, ch, cd), (sx * (cw / 2 - 0.006), ch / 2, 0), "wood:" + shade(OAK, 0.9), bevel=0.003, keep=True)
        for sz in (-1, 1):
            k.box((0.02, ch, 0.02), (sx * (cw / 2 - 0.022), ch / 2, sz * (cd / 2 - 0.022)), crate, bevel=0, keep=False)
    if k.far:
        k.box((cw - 0.03, 0.12, cd - 0.03), (0, 0.07, 0), "paint:" + CREAM_D, bevel=0, keep=True)
    else:
        x = -0.135
        i = 0
        while x < 0.135:  # cases standing on edge, their spines up; they lean on each other
            lean = (-11, 0, 0, 4, 0, -6, 0, 0, 9, 0)[i % 10]
            h = 0.125
            k.box((0.0105, h, 0.142), (x, 0.014 + h / 2 + (0.006 if i % 3 == 0 else 0), 0.004 * ((i % 3) - 1)), "paint:" + CASES[(i * 5 + 2) % len(CASES)],
                (0, 0, lean), bevel=0, keep=1 if i % 2 == 0 else False)
            x += 0.0125 if i % 5 else 0.019
            i += 1
    k.pop()


def _stacked_speaker(k: Kit) -> None:
    """A painted cabinet on two blocks with a small bookshelf speaker strapped on top."""
    # two concrete blocks
    for sz in (-1, 1):
        k.box((0.40, 0.14, 0.15), (0, 0.07, sz * 0.105), "concrete:" + STEEL, (0, sz * 3, 0), bevel=0.012, keep=True)
    # the big cabinet: teal paint going rusty at the edges, steel corner caps, a dark cloth grille
    k.box((0.42, 0.56, 0.38), (0, 0.42, 0), "worn:" + TEAL, bevel=0.014, keep=True)
    if k.near:
        for sx in (-1, 1):
            for y in (0.16, 0.68):
                for sz in (-1, 1):
                    k.box((0.05, 0.05, 0.05), (sx * 0.19, y, sz * 0.17), "steel:" + STEEL, bevel=0, keep=False)
    k.box((0.36, 0.50, 0.012), (0, 0.42, 0.191), "worn:" + CREAM, bevel=0.003, keep=1)
    k.box((0.33, 0.30, 0.020), (0, 0.335, 0.198), "cloth:" + mix(STEEL_M, CREAM_D, 0.3), bevel=0.007, keep=True)
    k.box((0.34, 0.012, 0.024), (0, 0.492, 0.199), "steel:" + STEEL_M, bevel=0.003, keep=False)  # grille's top rail
    _driver(k, 0.050, (-0.085, 0.585, 0.197), cap=CREAM_D)
    k.lathe([(0.034, 0.0), (0.034, 0.008), (0.026, 0.008), (0.024, -0.03)], (0.095, 0.585, 0.197), "rubber:" + RUBBER, (90, 0, 0), seg=12, keep=False, caps=False)  # bass port
    k.handle(0.16, (0.214, 0.47, 0.0), "steel:" + STEEL, (0, 90, 0), stand=0.03, r=0.009)
    k.handle(0.16, (-0.214, 0.47, 0.0), "steel:" + STEEL, (0, -90, 0), stand=0.03, r=0.009)
    k.box((0.24, 0.30, 0.008), (0, 0.42, -0.192), "panel:" + TEAL, (0, 180, 0), bevel=0.003, fit=True, keep=1)
    k.box((0.07, 0.05, 0.012), (0, 0.24, -0.196), "rubber:" + IRON, bevel=0.003, keep=False)
    # the bookshelf speaker on top: cream, its grille long gone, the woofer bare
    k.push((0.012, 0.70, -0.01), (0, -7, 0))
    k.box((0.27, 0.36, 0.25), (0, 0.184, 0), "chipped:" + CREAM, bevel=0.012, keep=True)
    for sx in (-1, 1):
        k.cyl(0.018, 0.008, (sx * 0.10, 0.004, 0.08), "rubber:" + RUBBER, seg=6, bevel=0, keep=False)
    k.box((0.235, 0.325, 0.010), (0, 0.184, 0.127), "rubber:" + shade(IRON, 0.9), bevel=0.003, keep=1)
    _driver(k, 0.088, (0, 0.135, 0.132), ring="steel:" + STEEL, cap=IRON, bolts=True)
    _driver(k, 0.032, (0, 0.292, 0.132), ring="steel:" + STEEL, cap=BRASS, keep=False)
    for sx in (-1, 1):  # the four pegs a grille used to clip on
        for y in (0.045, 0.325):
            k.cyl(0.006, 0.012, (sx * 0.098, y, 0.136), "rubber:" + RUBBER, (90, 0, 0), seg=6, bevel=0, keep=False)
    k.box((0.10, 0.07, 0.008), (0, 0.20, -0.128), "rubber:" + IRON, bevel=0.002, keep=False)
    k.pop()
    # a ratchet strap over the little one, hooked to the big one's handles (the one orange accent)
    pts = [(-0.218, 0.50), (-0.158, 0.712), (-0.152, 1.074), (0.166, 1.074), (0.172, 0.712), (0.218, 0.50)]
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        ln = math.hypot(x1 - x0, y1 - y0)
        k.box((ln + 0.004, 0.004, 0.034), ((x0 + x1) / 2, (y0 + y1) / 2, 0.02), "cloth:" + ORANGE, (0, 0, math.degrees(math.atan2(y1 - y0, x1 - x0))), bevel=0, keep=1)
    k.box((0.020, 0.075, 0.050), (0.172, 0.90, 0.02), "steel:" + STEEL, bevel=0.004, keep=False)  # the ratchet


def build(k: Kit) -> None:
    k.part("Stand")
    k.push((0, 0, 0), (0, 90, 0))  # authored front +Z, width along X; the game's front is +X
    if k.far:
        k.box((0.90, 0.60, 0.66), (0, 0.35, 0), "worn:" + CREAM, bevel=0, keep=True)
        k.box((0.80, 0.50, 0.02), (0, 0.36, 0.33), "steel:" + STEEL_D, bevel=0, keep=True, faces="Z")
        k.box((0.78, 0.13, 0.02), (0, 0.535, 0.335), "paint:" + CREAM, bevel=0, keep=True, faces="Z")
        for sx in (-1, 1):
            k.box((0.045, 0.655, 0.70), (sx * 0.435, 0.3275, 0), "paint:" + TEAL, bevel=0, keep=True)
        k.box((0.95, 0.045, 0.74), (0, TOP_Y - 0.0225, 0), "wood:" + WOODC, bevel=0, keep=True)
        k.lamp((0.225, 0.040, 0.006), (0.195, 0.557, 0.334), "pilot:" + DISPLAY)
    else:
        _console(k)
    # world z = -0.74 is local x = +0.74: the tall wooden one; the stack on the other side
    k.push((0.74, 0, 0), (0, 12, 0))
    _tall_speaker(k)
    k.pop()
    k.push((-0.74, 0, 0), (0, -12, 0))
    _stacked_speaker(k)
    k.pop()
    if not k.far:
        cab = "rubber:" + RUBBER
        # speaker leads: out of the amplifier's back, down to the ground, up each cabinet's back
        k.tube([(-0.11, 0.397, -0.315), (-0.13, 0.30, -0.40), (0.25, 0.018, -0.46), (0.62, 0.018, -0.40), (0.775, 0.20, -0.215), (0.778, 0.42, -0.19)], 0.008, cab, seg=4, keep=1, bend=0.09)
        k.tube([(-0.20, 0.397, -0.315), (-0.24, 0.26, -0.39), (-0.45, 0.018, -0.43), (-0.66, 0.018, -0.37), (-0.775, 0.16, -0.225), (-0.782, 0.24, -0.205)], 0.008, "rubber:" + RUST, seg=4, keep=1, bend=0.09)
        # up from the big cabinet to the little one on it
        k.tube([(-0.80, 0.25, -0.205), (-0.83, 0.50, -0.225), (-0.79, 0.80, -0.20), (-0.775, 0.90, -0.145)], 0.006, cab, seg=4, keep=False, bend=0.06)
        # mains: from the inlet to a power strip on the ground, and its lead away behind
        k.tube([(0.19, 0.385, -0.315), (0.20, 0.20, -0.40), (0.10, 0.03, -0.52), (0.02, 0.03, -0.56)], 0.010, cab, seg=5, keep=1, bend=0.08)
        k.box((0.26, 0.04, 0.07), (-0.10, 0.022, -0.575), "paint:" + CREAM_D, (0, -8, 0), bevel=0.008, keep=1)
        k.lamp((0.016, 0.008, 0.016), (-0.205, 0.044, -0.59), "pilot:" + AMBER, keep=False)
        k.tube([(-0.23, 0.022, -0.595), (-0.42, 0.014, -0.66), (-0.62, 0.014, -0.60), (-0.84, 0.014, -0.70)], 0.010, cab, seg=5, keep=1, bend=0.10)
    k.pop()
