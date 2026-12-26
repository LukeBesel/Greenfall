Requested by Lucas

Reviewed by a second helper. Tests asked for, no result yet.

## What is new

When Lumi wakes a far base, its landmark can do something of its own: a light goes round, a horn clears its throat, a crane lowers a crate of ducks. This is the shared part, for all planets: thirteen acts and the part that plays them. **Nothing changes in the game yet**, because no planet has a file with acts. Ochre, Tidewell and Rime get theirs in small changes after this one. **Anvil gets words only**: its 19 landmarks have shows of their own in `team/playtest-anvil-small`, and a base must not play two. A test keeps that. How to write them, and which act does not suit which landmark: `docs/WAKES.md`.

This is the parked `team/base-wake` (PR 370), brought up to the newest `team/update-one`.

One way is kept. `data/street_wakes.json` is something else (small moments while Bellford is cleaned) and is not touched. `team/verdance-fun-wakes` has moments for Verdance's landmarks only; it stays parked. Verdance has no file here and a test keeps it so.

## What was changed

- `planet/sites/wake/`: the player of the moments, the view, thirteen acts and what they are built from. After the merge:
  - a planet without a file wakes exactly as before (before, the view would have moved everywhere);
  - what an act leaves behind is put up anew after every new level of the base. Ochre, Tidewell and Anvil build the whole base again for a level, and it kept the old places there;
  - a new level or a flight in the middle of a moment ends it cleanly, and the music's stinger is never lost;
  - a base that is still going up when it wakes has its moment as soon as it stands.
- What the review changed:
  - an act looks for its place a few physics steps after the base stands. Before, its rays could miss new walls and floors, above all after a load, and a thing could stand somewhere else than at the wake;
  - a film ends the moment, and none begins during a film. A map or a film that opened in the middle remembered the wake's camera, which was then gone: now the view goes back to Lumi;
  - the view starts only from a place that sees the landmark, never under the ground, not while Lumi walks or a screen is open. The right stick brings it home, too;
  - the moment is in the group `surprise`, so other small surprises can wait for it;
  - a block with words only (Anvil) moves no view;
  - an act that never ends stops after 40 seconds; bell, searchlight, bulbs and crane arm are not drawn from far away; the bell's place no longer depends on where Lumi stood.
- `planet/sites/hub_purpose.gd`: a small hook in the wake, and no new level while a moment plays.
- `data/wakes/_kinds.json`: empty on purpose.
- `tools/wake_preview.gd`: plays the wakes in the real game (dev only).
- `tools/words/new/playtest-base-wake.json`: the four sentences of the old radio, in six languages. `tools/extract_strings.py` already collects the sentences in `data/wakes/`.
- `docs/WAKES.md`, one line each in `docs/ADJUSTING.md` and `docs/README.md`.

## How it was tested

On the Windows laptop, without a window, 25 December, on `team/update-one` 985cdf24c: `test_wakes` 19 of 20 passed, `test_wakes_bases` 4 of 5, `test_hub_sites` and `test_every_test_loads` all, `test_far_yard` 56 of 58 (one of the two is only this laptop's texture warning). The causes, all in the tests:

- Woken bases are kept by number for the planet Lumi is on. The two tests of the wakes went from planet to planet in one save, so a base with the same number as one before was awake already. Each base has a fresh save now.
- `test_far_yard`: `test_hub_sites` ran before it in the same program and left the yard search in slices of 4 ms a frame, which is right in play; then 120 frames are too few. `test_far_yard` sets it back now. Nothing of this branch is in it.

Asked for again after these repairs, no result yet.

The tests cover: every act on 11 kinds of landmark from the wake to the end and after a load; a quit, a flight, a film, a map, a second wake and a new level in the middle; a base that still goes up; a planet without a file.

## UNTESTED

- UNTESTED: by hand in the game, and how any act looks or sounds. The tests run without a window.
- UNTESTED: `tools/wake_preview.gd`.
- `python3` is not on this laptop: `words/check.py` was not run on the translations.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
