"""Recovery mill. First recondition the drive, then fit two staged filters.

The paired grit traps grow from the existing cyclone on the left. Both
risers tie back to it before the twin pressure galleries go on at L12.
"""
from machines import recycler
from machines._refits import fit

NAME = "recycler_levels"


def build(k):
    fit(k, ((f"BodyL{i:02d}", i) for i in range(1, 13)), _filters,
        recycler, "Body", [((1.04, .388, -.08), (1.67, .85, .44))], (696, 144, 0))


def _filters(k, level):
    seg = 10 if k.near else 6 if k.low else 5
    axis = (0, 0, 90)
    steel = "steel:596067"
    iron = "steel:444950"
    teal = "chipped:2e6a6c" if level < 6 else "paint:388687"
    deck = "rusty:8a6350" if level < 4 else "worn:bdb5a8" if level < 9 else "paint:d9d2c4"
    safety = "chipped:d9782b" if level < 5 else "paint:d9782b"
    if not k.far:
        # A transverse motor on the original drive shoe, fan grille outboard.
        k.box((.47, .067, .385), (1.31, .423, .15), iron, bevel=0, keep=1)
        k.cyl(.203, .484, (1.30, .625, .15), safety, axis, bevel=0, seg=14 if k.near else 6, keep=1)
        k.cyl(.211, .136, (1.582, .625, .15), teal, axis, bevel=0, seg=seg, keep=1)
        k.box((.18, .32, .116), (1.30, .54, .383), iron, bevel=0, keep=1)
        k.box((.145, .16, .022), (1.30, .59, .445), deck, bevel=0, keep=0, fit=True)
        k.cyl(.155, .013, (1.652, .625, .15), "perf:2b2d30", axis, bevel=0, seg=10, keep=0)
        for i in range(3):
            k.cyl(.222, .024, (1.165 + .118 * i, .625, .15), "rust:8a3c22" if level < 5 else iron,
                  axis, bevel=0, seg=10, keep=0)

    k.cyl(.267, .31, (-1.55, 2.25, -.30), teal, bevel=0, seg=seg, keep=2)
    if level < 2:
        return
    twin = level >= 6
    k.box((1.45 if twin else .86, .128, .28), (-1.55 if twin else -1.845, 2.26, -.30),
          steel, bevel=0, keep=2)
    for side in ((-1, 1) if twin else (-1,)):
        x = -1.55 + .536 * side
        stage = level if side < 0 else level - 4
        if stage < 3:
            continue
        top = 3.30 if level >= 11 else 3.10 if level >= 10 else 2.89 if stage >= 4 else 2.57
        k.cyl(.176, top - 2.30, (x, (top + 2.30) / 2, -.30), deck, bevel=0, seg=seg, keep=2)
        k.cyl(.19, .064, (x, top - .015, -.30), teal, bevel=0, seg=seg, keep=1)
        k.cyl(.186, .052, (x, 2.369, -.30), iron, bevel=0, seg=9, keep=0)
        if stage >= 5:
            k.box((.44, .135, .162), (x - .27 * side, 2.737, -.30), teal, bevel=0, keep=2)
        if level >= 10:
            k.box((.175, .210, .046), (x, 2.591, -.133), "panel:263748", bevel=0, keep=1, fit=True)
        if level >= 11:
            k.cyl(.186, .052, (x, 2.99, -.30), safety, bevel=0, seg=8, keep=0)
    if level >= 12:
        k.box((1.42, .137, .238), (-1.55, 3.322, -.30), teal, bevel=0, keep=2)
