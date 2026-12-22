# Handoff · F211 to F215 (restoration continuity)

Branch fable/verdance-F211-4f5366d, base codex/planet-one 4f5366d2. New files only. No PR.
Stopped 15 Dec 2026 at the usage limit. Handoff written 22 Dec.

- F211 done: permanent landmarks vanished after Continue. team/lead at 5f9b9e02 no longer has
  the "only while dirty" exit in `SphereField._roll_landmark`. Its behaviour was read there,
  not tested. Run tests/test_fable_211.gd on that branch: its pending test should turn green.
- F212 done, NOT in team/lead at 5f9b9e02: `area_share` is still used unchanged, so a cleaned
  shore patch of 7 to 13 hexes can still get deer, foxes and bees. Diff in docs/fable/F212.md.
- F213 done: no false completion from rounding. Nothing to apply.
- F214, F215: finished by another worker on fable/verdance-F214-a01aff73 (0abd2af).
  Do not merge both branches' F214.md and F215.md; keep that branch's versions.

Run: `godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_fable_211.gd,res://tests/test_fable_212.gd,res://tests/test_fable_213.gd -gexit`
The full tools/run_tests.sh was not run.
