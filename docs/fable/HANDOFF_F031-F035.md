# Handoff: Fable queue group 4, F031 to F035 (routing and dynamic obstacles)

Branch `fable/verdance-F031-c8b2c218`, base `codex/planet-one` c8b2c218. Pushed, no PR, nothing
merged. One report per ID in this folder. F036 to F040 belong to another worker.

| ID | Commit | In play now | Waiting on another group's file |
| --- | --- | --- | --- |
| F031 | 2ff2016f | `sphere_obstacles.gd`: a machine still rising from the ground counts as an obstacle (telescope built in play) | Footprint planner `systems/fable/f031/footprint_route.gd` not wired in; diff for `sphere_crew.gd` in F031.md |
| F032 | 0b47d1f1 | `bellford_route.gd`: `crosses()`, `distance_m()`, `bank_of()` for land past the bank lists | One line in `sphere_crew.gd` `route()`: `crossing.east.has(to)` becomes `crossing.bank_of(to) == 1` |
| F033 | 5ea49241 | nothing | Obstacle ledger `systems/fable/f033/obstacle_ledger.gd`; `set_obstacles` diff in F033.md |
| F034 | 0dd73e11 | nothing | Safe exit `systems/fable/f034/safe_exit.gd` to replace `_free_spot`; diff in F034.md |
| F035 | this commit | nothing (new points are never a goal yet) | One line in `sphere_crew.gd` `_go()`: `crossing.lanes[...]` becomes `crossing.road(...)` |

Order to integrate: F031 obstacle fix is already live on the branch. Then the two one-line
changes (F032, F035), each checked against the bridge tests. Then F034, F033, and the F031
planner, which are larger.

Checks: each `tests/test_fable_03N.gd` passes, with the neighbouring crew and bridge tests listed
in each report. Never run on this branch: the full suite and `tools/check_exit.sh`.
`tests/test_street_shading.gd` fails 1 of 27 on the base too.

Open findings for the owners of robot steering: bodies of opposing robots pass through each
other on open ground (F035), robots cut corners into footprints (F031), and a lone `SphereBot`
can orbit a waypoint (F035).

Tools: live yard probe `tools/fable/f031/run_probe.gd` (command in F031.md).
