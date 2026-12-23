"""Tidewell, "The big wind": the warning, five islands made ready, the night in the lamp room, the morning after.
Cuts were chosen by measurement, not by ear."""
from build_sounds import L, fs

TITLE = 'Tidewell, "The big wind"'
FINE = {
    "tw_wind_rope_pull": "a thick rope under strain: it creaks in small ticks",
}

ROPE, HANDS = fs(547862), fs(391946)
WAVES, THUNDER = fs(574542), fs(568969)


def shots():
    return {
        # Getting ready
        "tw_wind_warning": (-29, True, [
            [L(fs(675690), 21.6, 3.0, lo=250, hi=1300, fin=0.5, fout=1.2)]]),
        "tw_wind_rope_pull": (-27, False, [
            [L(ROPE, a, 1.2, lo=150, hi=4000, fin=0.008, fout=0.35)] for a in (5.10, 6.70, 2.80)]),
        "tw_wind_rope_tie": (-28, False, [
            [L(HANDS, a, 0.42, lo=150, hi=4000, fout=0.15), L(HANDS, b, 0.38, at=0.42, db=-2, lo=150, hi=4000, fin=0.02, fout=0.15)]
            for a, b in ((0.13, 0.72), (1.28, 2.80), (2.80, 1.45))]),
        "tw_wind_shutter_close": (-25, False, [
            [L(fs(583057), a, 0.8, lo=90, hi=4000, fout=0.3)] for a in (7.83, 22.72, 25.98)]),
        "tw_wind_shutter_latch": (-29, False, [
            [L(fs(393906), a, 0.4, lo=150, hi=4000, fout=0.12)] for a in (3.885, 13.755, 18.26)]),
        "tw_wind_chair_drag": (-27, False, [
            [L(fs(433978), a, 1.2, lo=100, hi=3000, fin=0.008, fout=0.3)] for a in (0.525, 2.84)]),
        # The flame carried in the wind
        "tw_wind_flame_light": (-29, False, [
            [L(fs(370362), 0.0, 0.8, lo=150, hi=5000, fout=0.3), L(fs(734665), 18.86, 0.7, at=0.1, lo=120, hi=2500, fin=0.1, fout=0.4)]]),
        "tw_wind_flame_flutter": (-31, False, [
            [L(fs(204531), a, 0.6, lo=100, hi=2500, fin=0.03, fout=0.25)] for a in (0.34, 2.795, 6.09)]),
        "tw_wind_flame_out": (-29, False, [
            [L(fs(656818), 1.33, 0.6, lo=120, hi=2500, fout=0.25)]]),
        # The lamp room
        "tw_wind_lamp_crank": (-29, False, [
            [L(fs(705368), a, 0.5, lo=120, hi=3500, fout=0.12)] for a in (9.83, 12.33, 13.58)]),
        "tw_wind_glass_rattle": (-29, True, [
            [L(fs(616614), a, 1.5, lo=150, hi=3500, fin=0.02, fout=0.5)] for a in (0.50, 26.76)]),
        "tw_wind_room_creak": (-31, True, [
            [L(fs(191497), a, 1.05, speed=0.7, lo=120, hi=1800, fin=0.04, fout=0.4)] for a in (0.09, 3.10, 6.72, 13.27)]),
        "tw_wind_wave_hit": (-22, True, [
            [L(WAVES, a, 3.0, lo=90, hi=4500, fin=0.15, fout=1.4)] for a in (41.0, 56.1, 83.3)]),
        "tw_wind_thunder_far": (-29, True, [
            [L(THUNDER, a, 5.0, lo=110, hi=700, fin=0.8, fout=2.2)] for a in (11.5, 50.0, 82.5, 112.0)]),
        # Afterwards
        "tw_wind_chart_mark": (-32, False, [
            [L(fs(802603), a, 0.5, lo=200, hi=4500, fin=0.008, fout=0.12)] for a in (7.035, 8.48, 10.20)]),
        "tw_wind_find_wet": (-28, False, [
            [L(fs(651294), a, 0.42, lo=120, hi=4000, fout=0.15), L(fs(244247), b, 0.45, at=0.35, db=-5, lo=100, hi=2500, fin=0.03, fout=0.25)]
            for a, b in ((1.69, 1.95), (4.12, 4.0), (5.32, 6.0))]),
    }


def loops():
    return {
        "tw_wind_rising": (-33, 18.0, 4.0, [
            L(fs(656680), 20.0, 23.0, lo=130, hi=1600), L(fs(718973), 20.0, 23.0, db=-6, lo=180, hi=1600)], 0.25),
        "tw_wind_storm": (-26, 20.0, 4.0, [
            L(fs(518090), 1.0, 25.0, lo=100, hi=1500), L(fs(673222), 7.0, 25.0, db=-5, lo=100, hi=500)], 0.3),
        "tw_wind_dying": (-37, 18.0, 4.0, [
            L(fs(656680), 90.0, 23.0, lo=130, hi=900), L(fs(352721), 5.0, 23.0, db=-6, lo=130, hi=900)], 0.3),
        "tw_wind_surf": (-31, 20.0, 4.0, [
            L(fs(867645), 60.0, 25.0, lo=90, hi=2500)], 0.2),
        "tw_wind_rain_glass": (-36, 16.0, 3.0, [
            L(fs(616530), 20.0, 20.0, lo=200, hi=4000)], 0.06),
        "tw_wind_lamp_gear": (-37, 12.0, 3.0, [
            L(fs(715478), 40.0, 16.0, lo=120, hi=2000)], 0.15),
        "tw_wind_flame": (-41, 14.0, 3.0, [
            L(fs(680476), 28.0, 18.0, lo=250, hi=2500)], 0.7),
        "tw_wind_morning": (-41, 20.0, 4.0, [
            L(fs(464801), 14.0, 25.0, lo=150, hi=2500)], 0.08),
    }
