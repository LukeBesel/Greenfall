# Hand-off: track G4 playtest (play-tester and controller), paused 9 Dec 2026

For a model that has never seen this session. Read `docs/archive/HELPERS.md` (rules, tracks, the owner's direction of 8 Dec)
and `CLAUDE.md` (every check) first.

## Where it stands
- Branch `game/playtest`, head = the commit that adds this file (parent eeec7ff). Draft PR #14 against
  `claude/kind-wright-rhxixd`; the integrator merges branches, never merge the PR by hand. Push only to `game/playtest`.
- The branch is `origin/wt/batch5` 5726ce9 merged, plus this track's work. The tree compiles; the working tree was clean
  at the pause.

## Done and tested
- **Full `tools/run_tests.sh` on 1f75330** (batch5 5726ce9 + G4): GUT 1721 / 1724, check_exit 39 jobs, 4 failed
  (`walk_travel`, `walk_travel_all`, `beam_audit`, `walk_input`). Each of them, and the 3 GUT failures
  (`tests/test_bloom_closed_release.gd` x2, `tests/test_end_card_overlay.gd`), failed the same way on a clean worktree
  of batch5 5726ce9 with no G4 change. They are batch5's, by track in `docs/archive/PLAYTEST_CRITIC.md` ("Suite on this tree").
- **A full run on eeec7ff was stopped by the pause** after GUT (1722 / 1725, the same 3 failing) and 6 check_exit
  steps, all passed, among them `walk_travel`. So `walk_travel`'s failure on batch5 ("hex 29221 stopped at 77%",
  "Lumi carries a bale to sell (0)") comes and goes: it is not settled, and "flaky" is not a cause.
- **Controller, three walks with joypad events only** (each fails on any key or mouse event, and on a key or mouse word
  or a keyboard badge on screen); jobs in `tools/check_exit.sh`, all passed on eeec7ff's content:
  - `walk_pad` (`tools/walk_pad.gd`, runs the steps of `tools/walk_opening.gd` in its pad mode): film A / B, key strip,
    stick and bumpers, the Command view opened by accident and left with B, workbench and Bot Bay by D-pad and A,
    Start and Settings, the map, Quit and Continue from the title twice, to the first robot.
  - `walk_pad_screens` (`--walk-pad --walk-pad-screens --rocket --locker --glim --glim-music`): Locker; the pause menu's
    Codex, Keepsakes, Photo mode (the camera bot is given in the walk) and Radio; Glim's panel; one rocket flight.
  - `walk_pad_title` (`tools/walk_pad_title.gd`, `--menu --walk-pad-title --save-dir=NAME`): PLAY, profile buttons,
    Settings, the Profiles page, Delete behind its question, the Rename box left with B.
  - `--walk-pad-fault` sends one key press: the walk fails, as it must.
- **Game faults fixed here** (each with a check that failed before):
  - A Bot Bay bought at a far base was forgotten at the next save (`GameState.orbit.bot_bays` not kept by
    `SliceOrbit.persist_save`). The integrator cherry-picked it. `tests/test_g4_save.gd`.
  - The pause menu's "Photo mode" button did nothing (a signal nobody listened to). `ui/pause_menu.gd`.
  - B / Esc leaves the Command view (`scenes/slice_orbit.gd`, 5 lines); Settings' first page "Mouse sensitivity" on a
    pad is one "Look speed" row; no `[P]` / `[N]` / `[Share]` tags in the pause list on a pad; the Locker preview and
    the radio name pad controls on a pad; rebinding onto the radio's N or Garden Mode's H shows a conflict
    (`Settings.FIXED_KEYS`). `tests/test_g4pad.gd` (7 tests).
- **`tools/save_storm.gd`** (`--save-storm`): in an autoplay, the live state's key paths before and after every save; a
  planted key (`--save-storm-fault`) is reported LOST; 166 saves at home and 94 at a far base on batch5 lost nothing.
- **`docs/archive/PLAYTEST_CRITIC.md`**: top section = batch5 played New Game to the second base as a first-time player (table
  of every "did not know what to do" moment, by track; sent to the integrator). Below it the list of 8 Dec, played on
  OLD main 5874e71 (before the art, the planting removal and the new travel): kept for its evidence, several items are
  answered since (the first-robot wait, "While you were away", workbench readability). Boards: `docs/qa/g4_*.jpg`
  (old build).

