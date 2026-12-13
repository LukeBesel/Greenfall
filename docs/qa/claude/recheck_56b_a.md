# Recheck of hand-off faults 1-7 on 56b6e46e (part a)

Issue #98, the recheck that Lucas asked for on 13 Dec. The comparison build is `56b6e46e`. The fault list is the
hand-off comment (issuecomment-7666959783), faults 1-7. Each fault's own failing test or probe was
copied from its `ext/claude-check-verdance-*` branch into a detached worktree at 56b6e46e. No production files were changed.
Everything ran headless. Each fault also has the c11b84d9 number from its branch for comparison.

## Result

| # | Fault | 56b6e46e | Measured on 56b (c11b84d9 in brackets) |
|---|---|---|---|
| 1 | Parked rocket not in the robots' map; Haul Bug drives through its hull | **STILL** | GUT: 84 steps (1.4 s) inside the ship's solid, closest 0.63 m from the pad centre (same: 84, 0.63). In play at Bus Depot asleep: no crew circle within 4 m of the pad centre; the Haul Bug's legs pass 0.67-1.30 m from the pad centre on 7 of 8 legs (c11: 0.20-1.49 m). The ship's hull reaches 0.9-2.2 m from the centre. The crew's obstacle keys are still only `site%d`, `faryard%d` and the new `fabricator`, so nothing adds the ship. |
| 2 | Home yard: Signal Tower, Locker, Bot Bay walls and pod not in the robots' map | **STILL** | `--chk-cross` probe, home live: map keys `["site0"]`, 0/1 circles for all 5 solids. A Haul Bug drove through the Signal Tower (7 frames, deepest 0.52), the Bay's back wall (5 frames, 0.55), a Bay side (1 frame, 0.06) and the landing pod (14 frames, 0.25). c11: 9/0.35, 6/0.67, 8/0.13. Control Workbench: 0 frames (same). |
| 3 | A far Workbench / Locker bought in play is not in the robots' map until a load | **STILL** | GUT gantry_works_live: bench and locker 0 circles in `faryard7` after the rise; the control (map made again) passes. GUT garden_row_live: the last machine bought (Locker) is not covered (1 circle in `faryard9`). `FarYard.build` still calls `_block` while the model is at scale y 0.05. Same as c11. |
| 4 | Haul Bug cuts through the Fairground far-yard Bot Bay | **STILL** | GUT: deepest 0.49 r (same as c11). In play, Fairground asleep, lane 110 s: 2 of 2 trips to the bales east of the yard went through the Bay, at 0.53 r (t 66.0) and 0.49 r (t 95.5), inside the `BayBack` collider (c11: 0.49-0.61 r, 3/3 trips). `SphereSwarm` is unchanged. |
| 5 | Level-4+ planter 0.18 m from every far Bot Bay E point | **FIXED** | GUT crane_court_restored: 0 dressing solids on a machine E point in 8 level-5 towns (c11: 8 of 8). In play, Crane Court restored at level 5: Bot Bay E is open ground, `why=''` (c11: 'solid', 1.5 m off). The cause is fixed: `_build_planters` moves the two front planters to x ±3.8 on far kit yards. |
| 6 | Billboard leg 1.1 m from Crane Court's console | **FIXED** | GUT crane_court_sleeping: 0 of 160 towns (c11: 33 of 160). In play, Crane Court asleep: no 0.8x6x0.8 leg collider and no mesh between the eye and Lumi (c11: a leg on the head-to-eye line). The cause is fixed: `_build_billboard` now skips the whole billboard when a leg lands in `landmark_clearance`. The billboard is gone from those towns; it is not moved. |
| 7a | Tank Hill bus shelter roof the camera rests on | **FIXED** | GUT tank_hill_live: 0 of 105 shelters without a roof solid (c11: 105 of 105). `_bus_stop` now adds the roof as a PROP collider. In play, Tank Hill live: nothing is drawn between the eye and Lumi. That run is not the same pose: the probe stood Lumi 4.5 m from the E point (c11: 1.5 m). See "New" below. |
| 7b | Stack Works car wreck on the console | **FIXED** | The branch's GUT test still fails (19 hits in 120 towns; c11: 22). That test builds the furniture before the dressing, which was c11's order. 56b builds a far town's dressing first and calls `furniture.reserve_landmark(dressing.landmark_clearance)`. The same test in 56b's order (`tests/test_claude_recheck56b_stack_works_order.gd`) finds 0 in 120 towns. In play, Stack Works restored: no furniture rect at the console's E point (c11: the wreck's rect `[P: (-15.64, -45.77), S: (1.78, 4.3)]`). |

