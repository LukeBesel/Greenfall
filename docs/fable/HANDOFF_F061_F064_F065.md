# Handoff: F061, F064, F065 (thread "Work Fable queue from F036")

15 Dec 2026. Branch `fable/verdance-F061-aca173e`, base `codex/planet-one` aca173e. New files only,
no game file changed, nothing merged, no PR. Reports: `docs/fable/F061.md`, `F064.md`, `F065.md`.
This thread's earlier work (F036 to F040) is on `fable/verdance-F036-96cf7d7`, see
`docs/fable/HANDOFF_F036-F040.md` there.

| ID | Commit | Result | Waiting on Codex |
|---|---|---|---|
| F061 | f83c701, e9793da | No deadlock from the crash to Garden Row. Fault on older saves: a main-line-order save on "Build the shuttle" can build the rocket before the Windpump. Garden Row measured on the home side of the Wend. | `PlansGuard.apply(self)` after `_uncount_grant()` in `Objectives._ready`; 3 asserts marked PENDING INTEGRATION flip then. |
| F064 | a5ffb2d | The card's order for the first six bases cannot be shortened (0 returns, 4 flights, 2,884 m on foot). Home-bench-only would cost 3 returns and 210 s of recharge. | Nothing. |
| F065 | 97c5a22 | One-answer module for the card, Bot Bay invitations and timed discoveries; 3,401 plays replayed, every interruption recovers. | Optional: count Juno's return invitation on the play clock (a menu uses it up today). Optional: use the module as the one place that answers. |

F061 exists twice: `fable/verdance-F061-702069b` (thread "Work Fable queue from F001") has files of
the same names under `f061` with different content. Do not merge both; pick per file. That branch
reads Garden Row as east of the Wend from a plain river carve; the game's own placement puts it on
the home side (`tools/fable/f061/ground_probe.gd`).

## Commands

```
export XDG_DATA_HOME=/tmp/gfdata
godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_fable_061.gd -gexit   # 7/7, 4,008 asserts, 85 s
godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_fable_064.gd -gexit   # 9/9, 334 asserts, 6 s
godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_fable_065.gd -gexit   # 7/7, 86 asserts, 24 s
```
`F061_WIDE=1`, `F064_WIDE=1`, `F065_WIDE=1` print the tables (F064 also runs three more seeds).

## Not done

- The full suite and any rendered check were never run on this branch.
- F065 was not run against the live GlimGuide or Bot Bay screen.
- F064 does not simulate money.
