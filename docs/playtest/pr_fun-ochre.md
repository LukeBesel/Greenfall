Requested by Lucas.

Not ready yet: the tests wait in the queue and have not run.

## New on Ochre: the miners' long joke

Five painted signs lie in a row along a haul road, by the old depot where there is room. The miners put them up for the drivers, one line on each. All five have fallen over and stick in the trash.

- Clean the hex a sign lies in and it comes free. Stand it up, and its line can be read on the board.
- Any order. No timer, nothing can go wrong, no step of the card needs it.
- When all five stand, WREN understands that the joke is directions: "Look behind the fourth sign."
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

Not run yet.

## UNTESTED

- The drawn game: how the signs, the tap, the water and the plants look, by day and at night
- How it sounds
- A walk to it with keyboard or controller in the real game
- The six translations were written without a native reader, and nobody has seen them on the boards

To look at it: `--ochre-signs=N` puts Lumi before them with N signs standing (6: the tap runs too).

Needs a review.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
