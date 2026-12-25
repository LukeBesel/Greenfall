Requested by Lucas

# Rime's story: ten lines put right, and Juno hears something under the ice (C9)

State: not ready yet. The tests wait in the queue. Needs a review.

**What was wrong**
Read in the order a player meets it, some lines on Rime did not fit the rest:
- WREN's goodbye said "Not a lake yet, but it's coming". It is said on the last step, and Lantern Lake has been open since long before.
- On the bench by the lake WREN said "That is what a lake sounds like", hours before the film of the finished planet ends on the same sentence.
- "Every memo the mine sent went up this mast": the memos came from the head office on Anvil to the crews.
- "Get the mast up and I can read the rest" of the weather log: no such page comes. The readings come down with the weather balloons.
- Nobody said that the keeper of the glasshouse is the Tomas whose things Lumi finds.
- "I think I know ..." twice in chapters that nearly follow each other, and two chapter ends that only listed bases.
- Juno had no words of his own for the steps of Rime's card, only for the first visit to a base. He has them on Anvil and on two steps of Tidewell.

**What is new**
- Ten lines rewritten: six in `story.json`, four in `chapters.json`.
- A small thread of ten short lines for Juno, from the landing to the last step: first no sound at all, then a tick under the ice, then a drip, two drips, five drips, a lake, and at the end a whole moon that drips in time. Each line also names the job. Juno says it once on its step, and again when he is asked for the task. When the job costs more than Lumi has, he first says how to earn it, and his line comes after that.

**Where the lines are heard** (followed through the code, not heard in the game)
- Juno's ten lines, the four chapter lines, the goodbye, the line at half clean and the line on the bench by the lake all reach the voice.
- The other three of the ten rewritten lines (`hub_wake_2`, `hub_wake_8`, `hub_wake_11` in `story.json`) are the reasons under a "wake this base" step. A player will hardly ever see them: at that base the card shows the job there instead, and from another base it shows the way. It was the same before this change. They are put right all the same, so that nothing false stands there.

**What changed** (files)
- `data/planets/rime/story.json`, `data/planets/rime/chapters.json`
- `tools/words/new/playtest-tale-rime.json`: all twenty sentences in six languages. `locale/` is not touched.
- `tests/test_rime_tale_words.gd` (new, seven tests), `tests/test_rime_data.gd` (knows Juno's block, and looks for repeated lines in all of WREN's blocks).
- No code, no numbers, no steps, no saves changed.

**How it was tested**
- A small script compared both files with the version before: 20 new sentences, each with six translations, none left over. Every Japanese and Chinese character is already used in the game.
- Not run yet: `test_rime_tale_words`, `test_rime_data`, `test_rime_lake`, `test_rime_night`, `test_rime_tracks`, `test_rime_hall`, `test_rime_finish`, `test_story_arc`, `test_chapters`, `test_planet_guidance`, `test_away_objectives`, `test_glim_guide`, and the new test on the version without the change.

**UNTESTED**
- Nobody has heard these lines in the drawn game.
- The translations were not read by a native speaker, and `tools/words/check.py` was not run (no Python on this laptop).
- Until the words are merged, the twenty sentences show in English in the other languages.

**Seen while reading, not changed here** (other helpers own these files; found by reading, not by playing)
- `story/objectives.gd:3669`: once Juno is repaired, WREN speaks a step's line only when the step has `"radio": true`. Rime has none on 60 steps, so its lines about Marit, Inger, Tomas and the ferry crew are not spoken. Anvil has the mark on most steps. The repair is that mark in `data/planets/rime/route.json`, on every step after `tower`.
- `data/planets/rime/visions.json:10`: WREN says "So that is what a lake sounds like. I had always wondered." But WREN knew lakes, and this comes before the lake chapter.
- `data/planets/rime/planet.json:241`: the weather paper of year 17 has a second shaft. The Borehole's own papers put it after year 30.
- `data/planets/rime/route.json:265`: "look at the heat bill", and there is no bill to look at.
- `data/planets/rime/planet.json:235`: the arrival title at Relay Ridge still says "passed on every memo the mine sent". The memos there were sent to the mine by the head office.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
