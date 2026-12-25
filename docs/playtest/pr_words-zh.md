Requested by Lucas

NOT READY: work in progress. About half of the texts are read (see "How far"). Needs a review. No native speaker has read it.

## What was wrong

The Simplified Chinese was complete, but it had two names for the same thing in many places, a few wrong meanings, stiff sentences and half-width marks between Chinese characters.

## What changed

Only `locale/zh_CN.po`, and only translated lines. No English text, no order, no placeholder.

## How far

Read from the start of the file to `data/codex.json` (title, settings, tutorial, goals, HUD, workbench, map, Bot Bay, research, WREN's lines, songs, planet data). The rest of the codex, the museum, and the chapters and letters of the planets are still to come.

## Tested

A script compared every changed line with the English one: the same placeholders in the same order, the same tags and line breaks, every character in the game's Chinese font, and all other lines of the file unchanged.

## UNTESTED

- `test_l10n` and `test_l10n_fmt`: not run yet.
- Nothing was looked at in the drawn game, so the length of the lines on buttons is not checked.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
