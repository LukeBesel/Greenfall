# CHECK-verdance-garden_row-reloaded

Garden Row (Verdance site 9, the first-rocket base), restored, saved, then Continued. Snapshot
`c11b84d9`, branch `ext/claude-check-verdance-garden_row-reloaded`. Headless. No seed (default world).

**Result: pass.** After the Continue, the base comes back as it was saved. Every station is
reachable on foot from the rocket, and its own E is offered round it. The Scoopie and Haul Bug lane
goes on working and selling at this base, and nothing was lost or paid twice.

## Commands

```
godot --headless --path . -s res://tools/claude/check_probe.gd -- --fresh --chk-save --orbit --no-intro --hop-skip \
  --save-dir=chk_ca_gr --chk-site=9 --chk-state=reloaded --chk-lane=120 --time-scale=4 --crew-debug
godot --headless --path . -s res://tools/claude/check_probe.gd -- --orbit --no-intro --hop-skip \
  --save-dir=chk_ca_gr --chk-site=9 --chk-state=reloaded --chk-lane=120 --time-scale=4 --crew-debug
```

Probe: `tools/claude/check_probe.gd` + `tools/claude/check_steps.gd` (header comment lists every
measurement). Logs: `CHECK-verdance-garden_row-reloaded_logs/save.txt`, `load.txt`.

**Simulated** (labelled in the log):
- The restore: `HubPurpose.wake(9, true)`, the Workbench, Locker and Bot Bay built free, level 5, prefab state 5 / 1.0.
- The lane robots: one Scoopie and one Haul Bug from `SphereCrew.spawn` at the Bot Bay's build point, not a paid bay order.
- The wallet: set to 1e7 cubes and parts.

The save and the load are the game's own: `SaveManager.save_game` and a new process on the
`--orbit` Continue path.

## What was traced (before the save and after the Continue: the same numbers)

| Station | pad-local (m) | reach | own E offered | walk grid in E disc, joined to the rocket |
|---|---|---|---|---|
| Rocket (parked ship, "choose where to fly") | 0.0, 0.0 | ship is solid (by design) | 2/2 free spots | 18/18 |
| Locker | 6.9, 6.7 | ok | 4/4 | 50/50 |
| Bot Bay | 6.0, 14.1 | ok | 4/4 | 55/55 |
| Workbench | -8.0, 14.0 | ok | 7/7 | 99/99 before, 85/85 after |
| Bin | -8.0, 5.2 | ok | (walk-in) | 65/65 |
| Windpump foot (landmark) | -18.8, -33.6 | ok | no prompt (woken: none by design) | 82/82 |

- **Walk grid:** 0.5 m cells, 48 m round the pad. 17 618 of 17 628 free cells are joined to the rocket's E point. The 10 that are not lie elsewhere.
- **Lane, 120 game s at 4x, before the save:**
  - Scoopie: 1 hex worked, 88 m travelled.
  - Haul Bug: 3 bales cashed (17.8 cubes), unloads 0.0 m from this base's depot.
  - No robot inside a building, none parked on an E point.
  - No `[crew] no path` or `stall` lines.
- **Lane after the Continue:** the same robots (`haulbug:Rivet-1`, `scoopie:Bolt-0`), 2 hexes, 3 bales (17.8 cubes), no faults.

## The reload, frame by frame

- **Under the loader** (8.2-8.4 s after boot, world still building), site 9 shows briefly as level 2 with no robots. It reaches level 5 at 10.1 s, still under the loader.
  - This is `HubPurpose._apply_saved` setting woken hubs to at least level 2 before the saved levels and the crew come in.
  - The player does not see it.
- **First playable frame** (14.7 s): woken, level 5, yard `bench,locker,bot_bay`, both robots, rocket built and parked at site 9, bases 2.
  - Cubes 10 000 057.83 and parts 10 000 000.00, exactly as saved (+0.00).
- **Lumi's position:** saved at pad-local (0, 0), inside the parked ship, because the probe had put him on the rocket's E anchor. After the load he was pushed out to (4.5, 3.0). This comes from the probe, not from the game.

## Notes, not faults

- **Workbench walk grid, 99 -> 85 cells after the reload:** the 14 cells are still free and joined to the rocket, just fewer. Probably a bale or a robot standing there at that moment. Not chased.
- **Haul Bug idle 44-45 of 60 looks:** one Scoopie makes about 3 bales in 2 game minutes, so it is mostly waiting. That is expected with a 1:1 crew.

No regression test: nothing failed.
