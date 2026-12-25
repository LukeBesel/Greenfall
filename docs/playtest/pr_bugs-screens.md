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
- Tests: `test_settings_language_row`, `test_settings_look_speed`, `test_pad_scroll`, `test_openers_that_walk`

## How it was tested

Not run yet. The runs are in the queue.

## UNTESTED

Everything above until the runs are through; the drawn game, a real controller, other languages.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
