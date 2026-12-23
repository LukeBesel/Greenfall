"""Area "ui": the screens' small sounds. Real buttons, switches, glass, paper, cloth and wood, low-passed so
nothing is bright, and a few notes on a real kalimba and marimba (D and A: they sit with the game's score).
Played by ui/ui_sounds.gd or by a screen itself. The builder adds 0.05 s of fade to every take."""
from build_sounds import L, fs, note, KALIMBA, MARIMBA, A4, D4, D5

TITLE = "the screens"
GAIN_DB = -12.0  # as loud as the game's older sounds of the same kind (docs/sounds/notes/AUDIT.md)
SOFT, SNAP, GLASS, TAP = fs(732816), fs(477706), fs(668383), fs(750593)
FLICK, SMALL, LATCH = fs(718692), fs(557509), fs(213396)
AIR, CLOTH = fs(521820), fs(493505)
MAP, PUT, COUNTER, KNOCK = fs(447931), fs(335751), fs(873911), fs(124539)
A3 = A4 / 2


def cut(src, onset, n, **o):
    """n seconds from 3 ms before an onset."""
    return L(src, max(0.0, onset - 0.003), n, **dict({"fin": 0.001, "fout": n * 0.5}, **o))


def shots():
    R = {}
    # A soft-touch button; the glass under it is only a trace.
    R["ui_press"] = (-33, False, [
        [cut(SOFT, 1.776, 0.07, hi=2600, lo=150), cut(GLASS, 0.142, 0.07, db=-9, hi=2000, lo=200)],
        [cut(SOFT, 1.891, 0.07, hi=2600, lo=150), cut(GLASS, 0.142, 0.07, db=-10, hi=1800, lo=200, speed=0.94)],
        [cut(SOFT, 2.958, 0.07, hi=2600, lo=150), cut(GLASS, 0.142, 0.07, db=-9, hi=2000, lo=200, speed=1.05)],
        [cut(TAP, 0.609, 0.07, hi=2400, lo=150), cut(GLASS, 0.142, 0.07, db=-10, hi=1900, lo=200)]])
    # The focus moves on: a fingertip, hardly there.
    R["ui_focus"] = (-36, False, [
        [cut(GLASS, 0.142, 0.035, hi=1500, lo=200, speed=s)] for s in (1.0, 1.08)] + [
        [cut(SOFT, 0.713, 0.035, hi=1800, lo=200)], [cut(SOFT, 3.053, 0.035, hi=1800, lo=200)]])
    R["ui_slider"] = (-36, False, [
        [cut(SOFT, a, 0.03, hi=2200, lo=250)] for a in (0.030, 1.776, 2.958, 3.821)])
    # A tab: a small key goes over, with a breath of cloth behind it.
    R["ui_tab"] = (-32, False, [
        [cut(SNAP, 0.003, 0.14, hi=2400, lo=150, speed=s), L(CLOTH, a, 0.15, db=-13, hi=2500, lo=250, fin=0.02, fout=0.1)]
        for s, a in ((0.85, 0.20), (0.78, 0.28), (0.92, 0.24))])
    R["ui_toggle_on"] = (-33, False, [[cut(FLICK, 0.484, 0.07, hi=3000, lo=180)]])
    R["ui_toggle_off"] = (-33, False, [[cut(FLICK, 1.612, 0.07, hi=2300, lo=150, speed=0.9)]])
    # A screen opens: the latch gives, soft air follows. It closes the other way round and lower.
    R["ui_open"] = (-30, True, [
        [cut(SMALL, 0.229, 0.08, db=3, hi=2600, lo=150, speed=0.8), L(AIR, a, 0.30, db=-10, hi=1700, lo=250, fin=0.05, fout=0.2)]
        for a in (17.4, 37.3)])
    R["ui_close"] = (-31, True, [
        [L(AIR, a, 0.17, db=-7, hi=1300, lo=250, fin=0.012, fout=0.12), cut(SOFT, 1.891, 0.09, at=0.14, db=-2, hi=1900, lo=140, speed=0.8)]
        for a in (18.2, 37.9)])
    R["ui_page"] = (-31, True, [
        [cut(fs(667180), 0.05, 0.26, hi=4500, lo=180)], [cut(fs(828802), 0.05, 0.35, hi=4500, lo=180)],
        [cut(fs(638697), 0.075, 0.35, hi=3800, lo=180)]])
    # Something new to see: A, then D above it, on a kalimba.
    R["ui_new"] = (-28, True, [[note(KALIMBA, A4, 0.0, -2, 0.7, 0.4), note(KALIMBA, D5, 0.14, 0, 0.61, 0.45)]])
    R["ui_refused"] = (-31, False, [
        [cut(KNOCK, a, 0.2, hi=700, lo=90, speed=s)] for a, s in ((0.229, 1.0), (0.768, 0.92))])
    R["ui_buy"] = (-28, True, [
        [cut(PUT, 0.10, 0.2, db=-8, hi=1500, lo=120), note(MARIMBA, f, 0.0, 0, 0.5, 0.35), note(KALIMBA, f * 1.4983, 0.07, -6, 0.58, 0.4)]
        for f in (D4, A3)])
    # Something is put on: cloth, then a clip.
    R["ui_equip"] = (-30, False, [
        [cut(CLOTH, 0.175, 0.3, db=6, hi=3500, lo=180), cut(SNAP, 0.003, 0.12, at=0.2, db=-9, hi=2400, lo=150, speed=s)]
        for s in (0.75, 0.68)])
    R["ui_map_open"] = (-29, True, [[cut(MAP, 0.409, 0.55, hi=4000, lo=160, fout=0.2)]])
    R["ui_map_close"] = (-30, True, [[cut(MAP, 0.813, 0.36, hi=3000, lo=160), cut(PUT, 0.10, 0.2, at=0.25, db=-9, hi=1200, lo=120)]])
    R["ui_place"] = (-30, False, [
        [cut(PUT, 0.178, 0.33, hi=2200, lo=100)], [cut(COUNTER, 0.568, 0.33, hi=2000, lo=100)]])
    return R
