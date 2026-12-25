Requested by Lucas

# Tidewell: chess by bottle post, and one switch for each surprise

Not READY yet: the tests have been asked for and have no result, and nobody has looked at a picture of it. Reviewed by a second helper (see "What the review changed"). Everything but the repair of the use key is already in `team/update-one`.

**What is new for a player**
- Two keepers of old Tidewell, Hedda and Jory, were not speaking. They played chess by message in a bottle. Their bottles wash up, one a visit and each on another island: the first when two bases are awake, six during the chapters, the other six after the harbour radio is answered.
- The board stands at Corran Rig. When Lumi comes near, it catches up with the letters he has read. After the twelfth bottle he makes the last move himself.
- Nothing here is a step of the route, has a price or a clock, or stops the player. A bottle gives 25 seconds of the planet's income, the end of the game 90 seconds and 40 Parts.

**The switch, for the next surprises** (favours, drift, catch)
- A part is one file, `planet/planets/tidewell/fun_<oneword>.gd`, that extends `fun_part.gd`. It is in the game when that file says `const IN_THE_GAME: bool = true`. `fun.gd` finds it by itself and needs no change.
- Helper files have a second underscore (`fun_chess_words.gd`) and are never taken for a part.
- `--tw-fun=PART` plays a part that is not switched on yet.
- **One small surprise at a time:** a part begins something by itself only when `fun.may_begin()`, and says `on_now()` while its own moment lasts. `fun.at_ease()` is enough for what answers something the player did.

**What changed**
- `planet/planets/tidewell/hooks.gd`: ONE line, right after `host.add_child(sea)`, which adds `fun.gd` to the planet.
- From the parked branch `team/tidewell-fun` (PR 371): `fun.gd`, `fun_part.gd`, `fun_chess.gd`, `fun_chess_words.gd`, `fun_chess_props.gd`, and the dev tools `tools/tw_fun_preview.gd`, `tools/tw_fun_props.gd`, `tools/tw_fun_props.tscn`. The favours, drift and catch stay there. The regatta does too: the races in the game are `planet/races/`.
- Different from the parked branch: the switch above; a bottle or the board that finds no free place looks again after 20 seconds instead of giving up for that visit; a bottle remembers its own island.
- `tests/test_tidewell_chess.gd`: new.
- `tools/words/new/playtest-tidewell-chess.json`: all 66 texts in German, Spanish, French, Japanese, Brazilian Portuguese and Chinese. `locale/` is untouched.
- Saves need no migration: everything is in one new flag, `tw_fun`.

**What the review changed**
- Tidewell's surprises and the clean marks (`team/playtest-clean-marks`) wait for each other. `fun.gd` is in that branch's group `surprise`, and asks its list `systems/marks/surprises.gd` by path, so the two branches can come in any order.
- During one of the new boat races no bottle comes, nobody chats and the board waits.
- `fun.radio()` handed WREN a plain list, which `StoryArc.speak()` refuses. The chess does not use it, the favours do.
- A bale beside a bottle, or one in Lumi's arms, took the use key, and the bottle could not be opened. Now the bottle comes first, as at the game's other spots. The board comes first only for the last move and the note in the duck; a mere look at it leaves the key to the bale.
- Three new tests: the board after every single move, an island for every letter before and after the end of the story, and taking turns with marks, finds and races.
- The newest `team/update-one` (bbb6f229f) is merged in. Its harbour band at North Quay and the chess keep clear of each other: a bottle washes up at least 5 m from anything that has the use key (read, not run).

**Checked by reading, not by running**
- The game move by move: 1. e4 e5 2. Nf3 d6 3. Bc4 Bg4 4. Nc3 g6 5. Nxe5 Bxd1 6. Bxf7+ Ke7 7. Nd5, mate (Légal's mate; 6... Ke7 is the only legal move).
- Every text in the code has its six translations, with the same placeholders and paragraphs.

**How it was tested**
- Tests asked for, no result yet: `test_tidewell_chess`, `test_tidewell_outskirts`, `test_banter`, `test_races`.

**UNTESTED**
- How the bottle, the board, the pieces and the tern look, and how they sound. Nobody has seen them drawn on this version.
- Playing it by hand, with a controller, or on Low.
- Together with the clean marks: the test uses a stand-in for their list.
- The exported game. The switch lists the planet's folder with `ResourceLoader.list_directory`; that this also finds the parts in an export has not been tried.
- The translations have not been read by a native speaker, and long letters have not been looked at on the page in any language.
- A letter can be read once: the board tells how the game stands, but does not show old letters.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
