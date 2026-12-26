Requested by Lucas

NOT READY: one test was repaired after its first run, and the new run is asked for but has no result yet. Reviewed by a second helper (see "What the review changed").

## What is new

Tests for the parts of Rime that no test named so far. Each piece is built straight from its own file, without a planet. The tests ask: does it stand on the ice, are all its numbers finite, has every surface a material, is what stops Lumi where the piece is seen, does it stay under a limit of triangles, does it live through each of its states, and is every node of it gone once it is freed.

Nothing changes for the player.

## What was changed

Only new files:

- `tests/support/rime_pieces.gd`: the questions the tests below share, on top of `tests/support/pieces.gd`.
- `tests/test_rime_tale_props.gd`: `tales/hall_props.gd`, `lake_props.gd`, `night_props.gd`, `tracks_props.gd`.
- `tests/test_rime_more_bases_build.gd`: the seven bases of `rime_more_bases.gd`, built as sites without a planet. All that is solid in them stands on the snow or on something that does; each state shows its own things; the heat pipe of the Pipe Bend lies on its trestles.
- `tests/test_rime_job_props.gd`: `jobs/balloons_props.gd`, `baths_props.gd`, `fishing_props.gd`, `memos_props.gd`, `scales_props.gd`, `sledges_props.gd`, `snowcat_props.gd`, `soup_props.gd`. Also that jars, bowls and chalk marks have their places on their furniture.

## How it was tested

First run, merged with three other branches (merge 6f32fbec2), headless on the Windows laptop:

- `test_rime_tale_props`: 11 tests, 0 failed, 2 s.
- `test_rime_job_props`: 10 tests, 0 failed, 2 s.
- `test_rime_more_bases_build`: 3 tests, 1 failed, 16 s. It took eight boxes at the Pipe Bend for solid things in the air. They are the walls for the camera alone (`YardArt.view_wall`) round the level runs of the heat pipe, which lies on trestles above Lumi's head. They have no body and stop nobody, so this was a fault of the test and not of the base. The test now leaves such walls out, and a new one checks that each level run of the pipe is carried.

After that run the limits of triangles and of depth were drawn closer to what was measured: the heaviest base has 198,979 triangles (limit 300,000), the finished ice hall 29,544 (limit 45,000).

The newest `team/update-one` is merged in. All three files are asked for again on this state: no result yet.

## What the review changed

- The walls for the camera are told apart by having no body, not by their group alone: `rime_outskirts.gd` and `tales/hall.gd` put real solids into that group, and those must still count. A small test holds this.
- The test of the heat pipe let one trestle carry a whole leg of it. Now each level run needs a trestle of its own, or a run with one at both its ends.
- Four limits were still guesses. Measured against new limit: lowest point of a base -2.17 m (-3), highest 20.2 m (28), a sledge frozen in -0.51 m (-0.7), the rims of the ice holes -0.12 m (-0.25).

## UNTESTED

- UNTESTED: the repaired test, the new test of the heat pipe and the closer limits, and all the review changed, until the new run is in. So "passes twice in a row" is still open.
- UNTESTED: how the pieces look. The tests read numbers, they draw nothing.
- UNTESTED: where the members of a crowd stand (prints in the snow, lamps along the cable): without a window the engine does not keep their places.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
