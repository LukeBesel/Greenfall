"""Nine instrumental records for Greenfall. One chord per bar.
The lead uses eighth-note units, uppercase C4 to B4, lowercase C5 to B5.
A trailing number holds a note. Dots leave room for the reply.
"""
from dataclasses import dataclass


@dataclass(frozen=True)
class Record:
    meter: int
    form: str
    tune: str
    bridge: str
    lead: str
    reply: str
    swing: float
    seed: int


SCORES = {
    # Side A. Verdance.
    "sprout_step": Record(4, "IABACA", """
        D6  | . F# A B2 A F# .
        Em7 | G2 E . B2 A .
        G6  | . G B d2 B A G
        A7  | E3 . . E F# G
        Bm7 | A D F# A2 F# D .
        G6  | E2 G B3 . A
        D6  | F# A d c# B . A F#
        A7  | E3 . . . C# E
    """, """
        Gmaj7 | B2 d e3 . d
        F#m7  | c# A2 F#3 . A
        Em7   | B2 A G B . G .
        Dmaj7 | F#2 E . D3 .
        G6    | . D G A B d2 .
        D6    | . F# A B d f#2 .
        E7    | e2 B2 G#2 B .
        A7    | c#3 . E2 F# G
    """, "mallet", "guitar", .016, 409),
    "neon_gutters": Record(4, "IABBCA", """
        Fm9   | . . Ab2 c Eb . F
        Ebmaj7| G3 . . F G Bb
        Dbmaj7| . Ab3 . F Ab c
        Cm7   | Bb . G2 . . Eb G
        Fm9   | . . Ab2 c eb2 c
        Ab6   | Bb2 Ab F Eb2 . .
        Dbmaj7| . F2 Ab . c . Bb
        C7    | G4 . . E G
    """, """
        Abmaj7| c3 Bb . G . Ab
        Bbm7  | f2 db2 . c Bb .
        Cm7   | . eb2 c . G2 .
        Dbmaj7| Ab3 . . F Ab Bb
        Eb6   | G Bb c2 . Bb2 .
        Fm7   | Ab2 . c . eb2 c
        Gm7b5 | db c . Bb2 . F .
        C7    | E2 . G . . C .
    """, "tape", "chime", .071, 207),
    "old_town_at_rest": Record(3, "IABCA", """
        Gmaj7 | B3 A2 G
        D6    | A3 . D2
        Em9   | . E2 F# G B
        Bm7   | F#4 . .
        Cmaj7 | G3 E D E
        G6    | B3 A G .
        Am7   | E2 G A2 B
        D7    | A4 . .
    """, """
        Cmaj7 | e4 d B
        Bm7   | d2 B2 F#2
        Am7   | . E2 A B c
        Gmaj7 | B4 . .
        Em9   | F# G B3 .
        A7    | E2 C#2 . E
        Am7   | A2 G2 E2
        D7    | F#4 . A
    """, "felt", "cello", .004, 705),
    "verdance_in_bloom": Record(3, "IABABCA", """
        C6    | E2 G A2 G
        Fmaj7 | c4 . A
        Dm7   | D2 F G2 A
        G7    | B4 . .
        Am7   | A B c2 e d
        Em7   | B3 G2 .
        F6    | A2 G2 F2
        G7    | G3 . B D
    """, """
        Bbmaj7 | d2 F Bb2 c
        Fmaj7  | A3 F2 .
        Em7    | G2 B d2 e
        Am7    | c4 . .
        Dm7    | A B c2 A2
        G7     | B c d2 B2
        C6     | c2 G E2 G
        G7     | D3 . . D
    """, "flute", "felt", .005, 506),
    # Ochre. Listening through a sculpture of blown glass.
    "glass_dunes": Record(4, "IABACA", """
        Em9  | E2 . . F# G2 B
        G6   | A3 . . . G .
        A6   | C#2 E2 A3 .
        Bm7  | . . F# G F#3 .
        Em9  | B2 . G . E F# .
        D6   | A2 . F# E3 .
        A6   | . C#2 E . A2 G
        Em9  | E5 . . .
    """, """
        Cmaj7 | G2 . B . e2 d
        D6    | A2 . . F#2 E2
        Em7   | G2 B d . e2 .
        Bm7   | F#4 . . . .
        Cmaj7 | B2 c G3 . E
        Am7   | E2 G . A2 c .
        B7    | . F#2 A B2 d# .
        Em9   | e4 . . . B
    """, "glass", "flute", .009, 361),
    # Tidewell. A bossa heard from the end of the pier, then a sailing song.
    "low_tide_lofi": Record(4, "IABCA", """
        Bbmaj7 | . D F2 A3 .
        Gm9    | . Bb2 A . F2 D
        Cm9    | . Eb G2 Bb2 . c
        F7     | A2 . G . F3
        Dm7    | . A c2 . A . F
        G7     | . G B2 . d c .
        Cm9    | Eb2 . G . F Eb D
        F7     | C4 . . C .
    """, """
        Ebmaj7 | G3 . Bb . d .
        Ebm7   | Gb2 F . Bb3 .
        Dm7    | F3 . A . c .
        G7     | B2 A G2 . D .
        Cm7    | . Eb G2 . Bb2 A
        F7     | . F . G A . F .
        Bb6    | D4 . D F .
        Bb7    | . . Ab2 . F C .
    """, "guitar", "keys", .049, 341),
    "salt_and_sails": Record(4, "IABABC", """
        A6   | E A . B c#2 B A
        E6   | G# E3 . B . E
        D6   | F# A . B d2 c# B
        A6   | c# A3 . E2 .
        Bm7  | . B A F# . D E F#
        C#m7 | G# E2 . . A B c#
        D6   | d2 A . F# E D .
        E7   | E3 . G# . B .
    """, """
        F#m7 | c#2 . A F# . A c#
        C#m7 | B G#2 E . E A B
        D6   | A2 . F# . A d .
        A6   | c#3 B . A E .
        D6   | . F# . A d2 e .
        E7   | . G# . B d2 c# B
        A6   | c# . B A3 . E
        E7   | E2 . . D F# G# B
    """, "pan", "guitar", .019, 214),
    "aurora_drift": Record(4, "IABACA", """
        Bm9   | . . F#2 . A2 c#
        Gmaj7 | d4 . . B .
        D6    | A2 F#2 . E F# .
        A6    | E4 . . . .
        Bm9   | . . F#2 . B2 c#
        Gmaj7 | d3 B . A2 .
        Em7   | G2 . E B3 .
        F#m7  | A4 . F#2 .
    """, """
        Dmaj7 | A . c#2 d2 . e
        A6    | c#4 . . . B
        Em7   | G2 . A B . G .
        Bm7   | F#4 . . E F#
        Gmaj7 | G A B d3 . .
        D6    | e2 d2 c# . A .
        Cmaj7 | G2 . B e2 . d
        F#7   | c#4 . . . A#
    """, "velvet", "glass", .002, 990),
    "ember_market": Record(4, "IABACBA", """
        Dm7  | A . G F . D E F
        Bb6  | D2 . F . A Bb .
        Gm7  | G A Bb2 . D F .
        A7   | E2 C#2 . . D E
        Dm7  | . F A2 . c d .
        C6   | . E G2 . B c .
        Bb6  | Bb2 . A G F . E
        A7   | C#2 . D E2 . .
    """, """
        F6   | c2 A . . F E F
        Gm7  | Bb2 G . . D G A
        Bb6  | F2 D . F A Bb .
        A7   | E3 F E . C# .
        Gm7  | D E F G2 . Bb .
        Dm7  | A G F . . A d .
        Em7b5| Bb2 . G F . E D
        A7   | C#2 E . A3 .
    """, "dulcimer", "cello", .026, 834),
}
