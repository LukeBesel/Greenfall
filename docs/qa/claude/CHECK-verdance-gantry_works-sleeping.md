# CHECK-verdance-gantry_works-sleeping

Gantry Works (Verdance site 7, the Gantry Crane) asleep, as Lumi finds it when he lands: nothing
built, level 1, the wake chain at its first step. Snapshot `c11b84d9`, branch
`ext/claude-check-verdance-gantry_works-sleeping`. Headless. No seed (default world).

**Result: pass.** The bin, every build spot, the crane and the rocket are reachable from the rocket
and offer their own E. A real E at the sleeping crane does not wake it and charges nothing; it shows
the current step as a toast. A Scoopie and Haul Bug clean and sell here while the base sleeps.

## Commands

```
godot --headless --path . -s res://tools/claude/check_probe.gd -- --fresh --orbit --no-intro --hop-skip \
  --chk-site=7 --chk-state=sleeping --chk-lane=240 --time-scale=4 --crew-debug
godot --headless --path . -- --fresh --orbit --no-intro --orbit-hop=7 --hop-skip --faryard-reach --faryard-reach-quit
```

The probe is `tools/claude/check_probe.gd` + `check_steps.gd`, the same as for
CHECK-verdance-garden_row-sleeping (with `_poke_asleep`: a real E at the sleeping landmark). Logs:
`CHECK-verdance-gantry_works-sleeping_logs/sleeping.txt`, `faryard_reach.txt`.

**Simulated:**
- the lane's Scoopie and Haul Bug, from `SphereCrew.spawn` (the Bot Bay itself is not built);
- the wallet, topped up;
- the opening's tutorial flags, marked done.

## Trace

| Station | pad-local (m) | own E offered | walk grid in E disc, joined to the rocket |
|---|---|---|---|
| Rocket ("choose where to fly") | 0.0, 0.0 | 8/8 | 18/18 |
| Workbench spot ("Build here", 150 cubes) | -6.3, 14.0 | 8/8 | 110/110 |
| Locker spot ("Build here", 600 cubes · 120 parts) | 6.9, 6.7 | 8/8 | 72/72 |
| Bot Bay spot ("Build here", 450 cubes · 20 parts) | 5.8, 14.1 | 8/8 | 83/83 |
| Bin (walk-in) | -8.0, 5.2 | - | 65/65 |
| Gantry Crane ("asleep. Clean hexes here to wake the Gantry Crane: 0 / 4") | 23.0, -33.8 | 7/7 | 66/68 |

- **Walk grid:** 16 109 of 16 142 free cells within 48 m are joined to the rocket.
  - At the crane, 2 cells inside its 3 m disc are free but not joined. They are pockets in the crane's own footing.
  - The same 66/68 was seen in CHECK-verdance-gantry_works-live and -reloaded, and the crane is reachable from 7 of 7 spots round it.
- **`--faryard-reach`:** PASS for the bin and every spot, both unbuilt and with all three built.
- **Real E at the sleeping crane, 3.0 m from its foot:**
  - not woken;
  - cubes +0.00, parts +0.00;
  - one toast: "Clean hexes here to wake the Gantry Crane: 0 / 4";
  - no screen opened.
- **The chain here** is clean 4, bench, Bot Bay, robot 1, outposts 1, wake. That is one step more than Garden Row: the outpost.
- **Lane, 240 game s at 4x:**
  - 2 hexes worked, 7 bales cashed (12.0 cubes), unloads 0.0 m from this base's depot.
  - Nothing inside a building, nothing parked on an E point, and no `[crew]` stall or no-path lines.
  - Clean went 0/4 -> 1/4.

## Notes, not faults

- **The Haul Bug idles where the Workbench will stand.** Between sales it waited at pad-local (-6.6..-6.9, 12.6..13.0), 1.0-1.4 m from the bench spot's E point, for two spells of 10 game s (t 80-88, 192-200).
  - That is 1.5-1.8 m from the future bench's centre, just outside its 1.7 x 0.9 m solid.
  - Once the bench is bought, the obstacle-map fault already on #98 (CHECK-verdance-gantry_works-live) decides whether it keeps idling there.
- The `Lambda capture ... freed` line after the hop, seen at Garden Row, did not appear in this run.

No regression test: nothing failed.
