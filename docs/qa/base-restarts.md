# Base restarts (issue 97): hand-off

Branch `art/base-restarts`, from `int/merge-all` at `c11b84d9`. Not merged: the integrator merges.

| Commit | What |
|---|---|
| `75a80703` | Gantry Works: the crane recovers the hull plate when the base wakes |
| `b7e18f88` | Garden Row: the Windpump's pump catches and waters a bed when the base wakes |
| (this file) | Evidence and hand-off |

## What plays

**Gantry Works (site 7), about 13 s.** Asleep: rail clamps chock both carriages; the hoist hangs slack over
one weathered, curved hull plate lying askew on the yard stack under the bridge. On the live wake: the
winch takes up the slack (the drum turns), the ropes come taut on the load (a soft clink), the plate lifts
and swings level, the trolley carries it along the bridge (a slow, long-rope sway at the start and stop),
it is let down onto the loaded flat wagon under the crane, steadied before it touches, with one quiet
clunk, and the hook lifts clear with a last small sway. Repaired: the plate lies level on the wagon, ropes
taut, hook just above it. Restored (level 4+): two lashing chains over it.
Code: `planet/sites/character/gantry_lift.gd` (new), `gantry_works.gd` (`_make_lift`, `set_state`).

**Garden Row (site 9), about 12 s.** Asleep: dry basin, a dry planting bed with dead stalks beside the wake
console, a stuck flywheel at the pump's foot. On the live wake, while the Windpump's own rotor spins up
(`HubLandmarkNode`'s wake, unchanged): the flywheel hesitates, jerks a part-turn, slips back, catches
(a soft clunk) and from then on turns geared to the rotor's real angle; water spurts from the pump's pipe
on the strokes, then runs steady; it spreads across the basin, spills from a spout down a short stone
runnel and along the bed's furrow; the soil darkens, the stalks go, fourteen shoots come up one by one.
The ground's own cleanup and regrowth are not touched: the bed is decoration.
Code: `planet/sites/character/garden_pump.gd` (new), `garden_row.gd` (`set_state` override, pump created in `build`).

## Rules kept
- Plays once, only on a live broken -> powered change (the same rule the landmark's own wake uses).
  Every pose is a pure function of one time `t` (`pose_at`), so a load, a base streamed back in or any
  repeated `set_state` shows the settled pose at once and never replays.
- Reduced motion (`Settings.reduced_motion`): no sway, no jerks, no spurts; the same steady moves.
- Pause: both use `_process` under the pausable tree; they hold.
- Teardown: both are children of the base's character layer and go with it; no tweens or timers elsewhere.
- Distance: woken more than 160 m from the camera, or left mid-move (the rocket flies off), they settle at
  once. Nothing runs once the crane has settled. The pump's flywheel follows the rotor only while the
  camera is within 70 m (a 1.5 s timer checks).
- No new colliders, IDs, rewards, station requirements or robot routes. The gantry's solids are the same
  boxes, so its arrival showpiece is unchanged (`test_base_arrival` passes). The garden bed is flush,
  inside the Windpump's 6.6 m clear foot. No text, rings, arrows or popups; no camera takeover.
- No shared hook was needed. The pump reads the landmark's `powered` and `_angle` and stands in its frame
  (the landmark is built after the character layer, so it waits for it).
- Nothing depends on the story's wording (the reason for the failed climb can change freely).

## Checks run
- New: `tests/test_base_restarts.gd`, 9 tests: first repair (ropes and load stay connected every 0.1 s,
  the plate stays on the magnets until release, little sway, settles exactly on the wagon), repeated
  updates mid-move and after, loaded settled, unloaded mid-move then streamed back in, reduced motion,
  pause, far wake; the pump's first repair (no water before the catch, the water only runs forward and
  reaches the whole bed, shoots up), no replay, loaded settled, unloaded mid-move, no idle work far away.
- `test_base_arrival`, `test_base_looks_green`, `test_base_looks_works`: pass.
- Full GUT (`tools/run_tests.sh`): 1925 tests, 1923 pass, 2 pending, 0 fail.
- `tools/check_exit.sh` (48 steps; the container restarted once, the last 10 were run again with
  `--only`): 8 of 48 failed in the first run on the branch.
  Five fail the same way on the untouched base `c11b84d9`, so they come before this work:
  `walk_travel` (the card asks to clean Verdance to 17% while the beam is on the rocket),
  `walk_treasures` (prompt), `shore` (0 pushes), `bench` (state differs), `beam_audit` (unknown far step
  'robot'). The other three passed when run again on the branch: `old_ledger` and `walk_home`
  (re-run), and `walk_journey`. That last one snagged on start-town street props 30 m from home, under
  load, in two branch runs; run alone it passed on both the branch and the base (264 s and 256 s).
  It looks timing-dependent, and nothing in it touches sites 7 or 9.
  `walk_travel_all` passes on the branch. Its log shows the Garden Row pump starting once on the live
  wake, then `attached (settled)` after Continue and on the later return, and the Gantry lift starting
  once with no replay after Continue.
- Logs: no script, resource or physics errors from the new code in the capture runs or the check steps
  (the exit-time RID/texture leak lines are present on an untouched build too).

## Captures (software GL, Mesa llvmpipe, Low preset, 1280x720: not GPU evidence)
Real game, real play camera: `--orbit-hop=7|9 --hop-skip --fixed-fps 10 --base-restart-shots=DIR`
(`tools/base_restart_shots.gd`). The wake goes through `HubPurpose.wake`, the function E at the landmark
calls: the chain's "build a robot" step was not played in these runs.
- `base_restarts/gantry_works_console.jpg`: Lumi at the Gantry Crane's console, turned towards the works.
- `base_restarts/garden_row_console.jpg`: Lumi at the Windpump's console.
- `base_restarts/gantry_works_lookdev.jpg`: the lift close up (`tools/base_restart_preview.tscn`, no globe,
  not the play camera).
- All frames and a lane view of the gantry: `/mnt/project-files/base-repairs/` in the project.

## Readability at 720p (honest notes)
- Garden Row reads: rotor, basin fill and the bed are in the console view. The flywheel is small and
  partly behind the console box; the bed is about 2 m long and small at 720p.
- Gantry Works reads only partly. From the console the hook and plate are visible but small and partly
  behind the crane's leg; from the lane south of the works the plate at travel height sits behind the
  top-centre objective card. Suggested follow-ups: travel lower (about 2 m over the wagon instead of
  3.4 m) and pick the stack on the open side of the bridge from the console; both are numbers in
  `gantry_works.gd _make_lift`.

## Not verified
- No GPU here: High at 1080p, Metal/Forward+, real frame times.
- Sound by ear (one clink, one clunk at each base, through `Audio.play_machine`).
- The issue's play checks with isolated saves (approach to Garden Row, return to Gantry with cleaners and
  a hauler, Continue): covered only by the existing walks in the suite (`walk_travel_all` with its Continue), not played by hand.
- The optional normal-speed opening timing run: not done.
