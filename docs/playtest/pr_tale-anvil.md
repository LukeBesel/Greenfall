Requested by Lucas (job C10, Anvil's story in English)

State: the lead has merged this story into `team/update-one` (commit 31e44d691). Reviewed by a second helper; what is left here are three small corrections on top (see "Review").

## What was wrong

Read in the order a player meets it, with the code beside it:

- "Someone has to tell the counting robot" (end of chapter 3) was never kept. Nobody told him.
- At 20% he can rest and has gone outside, but at 50% he still "wants to stop counting".
- After the driver's book the player knows who counts. Two chapters still said "Someone".
- The engine has fresh tracks and oiled wheels, but its driver's book ended 300 years ago without a word about them.
- The potters' order put numbers on 300 pots "starting at 1", though numbered pots already stood in his 215 gardens.
- "Five metals from five planets": Ochre sends glass.
- "Water first, then barges" stood in front of a dry canal.
- The base that is asked to stop rolling steel was then asked to "roll one last clean strip".
- After the home light (about 20%) WREN had one story line, at 50%, until the planet was clean. The home light's own last word was never shown, because no chapter came after it.

## What changed

- `data/planets/anvil/chapters.json`: seven lines rewritten, and three short chapters after the home light: "The open door", "Names for flowers", "Lost in a garden". They start at goals that are already on the card (the first one, 50%, 80%). They pay nothing and change no price, step or order.
- `data/planets/anvil/story.json`: the line at 50%, the line at the Looping Tower, and the writer's notes on the counting robot (never shown).
- `planet/planets/anvil/nine_words.gd`: the driver's book, the potters' order, two lines of WREN.
- `tools/words/new/playtest-tale-anvil.json`: all six languages for the 22 changed or new texts.
- `tests/test_anvil_story.gd`: chapters may start at goals. It asks for at least 12 story chapters now, not exactly 12, so Night shift fits in. New: `tests/test_anvil_tale.gd`.

The lines in `light_words.gd` were read and left as they are. WREN is "he" now in the comments of the files above (Lucas's rule); no line a player reads called him "she".

## Review

Reviewed by a second helper, by reading: every changed line against the route, the bases, the letters, the finds and the code that speaks it. The English lines and the tests stayed as they were. Changed on top of the merged story:

- `data/planets/anvil/story.json`, the writer's notes on the counting robot (never shown): the flower names come on the way to 50%, before his last report, and he gets lost on the way to 80%. The note had both after it. And he is "he" in the note on Edwin's letter.
- `tools/words/polish/tale-anvil.json` (new): one Japanese line. WREN's made-up flower names were called a made-up story.

A matter of taste, not changed: at Blackglass Cut WREN still says "Someone up there has written that down" (`planet.json`), after the player has read whose numbers these are.

## Tested

Run headless on Windows, merged with ten other helpers' branches onto the newest `team/update-one`: 155 tests, 4 failed.

- Passed: `test_anvil_tale` (8, new), `test_anvil_story` (19), `test_anvil_engine_nine` (15), `test_anvil_home_light` (9), `test_chapters` (25), `test_planet_guidance` (18), `test_story_arc` (53).
- Failed: `test_planet_files`, 4 failures in one of its 8 tests. It met `robots_character.json` in the planet folders. That file comes from the branch `team/playtest-robot-character`, which was in the same run. This branch never touched it.
- That run tested commit `3d261e722`. After it, `test_anvil_tale` was changed to listen only for the chapters' own lines, and WREN became "he" in comments and one test message. No text of the game changed.
- Asked for again after the review and the merge with the newest `team/update-one`, no result yet: `test_planet_files`, `test_anvil_tale`, `test_anvil_story` and `test_anvil_home_light`.
- Not run: `test_anvil_tale` on the old version, where it has to fail.

## UNTESTED

- The drawn game: nobody has seen these chapters on the card or heard the lines in play. Nobody has played Anvil after base 16 by hand.
- The driver's book is the longest paper in the game. By counting letters it has as many lines as before. Nobody looked at it on the screen, least of all in German.
- The translations were not read by a native speaker. `tools/words/check.py` did not run (no Python here); a small script checked that no language is missing or empty.
- The last chapter's closing words ("Anvil is clean, and nobody is counting.") are not shown by the game today. No planet shows its last one.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
