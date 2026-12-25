Requested by Lucas

# Getting about: the key that skips a flight, a pocket on a deck, a bale and a wall

**What was wrong** (all three found by reading the code)
1. Whoever rides up to the rocket parks the hover-sled beside it. The E that skips the flight then also got Lumi onto that sled, inside the rocket, and he landed at the far base riding it.
2. Shut in by walls on a deck or a plateau more than 0.45 m over the planet's own ground, Lumi was not lifted out. On the ground he is, after six seconds of pushing.
3. A bale put down in front of a house wall went through the wall and lay in the house.

**What changed**
- `player/vehicle.gd`, `takes_e()`: while Lumi is in the rocket, E is not the sled's.
- `player/patch.gd`, `_is_shut()`: on planets whose bases have floors of their own (not Verdance) a floor up to 1.6 m over the planet's ground counts as ground.
- `player/patch.gd`, `_drop_way()`: a bale goes down on Lumi's side of a wall, nearer to him or beside him. Belts, bales, benches and low walls are set upon as before.
- New tests: `test_hunt_travel_skip`, `test_hunt_travel_deck_pocket`, `test_hunt_travel_bale_wall`.
- No new words. Saves need no migration.

Two commits about where a parked or called sled stands (f2de5d36c, 8db9bf547) are taken back on this branch: `team/playtest-sled-bugs` repairs the same and more.

**How it was tested** (Windows, Godot 4.7.2, without a window)
- Not run yet: the tests wait in the queue.

**UNTESTED**
- Nothing of this was played: no drawn game, no hands on the keys, no exported game. The tests build a small piece of ground with boxes for a deck and walls. No real base was walked.
- Whether a real base has a place on its deck that now counts as a pocket though Lumi can get out over a high kerb.
- Together with `team/playtest-sled-bugs`, which changes `player/vehicle.gd` too.
- Looks, sound, controller, other languages.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
