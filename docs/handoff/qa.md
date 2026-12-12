# Track G3 (qa): hand-off, paused 9 Dec 2026

For whoever picks this up without having seen the session. Rules: `docs/HELPERS.md`. Findings in full:
`docs/QA_VERDANCE.md`, items V1-V23 ("First 90 minutes at base 1, again").

## Where it stands
- Branch `game/qa`, pushed, draft PR 13 (not to be merged there: the integrator merges the branch).
- Head at the pause: the commit that adds this file, on top of `622a43fa`.
- `fc1e3e98` is in the integrator's batch (`wt/batch5`, merged there as `796fda5b`). The commits after it
  (`7d1e7db7`, `36db8b8d`, `622a43fa`) add three dev tools and notes only; no game code. They are not in
  the batch yet. The batch head merged into this branch last: `9f99ed26`.
- The tree compiles and imports clean. Nothing is half done in code.

## Done and tested
| What | Where | Proof |
|---|---|---|
| A world event running at save time comes back at load | `systems/events.gd` (`resume_saved`, `_saved_event`) | `tests/test_event_save.gd` 6/6 (5 fail without it). The Salvage Surge is gone from the game; the tests use the rain shower and the part signal. |
| Map (M) opens with a clear view, not inside a yard machine; bigger globe, world dimmed, one hint line, card leads with this base, no overlapping base names, WREN's line waits | `ui/globe_view.gd` | `--walk-map` (step 8: 26 openings by the built yard, the lean-to, base 2; step 0b: nothing hidden is solid); `tests/test_v10ui.gd` 28/28; frames looked at: `docs/qa/v15qa_map_look.jpg`, `docs/qa/v15qa_map_lean_to.jpg` |
| The parked rocket is solid | `planet/sites/hub_hop.gd` (`set_solid`), `orbit_sites.gd` (`_sync_rocket`, `_step_out_of_ship`) | `tests/test_ship_solid.gd` 2/2; `--walk-travel`, `--walk-home`, `--walk-stations` passed on the merge with the travel branch |
| Hub 4's shut-in strip of sidewalk | `planet/street_furniture.gd` (`_kerb_squeeze`) | `--target-reach` 10 hubs: 5746 targets, 0 unreachable |
| Audits give the same numbers every run | `planet/sites/target_audit.gd` (`site_settled`), `site_manager.gd` (`probe_at_once`), `orbit_sites.gd` (`_reach_audit`) | `--target-reach --target-reach-hubs=3` three runs: 1426 each, same line per hub; `--site-reach --site-reach-hubs=2` six runs: hub 1 = 10015 m2 |
| Opening walk's digbale step starts with empty hands | `tools/walk_opening.gd` | forced case fails on the batch without it, passes with it; ordinary step 10 runs: 20 of 20 |
| `target_reach` and `city_walk` are steps of the suite | `tools/check_exit.sh` (`job_target_reach`, `job_city_walk`) | both PASS on `fc1e3e98` |
| The old-ledger check no longer rewrites a tracked file | `tools/check_old_ledger_save.sh` | log is `screenshots/check_old_ledger_save_load.log` (ignored) |

Last suite results: on `fc1e3e98`, `tools/check_exit.sh --only=target_reach,city_walk,walk_map,walk_opening_spots,hex_audit`
all PASS (400 s). The last FULL `tools/run_tests.sh` was on `3b7599d` (one batch earlier): 1711 unit tests
pass, 3 fail; steps `walk_travel_all`, `walk_input`, `beam_audit` fail. Those failures were reproduced on
the batch branch without this branch, and the integrator says they are fixed on the batch since.

## New dev checks (all headless, add `-- --fresh --orbit --no-intro`)
- `--cam-wall[=x,z]` (`tools/cam_wall.gd`): the play camera never rests in or behind a wall where Lumi can
  stand. At 40,30: 77 places, 536 views, 0 faults. About 10 minutes. Not in the suite.
- `--hop-skip --bale-spots[=3]` (`tools/bale_spots.gd`): a bale beside Lumi at every station's E spot is
  picked up by E. 16 spots on 3 bases, 15 ok; the workbench is flagged. Not in the suite (it would fail).
