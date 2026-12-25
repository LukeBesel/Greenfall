Requested by Lucas

NOT READY: the tests are written, but no result of a run is in yet. It also needs a review.

## What is new

Tests for models of Anvil that no test named so far. Each piece is built by itself, without a planet. The tests look at four things: it stands on the ground (or goes as deep into it as its footing is meant to), all its numbers are finite and no error comes up, it stays under a limit of triangles, and after it is freed no node and no mesh of it is left.

Nothing changes for the player.

## What was changed

Only new files:

- `tests/test_anvil_rail_yard_props.gd`: everything beside the rails of Engine Nine (`rail_yard_props.gd`): switch stand, buffer stop, signal, shed, fuse box, brake wheel, waybill board, platform, loader, water crane, turntable, fallen pipe, book, the five signs and the five gardens. Also platforms of three lengths, the loader's rope, and the workshop's own parts.

## How it was tested

Not run yet.

## UNTESTED

- UNTESTED: the tests themselves, until a run is in.
- UNTESTED: how the pieces look. The tests read numbers, they draw nothing.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
