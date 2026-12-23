# Accessibility options

The table is `systems/access.gd` (`Access.FIELDS`): tab, place in the settings file, default, range. `Settings`
declares each field, and saves, loads and resets them from the table. The rows are in `ui/access_rows.gd`.
To add one: a line in the table, a `var` in `autoload/Settings.gd`, a row, and the place in the game that reads it.
Every default keeps the game as it was. `tests/test_access_settings.gd` checks all of them.

Ask these, not the fields, where the game reads them:
- `Settings.calm_light()`: no flash and no flicker (Less flashing, or Reduced motion). A shader reads the same as
  `global uniform float calm_light` (0 or 1).
- `Settings.show_shapes()`: shapes beside colours (the option, or any colour-blind mode).
- `Settings.hud_factor()`: how much larger the HUD is drawn, held against interface scale and text size.
  A part of the HUD made of Labels is scaled by it from its corner of the screen (`HUD.grow_from`).
- `ReadableUI.px(n)`: the size for text drawn with `draw_string` (Labels follow Text size by themselves).
- `ReadableUI.drawn()`: how much larger a HUD part that is drawn whole is (dock, compass, markers): both sizes.
- What stands beside the tool dock asks `Hotbar.level_w()` and `Hotbar.band_half_w()`, not the constants.
- Boost as a toggle, the full jump from a tap and the mouse alone live in `planet/sphere/sphere_input.gd`
  ("One hand, or the mouse alone"); the mouse's action bar is `ui/mouse_bar.gd`. Anything that takes Lumi
  away without a screen calls `SphereInput.clear_toggles()`. Never fake a key with `Input.action_press`.
- `CloseButton.add(...)` (`ui/close_button.gd`): the Close or Skip button of a screen that only a key closes.
- `PuzzleHelp`: how forgiving a puzzle is and whether it may be skipped.
- `SphereInput.look_signs()`: what a look is multiplied by (both inverts, vertical look speed), in every view.

Shapes beside colours, for anything new that says something by colour:
- A robot job: `RoleMark.draw` / `token` / `texture` (`ui/role_mark.gd`). A new job needs a mark and a hatch there.
- Trash on the ground or the map: `cb_hatch` (`art/shaders/cb_hatch.gdshaderinc`) behind `if (cb_pattern > 0.0)`.
- A meaning colour on a 3D material or label: `FxPalette.shown(colour)`, asked again on `Settings.changed`.
