# CHECK-verdance-fairground-live

Verdance, Fairground (site 2, hub order 5), **live**: the base is woken in play by a real E key press at
the Big Wheel. Every trace runs before the wake, during it and after it. Snapshot `c11b84d9`, headless,
no seed. Result: **pass**, no game fault found. Coordinates are pad-centred (site-local z + 6.5).

## Command
`godot --headless --path . -s res://tools/claude/check_probe.gd -- --fresh --orbit --no-intro --hop-skip --chk-site=2 --chk-state=live` (`check_probe.log`)

FORCED: the steps before the wake (clean 4/4 via `clean_best`, bench and Bot Bay built free, one
Scoopie spawned for "robot 1/1"). SIMULATED: wallet 1e7 / 1e6, the lane's Scoopie + Haul Bug.
The E press is real: an `InputEventKey` E with Lumi on open ground 7.0 m from the Big Wheel's foot.

## Results
- Before the wake: rocket E 8/8, Locker spot 7/7, Bot Bay 7/7 (its own back from +x), bin 8/8, bench 8/8, pad 7/7 (stops against the parked ship 2.0-3.7 m out).
- The Big Wheel's foot is at (14.4, -46.4), 48.6 m from the pad. The nearest E entry there is the landmark's, and the prompt reads `Wake the Big Wheel (600 cubes · 30 parts)`.
- One E press wakes the base in 0.12 s, charged once (600 cubes, 30 parts). It goes to level 2, with gifts: power cell, Pixel design, x3.5 trade.
- After the wake Lumi has moved 0.00 m and has no collider in his body. All five stations stay registered through t+8 s, and there is no second wake prompt.
- After the wake every walk-in is unchanged (same counts as before).
- Lane, 150 game s: 3 hexes worked, 6 bales sold (78 cubes). 0 samples inside a building, 0 stalls.

Probe artifact, not a fault (first run, `check_probe_run1_feedanchor.log`): the `Fauna/FeedAnchor` entry
("scatter crumbs for the birds") sits on whichever pigeon is nearest. The birds walk or fly off as Lumi
comes, so 6 of 7 straight walks ended 0.1-0.5 m from where the bird had been, with no entry. The fauna
anchors are left out of the station list now.
