Requested by Lucas

# Tidewell: chess by bottle post, and one switch for each surprise

Not READY yet: the tests of this branch have not run, and nobody has looked at a picture of it. It needs a review.

**What is new for a player**
- Two keepers of old Tidewell, Hedda and Jory, were not speaking. They played chess by message in a bottle. Their bottles wash up, one a visit and each on another island: the first when two bases are awake, six during the chapters, the other six after the harbour radio is answered.
- The board stands at Corran Rig. When Lumi comes near, it catches up with the letters he has read. After the twelfth bottle he makes the last move himself.
- Nothing here is a step of the route, has a price or a clock, or stops the player. A bottle gives 25 seconds of the planet's income, the end of the game 90 seconds and 40 Parts.

**The switch, for the other surprises** (regatta, favours, drift, catch)
- A part is one file, `planet/planets/tidewell/fun_<oneword>.gd`. It is in the game when that file says `const IN_THE_GAME: bool = true`. `fun.gd` finds it by itself and needs no change.
- Helper files have a second underscore (`fun_chess_words.gd`) and are never taken for a part.
- `--tw-fun=PART` plays a part that is not switched on yet.

**What changed**
- `planet/planets/tidewell/hooks.gd`: ONE line, right after `host.add_child(sea)`, which adds `fun.gd` to the planet. This file belongs to another job.
- From the parked branch `team/tidewell-fun` (PR 371): `fun.gd`, `fun_part.gd`, `fun_chess.gd`, `fun_chess_words.gd`, `fun_chess_props.gd`, and the dev tools `tools/tw_fun_preview.gd`, `tools/tw_fun_props.gd`, `tools/tw_fun_props.tscn`. The regatta, favours, drift and catch stay there.
- Different from the parked branch: the switch above; a bottle or the board that finds no free place looks again after 20 seconds instead of giving up for that visit; a bottle remembers its own island.
- `tests/test_tidewell_chess.gd`: new.
- `tools/words/new/playtest-tidewell-chess.json`: all texts in German, Spanish, French, Japanese, Brazilian Portuguese and Chinese. `locale/` is untouched.
- Saves need no migration: everything is in one new flag, `tw_fun`.

**How it was tested**
- Nothing has run yet.

**UNTESTED**
- The tests of this branch, and `--import`.
- How the bottle, the board, the pieces and the tern look, and how they sound. Nobody has seen them drawn on this version.
- Playing it by hand, with a controller, or on Low.
- The exported game. The switch lists the planet's folder with `ResourceLoader.list_directory`; that this also finds the parts in an export has not been tried.
- The translations have not been read by a native speaker, and long letters have not been looked at on the page in any language.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
