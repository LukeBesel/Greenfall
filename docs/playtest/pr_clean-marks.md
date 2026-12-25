Requested by Lucas

**Something new at each "Clean N%" step: the shared part.** Not ready yet: tests still to run.

The card says "Clean N%" many times on every planet. This is the shared part that lets such a step also put something in the world, for good, which Lumi sees happen once. No planet has a visible mark yet, so a player sees nothing new. Ochre, Tidewell, Rime and Anvil can now each add theirs with one row and one script; `docs/CLEAN_MARKS.md` says how.

## What is new

- The parked branch `team/clean-marks` (PR 373) on top of the update of 24 December: the director, the class a mark extends, the preview tool, an example and its test.
- **Two surprises never start together.** `systems/marks/surprises.gd` knows what is on now: world events, odd finds, Bellford's street, parcels, the evening dance, the duck parade, a first animal walking in, Rime's passing pieces, the title of a base that woke, a scrap beetle on the hunt. A mark waits for all of them. While a mark's moment is on, small talk, odd finds, the street, world events, parcels, evenings and Rime's pieces wait for it.
- **Ground kept free now holds on water.** Floating trash that would come down on it takes another spot in its hex. All other pieces lie as before, and nothing is lost: with no other room it stays, so that a lake can always be cleaned.
- A mark's own line no longer counts as one of Lumi and Juno's jokes (it was added to the list of heard ones), and its moment lasts until the line has been read.
- The guide showed prompts in the wrong form (the key twice, and always E). It now gives the form in which the player's own key or button is shown.

## Files

`systems/marks/`, `tools/mark_preview.gd`, `tests/test_clean_marks.gd`, `tests/test_clean_marks_saves.gd`, `tests/test_surprises.gd`, `tests/fixtures/marks/`, `docs/CLEAN_MARKS.md`, one line each in `docs/README.md`, `docs/TOOLS.md` and `scenes/slice_orbit.gd`.

Small changes in files of others:

- `story/banter.gd`: waits for a surprise; `line_of()` for a surprise's own line
- `systems/events.gd`, `story/world_parcels.gd`, `story/town_evenings.gd`, `planet/planets/rime/fun/fun.gd`: one condition each, wait for a mark
- `planet/orbit/sphere_field.gd`: floating trash keeps off ground that is kept free

Left out of the parked branch: its line in `tools/extract_strings.py`, because `team/playtest-collector` owns that file now and has the same rule. The guide says that each planet has one `marks.json`, since split files are read by nobody.

## Tested

Not run yet.

## UNTESTED

- The drawn game: looks, sound, how it feels.
- The preview tool `--mark=example` on this version.
- That parcels and town evenings wait for a mark: one condition each, no test of its own.
- Other languages: there is no new text for the player.

Needs a review.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
