"""Belt drive speed kits. Keep the turntable, belt runs and visible wiring.

The rebuilt motor sits under the original terminal on the little outboard
skid. A bolted saddle carries the inverter and radiator. Only after they are
installed is there a place for the governor, gauge and weather shield.
"""
import math

from machines import conveyor
from machines._refits import fit

NAME = "conveyor_levels"


def build(k):
    volumes = [((1.219, .09, -.64), (1.795, .510, -.22)),
               ((.899, .129, -.263), (1.522, .474, -.15))]
    fit(k, ((f"PadL{i:02d}", i) for i in range(1, 11)), _drive,
        conveyor, "Pad", volumes, (870, 192, 32))


def _drive(k, level):
    iron = "steel:444950"
    nickel = "steel:a8adb2"
    steel = "steel:596067"
    vent = "perf:263748"
    orange = "chipped:d9782b" if level < 5 else "paint:d9782b"
    coat = "rusty:a39278" if level < 4 else "worn:bdb5a8" if level < 8 else "paint:d9d2c4"
    teal = "worn:4e655e" if level < 3 else "chipped:2e6a6c" if level < 6 else "paint:388687"
    side, front = (0, 0, 90), (90, 0, 0)
    mid = 1.331

    def box(x, y, z, w, h, d, mat, keep=1, bevel=0, panel=False):
        k.box((w, h, d), (x, y, z), mat, bevel=bevel, keep=keep, fit=panel)

    if k.far:
        box(1.49, .30, -.43, .58, .38, .385, teal, 2)
        box(1.21, .31, -.218, .642, .379, .112, orange, 2)
        blocks = (
            (mid, .439, -.669, .70, .77, .139, steel),
            (1.15, .814, -.455, .345, .428, .48, coat),
            (1.515, .812, -.455, .388, .436, .485, vent),
            (mid, 1.05, -.46, .828, .103, .526, teal),
            (mid, 1.257, -.46, .37, .332, .372, iron),
            (mid, 1.537, -.46, .491, .376, .38, orange),
            (mid, 1.616, -.262, .327, .293, .077, coat),
            (mid, 1.373, -.46, .756, .455, .231, teal),
            (mid, 1.817, -.46, .699, .207, .48, coat),
        )
        for block in blocks[:level - 1]:
            box(*block, keep=2)
        return

    # 1. Finned casing and pressed pulley guard. Preserve the oil fill and pilot.
    k.cyl(.196, .51, (1.445, .30, -.43), teal, side, seg=14, bevel=0, keep=1)
    k.cyl(.203, .096, (1.73, .30, -.43), coat, side, seg=12, bevel=0, keep=1)
    k.cyl(.148, .013, (1.779, .30, -.43), vent, side, seg=10, bevel=0, keep=1)
    for x in (1.288, 1.368, 1.57):
        k.cyl(.211, .022, (x, .30, -.43), iron, side, seg=9, bevel=0, keep=0)
    box(1.21, .31, -.218, .642, .379, .112, orange, bevel=.027)
    box(1.21, .31, -.157, .51, .231, .017, vent)
    for x in (1.06, 1.367):
        k.cyl(.086, .026, (x, .31, -.148), iron, front, seg=10, bevel=0, keep=1)
        k.cyl(.028, .036, (x, .31, -.139), nickel, front, seg=6, bevel=0, keep=0)

    # 2 to 5. Folded saddle, inverter, louvred cooler and service cap.
    if level >= 2:
        box(mid, .363, -.695, .70, .61, .086, steel)
        box(mid, .625, -.46, .771, .091, .536, teal)
        box(mid, .622, -.189, .654, .044, .013, nickel, 0)
    if level >= 3:
        box(1.15, .838, -.455, .345, .382, .464, coat, bevel=.019)
        box(1.15, .833, -.219, .272, .274, .022, "panel:4e655e", panel=True)
        box(1.15, .877, -.202, .155, .052, .018, iron, 0)
    if level >= 4:
        box(1.515, .838, -.455, .388, .382, .464, vent)
        for y in (.698, .994):
            box(1.515, y, -.455, .407, .06, .498, teal)
        for i in range(4):
            box(1.51, .747 + i * .062, -.226, .366, .019, .056, steel, 0)
    if level >= 5:
        box(mid, 1.053, -.46, .828, .103, .526, teal, bevel=.016)
        box(mid, 1.055, -.194, .566, .049, .014, "steel:d9d2c4@marks", 0)

    # 6 to 10. Regulator, dial drum, visible tachometer, braces and weather hood.
    if level >= 6:
        box(mid, 1.257, -.46, .373, .332, .372, iron, bevel=.017)
        box(mid, 1.257, -.27, .272, .202, .02, orange, 0)
    if level >= 7:
        k.cyl(.246, .38, (mid, 1.537, -.46), orange, front, seg=12, bevel=0, keep=1)
        k.cyl(.209, .031, (mid, 1.537, -.255), iron, front, seg=12, bevel=0, keep=1)
    if level >= 8:
        k.cyl(.174, .086, (mid, 1.537, -.237), coat, front, seg=12, bevel=0, keep=1)
        k.box((.023, .165, .013), (mid - .04, 1.579, -.192), "paint:263748",
              (0, 0, 42), bevel=0, keep=1)
        k.cyl(.031, .025, (mid, 1.537, -.189), iron, front, seg=8, bevel=0, keep=1)
        for angle in (-110, -66, -22, 22, 66, 110):
            f = math.radians(angle)
            pos = (mid - .135 * math.sin(f), 1.537 + .135 * math.cos(f), -.193)
            k.box((.012, .033, .007), pos, orange if angle < -80 else iron,
                  (0, 0, angle), bevel=0, keep=0)
    if level >= 9:
        for x in (1.044, 1.618):
            box(x, 1.358, -.46, .147, .525, .231, teal)
            box(x, 1.556, -.46, .17, .078, .269, nickel, 0)
    if level >= 10:
        box(mid, 1.813, -.46, .699, .102, .48, coat)
        box(mid, 1.866, -.46, .452, .087, .362, vent)
        box(mid, 1.808, -.218, .451, .057, .012, teal, 0)
