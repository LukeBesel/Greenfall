Requested by Lucas

# Ochre's story in English (job C7): the notes are heard, and OH-7 starts a new log

Needs a review. Not READY: nobody has looked at it in the drawn game.

**What was wrong**
- As soon as Juno is repaired, WREN leaves a route step to him, unless the step has `"radio": true`. Ochre has that on 2 of its 40 own steps, and Juno had no lines of his own there. So he read out the title of the step, and the player never heard Sam's notes on the lamp line or the story of the last order.
- From 20% to 100% clean the story had one single line.
- Three lines did not fit the rest:
  - "Then a lizard moved in": Sam's note says the lizard was there all along.
  - "You heard it before I did": WREN tells of the call first, two chapters earlier.
  - Sam "left his goggles" where he "ate his lunch", but his lunch tin lies at the depot.
- Seven lines were dull or said again what the card says.

**What is new**
- Juno tells 34 steps of Ochre in his own voice, once each: Sam's notes at the lamps, the call from OH-7, the ride with OH-3, the garden. 29 of these lines were written long ago and are translated already. One comes from Anvil. Four are new.
- Three new chapters after the story, at 60%, 80% and 90%: "A new log", "Deep ground", "The last of the dust". OH-7 writes again, without an order. WREN reads from it as each chapter starts, and the notice at its end has one more page.
- Ten old lines rewritten. No new characters, nothing on a clock, no numbers changed.

**What changed**
- `data/planets/ochre/story.json`: `juno` is new; `half`, `leave` and the reasons of `hub_wake_4`, `hub_wake_5`, `hub_wake_8` are rewritten.
- `data/planets/ochre/chapters.json`: three chapters added at the end, one line rewritten, and "Ochre is clean" moved to the new last chapter. No id was renamed.
- `tools/words/new/playtest-tale-ochre.json`: 19 lines in six languages. `locale/` is not touched.
- `tests/test_ochre_tale.gd`: new.
- `tests/test_ochre_route.gd`: outside the job's files, one line. It allowed 11 chapters at most, now 14.
- `systems/glim/glim_guide.gd` (`task_again`): outside the job's files, found in the first review. A player who asks Juno for the way must hear the job, not a note from Sam. On a step with a line of Juno's own he now reads the instruction on the card, and the story line still comes by itself, once. This also holds on Tidewell and Anvil, where Juno has lines of his own too. Steps of a base (fly there, wake it) are as before.

**Good to know for the merge**
- `route.json` is not touched. Whoever sets `"radio": true` on a step there must take its line out of `juno`, or the player hears it twice. The new test says so.
- `ochre_green`, `ochre_seed` and `ochre_charge` have good lines in `route.json` that stay unheard: on these three steps Juno always gives his tip about the next flight. `"radio": true` in `route.json` would bring them back, but `test_glim_guide` expects WREN on exactly two steps.
- Once the way to Tidewell is open, the card shows that flight. So the three new chapters come on a later visit to Ochre. If the crews have cleaned past the start of a chapter while Lumi was away, its line is skipped and only its name shows on the card.
- The tables in `docs/planets/OCHRE.md` were out of date before and still are.

**How it was tested**
- First run, together with ten other branches: `test_ochre_route` 20, `test_chapters` 25, `test_story_arc` 53, `test_planet_guidance` 18, `test_glim_guide` 71, `test_route_goals` 21 and `test_l10n` 11 tests, all passed.
- In that run two tests of the new `test_ochre_tale` failed. The mistake was in the test: its save did not hold the ids of the route, as every real save does, so the card started at the first step. Repaired. The new run is waiting.
- `test_planet_files` failed there on `robots_character.json`, a file of another branch in the same run.
- Checked with a small script: every line has all six languages, and every Japanese and Chinese character is already used in the game's own translations. `tools/words/check.py` was not run (no Python here).

**UNTESTED**
- The drawn game: how the lines look on the bar, and whether a long one stays long enough.
- A whole playthrough of Ochre, and a real save file from before this change.
- The translations: nobody who speaks these languages has read them.
- The exported game.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
