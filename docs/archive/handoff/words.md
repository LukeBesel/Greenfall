# Handoff: track G10 "words" (paused 9 Dec 2026)

For a session that has never seen this work. The track owns every word the player reads:
`locale/**`, WREN's lines and other story text data, Codex text, names of places, robots and
upgrades, `tools/extract_strings.py`, `docs/LOCALIZATION.md`. Rules for all tracks: `docs/archive/HELPERS.md`.

## Where it stands

- Branch `game/words`, head `a5c5cc24` (plus this file). Draft PR #10 against
  `claude/kind-wright-rhxixd`. The integrator merges this branch into `origin/wt/batch5`; do not
  rewrite history (the owner's `game/story` thread, PR 47, is stacked on it).
- The tree compiles. Six languages are complete: `python3 tools/l10n_status.py` shows 4061/4061.
- Nothing is half done in the sources. One thing is half VERIFIED, see "Not verified".

## Done and tested

Stages 1 to 8 are in `origin/wt/batch5` and were tested there:

| Stage | What | Table |
|---|---|---|
| 1 | The first hour's text; one name per thing (trash, base, rocket, signal tower, workbench, robot, map); WREN's live lines in one voice | `docs/qa/words/stage1.txt`, before/after `docs/qa/words_first_hour.md` |
| 2 | WREN's curiosity, outpost and museum lines (one per signal stage); the 8 never-spoken pools deleted | `stage2.txt` |
| 3 | Last second names (fleet, hub, survey, hopper) | `stage3.txt` |
| 4 | One verb for paying (buy an upgrade, build what stands); Bot Bay labels; extractor reads `_tr()` | `stage4.txt` |
| 5 | Second names in other tracks' text; fabricator status lines translated | `stage5.txt` |
| 6 | Goal data wording (objectives, goals, reasons, research, requests, achievements) | `stage6.txt` |
| 7 | The toast after the ending film | `stage7.txt` |
| 8 | A woken base is "awake" (was also "restored") | `stage8.txt` |

Last full `tools/run_tests.sh` that finished: on `d5573f29` (stages 1 to 8 on batch `bd8e39ce`):
GUT 1735 passing, 0 failing; `check_exit` 40 PASS, 0 FAIL; exit 0.

## Not verified

- **Stage 9** (`stage9.txt`; commits `9552a2e6`, the extractor commit after it, `a5c5cc24`): the
  first-time playtest's rulings. "District" is gone, "Thriving" is only the top hex level's name
  ("fully green" in sentences), robot upgrade rows are Speed / Pick-up speed / Load / Bale quality /
  Bales carried, WREN's briefing says what the Bloom Core is ("Green is what your Bloom Core runs
  on..."), `tools/extract_strings.py` reads `research.json` `line`, Chinese level name Thriving is 兴旺.
  The full run on `a5c5cc24` was stopped for the pause after about two minutes: NO test result
  exists for stage 9. Not even `tests/test_l10n.gd` was run after the last two commits.
  Likely to need a look: `tests/test_wren.gd` (the briefing must contain "Cradle", "Verdance",
  "home": it does), `tests/test_story_reasons.gd` (card reasons under 60 characters),
  `tests/test_l10n.gd` `test_cjk_glyphs_render` (new Chinese characters 兴旺 were in older strings,
  so the font subset should have them; if it fails: `python3 tools/build_cjk_fonts.py`),
  and any test that names a robot upgrade row ("Drive Motors" etc. in `data/robots.json`).
- Nothing in this track was ever rendered. Labels changed length (list sent to the screens track,
  G7): Bot Bay header and table, robot upgrade rows, map card, fabricator status.
- The translations were written by AI translators and never read by a native speaker.

## Next three steps

1. `git fetch origin wt/batch5 && git merge origin/wt/batch5` (on a `locale/*.po` conflict:
   `python3 tools/l10n_union.py`, then `python3 tools/extract_strings.py`, `git add locale`), then
   the full `tools/run_tests.sh` (about 20 minutes on 4 cores). Fix what stage 9 broke, hand the sha
   to the integrator with the test numbers.
2. Check the Bloom Core ruling in play: `godot --headless --path . -- --fresh --orbit --no-intro
   --autoplay --time-scale=8 --clarity-log --quit-after=600` and confirm WREN's briefing line comes
   before any "Bloom Core" toast; if a toast comes first, tell the guidance track (G12).
3. Read what is left: the restructured Bot Bay rows (G7 + G11) once in the batch; the Codex and the
   pause / settings screens for engineer words; far-base and frontier WREN lines; robot status
   words (two sets: `robots/robot.gd` and `robots/sphere/crew_talk.gd`); "Bale stations" (a third
   meaning of station); Lv / level / Mk.

## How the work is done

- Reword English: put `old ==> new` lines in a table under `docs/qa/words/` and run
  `python3 tools/reword.py TABLE` (whole string literals only; `--dry` first and look at hits in
  `tests/` and `tools/`; never use it for one-word strings that are also node or part names: edit
  those by hand).
- Then `python3 tools/extract_strings.py`, `python3 tools/l10n_status.py --export` (writes
  `.l10n_work/todo.tsv`, untracked), write `.l10n_work/<lang>_<name>.tsv` per language
  (`=msgid<TAB>translation`), `python3 tools/l10n_merge_draft.py de fr es pt_BR zh_CN ja`.
- Quick checks: `godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_l10n.gd -gexit -glog=1`
  (also `test_wren`, `test_story_reasons`, `test_guide_clarity`, `test_v10ui`, `test_qa_fixes_c`).
  After a merge that adds classes run `godot --headless --import --path .` first.
- A full run writes temporary files under `screenshots/`: afterwards `git checkout -- screenshots`
  and remove `screenshots/.check_exit_print.lock` and `screenshots/check_exit_job_*.code`. Do not
  commit them.

## Rulings in force

- Glossary and WREN's voice: `docs/LOCALIZATION.md`, "Words: voice and glossary", and the short form
  in `docs/archive/HELPERS.md`. WREN is a tired, kind ship's mind; a line of hers never repeats its card.
- Kept as they are because tests hold them on the owner's word: WREN's crash message
  (`data/objectives.json` `brief` line 2: `test_v11film`, `test_v1guide_guidance`); the briefing
  names Verdance, the Cradle and home (`test_wren`); a card's reason line is under 60 characters
  (`test_story_reasons`); goal titles fit the goals card (`test_qa_fixes_c`).
- Goal data wording is edited by this track, data by the goals track (G1): tell G1 which entries.
- You buy an upgrade and build what stands. "Bloom Core" stays, taught by the briefing; "District"
  is gone; "Thriving" is only a level name.

## Open questions

- One-planet texts still name other worlds ("Other planets" in the rocket list, the map's "Solar
  system" button, the Mk V goal, Ochre lines): G1 / G2 must hide them; wording follows their choice.
- Japanese addresses Lumi as きみ in lines rewritten since 8 Dec and as あなた in older ones and in
  the ending film: a reviewer should settle one.
- Robot upgrade values still show units (" m/s", "/s", "x"); the robots track (G11) was asked to
  format them as "x1.2 faster" and plain counts.
- The two film lines proposed to the film track (G8) are proposals only, in its file:
  "Nothing grows in the trash. The people sleep, and we wait." and "Three hundred years. You kept
  the last plants alive."