## New on 56b (not in the hand-off list): kit-landmark consoles read as "building"

The 7b fix adds `dressing.landmark_clearance` to `VerdanceSite._extra_foot`
(verdance_site.gd:293). That is a 2.5 m square round the wake E point, plus the landmark's foot. The
square then goes into the globe's `YardKeepOut.add_world("town%d")` as a hard footprint
(verdance_site.gd:343-345, not soft), so `TargetReach.why_ground` returns `"building"` at the
console's own E point.
- Crane Court asleep: c11 `why=''`, open ground at the E point. 56b `why='building'`, open ground 4.5 m off.
- Crane Court restored and Stack Works restored: 'building', 4.5 m off. Tank Hill was already 'building' at c11 (base character foot), 1.5 m off; it is now 4.5 m off.
- In play the console still works from where Lumi stands. The real E at Tank Hill woke the base, and at Crane Court the asleep prompt showed 4.5 m out.
- `TargetReach.why`/`is_free` is read by the guide checks (`--clarity-strict` "reach"), hex leftovers and first_seed. One of those may now see the console as unreachable. This was not run (part b / integration may want `--target-reach` and `tools/check_guide.sh` on 56b).
- The cause is my reading of the code, matched by the numbers: 2.5 m clearance + 1.0 m `FOOT_GROW_M` + the probe's 1.5 m steps gives 4.5 m. A soft keep-out (`add_world(..., true)`) for the clearance would keep junk off without making a building. That is a guess, not tried.

## How it was run (worktree at 56b6e46e, `godot --headless --import --path .` first)
- GUT: `godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/<file>.gd -gexit` for each `tests/test_claude_check_*.gd` here (copied byte for byte from their branches) and `tests/test_claude_recheck56b_stack_works_order.gd` (the 7b test in 56b's build order).
- The probes are copied from their branches into `tools/claude/recheck56b_ra/<branch>/`. To run one, copy its two files into `tools/claude/` (the probe loads its steps script by that path):
  - home live (2): `check_probe.gd -- --fresh --orbit --no-intro --save-dir=ra56_home --chk-site=0 --chk-state=live --chk-cross --chk-lane=60 --time-scale=4`
  - Bus Depot asleep (1): `check_probe.gd -- --fresh --orbit --no-intro --hop-skip --save-dir=ra56_bd --chk-site=5 --chk-state=sleeping --chk-track`
  - Fairground asleep (4): `check_probe.gd -- --fresh --orbit --no-intro --hop-skip --save-dir=ra56_fg --chk-site=2 --chk-state=sleeping --chk-lane-only --chk-track --chk-lane=110`
  - Stack Works (7b): `check_vd_probe.gd -- --fresh --orbit --no-intro --orbit-hop=4 --hop-skip --check-state=save --save-dir=ra56_sw --time-scale=4`
  - Tank Hill (7a): `check_vd_probe.gd -- ... --orbit-hop=3 --hop-skip --check-state=live --time-scale=4`
  - Crane Court (5, 6): `check_vd_probe.gd -- ... --orbit-hop=1 --hop-skip --check-state=restored|sleeping --time-scale=4`
- Logs: `recheck_56b_a_logs/` (gut_*.txt, and one .txt per probe run). The probes' own exit 1 lines (`FAIL console: ... 'building'`) are the new note above, not faults 1-7.
- Bus Depot "closest per leg" was computed from the `[chk] track` lines (to_bale / to_depot samples, distance from the pad-centred origin) with the same script for both builds.

Not run: tools/run_tests.sh, check_exit.sh, the Stack Works Continue (load) half, Garden Row / Gantry Works in play for fault 3 (its code path is unchanged and both tests fail the same way). Probe notes: "Lambda capture ... freed" in the Fairground log is the probe's.
