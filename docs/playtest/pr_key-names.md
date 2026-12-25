Requested by Lucas

# No sentence names a key by its letter (job C11)

NOT NEEDED: this repair is part of `team/playtest-tale-verdance` now, with a fifth sentence. Make no pull request from this branch.

## What was wrong

Four sentences on the card of the parcels between planets named the key "E". That is wrong for a player who changed the key or plays with a controller.

| Where | Before | Now |
|---|---|---|
| Ice for Anvil | Press E beside it to bring it back … | Press {interact} beside it to bring it back … |
| Moss for Rime | Stand at the pool's edge and press E. | Stand at the pool's edge and press {interact}. |
| Glass for Tidewell | Put it down with E, or bring it … | Put it down with {interact}, or bring it … |
| Glass for Tidewell | Walk round the crank, or hold E. … | Walk round the crank, or hold {interact}. … |

The card already puts the player's own key in place of `{interact}`: "[E]" on the keyboard, "[A]" on an Xbox controller.

## The rest of C11

- "Roll 1 km." and "Roll 10 km.": already gone from the game. Only unused old entries are left in `locale/`.
- Ochre lines that say "Dig": already gone. One history sentence says that miners dug there long ago, which is right.
- Sentences with a key letter: a search through the texts in `data/`, `story/`, `systems/`, `ui/` and `planet/` found these four. The speed test for developers names F9 and Esc, and those keys are fixed.

## Files

`data/parcels/anvil_ice.json`, `data/parcels/rime_moss.json`, `data/parcels/tidewell_lens.json`, `tools/words/new/playtest-key-names.json` (the four sentences in six languages), new `tests/test_texts_name_no_key.gd`, this text.

## Tested

Nothing yet: the tests are waiting for their turn.

## UNTESTED

- The drawn game: the card itself with these four sentences.
- Until the words are merged, the four sentences show in English in the other languages.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
