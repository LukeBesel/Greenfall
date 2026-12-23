"""The Auto-baler (automation/auto_baler.gd): a vertical hydraulic baling press on a skid.

Front (the bale's way out) +Z, origin on the ground under the chamber. Same layout as the model it
replaces (MachineArt.baler_body): chamber 1.16 x 1.0 m between two columns, floor at 0.34, the
crosshead at 2.4 to 2.8, twin cylinders above it, the feed hopper at the back, the roller ramp out
the front, the power pack on the right (+X).

Parts: `Body` (everything fixed), `Head` (the press head, origin on its underside; the game moves
it between y 2.05 and the bale) and `Bars` (the safety gate, origin at the game's Gate node, which
sits at z 0.55 and drops from y 1.95 to 0 while pressing).
"""
import math

from kit import *  # noqa: F401,F403

NAME = "baler"

HW = 0.58   # half the chamber's width
HD = 0.5
FLOOR = 0.34


def build(k: Kit) -> None:
    _body(k)
    _head(k)
    _bars(k)


def _body(k: Kit) -> None:
    k.part("Body")
    shell = "worn:" + CREAM
    frame = "paint:" + NAVY
    frame_w = "worn:" + NAVY
    teal = "worn:" + TEAL
    rail = "paint:" + TEAL_D  # the light framing: hopper stand, gate guides, ramp rails
    dark = "steel:" + STEEL_D
    iron = "steel:" + shade(IRON, 1.1)

    # --- Skid: two runners, a tread deck, orange lifting shoes, hazard noses beside the ramp.
    k.box((2.5, 0.10, 2.7), (0, 0.13, -0.4), "tread:7d8389", bevel=0.02, keep=True)
    for sx in (-1, 1):
        k.box((0.22, 0.09, 2.9), (sx * 1.05, 0.045, -0.4), iron, bevel=0.02, keep=1)
        k.hazard((0.5, 0.09), (sx * 0.92, 0.13, 0.952))
        for z in (-1.6, 0.8):
            k.box((0.09, 0.15, 0.2), (sx * 1.235, 0.185, z), "paint:" + ORANGE, bevel=0.02, keep=1)
            k.box((0.1, 0.05, 0.08), (sx * 1.235, 0.2, z), iron, bevel=0)  # the eye a crane hook takes
    for z in (-1.2, -0.4, 0.4):  # cross members under the deck
        k.box((1.9, 0.07, 0.12), (0, 0.045, z), iron, bevel=0, keep=1)

    # --- Chamber: floor block, back wall with ribs, a warm strip light under the crosshead.
    k.box((HW * 2 + 0.1, FLOOR - 0.18, HD * 2 + 0.1), (0, 0.18 + (FLOOR - 0.18) / 2, 0), "plate:" + STEEL_M, bevel=0.015, keep=True)
    k.box((HW * 2 - 0.06, 0.012, 0.06), (0, FLOOR + 0.004, HD + 0.01), "steel:" + STEEL, bevel=0.003)  # the lip the bale slides over
    k.box((HW * 2, 1.44, 0.08), (0, FLOOR + 0.72, -HD - 0.04), "rusty:" + CREAM_D, bevel=0.015, keep=True)
    for x in (-0.36, 0.0, 0.36):
        k.box((0.07, 1.34, 0.05), (x, FLOOR + 0.70, -HD - 0.10), frame, bevel=0.012, keep=1)
    for y in (0.3, 0.7, 1.1):  # slots the strapping wire is fed through
        k.box((HW * 2 - 0.08, 0.035, 0.01), (0, FLOOR + y, -HD + 0.004), "steel:" + shade(IRON, 0.7), bevel=0, keep=1)
    k.box((0.62, 0.16, 0.012), (0, 0.95, -HD - 0.13), dark, bevel=0.003)
    k.quad((0.56, 0.11), (0, 0.95, -HD - 0.137), "paint:fff3d8@label", (0, 180, 0))

    # --- Two columns: cream shells, pressed side panels, navy feet, steel wear plates inside.
    for s in (-1, 1):
        cx = s * (HW + 0.14)
        k.box((0.28, 2.40, 1.24), (cx, 1.36, 0), shell, bevel=0.04, keep=True)
        k.box((0.32, 0.16, 1.30), (cx, 0.26, 0), frame, bevel=0.03, keep=1)
        k.box((0.31, 0.10, 1.27), (cx, 2.33, 0), frame, bevel=0.025, keep=1)
        k.box((0.014, 1.02, 0.86), (cx + s * 0.142, 1.72, 0), "panel:" + CREAM_D, bevel=0.004, fit=True, keep=1)
        if s < 0:
            k.box((0.014, 0.66, 0.86), (cx + s * 0.142, 0.76, 0), "panel:" + CREAM, bevel=0.004, fit=True, keep=1)
            if k.near:  # on Low the kit would leave the bare dark recess
                k.vent(0.5, 0.2, (cx + s * 0.15, 0.76, 0), "paint:" + CREAM_D, (0, s * 90, 0), slats=4)
            if k.near:
                k.handle(0.22, (cx + s * 0.149, 1.72, 0.30), rot=(0, s * 90, 0))
        k.box((0.02, 1.6, 0.9), (s * (HW - 0.006), FLOOR + 0.85, 0), "steel:" + STEEL, bevel=0.005, keep=1)
        # the front: hazard foot by the gate, orange shoes top and bottom, bolts up the edge
        k.hazard((0.27, 0.2), (cx, 0.45, 0.622))
        for y in (0.60, 2.23):
            k.box((0.30, 0.09, 0.03), (cx, y, 0.612), "paint:" + ORANGE, bevel=0.008, faces="xyXYZ")
        # back corner: a strip of angle iron where the shell was patched
        k.box((0.30, 1.9, 0.03), (cx, 1.25, -0.615), "rusty:" + CREAM_D, bevel=0.008, keep=1)

    # --- Crosshead: a navy beam on a bolted flange, a cream cap, the service marks.
    k.box((2.0, 0.10, 1.1), (0, 2.42, -0.03), frame, bevel=0.025, keep=True)
    k.box((1.96, 0.40, 1.06), (0, 2.60, -0.03), "worn:" + CREAM, bevel=0.05, keep=True)
    k.box((1.7, 0.08, 0.9), (0, 2.83, -0.03), frame, bevel=0.025, keep=1)
    k.box((1.5, 0.13, 0.012), (0, 2.66, 0.501), "rubber:" + shade(IRON, 0.8), bevel=0.004, keep=1)
    k.lamp((1.42, 0.07, 0.012), (0, 2.66, 0.508), "lamp:" + WARM, keep=1)
    for x in (-0.88, 0.88):
        k.bolt((x, 2.52, 0.502), (0, 0, 1), r=0.024)
        k.bolt((x, 2.70, 0.502), (0, 0, 1), r=0.024)
    for s in (-1, 1):  # the beam's ends: a pressed cover
        k.box((0.012, 0.26, 0.7), (s * 0.984, 2.60, -0.03), "panel:" + CREAM_D, bevel=0.004, fit=True, keep=1)
    k.quad((0.7, 0.1), (0, 2.60, -0.562), "paint:ffffff@marks", (0, 180, 0))
    k.cyl(0.105, 0.05, (-HW - 0.15, 2.895, 0.2), iron, seg=12, bevel=0.012)  # the beacon's socket

    # --- Twin hydraulic cylinders (the one orange), tie rods, a manifold, two hoses to the pack.
    for s in (-1, 1):
        x = s * 0.33
        k.cyl(0.19, 0.10, (x, 2.92, 0), dark, seg=12, bevel=0.02, keep=True)
        k.cyl(0.15, 0.95, (x, 3.44, 0), "paint:" + ORANGE, seg=16, bevel=0, keep=True)
        k.cyl(0.19, 0.10, (x, 3.96, 0), dark, seg=12, bevel=0.02, keep=True)
        if k.near:
            for q in range(4):
                a = math.tau * (q + 0.5) / 4
                k.cyl(0.013, 1.0, (x + math.cos(a) * 0.168, 3.44, math.sin(a) * 0.168), "steel:" + STEEL, seg=4, bevel=0, keep=True)
        k.cyl(0.05, 0.07, (x, 4.04, 0), "steel:" + BRASS, seg=6, bevel=0)
        k.box((0.045, 0.045, 0.56), (x, 4.035, 0.27), rail, bevel=0.01, keep=1)  # stay to the gate's frame
    k.box((0.9, 0.09, 0.2), (0, 4.035, -0.14), dark, bevel=0.02, keep=1)
    for s in (-1, 1):
        z = -0.14 + s * 0.05
        k.cyl(0.036, 0.05, (0.46, 4.035, z), "steel:" + BRASS, (0, 0, 90), seg=6, bevel=0)
        if k.near:
            k.tube([(0.47, 4.035, z), (0.86, 4.0, z), (1.045, 3.72, z), (1.045, 2.36, z), (0.905, 2.16, z), (0.905, 1.1, z), (1.02, 0.86, z), (1.12, 0.74, z)],
                0.028, "rubber:" + RUBBER, seg=5, bend=0.12, keep=True)
        elif k.low:
            k.tube([(0.47, 4.035, z), (0.92, 3.95, z), (1.045, 3.6, z), (1.045, 2.36, z), (0.905, 2.16, z), (0.905, 1.0, z), (1.12, 0.74, z)],
                0.028, "rubber:" + RUBBER, seg=4, bend=0, keep=True)
    for y, x in ((2.6, 1.03), (1.75, 0.89), (1.25, 0.89)):  # hose clamps
        k.box((0.075, 0.05, 0.2), (x, y, -0.14), "steel:" + STEEL_M, bevel=0)

    # --- Feed hopper at the back: a teal scoop sloping into the chamber, on two braced posts.
    k.push((0, 2.0, -1.03), (25, 0, 0))
    k.box((1.26, 0.06, 1.1), (0, 0, 0), teal, bevel=0.015, keep=True)
    for s in (-1, 1):
        k.box((0.06, 0.62, 1.1), (s * 0.66, 0.3, 0), teal, (0, 0, s * -9), bevel=0.015, keep=True)
        k.box((0.085, 0.05, 1.14), (s * 0.71, 0.615, 0), "steel:" + STEEL_M, (0, 0, s * -9), bevel=0.012, keep=1)  # rolled rim
        k.box((0.02, 0.5, 0.06), (s * 0.70, 0.3, 0.1), "paint:" + TEAL_D, (0, 0, s * -9), bevel=0)  # stiffener
    k.push((0, 0.33, -0.56), (-14, 0, 0))
    k.box((1.4, 0.7, 0.06), (0, 0, 0), teal, bevel=0.015, keep=True)
    k.box((1.5, 0.05, 0.085), (0, 0.365, 0), "steel:" + STEEL_M, bevel=0.012, keep=1)
    k.box((1.0, 0.36, 0.012), (0, -0.02, -0.036), "panel:" + TEAL_D, bevel=0.004, fit=True, keep=1)
    k.pop()
    for x in (-0.4, 0.0, 0.4):  # wear strips down the slide
        k.box((0.07, 0.02, 1.0), (x, 0.04, 0), "steel:" + STEEL, bevel=0, keep=1)
    k.pop()
    for s in (-1, 1):
        k.box((0.1, 2.0, 0.1), (s * 0.56, 1.14, -1.42), rail, bevel=0.018, keep=True)
        k.box((0.07, 1.25, 0.07), (s * 0.56, 1.25, -1.05), rail, (40, 0, 0), bevel=0.014, keep=1)
        k.box((0.22, 0.04, 0.22), (s * 0.56, 0.20, -1.42), dark, bevel=0.01)
    k.box((1.22, 0.07, 0.07), (0, 1.3, -1.42), rail, bevel=0.014, keep=1)

    # --- The gate's guide frame over the crosshead; the game hangs the picture sign on its stub.
    for s in (-1, 1):
        k.box((0.08, 1.56, 0.1), (s * 0.64, 3.31, 0.55), rail, bevel=0.018, keep=True)
        k.box((0.12, 0.06, 0.14), (s * 0.64, 2.59, 0.55), dark, bevel=0.012)
    k.box((1.42, 0.1, 0.12), (0, 4.08, 0.55), rail, bevel=0.022, keep=True)
    for s in (-1, 1):  # corner gussets
        k.box((0.26, 0.035, 0.03), (s * 0.535, 3.955, 0.55), rail, (0, 0, s * 45), bevel=0)
    k.box((0.09, 0.2, 0.07), (0, 4.2, 0.55), dark, bevel=0.014, keep=1)

    # --- Roller ramp out the front, tilted down to the ground, and the plate the bale lands on.
    ramp = 1.8
    k.push((0, (FLOOR + 0.14) / 2, HD + ramp / 2), (math.degrees(math.atan2(FLOOR - 0.14, ramp)), 0, 0))
    for s in (-1, 1):
        k.box((0.07, 0.17, ramp), (s * 0.53, -0.02, 0), rail, bevel=0.018, keep=True)
        k.box((0.09, 0.04, ramp + 0.04), (s * 0.545, 0.08, 0), "steel:" + STEEL_M, bevel=0.012, keep=1)
        k.box((0.07, 0.22, 0.07), (s * 0.53, -0.11, ramp * 0.4), dark, bevel=0.014)
        k.hazard((0.3, 0.1), (s * 0.566, -0.02, ramp * 0.5 - 0.2), (0, s * 90, 0))
    if k.far:
        k.box((0.98, 0.06, ramp - 0.1), (0, 0.0, 0), "steel:" + STEEL_M, bevel=0, keep=True)
    else:
        for i in range(9):
            z = -ramp / 2 + 0.1 + i * (ramp - 0.2) / 8
            if k.near:
                k.cyl(0.045, 0.98, (0, 0.0, z), "steel:" + STEEL, (0, 0, 90), seg=8, bevel=0, keep=True)
            else:
                k.box((0.98, 0.075, 0.075), (0, 0.0, z), "steel:" + STEEL, bevel=0, keep=True, faces="yzYZ")
    k.pop()
    k.box((1.0, 0.03, 0.5), (0, 0.015, HD + ramp + 0.38), "tread:" + STEEL_D, bevel=0.008, keep=1)
    k.hazard((0.9, 0.09), (0, 0.032, HD + ramp + 0.56), (-90, 0, 0), keep=1)

    # --- Hydraulic power pack on the right: tank cabinet, finned motor, gauge, pilot lamps.
    px = HW + 0.64
    k.box((0.66, 0.06, 0.96), (px + 0.03, 0.21, -0.15), dark, bevel=0.015, keep=1)
    k.box((0.07, 0.18, 0.9), (px + 0.30, 0.09, -0.15), iron, bevel=0.015, keep=1)
    k.box((0.52, 0.54, 0.84), (px, 0.51, -0.15), "paint:" + CREAM, bevel=0.04, keep=True)
    k.box((0.40, 0.34, 0.012), (px, 0.52, 0.273), "panel:" + CREAM_D, bevel=0.004, fit=True, keep=1)
    if k.near:
        k.vent(0.5, 0.2, (px + 0.262, 0.52, -0.15), "paint:" + CREAM_D, (0, 90, 0), slats=4)
    for z in (-0.38, 0.08):  # the motor's cradle
        k.box((0.26, 0.05, 0.05), (px, 0.795, z), dark, bevel=0.01)
    k.cyl(0.15, 0.48, (px, 0.95, -0.15), "paint:" + TEAL, (90, 0, 0), seg=14, bevel=0.025, keep=True)
    for i in range(4):
        k.cyl(0.17, 0.028, (px, 0.95, -0.30 + i * 0.1), dark, (90, 0, 0), seg=12, bevel=0, keep=1 if i in (0, 3) else None)
    k.cyl(0.07, 0.06, (px, 0.95, 0.12), dark, (90, 0, 0), seg=10, bevel=0.01)
    k.box((0.10, 0.07, 0.12), (px + 0.13, 1.06, -0.15), "rubber:" + IRON, bevel=0.012)  # terminal box
    k.cyl(0.095, 0.035, (px + 0.09, 0.56, 0.286), dark, (90, 0, 0), seg=12, bevel=0)
    k.cyl(0.078, 0.02, (px + 0.09, 0.56, 0.300), "paint:" + CREAM, (90, 0, 0), seg=12, bevel=0)
    k.box((0.012, 0.06, 0.008), (px + 0.102, 0.575, 0.313), "paint:" + RUST, (0, 0, -35), bevel=0.002)
    for y in (0.62, 0.54):
        k.box((0.05, 0.05, 0.014), (px - 0.13, y, 0.282), "rubber:" + IRON, bevel=0.005)
        k.lamp((0.032, 0.032, 0.012), (px - 0.13, y, 0.290), "pilot:ffb060")
    k.cyl(0.055, 0.07, (px - 0.14, 0.81, -0.46), "steel:" + BRASS, seg=10, bevel=0.012)
    k.tube([(px - 0.25, 0.34, -0.46), (HW + 0.27, 0.34, -0.46)], 0.032, "steel:" + COPPER, seg=8, keep=1)
    k.tube([(px + 0.2, 0.30, -0.58), (px + 0.22, 0.25, -0.72), (px + 0.25, 0.205, -1.0), (px + 0.1, 0.205, -1.72), (px + 0.14, 0.03, -1.9), (px + 0.3, 0.02, -2.2)],
        0.018, "rubber:" + RUBBER, seg=5, bend=0.1, keep=False)

    # --- Controls on the left column: a box with a lit start button and a stop, conduit to the skid.
    bx = -(HW + 0.14)
    k.box((0.24, 0.34, 0.09), (bx, 1.45, 0.66), "paint:" + GREEN, bevel=0.025, keep=1)
    k.box((0.19, 0.29, 0.008), (bx, 1.45, 0.707), "paint:" + GREEN_L, bevel=0.003)
    k.cyl(0.05, 0.02, (bx, 1.52, 0.713), dark, (90, 0, 0), seg=12, bevel=0.005)
    k.lamp((0.06, 0.06, 0.02), (bx, 1.52, 0.722), "pilot:ffb060")
    k.cyl(0.05, 0.02, (bx, 1.39, 0.713), dark, (90, 0, 0), seg=12, bevel=0.005)
    k.cyl(0.04, 0.03, (bx, 1.39, 0.732), "paint:" + RUST, (90, 0, 0), seg=12, bevel=0.01)
    k.tube([(bx, 1.28, 0.655), (bx, 0.36, 0.655)], 0.014, "steel:" + STEEL_M, seg=6)
    k.box((0.2, 0.07, 0.008), (bx, 1.1, 0.624), dark, bevel=0.003)
    k.quad((0.17, 0.04), (bx, 1.1, 0.628), "paint:fff3d8@label")
    # The slot the game's fill gauge runs in, on the right column.
    k.box((0.11, 1.66, 0.02), (HW + 0.14, 1.30, 0.622), "rubber:" + RUBBER, bevel=0.005, keep=1)
    for y in (0.50, 2.10):
        k.box((0.14, 0.04, 0.03), (HW + 0.14, y, 0.626), dark, bevel=0.006)


