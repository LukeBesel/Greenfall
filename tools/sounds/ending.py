"""Area "ending": the title under the healed planet (ui/credits_roll.gd). The score there is in D major
(audio/music_tracks.gd "homecoming": key 50), so every note here is a D or an A: root and fifth, no third."""
from build_sounds import L, fs, note, A4, D4, D5

TITLE = "the last picture of the ending"
CELLOS, HARP = (fs(372834), 0, 9.0), (fs(127157), 0, 3.5)
BOWL, GLASS_D, GLASS_A = fs(616335), fs(170335), fs(447799)
D3, D6, A5 = D4 / 2, D5 * 2, A4 * 2
AIR = fs(521820)


def cellos(hz, at, db, n, fin, fout):
    o = note(CELLOS, hz, at, db)
    return dict(o, length=n * o["speed"], fin=fin, fout=fout)


def bowl(at, db, n, fout, fin=0.01):
    """The bowl's own D sharp taken down to D; its next partial falls between two notes, so it is filtered off."""
    return L(BOWL, 0.0, n * D3 / 155.4, speed=D3 / 155.4, at=at, db=db, hi=140, fin=fin, fout=fout)


def glass(src, own, hz, start, at, db, n, fin, fout):
    k = hz / own
    return L(src, start, n * k, speed=k, at=at, db=db, fin=fin, fout=fout)


def shots():
    return {
        # The title comes out from behind the planet: a bowl, then a cello section opening on D and A.
        "ending_title": (-23, True, [[
            bowl(0.0, -7, 7.4, 4.5), cellos(D4, 0.05, 0, 7.2, 1.4, 3.8), cellos(A4, 0.5, -5, 6.4, 1.8, 3.6),
            note(HARP, D5, 0.9, -13, 3.0, 2.0), glass(GLASS_D, 1185.9, D6, 16.0, 1.4, -22, 5.0, 2.0, 2.6)]]),
        # The last light goes: a glass and the bowl, dying away.
        "ending_close": (-30, True, [[
            glass(GLASS_A, 887.8, A5, 1.9, 0.0, -10, 2.4, 0.25, 2.0), bowl(0.0, -3, 2.95, 2.6, 0.05), cellos(D4, 0.0, -8, 2.9, 0.4, 2.4)]]),
    }


def loops():
    # High soft air, near silence.
    return {"ending_drift": (-44, 18.0, 4.0, [L(AIR, 39.5, 22.05, lo=700, hi=4500)])}
