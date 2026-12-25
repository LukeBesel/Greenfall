Requested by Lucas. NOT READY: no test of this branch has run yet, and it needs a review.

Settings and menus: four faults on a controller or with changed keys

## What was wrong

1. Settings, first page, on keys or a controller: after a step on the Language row the focus stood on
   "Quality preset", so the next step to the right changed the graphics.
2. Settings, "Look speed": on a controller it went from x0.3 to x2.3, but the stick only takes x0.5 to
   x2.0. It kept the mouse's number when a controller was picked up. The Controls page kept the number
   from before a change on the first page.
3. "Swap sticks" on: the long text beside a list (workbench, the Ark's bridge) scrolled along while the
   right stick walked the rows. With the focus on a row the text also went twice as fast as it should.
4. Goals, the map or Juno put on a button that also walks the menus (Goals on the D-pad: it has no
   button of its own on a controller): inside the Codex, the map and Juno's pages a step then shut or
   swapped the page. Such a button now opens the page in play and walks inside it, Back leaves, and the
   hints name Back.

## What changed

- `ui/settings_panel.gd` (1, 2)
- `ui/pad_scroll.gd`, `ui/ui_feel.gd` (3)
- `ui/menu_nav.gd`, `ui/juno_hub.gd`, `ui/globe_view.gd`, `ui/codex_screen.gd`, `ui/glim_panel.gd`,
  `ui/tunes_picker.gd`, `ui/lumi_builder.gd`, `ui/photo_mode.gd` (4)
- Tests: `test_settings_language_row`, `test_settings_look_speed`, `test_openers_that_walk` are new,
  `test_pad_scroll` is rewritten.

## How it was tested

Not run yet. The runs are in the queue.

## UNTESTED

Everything above until the runs are through; the drawn game, a real controller, other languages.
`test_photo_mode` was not run, although one condition in `ui/photo_mode.gd` changed.

## Found and not repaired

All of this was found by reading the code. Where a test exists it is named; the rest was not tried in
the game.

### The workbench (the lead's Mac)

- **A double click or a double A buys two things.** Buy something that can be built only once, or Juno's
  last level, and press again at once. `_do()` in `ui/list_detail.gd` refuses a second press within
  450 ms only for the same row. These rows leave the list at once, so the next row stands under the
  pointer, and on keys the choice falls back to the first row. Idea: also refuse within that time when
  the last row acted on is gone, and choose its neighbour. Test: `test_list_double_press` in commit
  `9765c8efb`.
- **Finished rows blame the money.** Choose belt speed, baler speed, recycler yield or a robot's upgrade
  at its last level and press: the row still offers the next level, and the refusal speaks of the price.
  `_upgrade_item` in `ui/bench_lists.gd` takes price and action off only for `fitted` upgrades. The
  same false line comes for finished research, the built Telescope, a look Lumi wears already
  (`ui/locker_editors.gd:161` and `:290`) and the Bot Bay while a robot is being put together
  (`ui/bench_bots.gd`, about line 355). Idea: a finished row has no price and no action and says
  "Fully upgraded."; a busy one says what it is doing. Test: `test_finished_rows` in commit `9765c8efb`.
- **The map on the D-pad shuts the workbench.** Put Map on the D-pad, LB or RB, open the workbench and
  take a step. `ui/upgrades_screen.gd:591` asks for `open_globe` first. One line repairs it:
  `MenuNav.opener(event, "open_globe")` (new in this branch).

### Outside `ui/`

- **Four parcel texts name the key E.** With a controller, or with Use on another key, the goal card
  still says "Press E": `data/parcels/anvil_ice.json:33`, `data/parcels/rime_moss.json:36`,
  `data/parcels/tidewell_lens.json:25` and `:44`. The card already turns `{interact}` into the right key
  (`Objectives.glyphs`). The translations have the same letter in them and must change with it.
  `tests/test_keys_in_text.gd` misses them because it does not look at names that end in `_why`.
- **Films name keys that were changed.** Move Back and Pause off Esc, then watch a film: the hint still
  says "Esc  skip", and Esc does nothing (`story/story_pause.gd:36` and `:48`). The hints with "/ Esc" in
  `story/tv_broadcast.gd:140`, `story/vision_player.gd:107` and
  `planet/planets/tidewell/lost_chart.gd:340` are written the same way.

### Small, in `ui/`, left as they are

- `ui/garden_placer.gd`: on a controller only D-pad left and right change the decoration. Put Goals, Map
  or Juno there and they are gone; the hint shows a dash.
- `ui/record_controls.gd`: the keys `[ \ ]` need AltGr on German, French and Spanish keyboards.
- `ui/scratched_cd_ui.gd`, `ui/world_picker.gd`, `ui/choice_box.gd`, `ui/profile_picker.gd` listen to
  Back only. With Back moved to another key, Esc no longer shuts them; the new key does.

### What was read

The parts of `ui/`, `player/` and `systems/` that listen to a key, a button or a stick, apart from the
measuring tool `systems/perf_bench.gd`. Fixed key names in texts were searched for in the whole game.
Files in `ui/` that only draw, and the long rest of `ui/hud.gd`, were not read line by line.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
