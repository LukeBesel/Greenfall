Requested by Lucas (jobs G7 and G8: the small base card under the compass)

Reviewed by a second helper. The first part (583d1d360) is already merged into `team/update-one`; new since then is only "What the review changed" below. Not READY: the tests have no result yet and nobody has looked at the drawn game (see UNTESTED).

## One clear next step at a time (G8)

At Raincatch the goal card said "Build the signal tower" (at home) while the small card said "Build the trash bin on the marked spot." At Lantern Lake it was hexes against the trash bin.

The rule, the same on all five planets: **while the goal card asks for something else, the small card only names the base; it says the base's next job once Lumi has begun there, or when no goal is up.**

- Begun means: something on the base's list is built, repaired, hired or worked on. The free trash bin on its marked spot is enough. Clean hexes alone do not count, because the goal card asks for those too and a crew cleans without him. It is read from what is already saved, so it holds after a load and older saves are fine.
- While the goal is this base's own job, the goal card says it alone, as before.
- A goal at another base ("Back to Garden Row", "Fly to the next base") used to hide the card altogether. Now it names the base Lumi stands at, so a player who goes elsewhere on purpose gets the same card everywhere.
- A base that is awake has no job left: it adds no "Next: fly to ..." beside another goal. The line above with its name and percent stays.
- The way home, the ending, films, races and the arrival title keep the screen to themselves, as before.
- The prompt at the landmark and the signs on the marked spots still say what a base wants, for whoever walks up to them.

Files: `planet/sites/hub_purpose.gd` (`goal_elsewhere()`, `begun()`, `_refresh()`), `tests/test_base_card.gd` (new), `docs/ADJUSTING.md`. Outside the job, one line each: `tools/clarity_log.gd` (a name alone is not counted as a second order), `tools/walk_bases.gd` (its message). `story/objectives.gd` and `data/objectives.json` are untouched. No new words.

## The small card is easier to read (G7)

Its text got lost in front of masts and ladders. The see-through plate, its colours and its sizes stay. Only the letters are helped:

- a firmer dark edge round every letter (about 1.75 px instead of 1.25 px at normal size) and a wider, soft shadow behind it, both in the card's own dark. The letters are always light, so this works over a bright noon and over black;
- both grow with Text size (they were one fixed width before);
- the second line uses the goal card's semibold letters instead of the thin regular ones.

Files: `planet/sites/hub_purpose.gd` (`keep_readable()`, four numbers above it to tune after the pictures), `tests/test_base_card.gd`. The other see-through cards are not changed.

## What the review changed

- With the HUD set to Hidden the goal card is off the screen, so the bare name was all a player saw at a base. The small card now says the base's job there, as it did before this branch (`goal_elsewhere()`).
- A long job in large letters ran under the goal card (Text size 130 %, for example the French line at Rime's heat pipe; by calculation, not seen). It takes a second line now (`_fit_body()`); every line that fits stays as it was.
- `tools/ui_audit_run.gd`: the layout audit measured the card without its second line while it only names the base. One line.
- Two new tests for the first two.

## How it was tested

Tests asked for, no result yet: `test_base_card test_hub_plan test_far_yard test_planet_guidance test_hub_sites test_unattended_base test_contrast`.

`test_base_card` takes every base of all five planets against every step of that planet's own route and goals.

## UNTESTED

- The drawn game: nobody has seen the card yet. The numbers for the edge and the shadow are reckoned, not looked at.
- Pictures needed: Raincatch (Anvil, base 11), Corran Rig (Tidewell, base 2), Lantern Lake (Rime, base 3) and Garden Row (Verdance, base 9), at noon and at night, on Low and High. Start the drawn game with
  `-- --fresh --orbit --no-intro --open-planets --planet-start=anvil --orbit-planet=anvil --save-dir=card --hop-skip --quality=0 --base-tour=PREFIX --base-tour-arrive --base-tour-hubs=11 --base-tour-time=0.5`
  with a PREFIX inside the project, like `screenshots/card/anvil` (a path with a drive letter is not saved on Windows, `DevHooks.save_viewport`), and look at `PREFIX_b11_arrive_clean.png`. The run waits two minutes for the loading, flies once and ends by itself. For the others: `tidewell` with 2, `rime` with 3, Verdance without the three planet options with 9. Night: `--base-tour-time=0.0`. High: `--quality=2`.
  As it stands the card must show only the base's name (G8). Once more with `--faryard-built` it must show the base's job as a second line (G7 for both lines). One of them also with `--locale=ja` and `--locale=de`, and one with `--text-size=1.3 --locale=fr`.
  The review found every one of these options in the code; none was run.
- The long walks (`--walk-bases`, `--walk-travel`) were read, not run.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
