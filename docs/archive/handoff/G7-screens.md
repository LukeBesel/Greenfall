# Hand-off: track G7 "screens" (paused 9 Dec 2026)

Written for a model that has never seen this session. Read `docs/archive/HELPERS.md` (rules for every track), `CLAUDE.md` (commands),
`docs/ART_DIRECTION.md` section 7 on branch `art/direction` (the interface rules), then this page.

## Where it is
- Branch `game/screens`, head = the commit that adds this file, on top of `739b1a18` (= integrator's `wt/batch5` merged + this
  track's work). Draft PR #7 (not to be merged from the PR; the integrator merges branches). `33df1283` is already inside
  `wt/batch5`; the commits after it are not (list under "Not yet in the batch").
- The integrator session is `session_01RfzdfCucsHSY2tLsWjATmX`. It merges; never push `claude/**` or `wt/**`.

## What this track owns now
`ui/inst.gd` (the one look), the workbench / Bot Bay list (`ui/list_detail.gd`, `ui/bench_kit.gd`, `ui/upgrades_screen.gd`,
`ui/holo_frame.gd`), Locker, Codex, Glim panel, documents, photo panel, extras, rocket list and map cards (colours and frames
only in `ui/rocket_picker.gd`, `ui/globe_view.gd`; never the map's input or its water colours), `ui/system_map.gd`,
`ui/to_be_continued.gd`, the title (`ui/main_menu.gd`), `ui/item_picture.gd`, `ui/pictures/`, `tools/item_pictures.*`,
`tools/screens_sheet.py`, `tools/ui_audit_run.gd` additions, `docs/qa/screens/`.
Other tracks' versions were kept for: hotbar, notify stack, goal / objective / checklist cards, step icons, hud_readable,
settings, pause menu, profile and world pickers (small fixes of mine in hud.gd, subtitles.gd, key_hints.gd, currency_cluster.gd,
profile_picker.gd and late_menu.gd are named below).

## Rulings in force
- Style B "painted hardware" for every screen, the lighter glass chips for the in-play HUD (integrator and art director, 8-9 Dec;
  the owner may veto). `--ui-style=a` shows the other variant. Amber = the one action; the off-white plate = the selected row
  only; cream text; no cyan (it is Lumi's), glow, chamfers, scanlines, hazard strips; world dimmed 50% behind a screen.
- One planet: nothing on a screen points at other planets (`OnePlanet.on()` / `Homeward.next_closed()`).
- One verb: you BUY an upgrade level, you BUILD what stands (words track).
- Nothing may be cut or overlap at 1280x720, 1440x900, 1920x1080, scale 1 and 1.5; the message bar and the HUD never overlap.
- The end card only shows for an old save that saw the old finale (travel and film tracks confirmed); no card after the film.

## Done and tested
- The look, the conversions and the layout fixes: see `docs/archive/ROADMAP.md` "8 Dec, track G7" and the boards
  `docs/qa/screens/style_b.jpg`, `batch5_*.jpg`, `stage2_board.jpg`, `stage3_board.jpg`.
- Last FULL `tools/run_tests.sh`: on `9de783fc` (9 Dec): GUT 1725 / 1725; check_exit all PASS except `walk_input`
  ("RB tapped: the next tool 0 -> 0", another track's known fault).
- On `33df1283`: `tools/check_exit.sh --only=` walk_screens, walk_pad_screens, walk_pad_title, title_walk: PASS.
- After that (commits below), checked one by one:
  - Title, three profiles, scale 1.5: `--menu --title-walk` step 3b FAILS without `_fit_rows` and PASSES with it.
  - Detail pane under the item picture: `--ui-audit` rule `_check_detail` fails on a 260 px picture; 0 issues in en/de/fr/pt_BR at
    1280x720, 1440x900, 1920x1080, scale 1 and 1.5 (screens workbench, system).
  - HUD fixes (rate, base line, key strip): tests touching CurrencyCluster / KeyHints / HUD: 150 / 150.
  - Rendered and looked at: `docs/qa/screens/stage3_board.jpg` (workbench panes whole, system card, end card, title at 1.5).

## Not yet in the batch (commits after 33df1283, all pushed)
1. Title `_fit_rows` (ui/main_menu.gd) + title_walk step 3b (tools/title_walk.gd); end card still re-cropped.
2. `_fit_picture`, `detail_fits`, `picture_shown` (ui/list_detail.gd); `_check_detail` (tools/ui_audit_run.gd); no "Bloom Core"
   bar on the system card in one-planet mode (ui/system_map.gd).
3. HUD: no "+N/s" before the first robot (ui/currency_cluster.gd), the ground line gives way to the message bar at once
   (ui/hud.gd `_update_context`), key strip backing 0.82 (ui/key_hints.gd).
4. `docs/qa/screens/stage3_board.jpg`, merge of `wt/batch5`.

## Not verified
- NO full test run on the head: one was started on `739b1a18` and stopped at the pause after 11 check_exit steps had passed
  (none failed up to there; the GUT part had not reported).
- The three HUD fixes (item 3) were unit-tested but NOT rendered: nobody has looked at the first view after the film with them.
- Garden Mode's label on a controller (ui/late_menu.gd, one line): not rendered on a pad.
- The key strip "too dim" report: only the backing was darkened; not compared before / after in a frame.
- Nothing was seen on a real Mac GPU: every picture is software GL at the Low preset.

## Half done
- Bot Bay restructure (robots track's findings: upgrades hidden behind the MODELS / ROBOTS tabs; too many numbers in the detail
  pane). Nothing is coded. A proposal was sent to the robots track (`session_01RfzdfGmaHT1r9gJRVte9eq`), no answer yet: one list
  without tabs; a robot's next model step as a quiet second button under its own Build button (the same `act` the "tier_<id>" row
  runs, rows built in `ui/bench_bots.gd`); one line of numbers. Open questions put to it: what the ROBOTS tab must keep
  reachable, whether a walk clicks the tabs or "tier_*" rows, whether Seedling and Drip rows should be listed at all.
- The end card's still (`ui/pictures/ending_home.jpg`) is from a fresh game: the town in it is not green. A green one needs a
  late-game state or the film track's run with the town grown; the art director asked for "the green town at dusk".
- Item pictures: Lumi's single upgrades all show the same picture of Lumi; there is none for the rocket, base levels or Glim.

## Next three steps
1. `git fetch origin wt/batch5 && git merge origin/wt/batch5`, then the full `tools/run_tests.sh` on the merged head; hand the
   sha to the integrator with `docs/qa/screens/stage3_board.jpg`.
2. Render the first view after the film and the play HUD at scale 1 and 1.5 and LOOK at the three HUD fixes (message bar vs
   "LANDING YARD  BASE", key strip, no rate before a robot).
3. Bot Bay: read the robots track's answer (or ask again), then build the one-list screen in `ui/bench_bots.gd` /
   `ui/list_detail.gd`; keep row ids and `act` callables; render at 1280x720 and 1440x900, scale 1 and 1.5; run
   `walk_home`, `walk_stations`, `walk_screens`, `walk_pad_screens`.

## Commands
- Every screen as pictures (about 40 min; one render at a time): see `docs/qa/screens/README.md`. Short form:
  `xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-driver opengl3 --resolution 1280x720 -- --fresh --orbit
  --no-intro --give=48 --quality=0 --ui-audit --ui-audit-locales=en --ui-audit-sizes=1280x720,1440x900 --ui-audit-scales=1,1.5
  --ui-audit-screens=workbench,system,tbc --ui-audit-shots=/abs/dir`, then `python3 tools/screens_sheet.py /abs/dir OUT`.
- Layout by numbers (headless): `godot --headless --path . -- --fresh --orbit --no-intro --ui-audit
  [--ui-audit-locales=en,de,fr,pt_BR] [--ui-audit-screens=workbench,locker]`; title: `-- --menu --ui-audit`.
- Bot Bay picture: add `--open-botbay=95 --give=400 --robots=scoopie:2 --ui-scale=1.5 --shot=/abs/x.png --shot-delay=112
  --quit-after=116` to a rendered orbit run. Title with three profiles: `-- --menu --sample-profiles=3 --menu-long-save
  --ui-scale=1.5 --shot=/abs/t.png --shot-delay=40 --quit-after=43`.
- Item pictures again after a model changes: `xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3
  res://tools/item_pictures.tscn -- --fresh [--only=id,id]`.
- Walks: `tools/check_exit.sh --only=walk_screens` (also walk_pad_screens, walk_pad_title, title_walk, walk_home, walk_map).
- Never edit files in the tree a test run is using; after a run `git checkout -- screenshots && git clean -fdq screenshots`
  (the suite leaves logs and lock files there; do not commit them).

## Traps met
- A fresh clone needs `godot --headless --import --path .` (twice after a merge that adds classes) before anything runs.
- `HoloFrame.hide_hud` hides layers by `visible`; code that sets a layer visible on every modal change undoes it (it happened
  with the message bar: see `ui/subtitles.gd` `_check_under_screen`).
- `ListDetail` refreshes every 0.25 s; anything sized from layout (the picture) must be recomputed there, deferred.
- Row names use the regular face: the heavier one was 3-5 px too wide in French and Portuguese at scale 1.5.
