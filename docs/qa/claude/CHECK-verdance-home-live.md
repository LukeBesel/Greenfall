# CHECK-verdance-home-live

The home landing yard (Verdance site 0) built up in play. Snapshot `c11b84d9`, branch
`ext/claude-check-verdance-home-live`. Headless. No seed (default world).

The steps, in a player's order:
- the bench is repaired (`Camp.repair_bench`, the opening's own moment);
- each yard build is bought, one at a time, through `HubBuilds.build`, the call the workbench Hub tab's button makes: Signal Tower, lean-to, generator, lamps, the hub to level 2 (`Hub.upgrade`, paid), CD player, Locker, camera bot, nursery, then the Bot Bay (its gate is one clean hex, which the lane's Scoopie cleaned in about 20 s);
- a Scoopie and a Haul Bug work the yard through all of it.

Home has no wake. "Live" here means the yard as it is bought, checked during and after the builds.

**Result: one fault, new.** Lumi's side passes: every station is reachable, joined to the pad and
offers its own E, and every build went through. But the robots' obstacle map at home holds only the
town prefab (`site0`). These home yard solids are not in it:
- the Signal Tower;
- the Locker;
- the Bot Bay's three walls;
- the landing pod.

A loaded Haul Bug heading home drove through the Signal Tower in 2 of 2 runs, through the Bot Bay's
back wall in 1 of 2, and clipped the pod in 2 of 2. The control, the Workbench, is in the map, and
the bug steered round it in 2 of 2.

This is not the far-yard timing fault already on #98 (CHECK-verdance-gantry_works-live). That one is
about when `FarYard._block` runs. Here, no code registers the home machines at all. The cause is
below.

## Commands

```
godot --headless --path . -s res://tools/claude/check_probe.gd -- --fresh --orbit --no-intro \
  --chk-site=0 --chk-state=live --chk-cross --chk-lane=240 --time-scale=4 --crew-debug
# repeat run (lane 60 s):
godot --headless --path . -s res://tools/claude/check_probe.gd -- --fresh --orbit --no-intro \
  --chk-site=0 --chk-state=live --chk-cross --chk-lane=60 --time-scale=4
```

The probe is `tools/claude/check_probe.gd` + `check_steps.gd`, with these additions for this check:
- **`_home_live`:** the builds above. 2 s after each build, every new tall solid near the yard is checked: are its circles' centres in the robots' map, and is a robot inside it?
- **`_yard_solids` / `_solids_report`:** every StaticBody3D within 30 m of the pad that is not part of the site prefab and is tall enough for `SphereObstacles` (its own `_circles_of`, `MIN_H` 0.9 m). For each, the probe reports whether its circle centres are in any `crew._site_obs` key, and whether its route cell is blocked.
- **`--chk-cross` (`_cross_tests`), SIMULATED teleport:** when the Haul Bug is carrying a bale home (mode `to_depot`), it is put 5 m beyond a solid, on the line from the depot drop through the solid's centre. Every physics frame for up to 10 game s, the probe records whether its centre is inside the solid's box, and how deep: 0 is the edge, 1 is the middle. The Workbench is the control.
- **The lane's by-geometry inside check** now also covers these home solids.
- **Probe correction:** after a trace the probe used to put Lumi back on the rocket spot. At home before the shuttle, that spot is hidden and parked 1.8 km off the yard. Robots get bodies, and so steering, only near Lumi. He now goes to the pad's middle instead. See "Correction" below.

Logs: `CHECK-verdance-home-live_logs/live_run3.txt` (lane 240 s), `live_run4.txt` (repeat).

**Simulated:**
- the lane's Scoopie and Haul Bug, from `SphereCrew.spawn`;
- the wallet;
- the tutorial flags;
- the story flags `first_sprout` and `shuttle_plans`;
- the cross tests' teleport.

Not tried, by design:
- the compost press: `HubBuilds.listed` hides it while AutoGrow is on;
- the shuttle: on Verdance the first rocket is built on Garden Row's pad, so it is hidden here.

## Builds (pass)

Every build returned true with an empty block reason:
- signal_tower, shack, generator, lamps, radio, locker, camera_bot, nursery, bot_bay;
- `Hub.upgrade` 1 -> 2.

Yard after: `shack,generator,lamps,radio,locker,camera_bot,nursery,bot_bay`.

## Trace after the builds (pass)

| Station | pad-local (m) | own E offered | walk grid in E disc, joined |
|---|---|---|---|
| Signal Tower ("boost the signal tower", 900 cubes · 60 parts) | 9.4, -1.0 | 7/7 | 47/47 |
| CD player | 5.0, 6.0 | 8/8 | 37/37 |
| Locker ("open locker") | 7.6, 6.7 | 8/8 | 46/46 |
| Bot Bay ("open the Bot Bay") | 6.0, 14.1 | 6/6 | 70/70 |
| Trash bin (upgrade E) | -8.0, 5.2 | 7/7 | 19/19 |
| Workbench | -8.0, 14.0 | 6/6 | 64/64 |
| Water Tower foot | 14.7, -40.6 | no E at home (by design) | 63/63 |

