"""The planets' own weather (planet/weather/), its showers and its snow: calm loops, and soft gusts.
Played by audio/weather_sounds.gd by strength. No two of them share a cut."""
from build_sounds import L, fs

TITLE = "the planets' weather"
BED, NEAR_SILENCE = -38, -44


def shots():
    # One soft gust comes and goes.
    g = lambda i, a: [L(fs(i), a, 3.0, lo=130, hi=3500, fin=1.0, fout=1.4)]
    return {"weather_gust": (-30, True, [g(352721, 16.0), g(352721, 48.2), g(352721, 59.2), g(376443, 19.2)])}


def one(i, start, lo, hi, rms=BED, blur=0.0, **o):
    return (rms, 16.0, 3.0, [L(fs(i), start, 19.5, lo=lo, hi=hi, **o)], blur)


def loops():
    both = lambda *layers: list(layers)
    R = {
        # Wind and what it carries
        "dust_wind": one(376443, 29.0, 150, 3500),
        "sand_drift": one(825860, 1.0, 250, 6000),
        "gold_dust": one(653946, 205.0, 200, 5000),
        "seed_drift": one(524593, 64.0, 200, 6000),
        "clean_wind": one(666175, 62.0, 200, 4000),
        "blowing_snow": one(473815, 144.0, 200, 4500),
        "sea_breeze": one(521602, 25.0, 150, 5000),
        # Mist and fog
        "ground_mist": one(554417, 218.0, 250, 2500, NEAR_SILENCE),
        "sea_fog": one(521602, 48.0, 100, 700),
        "ice_fog": one(588340, 119.0, 150, 2500, -40),
        "rain_mist": one(452450, 233.0, 150, 3500, -40, 0.25),
        # Still air
        "fireflies": one(857163, 89.0, 250, 6000, -40),
        "heat_still": one(529670, 149.0, 300, 6500, NEAR_SILENCE),
        "star_dust": one(651241, 23.0, 250, 5000, NEAR_SILENCE),
        "diamond_dust": one(845502, 108.0, 250, 4000, NEAR_SILENCE),
        "aurora_night": one(842985, 317.0, 350, 3000, NEAR_SILENCE),
        "ash_fall": one(637147, 58.0, 150, 2500, -43),
        # Night water
        "sea_glow": one(367355, 124.0, 150, 2500),
        # Heat
        "steam": (BED, 16.0, 3.0, both(L(fs(259527), 177.0, 19.5, lo=250, hi=5000), L(fs(259527), 223.0, 19.5, lo=250, hi=4500), L(fs(259527), 323.0, 19.5, lo=250, hi=4000))),
        "warm_embers": one(662891, 45.0, 200, 3500, blur=0.1),
        # Showers and snow
        "rain_soft": one(701188, 190.0, 600, 4000, -37, 0.15),
        "rain_sea": one(572429, 233.0, 200, 3500, -37),
        "rain_iron": (-38, 16.0, 3.0, both(*[L(fs(475473), a, 19.5, lo=200, hi=4000) for a in (27.0, 62.0, 211.0)]), 0.15),
        "snow_soft": one(719961, 55.0, 250, 3500, -41),
    }
    return {"weather_" + k: v for k, v in R.items()}
