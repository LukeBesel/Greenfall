# CHECK-verdance-crane_court-restored

Issue #98, Claude QA. Base `c11b84d9`. Verdance, Crane Court (site 1), restored: the base is woken
and set to level 5. Headless. No game files changed.

**Result: one new fault, minor.** At level 4 and above, a planter from the dressing's "Thrive"
layer stands on the Bot Bay's E point. This is so at every kit far yard. The billboard leg at the
console, already reported in CHECK-verdance-crane_court-sleeping, is still there. Every station
stays usable: Lumi is put on open ground 1.5 m away and the Bot Bay prompt shows there.

## Commands

```
godot --headless --path . -s res://tools/claude/check_vd_probe.gd -- --fresh --orbit --no-intro \
  --orbit-hop=1 --hop-skip --check-state=restored --time-scale=4
godot --headless --path . -s res://tools/claude/check_vd_probe.gd -- --fresh --orbit --no-intro \
  --orbit-hop=1 --hop-skip --check-state=restored --time-scale=4 --check-robots=0   # with the solid report
godot --headless --path . -s res://tools/claude/check_vd_probe.gd -- --fresh --orbit --no-intro \
  --orbit-hop=1 --hop-skip --check-state=live --time-scale=4 --check-robots=0       # level 2, for comparison
godot --headless --path . -- --fresh --orbit --no-intro --orbit-hop=1 --hop-skip --faryard-reach --faryard-reach-quit
godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_claude_check_crane_court_restored.gd -gexit
```

No seed flag (default world). Logs are in `CHECK-verdance-crane_court-restored_logs/`. The probe
is the one from `ext/claude-check-verdance-lake_light-restored`, with one addition here:
`_why_solid` names the colliders inside TargetReach's own probe box when an E point is "solid".

SIMULATED: the chain was filled with `HubWalk._fill_chain` (this builds the Workbench and the Bot
Bay), the robot step was met by a spawned Scoopie, the wake went through `HubPurpose.wake`, the
level was set to 5 with `SiteManager.set_level`, and a Haul Bug was spawned.

## Result

| Station | Reach | Prompt / use | Camera |
|---|---|---|---|
| bin | solid (its own BinBody, as at every yard); open ground 1.5 m off | none (by design) | clear |
| Workbench (built) | open, leads out | `near_bench()` true at 1.7 m | clear |
| Locker spot | open, leads out | "Build here: Locker (600 cubes · 120 parts)" | clear |
| Bot Bay (built) | **solid: Thrive planter (new)**; open ground 1.5 m off | "E   open the Bot Bay" | planter flowers in view |
| wake console | open, leads out | none once woken (by design) | **billboard leg (known)** |
| rocket pad | open, leads out | "Rocket: choose where to fly" | clear |

- `--faryard-reach` gives PASS. It runs at level 1, so it cannot see the Thrive layer.
- **Robot lane.** The Scoopie made 4 bales from 59.0 junk. The Haul Bug hauled all 4, for +23.81
  cubes in 121 game s, with 0 s stalled.
- **Console.** The billboard leg's collider is 0.97 m from Lumi's head and its mesh is 1.11 m from
  the E point. These numbers are the same asleep, live and restored. The regression for it is
  `tests/test_claude_check_crane_court_sleeping.gd`.

## New: a Thrive planter on the Bot Bay's E point (level 4+)

At level 5 TargetReach calls the Bot Bay's E point (site-local (5.8, 7.6)) "solid". At level 2, in
the live run, the same point is open. The collider inside the probe box is:

```
Dressing/Thrive/Props  layer 32  cyl r 0.45 h 0.55 at (5.2, 0.275, 7.8)
```

That is one of the five fixed planter spots in `StreetDressing._build_planters`
(planet/street_dressing.gd:2693):

```
[Vector3(-5.2, 0, 7.8), Vector3(5.2, 0, 7.8), Vector3(_sign_x - 3.1, 0, -7.75), Vector3(_sign_x + 3.1, 0, -7.75), Vector3(7.8, 0, 1.8)]
```

Each planter gets a 0.46 m solid (`_solid_cyl(sp, 0.46, 0.55)`).

Where the Bot Bay and its E point are, from `FarYard.SPOTS` (planet/sites/far_yard.gd:30):

- the Bot Bay stands at (8.0, 7.6), yaw -90°, footprint 3.2 × 2.6 m;
- its E point is 2.2 m in front of it, at (5.8, 7.6).

So the planter stands between the Bay's front (x 6.7) and its E point:

- its centre is 0.63 m from the E point;
- its edge is 0.18 m from the E point, which is inside Lumi's 0.9 m probe.

The "Thrive" layer shows at levels 4 and 5 (`_layer_range`). Both placements are fixed site-local
spots that do not depend on the town seed. So this happens at every kit far yard once it reaches
level 4. CHECK-verdance-lake_light-restored saw the same "solid" Bot Bay E point at level 5 but put
it down to the Bay's own solid. It is this planter.

Effect in play, measured:

- the prompt still shows 1.5 m off, so the Bay can be used;
- a player who walks to the door meets a 0.55 m planter right in front of it;
- the planter's flowers (`Thrive/Weeds_flower_heliophila`) come between the camera and Lumi there.

The other planters near the yard are clear of the probe:

| Planter | Nearest E point | Distance |
|---|---|---|
| (-5.2, 7.8) | Workbench E (-6.3, 7.5) | 1.14 m |
| (7.8, 1.8) | Locker E (6.9, 0.2) | 1.84 m; 0.19 m from the Locker's footprint |

## Regression: `tests/test_claude_check_crane_court_restored.gd`

The test builds a kit-yard `StreetDressing` at level 5 for the four Verdance kit-landmark hubs,
with 2 seeds each. It takes every active prop collider in the layers shown at that level. It fails
if any of them falls inside TargetReach's probe at a FarYard Workbench, Locker or Bot Bay E point.

At c11b84d9 it fails on **8 of 8 towns**, each time the Thrive cylinder at the Bot Bay E point,
0.18 m off (1/2 asserts; the fixture assert passes).

Suggested fix, not made: move the planter at (5.2, 7.8) out of the Bay's door, for example to
(5.2, 10.5). Or have `_build_planters` skip spots within about 1.5 m of a FarYard E point when
`kit_yard` is set.
