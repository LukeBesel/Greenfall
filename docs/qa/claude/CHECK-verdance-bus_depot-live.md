# CHECK-verdance-bus_depot-live

Verdance, Bus Depot (site 5), **live**: the base is woken by a real E key press at the Last Bus. Traced
before the wake, during it and after it. Snapshot `c11b84d9`, headless, no seed. Result: **pass**.
Coordinates are pad-centred (site-local z + 6.5).

## Command
`godot --headless --path . -s res://tools/claude/check_probe.gd -- --fresh --orbit --no-intro --hop-skip --chk-site=5 --chk-state=live`
(`check_probe.log`; earlier runs `check_probe_run1.log` and `check_probe_run2_grazes.log`, and the solids
at the graze points in `spot_lane.log`: `--chk-state=spot "--chk-spot=-5.13,-24.09;..." --chk-spot-r=0.3`).
FORCED: the steps before the wake. SIMULATED: the wallet, and the lane's Scoopie + Haul Bug.

## Results
- Before the wake, walk-ins: rocket 8/8, Last Bus E 5/5, Locker 7/7, Bay 7/7, bin 8/8, bench 7/7, pad 7/7. Three of the landmark's start points were not open ground.
- The Last Bus foot is at (22.4, -32.0), 39 m from the pad. Lumi stood 9.5 m from it. The prompt reads `Wake the Last Bus (600 cubes · 30 parts)` and the landmark is the nearest E entry.
- One E press wakes the base in 0.11 s, charged once: 600 cubes and 30 parts. The +250 parts gift lands in the same frame and was counted back, so the first run's "-220 parts" was a probe artifact.
- Lumi was not shoved and has no collider in his body. All stations stay up through t+8 s, with no second wake prompt.
- After the wake, every walk-in count is the same as before.
- Lane (150 game s, samples every 0.5 s): 2 hexes worked, 5 bales sold, no 10 s stall.
  - Deep-inside count, by the game's own `--bot-motion` rule (centre within 0.7 r of a building circle): 0.

Observation (not counted as a fault): the Haul Bug crosses Bus Depot's **fuel island**, a
`BusDepot.fuel_island` solid of 1.6 x 2.2 x 6.0 m at pad-centred (-5.8, -24.2), in 3 runs out of 3.
One sample had it at (-5.77, -24.15), the middle of the box, inside the real collider
(`Character/Solids`). The island is tiled by two circles of r 1.70 m, 3 m apart. The middle lies 0.86 r
from both, so the game's 0.7 r rule does not count it. Visually the bot passes between the two pumps,
over the 0.2 m plinth under the canopy. For Lumi the whole island is a 2.2 m wall. In run 2 there was
also a 0.13 m graze into a street furniture box at (-4.3, -13.9).
