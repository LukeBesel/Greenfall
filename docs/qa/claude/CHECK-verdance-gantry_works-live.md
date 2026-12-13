# CHECK-verdance-gantry_works-live

Gantry Works (Verdance site 7, the Gantry Crane). The base's steps are done and it is woken with a
real E key at the crane. It was traced 1.5 s after the E press, during the wake (level 2, the town
rebuilding), and again once settled. Snapshot `c11b84d9`, branch
`ext/claude-check-verdance-gantry_works-live`. Headless. No seed (default world).

**Result: one fault.** A far base's Workbench or Locker that is bought in play is missing from that
base's robot obstacle map. In the run, a Haul Bug idled inside the Gantry Works field bench. The
wake itself, the prompts, reach and the walk grid all pass.

## Commands

```
godot --headless --path . -s res://tools/claude/check_probe.gd -- --fresh --orbit --no-intro --hop-skip \
  --chk-site=7 --chk-state=live --chk-lane=120 --time-scale=4 --crew-debug
godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_claude_check_gantry_works_live.gd -gexit
```

The probe is `tools/claude/check_probe.gd` + `check_steps.gd`, the same as for
CHECK-verdance-garden_row-reloaded, with an obstacle-map line per station added. The log is
`CHECK-verdance-gantry_works-live_logs/live.txt`.

**Simulated** (labelled in the log): the chain's steps.
- The Workbench and Bot Bay were built free (`FarYard.build(7, id, true)`), through the game's own build call.
- The robot step: a Scoopie and a Haul Bug from `SphereCrew.spawn`.
- The written counts: `clean_best` = 4 and `outposts` = 1.
- The wallet was topped up.

The wake itself is real. Lumi stands 3.0 m from the crane's foot, E is pressed and released as an
`InputEventKey`, and the game pays the price.

## The wake (pass)

- **Before E:** the prompt was `E   Wake the Gantry Crane  (600 cubes · 30 parts)`. The steps showed done except the wake, and `can_wake` was true.
- **After E:**
  - woken, one `woke` signal;
  - cubes -600, parts +120 (30 paid, +150 Parts gift);
  - `[hubs] woke site 7 ... level 2, bases 2/6`.
- **A second E press** came later, with still one `woke` signal. **Correction:** the trace had moved Lumi back to the rocket by then, so this E was at the rocket, not at the landmark. CHECK-verdance-garden_row-live redoes it at the landmark: no prompt, nothing happens, one `woke`.

## Trace during the wake and after it (the same numbers both times)

| Station | pad-local (m) | reach | own E offered | walk grid in E disc, joined to the rocket |
|---|---|---|---|---|
| Rocket | 0.0, 0.0 | ship is solid (by design) | 2/2 | 18/18 |
| Locker spot (not bought: "Build here") | 6.9, 6.7 | ok | 8/8 | 72/72 |
| Bot Bay | 6.0, 14.1 | ok | 6/6 | 71/71 |
| Workbench | -8.0, 14.0 | ok | 7/7 | 93/93 |
| Bin | -8.0, 5.2 | ok | (walk-in) | 65/65 |
| Gantry Crane foot | 23.0, -33.8 | ok | none after the wake (by design) | 66/68 |

- **Walk grid:** 16 078 of 16 111 free cells within 48 m are joined to the rocket.
- **Lane, 120 game s at 4x:** 2 hexes worked, 4 bales cashed (24.1 cubes), Haul Bug unloads 0.0 m from this base's depot. No `[crew] no path` or `stall` lines.

## The fault: a built Workbench / Locker is not an obstacle for this base's robots

**Seen:** the Haul Bug `Rivet-1` stood idle for 10 game s (5 looks, t 18-26) at pad-local
(-8.17, 13.80). That is 0.26 m from the field bench's centre, inside its 1.7 x 0.9 m solid. Lumi
is walled by that solid, but robots are not. The robots' obstacle map round the bench centre:
`anchor inside false, 1 circle within 1.5 m, nearest edge 1.36 m`. The bench has no circle of its own.

**Cause (read in `planet/sites/far_yard.gd` `build()` and `planet/sphere/sphere_obstacles.gd`):**
1. `build()` shows the machine at `scale = (1, 0.05, 1)` and tweens it up (it rises out of its spot), then calls `_block(i)` in the same call.
2. `_block` rebuilds the robots' circles from the yard's colliders with `SphereObstacles.circles()`.
3. `_circles_of` drops any box whose vertical extent is under `MIN_H` = 0.9 m. At that moment the bench's 1.0 m box is 0.05 m tall and the Locker's 2.2 m box is 0.11 m, so both are left out.
4. Nothing calls `_block` again when the tween ends. The machine stays off the map until the yard is made again in `_make` (a load, or the yard rebuilt after leaving).

The Bot Bay builds itself through `BotBay` and is not affected.

**Effect:** robots plan routes through the bench and Locker and park inside them. The bench's E
spot is where the robots go: Haul Bugs idle where they finish, and the bin is 8.8 m from the bench.
Nothing becomes unreachable for Lumi, because robots have no collider against him (layer 8, not in
his mask).

**Regression:** `tests/test_claude_check_gantry_works_live.gd` drives the real `FarYard._stand()`
and `FarYard.build()` with `test_sphere_crew`'s crew fixture. It fails at `c11b84d9`, 1/3 pass:
- bench: 0 circles in `faryard7` after the rise;
- locker: 0 circles.

The control passes: the same bench is covered once `_block(7)` runs after the rise, so the geometry
is right and only the timing is wrong. `tests/test_far_yard.gd` passes 9/9.

**Possible fix, not applied (production files are out of scope):** call `_block(i)` again when the
rise tween ends, or build the circles from the unscaled shapes.

## Correction (after CHECK-verdance-garden_row-live)

This probe built the Workbench and the Bot Bay in the same frame, a simulated shortcut. Both
`_block` calls ran while the bench was still at 0.05 scale, so the bench stayed off the map, and
that is where the Haul Bug parked.

In a player's order, the machines are bought 0.4 s or more apart. Then the bench gets into the map
when the next machine's build runs `_block` after the bench's rise. The machine that stays out is
the last one bought, usually the Locker. CHECK-verdance-garden_row-live shows this with real E
builds. The fault and its cause stand, but the bench case shown here is stronger than normal play.
The regression covers a machine built on its own (bench, Locker), which is the last-bought case.

## Notes

- The Locker was not bought in this run, so its spot offers "Build here". Its spot is still traced.
