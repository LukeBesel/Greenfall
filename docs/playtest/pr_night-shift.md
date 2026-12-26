Requested by Lucas

NOT READY: the tests are asked for, there is no result yet. NEEDS A REVIEW after that.

## What is new

**"Night shift", a finished chapter for Anvil (`team/anvil-night`, pull request 387), brought up to date and given its words.** Furnace Row is awake, but the workers' streets behind it are still dark at night.

1. Lumi finds the old substation outside Furnace Row and puts three fuses into their boxes.
2. He takes the end of a cable from a drum and walks. It pays out behind him and runs round corners. He hangs it on pylons, and the drum holds only so many metres, so the way must be chosen.
3. At the old switchboard he shares the current: a motor pulls hard when it starts. Too much, and the main breaker opens. The switches stay, and he tries again.
4. He joins two drums to reach the dance hall and throws the main switch at dusk. The streets light up one by one, and far away the one lit window blinks.

Seven steps, after "Clean 30 hexes" and before base 5. Nothing is timed and nothing can be lost.

## What was wrong, and is repaired

- **New rocks and gardens could stand in its streets.** The land round Anvil's bases got many new pieces since the chapter was written, and that land does not ask whether ground is taken. The chapter now holds its ground before the land is planned.
- **The ball run at Furnace Row and the outposts could take the substation's place.** The same early hold keeps them off.
- **A save already past this point was sent back to it.** The seven steps are now marked as joined later, as on Ochre: who already did the next step keeps his place on the card. The substation still stands there, and he can play the chapter whenever he likes.
- Nine scripts had no `.uid` file. The new order of steps was missing in the history of old saves (`tests/fixtures/old_steps.json`).
- Five of WREN's lines did not fit: two counted forty families and forty kitchens in two short rows of houses, one took no notice of Kiln Street's own dance hall, and two were unclear.

## What changed

- The chapter: `planet/planets/anvil/night_shift.gd` (`hold_ground`, `part`), `night.json` (`free`), `night_words.gd`, the `.uid` files
- **Outside the chapter:** `planet/planets/anvil/hooks.gd` (one call), `planet/planets/anvil/anvil_outskirts_field.gd` (keeps off `ctx["free"]`), a comment in `foundry_trail.gd`, `tests/test_anvil_story.gd` (13 chapters in the story), `tests/fixtures/old_steps.json` (one entry)
- `data/planets/anvil/route.json` (`joined`, four lines)
- `tools/words/new/playtest-night-shift.json`: all 114 texts of the chapter in six languages
- `docs/planets/ANVIL_CHAPTERS.md`, section 3

One conflict came up while merging, in `tests/test_anvil_story.gd`: the update's side was kept, with 13 instead of 12.

## How it was tested

**No result yet.** Asked for: `test_anvil_night_play`, `test_anvil_night_ground`, `test_anvil_night_shift`, `test_anvil_night_props`, `test_anvil_story`, `test_anvil_outskirts`, `test_anvil_ball_run`, `test_anvil_engine_nine`, `test_anvil_home_light`, `test_old_steps`, `test_chapters`, `test_planet_guidance`, `test_planet_files`, `test_l10n`, `test_keys_in_text`.

New in them:

- `test_anvil_night_play`: the whole chapter in one go, from the first fuse to the lit streets, saved and loaded with a half laid cable on each of the four lines and in the middle of the board. The last film is skipped. And: who was past the chapter can still play it.
- `test_anvil_night_ground`: on Anvil's real globe with its real bases, with five seeds of the land, nothing stands on the chapter's houses, drums, fuses or pylons. The ball run still finds a place. Saves from before the chapter keep their place on the card.

A small script compared the word file with the chapter: no text is missing or empty, the marks (`%d`, `%s`, line breaks) are the same in every language, and every Japanese and Chinese character is already in use in the game.

## UNTESTED

- Everything above until the tests have run
- The drawn game: how the streets, the cable and the last film look, and how it sounds
- The chapter on foot in the whole game. The test sets Lumi down at each place. To play it by script: `--fresh --save-dir=ch_night --planet-start=anvil --orbit-planet=anvil --no-intro --rocket-tier=9 --anvil-chapter=night`
- A controller in the hand
- The translations: written here, read by nobody else. `tools/words/check.py` did not run, there is no Python on this laptop
- A save in which the ball run or a rock already stands on the chapter's ground. A rock should move away on the next load. A ball run stays where the save put it, so the two would stand in each other

## Seen on the way, not checked

Engine Nine's track runs down the free middle of the ways between the bases (`planet/planets/anvil/rail_land.gd`). It does not hold its ground against the new pieces of land either, so a rock might stand on its rails.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
