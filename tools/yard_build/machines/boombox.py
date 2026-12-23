"""The CD player on the music stand (systems/extras/radio.gd, the radio the player builds).

A settlers' boombox, kin to the worn teal radio left on the landing deck: a teal enamel shell with
a cream face, two big drivers in pressed steel rings, a CD well in the middle with a disc in it, a
dark display window under it (the game's amber strip glows there while a song plays), chunky keys
on top with one orange one, a carry handle and a bent aerial.

Same size and place as the code-built one it replaces: front +X, origin under its middle, 0.78 m
wide (Z), 0.38 m tall, 0.26 m deep. Two parts: "Boombox" (everything that stands still) and "Cone"
(one driver, at its own centre facing +X; the game mounts it twice and swells it with the beat).
"""
from kit import *  # noqa: F401,F403
from machines.radio_stand import _driver, _knob

NAME = "boombox"
SEED = 31

W, H, D = 0.78, 0.38, 0.26
CONE_X, CONE_Y, CONE_R = W * 0.31, H * 0.47, 0.112
FZ = D * 0.5  # the front face


def _body(k: Kit) -> None:
    k.ground_ao = False  # it stands on the console's top, not in the dirt
    k.part("Boombox")
    k.push((0, 0, 0), (0, 90, 0))  # authored front +Z, width along X; the game's front is +X
    shell = "worn:" + TEAL
    if k.far:
        k.box((W, H, D), (0, H * 0.5, 0), shell, bevel=0, keep=True)
        k.box((W * 0.92, H * 0.80, 0.01), (0, H * 0.5, FZ), "paint:" + CREAM, bevel=0, keep=True, faces="Z")
        k.pop()
        return
    k.box((W, H, D), (0, H * 0.5, 0), shell, bevel=0.035, keep=True)
    # the cream face, set a little proud, with a dark band across the bottom for the display
    k.box((W * 0.93, H * 0.80, 0.014), (0, H * 0.51, FZ + 0.004), "paint:" + CREAM, bevel=0.006, keep=True)
    k.box((W * 0.93, 0.012, 0.016), (0, H * 0.905, FZ + 0.005), "steel:" + STEEL, bevel=0.003, keep=False)
    # driver wells: a pressed steel ring and a dark pan behind each cone
    for sx in (-1, 1):
        x = sx * CONE_X
        ring = [(CONE_R + 0.024, 0.0), (CONE_R + 0.024, 0.012), (CONE_R + 0.010, 0.018), (CONE_R + 0.002, 0.010)]
        k.lathe(ring, (x, CONE_Y, FZ + 0.008), "steel:" + STEEL, (90, 0, 0), seg=18 if k.near else 10, keep=True, caps=False)
        k.cyl(CONE_R + 0.004, 0.006, (x, CONE_Y, FZ + 0.012), "rubber:" + RUBBER, (90, 0, 0), seg=18 if k.near else 10, bevel=0, keep=True)
        if k.near:
            for i in range(4):
                a = math.radians(45 + 90 * i)
                k.bolt((x + math.cos(a) * (CONE_R + 0.017), CONE_Y + math.sin(a) * (CONE_R + 0.017), FZ + 0.021), r=0.006)
        # a small tweeter above, towards the middle
        k.cyl(0.022, 0.008, (sx * 0.125, H * 0.80, FZ + 0.012), "rubber:" + IRON, (90, 0, 0), seg=8, bevel=0.002, keep=False)
    # the CD well: a dark frame, a disc on its spindle, a hinge bar and an orange eject key
    cy = H * 0.56
    k.box((0.180, 0.180, 0.016), (0, cy, FZ + 0.006), "rubber:" + IRON, bevel=0.008, keep=True)
    k.cyl(0.072, 0.004, (0, cy, FZ + 0.016), "steel:" + STEEL, (90, 0, 0), seg=20 if k.near else 10, bevel=0, keep=1)
    k.cyl(0.024, 0.005, (0, cy, FZ + 0.018), "paint:" + CREAM, (90, 0, 0), seg=10, bevel=0, keep=False)
    k.cyl(0.009, 0.008, (0, cy, FZ + 0.020), "rubber:" + RUBBER, (90, 0, 0), seg=6, bevel=0, keep=False)
    k.box((0.180, 0.014, 0.010), (0, cy + 0.097, FZ + 0.012), "steel:" + STEEL_M, bevel=0.003, keep=False)
    k.box((0.050, 0.020, 0.012), (0.062, cy - 0.105, FZ + 0.012), "paint:" + ORANGE, bevel=0.004, keep=False)
    # the display window (the game's glowing strip sits in it, 0.16 x 0.035 at y H*0.2)
    k.box((0.200, 0.058, 0.012), (0, H * 0.2, FZ + 0.004), "rubber:" + RUBBER, bevel=0.005, keep=True)
    # volume and tuning knobs between the window and the drivers
    if not k.low:
        for sx in (-1, 1):
            _knob(k, 0.016, (sx * 0.128, H * 0.2, FZ + 0.010), "rubber:" + IRON, CREAM)
    # keys on top: five, the middle one orange, in a recessed tray
    k.box((0.44, 0.010, 0.085), (0, H + 0.001, 0.02), "rubber:" + IRON, bevel=0.003, keep=1)
    for i in range(5):
        k.box((0.062, 0.030, 0.062), (-0.16 + i * 0.08, H + 0.014, 0.02), "paint:" + (ORANGE if i == 2 else CREAM), bevel=0.008, keep=1)
    # carry handle: two teal posts and a steel bar with a rubber grip
    hz = -0.04
    for sx in (-1, 1):
        k.box((0.042, 0.11, 0.042), (sx * W * 0.42, H + 0.05, hz), "paint:" + TEAL_D, bevel=0.008, keep=True)
    k.tube([(-W * 0.42, H + 0.10, hz), (W * 0.42, H + 0.10, hz)], 0.013, "steel:" + STEEL, seg=6, keep=True, close_ends=True)
    k.tube([(-0.15, H + 0.10, hz), (0.15, H + 0.10, hz)], 0.019, "rubber:" + RUBBER, seg=6, keep=1, close_ends=True)
    # orange rubber bumpers on the lower corners, feet under them
    for sx in (-1, 1):
        k.box((0.06, 0.10, D + 0.014), (sx * (W * 0.5 - 0.022), 0.052, 0), "rubber:" + ORANGE, bevel=0.012, keep=1)
        k.box((0.09, 0.012, D * 0.8), (sx * W * 0.36, 0.006, 0), "rubber:" + RUBBER, bevel=0.003, keep=False)
        # strap lugs high on the sides
        k.cyl(0.016, 0.014, (sx * (W * 0.5 + 0.004), H * 0.80, 0), "steel:" + STEEL_M, (0, 0, 90), seg=8, bevel=0.003, keep=False)
    # the aerial: folded along the back, then bent up and out
    k.cyl(0.013, 0.03, (W * 0.40, H + 0.004, -D * 0.5 + 0.03), "steel:" + STEEL_M, seg=6, bevel=0.003, keep=False)
    k.tube([(W * 0.40, H + 0.02, -D * 0.5 + 0.03), (W * 0.42, H + 0.20, -D * 0.5 + 0.01), (W * 0.52, H + 0.46, -D * 0.5 - 0.03)], 0.005, "steel:" + STEEL, seg=4, keep=1, bend=0.03)
    k.cyl(0.008, 0.012, (W * 0.52, H + 0.465, -D * 0.5 - 0.03), "steel:" + STEEL, seg=5, bevel=0, keep=False)
    # the back: a battery door, a vent and a maker's label
    if k.near:
        k.box((0.26, 0.15, 0.006), (-0.14, H * 0.38, -FZ - 0.001), "panel:" + TEAL_D, bevel=0.002, fit=True)
        k.vent(0.20, 0.10, (0.20, H * 0.55, -FZ - 0.001), "paint:" + TEAL_D, (0, 180, 0), slats=4, depth=0.012)
        k.quad((0.10, 0.03), (0.20, H * 0.22, -FZ - 0.003), "paint:fff3d8@label", (0, 180, 0))
        k.lamp((0.012, 0.012, 0.006), (-0.128, H * 0.335, FZ + 0.012), "pilot:" + AMBER, keep=False)
    k.pop()


def _cone(k: Kit) -> None:
    k.ground_ao = False
    k.part("Cone")
    k.push((0, 0, 0), (0, 90, 0))
    if k.far:
        k.cyl(CONE_R, 0.004, (0, 0, 0.002), "rubber:" + IRON, (90, 0, 0), seg=8, bevel=0, keep=True)
    else:
        _driver(k, CONE_R, (0, 0, 0), ring="rubber:" + IRON, cap=CREAM_D, keep=True)
    k.pop()


def build(k: Kit) -> None:
    """The cone is shaded on its own: in the file it sits at the origin, inside the body."""
    subs = []
    for i, fn in enumerate((_body, _cone)):
        sub = Kit(k.lod, seed=SEED + i)
        fn(sub)
        subs.append(sub)

    def bake() -> dict:
        out = {}
        for sub in subs:
            out.update(sub.bake())
        return out
    k.bake = bake
