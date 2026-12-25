Requested by Lucas.

Not ready yet, one thing is missing: the tests passed, but the review made two small speed-ups after them, and the tests of that state are asked for with no result yet.

## New on Ochre: the miners' long joke

Five painted signs lie in a row along a haul road out of the old depot. The miners put them up for the drivers, one line on each. All five have fallen over and stick in the trash.

- Clean the hex a sign lies in and it comes free. Stand it up, and its line can be read on the board.
- Any order. No timer, nothing can go wrong, no step of the card needs it.
- When all five stand, WREN says that the joke is directions: "Look behind the fourth sign."
- There is a tap there. Lumi opens it, the basin fills, and grass, reeds, flowers and a palm come up round it. That stays, and the lantern beside it burns at dusk.
- It pays once: 500 glass (Ochre's money) times the trade multiplier, as much as five scrap beetles. After that the tap only splashes.

It is none of the parked Ochre jobs (clean marks, road surprises, machine reactions, odd finds, base wakes, treasures, visions, evening parties), and there is no digging.

## Files

- `planet/planets/ochre/ochre_signs.gd`: where they stand, what is done, what is saved
- `planet/planets/ochre/ochre_signs_props.gd`: the models, built in code from the art kit
- `planet/planets/ochre/hooks.gd`: three lines that start it, one line of comment
- `tests/test_ochre_signs.gd`
- `tools/words/new/playtest-fun-ochre.json`: 14 texts in six languages

No new picture or sound files. Saved in `GameState.flags["ochre_signs"]`; an older save simply has none of it done yet.

The prompts follow the way the other Ochre prompts are written (`"%s   open the tap"`), so `ui/world_prompt.gd` shows the player's own key or button.

## Tests

Commit `3ccb9aaa8`, run together with eleven other branches on `b1e8dd474`:

- `test_ochre_signs`: 9 tests, 0 failed. It also lays out the ground of the real Ochre: there is room for the row, and the first sign stands 177 m from the middle of the depot.
- `test_ochre_land` 7, `test_ochre_moment_camps` 10, `test_ochre_lamps` 8, `test_planet_hooks` 7: 0 failed
- `test_every_test_loads`: failed on `test_rime_ice_suns.gd`, a file of another branch in the same run (`fun-rime`), not of this one

Since then, from the review: the ground under the grass and the plants is worked out once, not on every frame while they grow. NOT run yet.

## UNTESTED

- The drawn game: how the signs, the tap, the water and the plants look, by day and at night
- How it sounds
- A walk to it with keyboard or controller in the real game
- A real save file: the test sends the saved state through JSON and back, not through the save system
- The six translations were written without a native reader, and nobody has seen them on the boards

To look at it: `--ochre-signs=N` puts Lumi before them with N signs standing (6: the tap runs too).

## Review

Reviewed by a second helper, by reading every line and the code it calls. Nothing was found that crashes, pays twice, or hurts an older save. The branch merges with `b54dbc967`, whose changes on Ochre do not touch the signs.

Changed by the review:

- `ochre_signs_props.gd`, `grass()`: the ground is asked once for each spot, not once for every corner of every triangle
- `ochre_signs.gd`, `_wet()` and `_grow()`: each plant's foot is worked out once, not in every frame for six seconds
- a wrong hex size in a comment of the test

Seen and left as it is:

- Draw calls, counted from the code and not measured: perhaps 40 to 50 when all is done and in view, more with shadows. The boards and the tap have no viewing distance of their own; they go when Lumi is 260 m away. Worth a look on Low.
- A fallen board leans out of its upright collision box, so Lumi can walk through the leaning part.
- If the game is closed in the two seconds between opening the tap and the water, WREN's last line never comes. The glass is paid.
- No test puts the row beside a ruined outpost. From the code, those stand nearer to the pad.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
