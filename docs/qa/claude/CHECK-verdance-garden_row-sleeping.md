# CHECK-verdance-garden_row-sleeping

Garden Row (Verdance site 9, the Windpump) asleep, as Lumi finds it when he lands: nothing built,
level 1, the wake chain at its first step. Snapshot `c11b84d9`, branch
`ext/claude-check-verdance-garden_row-sleeping`. Headless. No seed (default world).

**Result: pass.** Every build spot, the bin, the Windpump and the rocket are reachable from the
rocket and offer their own E. A real E at the sleeping Windpump does not wake it and charges
nothing. It shows the current step as a toast. A Scoopie and Haul Bug clean and sell here while
the base sleeps, and their cleaning counts toward the wake.

## Commands

```
godot --headless --path . -s res://tools/claude/check_probe.gd -- --fresh --orbit --no-intro --hop-skip \
  --chk-site=9 --chk-state=sleeping --chk-lane=240 --time-scale=4 --crew-debug
godot --headless --path . -- --fresh --orbit --no-intro --orbit-hop=9 --hop-skip --faryard-reach --faryard-reach-quit
```

The probe is `tools/claude/check_probe.gd` + `check_steps.gd`, from the CHECK-verdance-home-sleeping
branch, with one addition: `_poke_asleep`. At a sleeping far base, Lumi stands at the first free
spot round the landmark where its E is the nearest one, and the probe presses a real E
(`InputEventKey`). It then checks that the base did not wake, the wallet did not change, and a
toast came. The probe also prints the wake steps before and after the lane.

Logs: `CHECK-verdance-garden_row-sleeping_logs/sleeping.txt`, `faryard_reach.txt`.

**Simulated:**
- the lane's Scoopie and Haul Bug, from `SphereCrew.spawn` at the Bot Bay's build point (the bay itself is not built);
- the wallet, topped up to 1e7 (the prompts show the prices either way);
- the opening's brief and tutorial flags, marked done.

The hop (`--hop-skip`) is the game's own.

## Trace

| Station | pad-local (m) | own E offered | walk grid in E disc, joined to the rocket |
|---|---|---|---|
| Rocket ("choose where to fly") | 0.0, 0.0 | 8/8 | 18/18 |
| Workbench spot ("Build here: Workbench (150 cubes)") | -6.3, 14.0 | 8/8 | 110/110 |
| Locker spot ("Build here: Locker (600 cubes · 120 parts)") | 6.9, 6.7 | 8/8 | 72/72 |
| Bot Bay spot ("Build here: Bot Bay (450 cubes · 20 parts)") | 5.8, 14.1 | 8/8 | 83/83 |
| Bin (walk-in) | -8.0, 5.2 | - | 65/65 |
| Windpump ("asleep. Clean hexes here to wake the Windpump: 0 / 4") | -18.8, -33.6 | 6/6 | 82/82 |

- **Walk grid:** 17 714 of 17 724 free cells within 48 m are joined to the rocket.
- **`--faryard-reach`:** PASS for the bin and every spot, both unbuilt and with all three built.
- **E at the sleeping Windpump, 3.0 m from its foot:**
  - not woken;
  - cubes +0.00, parts +0.00;
  - one toast: "Clean hexes here to wake the Windpump: 0 / 4";
  - no screen opened, and the steps were unchanged.
- **Lane, 240 game s at 4x:**
  - 2 hexes worked, 7 bales cashed (12.0 cubes), unloads 0.0 m from this base's depot.
  - Nothing inside a building, nothing parked on an E point, and no `[crew]` stall or no-path lines.
  - **Wake steps:** before the lane, clean was 0/4 and robot 0/1. After it, clean was 1/4 and robot 1/1 done. The simulated robots count for the robot step, so this step being done is a probe effect.

## Notes, not faults

- **The Haul Bug crosses unbuilt build spots.** It passed 0.27 m from the Workbench spot's E point and 1.4 m from the Bot Bay's, each for one look, on its way to bales. Nothing stands there yet. Once those machines are bought, the known obstacle-map fault on #98 applies (CHECK-verdance-gantry_works-live / garden_row-live).
- **Log noise on arrival:** one `ERROR: Lambda capture at index 0 was freed` at `player/lumi_idle.gd:176`, right after the hop.
  - The cause, read in the code: `LumiIdle.scan_around`'s animal entry captures the old area's `Fauna` node, and the hop frees that node.
  - The lambda already guards with `is_instance_valid(fa)` and returns null, so the look just ends. Only the engine's error line is printed.
  - Harmless; it could use a `WeakRef`, as `_node_pos` does.

No regression test: nothing failed.
