"""The Locker (systems/camp/locker_cabinet.gd): a settlers' two-door kit cabinet.

Front +Z, origin on the ground, 1.3 x 2.2 x 0.75 m solid (the game's LockerSolid). One part.
"""
from kit import *  # noqa: F401,F403

NAME = "locker"


def build(k: Kit) -> None:
    k.part("Locker")
    frame = "paint:" + TEAL
    shell = "worn:" + CREAM
    door = "paint:" + CREAM
    # Plinth on four rubber feet, a kick plate with hazard ends.
    k.box((1.30, 0.12, 0.74), (0, 0.10, 0), "steel:" + STEEL_D, bevel=0.02, keep=True)
    for sx in (-1, 1):
        for sz in (-1, 1):
            k.cyl(0.06, 0.045, (sx * 0.54, 0.022, sz * 0.27), "rubber:" + RUBBER, seg=10, bevel=0.008)
        k.hazard((0.20, 0.07), (sx * 0.52, 0.10, 0.372))
    k.box((0.60, 0.05, 0.012), (0, 0.10, 0.371), "steel:" + STEEL_M, bevel=0.004)
    # Carcass: side walls, back, top and floor in the frame colour; the doors sit a little proud.
    k.box((1.22, 1.96, 0.66), (0, 1.14, -0.02), shell, bevel=0.035, keep=True)
    for sx in (-1, 1):  # corner posts
        k.box((0.07, 1.98, 0.07), (sx * 0.595, 1.14, 0.30), frame, bevel=0.016, keep=1)
        k.box((0.05, 1.98, 0.05), (sx * 0.60, 1.14, -0.335), frame, bevel=0.012, keep=1)
        # side panel, pressed with a frame and four rivets
        k.box((0.012, 1.30, 0.44), (sx * 0.617, 1.22, -0.02), "panel:" + CREAM_D, bevel=0.004, fit=True, keep=1)
        k.vent(0.30, 0.14, (sx * 0.617, 0.42, -0.02), "paint:" + CREAM_D, (0, sx * 90, 0), slats=4)
    # Crown: a deeper cap with the one orange band under it and a rolled front lip.
    k.box((1.30, 0.11, 0.74), (0, 2.175, -0.02), frame, bevel=0.03, keep=True)
    k.box((1.24, 0.065, 0.02), (0, 2.075, 0.318), "paint:" + ORANGE, bevel=0.005, keep=True)
    k.box((1.26, 0.03, 0.04), (0, 2.235, 0.33), "steel:" + STEEL_M, bevel=0.01)
    # Two doors: pressed frame, recessed upper louvre, a framed lower panel, bar handle, three hinges.
    for sx in (-1, 1):
        x = sx * 0.292
        k.box((0.555, 1.80, 0.045), (x, 1.12, 0.322), door, bevel=0.018, keep=True)
        k.box((0.46, 0.66, 0.014), (x, 0.60, 0.350), "panel:" + CREAM, bevel=0.005, fit=True, keep=1)
        k.box((0.46, 0.50, 0.012), (x, 1.24, 0.349), "paint:" + shade(CREAM, 0.95), bevel=0.005, keep=1)
        k.vent(0.38, 0.24, (x, 1.74, 0.350), "paint:" + CREAM_D, slats=5)
        k.handle(0.30, (x - sx * 0.215, 1.14, 0.347))
        k.box((0.05, 0.36, 0.008), (x - sx * 0.215, 1.14, 0.348), "steel:" + STEEL_M, bevel=0.003)  # scuff plate
        k.box((0.15, 0.055, 0.01), (x, 1.42, 0.357), "steel:" + STEEL_D, bevel=0.003)  # name plate
        k.quad((0.13, 0.026), (x, 1.42, 0.3625), "paint:fff3d8@label")
        for y in (0.42, 1.12, 1.84):
            k.cyl(0.018, 0.11, (sx * 0.575, y, 0.345), "steel:" + STEEL_M, seg=8, bevel=0.004)
        k.bolts((x, 0.60, 0.358), (0.20, 0, 0), (0, 0.30, 0), r=0.01)
        for y in (0.245, 2.0):  # orange corner shoes, as on the incinerator
            k.box((0.09, 0.09, 0.03), (sx * 0.585, y, 0.325), "paint:" + ORANGE, bevel=0.01)
    # The seam between the doors: a rubber stop and a small status window above it.
    k.box((0.022, 1.78, 0.02), (0, 1.12, 0.338), "rubber:" + RUBBER, bevel=0.004)
    k.box((0.30, 0.13, 0.05), (0, 1.975, 0.325), "rubber:" + shade(IRON, 0.8), bevel=0.014, keep=1)
    k.lamp((0.23, 0.07, 0.012), (0, 1.975, 0.352), "pilot:ffb060")
    k.lamp((0.012, 1.60, 0.008), (0, 1.12, 0.350), "pilot:ffb060", keep=1)
    for i in range(3):
        k.cyl(0.011, 0.012, (-0.105 + i * 0.03, 1.885, 0.345), "steel:" + STEEL, (90, 0, 0), seg=6, bevel=0.002)
    # Someone's corner: a hard hat with its lamp on top, a folded blanket, hooks with a coat on the side.
    k.push((0.27, 2.23, -0.04), (0, -18, 0))
    k.dome(0.185, (0, 0.035, 0), "paint:" + OCHRE, seg=16, rings=5, squash=0.88, keep=1)
    k.cyl(0.225, 0.022, (0, 0.035, 0.03), "paint:" + shade(OCHRE, 0.9), seg=16, bevel=0.006)
    k.box((0.07, 0.05, 0.05), (0, 0.10, 0.19), "rubber:" + IRON, bevel=0.012)
    k.lamp((0.045, 0.03, 0.01), (0, 0.10, 0.217), "lamp:" + LAMP, keep=1)
    k.pop()
    k.box((0.42, 0.07, 0.30), (-0.30, 2.265, -0.05), "cloth:" + mix(TEAL, CREAM, 0.35), (0, 8, 0), bevel=0.028, keep=1)
    k.box((0.40, 0.05, 0.28), (-0.29, 2.325, -0.05), "cloth:a99167", (0, -6, 0), bevel=0.022)
    k.box((0.03, 0.05, 0.46), (-0.632, 1.66, -0.02), "steel:" + STEEL_D, bevel=0.008)
    for z in (-0.17, 0.0, 0.17):
        k.tube([(-0.64, 1.66, z), (-0.70, 1.66, z), (-0.70, 1.70, z)], 0.008, "steel:" + STEEL, seg=5, bend=0.012)
    k.box((0.035, 0.62, 0.20), (-0.672, 1.33, -0.12), "cloth:" + mix(RUST, WOODC, 0.5), (0, 0, 3), bevel=0.015, keep=1)
    k.box((0.03, 0.34, 0.11), (-0.668, 1.47, 0.10), "cloth:" + GREEN_L, (0, 0, -2), bevel=0.012)
    # Power: a conduit up the back corner into a junction box, and the lead on the ground.
    k.box((0.16, 0.22, 0.07), (0.50, 0.55, -0.385), "steel:" + STEEL_D, bevel=0.012)
    k.tube([(0.50, 0.66, -0.385), (0.50, 2.05, -0.385), (0.50, 2.12, -0.33)], 0.02, "steel:" + STEEL_M, seg=8, bend=0.04)
    k.tube([(0.50, 0.44, -0.385), (0.52, 0.06, -0.40), (0.74, 0.025, -0.44), (0.95, 0.025, -0.36)], 0.016, "rubber:" + RUBBER, seg=6, bend=0.08)
