# CHECK-verdance-garden_row-live

Garden Row (Verdance site 9, the Windpump), played live. The Workbench and Bot Bay are bought
with a real E at their marked spots. The base is woken with a real E at the Windpump. Then the
Locker is bought with a real E. The base was traced 1.5 s after the wake's E and again after the
Locker. Snapshot `c11b84d9`, branch `ext/claude-check-verdance-garden_row-live`. Headless. No seed
(default world).

**Result: one fault**, the same cause as CHECK-verdance-gantry_works-live, seen here in a player's
own order. The Locker is the last machine bought, and it never enters the base's robot obstacle
map. The wake, the three paid builds, the prompts, reach and the walk grid all pass.

## Commands

```
godot --headless --path . -s res://tools/claude/check_probe.gd -- --fresh --orbit --no-intro --hop-skip \
  --chk-site=9 --chk-state=live --chk-locker --chk-lane=240 --time-scale=4 --crew-debug
godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_claude_check_garden_row_live.gd -gexit
```

The probe is `tools/claude/check_probe.gd` + `check_steps.gd`, with these additions for this check:
- the builds are real E presses, through `_build_real`;
- `--chk-locker` buys the Locker after the wake;
- an input watch runs after the wake's E;
- the lane checks by geometry whether a robot stands inside a machine's solid box, without trusting the robots' map.

The log is `CHECK-verdance-garden_row-live_logs/live.txt`.

**Simulated:**
- the clean count (`clean_best` = 4);
- the robot step: a Scoopie and a Haul Bug from `SphereCrew.spawn`, before the wake;
- the wallet, topped up before each purchase.

## Live steps (pass)

| Step | Prompt Lumi saw | Result |
|---|---|---|
| E at the bench spot | `E   Build here: Workbench  (150 cubes)` | built, -150 cubes |
| E at the Bot Bay spot | `E   Build here: Bot Bay  (450 cubes · 20 parts)` | built, -450 cubes |
| E at the Windpump, 3.0 m from its foot | `E   Wake the Windpump  (600 cubes · 30 parts)` | woken, one `woke` signal; cubes +2400 (-600 paid, then the +3K gift), parts -30; level 2, bases 2/6 |
| A second E, same spot, after the during-wake trace | none: the woken landmark's spot is off | nothing; still one `woke` signal |
| E at the Locker spot | `E   Build here: Locker  (600 cubes · 120 parts)` | built, -600 cubes |

Lumi's input stayed on through the wake (input watch: no change in 15 s).

## Trace during the wake and after the Locker

- **Prompts:**
  - Rocket 7/8 during the wake: one spot offered "scatter crumbs for the birds", because a pigeon was in reach. 8/8 after the Locker.
  - Locker 8/8 (Build here), then 7/7 (open locker).
  - Bot Bay 6/6, Workbench 8/8.
  - The bin is walked into, so it has no E of its own.
- **Walk grid:** every station's E disc is joined to the rocket's E point. 17 678-17 690 of about 17 700 free cells within 48 m are joined.
- **Windpump foot:** reachable, with 82 joined cells. No E after the wake, by design.
- **Lane, 240 game s at 4x:** 3 hexes worked, 7 bales cashed (42.3 cubes), unloads 0.0 m from the depot. No `[crew]` stall or no-path lines.

## The fault: the last machine bought stays out of the robots' obstacle map

After the Locker's rise (2 s later), the robots' map at each machine's centre was:

```
bench    built, scale (1,1,1): inside true   (faryard9 has 7 circles)
locker   built, scale (1,1,1): inside false  (faryard9 has 7 circles)
bot_bay  built, scale (1,1,1): inside true
```

`FarYard.build()` calls `_block(i)` while the new machine is at scale (1, 0.05, 1), at the start of
its 0.5 s rise. `SphereObstacles` drops boxes under 0.9 m tall, so the new machine is left out.
- A machine gets into the map only when a later build runs `_block` again after its rise. Here, the Workbench got in when the Bot Bay was bought.
- So the last machine bought stays out until a load or a yard rebuild. That is usually the Locker, which is optional and not in the chain.
- In CHECK-verdance-gantry_works-live the bench stayed out only because that probe built the bench and the Bot Bay in the same frame (a simulated shortcut). This run shows the order a player uses.

**Regression:** `tests/test_claude_check_garden_row_live.gd` drives the real `FarYard._stand` and
`build`: the bench, a 0.8 s pause, then the Locker. At `c11b84d9` the bench assert passes and the
Locker assert fails (1 circle in `faryard9`).

## Notes, not counted as this check's fault

- **Single-look incursions, 1 look of 240 each.** At these moments the robots' map did contain the machine; the avoidance just let the robot cut the corner. This is crew steering, not the map fault.
  - Scoopie inside the Bot Bay's side wall box at t 46 (box-local -1.05, -0.13 of half 1.50, 0.25).
  - Haul Bug clipping the bench's end at t 96 (box-local -0.73, -0.17 of half 0.85, 0.45), on its way to the depot.
- **Probe correction carried from the Gantry check:** that probe pressed its second E after the trace had moved Lumi back to the rocket, so it was not a landmark check. This probe puts him back at the landmark first.
