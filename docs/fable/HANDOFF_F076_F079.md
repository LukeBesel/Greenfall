# Handoff: F076 to F079 (group 8, second half)

Branch `fable/verdance-F076-94988c8`, base codex/planet-one 94988c8. Branch only.
F080 was done by another worker (fable/verdance-F080-e394df9) and is not here.
Nothing is wired into the game: every note ends with the diff it proposes.

| ID | Result | Needs from Codex |
|---|---|---|
| F076 | Wallet, crew, upgrades and flags do not cross save profiles. One leak: queued "new look" cards play in the next profile's game. | Two one-line calls to `f076/profile_reset.gd` in `SaveManager.set_profile` and `CradleMode.reset_all`. |
| F077 | Finishing a painted area pays and reassigns once across a save. The "Area clean!" notice is lost if the save falls in the second after the last hex. | One line in `SphereCrew.to_dict` (`prune_zones()`), or call `f077/section_close.gd` before saving. |
| F078 | No defect in a long absence. Unbuilt-base crews work and are paid; away work covers 807 hexes where a live crew reaches 1,055. | A decision only if "no base, no work" is wanted. |
| F079 | Crew cost is bounded: 2 to 3 ms four times a second at the 98-robot limit. Idle robots at finished bases cost as much as working ones. | Optional: `f079/idle_gate.gd` in the far loop (0.5 ms instead of 2.1 ms on a finished planet). |

Reusable: `systems/fable/f076/state_scan.gd` (all autoload and static state as
comparable text), `tools/fable/f076/slot_swap.gd` (the real game on several profiles
in one test, about 8 s a build; the other three harnesses extend it).

Run all four: `godot --headless --path . -s addons/gut/gut_cmdln.gd
-gtest=res://tests/test_fable_076.gd,res://tests/test_fable_077.gd,res://tests/test_fable_078.gd,res://tests/test_fable_079.gd -gexit`
The full `tools/run_tests.sh` was not run.
