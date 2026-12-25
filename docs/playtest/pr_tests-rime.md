Requested by Lucas

NOT READY: no result of a run is in yet. It also needs a review.

## What is new

Tests for the parts of Rime that no test named so far. Each piece is built straight from its own file, without a planet. The tests ask: does it stand on the ice, are all its numbers finite, has every surface a material, is what stops Lumi where the piece is seen, does it stay under a limit of triangles, does it live through each of its states, and is every node of it gone once it is freed.

Nothing changes for the player.

## What was changed

Only new files:

- `tests/support/rime_pieces.gd`: the questions the tests below share, on top of `tests/support/pieces.gd`.
- `tests/test_rime_tale_props.gd`: `tales/hall_props.gd`, `lake_props.gd`, `night_props.gd`, `tracks_props.gd`.
- `tests/test_rime_more_bases_build.gd`: the seven bases of `rime_more_bases.gd`, built as sites without a planet. All that is solid in them stands on the snow or on something that does; each state shows its own things.
- `tests/test_rime_job_props.gd`: `jobs/balloons_props.gd`, `baths_props.gd`, `fishing_props.gd`, `memos_props.gd`, `scales_props.gd`, `sledges_props.gd`, `snowcat_props.gd`, `soup_props.gd`. Also that jars, bowls and chalk marks have their places on their furniture.

## How it was tested

Not run yet.

## UNTESTED

- UNTESTED: the tests themselves, until a run is in.
- UNTESTED: how the pieces look. The tests read numbers, they draw nothing.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