- **Walk grid:** 23 136 of 23 140 free cells within 48 m are joined, flooded from the pad's middle (0, 6.5). There is no rocket at home before the shuttle.
- **Lane, 240 game s at 4x, Lumi at the pad:**
  - 3 hexes, 7 bales (12.0 cubes), unloads 0.0 m from the home depot.
  - No robot inside a building or a yard solid, and no `[crew]` stall or no-path lines.
  - In its own work, the Haul Bug did not happen to cross the unmapped solids in this run.

## The fault: the home yard's machines are not in the robots' obstacle map

The yard solids and the robots' map, after the builds (run 3; run 4 is the same):

```
Globe/.../BinBody (-8.0, 5.2) 0/1          Globe/Depot/@StaticBody3D (-8.0, 8.5) 0/1
SignalTower/@StaticBody3D (9.4, -1.0) 0/1  LockerCabinet/LockerSolid (8.5, 6.7) 0/1
BotBay/BayBack 0/1   BotBay/BaySide 0/1   BotBay/@StaticBody3D 0/1
CrashSite/LandingPod/PodBody (0.0, 16.3) 0/1          map keys ["site0"]
```

Each entry is circle centres in the map / circles the solid makes. No route cell under any of them
is blocked.

**Forced crossings, Haul Bug with a body and steering on:**

| Solid | run 3: frames inside, deepest | run 4 |
|---|---|---|
| Signal Tower | 9, **0.71** | 9, **0.35** |
| Bot Bay back wall | 0 (went round) | 6, **0.67** |
| Bot Bay side, Bot Bay third body | 0 | 0 |
| Locker | 0 | 0 |
| Landing pod | 8, 0.18 | 8, 0.13 |
| CONTROL Workbench (in `site0`) | 0, steered round it | 0 |

In run 3, the Signal Tower track is a straight line through the tower:
`(10.6,-1.7) (9.1,-0.6) (7.9,0.3)`, centre at (9.4, -1.0). The control's track bends round the bench:
`(-7.0,19.6) (-6.5,18.3) (-6.3,16.5)`.

**Cause, read in the code:**
1. The globe crew's building obstacles come from only three callers of `SphereCrew.set_obstacles`:
   - `OrbitCrews._watch_sites` / `_on_site_rebuilt` (`planet/orbit/orbit_crews.gd:257-279`), with the colliders under each `SitePrefab`;
   - `FarYard._block` (`planet/sites/far_yard.gd:532`);
   - `BotFabricator` (`robots/fabricator/bot_fabricator.gd:179`).
2. The home yard's machines are not under the site prefab:
   - `Camp` adds `LockerCabinet` and `BotBay` with `world.add_child` (`systems/camp/camp.gd:152-157`);
   - their walls are `YardArt.solid` bodies;
   - the Signal Tower is the world's `SignalTower` node (`story/signal_tower.gd:81`);
   - the pod is under `CrashSite`.
3. So they never get circles. This holds in every state, not only after a purchase in play: restored and reloaded saves build the same nodes.
4. CHECK-verdance-home-restored passed because it checked the E points against the map, not the machines' centres, and no robot happened to go through.

**Effect:** robots steer only round circles (`SphereBot` uses `swarm.obstacles_near`). Near Lumi,
a Haul Bug whose way home runs past the Signal Tower, the Bot Bay or the pod drives into them
visibly. Nothing is cut off for Lumi: robots have no collider against him.

**Regression:** a measured repro. A GUT test is impractical here: there is no registration call to
drive, and the solids exist only in the built world (Camp + the globe). The probe command above
exits 0 with these `FAULT` lines at `c11b84d9`:
- `home live: <solid> is not in the robots' obstacle map`, for each of the Signal Tower, the Locker and the three Bot Bay bodies;
- `cross: a Haul Bug drove through ...`.

The control line shows the bench in the map and steered round.

**Possible fix, not applied (production files are out of scope):**
- in `OrbitCrews`, register a `"home_yard"` key from the home yard's machines when they are built or shown (`YardBuilds.events.built`, the Signal Tower's raise); or
- parent those machines under one node and pass that node to `SphereObstacles.circles`.

The bin and the depot body are probably meant to stay off the map, because haulers must reach the drop.

## Correction to CHECK-verdance-home-sleeping (same helper, earlier today)

That check's lane ran after a trace had put Lumi on the hidden home rocket spot, 1.8 km off the
yard. So its Scoopie and Haul Bug had no bodies: unit records with no steering. Its numbers are
correct for robots working away from Lumi:
- 2 hexes, 7 bales, unloads at the depot, no stalls.

But "nothing inside a building or machine" was not a test of steering there. The probe fixed here
puts Lumi at the pad's middle. CHECK-verdance-home-restored is not affected: its rocket was built
and visible at the pad.
