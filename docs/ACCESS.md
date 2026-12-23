# Accessibility options

The table is `systems/access.gd` (`Access.FIELDS`): tab, place in the settings file, default, range. `Settings`
declares each field, and saves, loads and resets them from the table. The rows are in `ui/access_rows.gd`.
To add one: a line in the table, a `var` in `autoload/Settings.gd`, a row, and the place in the game that reads it.
Every default keeps the game as it was. `tests/test_access_settings.gd` checks all of them.

Ask these, not the fields, where the game reads them:
- `Settings.calm_light()`: no flash and no flicker (Less flashing, or Reduced motion).
- `Settings.show_shapes()`: shapes beside colours (the option, or any colour-blind mode).
- `Settings.hud_factor()`: how much larger the HUD is drawn, held against interface scale and text size.
- `PuzzleHelp`: how forgiving a puzzle is and whether it may be skipped.

## The guide (Settings > Gameplay > Guide)

Read live, so a change counts at once. "Show me the way" in Juno's bar (`GlimDirector.ask_way`) works at every
level, also with the guide off: it is an answer. For `Objectives.WAY_S` the trail is the strong one.

| | Off | Normal | Strong |
|---|---|---|---|
| Juno's light (`glim_projection.gd`) | none | 3 arrows, short | 8 cyan arrows, nearly always, also with the HUD hidden |
| Marker (`waypoint.gd`) | badge, no swell, no edge arrow | badge or compass strip | badge stays beside the strip |
| Cleaning on the spot (`Objectives.marker_target`) | no marker | no marker | marker |
| Nudge while standing still | card only | after 50 s | after 30 s, with a hint on every step |
| Lost but busy (`Objectives._lost_tick`) | never | after 5 min | after 3 min |
