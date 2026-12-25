Requested by Lucas

IN WORK: written, the tests have not run yet.

## What is new

**The ball run at Furnace Row (Anvil).** Beside the workers' street stands a marble run as tall as a house. The children of the furnace crews built it from scrap, "and the foreman wrote it down as a machine".

1. Its magnet has no ball. A sheet metal arrow points to a small flag, and under the trash there lies the steel ball. When that hex is clean, Lumi picks the ball up and carries it over his head.
2. Under the magnet he sets it down and sends it up. It rolls from plate to plate, and each plate rings its note.
3. The eight chutes point anywhere. At the foot of each post Lumi turns its chute by a quarter. A ball that finds no plate drops beside the run and rolls home by itself. Short cuts are fine.
4. When all eight plates ring on one trip, the tune is whole: the rust goes, post by post, the lamps stay lit, and from then on the ball goes round by itself whenever Lumi is near. The chutes stay a toy.

No timer, nothing to lose, not on the card, and no story step waits for it. The reward comes once: 1,500 of Anvil's money and 15 Parts, under a third of what waking this base gives (5,000 and 40). E at the same places works for keyboard and controller, because it goes through the game's own `Interactables`.

## What changed

- `planet/planets/anvil/ball_run.gd` (place, play, save), `ball_run_track.gd` (shape and rules), `ball_run_ride.gd` (one trip of the ball), `ball_run_props.gd` (models from the art kit, no new files)
- `planet/planets/anvil/hooks.gd`: three lines put it into the world
- `tests/test_anvil_ball_run.gd`
- `tools/words/new/playtest-fun-anvil.json`: 14 texts in six languages

The run looks for level ground 74 to 90 m from the middle of Furnace Row, once, and keeps the place in the save (`GameState.flags["anvil_ball_run"]`). The few hexes under it become the base's own ground, the way the home light does it. Older saves get it at the next visit.

The notes are made by the game's own sound maker when the run is first near, as for Ochre's glass bells. There is no new sound file.

## How it was tested

Not run yet.

## UNTESTED

- How it looks, in the drawn game: size, colours, the way the ball rolls, the lamps in the evening
- How it sounds: the tune and its level
- That the run finds its ground on the real planet, with all of Furnace Row round it
- The translations were written by hand and read by nobody else. `tools/words/check.py` did not run, there is no Python on this laptop

Needs a review.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
