Requested by Lucas

**READY.** 136 tests passed, none failed (4 more reports name only this laptop's known texture warnings), on `team/update-one` 6f32fbec2, together with other branches, on the Windows laptop (headless), 25 December. Nobody has looked at it in the drawn game yet.


**Something new at each "Clean N%" step: the shared part.**

The card says "Clean N%" many times on every planet. This is the shared part that lets such a step also put something in the world, for good, which Lumi sees happen once. No planet has a visible mark yet, so a player sees nothing new. Ochre, Tidewell, Rime and Anvil can now each add theirs with one row and one script; `docs/CLEAN_MARKS.md` says how.

## What is new

- The parked branch `team/clean-marks` (PR 373) on top of the update of 24 December: the director, the class a mark extends, the preview tool, an example and its test.
- **A mark never begins while another surprise is on.** `systems/marks/surprises.gd` knows what is on now: world events, odd finds, Bellford's street, parcels, the evening dance, the duck parade, a first animal walking in, Rime's passing pieces, the title of a base that woke, a scrap beetle on the hunt. While a mark's moment is on, small talk, odd finds, the street, world events, parcels, evenings and Rime's pieces wait for it.
- **Not held back by a mark:** an animal walking in, the duck parade, a scrap beetle and a base's title. They follow what the player does, so one of these can still begin during a mark's moment. How the older kinds treat each other is as it was.
- **Ground kept free now holds on water.** Floating trash that would come down on it takes another spot in its hex. All other pieces lie as before, and nothing is lost: with no other room it stays, so that a lake can always be cleaned.
- A mark's own line no longer counts as one of Lumi and Juno's jokes (it was added to the list of heard ones), and its moment lasts until the line has been read.
- The guide showed prompts in the wrong form (the key twice, and always E). It now gives the form in which the player's own key or button is shown.

## What the review changed

Found by reading the code, not seen in the game:

- The newest update (985cdf24c) is merged in.
- A mark's line could get lost: the card says "Goal complete" just when a mark begins, and that cut Lumi's or Juno's line off for good. The line now waits until the message bar is free, 20 s at most.
- No mark begins during a race (the races are new in the update), nor while the heat or cold gauge is up, when nobody could say its line.
- After Continue a mark near Lumi stands before the loading picture goes. It used to pop up in front of him just after.
- A mark whose share is raised by a later version waits for the new share. A damaged list of a mark's own notes in a save no longer stops the marks.

## Files

`systems/marks/`, `tools/mark_preview.gd`, `tests/test_clean_marks.gd`, `tests/test_clean_marks_saves.gd`, `tests/test_surprises.gd`, `tests/fixtures/marks/`, `docs/CLEAN_MARKS.md`, one line each in `docs/README.md`, `docs/TOOLS.md` and `scenes/slice_orbit.gd`.

Small changes in files of others:

- `story/banter.gd`: waits for a surprise; `line_of()` for a surprise's own line
- `systems/events.gd`, `story/world_parcels.gd`, `story/town_evenings.gd`, `planet/planets/rime/fun/fun.gd`: one condition each, wait for a mark
- `planet/orbit/sphere_field.gd`: floating trash keeps off ground that is kept free

Left out of the parked branch: its line in `tools/extract_strings.py`, because the update has the same rule already. The guide says that each planet has one `marks.json`, since split files are read by nobody.

## Tested

**After the review: no result yet.** Asked for: `test_clean_marks` (now 23 tests), `test_surprises` (now 8), `test_clean_marks_saves`, `test_banter`, `test_races`, `test_events`, `test_rime_fun`, `test_fun_street`, `test_fun_finds`, `test_sphere_field`, `test_sphere_field_parity`.

**Before the review:** commit 2360e172e, on Windows without a picture, merged onto the update 0fcf2fc52 together with ten other branches of the same evening.

129 tests in 11 files, none failed:

| File | Tests |
|---|---|
| `test_clean_marks` | 21 |
| `test_surprises` (new) | 7 |
| `test_clean_marks_saves` (new) | 2 |
| `test_sphere_field` | 6 |
| `test_sphere_field_parity` | 7 |
| `test_fun_street` | 11 |
| `test_fun_finds` | 16 |
| `test_banter` | 16 |
| `test_events` | 31 |
| `test_rime_fun` | 3 |
| `test_planet_tidewell` | 9 |

Five of the 129 are marked by the test tool only because of this laptop's known texture warnings. One of them is the new save test on Ochre: its own checks all passed, and the warning is about the picture of a covered car.

`test_clean_marks_saves` builds the real game on Ochre and on Rime, lets the example mark stand and play, saves, closes the world and opens the save again. The mark stands, does not play a second time, and E works at it. The test adds the mark itself and starts its moment directly, without waiting for a quiet time. The program itself keeps running between the two; only the world and the game's memory are emptied.

## UNTESTED

- The drawn game: looks, sound, how it feels.
- The preview tool `--mark=example` on this version.
- `plan()` and `keep_free()` while a real planet is being built: no planet has a mark yet, and the save test adds its mark afterwards. The preview tool does it the real way: run it with the first real mark.
- A mark reached by really cleaning up to its share: the tests set the share by hand.
- That parcels and town evenings wait for a mark: one condition each, no test of its own.
- This branch by itself, without the ten others.
- The new tests on the version before the change.
- Other languages: there is no new text for the player.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
