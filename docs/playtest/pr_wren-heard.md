# Are WREN's lines on the planets' routes heard?

State: the first answer, work goes on. No test has run yet.

Requested by Lucas (job wren-heard: a reviewer counted 60 of WREN's 71 lines on Tidewell's route without
`"radio": true` and took them for never heard).

## The answer

The finding was true when it was written, and it was repaired before this branch began.

- `story/objectives.gd:3709` (`_narrate`): once Juno is repaired, a step without `"radio": true` is only marked as
  told (`_mark_narrated`), and WREN says nothing. Only `tower2`, `shuttle` and `hub_fly_2` pass without the mark.
- The line is not shown anywhere else. The card shows the step's `text` and `desc` (`story/objectives.gd:1537`,
  `texts`), never its `lines`. It is not kept for later either: the step counts as told.
- Juno speaks a line of a planet's step only if `story.json` has one for it under `juno`
  (`systems/glim/glim_guide.gd`, `_planet_line`). Otherwise he reads the step's title (`task_cue`).

Commit `4ad659163` (the lead, 25 December, "131 steps had no mark for it") set the marks. It is part of
`985cdf24c`, where this branch started. Steps with a line, counted in the files:

| Planet | With a line | Unmarked before `4ad659163` | Unmarked now |
|---|---|---|---|
| Ochre | 44, now 48 | 42 | 11 |
| Tidewell | 71 | 60 | 10 |
| Rime | 60, now 63 | 60 | 10 |
| Anvil | 36 | 2 | 2 |

🤖 Generated with [Claude Code](https://claude.com/claude-code)
