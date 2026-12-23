"""Anvil, "The home light": casting five rings with crane, furnace and ladle, and the great lamp."""
from build_sounds import L, fs

TITLE = "The home light (Anvil)"
GAIN_DB = -8.0  # as loud as the game's older sounds of the same kind (docs/sounds/notes/AUDIT.md)

CRANE, CHAIN = fs(438133), fs(453383)     # a factory's overhead crane; a chain hoist
BOILER, BURN = fs(50590), fs(390562)      # a boiler's doors and draught; a furnace burning
FORGE, FIRE = fs(765947), fs(382616)      # a gas forge; a crackling fire
DRUM, RINGS = fs(541134), fs(95274)       # a brake drum struck; small iron rings
CREAK, QUENCH = fs(172411), fs(395864)    # iron creaking slowly; hot metal in water
STEAM, THICK = fs(542585), fs(438841)     # steam; thick bubbling water
BOWL, SING = fs(424982), fs(616335)       # a steel bowl struck; a singing bowl struck softly
GONG = fs(245876)                         # a gong struck softly
BOWL_HZ, SING_HZ = 209.1, 155.4

# The five rings, the biggest first: G major pentatonic.
RING_HZ = (196.00, 220.00, 246.94, 293.66, 329.63)


def ring(hz):
    a, b = hz / BOWL_HZ, hz / SING_HZ
    return [L(BOWL, 1.0, 4.6 * a, speed=a, lo=120, hi=3000, fin=0.001, fout=2.6),
            L(SING, 0.03, 4.6 * b, speed=b, db=-5, lo=120, hi=1.3 * hz, fin=0.004, fout=3.0)]


