"""Auto-baler hydraulics. Rebuild the fixed ram jackets and gear pump, then
grow a pair of pressure banks up the sides of the existing press.
"""
from machines import baler
from machines._refits import fit

NAME = "baler_levels"


def build(k):
    # Only the twin jackets and pump. Keep the manifold, hoses and lamp socket.
    volumes = [((-.53, 2.86, -.20), (.53, 4.02, .20)),
               ((1.04, .76, -.406), (1.41, 1.13, .16))]
    fit(k, ((f"BodyL{i:02d}", i) for i in range(1, 11)), _hydraulics,
        baler, "Body", volumes, (1156, 396, 180))


def _hydraulics(k, level):
    iron, chrome = "steel:444950", "steel:a8adb2"
    grey, vent = "rubber:2b2d30", "perf:263748"
    skin = ("rusty:b09981" if level < 3 else "chipped:bdb5a8" if level < 6
            else "worn:d9d2c4" if level < 9 else "paint:d9d2c4")
    blue = "worn:4e655e" if level < 4 else "chipped:388687" if level < 7 else "paint:388687"
    hot = "rusty:be6528" if level < 4 else "worn:d9782b" if level < 8 else "paint:d9782b"
    rail = "steel:596067" if level < 6 else "paint:263748"
    left, right = -1.075, 1.25
    front = (90, 0, 0)

    def box(x, y, z, w, h, d, mat, keep=1, bevel=0):
        k.box((w, h, d), (x, y, z), mat, bevel=bevel if k.near else 0, keep=keep)

    def can(x, y, z, r, h, mat):
        k.cyl(r, h, (x, y, z), mat, seg=10 if k.near else 6, bevel=0, keep=1)

    if k.far:
        for x in (-.33, .33):
            box(x, 3.44, 0, .31, 1.12, .31, hot, 2)
            # Far omits the 80 mm crosshead plate. Seat the boot on the beam.
            box(x, 2.885, 0, .395, .18, .385, iron, 2)
            box(x, 3.96, 0, .395, .11, .385, iron, 2)
        box(1.22, .95, -.14, .31, .35, .54, blue, 2)
        box(left, .62, -.04, .32, .89, .78, skin, 2)
        stages = (
            (left, 1.325, -.04, .35, .57, .82, vent),
            (right, 1.43, .045, .29, .65, .28, blue),
            (left, 1.96, -.05, .3, .73, .3, blue),
            (right, 1.72, -.31, .31, 1.26, .31, skin),
            (.095, 2.515, .13, 2.66, .44, .57, rail),
            (left, 3.2, -.05, .305, .97, .305, hot),
            (right, 3.2, -.05, .305, .97, .305, hot),
            (.085, 3.885, -.17, 2.64, .42, .49, rail),
            (.085, 4.11, -.08, 2.66, .04, .75, skin),
        )
        for block in stages[:level - 1]:
            box(*block, keep=2)
        return

    # The rising platen's twin rods still enter these two jackets.
    for x in (-.33, .33):
        k.cyl(.155, .966, (x, 3.44, 0), hot, seg=12 if k.near else 8, bevel=0, keep=1)
        for y in (2.92, 3.96):
            box(x, y, 0, .396, .11, .384, rail)
        if k.near:
            for dx in (-.153, .153):
                for z in (-.138, .138):
                    box(x + dx, 3.44, z, .025, .986, .025, chrome)

    # Finned gear pump on the original right reservoir.
    box(1.22, .807, -.14, .35, .07, .51, iron)
    k.cyl(.16, .52, (1.22, .966, -.14), blue, front, seg=12 if k.near else 7, bevel=0, keep=1)
    k.cyl(.084, .078, (1.22, .966, .154), iron, front, seg=8, bevel=0, keep=1)
    if k.near:
        for z in (-.295, -.145, .005):
            k.cyl(.178, .027, (1.22, .966, z), iron, front, seg=9, bevel=0, keep=0)

    # Return tank, oil cooler, fine filter, surge bottle and high-pressure stage.
    box(-1.05, .224, -.04, .377, .1, .842, iron)
    box(left, .657, -.04, .315, .795, .77, skin, bevel=.026)
    box(left, .685, .349, .084, .48, .024, grey)
    box(left, .611, .365, .039, .278, .014, hot, 0)
    box(-.929, 1.026, -.24, .19, .055, .128, iron)
    if level >= 2:
        box(left, 1.318, -.04, .33, .54, .79, vent)
        for y in (1.08, 1.565):
            box(left, y, -.04, .36, .063, .82, blue)
        if k.near:
            for y in (1.165, 1.27, 1.375, 1.48):
                box(-1.243, y, -.04, .03, .028, .73, chrome)
    if level >= 3:
        box(1.23, 1.14, -.133, .358, .092, .56, rail)
        can(right, 1.454, .047, .133, .56, blue)
        box(right, 1.744, .047, .294, .078, .293, iron)
        box(1.06, 1.738, .075, .4, .067, .08, iron, 0)
    if level >= 4:
        can(left, 1.922, -.054, .155, .67, blue)
        box(left, 2.267, -.054, .33, .094, .33, rail)
        box(-.994, 1.877, -.054, .286, .092, .341, iron)
    if level >= 5:
        can(right, 1.737, -.306, .157, 1.142, skin)
        box(right, 2.291, -.306, .326, .08, .327, rail)
        box(right, 1.542, -.14, .33, .068, .667, iron)

    # Outboard accumulators leave room for the beacon and moving gate.
    if level >= 6:
        box(1.14, 2.53, .207, .57, .17, .334, iron)
        for x in (left, right):
            box(x, 2.525, -.05, .325, .436, .625, rail, bevel=.024)
            box(x, 2.53, .272, .225, .265, .04, blue)
    for x, stage in ((left, 7), (right, 8)):
        if level >= stage:
            can(x, 3.2, -.05, .154, .946, hot)
            for y in (2.79, 3.626):
                box(x, y, -.05, .334, .119, .33, skin)
            if k.near:
                box(x, 3.203, .100, .079, .571, .02, chrome)
    if level >= 9:
        for x in (left, right):
            box(x, 3.879, -.17, .327, .421, .605, rail)
        k.cyl(.089, 2.33, (.0875, 3.874, -.403), blue, (0, 0, 90), seg=8, bevel=0, keep=1)
    if level == 10:
        # The front trim ends at z=.332, safely behind the two-sided sign.
        box(.0875, 4.152, -.077, 2.66, .14, .79, skin, bevel=.027)
        box(.0875, 4.155, .319, 2.41, .054, .026, blue)
