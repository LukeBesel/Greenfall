# CHECK-verdance-bus_depot-sleeping

Verdance, Bus Depot (site 5, off the main route), **asleep**: Lumi lands by rocket and nothing is woken.
The yard is traced unbuilt, then with its three machines built free (SIMULATED). Snapshot `c11b84d9`,
headless, no seed. Coordinates are pad-centred (site-local z + 6.5).

Result: Lumi's side passes. **New fault in the robots' lane: the Haul Bug drives straight through the
rocket parked on the pad**, on every leg between its bales (south) and its drop point (north). There is
an isolated GUT regression that fails at c11b84d9.

## Commands
- `godot --headless --path . -s res://tools/claude/check_probe.gd -- --fresh --orbit --no-intro --hop-skip --chk-site=5 --chk-state=sleeping --chk-track` (`check_probe.log`, 4 min)
- `godot --headless --path . -- --fresh --orbit --no-intro --orbit-hop=5 --hop-skip --faryard-reach --faryard-reach-quit` (`faryard_reach.log`): PASS
- `godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_claude_check_bus_depot_sleeping.gd -gexit`: 2/3 pass. The fault test fails by design; the two controls pass.

## Lumi's side (pass)
| Thing | Unbuilt | Built |
|---|---|---|
| Rocket E | 8/8 | 8/8 |
| Last Bus E spot, foot (22.4, -32.0), 39.1 m out | 5/5 (3 starts not open ground); prompt `Last Bus: asleep. Clean hexes here to wake the Last Bus: 0 / 4` | same |
| Workbench spot / model | 7/7 (`Build here: Workbench (150 cubes)`) | 7/7 |
| Locker E (6.9, 6.7) | 8/8 | 6/6 (from +x its own body) |
| Bot Bay E | 8/8 | 7/7 (from +x its own back wall) |
| Bin (-8.0, 5.2) | 8/8 | 8/8 |
| Pad | 7/7, against the ship | 7/7 |

## The fault: a Haul Bug through the parked rocket
- Lane (150 game s, x4): 1 hex worked, 4 bales sold, no stalls, 0 samples in an obstacle circle.
- The Haul Bug's bales lay south of the pad (about (1..4, -7..-9)) and its drop point is (-8.0, 8.5),
  so each trip crosses the pad. Track (every 0.5 game s), samples nearest the pad centre on each of
  5 legs: 1.15 m (t 42.0), 0.83 m (t 47.5), 1.49 m (t 70.0), 0.45 m (t 75.5), 0.20 m (t 131.0).
  The ship's hull reaches 0.9-2.2 m from the pad centre (measured at Bus Depot restored), and Lumi's
  walk-ins stop against it 2-4 m out, so the robot goes through the ship.
- The earlier Bus Depot checks show the same (closest pass to the rocket 0.6 m restored, 0.1 m live).
  It went unflagged because the lane's "inside" count reads the crew's own circles.
- The crew's obstacle circles near the pad (`circle` lines) hold the name-sign posts, the bin, the
  yard posts and the Bot Bay, and **nothing on the pad**.
- Cause (read in the code): the parked rocket's solid (`HubHop.set_solid`, the [v15qa] PROP body,
  planet/sites/hub_hop.gd) is under `HubHop/ParkedShip`. The crew takes obstacles only from SitePrefabs
  (`orbit_crews.gd` `_watch_sites`) and the far yard root (`far_yard.gd` `_block`), and robots are
  kinematic, so nothing stops them. A guess, not verified: any pad with a parked rocket and a lane
  across it shows this, the home pad included if its rocket is parked the same way.
- Possible fix, not applied: give the crew circles for the parked ship (`crew.set_obstacles("ship", ...)`
  when it parks, cleared when it lifts), or block the pad's cells.

**Isolated regression:** `tests/test_claude_check_bus_depot_sleeping.gd`.
- A real tier-1 `ShipModel` parked at the pad with its real solid (`HubHop.set_solid`). One `SphereBot`
  set up as a Haul Bug, its swarm holding the circles the crew held within 12 m of that pad. It drives the
  logged leg from (-5.97, 10.28) to the bale at (3.82, -8.83) at 60 fps. Each step its body (a 0.45 m ball,
  0.5 m up) is tested against the ship's solid.
- Result: it arrives in 6.5 s, passing 0.63 m from the pad centre with **84 steps (1.4 s) inside the
  ship's solid**, first at (-1.55, 1.66).
- Controls: a body at the pad centre hits the solid (the measure works). A leg 8 m past the pad: 0 steps.
- After a fix, the test's OBST list must also take the ship's circles from the fix's source.

Not related: the #98 far-bench fault (the Workbench here is built free through `FarYard.build`, and the
Haul Bug passed it 3.9 m away).
