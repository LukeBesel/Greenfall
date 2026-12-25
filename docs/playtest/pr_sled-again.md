# Getting off the hover-sled, and where a called one lands

Requested by Lucas (job A20: the hover-sled repairs, brought into the update).

**State:** NOT READY only because the last tests have no result yet. They are asked for on the newest commit (`test_bughunt_sled_landing`, `test_bughunt_sled_off`, `test_target_reach`), but the laptop is saving its battery.

**Reviewed by a second helper** on 25 December. The review read every changed line and changed one thing: bug 20 below, with its own test. The repair of bug 19 was checked by reading: what the last look met is only asked right after a hit, and is now also cleared before each look.

**Merge order:** this one first, then `team/playtest-sled-post-again` (Sled Posts at the far bases). The two change no file in common. Git merges each of them, and both together, into the update at b54dbc967 without a conflict. Their tests have not run on both together.

This is the finished work of `team/playtest-sled-bugs` on top of the update. Another helper (`team/playtest-bugs-travel`) looks for bugs in `player/` and `planet/` at the same time, so this branch keeps to the repairs that existed, plus three: one that the merge itself made necessary (18), one that a test of this branch showed (19) and one from the review (20).

## What was wrong

"Test" means that the bug was seen in a test on the old code of 23 December, "game" in the running game, "reading" only in the code.

| # | Bug | How it was found | Commit |
|---|---|---|---|
| 1 | Getting off at speed threw Lumi far past the sled | test: 55.5 m away, boosting at level 3 | e06eb9e1, 177f88c5 |
| 2 | Getting off in the air left the sled hanging there | test: 4.0 m up over a crest, 0.35 m up during a boost | a41f6536 |
| 3 | Off in the air, Lumi came down on top of the sled | reading | 92a6b29e |
| 4 | Left on top of trash, the sled hung there once the trash was gone | test: 0.8 m up | 53da630e |
| 5 | At the workbench, every use after a ride put Lumi back on the sled, so the workbench never opened. Beside a bale the screen said "pick up" while the key rode the sled | test | 84f39b64 |
| 6 | Lumi stepped off to the right, out of reach of the workbench or the rocket | test: 3.2 to 4.1 m from the workbench, which reaches 3.2 | 55062ec3 |
| 7 | A called sled landed inside a raised deck (Tidewell's bases) | test: at 0.00 m, the deck is at 0.75 m | 10133f89 |
| 8 | Called to the repaired Wend Bridge, the sled landed on the river bed. Called to a deck over a lake, it went to dry ground, up to 64 m away | bridge: test, 2.5 m under the deck. Lake: reading | 400d8e27 |
| 9 | A called sled flew through houses | game: 149 of 384 straight lines in four towns run through something solid | 50e54fc8, 939780c1 |
| 10 | On a slope the ground itself counted as an obstacle, so Lumi got off on top of the sled. A parked sled could be moved away | test: 0.03 m from the sled on a slope of 31 degrees. The moved sled: reading | 30287a5c |
| 11 | Brought to Lumi on an islet, the sled was sunk 0.55 m into the ground | reading | 4950073b |
| 12 | Off on a low heap, the sled came out of it on any side, up to about 5 m from Lumi | reading | 837c53ce, 1c03b8c8 |
| 13 | A junk wreck (stove, barrel, tank) passed for a floor, so the sled hung there once it was gone | reading | 394ff8da |
| 14 | A sled that an older save had left in mid-air stayed there | reading | 854cb2ee, 025b33b9 |
| 15 | Beside the radio, the key neither opened the workbench nor rode the sled | reading | 0fd01b1b, 78d9b8f0 |
| 16 | At Rime's bases (and a little at Ochre's) a called sled landed inside the snow drift, and one parked on a slope of it counted as buried | reading | 00e9fe37, 5e58be0e, f742e4b8 |
| 17 | On those planets the rescue from a pocket could put Lumi under the high deck Lumi stood on, or under a drift | reading | 6e9f51d2 |
| 18 | NEW, by the merge: the update has a bar for players who use the mouse only. The open bar counted as "a screen has been open", so after a ride its Use at the workbench rode the sled again and again (bug 5 for these players) | reading | 3c749c687 |
| 19 | NEW, found when the tests of bug 12 ran for the first time: a wide, flat heap of trash passed for a deck, so the sled was set down on top of it | test: 0.4 m from the middle of a heap 4 m wide | a8bd63458 |
| 20 | NEW, found in the review: the river bed rises to both banks, so near them the level deck of the Wend Bridge did not count as level, and a called sled still went under the bridge (bug 8 was repaired for the middle only). The same with something standing on the deck | reading | d7b330730 |

11, 12 and 15 were side effects of this branch's own earlier repairs.

## What a player gets

