# CHECK-verdance-gantry_works-reloaded

Gantry Works (Verdance site 7) was restored, with its yard bought and a Scoopie and Haul Bug
working. It was saved, then Continued in a new process. Snapshot `c11b84d9`, branch
`ext/claude-check-verdance-gantry_works-reloaded`. Headless. No seed (default world).

**Result: pass.** On the first playable frame after the Continue, the base is the same as at the
save. Every station is reachable and offers its own E. The lane carries on with the same robots.
The reload also puts the Workbench and Locker back into the robots' obstacle map. Before the save
they were missing, which is the fault in CHECK-verdance-gantry_works-live and
CHECK-verdance-garden_row-live.

## Commands

```
godot --headless --path . -s res://tools/claude/check_probe.gd -- --fresh --chk-save --orbit --no-intro --hop-skip \
  --save-dir=chk_ca_gw --chk-site=7 --chk-state=reloaded --chk-lane=240 --time-scale=4 --crew-debug
godot --headless --path . -s res://tools/claude/check_probe.gd -- --orbit --no-intro --hop-skip \
  --save-dir=chk_ca_gw --chk-site=7 --chk-state=reloaded --chk-lane=240 --time-scale=4 --crew-debug
```

The probe is `tools/claude/check_probe.gd` + `check_steps.gd`, with a `machine-map` line added: each
built yard machine's centre, checked against this base's robot obstacle map. Logs are
`CHECK-verdance-gantry_works-reloaded_logs/save.txt` and `load.txt`.

**Simulated:**
- the restore: a free wake, the three machines built free in one frame, level 5, prefab state 5 / 1.0;
- the lane robots, from `SphereCrew.spawn`;
- the wallet.

The save and the Continue are the game's own.

## Before the save

- **Robots' obstacle map:** 6 circles in `faryard7`. The bench and the Locker are not in it; the Bot Bay is. The cause is the one known from the live checks.
- **Lane, 240 game s at 4x:**
  - 2 hexes, 7 bales (42.0 cubes), unloads 0.0 m from the depot.
  - No robot inside a machine's solid by geometry, and none inside a building.
  - The Haul Bug idled 1.2-1.5 m from the bench centre several times. That is just outside the bench's 0.85 m half-length.

## After the Continue

**Timeline:**
- **Under the loader** (8.3-10.2 s after boot): level 2 and no robots, then level 5. The same short `_apply_saved` step as at Garden Row; the player does not see it.
- **First playable frame** (15.0 s): woken, level 5, yard `bench,locker,bot_bay`, both robots by name, rocket at site 7, bases 2.
  - Cubes 10 000 368.76 and parts 10 000 001.00, exactly as saved (+0.00).

**Robots' obstacle map:** 8 circles in `faryard7`. Bench, Locker and Bot Bay are all in the map. `FarYard._make` runs `_block` on full-size models.

| Station | pad-local (m) | own E offered | walk grid in E disc, joined to the rocket |
|---|---|---|---|
| Rocket | 0.0, 0.0 | 8/8 | 18/18 |
| Locker ("open locker") | 6.9, 6.7 | 5/5 | 50/50 |
| Bot Bay | 6.0, 14.1 | 6/6 | 56/56 |
| Workbench | -8.0, 14.0 | 8/8 | 86/86 |
| Bin | -8.0, 5.2 | (walk-in) | 65/65 |
| Gantry Crane foot | 23.0, -33.8 | no E after the wake (by design) | 68/68 |

- **Walk grid:** 16 079 of 16 110 free cells within 48 m are joined to the rocket.
- **Lane, 240 game s:**
  - The same `haulbug:Rivet-1` and `scoopie:Bolt-0`.
  - 3 hexes, 8 bales (48.1 cubes), unloads 0.0 m from the depot.
  - Nothing inside a machine or building, nothing parked on an E point, and no `[crew]` stall or no-path lines.

## Notes

- **The Locker's E disc** has 50 free cells after the reload (72 when unbuilt in the live check). Its solid now stands, so this is expected.
- **Lumi's position:** saved at (0, 0), on the rocket's E anchor inside the ship, where the probe had left him. After the load he was pushed out to (4.5, 3.0). This comes from the probe, as at Garden Row.

No regression test: nothing failed in this state. The map fault this reload heals is covered by
`tests/test_claude_check_gantry_works_live.gd` and `tests/test_claude_check_garden_row_live.gd` on
their branches.