- `"--mesh-at=x,z;x,z"` (`tools/mesh_at.gd`): what is drawn and what is solid at a start-site spot.
- `--settle-log`, `--site-reach-hubs=N` on the audits: what the flood met; fewer hubs.

## Open, in order of value
1. **V21: the workbench takes E from a bale lying in reach** (`Patch._bench_first` in `player/patch.gd`). The
   feel track (G9) was fixing E priority. When that lands: run `--bale-spots=3`; if it passes, add
   `job_bale_spots() { run bale_spots -- --fresh --orbit --no-intro --hop-skip --bale-spots=3 --save-dir=check_exit_bales_$$; }`
   to `tools/check_exit.sh`.
2. **V23: two small walk-through props, not changed, waiting for the integrator's ruling:** the pod's open
   hatch door (a slab 0.5 m up at site (-1.5, 9.0), `story/escape_pod.gd` `_build_door`, the film track's
   model) and the broken workbench's slumped pegboard (1.1 m up at (-9.0, 7.5), `YardArt.bench_state` in
   `systems/camp/yard_art.gd`; the bench's box is made in `scenes/slice_orbit.gd` near `BenchBody`). A
   collider at either changes the walkable area on the opening's path: rerun `--walk-opening`,
   `--city-walk`, `--target-reach` if added.
3. **Play base 1 again on the merged main line** (the integrator's standing ask: "keep hunting"): a
   rendered `--walk-home --walk-home-noreload --walk-home-shots=DIR`, a 100-minute `--autoplay --soak
   --clarity-log` is the robots track's (G11), not this one.

## Not verified
- Nothing was judged on a real Mac, a real GPU, at 60 fps or on the High preset. All renders are software GL.
- A repair of a batched outpost ruin was not looked at in a render (colliders and logs only, V22).
- `--target-reach` on all 10 hubs was run once after the fix (5746); the repeat runs were 3 hubs.
- Why part of a new site's bodies do not answer physics queries while the loader's build is open (Jolt):
  only when it happens is known, not the engine-level reason. The audits now wait it out.
- Whether a building moved at town spot (40, 30) since 8 Dec (the art tour's "camera in a wall").
- The full suite has not run on the head of this branch.

## Rulings and things to know
- The owner (8 Dec): looks and feel first, no bugs, easy guidance, Verdance only. A fault a child could hit
  is fixed at its cause with a check that fails before the fix; never loosen a test to get green.
- `tests/test_v10ui.gd`: one assertion changed on purpose: the card's big number is this base's %, the
  planet's % is asserted on its own small line.
- The Locker's "invisible wall before it is built" fix kept is the stations branch's (`LockerCabinet._show`).
- Files of other tracks touched, each named to the integrator: `planet/sites/hub_hop.gd`,
  `planet/sites/orbit_sites.gd`, `planet/sites/site_manager.gd` (one static flag), `planet/sites/target_audit.gd`.
- This machine has 4 cores and 15 GB: the suite runs 4 steps at a time. Do not run other headless games
  beside it (three audits beside it ran out of memory and killed a step); one render at a time.
- Merging the batch into this branch conflicts every time in `locale/*`, `docs/ROADMAP.md` and sometimes
  `tools/check_exit.sh`: take the batch's locale files, run `python3 tools/extract_strings.py`, re-add the
  three strings "This base", "%s of %s hexes", "%s: %d%% clean" in six languages (`tools/l10n_merge_draft.py`),
  keep both sides elsewhere.

## Commands
```
tools/run_tests.sh                                   # everything, about 20-25 min, alone on the machine
tools/check_exit.sh --only=target_reach,city_walk,walk_map,walk_opening_spots,hex_audit
godot --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -gselect=test_event_save -gexit
godot --headless --path . -- --fresh --orbit --no-intro --target-reach --target-reach-hubs=3   # 1426
godot --headless --path . -- --fresh --orbit --no-intro --site-reach --site-reach-hubs=2      # hub 1: 10015 m2
godot --headless --path . -- --fresh --orbit --no-intro --hop-skip --bale-spots=3
godot --headless --path . -- --fresh --orbit --no-intro --cam-wall=40,30
```
