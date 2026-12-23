# Getting off the hover-sled, and where a called one lands

Requested by Lucas (job 5 of docs/PLAYTEST_TASKS.md)

**State:** team/lead 4d873be9 is merged in. Nothing has run since that merge: the last test turns are in progress. The numbers below are from before it, and from before the fixes of the second and third review (bugs 11 to 17), which have not run at all yet.

## What was wrong

| # | Bug | Seen on the old code | Commit |
|---|---|---|---|
| 1 | Getting off at speed threw Lumi far past the sled | test: 55.5 m away, boosting at level 3 | e06eb9e1, and 177f88c5 for what was left of it |
| 2 | Getting off in the air left the sled hanging there | test: 4.0 m up over a crest, 0.35 m up during a boost | a41f6536 |
| 3 | Off in the air, Lumi came down on top of the sled | by reading (the old code fails the test already on bug 2) | 92a6b29e |
| 4 | Left on top of trash, the sled hung there once the trash was gone | test: 0.8 m up | 53da630e |
| 5 | At the workbench, every E after a ride put Lumi back on the sled, so the workbench never opened. Beside a bale the screen said "pick up" while E rode the sled | test | 84f39b64 |
| 6 | Lumi stepped off to the right, out of reach of the workbench or the rocket | test: 3.2 to 4.1 m from the workbench, which reaches 3.2 | 55062ec3 |
| 7 | A called sled landed inside a raised deck (Tidewell's bases) | test: at 0.00 m, the deck is at 0.75 m | 10133f89 |
| 8 | Called to the repaired Wend Bridge, the sled landed on the river bed. Called to a deck over a lake cell, it went to dry ground, up to 64 m away | bridge, test: 2.5 m under the deck. Lake: by reading | 400d8e27 |
| 9 | A called sled flew through houses | game: 149 of 384 straight lines in four towns run through something solid | 50e54fc8, and 939780c1 for bases (all houses are one body) and roofs |
| 10 | On a slope the ground itself counted as an obstacle, so Lumi got off on top of the sled. A parked sled could be moved away | test: 0.03 m from the sled on a slope of 31 degrees. The moved sled: by reading | 30287a5c |
| 11 | Brought to Lumi on an islet, the sled was sunk 0.55 m into the ground. This branch brought it out: until 30287a5c the look for a buried sled moved it out again | by reading | 4950073b |
| 12 | Off on a low heap, the sled came out of it on any side, up to about 5 m from Lumi. A side effect of bug 4's fix | by reading | 837c53ce, and 1c03b8c8: with only its nose against a fence it stays where it is |
| 13 | A junk wreck (stove, barrel, tank) still passed for a floor, so the sled hung there once it was gone | by reading | 394ff8da |
| 14 | A sled that an older save had left in mid-air stayed there | by reading | 854cb2ee, and 025b33b9: between bases it waits until the piers and causeways are there |
| 15 | Beside the radio, which takes E before the workbench does, E neither opened the workbench nor rode the sled. A side effect of bug 5's fix | by reading | 0fd01b1b, and 78d9b8f0: the rocket's own list does not count |
| 16 | At Rime's bases (and a little at Ochre's) a called sled landed inside the snow drift, and one parked on a slope of it counted as buried. Bug 7's fix did not hold there | by reading | 00e9fe37, and 5e58be0e (no roof or tank more than 1 m over Lumi), f742e4b8 (under a roof is a place too) |
| 17 | On those planets the rescue from a pocket could put Lumi under the high deck Lumi stood on, or under a drift | by reading | 6e9f51d2 |

Each commit has its own test. 12eb3999 is the probe for the real game. The commits build on each other in the order of the branch, so a branch for one bug may need small merges in `player/vehicle.gd`, `player/sled_call.gd` and the two test files.

Three other likely bugs from the report were fixed on team/lead already: a save during a call (8e84b728), a double tap over the pause menu (a7a5376b), and the charge that drained while the thermostat refused (6e367616).

## What changed

