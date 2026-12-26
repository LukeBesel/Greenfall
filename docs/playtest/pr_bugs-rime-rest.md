Requested by Lucas

NOT READY: the tests have not run yet, and it needs a review.

# Rime: repairs from a read through its chapters, land and bases

**What was wrong**
1. The hall of ice, the boards with a melt hole. A block that lies in the hole goes down for 0.7 seconds. If the bell ("take back the last push") or the sign ("start this board again") was used in that time, the block came back and was hidden a moment later: an ice block nobody could see stood on the board, solid, until the board was laid again.
2. The last tracks, the shelter at the end. After the film "read her note" could not be used, and the door, open to see, was still solid: the closed shelter was only hidden, with the place to press E on it and with its colliders. It was right after flying away and back, or after a load.
3. The frozen moments beside the trail. A block of ice keeps off the ice of the other three chapters, but not off the seven fields of The last tracks round base 3, where the letterbox stands beside the same trail. So the block could stand, solid, among the footprints for good. A block that stood already while a chapter laid its ice also stayed until Lumi was 95 m away.
4. What a lake sounds like, joining the holes on the big ice. The crack between the holes already joined was missing when the ice was laid again (gone more than 420 m away and back, or loaded far from it), until Lumi's next glide. It shows which hole was the last, and the glide must start there.

**What changed**
1. `planet/planets/rime/tales/hall.gd`: the block that is taken back stops going down.
2. `planet/planets/rime/tales/tracks.gd`: the film puts the open shelter down whole, with its own colliders and its own place to press E, and removes the closed one.
3. `planet/planets/rime/fun/ice_blocks.gd`: the fields count too, and a standing block (not one Lumi leans on) makes way at once and gets another place.
4. `planet/planets/rime/tales/lake.gd`: the crack of the open round is drawn again together with the holes.
- No new words. Saves need no migration.

**How it was tested**
Not run yet: asked for on this laptop, also on the version without the repairs, no result so far. Point 1 is in `team/update-one` already, points 2 to 4 are new. New tests:
- `tests/test_rime_hall.gd`: `test_a_block_called_back_while_it_sinks_stays_in_sight`
- `tests/test_rime_tracks.gd`: `test_the_opened_shelter_has_its_door_and_her_note`
- `tests/test_rime_fun_ice_blocks.gd`: `test_a_standing_one_makes_way_for_a_field_of_the_last_tracks`
- `tests/test_rime_lake.gd`: `test_his_crack_lies_there_again_when_the_ice_is_laid_again`

**UNTESTED**
- The exported game with these repairs, and the game played by hand.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
