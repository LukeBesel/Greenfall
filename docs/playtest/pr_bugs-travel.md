Requested by Lucas

# Getting about: the hover-sled on decks, bridges and dunes, the flight's skip key, a pocket on a deck, a bale and a wall

**What was wrong** (all five found by reading the code)
1. On a floor that lies over the planet's own ground (Tidewell's quays, a base's dunes) the parked sled was put on the ground under it. Parked beside a crate on a quay it sank into the planks. On a slope it counted as buried and jumped to other ground, away from where Lumi had got off. The sled that is brought to him on an islet stood half a metre in the ground.
2. Called on the repaired Wend Bridge, the sled came down under the bridge, out of reach of E, and could not be called again ("The hover-sled is right here."). On Tidewell it landed inside the quay.
3. Whoever rides up to the rocket parks the sled beside it. The E that skips the flight then also got Lumi onto that sled, inside the rocket, and he landed at the far base riding it.
4. Shut in by walls on a deck or a plateau more than 0.45 m over the planet's ground, Lumi was never lifted out. On the ground he is, after six seconds of pushing.
5. A bale put down in front of a house wall went through the wall and lay in the house.

**What changed**
- `planet/sites/target_reach.gd`: `open_floor()` finds open ground as before, but gives the floor Lumi walks on there. `raised()` says whether the bases of this planet have floors of their own.
- `player/vehicle.gd`: a parked sled is measured along the slope under it and goes to that floor. `room_beside()` finds a free place beside Lumi on his own level. While he is in the rocket, E is not the sled's.
- `player/sled_call.gd`: a called sled takes that place first, then the nearest open floor.
- `planet/sites/orbit_sites.gd`: the sled brought to an islet stands under his feet.
- `player/patch.gd`: the look for a pocket starts from the deck he stands on, on planets whose bases have such floors (not Verdance). A bale goes down on his side of a wall: nearer, or beside him.
- New tests: `test_hunt_travel_sled_floor`, `test_hunt_travel_skip`, `test_hunt_travel_deck_pocket`, `test_hunt_travel_bale_wall`.
- No new words. Saves need no migration. A sled that an old save has down in a deck comes up onto it when Lumi is near.

**How it was tested** (Windows, Godot 4.7.2, without a window)
- Not run yet: the tests wait in the queue.

**UNTESTED**
- Nothing of this was played: no drawn game, no hands on the keys, no exported game. The tests build a small piece of ground with boxes for decks, dunes and walls. The real Wend Bridge, Tidewell, Ochre and Rime bases were not walked.
- Whether a real base has a place on its deck that now counts as a pocket though he can get out by a high kerb.
- Looks, sound, controller, other languages.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
