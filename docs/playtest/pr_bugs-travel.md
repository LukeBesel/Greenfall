Requested by Lucas

# Getting about: the key that skips a flight, stepping out of the rocket, a pocket on a deck, a bale and a wall

**What was wrong** (all four found by reading the code)
1. Whoever rides up to the rocket parks the hover-sled beside it. The E that skips the flight then also got Lumi onto that sled, inside the rocket, and he landed at the far base riding it.
2. Shut in by walls on a deck or a plateau 0.45 to 1.6 m over the planet's own ground, Lumi was not lifted out. On the ground he is, after six seconds of pushing.
3. A bale put down in front of a house wall went through the wall and lay in the house.
4. Garden Mode keeps only the rocket's own outline clear. A statue the player had put beside it could stand where Lumi climbs out after a flight, and he stepped down inside it.

**What changed**
- `player/vehicle.gd`, `takes_e()`: while Lumi is in the rocket, E is not the sled's.
- `player/patch.gd`, `_is_shut()`: on planets whose bases have floors of their own (not Verdance) a floor up to 1.6 m over the planet's ground counts as ground.
- `player/patch.gd`, `_drop_way()`: a bale goes down on Lumi's side of a wall, nearer to him or beside him. Belts, bales, benches and low walls are set upon as before.
- `planet/sites/hub_hop.gd`, `_step_side()`: with something tall where he climbs out, he takes the first free place on another side of the rocket, just as far out and on the pad's level. With nothing there it is the same place as before.
- New tests: `test_hunt_travel_skip`, `test_hunt_travel_deck_pocket`, `test_hunt_travel_bale_wall`, `test_hunt_travel_step_out`.
- No new words. Saves need no migration.

Two commits about where a parked or called sled stands (f2de5d36c, 8db9bf547) are taken back on this branch: `team/playtest-sled-bugs` (now `team/playtest-sled-again`) repairs the same and more.

Reviewed by a second helper, by reading only. Two findings were about the sled commits, which are gone; the other two are in this text (the 1.6 m limit).

**How it was tested** (Windows, Godot 4.7.2, without a window)
- On b1e8dd474 (`team/update-one`), merged together with eleven other helpers' branches, `team/playtest-sled-again` among them. All merged without a conflict.
- The new tests: `test_hunt_travel_skip` 1 of 1, `test_hunt_travel_deck_pocket` 3 of 3, `test_hunt_travel_bale_wall` 4 of 4 passed.
- Neighbours: `test_bughunt_sled_spot` 2, `test_bughunt_sled_call_save` 1, `test_bughunt_decor_sled` 2, `test_bughunt_built_round_lumi` 4, `test_target_reach` 12, `test_jump` 31, `test_save_on_a_slope` 2, `test_tidewell_mail` 14, `test_bale_resume` 2, `test_bale_rest` 11, `test_bale_handoff` 36, `test_bale_access` 4: all passed.
- `test_hub_sites` 19 and `test_far_yard` 48: passed but for one test in each that counts this laptop's known texture warnings (invalid UID) as a failure.
- Not run yet: `test_hunt_travel_step_out` and the flight tests round it (number 4 was added after that run), and the new tests on the version without the repairs (they must fail there).

**Known limits**
- Tidewell's stilt deck is 1.9 m high, over the 1.6 m limit: a pocket up there is still not seen, because the look for a pocket does not see floors that high (`TargetReach.SURFACE_M`).

**UNTESTED**
- Nothing of this was played: no drawn game, no hands on the keys, no exported game. The tests build a small piece of ground with boxes for a deck and walls. No real base was walked.
- Whether a real base has a place on its deck that now counts as a pocket though Lumi can get out over a high kerb.
- Looks, sound, controller, other languages.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
