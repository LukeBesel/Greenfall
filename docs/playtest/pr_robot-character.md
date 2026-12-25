Requested by Lucas

NOT READY: nobody has looked at it in the drawn game yet, and the tests have not run yet.

## What is new for the player

- In the pauses of their work robots do small things of their own: look up at the suns, leave a neat heap and admire it, nod to a crewmate, walk a few steps behind Lumi.
- Each robot has one trait for good (20 in all, some only on Ochre, Rime, Tidewell or Anvil). Stand beside a robot and its bubble says it under what it is doing, for example "Always looks up."
- About one robot in three wears a small found thing: a spoon, a cap, a rubber duck.

Work, pace, prices and saves stay as they were. Trait and found thing come from the robot's name and model; nothing is saved.

## What was changed

This is the parked branch `team/robot-character` (PR 374), merged without a conflict, with these repairs:

- Nothing plays while a robot has the hiccups or watches Rime's northern lights. Both move the robot themselves.
- On the Bot Bay's deck only the head moves. The body would have sunk about 10 cm into the deck.
- A robot drawn as its light far mesh in a crowd plays nothing. Its head would have wound round further each frame, and the found thing with it.
- A habit and the body's older idle movement no longer run at the same time.
- A robot in a design from the Locker wears no found thing: the design has its own parts in those places.
- The trait's text was never shown anywhere. It is now in the bubble, except for a robot that needs help.
- `--rc-shots` saved no pictures on Windows, because it only took paths that begin with "/".
- The 20 trait texts in German, Spanish, French, Japanese, Portuguese and Chinese: `tools/words/new/playtest-robot-character.json`. `locale/` is not touched.

Files outside the character's own: `robots/sphere/sphere_crew.gd` (4 lines), `robots/sphere/sphere_crew_dev.gd` (5 lines, the start flag), `planet/orbit/orbit_crews.gd` (one line, the bubble), `docs/README.md` (1 line).

## Cost

Only robots with a body carry a character, 48 at most (`SphereCrew.max_near`). A waiting one looks round twice a second; 1 / 2 / 3 / 3 play at once from Low to Ultra. A playing one writes to its body only when something changed.

## How it was tested

TESTS NOT RUN YET.

## Where to look

In the game, with Lumi beside three robots of one model:

`-- --fresh --save-dir=rc --planet-start=ochre --orbit-planet=ochre --orbit --no-intro --rocket --robot-character=sand_sifter:heap+follow --rc-shots=C:/some/folder`

Without `:heap+follow` the robots' own habits come. `--rc-hour=0.5` sets the time of day, `--rc-dist=5` the camera, `--rc-for=60` the seconds. It ends by itself, with 1 when an act could not be played.

All found things on flat ground: `res://tools/robot_character_preview.tscn -- --no-intro --quality=2 --robot-character=all:things --out=C:/some/folder/things`

Look at, on Low and on High: a found thing close up, a heap being set down, a robot on the Bot Bay's deck, and the bubble with its second line, also in a long language.

## UNTESTED

- The drawn game: how the habits, the found things and the bubble look, on any preset.
- Sound.
- The translations in the game. They were written by hand and not read by a native speaker; whether every sign is in the game's font was not checked.
- Frame time in the real game.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
