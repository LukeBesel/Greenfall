# Are WREN's lines on the planets' routes heard?

State: tests asked for, no result yet. Needs a review.

Requested by Lucas (job wren-heard: a reviewer counted 60 of WREN's 71 lines on Tidewell's route without
`"radio": true` and took them for never heard).

## The answer

The finding was true when it was written. The lead had repaired most of it before this branch began.

- `story/objectives.gd:3709` (`_narrate`): once Juno is repaired, a step without `"radio": true` is only marked as
  told (`_mark_narrated`), and WREN says nothing. Only `tower2`, `shuttle` and `hub_fly_2` pass without the mark.
- Juno's repair travels with him to every planet (`systems/locker_items.gd:85`), so this holds from Ochre on.
- The line is not shown anywhere else. The card shows the step's `text` and `desc` (`story/objectives.gd:1537`,
  `texts`), never its `lines`. It is not kept for later either: the step counts as told.
- Juno speaks at a planet's step only if `story.json` has words for it under `juno`
  (`systems/glim/glim_guide.gd:723`, `_planet_line`). Otherwise his line would be the card's title, and
  `_automatic_task` drops a line that only repeats the title. So nobody speaks.
- Of a step with two lines only the first is spoken (`story/objectives.gd:3728`).

Commit `4ad659163` (the lead, 25 December, "131 steps had no mark for it") set the marks. It is part of
`985cdf24c`, where this branch started. Steps with a line, counted in the files:

| Planet | With a line | Unmarked before `4ad659163` | Unmarked now | Of these after the tower, said by nobody |
|---|---|---|---|---|
| Ochre | 44, now 48 | 42 | 11 | 0 |
| Tidewell | 71 | 60 | 10 | **8** |
| Rime | 60, now 63 | 60 | 10 | 0 |
| Anvil | 36 | 2 | 2 | 0 |

Verdance has 20 lines in `data/objectives.json`. Five come before the tower, six are WREN's, five are Juno's,
three are replaced by Juno's own words, and one (`hex`) is left out on purpose, says the code.

Was the field left out on purpose? For the practical steps, yes: the comment above `story/objectives.gd:3709`
says that Juno handles them once he is repaired. Ochre, Rime and Anvil have his words for those steps.
Tidewell had them only for the two steps up to the tower.

## What was still lost, and what changed

- **Tidewell, eight practical steps were silent** (`tw_dredger`, `tw_haulbug`, `tw_base3`, `tw_crew10`,
  `tw_dredger_3`, `tw_base4`, `tw_crew15`, `tw_dredger_4`). Juno says them now, as on the other planets. Five are the
  written lines. Three were in WREN's voice ("I do not mind") and have new words for Juno.
- **Tidewell, two mangrove islets**: the second lines of `tw_grove_3` and `tw_grove_5` (new today: the roots clear
  the next hex) were never spoken. Juno says them after WREN's first line.
- **Verdance, one line was said twice**: at "Clean 20 hexes" WREN and then Juno said the same sentence
  ("Twenty hexes next..."). Found by reading. Juno now leaves a step with the mark to WREN.
- The ferry dock's hint no longer promises a raft that carries bales.

No mark was set or taken away: WREN speaks neither more nor less on the later planets.
Juno's guide already waits for WREN, a quiet bar, films and races, says each step once a save, and only the
step on the card, so an old save gets no flood of old lines.

## Files

- Outside this job's own files, one line: `systems/glim/glim_guide.gd:714`.
- `data/planets/tidewell/story.json` (`juno` and the note), `data/planets/tidewell/planet.json` (one hint).
- `tests/test_route_lines_heard.gd` (new). `tests/test_tale_tidewell.gd` also reads this branch's words file.
- `tools/words/new/playtest-wren-heard.json`: four texts in six languages. `docs/NEW_PLANET.md`: the rule in one entry.

## Written, but not spoken

- The route's lines at `ochre_depot`, at `tower` on Ochre, Tidewell and Rime, at Rime's `rime_camp` and its eight
  other unmarked steps, and at Anvil's `anvil_base2` and `anvil_cutter`: Juno has other words there.
- Tidewell's `tw_crew10`, `tw_base4` and `tw_dredger_4` in `route.json`: replaced by Juno's words.
- The `lines` of Tidewell's six goals after the story: no code reads a goal's `lines`.

## Left open

- `data/planets/tidewell/route.json:2`, the note still says "she is silent on a new planet". It should be "he".
  Not changed: another helper works in that file, and this job was told to touch only the marks there.
- WREN now has a line on 61 of Tidewell's 71 own steps (Ochre 37 of 48, Rime 53 of 63, Anvil 34 of 39). The job
  asked for about one in three. The lead set these marks on purpose, so none was taken away.
- Two of WREN's step lines can follow each other within a minute when a step is short. Nothing in
  `story/objectives.gd` keeps a distance between them.

## Tests

Asked for, no result yet: `test_route_lines_heard`, `test_story_lines_are_heard`, `test_tale_tidewell`,
`test_tidewell_story`, `test_planet_tidewell`, `test_route_goals`, `test_ochre_tale`, `test_glim_guide`.
`test_route_lines_heard` is also asked for on the version before the repair, where it must fail.

A script checked the data by the same rule: after the tower every written line has a speaker on all four planets,
and all Japanese and Chinese characters of the new texts are in the game already.

## UNTESTED

- Nothing was run in Godot yet, and nothing was seen or heard in the running game.
- The translations were written by Claude and not read by a native speaker. They show only after they are joined
  into `locale/`.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
