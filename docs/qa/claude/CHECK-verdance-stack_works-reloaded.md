# CHECK-verdance-stack_works-reloaded

Issue #98, Claude QA. Base `c11b84d9`. Verdance, Stack Works (site 4), reloaded: the base is
restored to level 5, traced, saved with `--save-dir`, then loaded with Continue (a second process,
no `--fresh`) and traced again. Headless. No game files changed.

## Commands

```
godot --headless --path . -s res://tools/claude/check_vd_probe.gd -- --fresh --orbit --no-intro \
  --orbit-hop=4 --hop-skip --check-state=save --save-dir=cc_sw --time-scale=4
godot --headless --path . -s res://tools/claude/check_vd_probe.gd -- --orbit --no-intro \
  --save-dir=cc_sw --check-state=load --check-hub=4 --time-scale=4
godot --headless --path . -- --fresh --orbit --no-intro --orbit-hop=4 --hop-skip --faryard-reach --faryard-reach-quit
godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_claude_check_stack_works_reloaded.gd -gexit
```

No seed flag (default world). Logs are in `CHECK-verdance-stack_works-reloaded_logs/`.

Simulated or forced:

- the chain was filled with `HubWalk._fill_chain`, which built the Workbench and the Bot Bay;
- the chain's robot step was met by a spawned Scoopie;
- `HubPurpose.wake` was called and the level set to 5;
- a Haul Bug was spawned for the robot lane.

## Result

**Save and Continue: pass.** The census at the save and on the first check after the load match
exactly:

| | At the save | After the load |
|---|---|---|
| woken | true | true |
| level | 5 | 5 |
| built | Workbench, Bot Bay | Workbench, Bot Bay |
| robots | Bolt-0 (Scoopie, mode go), Rivet-1 (Haul Bug, mode idle) | the same two, same modes |
| cubes | 885.64 | 885.64 |
| parts | 431.00 | 431.00 |

**Stations, after the load:**

- **Reach.** The bin, Workbench, Locker spot, Bot Bay and pad are reachable, the same as before
  the save. `--faryard-reach` gives PASS.
- **Workbench.** `near_bench()` is true 1.7 m from it.
- **Locker spot.** The prompt is "Build here: Locker (600 cubes · 120 parts)".
- **Bot Bay.** The prompt is "E   open the Bot Bay".
- **Rocket.** The prompt is "Rocket: choose where to fly".
- **Robot lane.** The robots carried on after the load: 9 bales made and 9 hauled in total, with
  +30.24 cubes in the 120 game s after the load and 0 s stalled.

Probe note: in an earlier load run the game's autosave overwrote the save during the run. That is
expected behaviour, but a second load of the same directory then starts from the autosave.

## Q04's car wreck at the console, traced

The wreck comes from `StreetFurniture._car` (planet/street_furniture.gd, placed by `_kerb_wrecks`
or `_lot_wrecks`). In site-local metres:

| Thing | Where | Size |
|---|---|---|
| wreck footprint | x -15.64..-13.86, z -45.77..-41.47 (`prop_rects`) | 1.78 × 4.3 m |
| Tall Stack centre | (-16.74, -46.65) | footprint radius 7.3 m |
| console kiosk solid | (-14.43, -42.67) | 1.1 × 1.4 × 0.7 m |
| wake E point | (-14.06, -41.52) | — |

- The wreck's centre is **3.6 m from the stack's centre**, inside its footprint.
- The **console's kiosk solid stands inside the wreck's footprint**.
- The E point is 0.05 m outside the wreck's rect, and TargetReach says "building" there because
  of the wreck (the keep-out grows it by 1 m).
- Lumi is put on open ground 1.5 m away. He still gets the prompt and wakes the base, so this is a
  look and clutter fault, not a block.
- Everything above is the same before the save and after the load: the wreck is town furniture,
  always broken, at every level.

**Why it happens.** VerdanceSite builds the street furniture (wrecks, shelters, benches) before
the dressing. The dressing then places the kit landmark with `StreetDressing._far_spot` and
`_spot_blocked`, which look only at junk hexes and the layout's BUILDING surface. They never look
at `StreetFurniture.prop_rects`, which VerdanceSite already holds in `_extra_foot`.

## Regression: `tests/test_claude_check_stack_works_reloaded.gd`

The test builds a town's furniture and then its dressing on the same layout, in the same order as
VerdanceSite. It does this for 30 seeds for each of the four kit-landmark hubs. It fails if any
furniture footprint covers the console's E point or kiosk, or lies inside the landmark's
footprint.

**At c11b84d9 it fails: 22 footprints in 120 towns.** Examples:

- smokestack, seed 34168: a wreck covers the E point;
- water tower, seed 26864: a wreck covers the kiosk;
- tower crane, seed 10001: a wreck 1.95 m from the crane's centre.

The fixture assert passes. The layout is not pruned by the lake, so Stack Works' own wreck
position comes from the in-game probe, not from the test.

**Suggested fix, not made.** Pass VerdanceSite's `_extra_foot` (furniture footprints) to
StreetDressing, and have `_spot_blocked` / `_far_spot` count them as blocked. Or drop furniture
whose footprint falls inside the landmark's foot plus about 2 m once the landmark is placed.
Together with the billboard (CHECK-verdance-crane_court-sleeping), this is one rule: the kit
landmark's spot should be checked against everything solid the town has already placed.
