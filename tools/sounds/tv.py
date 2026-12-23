"""Old TVs found in the trash and the 20 s flashbacks they show (story/vision_player.gd, vision_tvs.gd).

The beds are the place behind the picture, a little thin as from an old speaker (lo about 200, hi
about 5000), with no single event in them: what is timed to the picture is played over them.
"""
from build_sounds import L, fs

TITLE = "old TVs and their flashbacks"


def shots():
    return {
        # The switch, the tube's first crackle, then its hum coming up under the picture.
        "tv_on": (-25, True, [[L(fs(693860), 0.17, 2.0, lo=90, hi=6500, fin=0.002, fout=0.5),
                               L(fs(869535), 0.15, 1.8, at=0.2, db=-12, lo=90, hi=2500, fin=0.9, fout=0.6)]]),
        # The picture slips: a set between two channels.
        "tv_slip": (-29, True, [[L(fs(799539), 6.02, 0.6, lo=150, hi=5000, fin=0.004, fout=0.25)],
                                [L(fs(799539), 16.1, 0.6, lo=150, hi=5000, fin=0.004, fout=0.25)]]),
        # The button and the picture falling in on itself.
        "tv_off": (-26, True, [[L(fs(648174), 0.0, 0.3, lo=90, hi=5500, fin=0.002, fout=0.12)]]),
    }


def bed(layers, rms=-26, blur=0.0):
    return (rms, 16.0, 3.0, layers, blur)


def loops():
    return {
        "tv_hiss": (-22, 16.0, 3.0, [L(fs(633174), 18.0, 19.0, lo=700, hi=5000), L(fs(633174), 38.0, 19.0, db=-16, lo=120, hi=500)]),
        "tv_bed_sea": bed([L(fs(482116), 4.0, 19.5, lo=200, hi=900)]),
        "tv_bed_ferns": bed([L(fs(868855), 152.0, 19.5, lo=200, hi=5000), L(fs(673163), 189.0, 19.5, db=-12, lo=1500, hi=5000)]),
        "tv_bed_birds": bed([L(fs(745876), 227.0, 19.5, lo=250, hi=4000)], -30),
        "tv_bed_town": bed([L(fs(817087), 159.0, 19.5, lo=200, hi=5000), L(fs(440574), 110.0, 19.5, db=-8, lo=1200, hi=5000)]),
        "tv_bed_leaving": bed([L(fs(727292), 35.0, 19.5, lo=380, hi=4000)]),
        "tv_bed_ochre_river": bed([L(fs(459412), 15.0, 19.5, lo=200, hi=4500), L(fs(463552), 5.0, 19.5, db=-3, lo=200, hi=4000)]),
        "tv_bed_ochre_lamps": bed([L(fs(156414), 64.0, 19.5, lo=200, hi=4000)]),
        "tv_bed_ochre_convoy": bed([L(fs(718973), 21.0, 19.5, lo=350, hi=5000)]),
        "tv_bed_tidewell_reef": bed([L(fs(241017), 11.5, 11.8, speed=0.6, lo=150, hi=600), L(fs(241017), 36.0, 11.8, speed=0.6, lo=150, hi=600)]),
        "tv_bed_tidewell_ferry": bed([L(fs(464801), 5.0, 19.5, lo=200, hi=3500), L(fs(518467), 10.0, 19.5, db=-4, lo=200, hi=2500)]),
        "tv_bed_rime_heart": bed([L(fs(482116), 24.0, 19.5, lo=170, hi=600), L(fs(482116), 9.0, 19.5, db=-1, speed=0.95, lo=170, hi=500), L(fs(733812), 39.0, 19.5, db=-6, lo=170, hi=600)]),
        "tv_bed_rime_lake": bed([L(fs(464801), 27.5, 19.5, lo=200, hi=2200), L(fs(463552), 72.0, 19.5, db=-6, lo=200, hi=1500)]),
        "tv_bed_anvil_meadow": bed([L(fs(656680), 98.0, 19.5, lo=200, hi=5000)]),
        "tv_bed_anvil_lanterns": bed([L(fs(857163), 312.0, 19.5, lo=300, hi=5000)], blur=0.25),
        "tv_bed_anvil_office": bed([L(fs(848280), 2.0, 19.5, lo=200, hi=5000)]),
    }
