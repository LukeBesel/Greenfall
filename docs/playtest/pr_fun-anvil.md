Requested by Lucas

**READY.** 43 tests passed, none failed, on `team/update-one` 6f32fbec2, together with other branches, on the Windows laptop (headless), 25 December. Nobody has looked at it in the drawn game yet.

Reviewed by a second helper, by reading. The ball run itself is in `team/update-one` already; this is a small repair on top of it. Its tests are asked for, no result yet. Nobody has seen it in the drawn game yet.

## What the review repaired

- **The lost ball could take the use key from the base's own job.** The ball lay in the middle of a hex 15 to 46 m from the run, and so do the canteen's chairs, up to 65 m from the pad. With both in one hex, E on the chair only said "Something round and heavy lies under this trash" until that hex was clean, though the card asks for the chair. Now the ball lies at least 66 m from the base's middle and pad, which also keeps it out of the rocks at the base's edge, and it gives way to anything else in reach (`"low"`, as animals do). The second part also helps a save where the ball lies on such a spot already.
- **After Continue the run could be put on top of a chair or of Edwin's nameplate.** It looked only at what stood there at that moment, and these come back a little later. Now it also reads their places from the save.

Three new tests in `tests/test_anvil_ball_run.gd`, one for each of the three changes.

## What is new

**The ball run at Furnace Row (Anvil).** Beside the workers' street stands a big, rusty marble run. The children of the furnace crews built it from scrap long ago, "and the foreman wrote it down as a machine".

1. Its magnet has no ball. A sheet metal arrow points to a small flag, and under the trash there lies the steel ball. When that hex is clean, Lumi picks the ball up and carries it over his head.
2. Under the magnet he sets it down and sends it up. It rolls from plate to plate, and each plate rings its note.
3. The eight chutes point anywhere. At the foot of each post Lumi turns its chute by a quarter. A ball that finds no plate drops beside the run and rolls home by itself. Short cuts are fine.
4. When all eight plates ring on one trip, the tune is whole: the rust goes, post by post, the lamps stay lit, and from then on the ball goes round by itself whenever Lumi is near. The chutes stay a toy.

No timer, nothing to lose, not on the card, and no story step waits for it. The reward comes once: 1,500 of Anvil's money and 15 Parts. Waking this base gives 5,000 and 40.

## What changed

- `planet/planets/anvil/ball_run.gd` (place, play, save), `ball_run_track.gd` (shape and rules), `ball_run_ride.gd` (one trip of the ball), `ball_run_props.gd` (models from the art kit, no new model or picture files)
- `planet/planets/anvil/hooks.gd`: three lines put it into the world
- `tests/test_anvil_ball_run.gd`
- `tools/words/new/playtest-fun-anvil.json`: 14 texts in six languages

The run looks once for level ground 74 to 90 m from the middle of Furnace Row and keeps the place in the save (`GameState.flags["anvil_ball_run"]`). The hexes under it become the base's own ground, as the home light does it: they need no cleaning any more, and they are neither counted nor paid. A save from before this change has no place yet, so the run looks for one the next time Lumi is at Furnace Row.

The notes are made by the game's own sound maker when Lumi first comes near, as for Ochre's glass bells. There is no new sound file.

## How it was tested

Without a picture, on Windows, Godot 4.7.2, commit `267cf6ccd`, merged with ten other branches onto `0fcf2fc52`. The import had no script error. 40 tests, 0 failed:

- `test_anvil_ball_run`: 17 of 17
- `test_anvil_home_light`: 9 of 9
- `test_anvil_jobs`: 9 of 9
- `test_keys_in_text`: 3 of 3
- `test_no_mesh_reads_in_play`: 2 of 2

The ball run's own tests show, on a small test planet:

- **Reachable:** the ball lies 15 to 46 m from the run, where Lumi can get to, and can be picked up only when its hex is clean.
- **Finishable:** played with the use key's own calls from the lost ball to the tune. Exactly one setting of the chutes rings all eight plates, ten quarter turns from how the run is found. With any single chute turned any way the ball still comes home.
- **Save and load:** with the ball lost, in Lumi's hands, back at the magnet, with a chute turned, in the middle of a trip, and when all is done.
- **Not twice:** a second full trip pays nothing, nor does one after a load.

After that run only words changed: four Japanese lines (WREN is "he", and the sentence endings did not fit him), one comment in `ball_run.gd`, and this text. These changes have not been through a test run.

## UNTESTED

- **The review's repair**, until its test run is through
- **On the real planet.** The tests give the run its place and the ball its hex by hand. The code that finds the ground at the real Furnace Row, clears the hexes there and picks the ball's hex from the base's land has never run as a whole.
- How it looks: size, colours, the way the ball rolls, whether the run is seen from the base, the lamps in the evening
- How it sounds: the tune, its level, and whether it gets tiresome when the ball goes by itself (after every 14 seconds of rest)
- The ball over the real Lumi's head (the test has a stand-in), alone and on top of bales
- WREN saying the five lines. In the test there is no radio, and they come as notices
- A controller in the hand. The run uses the same `Interactables` as everything else with the use key
- What it costs in frame time when it is built, one post a frame
- The translations: written here, read by nobody else. `tools/words/check.py` did not run, there is no Python on this laptop. A small script found no empty text, and every Japanese and Chinese character already in use in the other word files (before the four Japanese lines changed)

🤖 Generated with [Claude Code](https://claude.com/claude-code)