- Lumi steps off standing. The sled is left on the ground, deck or roof under it, not on trash.
- Right after a ride the workbench has E, as the rocket does, until it has been open. Beside either of them Lumi steps off towards it.
- Beside a parked sled the screen says what E does.
- A called sled lands on the deck. When a house is in its way it takes the next side round, else it comes from right above, or from just under a roof.
- A sled that comes out of a heap is looked for a place on Lumi's side. One with nothing under it comes down, but after Continue it waits until the base or the pier it stands on has been built, and it does so within 40 m of Lumi only.
- On planets whose bases have ground of their own (Rime, Ochre, Anvil, Tidewell) a called sled goes by the surface at the asked place's own height, up to 1 m over Lumi. A roof Lumi can stand under is fine, the inside of a drift is not.
- The collider of the planet's ground is in the group "ground" now, which every look for obstacles already skips. So near Lumi, objective targets, eggs and the rescue from pockets also take a slope Lumi can walk up for open ground.
- The same goes for the last trash of a hex (`HexLeftovers.why`): on a slope Lumi can climb it no longer counts as out of reach, so those hexes no longer turn clean early.

No new player words.

## How it was tested

Godot 4.7.2 on the Windows laptop, headless, on 407bd98b: before the merge, and before bug 1's second commit.

- The 21 new tests: 18 fail on the old code. With the fixes 20 pass. The one that failed (deck over a lake) had a mistake in its set-up: it never made the lake. It is corrected, and its next run is in progress.
- Two of the 21 pass on the old code too, because they guard what already worked: `test_open_ground` and `test_with_the_way_clear_it_comes_from_where_it_was_left`. The third that passed is `test_over_a_deck_the_sled_is_left_on_the_deck`.
- 19 test files of the touched code: 201 of 201 tests pass.
- Start town, real game, six boosted rides at level 3, off at 15 to 48 m/s: the sled was on the ground each time. Lumi was within E's 3 m on five of them and 3.4 m away on the sixth. 177f88c5 is for that one, and its run is in progress.
- Workbench, real game with real E presses: the first E gets off, the second opens the workbench, and once it is closed the third rides again.
- Four towns, real game, 384 calls: 149 of the old straight lines run through something solid, 2 of the new ways do. I have not looked into those two. The last 1.5 m of the way may touch what stands beside the spot, which could be the reason.
- Tidewell, real game, all 12 bases, two calls each: the sled landed 2.6 m from Lumi every time, at Lumi's height, in nothing solid. In ten of the 24 that was on a deck 0.75 m up.
- No script errors in the two game runs. Both end with messages about leaked resources at exit. I have not compared those with team/lead.

In progress, after the merge and the reviews: the import, the 36 new tests (with the fixes, on team/lead's sources, and on this branch as it was before the second and before the third review), the touched files' tests again, a call from the snow at two of Rime's bases, the rides, workbench and calls in the start town with the time one look for a way in takes, and a start of the game in a window.

Not started: the calls at Tidewell's bases, which go by the new way of bug 16 now, and ten more test files that use the same search for open ground.

## Left as it was

- While Lumi rides, the screen still names the workbench or the bale nearby, and E gets off the sled. A line for that needs new words in six languages.
- The search for open ground looks with a box 0.9 m wide, and Lumi is 1.0 m. A pocket behind a gap of 0.9 to 1.0 m may not count as shut in (by reading, not proven).

## Follow-up once team/playtest-w-pad is merged

With Interact on a trigger, one pull sends many motion events, and each reads as pressed, so Lumi can get on and off the sled several times (by reading, not seen in the game). In `player/vehicle.gd`, `_unhandled_input`, replace `event.is_action_pressed("interact")` with `InputDevice.press(event, "interact")`. That helper comes with that branch.

## UNTESTED

- Everything after the merge of team/lead, until the turns above have run. That includes bugs 11 to 17 with their tests.
- Rime in the real game until its run is through, and Ochre and Anvil. The tests for bug 16 lay a drift of their own. That a drift shows only its back from below is read from the order of the corners in Rime's mesh.
- A sled that an older save left under a drift: it is not brought up. Calling it brings it.
- How long a call takes: up to twelve sweeps against a base that is one big mesh. Nobody has timed it.
- 177f88c5, the corrected lake test, and the slope test at its new 37 degrees.
- The Wend Bridge and a deck over a lake in the real game (tests only).
- A parked sled found inside something after Continue, now that it may move onto a deck.
- A called sled at a real base's houses outside the four towns above.
- With a controller, and by hand on a screen.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
