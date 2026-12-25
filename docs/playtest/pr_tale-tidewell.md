# Tidewell's story: WREN counts the lights, and seven lines are put right

Requested by Lucas (job C8: Tidewell's story in English, read from beginning to end).

State: the lead has merged this story into `team/update-one` (commit bbb0d5f90). Reviewed by a second helper; what is left here are six corrected translations on top (see "Review"). The tests on the newest commit have no result yet (see "Tests").

## What was wrong

- After the way to Rime opens (25% clean) WREN had one chapter line left until the sea was clean.
- Seven lines said something that is not so, or said the same thing twice:

| Where | Before | Now | Why |
|---|---|---|---|
| `story.json` hub_wake_8 | Wake the Ferry Crane so the raft can carry bales between islands. | Wake the Ferry Crane to get the old ferry dock working again. | No raft carries bales. |
| `story.json` finish 1 | Here comes the tide, Lumi. Nothing in it but water. | That was the tide, Lumi. Nothing in it but water. | He says it after the film of the tide. |
| `story.json` finish 3 | The harbour radio has stopped calling, Lumi. Someone came. | Forty-one lights, Lumi. As many as in Ruth's book. I counted twice. | The radio is answered before 25%; the count ends here. |
| `chapters.json` tw_terns | There are birds over Tern Rocks, Lumi. They circle and never land. | The terns keep circling over Tern Rocks. Their chicks are lost, Lumi. | There are nests and chicks on the rocks. |
| `chapters.json` tw_cannery | The old cannery is still running. Somebody has to turn it off. / The cannery is quiet, ... | The old cannery is still leaking. Somebody has to close the valves. / The valves are shut, ... | The job is six open valves, no machine runs. |
| `chapters.json` tw_outer | The outer islands are awake. | Pim's Hill, the ferry dock and the kelp beds are awake. | WREN's next line began with "The islands are awake" too. |
| `chapters.json` tw_under | A Dredger is lifting the seabed clean. | A Dredger is lifting the trash off the seabed. | Unclear English. |

## What is new

The evening count. Ruth's log book says forty-one lights, then nineteen, then one. WREN takes over Ruth's
count: twelve lights at 25% clean, nineteen at 30%, thirty at 50%, forty at 75%, and the forty-first when
the sea is clean. Three new chapters (`tw_lamps`, `tw_green`, `tw_last_light`) start at the goals for 50%,
75% and 100%, and `tw_tide` has a new title and new lines. No new code: chapters could start at goals already.

The number is WREN's own count; nothing in the world is counted. Streets do light their lamps as they are cleaned.

## Files

- `data/planets/tidewell/chapters.json`, `data/planets/tidewell/story.json`
- `tools/words/new/playtest-tale-tidewell.json`: 18 texts in six languages. A script checked that none is empty
  and that every Japanese and Chinese character is one the game's texts use already (before the review's
  corrections). `tools/words/check.py` was not run (no Python here).
- `tests/test_tale_tidewell.gd` (new)

The `*_words.gd` files were read too; nothing in them needed a change.

## Review

Reviewed by a second helper, by reading. Every changed line was checked against the route, the bases, the finds
and the code that speaks it. The English and the test stayed as they were.

Changed by the review: six translations that used another name than the rest of the game.

- Chinese (3 texts): Pim is 皮姆 in every other text, so also here.
- French: the Ferry Crane is "Grue du ferry", as on the map. Portuguese: the old ferry dock has its usual name.
- Japanese: the title of the evening count says "every evening" with the same word as Ruth's log.

The old versions are in `locale/` already, so the corrections stand twice: in the words file of this branch and in
`tools/words/polish/tale-tidewell.json` (new), which puts them in with the next run of the word script.

Also checked: the chapter lines need no `"radio": true`; the new chapters stand at the end, so an old save stays in
its chapter and a load says nothing late; no line gives the ending away; WREN is "he". Read again after the merge
with the new order of the bases and the mail: every line of this branch is still true where it is said now.

## Tests

- First run, before the review, together with ten other helpers' branches: 104 tests, 4 failed. Passed:
  `test_tale_tidewell` (6, new), `test_tidewell_story` (13), `test_chapters` (25), `test_planet_guidance` (18),
  `test_tidewell_mail` (14), `test_tidewell_old_saves` (9), `test_l10n` (11).
- The 4 failures are all in one test of `test_planet_files`. It met `anvil/robots_character.json`, a file of the branch
  `team/playtest-robot-character`, which was in the same run. This branch never touched that file.
- Asked for again after the review and the merge with the newest `team/update-one`, no result yet: the same tests.

## UNTESTED

- Not seen in the running game. The timing of the lines beside other messages at 50% and 75% was not watched.
- The translations were written by Claude and not read by a native speaker.
- The six corrected translations show only after the word script has run again.
- Marks that a player's crews pass while Lumi is on another planet are told quietly: those lines are not heard.

## Found, not changed (other files)

- 60 of the 71 lines WREN has in Tidewell's `route.json` are never heard: once Juno is along, `story/objectives.gd`
  (line 3669) lets WREN speak only at steps with `"radio": true`. Found by reading and counting, not by a test.
- `story.json` "leave" repeats what WREN says at 25% ("I found something in the logs"). It must stay equal to
  `data/story_arc.json`, so both have to change together.
- `planet.json`, hint of the ferry dock: the same promise of a raft that carries bales.
- `route.json`, the writers' note in line 2, still calls WREN "she". Players never see it.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
