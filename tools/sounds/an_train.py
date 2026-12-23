"""Anvil, "Engine Nine": an old engine's cab, a wagon yard and the drive on the garden train."""
from build_sounds import L, fs

TITLE = "Engine Nine (Anvil)"
GAIN_DB = -8.0  # as loud as the game's older sounds of the same kind (docs/sounds/notes/AUDIT.md)

LOCO, CAB = fs(438766), fs(480818)      # a steam locomotive idling, then leaving; inside a cab
HISS, YARD = fs(686057), fs(675302)     # steam at idle; wagons meeting in a yard, then steam
SHUNT, CLACK = fs(723528), fs(455775)   # a freight train's slack running in; wheels over joints
RAIL, BRAKE = fs(817158), fs(237939)    # wheels on rail, steady; a train braking to a stand
LEVER, HATCH = fs(797930), fs(672069)   # big levers thrown; an old hatch
STOVE, CHAIN = fs(513337), fs(453383)   # a cast-iron stove door; a chain hoist
SEAT, WHISTLE = fs(395082), fs(870877)  # sitting down on a soft chair; a steam whistle far off
BURN, MOTOR = fs(390562), fs(438133)    # a furnace burning; an overhead crane's motor


def shots():
    R = {}
    R["an_train_cab_door"] = (-26, False, [[
        L(HATCH, 2.24, 0.8, hi=4000, fout=0.35), L(STOVE, 10.71, 0.6, db=-9, speed=0.8, lo=150, hi=3500, fout=0.3)]])
    R["an_train_sit"] = (-31, False, [[L(SEAT, 1.9, 0.6, lo=90, hi=3500, fout=0.25)]])
    # A long iron lever: the throw and the catch.
    R["an_train_lever"] = (-27, False, [
        [L(LEVER, a, 0.34, speed=0.85, lo=90, hi=4000, fout=0.15), L(HATCH, 2.24, 0.4, db=-8, hi=1200, fout=0.2)]
        for a in (17.07, 18.71, 20.23)])
    # The regulator: a smaller handle, and a first breath of steam behind it.
    R["an_train_regulator"] = (-29, False, [
        [L(LEVER, a, 0.4, lo=150, hi=3500, fout=0.15), L(HISS, b, 0.5, db=-19, lo=200, hi=3000, fin=0.1, fout=0.25)]
        for a, b in ((13.72, 3.0), (15.58, 11.0), (16.13, 27.0))])
    # Shoes on the wheels: the low end of a real squeal, nothing above it.
    R["an_train_brake"] = (-26, True, [
        [L(BRAKE, 31.4, 2.5, lo=150, hi=1500, fin=0.02, fout=0.6)],
        [L(BRAKE, 24.0, 2.5, lo=150, hi=1500, fin=0.02, fout=0.8)]])
    R["an_train_steam_off"] = (-26, True, [
        [L(YARD, 3.78, 2.0, lo=200, hi=4500, fout=1.2)],
        [L(fs(416080), 0.02, 2.0, lo=200, hi=4000, fout=1.3)],
        [L(HISS, 16.0, 2.0, lo=200, hi=3500, fin=0.01, fout=1.7)]])
    R["an_train_whistle"] = (-23, True, [
        [L(WHISTLE, 7.6, 1.87, speed=0.85, lo=150, hi=1500, fin=0.02, fout=0.7)],
        [L(WHISTLE, 2.2, 1.87, speed=0.85, lo=150, hi=1500, fin=0.02, fout=0.7)]])
    R["an_train_couple"] = (-25, True, [
        [L(YARD, 0.79, 1.0, lo=80, hi=4000, fout=0.4)],
        [L(YARD, 1.79, 0.8, lo=80, hi=2000, fout=0.6, speed=0.8)],
        [L(SHUNT, 0.38, 0.8, lo=80, hi=2500, fout=0.5, speed=0.8)]])
    R["an_train_uncouple"] = (-27, False, [
        [L(LEVER, a, 0.4, speed=0.8, lo=100, hi=3500, fout=0.2), L(CHAIN, b, 0.7, db=-8, lo=200, hi=4000, at=0.1, fout=0.3)]
        for a, b in ((18.71, 34.6), (17.07, 20.0))])
    # Points: the lever goes over, then the blades close on the rail.
    R["an_train_points"] = (-26, False, [
        [L(LEVER, a, 0.36, speed=0.85, lo=90, hi=3500, fout=0.15), L(SHUNT, 0.38, 0.52, db=-7, at=t, speed=s, lo=90, hi=2200, fout=0.4)]
        for a, t, s in ((20.23, 0.38, 0.85), (17.07, 0.42, 0.9), (18.71, 0.35, 0.8))])
    R["an_train_joint"] = (-29, False, [
        [L(CLACK, a - 0.012, 0.5, lo=90, hi=3000, fin=0.008, fout=0.3)] for a in (8.2, 14.4, 12.95, 9.3, 7.44, 11.46)])
    # Slack runs out along the couplings, then the engine's first two beats.
    R["an_train_start"] = (-24, True, [[
        L(SHUNT, 0.37, 1.9, speed=0.75, lo=80, hi=2000, fout=1.4), L(LOCO, 46.38, 1.1, at=0.8, db=4, lo=100, hi=2200, fin=0.05, fout=0.6),
        L(LOCO, 48.45, 1.1, at=1.9, db=4, lo=100, hi=2200, fin=0.05, fout=0.8)]])
    R["an_train_stop"] = (-26, True, [[
        L(BRAKE, 32.5, 1.6, lo=120, hi=1200, fin=0.02, fout=0.3), L(YARD, 1.46, 0.8, at=1.2, db=-6, speed=0.9, lo=80, hi=1800, fout=0.5)]])
    R["an_train_arrive_bell"] = (-26, True, [[L(fs(582523), 2.63, 1.37, speed=0.55, lo=200, hi=3000, fout=1.6)]])
    return R


def loops():
    return {
        "an_train_idle": (-34, 16.0, 3.0, [L(LOCO, 1.0, 20.0, lo=120, hi=900), L(BURN, 2.0, 20.0, db=-7, lo=80, hi=500)]),
        "an_train_run_slow": (-31, 18.0, 3.0, [L(BURN, 2.0, 22.0, lo=80, hi=900), L(LOCO, 72.0, 22.0, db=-6, lo=120, hi=1500)], 0.3),
        "an_train_run_fast": (-30, 18.0, 3.0, [L(MOTOR, 70.0, 22.0, lo=80, hi=1100), L(LOCO, 82.0, 22.0, db=-6, lo=150, hi=1800)], 0.3),
        "an_train_rails": (-34, 18.0, 3.0, [L(RAIL, 3.0, 22.0, lo=100, hi=2500)], 0.12),
    }


FINE = {}
