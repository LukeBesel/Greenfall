# CHECK-verdance-garden_row-restored

Garden Row (Verdance site 9, the Windpump), restored: woken, its Workbench, Locker and Bot Bay
built, level 5. The rocket is parked on its pad. Snapshot `c11b84d9`, branch
`ext/claude-check-verdance-garden_row-restored`. Headless. No seed (default world).

**Result: one new fault, plus the known map fault again.** Lumi's side passes: every station is
reachable, joined to the rocket and offers its own E.

**New:** the parked rocket's solid (`HubHop/ParkedShip/ShipSolid`) is not in the robots' obstacle
map. A loaded Haul Bug whose way home ran past the pad drove through the rocket's lower hull in 2 of
2 runs.

**Known (#98, CHECK-verdance-gantry_works-live):** the Locker (and the bench) stay out of
`faryard9`. Here a Haul Bug drove into the Locker in 2 of 2 runs.

## Commands

```
godot --headless --path . -s res://tools/claude/check_probe.gd -- --fresh --orbit --no-intro --hop-skip \
  --chk-site=9 --chk-state=restored --chk-cross --chk-lane=240 --time-scale=4 --crew-debug
# repeat (lane 60 s):
godot --headless --path . -s res://tools/claude/check_probe.gd -- --fresh --orbit --no-intro --hop-skip \
  --chk-site=9 --chk-state=restored --chk-cross --chk-lane=60 --time-scale=4
```

The probe is `tools/claude/check_probe.gd` + `check_steps.gd`, from CHECK-verdance-home-live. It
now runs the yard-solids report and `--chk-cross` at any site. New here, for mesh hulls
(`ConcavePolygonShape3D`, the parked ship), whose bounding box says nothing about the hull:
- a ray is cast up from 2 cm above the robot's ground spot;
- if the ship's lowest surface over that spot is under 1.2 m (the robot's height), the frame counts as inside.

The lane's by-geometry check now also covers every yard solid, the ship's hull included.

Logs: `CHECK-verdance-garden_row-restored_logs/restored_run1.txt`, `restored_run2.txt`.

**Simulated:**
- the restore: `HubPurpose.wake(9, true)`, the three machines built free in one frame, level 5, prefab state 5 / 1.0;
- the lane's Scoopie and Haul Bug (`SphereCrew.spawn`);
- the wallet;
- the cross tests' teleport (a loaded Haul Bug put 5 m beyond a solid, on the line from the depot drop through it).

## Trace (pass)

| Station | pad-local (m) | own E offered | walk grid in E disc, joined to the rocket |
|---|---|---|---|
| Rocket ("choose where to fly") | 0.0, 0.0 | 8/8 | 18/18 |
| Locker ("open locker") | 6.9, 6.7 | 5/5 | 50/50 |
| Bot Bay ("open the Bot Bay") | 6.0, 14.1 | 6/6 | 55/55 |
| Workbench | -8.0, 14.0 | 8/8 | 99/99 |
| Bin (walk-in) | -8.0, 5.2 | - | 65/65 |
| Windpump foot | -18.8, -33.6 | none after the wake (by design) | 82/82 |

- **Walk grid:** 17 632 of 17 642 free cells within 48 m are joined.
- **Lane, 240 game s at 4x, Lumi by the rocket:**
  - 2 hexes, 8 bales (48.2 cubes), unloads 0.0 m from the depot.
  - Nothing inside a building, a yard solid or the ship in its own work, and no `[crew]` stall or no-path lines.
  - Clean count 1 -> 2 of 4: the base is already woken, so the steps stay done.

## The robots' map against the yard's solids

```
BinBody 1/1   Depot body 1/1   BayLamp post 1/1   Locker/LockerSolid 0/1
BotBay_9 BayBack 1/1, BaySide 1/1, third body 1/1
HubHop/ParkedShip/ShipSolid 0/9        map keys site0, site9, faryard9
machine-map (faryard9: 6 circles): bench NOT in the map, locker NOT in the map, bot_bay in the map
```

Each entry is circle centres in the map / circles the solid makes.

**Forced crossings, Haul Bug with a body and steering on:**

| Solid | run 1 | run 2 |
|---|---|---|
| Parked rocket (hull) | 21 frames under hull lower than 1.2 m (lowest **0.03 m**) | 18 frames (lowest **0.19 m**) |
| Locker (known fault) | 7 frames, depth 0.54 | 8 frames, depth 0.09 |
| Bot Bay back, side, third body (in the map) | 0 | 0 |
| Bay lamp post (in the map) | 0 | 0 |

- **The ship's track, run 1:** `(2.4,-4.4) (1.7,-2.8) (1.4,-1.2) (1.1,0.7) (0.7,2.5)`. The ship's centre is at (0, -0.7). The bug passed 1.1-1.4 m from the rocket's axis, under hull that comes down to 3 cm above the ground: straight through the rocket's lower body.
- The bay walls and the lamp post, which are in the map, were steered round every time. That is the control.

## The new fault: the parked rocket is solid for Lumi but not an obstacle for robots

**Cause, read in the code:**
- `HubHop` parks the ship as `HubHop/ParkedShip` and gives it one static body, `ShipSolid` (`planet/sites/hub_hop.gd:383-420`, "[v15qa] the parked rocket is solid"). That body is a `ConcavePolygonShape3D` of the hull's triangles within 4.6 m of its middle.
- The robots' map is built only from `SitePrefab` colliders (`OrbitCrews._watch_sites`), `FarYard._block` and the Fabricator. The ship is under `HubHop`, not under any of them, so it gets no circles.
- Nothing about this is specific to Garden Row. Any pad with the rocket parked on it has the same gap; that is every base Lumi has flown to, and home once the shuttle is built. That is inferred from the code, not run at the other bases.

**Effect:** near Lumi, a Haul Bug whose way runs over the pad drives through the rocket. The pad is
where Lumi lands, and the depot is 9 m from the pad's middle, so such trips are likely. In the 240 s
natural lane, none happened.

**Regression:** a measured repro. The command above prints, at `c11b84d9`:
`FAULT cross: a Haul Bug drove through HubHop/ParkedShip/ShipSolid`, together with the hull-height
line. No GUT test: the map has no registration call for a parked ship to drive, and the hull exists
only in the built world.

**Possible fix, not applied (production files are out of scope):**
- register `"ship"` circles in `HubHop.park` / `_climb_out`, for example one circle of about 2 m at the pad's middle;
- clear them on lift-off, where the solid goes.

## Notes

- **The known Locker / bench map fault** shows here because the restore builds all three machines in one frame. A Continue fixes it (CHECK-verdance-gantry_works-reloaded).
- **The Workbench is missing from the yard-solids list.** I did not find out why. The lane's geometry check still covers it, through the FarYard model, as "bench".
