# Handoff | F151 to F155 (15 Dec 2026)

Branch `fable/verdance-F151-e263ed9`, base `codex/planet-one` e263ed9a. New files only, one
commit per ID. No PR, nothing merged. Each `docs/fable/F15N.md` has the method, numbers and
command.

| ID | Commit | Result | For Codex |
| --- | --- | --- | --- |
| F151 | 4ed5c495 | 280 old saves: migrating twice changes nothing | none |
| F152 | 5598f66e | 82 stop points in the new-pilot reset, 0 overwrites | optional: a cut-off first save shows the profile as unreadable |
| F153 | e4062fa8 | missed "Area clean!" after Continue, reduced to paint alone | superseded, Codex fixed it in 44b77337 |
| F154 | 78a21223 | shared robot names: no cloned pay; a working robot can lose its junk ring | optional two-line key change in sphere_crew.gd; names repeat off Verdance |
| F155 | 547a990e | 22 storage-fault runs, checkpoint always whole | none |

Run one: `godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_fable_15N.gd -gexit`
(set `F15N_REPORT=1` for the tables). Not run on this branch: the full suite and
`tools/check_planet_one.sh`.

Things a later change can break: `tests/test_fable_152.gd` pins the text of four functions
(`reset_all`, `_fresh_profile`, `write_dict`, `delete_save`) and fails when they change, on
purpose. `tests/test_fable_153.gd` expects the old area-cue behaviour of e263ed9a.
