Requested by Lucas

# Tests for what had none: the old TVs' visions, the trinkets, the ship's pieces and Lumi's old bodies

Jobs E8 and E9. Tests only: nothing in the game changes, and Lumi and the ship look exactly as before.

**What is new**
No test named these files, so a broken model could have gone out unseen. Each piece is now built on its own, without a planet, and checked: no error, only real numbers, a material on every surface, a sensible size, on the ground where it stands on ground, a limit for its triangles, and nothing left after it was freed.

**Files (all new)**
- `tests/support/model_check.gd`: the measuring that the three tests share.
- `tests/test_trinket_models.gd` (E8): every trinket of the collection is made in exactly one of `story/things/trinkets_a.gd` and `trinkets_b.gd`, is about as tall as the shelf is told, and looks the same when built a second time.
- `tests/test_vision_sets.gd` (E8): every set in `story/visions/` belongs to a TV, is played from the first second to the last, keeps the eye at the set and above its ground, and moves the eye less with reduced motion. The people in them stand on their feet.
- `tests/test_lumi_and_ship_models.gd` (E9): the bodies in `player/designs/`, at rest and at work, and the five ship pieces of `art/ship_pieces/`: each alone, all together on three sizes of ship in all three conditions, taken off again, and while the ship starts.

The lists are read from the folders and from the data, so a new vision, trinket or body is tested without a change here.

**How it was tested**
Tests asked for, no result yet (the laptop is saving its battery). The limits for size and triangles come from reading the code. The tests print the real numbers, so the limits can be drawn tighter after the first run.

**UNTESTED**
- None of the three test files has run yet, so also not whether they pass twice in a row or stay under a minute together.
- How anything looks: a test without a window sees no picture.
- Where the copies in a MultiMesh stand (grass, trees, crowds): the engine does not keep that without a window. Only their number and shape are checked.
- The visions' sounds: only their names and loudness are checked, because making one takes long.

needs a review

🤖 Generated with [Claude Code](https://claude.com/claude-code)
