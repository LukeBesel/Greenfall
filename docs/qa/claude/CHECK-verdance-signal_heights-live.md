# CHECK-verdance-signal_heights-live

Verdance, Signal Heights (site 8), **live**: the base is woken in play by a real E key press at the Signal
Mast. Every trace runs before the wake, during it and after it. Snapshot `c11b84d9`, headless, no seed.
Coordinates are pad-centred (site-local z + 6.5). Result: **pass for Lumi's side and the wake. The robots'
lane shows the fault already reported on #98** (a far Workbench bought in play is not in the robot obstacle
map; see CHECK-verdance-gantry_works-live). No new fault.

## Commands
- `godot --headless --path . -s res://tools/claude/check_probe.gd -- --fresh --orbit --no-intro --hop-skip --chk-site=8 --chk-state=live` (`check_probe.log`, 4 min)
- the same with `--chk-track --chk-dirs=4` (`track.log`: the yard's obstacle circles and the Haul Bug's track every 0.5 game s)

FORCED: the steps before the wake (clean 4/4 via `clean_best`, Workbench and Bot Bay built free through
`FarYard.build`, one Scoopie spawned for "robot 1/1"). SIMULATED: wallet 1e7 / 1e6, the lane's Scoopie + Haul Bug.
The E press is real: an `InputEventKey` E with Lumi on open ground 9.5 m from the Mast's foot.

## Results
- Before the wake: rocket E 8/8, Mast E spot 6/6 (2 starts not open ground), Locker spot 7/7, Bot Bay 7/7 (from +x its own back wall), bin 8/8, bench 8/8, pad 8/8 (stops against the parked ship 2.0-4.8 m out).
- Mast foot (-18.8, -35.5), 40.2 m from the pad; prompt `Wake the Signal Mast (600 cubes · 30 parts)`.
- One E press wakes the base in 0.11 s, charged once (600 cubes, 30 parts; the 12 000-cube gift lands in the same frame). Level 2.
- After the wake Lumi moved 0.00 m, no collider in his body; all five stations stay registered through t+8 s; no second wake prompt.
- After the wake every walk-in is unchanged.
- Lane, 150 game s (x4), two runs: 3 hexes worked, 9 / 10 bales sold (78 / 72 cubes). 0 samples inside an obstacle circle, 0 stalls.

## Known fault seen again (#98, Gantry Works live)
The Workbench built in play (FORCED, through the same `FarYard.build` a purchase uses) has **no obstacle
circle** at (-8.0, 14.0) in `track.log` (the Bot Bay's three circles and the bin's are there). The Haul Bug
drops at (-8.0, 8.5) and passes the bench's centre at 0.6 m (run 1) and 0.9 m (run 2), e.g. t 43.5
`to_depot` at (-7.30, 13.41). The lane's "inside a building" count reads the crew's own circles, so it
cannot see this. Cause and regression: `tests/test_claude_check_gantry_works_live.gd` on
`ext/claude-check-verdance-gantry_works-live`. Not re-reported.
