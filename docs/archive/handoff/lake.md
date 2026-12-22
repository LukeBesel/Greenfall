# Track G13 lake: hand-off (paused 9 Dec 2026)

Branch `game/lake`, cut from `claude/kind-wright-rhxixd` at 607940f. Main was NOT merged in again before the pause.
The tree compiles and plays. State: the fix and the check are in and committed; the last part of the verification was not run.

## The job
GitHub's "Build game" run failed about every second time in check_exit's `walk_opening_spots` step: Lumi dead at the lake's
edge with a key held. Rule from the integrator: the game must be right and the check strict; never loosen the check.

## What was found (per-tick trace, `--walk-opening-shore-log --walk-opening-shore-ticks`)
1. Game fault: after the move, `_move` (player/patch.gd) put Lumi back with no speed whenever his step ended in the water.
   A first step from rest is 1 mm, the shore rule's nearest look (`SHORE_NEAR`) is 2 cm: the tip of a lake corner fits in
   between, so the same step into the same water came on every tick. Seen on 607940f: way judged free (clamp 1.00), 96 put-backs
   in 96 ticks, 0.000 m in 0.8 s, at yard (-9.8, -0.2).
2. Game fault: the rule, asked afresh on every tick, swapped +85 / -85 degrees in a bend of the shore (5 swaps in 0.8 s,
   3.5 cm gone of 12 cm allowed, at yard (-13.3, -16.4)).
3. The check's own measure: it judged end point against start point. The press "into" leaves him sliding at up to 3.9 m/s, the
   next key turns him round (0.13 m back + 0.22 m on = 0.09 m "moved", path 0.35 m; the line was 0.099 m). The two failures the
   integrator quoted (0.088 m at clamp 0.09 at (-9.2, -9.3); 0.067 m at clamp 0.34 at (-7.7, -7.4)) are this: the same pushes
   at the same places were traced here with path 0.35 m and 0.72 m.
The integrator's guess "the slide alternates +70 / -70 and cancels" was not seen at 70 degrees; at 85 degrees it was (item 2).

## What was changed
- player/patch.gd: `Patch.shore_settle` (static; what happens when the step ended wet: keep the rule's way: his own speed's
  step along it, else the rule's nearest spot, with the speed along the way; no way: back and stopped). In `_move` that step is
  taken only if `test_move` finds nothing solid in it (without this each tick put him 3 cm deeper into a quay collider).
  `Patch.shore_way` (static, with a `state` Dictionary; `_shore` on the instance): keeps the side of a held key, one
  hand-over, a second within `POCKET_M` 1.5 m = pocket, he stands until the key turns more than `KEY_TURN_DEG` 20.
  `shore_clamp_at` got an optional `side`. Dev only: `shore_trace`, `shore_stats`, `shore_old`.
- tools/walk_opening.gd `_spot_test`, shore goal: judged per tick from `Patch.shore_stats`. Dead = his speed not closing on the
  speed the rule asks for 24 ticks on end, or more than 2 ticks still with a way free, or more than 2 side swaps, or under a
  quarter of the allowed ground in the hold. The 607940f loosening (`cl > 0.1`) is gone; the rule counts from a clamp of 0.05.
- tests/test_shore_hold.gd: 7 tests. CLAUDE.md and docs/archive/ROADMAP.md have the commands.

## Tested (numbers)
- Before, 607940f, the exact step 10 times: 1 failed (run 3: 2 dead of 64, both 0.000 m with 96 put-backs). Runs 1 to 3 on an
  idle machine, runs 4 to 10 with one or two other jobs beside. That check was the loosened one (`cl > 0.1`).
- tests/test_shore_hold.gd: on dae4ec6 (old rule) 3 of its first 4 tests fail; on the fix 7 of 7 pass. tests/test_v4bots.gd 11 pass.
- After (396c26a), the exact step 5 times with three heavy headless jobs beside it (walk-jump, city-walk, walk-map in loops):
  5 of 5 green. Shore-only runs (both spots): 2 of 2 green on the new rule; 1 run with `--walk-opening-shore-old` fails the new
  check (3 side swaps), as it should.
- `--walk-jump` PASS and `--city-walk` PASS on 396c26a (run under load, once each plus repeats as load, all exit 0).
- `--target-reach` FAILS, the same on 607940f and on the branch: "hub 4 HOP TRAPS ... 29 cells@(-0.4,-48.3)". Not from this track.

## NOT done / not verified
- The exact step 10 times alone on an idle machine after the fix (only 5 loaded + 2 shore-only runs were done).
- The full `tools/run_tests.sh` (not run at all on this branch). Merge main first (HELPERS.md "Testing and hand-off").
- No rendered run, nothing looked at on screen; nothing here says anything about a real Mac.
- G9's `--feel=shore` sweep (branch game/feel) was not run against this rule.
- The stall measure has had about 10 runs; if it flags a push, read the ticks before touching the threshold.

## Next three steps
1. `git fetch origin claude/kind-wright-rhxixd && git merge FETCH_HEAD`, `godot --headless --import --path .`, then the exact
   step 10 times alone (command below; about 6 minutes a run).
2. `tools/run_tests.sh` (full) on the merged commit.
3. Report to the integrator; then look at the quay collider at the start lake (yard about (-11, -22),
   `Furniture/FurnitureBody`): pressed along it Lumi is shoved 0.45 to 0.5 m in ONE tick toward the water (trace: "the motor's
   step 0.4951 m at -179.9 deg"). The shore rule holds him on land now, the shove is still there.

## Commands
- The exact step: `godot --headless --path . -- --fresh --orbit --no-intro --detector-on --walk-opening --walk-opening-spot="-7.4,-6.7;-7.0,-3.0;-10.5,7.7@pt:6.0:7.6;-7.4,-6.7@shackwall+farbale" --walk-opening-spot-goals=shore,digbale --save-dir=lake_$$`
- Shore only, with notes: add `--walk-opening-shore-log` (and `--walk-opening-shore-ticks`), spots `"-7.4,-6.7;-7.0,-3.0"`, goals `shore`.
  `--walk-opening-shore-old` plays the old rule.
- Unit tests: `godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_shore_hold.gd -gexit -glog=1`

## Open questions
- A pocket makes Lumi stand with the key held. That is meant ("all lake"), but nobody has looked at it in play.
- An 85 degree slide is 9% of walking speed (0.4 m/s). The rule's design, untouched; a child may read it as stuck.
- Files outside a "lake" track that were touched: player/patch.gd, tools/walk_opening.gd, CLAUDE.md, docs/archive/ROADMAP.md.
