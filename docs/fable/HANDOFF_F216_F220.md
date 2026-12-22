# Handoff F216-F220 · 22 Dec 2026

Branch `fable/verdance-F216-4f5366d`, base `codex/planet-one` 4f5366d2. New files only, no PR,
nothing merged.

| ID | State | Result |
|---|---|---|
| F216 | done, 3a37472 | After the bridge repair river loads land on the far bank: one Haul Bug delivers 54 loads in 30 min instead of 76. The prototype restores 76. Diff in F216.md |
| F217 | done | Old loads starve after a recall and the pile is unbounded with too few drivers. Two small rules measured. Diff in F217.md |
| F218 | not started | nearest drop against batched delivery, bridge closed |
| F219 | not started | stream-out at each phase of a boat-to-hauler handoff |
| F220 | not started | painted area straddling the water |

Stopped because the usage limit cut the work on 15 Dec, and by 22 Dec the plan had changed: the
Planet 1 lead owns the code and merging on `team/lead`.

For the lead, in order of value: F216's drop-point change, then F217's "full boat waits" or F042's
overflow. Neither has been tested on `team/lead`.

To resume: `tools/fable/f216/wend_fixture.gd` builds the real river, bridge and crew.
`f216/river_run.gd` and `f217/bank_lab.gd` run boats and drivers on it. Do not commit `.uid` files.