def shots():
    R = {}
    R["an_light_crane_start"] = (-27, True, [[
        L(CRANE, 3.07, 0.3, db=-4, lo=90, hi=2500, fout=0.15), L(CRANE, 4.47, 0.9, at=0.1, lo=90, hi=2500, fin=0.05, fout=0.4)]])
    R["an_light_crane_stop"] = (-27, True, [[
        L(CRANE, 124.5, 0.6, lo=90, hi=2000, fin=0.01, fout=0.45), L(BOILER, 2.85, 0.55, at=0.42, lo=90, hi=2000, fout=0.35)]])
    R["an_light_hook"] = (-28, False, [[L(RINGS, a, 0.5, speed=0.85, lo=150, hi=3500, fout=0.3)] for a in (0.167, 6.942, 16.232)])
    R["an_light_chain"] = (-30, True, [[L(CHAIN, a, 1.2, lo=200, hi=2500, fin=0.01, fout=0.4)] for a in (19.97, 6.5, 34.6)])
    R["an_light_furnace_open"] = (-25, True, [[
        L(BOILER, 9.67, 1.0, lo=80, hi=3000, fout=0.5), L(FORGE, 6.0, 1.45, db=-8, lo=80, hi=1800, fin=0.4, fout=0.6)]])
    R["an_light_ladle_tip"] = (-28, True, [
        [L(CREAK, a, 1.2, speed=0.8, lo=100, hi=1800, fin=0.015, fout=0.6)] for a in (4.0, 20.42)])
    R["an_light_pour"] = (-25, True, [
        [L(THICK, a, 2.6, speed=0.65, hi=1800, fin=0.08, fout=1.4), L(FIRE, b, 4.0, db=-9, lo=400, hi=4000, fin=0.3, fout=1.5),
         L(FORGE, 8.0, 4.0, db=-9, lo=80, hi=900, fin=0.3, fout=1.5)] for a, b in ((20.0, 59.0), (22.8, 30.0))])
    R["an_light_mould_hiss"] = (-27, True, [
        [L(QUENCH, a, 3.0, db=-3, lo=200, hi=3500, fin=0.02, fout=1.8), L(STEAM, b, 3.0, db=-4, lo=300, hi=3500, fin=0.05, fout=2.4)]
        for a, b in ((26.0, 7.0), (14.0, 13.3))])
    for k, hz in enumerate(RING_HZ):
        R["an_light_ring_%d" % (k + 1)] = (-23, True, [ring(hz)])
    # A heavy ring set down: the weight first, the metal only just speaking.
    R["an_light_ring_set"] = (-26, True, [
        [L(BOILER, 2.85, 0.5, speed=0.8, lo=80, hi=1200, fout=0.3), L(DRUM, a, 0.66, db=-8, speed=0.55, lo=100, hi=1000, fin=0.01, fout=0.8)]
        for a in (1.55, 3.49, 5.81)])
    R["an_light_lamp_wake"] = (-23, True, [[
        L(GONG, 0.0, 5.3, speed=196.0 / 185.0, db=-5, lo=90, fin=0.02, fout=2.5),
        L(SING, 0.3, 9.4, speed=293.66 / SING_HZ, db=-7, lo=120, at=0.02, fin=1.2, fout=2.4),
        L(BOWL, 1.3, 7.4, speed=392.0 / BOWL_HZ, db=-12, lo=200, hi=1200, at=0.6, fin=1.2, fout=2.4),
        L(FORGE, 4.0, 5.0, db=-4, lo=80, hi=1500, fin=1.8, fout=2.0)]])
    # The planets answer, each from far away.
    R["an_light_answer_verdance"] = (-28, True, [[
        L(fs(745876), 100.0, 4.2, db=-10, lo=400, hi=3000, fin=0.8, fout=1.8), L(fs(718973), 44.0, 4.2, db=-9, lo=150, hi=1200, fin=0.8, fout=1.8),
        L(fs(582523), 0.51, 1.05, speed=0.33, at=0.5, lo=200, hi=1000, fin=0.01, fout=2.4)]])
    R["an_light_answer_ochre"] = (-28, True, [[
        L(fs(611148), 11.0, 4.2, db=-3, lo=120, hi=1500, fin=0.5, fout=1.8), L(fs(829000), 6.5, 4.2, lo=150, hi=1500, fin=1.0, fout=1.8)]])
    R["an_light_answer_tidewell"] = (-28, True, [[
        L(fs(675693), 7.9, 3.4, speed=0.85, lo=250, hi=900, fin=0.01, fout=2.2), L(fs(675693), 23.66, 2.6, at=1.6, db=-6, speed=0.9, lo=250, hi=800, fin=0.01, fout=2.0),
        L(fs(464801), 8.0, 4.2, db=-14, lo=150, hi=1500, fin=0.8, fout=1.8)]])
    R["an_light_answer_rime"] = (-28, True, [[
        L(fs(497048), 2.4, 2.2, speed=0.52, lo=120, hi=1800, fin=0.3, fout=2.2), L(fs(396293), 8.0, 4.2, db=-12, lo=300, hi=2000, fin=1.2, fout=2.0)]])
    R["an_light_answer_anvil"] = (-28, True, [[
        L(fs(477827), 0.6, 3.0, speed=0.75, lo=150, hi=1100, fin=0.25, fout=1.2), L(fs(396531), 10.0, 4.2, db=-16, lo=120, hi=900, fin=0.8, fout=1.8)]])
    return R


def loops():
    return {
        "an_light_crane": (-31, 16.0, 3.0, [L(CRANE, 70.0, 20.0, lo=80, hi=1500)]),
        "an_light_furnace": (-32, 18.0, 3.0, [L(BURN, 2.0, 22.0, lo=80, hi=1500), L(FORGE, 3.0, 22.0, db=-5, lo=100, hi=1800)]),
        "an_light_ladle_glow": (-40, 14.0, 3.0, [L(QUENCH, 6.0, 18.0, lo=200, hi=2500), L(FORGE, 5.0, 18.0, db=-8, lo=80, hi=600)], 0.15),
        "an_light_lamp": (-44, 16.0, 3.0, [L(FORGE, 4.0, 20.0, lo=90, hi=450), L(fs(210994), 0.0, 9.5, speed=0.5, db=-12, lo=100, hi=900)], 0.25),
    }


FINE = {"an_light_chain": "iron links knocking on each other: the clicks are the chain"}
