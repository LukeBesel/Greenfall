Requested by Lucas

The finds themselves (`191f4f7d1`) are in `team/update-one` already, with better colours since `15fc85106`. What is left on this branch is the review by a second helper: one small repair, two translations, one test.

Not ready yet, one thing is missing: the tests are asked for and have no result yet.

## What is new

On Ochre, too, Lumi now scoops something odd out of the trash every few minutes: 24 finds of Ochre's own, with their own models. He holds each one up, thinks something about it, and it goes to a Lost and found crate at the depot. Until now only Verdance had this.

- Eight of them do something once in his hands: the sign that has said 0 since the mine closed turns to 1, the numbered eggs open (one, two, four), clockwork teeth take the two steps they saved up, a house of cards gives up.
- Four small stories are told by three finds each: the gloves, the safety manual, the missing mug and the chess game of A shift against B shift. The last one of each closes it with a line.
- Some belong to a place (a base, the haul road) and come first there. Whatever is left can be found anywhere, so nobody has to search.
- As on Verdance: they pay nothing, are on no list, and nobody asks for them.

The finds, their models and their texts are from `team/ochre-fun` (PR 375); nothing else of that branch is in here.

## What was changed

- `story/odd_finds.gd`: reads the file of the planet Lumi is on. Verdance's finds, order and pace stay as they were.
- `story/banter.gd`: `say()` can take more lines after the first one (one new optional argument).
- `data/planets/ochre/odd_finds.json`: the 24 finds. The first comes after 4 to 7 minutes of play on Ochre, then one every 4 to 7 minutes of scooping.
- `planet/planets/ochre/fun/ochre_fun_finds_props.gd`, `ochre_fun_finds_acts.gd`: the models and what eight of them do. New against PR 375: the fallen cards stay on their plank, because Lumi is holding it, and the crate shows a find as it was left (the 1 on the sign, the open egg box, the heap of cards).
- `tools/words/new/playtest-ochre-finds.json`: all 40 texts in the six languages. `tools/extract_strings.py` already reads them all from files named `odd_finds.json` (job A19).
- One line each in `core/planet_files.gd` and `docs/ADJUSTING.md`.

## How another planet brings its own (Anvil's 32 are next)

1. `data/planets/<id>/odd_finds.json` with `finds`; a row needs only `id` and `line`. The other keys are listed at the top of `story/odd_finds.gd`, and Ochre's file shows all of them. A planet without the file has no finds.
2. `models` in that file names a script with `static func model(id) -> Node3D`. `act`, `kept` and `places` are optional. Ids may be the same as Verdance's or Ochre's: every planet has its own save and its own models. Only `boot_right` and `boot_12` are taken: they are Verdance's pair.
3. More than 24 fit the same crate; they stand closer together.
4. Nothing in `story/odd_finds.gd` has to be changed for it. Look once whether the crate's place (`OddFinds.SPOT`) is free in that planet's yard.

## Saves

The flag is the same as Verdance's, `odd_finds`, and is written into Ochre's own save. An Ochre save without it gets its first find after one to three minutes of scooping.

## How it was tested

Asked for, NO RESULT YET: `test_ochre_fun_finds` (23 tests), `test_fun_finds`, `test_banter`, `test_yard_spots`, `test_planet_files`, `test_planet_words`. The helper who wrote the finds and the one who reviewed them have seen no test result.

What they cover: Verdance keeps its own finds; all 24 come up once, in five different orders, and the jokes in theirs; a save in the middle keeps them; an old Ochre save gets its first one; each is held up and let go, also with less motion set; each fits its place in the crate.

## The review

Read against the newest `team/update-one`, which is merged in:

- They count nowhere on purpose: not in the Codex, the museum, the goals or the achievements. Nothing is dug up, nothing pays.
- How often: 24 finds, 4 to 7 minutes of Lumi's own scooping between two, so a little over two hours of scooping for all. Ochre's story takes a bit more than three hours, so some are left for afterwards. Once a tenth of the planet is clean, none of them waits for more.
- Nothing in here is on Ochre already: no such thing or joke among its treasures, visions, moments, signs or Verdance's finds. The eight new treasures of job B4 (`team/playtest-ochre-treasures`, `ce013386f`) were compared too: none is the same thing or the same joke.

Changed by the review:

- A find that joins the crate while playing is one mesh now. The house of cards stood there as sixteen until the next start.
- Spanish and Portuguese: the MINE joke reads better (Spanish asked whether MINE was "the lady who owns it"). `locale/es.po` and `locale/pt_BR.po` still have the old line and need collecting once more.
- A test that the haul road is asked of the land itself.

## UNTESTED

- UNTESTED: a drawn game. Nobody has seen the finds in Lumi's hands or in the crate on Ochre yet. `--odd-find` holds one up after another, `--odd-find=card_house` always the same one, `--odd-shelf` fills the crate.
- UNTESTED: whether 4 to 7 minutes feels right on Ochre.
- UNTESTED: the translations have not been read by a native speaker. Every Japanese and Chinese character that the game did not use before was looked up in its fonts.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