def _head(k: Kit) -> None:
    """The press head: a ribbed slab with a steel face and hazard edges, on two chrome rods."""
    k.part("Head")
    w, d = HW * 2 - 0.06, HD * 2 - 0.06
    k.box((w, 0.18, d), (0, 0.09, 0), "worn:" + STEEL_M, bevel=0.03, keep=True)
    k.hazard((w - 0.06, 0.11), (0, 0.09, d / 2 + 0.001), keep=1)
    k.hazard((w - 0.06, 0.11), (0, 0.09, -d / 2 - 0.001), (0, 180, 0))
    k.box((w - 0.06, 0.03, d - 0.06), (0, 0.004, 0), "steel:" + STEEL, bevel=0.008, keep=1)
    for x in (-0.33, 0.0, 0.33):
        k.box((0.06, 0.1, d - 0.14), (x, 0.22, 0), "steel:" + STEEL_D, bevel=0.012, keep=False)
    k.box((w - 0.1, 0.07, 0.06), (0, 0.205, 0), "steel:" + STEEL_D, bevel=0.012)
    for s in (-1, 1):
        k.cyl(0.1, 0.12, (s * 0.33, 0.24, 0), "steel:" + shade(IRON, 1.1), seg=12, bevel=0.018, keep=1)
        k.cyl(0.058, 1.62, (s * 0.33, 1.0, 0), "steel:" + STEEL, seg=10, bevel=0, keep=True)


