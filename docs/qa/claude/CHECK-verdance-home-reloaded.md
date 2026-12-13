# CHECK-verdance-home-reloaded

The home landing yard (Verdance site 0), fully built and levelled to 5, with a Scoopie and a Haul
Bug working. It was saved, then Continued in a new process. Snapshot `c11b84d9`, branch
`ext/claude-check-verdance-home-reloaded`. Headless. No seed (default world).

**Result: the reload passes. The two robot-map faults found earlier today come back unchanged.**

**The reload:**
- On the first playable frame after Continue, the yard, level, robots, rocket and wallet match the save exactly.
- Every station is reachable, joined to the rocket and offers its own E.
- The same two robots go on working and selling.

**The two faults, both still there after the reload:**
- The home yard's machines are not in the robots' obstacle map (CHECK-verdance-home-live).
- Neither is the parked rocket (CHECK-verdance-garden_row-restored). With the shuttle built, the rocket stands on the home pad too, and a loaded Haul Bug drove through it before the save and after the Continue.

A reload does not heal either fault. That differs from the far yard's timing fault, which a reload
does fix (CHECK-verdance-gantry_works-reloaded).

## Commands

```
godot --headless --path . -s res://tools/claude/check_probe.gd -- --fresh --chk-save --orbit --no-intro \
  --save-dir=chk_ca_home --chk-site=0 --chk-state=reloaded --chk-cross --chk-lane=240 --time-scale=4 --crew-debug
godot --headless --path . -s res://tools/claude/check_probe.gd -- --orbit --no-intro \
  --save-dir=chk_ca_home --chk-site=0 --chk-state=reloaded --chk-cross --chk-lane=240 --time-scale=4 --crew-debug
```

The probe is `tools/claude/check_probe.gd` + `check_steps.gd`, from CHECK-verdance-gantry_works-restored,
with these changes:
- the crossing test now uses the hub's own robots when there are any (after a Continue, the loaded ones), and spawns new ones only when there are none;
- the bin and depot bodies are noted, not counted, in the lane's inside check, because haulers unload into the bin.

Logs: `CHECK-verdance-home-reloaded_logs/save.txt`, `load.txt`.

**Simulated:**
- the restore: every `YardBuilds` machine marked built with its `built` event (lean-to, generator, lamps, compost press, CD player, Locker, camera bot, nursery, Bot Bay, shuttle);
- the lane's robots, from `SphereCrew.spawn`, before the save;
- the wallet;
- the crossing teleports.

The level is the game's own: `Hub.upgrade()` from 1 to 5, paid. The save is `SaveManager.save_game`,
and the Continue is a new process on the `--orbit` path.

## The reload (pass)

| Fingerprint | saved | first playable frame (13.6 s after boot) |
|---|---|---|
| level | 5 | 5 |
| yard | shack,generator,lamps,composter,radio,locker,camera_bot,nursery,bot_bay,shuttle | same |
| robots | haulbug:Rivet-1, scoopie:Bolt-0 | same |
| rocket | built, at site 0 | same |
| cubes / parts | 10 000 927.22 / 10 000 003.00 | +0.00 / +0.00 |

- **Under the loader** (8.7 s after boot), there are no robots yet. They are in by the first playable frame.
- **Lumi** was saved at (0, 0), on the rocket's E anchor inside the ship. The probe put him there. After the load he was pushed out to (4.5, 3.0), as in the earlier reloaded checks.

## Trace after the Continue (pass)

| Station | pad-local (m) | own E offered | walk grid in E disc, joined to the rocket |
|---|---|---|---|
| CD player | 5.0, 6.0 | 8/8 | 37/37 |
| Locker ("open locker") | 7.6, 6.7 | 7/7 | 37/37 |
| Bot Bay ("open the Bot Bay") | 6.0, 14.1 | 6/6 | 55/55 |
| Trash bin (its upgrade E) | -8.0, 5.2 | 7/7 | 19/19 |
| Rocket ("choose where to fly") | 0.0, 0.0 | 8/8 | 18/18 |
| Workbench | -8.0, 14.0 | 6/6 | 57/57 |
| Bin (walk-in) | -8.0, 5.2 | - | 65/65 |
| Water Tower foot | 14.7, -40.6 | no E at home (by design) | 63/63 |

- **Walk grid:** 22 977 of 22 981 free cells within 48 m are joined.
- **Lane after the Continue, 240 game s at 4x:**
  - the same `Rivet-1` and `Bolt-0`;
  - 2 hexes, 8 bales (13.8 cubes), unloads 0.0 m from the home depot;
  - nothing inside a building or a yard solid, and no `[crew]` stall or no-path lines;
  - the robot list after the lane matches the save.

## The robots' map at home, before the save and after the Continue (the same)

```
BinBody 0/1   Depot body 0/1   HubHop/ParkedShip/ShipSolid 0/9   LockerCabinet/LockerSolid 0/1
BotBay BayBack 0/1, BaySide 0/1, third body 0/1   CrashSite/LandingPod/PodBody 0/1   map keys ["site0"]
```

Each entry is circle centres in the map / circles the solid makes.

**Forced crossings** (a loaded Haul Bug put 5 m beyond a solid, on its way home through it):

| Solid | before the save | after the Continue |
|---|---|---|
| Parked rocket (hull) | **41 frames** under the hull, track `(1.4,-1.9) (0.6,-0.4) (-0.3,1.2)`: 0.6 m from its axis | **32 frames**, track `(0.2,-1.4) (-0.5,0.1)`: 0.5 m from its axis |
| Bot Bay back wall | 5 frames, depth **0.64** | 0 (went round) |
| Locker, Bot Bay side, landing pod | 0 | 0 |
| CONTROL Workbench (in `site0`) | 0, steered round it | 0, steered round it |

The causes are in CHECK-verdance-home-live (the home machines) and CHECK-verdance-garden_row-restored
(the parked rocket):
- the globe crew's map is built only from `SitePrefab` colliders, `FarYard._block` and the Fabricator;
- the Camp machines and `HubHop`'s parked ship are none of those.

A reload re-runs the same registration, so nothing changes. This is new information for this state:
these two faults survive a Continue.

## Notes

- **PowerFx errors:** the four quick `Hub.upgrade()` calls before the save print 7 `SCRIPT ERROR: Left operand of 'is' is a previously freed instance` at `planet/power_fx.gd:43`. This is the PowerFx fault already fixed in Q03 (draft PR #111), not in this snapshot. It was also seen in CHECK-verdance-home-restored. None appeared after the Continue.
- **The Signal Tower** is a HubBuilds build, not a YardBuilds one, so this restore did not raise it. It is covered in CHECK-verdance-home-live.
- **A first Continue run was discarded.** Its crossing test spawned two extra robots instead of using the loaded ones, a probe fault fixed here. That run also had the Haul Bug drive into the Locker (depth 0.10) and all three Bot Bay bodies (0.31-0.65).

No GUT test: the repro is the probe's `--chk-cross` lines, as in CHECK-verdance-home-live.
