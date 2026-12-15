# Handoff | F036 to F040 (group 4, second half)

Branch fable/verdance-F036-96cf7d7, base codex/planet-one 96cf7d7. All five IDs are done.
Nothing here is merged; three items wait on files this group does not own.

| ID | outcome | production change | waits on |
|---|---|---|---|
| F036 | fault found and fixed | `BellfordRoute.cut_off` (bellford_route.gd, live, unused) | 3-line call in `SphereCrew._find_job` (F036.md) |
| F037 | no defect, audit kept | none | nothing |
| F038 | no defect, search kept | none | nothing |
| F039 | fault found, fix proposed | none | `SphereCrew._pocket_of` join (F039.md) |
| F040 | measured, tuning proposed | none | `PULL_CLEAR_M` / `PASS_M` choice (F040.md) |

Overrides that stand in for the pending diffs, used only by tests; delete each when its diff
lands and point its tests at `SphereCrew`:
`systems/fable/f036/guarded_crew.gd`, `systems/fable/f039/joined_pockets_crew.gd`.

Run everything (about 5 minutes):

```
for t in 036 037 038 039 040; do godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_fable_$t.gd -gexit; done
```

Last run on this branch: 036 6/6, 037 2/2, 038 3/3, 039 4/4, 040 5/5. Neighbours after the one
production edit: test_bellford_crew 29/29, test_haul_bridge_load 19/19, test_bellford 12/12,
test_wend_outpost 4/4, test_route_goals 21/21. Not run: the full suite, `tools/check_exit.sh`.

Open questions for Lucas or Codex:
1. A robot a save left on the east bank with the bridge down now waits for the repair. Should
   it be brought home on load instead?
2. The two banks join by about 3.3 km of dry land round the river's end. Is the bridge meant
   to be the only way over for Lumi?
3. F040: raise the route margin to 2.0 m (A), or shorten the early turn to 2.5 m and use 1.6 m (B)?

Shared pieces worth reusing: `systems/fable/f036/bank_fixture.gd` (the real Bellford on any
planet seed, plus a crew factory that takes a SphereCrew subclass).
