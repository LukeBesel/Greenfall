"""Tidewell, the later chapters: the mail boat (tw_mail_), the walking forest (tw_grove_) and the song under
the water (tw_song_). Cuts were chosen by measurement, not by ear."""
from build_sounds import L, fs

TITLE = "Tidewell, the mail boat, the walking forest and the whale"
GAIN_DB = -8.0  # as loud as the game's older sounds of the same kind (docs/sounds/notes/AUDIT.md)
FINE = {
    "tw_song_net_off": "an old rope giving under strain: it creaks in many small ticks",
}

LEAVES, SAND, DIG = fs(770112), fs(244247), fs(651294)
WOOD, LEVER, CHAIN = fs(700987), fs(797930), fs(734608)
CREAK = fs(172411)
ROPE, HANDS, SLOSH, WASH = fs(547862), fs(391946), fs(637974), fs(438841)
BUOY, SHIP_BELL, OLD_BELL = fs(675693), fs(353233), fs(582523)
CHICKS = fs(692608)
PAGES, THICK = fs(458887), fs(235970)
LOW_WHALE, WHALE_1, WHALE_2, WHALE_3 = fs(171945), fs(470167), fs(470166), fs(470165)


def deep(src, a, n, late=0.45, **o):
    """A call with one dull, late copy of itself behind it: distance under water."""
    o = dict(dict(lo=110, hi=900, fin=0.15, fout=0.6), **o)
    return [L(src, a, n, **o), L(src, a, n, **dict(o, at=o.get("at", 0.0) + late, db=o.get("db", 0) - 11, hi=450, fout=1.2))]