- Lumi steps off standing. The sled is left on the ground, deck or roof under it, not on trash.
- Right after a ride the workbench has the use key, as the rocket does, until it has been open. Beside either of them Lumi steps off towards it.
- Beside a parked sled the screen says what the key does.
- A called sled lands on the deck. When a house is in its way it takes the next side round, else it comes from right above, or from just under a roof.
- A sled that comes out of a heap is looked for a place on Lumi's side. One with nothing under it comes down, but after Continue it waits until the base or the pier it stands on has been built, and it does so within 40 m of Lumi only.
- On planets whose bases have ground of their own (Rime, Ochre, Anvil, Tidewell) a called sled goes by the surface at the asked place's own height, up to 1 m over Lumi. A roof Lumi can stand under is fine, the inside of a drift is not.

Two changes reach further than the sled:

- The collider of the planet's ground is in the group "ground" now, which every look for obstacles already skips. So near Lumi, objective targets, eggs and the rescue from pockets also take a slope Lumi can walk up for open ground.
- The same goes for the last trash of a hex (`HexLeftovers.why`): on a slope Lumi can climb it no longer counts as out of reach, so those hexes no longer turn clean early.

No new player words.

## Files

- `player/vehicle.gd`, `player/sled_call.gd`, `player/patch.gd` (only `_rescue`)
- `planet/sites/target_reach.gd`, `planet/sites/orbit_sites.gd`, `planet/sphere/sphere_streamer.gd`
- `tests/test_bughunt_sled_off.gd`, `tests/test_bughunt_sled_landing.gd` (new, 39 tests)
- `tools/bughunt/sled_land_probe.gd` (new, the probe for the running game)

**The two clashes in the merge**

- `player/patch.gd`, `_rescue`: the update looks first inside the room Lumi is in, the repair leaves out places under a deck or a drift. Both hold now.
- `player/vehicle.gd`: the update's `_stop_toggles` and the repair's `_under` were added at the same place. Both stay as they were.

## How it was tested

Godot 4.7.2 on the Windows laptop, headless, on 24 December, on the update at b1e8dd474 merged with this branch at bf98ec978 and with eleven other branches:

- `test_bughunt_sled_off`: 15 of 15 tests pass.
- `test_bughunt_sled_landing`: 20 of 22 pass. The two others: the low heap showed bug 19, which is repaired since. The low roof had a mistake in the test: it measured the height from the spot and not from the ground five metres away, which is 0.1 m lower there. Corrected since.
- 20 test files of the touched code (sled calls, decorations, boost, keys, bales, workbench beside the rocket, jumps, open ground, last trash of a hex, bases, beetles, Tidewell's mail, Rime's lake, one hand, grid): 249 tests, no failure of the game's. Three of them end red on this laptop only because of its known texture warnings.

The repairs of bugs 19 and 20 with their new tests, and all new tests on the update without the repairs, have not run yet. Both runs are asked for.

On the version of 23 December (Godot 4.7.2 on the Windows laptop, headless), before the repairs 11 to 19, so these say little about today's code:

- Start town, running game, six boosted rides at level 3, off at 15 to 48 m/s: the sled was on the ground each time.
- Workbench, running game with real key presses: the first gets off, the second opens the workbench, and once it is closed the third rides again.
- Four towns, running game, 384 calls: 149 of the old straight lines run through something solid, 2 of the new ways do. Nobody has looked into those two.
- Tidewell, running game, all 12 bases, two calls each: the sled landed 2.6 m from Lumi every time, at Lumi's height, in nothing solid.

## Left as it was

- A wide, flat wreck (a car, up to 1.6 m high) can still pass for a deck when a sled is called right onto its edge, because wrecks are not on the layer of the trash heaps. The sled then stands on top of it, in reach, and comes down once the wreck is gone. By reading.
- Trash lower than about 0.35 m does not count as an obstacle: the sled is set down on the ground in it.
- While Lumi rides, the screen still names the workbench or the bale nearby, and the key gets off the sled. A line for that needs new words in all languages.
- The search for open ground looks with a box 0.9 m wide, and Lumi is 1.0 m. A pocket behind a gap of 0.9 to 1.0 m may not count as shut in (by reading, not proven).

## UNTESTED

- The running game on this version: rides, calls, workbench, Rime, Ochre, Anvil, Tidewell, the Wend Bridge. The probe `tools/bughunt/sled_land_probe.gd` was merged but not run.
- Anything on a screen: how the sled looks when it flies round a house or comes from above.
- A keyboard, a controller, and the bar for the mouse alone, used by hand.
- A real save from before this change with the sled in mid-air, under a drift, or on a pier. One under a drift is not brought up, calling it brings it.
- How long a call takes: up to twelve sweeps against a base that is one big mesh. Nobody has timed it.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
