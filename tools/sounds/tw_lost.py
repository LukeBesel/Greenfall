"""Tidewell, "The lost ferry": spyglass, sea chart, sounding line and the look down at the wreck.
Names are called by planet/planets/tidewell/lost_sounds.gd. Cuts were chosen by measurement, not by ear."""
from build_sounds import L, fs

TITLE = 'Tidewell, "The lost ferry"'
GAIN_DB = -8.0  # as loud as the game's older sounds of the same kind (docs/sounds/notes/AUDIT.md)

FINE = {
    "tw_lost_log": "stiff pages: paper crackles in small sharp ticks as it bends",
    "tw_lost_chart_open": "a big sheet unrolled: the crackle of the paper is the sound",
}


def shots():
    return {
        # Logbook, spyglass
        "tw_lost_log": (-27, True, [
            [L(fs(458887), 3.875, 0.95, lo=150, hi=4000, fout=0.2)],
            [L(fs(484960), 2.825, 0.95, lo=150, hi=4000, fout=0.2)]]),
        "tw_lost_glass_open": (-27, True, [
            [L(fs(637869), 0.15, 0.31, lo=250, hi=3500), L(fs(637869), 0.90, 0.42, at=0.34, lo=250, hi=3500, fout=0.1)]]),
        "tw_lost_glass_miss": (-32, False, [
            [L(fs(732816), 0.018, 0.25, lo=120, hi=1800, fout=0.1)]]),
        "tw_lost_glass_bearing": (-26, False, [
            [L(fs(797930), 9.67, 0.36, lo=200, hi=5000, fout=0.15)]]),
        # Sea chart
        "tw_lost_chart_open": (-26, True, [
            [L(fs(580586), 0.97, 1.0, lo=120, hi=4000, fout=0.3)]]),
        "tw_lost_chart_ruler": (-28, False, [
            [L(fs(380449), 11.575, 0.38, lo=120, hi=5000, fout=0.15)],
            [L(fs(380449), 1.745, 0.32, lo=120, hi=5000, fout=0.15)]]),
        "tw_lost_chart_line": (-31, False, [
            [L(fs(683677), 22.13, 1.0, lo=200, hi=6000, fin=0.01, fout=0.15)],
            [L(fs(683677), 24.35, 1.0, lo=200, hi=6000, fin=0.01, fout=0.15)],
            [L(fs(683677), 19.12, 1.0, lo=200, hi=6000, fin=0.01, fout=0.15)]]),
        "tw_lost_chart_miss": (-31, False, [
            [L(fs(650994), 29.052, 0.15, lo=120, hi=4000, fout=0.08)],
            [L(fs(650994), 22.692, 0.15, lo=120, hi=4000, fout=0.08)]]),
        "tw_lost_chart_dividers": (-32, False, [
            [L(fs(650360), 5.265, 0.28, lo=250, hi=6000, fout=0.12)]]),
        "tw_lost_chart_ring": (-30, False, [
            [L(fs(650360), 0.775, 0.78, lo=200, hi=5500, fout=0.08)]]),
        # Sounding line
        "tw_lost_line_out": (-27, True, [
            [L(fs(391946), 0.18, 2.4, lo=150, hi=4500, fout=0.5),
             L(fs(391946), 0.75, 2.4, db=-2, lo=150, hi=4500, fin=0.3, fout=0.6)]]),
        "tw_lost_line_splash": (-25, True, [
            [L(fs(737644), 2.715, 0.8, lo=120, hi=4000, fout=0.35)],
            [L(fs(737644), 10.855, 0.8, lo=120, hi=4000, fout=0.35)]]),
        "tw_lost_line_sand": (-27, False, [
            [L(fs(244247), 1.945, 0.45, lo=90, hi=600, fout=0.25)]]),
        "tw_lost_line_wood": (-25, False, [
            [L(fs(700987), 2.625, 0.36, speed=0.5, lo=90, hi=800, fout=0.4)]]),
        # Looking down
        "tw_lost_dive_in": (-27, True, [
            [L(fs(484187), 0.20, 0.95, lo=100, hi=900, fout=0.35)]]),
        "tw_lost_dive_out": (-28, True, [
            [L(fs(484187), 12.075, 0.95, lo=100, hi=1500, fout=0.35)]]),
        "tw_lost_hook_down": (-29, False, [
            [L(fs(700987), 4.09, 0.25, lo=100, hi=700, fout=0.12),
             L(fs(797930), 17.075, 0.25, db=-10, lo=200, hi=900, fout=0.15)]]),
        "tw_lost_hook_catch": (-26, False, [
            [L(fs(797930), 17.08, 0.38, lo=120, hi=900, fout=0.18)]]),
        "tw_lost_winch": (-33, False, [  # a small steel pawl, an octave down, on a knock of wood
            [L(fs(717429), a, 0.06, speed=0.5, lo=200, hi=4500, fout=0.05),
             L(fs(700987), b, 0.09, db=-6, lo=120, hi=900, fout=0.05)]
            for a, b in ((4.306, 2.675), (7.226, 4.10), (12.266, 1.015), (16.046, 2.675), (21.856, 4.10))]),
        "tw_lost_wreck_creak": (-28, True, [
            [L(fs(438357), 22.95, 1.5, lo=100, hi=800, fin=0.015, fout=0.5)],
            [L(fs(438357), 43.3, 0.85, speed=0.6, lo=100, hi=800, fin=0.015, fout=0.5)],
            [L(fs(438357), 48.55, 1.5, lo=100, hi=800, fin=0.015, fout=0.5)]]),
        "tw_lost_hatch": (-25, True, [
            [L(fs(672069), 2.18, 0.5, db=-8, lo=90, hi=900, fout=0.2),
             L(fs(672069), 4.65, 0.75, at=0.25, lo=90, hi=900, fout=0.45)]]),
        "tw_lost_bell_under": (-27, True, [
            [L(fs(353233), 0.128, 1.05, speed=0.7, lo=150, hi=900, fout=0.7)]]),
        "tw_lost_find_up": (-25, True, [
            [L(fs(438841), 20.97, 1.45, lo=150, hi=3000, fout=0.6)]]),
        "tw_lost_bell": (-22, True, [
            [L(fs(353233), 0.128, 2.55, speed=0.85, lo=150, hi=4500, fout=1.2)]]),
    }


def loops():
    return {
        "tw_lost_under": (-35, 16.0, 4.0, [
            L(fs(482116), 3.0, 21.0, lo=130, hi=800),
            L(fs(733812), 3.0, 21.0, db=-2, lo=350, hi=800)]),
        "tw_lost_glass_turn": (-40, 12.0, 2.0, [  # the steady stretch, twice, slowed
            L(fs(420033), 4.9, 4.1, speed=0.5, lo=300, hi=2200, fout=1.0),
            L(fs(420033), 4.9, 4.1, speed=0.57, at=7.2, lo=300, hi=2200, fin=1.0)], 0.4),
    }