## Half done
- Nothing half written in code. The full suite on the head commit did not finish (see above): rerun it first.
- Rendered frames of batch5 exist only for the opening (film, first view, checklist, pause, Settings, first upgrade,
  workbench, title, Baler); they were in the session's scratchpad and are gone. Base 2, the flights and the ending
  were not rendered or looked at on batch5.

## Not verified
- A real controller in a real hand, a real Mac, anything about sound. Renders here are software GL, 960x540, Low.
- Whether `walk_travel`'s intermittent failure on batch5 is a game fault (real scooping not finishing a hex at Stack
  Works) or a walk fault. It is G2's walk; the first failing line is "hex N stopped at 7x% (4x pieces left, 0 over the
  lift)".
- Photo mode's own controls on a controller beyond open, read the hint, leave.

## Next three steps
1. `git fetch origin wt/batch5 claude/kind-wright-rhxixd`, merge the integrator's current batch into `game/playtest`
   (expect conflicts in `tools/check_exit.sh`, `locale/*`, `CLAUDE.md`; after taking theirs for locale run
   `python3 tools/extract_strings.py` and translate "Look speed" and "Right stick to turn  ·  Triggers to zoom" again
   in the six .po files), then the full `tools/run_tests.sh` and a hand-off message to the integrator with the sha.
2. Play that tree from New Game to the ending as a first-time player: `--fresh --orbit --autoplay --soak --clarity-log
   --time-scale=8 --quit-after=2400`, and rendered frames that you LOOK at: `--walk-pad --walk-pad-shots=DIR`,
   `--walk-home --walk-home-noreload --walk-home-shots=DIR`, `--walk-travel --walk-travel-shots=PREFIX`,
   `--verdance-ending=4` with `--intro-frames`. Update the top section of `docs/archive/PLAYTEST_CRITIC.md`, send findings to
   the integrator labelled by track.
3. Controller leftovers: Rename on the profiles page opens a text box a pad cannot type in (hide it on a pad or offer
   ready names; `ui/profile_picker.gd`, G7's file); `ui/late_menu.gd` still shows "Garden Mode [H]" on a pad; D-pad
   down opens the Command view before any robot exists (G11's decision); photo mode's free camera on a pad.

## Commands
- All checks: `tools/run_tests.sh` (about 40 minutes here at 4 jobs; three machine restarts happened during long
  waits, so poll in short waits and push before long runs).
- This track's: `tools/check_exit.sh --only=walk_pad,walk_pad_screens,walk_pad_title`;
  `godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_g4pad.gd,res://tests/test_g4_save.gd -gexit`;
  `godot --headless --path . -- --fresh --orbit --no-intro --autoplay --time-scale=8 --save-storm=15 --quit-after=700 --save-dir=X`.
- After adding a `class_name` script run `godot --headless --import --path .` once, or load it by path as
  `planet/sites/orbit_sites.gd` does for the walks (an unknown class name stops every script that depends on it).

## Rulings and open questions I worked under
- The owner's direction of 8 Dec (top of `docs/archive/HELPERS.md`): one planet, looks and feel first, no bugs, easy guidance
  ("one card, one beam, no bursts"), Moon Sweepers mood, nothing that feels generated. The glossary there: trash,
  base, rocket, signal tower, workbench, robot, map.
- Stay in the track's files; a change elsewhere is as small as possible and named in the hand-off. Outside-track files
  touched: `ui/settings_panel.gd`, `ui/pause_menu.gd`, `ui/lumi_builder.gd`, `ui/tunes_picker.gd`, `ui/main_menu.gd`
  and `planet/sites/orbit_sites.gd` (hook lines), `scenes/slice_orbit.gd` (5 lines), `autoload/Settings.gd`
  (`FIXED_KEYS`), `tools/walk_opening.gd` (the prompt check reads the HUD's line), `tools/check_exit.sh`, `CLAUDE.md`,
  `locale/*` (two strings).
- Never skip or loosen a check; a fault where a child can get stuck or lose progress is a blocker.
- Open: is the Command view allowed to open with no robot; should Rename exist on a controller; is `walk_travel`'s
  intermittent failure the game's.
