# Anvil: small things between the story steps

Optional surprises that fill the quiet stretches of planet 5. None of it is a route step, and nothing
needs it. Parked for the first update after the final version (Lucas, 23 Dec: no new content).

`planet/planets/anvil/fun/anvil_fun.gd` (AnvilFun) loads each part, knows where Lumi is, finds free
spots, saves (`GameState.flags["anvil_fun"]`) and lets one thing speak at a time. A part is
`fun/<part>.gd` (extends `FunPart`) with its texts and numbers in `data/planets/anvil/fun/<part>.json`.
To leave a part out, take its name out of `AnvilFun.PARTS`.

| Part | What the player meets |
| --- | --- |
| `clock` | A punch clock at Cinder Gate, a works card with a stamp per base, five surprises in the first ten minutes, overtime slips from 50% on |
| `machines_a`, `machines_b` | Each of the 19 landmarks wakes in its own way, and has a lever, bell or chain to play with afterwards |
| `counter` | The counting robot's 20 tally sheets with real numbers from the save, and traces of him; he is never seen |
| `finds` | 32 odd things under the trash, the story of the Red and the Blue shift, and a rack to put them on |
| `gardens` | From 20% clean: 20 gardens that aren't on the robot's list, one small kindness each |
| `life` | Scenes that move into a base at 15, 40, 70 and 95% clean, and have moved on when Lumi returns |
| `awards` | Robot of the shift: a board with real names and reasons, a paper hat and a medal |
| `bowling` | Slag bowling at Switchback Yard, glass curling at Blackglass Cut, from 30% clean |
| `events` | Ten small events, one every 7 to 12 minutes of free play at a base |
| `spotless` | The works close properly when a base is 100% clean, and a plaque stays |

## Trying it

    godot --headless --path . -- --fresh --no-intro --planet-start=anvil --orbit-planet=anvil \
        --hop-skip --save-dir=NAME --fun-play=PART[,PART] --fun-at=SITE --fun-clean=0.5

More switches are in `fun/fun_play.gd`. To test a load, add `--fun-reload=1`, then start again with
`--planet-start=none` and without `--fresh`. Wake a base before `life` runs (don't use `--fun-woken=0`).
Models alone: `fun/fun_preview.tscn -- --fun-look=PART --fun-shot=FILE`.

## Before it can go in

1. Translate: the texts exist in English only, and `tools/extract_strings.py` doesn't read
   `data/planets/anvil/fun/` yet (JSON_RULES).
2. Play it for real: a whole planet has not been played with this, only single bases by a scripted
   player. The wait between events, an old save and flying off in the middle of an event are untested.
3. Measure frame time on a real graphics card, mostly on arriving at a base (`life` looks through its meshes).
4. Look at it: most bases were seen only as models. Never seen in the game: the closing of a clean base,
   the evening on the bench, most wake shows.
5. Compare with the shared systems of the other planets' fun branches: events and the party for a clean
   town (Verdance), finds by the crew (Rime, `team/crew-finds`), robots with character (Ochre), waking a
   base (Tidewell). These parts were built before those were pushed.

One open question: in a run of nine parts at one base the valve event once didn't take E. Alone, and in
a row with the other nine events, it did.

## Sounds still to record

The code plays an existing sound until `an_fun_<name>` exists. Often heard, so best with several takes:
`glass_note`, `punch`, `drum_clank`, `drum_fall`, `lane_roll`, `lane_slide`, `ball_roll`, `winch`.
The rest: `grep -rhoE 'an_fun_[a-z_]+' planet/planets/anvil/fun data/planets/anvil/fun | sort -u`;
`life_scene.gd` and `machines_b_rig.gd` put the prefix in front of their own names.
