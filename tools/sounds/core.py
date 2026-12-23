"""Small things of the whole game that said nothing: iron on iron, a base waking, the boost, the sled."""
from build_sounds import L, fs, D4

TITLE = "the whole game"
GAIN_DB = -8.0  # as loud as the game's older sounds of the same kind (docs/sounds/notes/AUDIT.md)

LEVER, CHAIN, HATCH = fs(797930), fs(453383), fs(672069)  # big levers thrown; a chain hoist; an old hatch
BOILER, BOWL = fs(50590), fs(616335)     # a boiler's doors; a singing bowl struck softly
WIND, MOTOR, BURN = fs(352721), fs(438133), fs(390562)  # gusts; an overhead crane; a furnace burning


def shots():
    return {
        # Asked for by name on Ochre, Rime, Anvil and Tidewell since they were built.
        "clank": (-26, False, [
            [L(LEVER, a, 0.36, speed=0.8, lo=120, hi=4000, fout=0.2), L(HATCH, 2.24, 0.45, db=-7, speed=0.9, hi=2500, fout=0.3)]
            for a in (17.07, 18.71, 20.23)]),
        # A base wakes while a song plays, so the score keeps still: a heavy switch, then a low bowl.
        "base_wake": (-27, True, [[
            L(BOILER, 2.85, 0.5, speed=0.8, lo=80, hi=1600, fout=0.3),
            L(BOWL, 0.0, 2.6, speed=D4 / 2 / 155.4, at=0.12, db=2, lo=100, hi=1200, fin=0.02, fout=1.6)]]),
        "boost_on": (-30, True, [
            [L(WIND, a, 0.7, speed=1.3, lo=250, hi=3500, fin=0.12, fout=0.4)] for a in (16.0, 48.2, 59.2)]),
    }


def loops():
    return {
        "boost_loop": (-38, 12.0, 3.0, [L(BURN, 2.0, 16.0, speed=1.0, lo=200, hi=2500)], 0.15),
        "sled_loop": (-36, 14.0, 3.0, [L(MOTOR, 70.0, 20.0, speed=1.15, lo=100, hi=900), L(BURN, 4.0, 18.0, db=-8, lo=200, hi=1800)], 0.15),
    }
