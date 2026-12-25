Requested by Lucas

Needs a review.

## What is new

When Lumi wakes a far base, its landmark can do something of its own: a light goes round, a horn clears its throat, a crane lowers a crate of ducks. This is the shared part, for all planets: thirteen acts and the part that plays them. **Nothing changes in the game yet**, because no planet has a file with acts. Ochre, Tidewell, Rime and Anvil get theirs in four small changes after this one. How to write them, and which act does not suit which landmark: `docs/WAKES.md`.

This is the parked `team/base-wake` (PR 370), brought up to the newest `team/update-one`.

One way is kept. `data/street_wakes.json` is something else (small moments while Bellford is cleaned) and is not touched. `team/verdance-fun-wakes` has moments for Verdance's landmarks only; it stays parked. Verdance has no file here and a test keeps it so.

## What was changed

- `planet/sites/wake/`: the player of the moments, the view, thirteen acts and what they are built from. After the merge:
  - a planet without a file wakes exactly as before (before, the view would have moved everywhere);
  - what an act leaves behind is put up anew after every new level of the base. Ochre, Tidewell and Anvil build the whole base again for a level, and it kept the old places there;
  - a new level or a flight in the middle of a moment ends it cleanly, and the music's stinger is never lost;
  - a base that is still going up when it wakes has its moment as soon as it stands.
- `planet/sites/hub_purpose.gd`: a small hook in the wake, and no new level while a moment plays.
- `data/wakes/_kinds.json`: empty on purpose.
- `tools/wake_preview.gd`: plays the wakes in the real game (dev only).
- `tools/words/new/playtest-base-wake.json`: the four sentences of the old radio, in six languages. `tools/extract_strings.py` is not touched here: the sentences in `data/wakes/` are collected for translation once `team/playtest-collector` is in.
- `docs/WAKES.md`, one line each in `docs/ADJUSTING.md` and `docs/README.md`.

## How it was tested

NOT RUN YET.

## UNTESTED

- UNTESTED: by hand in the game, and how any act looks or sounds. The tests run without a window.
- UNTESTED: `tools/wake_preview.gd`.
- `python3` is not on this laptop: `words/check.py` was not run on the translations.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
