Requested by Lucas

Tests asked for, no result yet.

# The way out of the rocket: also right for a rocket just built, and chosen before the landing is seen

The first part of this branch (the key that skips a flight, a pocket on a deck, a bale and a wall, no step into a statue) is already in `team/update-one`. A second helper read the last of those repairs and found three things. This is the small second part.

**What was wrong** (found by reading the code)
1. When the rocket becomes solid round Lumi (it has just been built on the pad, or an old save has him standing there) he is put beside it, always at the same place, also when the player's own statue stands there.
2. The side he climbs out on was chosen before the base's garden stood. A statue there was only noticed at the touchdown: Lumi came out on another side and the view jumped to it in one picture.
3. The test for a base on a raised deck passed without the rule it was made for: its deck was so wide that all four sides lay on it.

**What changed**
- `planet/sites/orbit_sites.gd`, `_step_out_of_ship()`: asks the same helper as after a flight (`HubHop._free_side`). With nothing in the way it is the same place as before.
- `planet/sites/hub_hop.gd`: both kinds of flight wait one physics step under the veil, so that the player's things are found. A flight from another planet then looks once more for the side, and turns the view to it on the way down, as flights between two bases already do. The path of the flight is the same.
- `tests/test_hunt_travel_step_out.gd`: the deck now ends short of the place he would take first. New: a rocket built round him, a flight from another planet and one from another base, each with a statue that is set out under the veil.
- No new words. Nothing new is saved.

**How it was tested**
- Asked for on this laptop (Windows, Godot 4.7.2, without a window), no result yet: `test_hunt_travel_step_out`, `test_orbit_handoff`, `test_base_arrival`, and `test_hunt_travel_step_out` on the version without this part, where the rocket built round him and the two flights must fail.

**Known limits**
- A save made during a flight puts Lumi at the usual place beside the rocket without looking (`scenes/slice_orbit.gd`, `_lumi_save_pos`): while he flies, the garden he left is not there to look at.
- With things on all four sides he still comes out at the usual place.

**UNTESTED**
- Nothing of this was played or seen drawn: no hands on the keys, no exported game. The tests use a bare pad with boxes for the statue and the deck.
- How the turn on the way down looks from another planet when Lumi must take the side behind the rocket.
- Sound, controller, other languages.

Written by the helper who reviewed the first part. Nobody else has read this second part yet: needs a review.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
