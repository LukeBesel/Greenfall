# Handoff: F159 and F160 (thread "Work Fable queue from F036")

15 Dec 2026. Branch `fable/verdance-F159-44b7733`, base `codex/planet-one` 44b7733. New files only,
nothing merged, no PR. Reports: `docs/fable/F159.md`, `docs/fable/F160.md`.

| ID | Commit | Result | Waiting on Codex |
|---|---|---|---|
| F159 | db8b92d | 64 tiles + 16 parts + 4 projects in one frame: 24 to 32 ms straight, 16 to 18 ms with listeners deferred under a 4 ms budget. Same order, same end state. | Nothing proposed. Optional hook described in the report. |
| F160 | b602d8c | Direct player reaches 15% in 222 min median with all four delays (inside 3.5 to 5 h in every seed). Manual build waits are the largest of the four (+4.6 min). Cubes for Base level 4 are the largest wait. | Nothing. One real-game measurement suggested: Parts from scooping drops. |

## Commands

```
export XDG_DATA_HOME=/tmp/gfdata
godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_fable_159.gd -gexit   # 7/7, 67 asserts
godot --headless --path . res://tools/fable/f159/same_frame.tscn -- --fresh --orbit --no-intro --no-steam --save-dir=NEW [--f159-gate] [--f159-budget=1000]
godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_fable_160.gd -gexit   # 2/2, 18 asserts, 42 s
python3 tools/fable/f160/combined.py --seeds 200 --check                                           # 2 min 50 s
```

## Not done

- The full suite was never run on this branch. No rendered or Mac timing.
- F159: a base wake was not used as the activation; near-Lumi tiles were not rerun (see F093).
- F160: the build wait lateness (90 s, 15% missed) is an assumption, not a measurement.

This thread's other branches: `fable/verdance-F061-aca173e` (F061, F064, F065) and
`fable/verdance-F036-96cf7d7` (F036 to F040), each with its own handoff file.
