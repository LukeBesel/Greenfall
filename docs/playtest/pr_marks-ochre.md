Requested by Lucas

# Ochre: something new at each of the 21 "Clean N%" steps

**It needs the branch `team/playtest-clean-marks` first** (the shared part of the clean marks); if that is already in, nothing else. Needs a review. **Not READY yet: tests asked for, no result yet.**

## What is new for the player

Every time the card says "Clean N%" on Ochre is done, one thing appears at a base and stays. Lumi sees it happen once, with one short line.

- **1% to 45%, Sam's list.** A big board at the depot shows ten jobs for the morning after the mine closed. Each step does one of them, and the board ticks it: a little digger that starts up, a shift whistle that sounds like a duck, washing on a line, a sundial for two suns, a lunch lift, a ball to kick at a painted goal, a coloured window, a last pour with a word in it, a statue of the new starter.
- **50% to 100%, the suggestion box.** The office stamped all ten slips NO. The robots read "number" and carry them out: a swing to ride, seventy-odd cracked mirrors as dominoes, a very big bench, a raked field, seats on the bucket wheel to ride, a curling lane, a small sea, a balloon to ride, and at the end one table for everybody. Somebody ate Sam's sandwich; hints lie on the way and the answer comes at 95%.

No prices, no clocks, nothing to lose. Counters (kicks, stones, pulls, stamps) are kept in the save. In a save that is already past a step, the thing simply stands there, without a scene.

## What changed

- New: `data/planets/ochre/marks.json` (21 rows), `planet/planets/ochre/marks/` (scripts, their shared props, small shaders), `tools/words/new/playtest-marks-ochre.json` (all texts in six languages).
- `data/planets/ochre/preload.json`: the mark scripts are read one by one behind the loading picture.
- Tests: `tests/test_ochre_marks_early.gd`, `tests/test_ochre_marks_late.gd`, `tests/test_ochre_marks_land.gd`; the known list in `tests/test_planet_files.gd` has `marks.json`.
- Notes: `docs/CLEAN_MARKS.md` (two sentences), `docs/planets/OCHRE.md` (a part "Clean marks").

Nothing in `systems/marks/` or `scenes/` changed.

## How it was checked

- By reading: the 21 shares are exactly the "Clean N%" targets of `data/planets/ochre/route.json`. Three marks were moved because their ground lay on the spots of Sam's photographs or in the yard: the curling lane, the raked field, the ball.
- A small script compared the texts in the code and in marks.json with the words file: 126 texts, none missing, placeholders equal in all six languages.
- Tests asked for, no result yet: `test_ochre_marks_land` (the real planet: all 21 planned while it is built, nothing else on their ground, each at its step, a save in the middle keeps them, an old save finds them standing silently), `test_ochre_marks_early`, `test_ochre_marks_late`, `test_clean_marks`, `test_planet_files`, `test_ochre_treasures`, `test_shader_preheat`.

## UNTESTED

- None of it has been run in the game yet: the places, the scenes and the save are only as good as the tests above say once they have run. `test_ochre_marks_land` names every place where something is in the way.
- How it looks and sounds, and the frame rate next to the big ones (raked field, dominoes, balloon). Nobody has seen the marks on the real planet with a screen.
- The rides (swing, wheel, balloon) with a controller.
- The translations have not been read by native speakers. The stamp "NO 10" is the same in every language; the line beside it explains it.
- The thirteen finds of `treasures.json` look for free ground: the marks' ground is no longer free, so a few may lie elsewhere in a new game (`test_ochre_treasures`).

🤖 Generated with [Claude Code](https://claude.com/claude-code)
