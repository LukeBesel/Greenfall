# CHECK-verdance-home-sleeping

The home landing yard (Verdance site 0), as a new game finds it: nothing bought, level 1, an empty
wallet, and the opening's tutorial state left as it is. Snapshot `c11b84d9`, branch
`ext/claude-check-verdance-home-sleeping`. Headless. No seed (default world).

**Result: pass.** The bin, the Workbench and the Water Tower's foot are reachable on foot, with their
own E where they have one. A first Scoopie and Haul Bug clean and sell at the home bin with nothing
in their way.

## Command

```
godot --headless --path . -s res://tools/claude/check_probe.gd -- --fresh --orbit --no-intro \
  --chk-site=0 --chk-state=sleeping --chk-keep-tutorial --chk-keep-money --chk-lane=240 --time-scale=4 --crew-debug
```

The probe is `tools/claude/check_probe.gd` + `check_steps.gd`. Two switches are new here:
- `--chk-keep-tutorial` leaves the brief and tutorial flags as a new game has them;
- `--chk-keep-money` leaves the wallet alone.

The log is `CHECK-verdance-home-sleeping_logs/sleeping.txt`.

**Simulated:** only the lane's Scoopie and Haul Bug, from `SphereCrew.spawn`. A new game has no
Bot Bay yet.

## Trace

| Station | pad-local (m) | own E offered | walk grid in E disc, joined |
|---|---|---|---|
| Trash bin (E entry) | -8.0, 5.2 | 7/7, with an empty prompt: the bin's upgrade E stays silent at 0 cubes | 19/19 |
| Workbench | -8.0, 14.0 | 8/8 | 90/90 |
| Bin (walk-in) | -8.0, 5.2 | - | 65/65 |
| Water Tower foot | 14.7, -40.6 | no E at home (by design); a poster's "read the poster" is in reach from one spot | 63/63 |

- **Rocket:** there is no rocket at home in a new game. The rocket spot is hidden and parked off the yard: `Hub.rocket_built` is false, and the first rocket is built at Garden Row. So the walk grid was flooded from the free cell nearest the pad's middle, (0.0, 6.5).
- **Walk grid:** 23 248 of 23 252 free cells within 48 m are joined.
- **Robots' obstacle map:** the Workbench is in it (2 circles).
- **Lane, 240 game s at 4x:**
  - 2 hexes worked, 7 bales cashed (11.9 cubes at the starting prices), unloads 0.0 m from the home depot.
  - Nothing inside a building or machine, and nothing parked on an E point. The nearest pass was the Haul Bug at 1.47 m from the bench, on its way to the depot.
  - No `[crew]` stall or no-path lines.
  - The Scoopie moved only 16 m in 240 s, working 114 of 120 looks: the start yard's junk is dense.

No regression test: nothing failed.
