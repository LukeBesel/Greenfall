# CHECK-verdance-signal_heights-sleeping

Verdance, Signal Heights (site 8, hub order 4), **asleep**: Lumi lands by rocket (`--hop-skip`) and nothing
is woken. Snapshot `c11b84d9`, headless, no seed (default world). Result: **pass**, no fault found.

## Commands
- `godot --headless --path . -s res://tools/claude/check_probe.gd -- --fresh --orbit --no-intro --hop-skip --chk-site=8 --chk-state=sleeping` (logs `check_probe.log`; `--chk-lane=0` rerun with the pad-stop detail: `check_probe_pad.log`)
- `godot --headless --path . -- --fresh --orbit --no-intro --orbit-hop=8 --hop-skip --faryard-reach --faryard-reach-quit` (`faryard_reach.log`)
- `godot --headless --path . -- --fresh --orbit --no-intro --hop-skip --walk-stations=8 --time-scale=4 --crew-debug` (`walk_stations.log`)

The probe (tools/claude/check_probe.gd + check_steps.gd) is generic for every CHECK on Verdance
(`--chk-site=N --chk-state=sleeping|restored|live|reloaded`). SIMULATED: tutorial flags, wallet 1e7 / 1e6,
the three yard machines built free for the second pass (the base stays asleep), a Scoopie and a Haul Bug
spawned with `SphereCrew.spawn` for the lane.

## What was traced (site-local metres, pad centre = 0,0)
| Thing | Where | Result |
|---|---|---|
| Bin (dump reach 2.2 m or the scale) | (-8.0, 5.2) | 8/8 straight walk-ins reach it, unbuilt and built yard; faryard-reach: open ground 1.5 m off |
| Workbench spot / model | E (-6.3, 14.0), model (-8.0, 14.0) | spot 8/8 (prompt `Build here: Workbench (150 cubes)`), built bench 8/8 |
| Locker spot | E (6.9, 6.7) | unbuilt 8/8; built 6/6 (one walk from +x stopped by the Locker's own body: came from behind) |
| Bot Bay spot | E (5.8, 14.1) (built entry 6.0, 14.1) | unbuilt 8/8; built 7/7 (from +x the bay's own back wall `BayBack`) |
| Rocket (RocketSpot, r 6.5) | (0, 0) | 8/8, prompt `Rocket: choose where to fly` |
| Rocket pad | (0, 0) | 8/8: walks end 2.0-4.8 m from the centre against the parked ship (its shape), none stopped earlier |
| Landmark (Signal Mast) | foot (-18.8, -35.5), 40.2 m from the pad, 28.6 m tall | E spot (r 11) on open ground, 6/6 walk-ins (2 starts were not open ground); prompt `Signal Mast: asleep. Clean hexes here to wake the Signal Mast: 0 / 4` |
| Robot lane (150 game s, x4) | | Scoopie worked 1 hex, 4 bales sold (7 cubes); 0 samples inside a building, 0 stalls; closest passes: workbench model 1.6-1.8 m, rocket 6.3 m, Locker 6.5 m |
| walk-stations=8 | | ALL PASS: paid machines, 3 robots of this base, Haul Bug unloads at this base's scale (0.0 m), 2 hexes / 10 cubes |
| faryard-reach | | PASS (bin, bench, locker, bot_bay; spots and built) |

Observations (not faults): the Haul Bug is idle "no bales" in 129 of 150 samples (one Scoopie makes few
bales here); the asleep landmark stands 40 m from the pad, outside every yard machine's view.
