Requested by Lucas

# Ochre's story in English (job C7): every line is heard once, and OH-7 starts a new log

Reviewed by a second helper. Not READY: the tests of this state are asked for with no result yet, and nobody has looked at it in the drawn game.

**What was wrong**
- As soon as Juno is repaired, WREN leaves a route step to him, unless the step has `"radio": true`. Ochre had that on 2 steps only, so the player never heard Sam's notes on the lamp line or the story of the last order. `team/update-one` has since given the mark to 31 more steps of Ochre (4ad659163). The ten steps without it after the landing (the tower, the depot's levels, the robots) still had nobody to say their line.
- From 20% to 100% clean the story had one single line.
- Three lines did not fit the rest:
  - "Then a lizard moved in": Sam's note says the lizard was there all along.
  - "You heard it before I did": WREN tells of the call first, two chapters earlier.
  - Sam "ate his lunch" where he left his goggles, but his lunch tin lies at the depot.
- Five lines were dull or said again what the card says.

**What is new**
- Juno tells the ten steps that WREN leaves to him, once each. Nine of these lines were written long ago, one comes from Anvil. All are translated already.
- Three new chapters after the story, at 60%, 80% and 90%: "A new log", "Deep ground", "The last of the dust". OH-7 writes again, without an order. WREN reads from it as each chapter starts, and the notice at its end has one more page.
- Eight old lines rewritten. No new characters, nothing on a clock, no numbers changed.

**What changed**
- `data/planets/ochre/story.json`: `juno` is new; `half`, `leave` and the reasons of `hub_wake_4`, `hub_wake_5`, `hub_wake_8` are rewritten.
- `data/planets/ochre/chapters.json`: three chapters added at the end, one line rewritten, and "Ochre is clean" moved to the new last chapter. No id was renamed.
- `data/planets/ochre/route.json`: only the words of two lines, `ochre_sam_3` and `ochre_road_slag`. The same two rows in `docs/planets/OCHRE.md`.
- `tools/words/new/playtest-tale-ochre.json`: 17 lines in six languages. `locale/` is not touched.
- `tests/test_ochre_tale.gd`: new.
- `tests/test_ochre_route.gd`: outside the job's files, one line. It allowed 11 chapters at most, now 14.
- `systems/glim/glim_guide.gd` (`task_again`): outside the job's files, found in the review. Who asks Juno for the way must hear the job, not a line that tells something. On a step with a line of Juno's own he now reads the instruction on the card, and his own line still comes by itself, once. This also holds on Tidewell, Rime and Anvil. Steps of a base (fly there, wake it) are as before.

**What the review changed**
- Merged with `team/update-one` b394755c1. There WREN says 28 of the lines that this branch had given to Juno, so the player would have heard them from both. Juno's copies are gone, and the two that were better than the route's went into `route.json`.
- `task_again`, see above.
- The tests: each step's line is told by one of the two and never by both; a save from before the new log at 55%, 75% and 85%.

**Good to know for the merge**
- Whoever sets `"radio": true` on another step of Ochre must take its line out of `juno`, or the player hears it twice. The new test says so.
- A save from before keeps its place, and nothing comes out of order or twice (read in the code, not run). But **a page of the new log can be skipped for good**, and WREN's line with it:
  - An old save that stands past 60%, 80% or 90%: the load marks the chapters it is past as seen, as with every chapter.
  - A new game too. Once the way to Tidewell is open the card shows that flight, so these chapters come on a later visit to Ochre. What the crews have cleaned by then is paid quietly, and a chapter that starts among those goals gets its name on the card but no line.
  - The cause is in `story/objectives.gd`, which is not this job's file: `_catch_up` and `_fold_front` pass goals without `_chapter_turn`, and `_chapter_turn` makes only the last chapter due. The later pages make sense without the earlier ones. A cure would be to keep the pages that are owed and tell them in order.
- "Ochre is clean. The spring runs across the pit." is the last chapter's closing line. No chapter follows, so nobody sees it. That was so before.

**How it was tested**
- First run, before the merge and together with ten other branches: `test_ochre_route` 20, `test_chapters` 25, `test_story_arc` 53, `test_planet_guidance` 18, `test_glim_guide` 71, `test_route_goals` 21 and `test_l10n` 11 tests, all passed.
- In that run two tests of the new `test_ochre_tale` failed. The mistake was in the test: its save did not hold the ids of the route, as every real save does. Repaired, not run since.
- `test_planet_files` failed there on `robots_character.json`, a file of another branch in the same run.
- This state: tests asked for, no result yet.
- Checked with a small script: every line of Ochre's story and chapters that a player reads has all six languages, and no step has a line from both speakers. `tools/words/check.py` was not run (no Python here).

**UNTESTED**
- The drawn game: how the lines look on the bar, and whether a long one stays long enough.
- A whole playthrough of Ochre, and a real save file from before this change.
- The translations: nobody who speaks these languages has read them.
- The exported game.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
