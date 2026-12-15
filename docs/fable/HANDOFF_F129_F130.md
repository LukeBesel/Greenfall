# Handoff: F129 and F130 (travel and recovery)

Branch `fable/verdance-F129-44b7733`, base codex/planet-one `44b7733`. New files only, no PR,
nothing merged. Split off the F126 group (F126 to F128 are on `fable/verdance-F126-e263ed9`).

| ID | Result | Evidence | Integration |
|---|---|---|---|
| F129 | No defect. Landing, objective and crew sale in one frame, 8 orderings, each then loaded with Continue from the save as it stood on disk | `tools/fable/f129/run_all.sh`: 0 failed checks in 8 cases and 8 resumes | None |
| F130 | No drift in upgrades, bases, robots, zones or exploration over 4 real round trips to Ochre | `tools/fable/f130/trip_probe.gd`: 0 failed checks; `tests/test_fable_130.gd` 5 tests, 26 asserts | Apply the 3-line `RemoteProgress.arrive` change in F130.md (approved) |

Decided by Lucas 15 Dec 22:53Z: short stays add up. Today stays away under 120 s pay the home
crews nothing and the seconds are dropped (eight stays of 110 s pay 0 s, one of 880 s pays
880 s). Codex: apply the 3-line change in `RemoteProgress.arrive`, text in docs/fable/F130.md.

Notes for Codex are in docs/fable/F130.md (two counters that rise on every trip,
`planet_flights` counted only on the destination, campaign Parts showing at home).

Commands (Godot 4.7.2, project imported):

    GODOT=/path/to/godot tools/fable/f129/run_all.sh /tmp/f129_out 4
    XDG_DATA_HOME=$(mktemp -d) godot --headless --path . -s tools/fable/f130/trip_probe.gd -- --fresh --orbit --no-intro --hop-skip --save-dir=f130 --f130-out=/tmp/trips.json
    godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_fable_130.gd -gexit

Not run: the full `tools/run_tests.sh`. Both probes use a throwaway data folder and never a
player's saves.
