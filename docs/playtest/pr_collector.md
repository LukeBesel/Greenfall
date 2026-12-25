Requested by Lucas

Needs a review. **Not READY until somebody has run the Python test once** (last section): the laptop it was written on has no Python to run it with.

**The text collector learns the new data files (job A19).** The next pieces of content keep their texts in places
`tools/extract_strings.py` did not read, so those texts would have stayed English in every language without any warning.

## What it reads now

| Files | Note |
|---|---|
| `data/planets/<id>/marks.json` | was read, but only `title`. Now also `wren`, `juno`, `lumi`, `call` |
| `data/planets/<id>/odd_finds.json` | was read, but only `line`. Now also `name`, `lumi`, `juno`, `done` |
| `data/wakes/*.json` | new: `line`, `says`, `lumi`, `juno`, `text`, `prompt`. Not `name`, which is a sound's id there |
| `planet/planets/<id>/fun_*.json` | new: Tidewell's regatta, catches and drift. The names of the regatta's boats stay as they are, the game shows them untranslated |
| `data/planets/<id>/fun/*.json` | new: Anvil's eleven files. Not `unit`, which only says how to count there |

The last two are read for every planet, not only for Tidewell and Anvil. New texts go to the end of the template, so the old ones keep their order.

A new field that a player reads still has to be named in `JSON_RULES` (or `FOLDER_RULES` for `fun/` and `wakes/`), as before.
Ochre's marks must be joined into `marks.json`, as their job says: `marks_early.json` and `marks_late.json` have no rule.

## Files

- `tools/extract_strings.py`: the rules and one short loop
- `tests/test_extract_strings.py`: new
- `docs/LOCALIZATION.md`: three lines

Nothing in `locale/` changed, and no text in the game.

## How it was checked

A stand-in in JavaScript did the JSON half of the collector. It reads the rules and the test's samples out of the Python
files themselves, so they were not typed a second time.

- Is the stand-in true to the Python tool? On this branch, with the old rules, it finds the same 5,827 texts from data files as
  `locale/greenfall.pot`, each with the same places.
- Old texts: with the new rules still 5,827. None lost, none added, same order.
- The eight samples of the new test: all texts found and nothing else. With the old rules all eight fail.
- The real files of `team/ochre-fun`, `team/tidewell-fun` and `team/anvil-fun`: about 1,200 texts found. No sentence is left out,
  apart from the five boat names and the place id "haul road". The one wake file there is (`team/base-wake`) has no text in it yet.

## UNTESTED

- **The Python itself was not run**, neither the changed tool nor `tests/test_extract_strings.py`. Please run once, on a computer with Python:
  `python3 -m unittest discover -s tests -p test_extract_strings.py` and `python3 tools/extract_strings.py --check`
- The stand-in does not cover texts in scripts and scenes. Their part of the tool was not changed.
- No Godot test was run: no file the game loads was changed.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
