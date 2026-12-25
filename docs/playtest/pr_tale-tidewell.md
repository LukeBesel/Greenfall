# Tidewell's story: WREN counts the lights, and seven lines are put right

State: tests are still to run. Needs a review.

Requested by Lucas (job C8: Tidewell's story in English, read from beginning to end).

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
  and that every Japanese and Chinese character is one the game's texts use already. `tools/words/check.py` was
  not run (no Python here).
- `tests/test_tale_tidewell.gd` (new)

The `*_words.gd` files were read too; nothing in them needed a change.

## Tests

Not run yet.

## UNTESTED

- Not seen in the running game. The timing of the lines beside other messages at 50% and 75% was not watched.
- The translations were written by Claude and not read by a native speaker.
- The new lines show in the other languages only after the translations are joined into `locale/`.
- Marks that a player's crews pass while Lumi is on another planet are told quietly: those lines are not heard.

## Found, not changed (other files)

- 60 of the 71 lines WREN has in Tidewell's `route.json` are never heard: once Juno is along, `story/objectives.gd`
  (line 3669) lets WREN speak only at steps with `"radio": true`. Found by reading and counting, not by a test.
- `story.json` "leave" repeats what WREN says at 25% ("I found something in the logs"). It must stay equal to
  `data/story_arc.json`, so both have to change together.
- `planet.json`, hint of the ferry dock: the same promise of a raft that carries bales.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