def _bars(k: Kit) -> None:
    """The safety gate: steel bars between two teal rails with hazard faces."""
    k.part("Bars")
    w = HW * 2
    lo, hi = FLOOR + 0.08, FLOOR + 1.52
    if k.far:
        for i in range(4):
            x = -HW + 0.14 + i * (w - 0.28) / 3
            k.box((0.04, hi - lo, 0.04), (x, (lo + hi) / 2, 0), "steel:" + STEEL, bevel=0, keep=True, faces="xzXZ")
    else:
        for i in range(7):
            x = -HW + 0.09 + i * (w - 0.18) / 6
            if k.near:
                k.cyl(0.018, hi - lo, (x, (lo + hi) / 2, 0), "steel:" + STEEL, seg=6, bevel=0, keep=True)
            else:
                k.box((0.032, hi - lo, 0.032), (x, (lo + hi) / 2, 0), "steel:" + STEEL, bevel=0, keep=True, faces="xzXZ")
    for y in (lo, hi):
        k.box((w - 0.02, 0.09, 0.055), (0, y, 0), "paint:" + TEAL, bevel=0.012, keep=True)
        k.hazard((w - 0.06, 0.065), (0, y, 0.0285), keep=1)
        k.hazard((w - 0.06, 0.065), (0, y, -0.0285), (0, 180, 0), keep=False)
    k.box((w - 0.02, 0.05, 0.045), (0, FLOOR + 0.8, 0), "steel:" + STEEL_D, bevel=0.01, keep=1)
    k.box((0.2, 0.09, 0.07), (0, FLOOR + 0.8, 0.012), "steel:" + STEEL_D, bevel=0.012)
    if k.near:
        k.handle(0.14, (0, FLOOR + 0.8, 0.047), rot=(0, 0, 90), stand=0.035, r=0.009)
    for s in (-1, 1):  # guide shoes that ride the frame
        k.box((0.03, 0.14, 0.075), (s * (HW - 0.012), hi, 0), "steel:" + STEEL_D, bevel=0.008)
        k.box((0.03, 0.14, 0.075), (s * (HW - 0.012), lo, 0), "steel:" + STEEL_D, bevel=0.008)
