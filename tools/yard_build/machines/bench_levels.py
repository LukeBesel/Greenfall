"""Research Desk and Request Board for the repaired workbench.

Use the Desk or Requests mesh on the existing Upper pivot (+Z front).
Requests includes the microscope. The drawer, counter, loose tools and
lantern stay in workbench.glb. The worn version is never changed.
"""
from machines._refits import fit
from machines._shelf import upper

NAME = "bench_levels"


def build(k):
    fit(k, [("Desk", 3), ("Requests", 4)], _attachments, base=upper(k.lod))


def _attachments(k, level):
    # Millimetres keep the thin card, ferrule and clip offsets easy to compare.
    def metres(v):
        return tuple(x * .001 for x in v)

    def box(size, pos, mat, bevel=0, keep=1, rot=(0, 0, 0)):
        k.box(metres(size), metres(pos), mat, rot, bevel=bevel * .001,
              keep=keep, fit=False)

    def cyl(radius, height, pos, mat, rot=(0, 0, 0), seg=10, bevel=0, keep=1):
        k.cyl(radius * .001, height * .001, metres(pos), mat, rot,
              bevel=bevel * .001, seg=seg, keep=keep)

    iron = "steel:444950"
    teal = "chipped:388687"
    ivory = "worn:d9d2c4"
    brass = "steel:b49054"
    orange = "paint:d9782b"
    dark = "rubber:263748"
    eye = (45, 0, 0)
    wheel = (0, 0, 90)

    # III. Clamp to the shelf lip at z = -210 mm. The stage hangs above
    # the loose clipboard and leaves the lamp's articulated arm clear.
    box((142, 56, 102), (270, 1817, -169), teal, bevel=6, keep=2)
    box((85, 403, 66), (270, 1613, -140), iron, bevel=8, keep=2)
    box((328, 44, 358), (270, 1405, 14), teal, bevel=8, keep=2)
    box((156, 118, 267), (270, 1594, -21), ivory, bevel=14, keep=2)
    if k.far:
        box((160, 134, 166), (270, 1567, 72), teal, keep=2)
        box((123, 159, 124), (270, 1690, 151), dark, keep=2, rot=eye)
    else:
        # Objective over the slide, inclined eyepiece and outboard focus wheel.
        cyl(87, 104, (270, 1582, 78), teal, seg=12, bevel=7)
        cyl(52, 66, (270, 1514, 78), brass)
        cyl(60, 194, (270, 1679, 133), dark, eye)
        cyl(63, 65, (367, 1581, 43), orange, wheel, bevel=5)
        cyl(61, 17, (270, 1524, 78), dark, keep=0)
        cyl(45, 23, (270, 1477, 78), iron, keep=0)
        cyl(70, 33, (270, 1735, 189), brass, eye, seg=12, keep=0)
        cyl(47, 12, (270, 1750, 204), "paint:68c5ce", eye, seg=12, keep=0)
        cyl(31, 12, (405, 1581, 43), iron, wheel, seg=8, keep=0)
        box((220, 12, 138), (270, 1431, 78), ivory)
        box((81, 24, 52), (270, 1447, 78), "paint:c9844e",
            bevel=4, keep=0, rot=(0, -20, 0))

    if level != 4:
        return

    # IV. The back of the board sits on a second shoe on the same lip.
    # On Far, give the board the full depth of the shoe and merge the slips.
    box((498, 49, 85), (-137, 1813, -180), iron)
    box((547, 374, 116 if k.far else 37), (-137, 1823, -162 if k.far else -123),
        "wood:976335", bevel=8, keep=2)
    if k.far:
        box((474, 242, 16), (-137, 1822, -98), ivory, keep=2)
        return

    box((523, 344, 12), (-137, 1824, -100), "paint:2e6a6c")
    box((532, 33, 23), (-137, 1976, -86), orange, bevel=4)
    # Three uneven paper slips hang from brass clips on the orange rail.
    for i, height, angle, paper in ((-1, 212, -4, "cloth:f1dfb0"),
                                   (0, 251, 2, "cloth:f6edda"),
                                   (1, 230, -5, "cloth:90cdc1")):
        x = -137 + 162 * i
        roll = (0, 0, angle)
        box((132, height, 9), (x, 1949 - height / 2, -91), paper, rot=roll)
        box((58, 52, 20), (x, 1941, -78), iron, keep=1)
        box((36, 15, 8), (x, 1943, -66), brass, keep=0)
        for j in range(3):
            width, offset = (55, 17) if j == 2 else (90, 0)
            box((width, 8, 4), (x - offset, 1877 - j * 31, -85),
                dark, keep=1 if j == 0 else 0, rot=roll)
