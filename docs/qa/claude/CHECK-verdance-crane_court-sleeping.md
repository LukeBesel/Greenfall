# CHECK-verdance-crane_court-sleeping

Issue #98, Claude QA. Base `c11b84d9`. Verdance, Crane Court (site 1), sleeping (not woken,
level 1, chain not filled). Headless. No game files changed.

## Commands

```
godot --headless --path . -s res://tools/claude/check_vd_probe.gd -- --fresh --orbit --no-intro \
  --orbit-hop=1 --hop-skip --check-state=sleeping --time-scale=4
godot --headless --path . -- --fresh --orbit --no-intro --orbit-hop=1 --hop-skip --faryard-reach --faryard-reach-quit
godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_claude_check_crane_court_sleeping.gd -gexit
```

No seed flag (default world, SiteManager seed 4471). The test's sweep uses town seeds
`1000 + 37k + 7919 hub`. Logs: `CHECK-verdance-crane_court-sleeping_logs/`.

## Result

| Station | Reach | Prompt | Camera view of Lumi |
|---|---|---|---|
| bin | the bin is solid; open ground 1.5 m off | none (by design: `camp.gd bin_prompt`, owner item 41) | clear |
| Workbench spot | open, leads out | "Build here: Workbench (150 cubes)" | clear |
| Locker spot | open, leads out | "Build here: Locker (600 cubes · 120 parts)" | clear |
| Bot Bay spot | open, leads out | "Build here: Bot Bay (450 cubes · 20 parts)" | clear |
| wake console | open, leads out | "Tower Crane: asleep. Clean hexes here ... 0 / 4" | **blocked: billboard leg** |
| rocket pad | open, leads out | "Rocket: choose where to fly" | clear |

`--faryard-reach` agrees: every E point is ok before and after all three machines are built
(PASS). Robot lane: a Scoopie and a Haul Bug spawned at the pad cell cleaned 46.6 junk into 3
bales and hauled all 3 in 120 game s (+5.14 cubes at the sleeping base's 0.3125 trade rate), with
0 s stalled and no unstuck.

## The "dark column" (Q04) traced

It is the **left leg of the town's billboard**, from `StreetDressing._build_billboard`
(planet/street_dressing.gd, about line 931). In Crane Court's dressing frame (metres):

- billboard leg: a 0.45 x 6 m steel post in `Base/Deco` plus a 0.8 x 6 x 0.8 m PROP collider in
  `Base/Props`, at (-4.68, -48.33);
- Tower Crane kit landmark centre (-7.10, -53.88), footprint radius 4.60;
- wake console E point (-4.96, -49.40). **The leg stands 1.11 m from it**, 6.06 m from the
  crane's centre;
- Lumi at the E point, the play camera's eye at (-2.80, -44.98), 4.83 m up, with the arm at 6.1 m.
  The head-to-eye line meets the leg's collider 0.97 m from his head, and the eye-to-chest line
  passes through the post's mesh at 0.76 of the way.

The billboard's 15 m frame (6 to 12.5 m up, rust and steel rails, a few dark backing planks)
spans x -7.7 to +7.3 over the console. That frame is the "deep shadow" Q04 saw.

**Why the arm does not move.** `SphereCam._collide` checks props only from `PROP_NEAR` (1.6 m)
out along the arm, and `_thin_block` looks past posts. Both are deliberate. A thin post 1 m from
Lumi therefore stays between him and the camera.

**Why it happens.** Both objects go into the Base layer, and neither placement checks the other:

1. `_build_billboard` runs first. It puts the board on block (0, -1)'s far sidewalk
   (z = block edge - 0.55 x WALK_W, here -48.33) and checks only junk hexes.
2. `_build_landmark` runs later. `_far_spot` and `_spot_blocked` check junk hexes and the
   layout's BUILDING surface. They do not check the billboard or any other dressing solid.

The default view's -z axis is where both go: the billboard "in the default view's line of
sight", the landmark "a few radians off -z".

The leg stays at every level: Base is never hidden, so it is there sleeping, live and restored.

## Regression: `tests/test_claude_check_crane_court_sleeping.gd`

The test builds the dressing the way VerdanceSite does: `CityLayout.new(seed, START_EXTENT)`, no
field, kit yard, the hub's landmark kind. It does this for 40 town seeds for each of Verdance's
four kit-landmark hubs: Crane Court, Tank Hill, Stack Works and Lake Light. It fails if a
billboard leg stands within 2.5 m of the wake console's E point or inside the landmark's
footprint.

**At c11b84d9 it fails: 33 of 160 towns** (1/2 tests pass, the fixture test passes). Examples:

- water tower seed 25571: a leg 1.25 m from the E point;
- water tower seed 25127: a leg 0.84 m from the tank's centre;
- tower crane seed 9474: a leg 2.70 m from the crane's centre.

Limit: the test's layout is not pruned by the lake. VerdanceSite's `_town_layout` drops wet
blocks, and that changes how much RNG the shopfronts use, so the billboard's x differs. With the
default seed, the unpruned Crane Court puts the leg 3.13 m from the E point, against 1.11 m in
play. The landmark's spot is identical (-7.10, -53.88). The 1.11 m figure is from the in-game
probe.

Suggested fix, not made: have `_build_landmark` treat the billboard's footprint as blocked in
`_spot_blocked` / `_far_spot`, or build the billboard after the landmark and skip it when it
would stand within the landmark's footprint plus about 3 m.
