# Anvil: small things between the story steps

Optional surprises that fill the quiet stretches of planet 5. None of it is a route step, and nothing
needs it. Most of it is in the game, the rest is switched off.

`planet/planets/anvil/fun/anvil_fun.gd` (AnvilFun) loads each part, knows where Lumi is, finds free
spots, saves (`GameState.flags["anvil_fun"]`) and lets one thing speak at a time. It speaks through the
game's own small talk (`Banter.hands_free()` and `Banter.aside()`), so it keeps quiet when the game does.
A part is `fun/<part>.gd` (extends `FunPart`) with its texts and numbers in
`data/planets/anvil/fun/<part>.json`.

A base that sleeps has none of this: everything comes once Lumi has woken it. A wake builds the base anew
over many frames, so wait for `standing(i)` in `on_woke()`. While something moves that Lumi should look at,
`showing()` is true; `AnvilFun` is in the group `surprise` and hands that on (`surprise_on()`), so the game's
own list of surprises can keep them apart. New spots keep off the old TV, the ball run and each other.

In the game (`AnvilFun.PARTS`):

| Part | What the player meets |
| --- | --- |
| `clock` | A punch clock at Cinder Gate, a works card with a stamp per woken base, five surprises in the first ten minutes, overtime slips from 50% on |
| `machines_a`, `machines_b` | Each of the 19 landmarks wakes in its own way, and has a lever, bell or chain to play with afterwards |
| `counter` | The counting robot's 20 tally sheets with real numbers from the save, and traces of him; he is never seen |
| `awards` | Robot of the shift: a board with real names and reasons, a paper hat and a medal |
| `bowling` | From 30% clean: ten drums to bowl over at Switchback Yard, slag pucks to slide onto painted rings at Blackglass Cut. Three throws a round, as often as he likes; the old shifts' scores stand on the board |

Switched off (`AnvilFun.PARKED`), only for `--fun-play=NAME`:

| Part | What it will be |
| --- | --- |
| `finds` | 32 odd things under the trash, the story of the Red and the Blue shift, and a rack to put them on |
| `gardens` | From 20% clean: 20 gardens that aren't on the robot's list, one small kindness each |
| `life` | Scenes that move into a base at 15, 40, 70 and 95% clean, and have moved on when Lumi returns |
| `events` | Ten small events, one every 7 to 12 minutes of free play at a base |
| `spotless` | The works close properly when a base is 100% clean, and a plaque stays |

To switch a part on or off, move its name from one list to the other.

## Trying it

    godot --headless --path . -- --fresh --no-intro --planet-start=anvil --orbit-planet=anvil \
        --hop-skip --save-dir=NAME --fun-play=PART[,PART] --fun-at=SITE --fun-clean=0.5

More switches are in `fun/fun_play.gd`. To test a load, add `--fun-reload=1`, then start again with
`--planet-start=none` and without `--fresh`. Wake a base before `life` runs (don't use `--fun-woken=0`).
Models alone: `fun/fun_preview.tscn -- --fun-look=PART --fun-shot=FILE`.

`tests/test_anvil_fun_run.gd` plays the first five parts at three bases in the real world, saves, closes the
world and continues. `tests/test_anvil_fun_base.gd` does the same with everything one base has (Switchback Yard,
three times as fast). Both stand on `tests/fixtures/anvil_fun_world.gd`. Each part also has its own `tests/test_anvil_fun_<part>.gd`.

## Before the second half can go in

1. Use the shared systems and not a second copy: odd things through the finds the game already has, the
   ten events through the game's own events (`systems/events.gd`), and compare the closing of a clean base
   with the party for a finished town (`town_evenings`).
2. Translate it: `tools/words/new/playtest-anvil-small.json` holds the first half only.
   `tools/extract_strings.py` doesn't read `data/planets/anvil/fun/` yet (JSON_RULES).
3. One open question: in a run of nine parts at one base the valve event once didn't take E. Alone, and in
   a row with the other nine events, it did.
4. The finds and the events were written when the company had closed forty years ago. In the story the
   miners left three hundred years ago: read every number of years again.
5. `life.gd` reads whole meshes back (`get_faces()`) while Lumi plays, which makes the game wait for the
   graphics card. `counter.gd` did the same; a base's ground now keeps its heights (`Ground`, meta `heights`).

## Still to do for the first half

1. Play it for real: a whole planet has not been played with this, only single bases by a scripted player.
2. Look at it: most stands and most wake shows were seen only as models.
3. Measure frame time on a real graphics card, mostly on arriving at a base. Roundhouse End first:
   `machines_b_rig.gd` (`refit()`) cuts the turntable out of the building's mesh and collider in one frame, on
   arriving and after every new level.

## Sounds still to record

The code plays an existing sound until `an_fun_<name>` exists. Often heard, so best with several takes:
`glass_note`, `punch`, `drum_clank`, `drum_fall`, `lane_roll`, `lane_slide`, `ball_roll`, `winch`.
The rest: `grep -rhoE 'an_fun_[a-z_]+' planet/planets/anvil/fun data/planets/anvil/fun | sort -u`;
`life_scene.gd` and `machines_b_rig.gd` put the prefix in front of their own names.