def shots():
    return {
        # --- The walking forest ---------------------------------------------------------------
        "tw_grove_load": (-26, False, [
            [L(WOOD, 2.56, 0.3, speed=0.7, lo=90, hi=2500, fout=0.2), L(LEAVES, 14.60, 0.9, at=0.08, db=-5, lo=250, hi=4500, fout=0.4)]]),
        # Pressed into wet ground, its leaves shaking after.
        "tw_grove_plant": (-27, False, [
            [L(DIG, a, 0.42, lo=100, hi=3000, fout=0.15), L(SAND, b, 0.4, at=0.3, db=-3, lo=90, hi=1500, fin=0.03, fout=0.2),
             L(LEAVES, c, 0.4, at=0.35, db=-9, lo=250, hi=4500, fin=0.02, fout=0.25)]
            for a, b, c in ((1.69, 1.92, 13.87), (2.445, 4.53, 17.26), (4.12, 10.26, 15.22), (7.75, 12.23, 22.59))]),
        # The young trees shoot up.
        "tw_grove_grow": (-28, True, [
            [L(LEAVES, 1.0, 3.4, db=-10, lo=200, hi=2500, fin=0.8, fout=1.6), L(fs(350699), 15.5, 3.4, lo=250, hi=3000, fin=1.2, fout=1.6)]]),
        "tw_grove_find_wood": (-27, False, [
            [L(WOOD, 4.10, 0.3, speed=0.8, lo=90, hi=2500, fout=0.2), L(SAND, 4.53, 0.5, at=0.18, db=-6, lo=100, hi=2000, fin=0.03, fout=0.25)]]),
        "tw_grove_find_tin": (-28, False, [
            [L(fs(635615), 9.85, 0.4, lo=150, hi=3000, fout=0.2), L(SAND, 1.92, 0.5, at=0.1, db=-6, lo=100, hi=2000, fin=0.03, fout=0.25)]]),
        "tw_grove_turtle": (-28, True, [
            [L(SAND, 13.70, 0.5, lo=90, hi=1100, fout=0.25), L(SAND, 13.52, 0.6, speed=0.92, at=0.6, lo=90, hi=1100, fin=0.05, fout=0.25),
             L(WASH, 20.97, 1.0, at=1.15, db=-1, lo=120, hi=1800, fin=0.04, fout=0.6)]]),
        # A straw hat on its peg, and the gull that looks at it, a good way off.
        "tw_grove_hat": (-28, True, [
            [L(fs(493505), 0.10, 0.45, lo=200, hi=4000, fout=0.2), L(fs(124539), 1.04, 0.15, at=0.38, db=-6, lo=90, hi=2500, fout=0.08),
             L(fs(538016), 14.45, 1.3, at=0.9, db=-13, lo=500, hi=2600, fin=0.05, fout=0.6)]]),
        # --- The mail boat ----------------------------------------------------------------------
        "tw_mail_engine_start": (-26, True, [[L(fs(398416), 0.55, 3.2, lo=110, hi=2500, fout=1.2)]]),
        "tw_mail_board": (-27, False, [
            [L(WOOD, 2.56, 0.3, speed=0.55, lo=80, hi=1500, fout=0.25), L(WASH, 25.44, 0.9, at=0.1, db=-7, lo=150, hi=1800, fin=0.05, fout=0.5)],
            [L(WOOD, 4.10, 0.3, speed=0.55, lo=80, hi=1500, fout=0.25), L(WASH, 29.80, 0.9, at=0.1, db=-7, lo=150, hi=1800, fin=0.05, fout=0.5)]]),
        # The bow pushes a patch clear; heard again and again.
        "tw_mail_push": (-34, True, [
            [L(WASH, a, 1.0, lo=150, hi=1600, fin=0.02, fout=0.5)] for a in (9.80, 13.4, 16.50, 22.95, 32.0)]),
        "tw_mail_haul": (-28, False, [
            [L(ROPE, a, 0.9, lo=150, hi=3500, fin=0.008, fout=0.3), L(SLOSH, b, 0.7, db=-6, lo=150, hi=2500, fout=0.4)]
            for a, b in ((9.90, 5.78), (2.80, 3.67), (18.20, 11.26))]),
        "tw_mail_haul_in": (-28, False, [
            [L(WOOD, a, 0.25, speed=0.6, lo=80, hi=1800, fout=0.2)] for a in (1.70, 4.10, 2.56)]),
        "tw_mail_buoy_up": (-27, True, [
            [L(CHAIN, a, 0.6, db=-6, lo=200, hi=3000, fout=0.3), L(WASH, b, 1.4, lo=130, hi=3000, fin=0.02, fout=0.7)]
            for a, b in ((2.12, 20.97), (10.71, 25.44), (4.88, 29.80))]),
        "tw_mail_buoy_bell": (-27, True, [
            [L(BUOY, a, 1.9, lo=200, hi=3000, fout=1.2)] for a in (7.47, 19.75, 23.68)]),
        "tw_mail_post": (-28, False, [
            [L(PAGES, 2.87, 0.4, lo=200, hi=4000, fout=0.1), L(fs(513337), 7.99, 0.25, at=0.36, db=-3, lo=150, hi=2500, fout=0.15)],
            [L(PAGES, 3.80, 0.4, lo=200, hi=4000, fout=0.1), L(fs(513337), 10.38, 0.25, at=0.36, db=-3, lo=150, hi=2500, fout=0.15)]]),
        "tw_mail_north_bell": (-25, True, [[L(OLD_BELL, 0.51, 4.0, speed=0.7, lo=130, hi=2500, fout=3.5)]]),
        "tw_mail_page": (-29, False, [
            [L(THICK, 4.78, 0.6, lo=180, hi=4000, fout=0.2)], [L(THICK, 7.995, 0.7, lo=180, hi=4000, fout=0.2)],
            [L(PAGES, 14.06, 0.7, lo=180, hi=4000, fout=0.2)]]),
        # The far islands' jobs: the crane, the old light, the valves, the terns
        "tw_mail_lens_lift": (-30, False, [[L(fs(650360), 0.775, 0.6, lo=250, hi=5000, fout=0.2)]]),
        "tw_mail_lens_set": (-27, False, [
            [L(LEVER, 9.67, 0.3, lo=200, hi=4000, fout=0.12), L(LEVER, 20.20, 0.4, at=0.55, speed=0.7, lo=120, hi=2200, fout=0.3)]]),
        "tw_mail_crane_lever": (-28, False, [[L(LEVER, 18.65, 0.4, speed=0.7, lo=120, hi=2500, fout=0.25)]]),
        "tw_mail_hook": (-26, True, [
            [L(LEVER, 17.0, 0.3, speed=0.6, lo=100, hi=2000, fout=0.2), L(CHAIN, a, 0.8, at=0.08, db=-6, lo=200, hi=3000, fout=0.4)]
            for a in (8.74, 2.12)]),
        "tw_mail_set_down": (-25, True, [
            [L(fs(583057), a, 0.5, speed=0.6, lo=80, hi=1500, fout=0.4), L(CHAIN, b, 0.7, at=0.2, db=-10, lo=200, hi=2500, fin=0.03, fout=0.4)]
            for a, b in ((7.83, 6.71), (25.98, 3.15))]),
        "tw_mail_valve_stiff": (-28, False, [[L(CREAK, 1.6, 0.9, speed=1.3, lo=150, hi=2500, fin=0.01, fout=0.2)]]),
        "tw_mail_valve_turn": (-27, True, [
            [L(CREAK, 5.5, 1.1, speed=0.9, lo=150, hi=2500, fin=0.01, fout=0.3), L(fs(446019), 26.0, 2.0, at=0.7, db=-6, lo=150, hi=1500, fin=0.4, fout=1.0)]]),
        # Tern chicks, three or four soft peeps from the nest.
        "tw_mail_chicks": (-37, True, [
            [L(CHICKS, a, 0.8, lo=600, hi=4500, fin=0.02, fout=0.3)] for a in (7.42, 9.22, 11.33, 15.99)]),
        "tw_mail_chicks_home": (-31, True, [
            [L(CHICKS, 4.52, 1.5, lo=600, hi=4500, fin=0.02, fout=0.5), L(SAND, 4.53, 0.5, db=-8, lo=100, hi=2000, fout=0.25)]]),
        # --- The song under the water -------------------------------------------------------------
        "tw_song_whale_far": (-29, True, [
            deep(WHALE_3, 0.65, 4.7, speed=0.86), deep(WHALE_1, 1.15, 5.5), deep(LOW_WHALE, 5.65, 9.0, speed=1.6)]),
        "tw_song_whale_near": (-22, True, [
            deep(WHALE_2, 2.8, 4.0, 0.35, speed=0.88, hi=1800), deep(LOW_WHALE, 5.65, 7.0, 0.35, speed=1.5, lo=160, hi=1800),
            deep(WHALE_1, 3.0, 3.9, 0.35, speed=0.88, hi=1800)]),
        # A sea blowhole: air pushed out through water. No free recording of a whale's own breath was found.
        "tw_song_blow": (-24, True, [
            [L(fs(121259), a, 1.6, speed=0.8, lo=130, hi=2300, fin=0.01, fout=1.0)] for a in (0.49, 2.62, 4.75)]),
        "tw_song_breach": (-20, True, [
            [L(fs(469608), 0.0, 1.9, speed=0.6, lo=80, hi=3500, fout=1.2), L(WAVES, 41.3, 3.2, at=0.1, db=-2, lo=90, hi=3500, fin=0.1, fout=1.6)]]),
        "tw_song_dive": (-27, True, [
            [L(WASH, 9.8, 2.2, lo=110, hi=1800, fin=0.1, fout=1.2), L(fs(852167), 10.3, 2.8, db=-3, lo=100, hi=700, at=0.2, fin=0.5, fout=1.2)]]),
        "tw_song_shy": (-28, True, [
            [L(WASH, a, 1.6, lo=110, hi=1000, fin=0.03, fout=0.8)] for a in (16.5, 23.0)]),
        # A net cut and slipping off into the water.
        "tw_song_net_off": (-26, True, [
            [L(ROPE, a, 0.6, db=-3, lo=150, hi=3500, fin=0.008, fout=0.2), L(SLOSH, b, 1.1, at=0.4, lo=130, hi=2500, fin=0.05, fout=0.6)]
            for a, b in ((5.10, 11.25), (14.10, 5.77), (6.70, 8.10), (2.80, 3.66))]),
        # The last one: the water closes, and one low call close by.
        "tw_song_free": (-27, True, [
            [L(WASH, 12.35, 2.0, lo=120, hi=2000, fin=0.02, fout=1.2)] + deep(WHALE_1, 3.0, 3.3, 0.35, at=1.2, db=-3, hi=900)]),
        "tw_song_wreck_bell": (-29, True, [
            [L(SHIP_BELL, 0.128, 1.3, speed=0.55, lo=150, hi=1500, fout=1.6)], [L(SHIP_BELL, 0.128, 1.2, speed=0.5, lo=150, hi=1200, fout=1.6)],
            [L(SHIP_BELL, 0.128, 1.3, speed=0.58, lo=150, hi=1300, fout=1.6)]]),
        # Cloth pulled round the clapper: one dull knock, and it is quiet.
        "tw_song_bell_wrap": (-28, True, [
            [L(SHIP_BELL, 0.128, 0.25, speed=0.55, db=-3, lo=150, hi=800, fout=0.35), L(fs(493505), 0.1, 0.45, at=0.25, lo=180, hi=3500, fin=0.02, fout=0.2),
             L(HANDS, 0.72, 0.35, at=0.65, db=-3, lo=180, hi=3500, fin=0.02, fout=0.15)]]),
        "tw_song_log": (-28, False, [
            [L(PAGES, 21.84, 0.5, lo=90, hi=3000, fout=0.2)]]),
    }


WAVES = fs(574542)


def loops():
    boat = dict(lo=120, hi=1500, fin=1.5, fout=1.5)
    return {
        "tw_grove_air": (-39, 22.0, 4.0, [
            L(fs(868855), 60.0, 27.0, lo=180, hi=3000), L(fs(452450), 104.0, 27.0, db=-8, lo=300, hi=3000)], 0.3),
        "tw_mail_engine": (-31, 12.0, 3.0, [
            L(fs(398416), 2.6, 7.6, **boat), L(fs(398416), 3.0, 7.2, at=6.1, **boat), L(fs(398416), 2.6, 7.6, at=11.8, **boat)]),
    }
