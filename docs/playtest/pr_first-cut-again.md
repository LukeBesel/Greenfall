Requested by Lucas

**State: needs a review by the save thread ("Put together the first update").** `team/playtest-first-cut`, made new on today's `team/update-one`. `autoload/SaveManager.gd` and `core/save*` are not touched.

## What was wrong

- Start a new game and lose power, or have the game killed, during the very first save. Only half a `slot_0.save.tmp` is left.
- The title shows CONTINUE, but it opens the Profiles page, and CONTINUE there says that the save could not be read. The only way out was Start over or Delete.

## What changed

- `systems/cradle_mode.gd`: `set_aside_cut_landing()` holds for a profile's only planet too. The half file is kept as `.broken`, the game starts from the beginning under the same profile name, and the player is told with a sentence the game already has. `select_world()` blanks the state in memory first, so nothing of another profile gets into the new game.
- `ui/main_menu.gd`: CONTINUE on the title does this directly.
- New test: `tests/test_wave_saves_first_cut.gd`.

| Beside the half `.tmp` | What CONTINUE does |
|---|---|
| nothing | starts the new game again, half file kept (new) |
| a whole backup | loads the backup (as before) |
| a file under the save's own name, whole or cut | never started over, no file is changed (as before) |
| a backup that cannot be read | refuses, no file is changed (as before) |
| more planets in the profile | refuses the first planet, no file is changed (as before) |
| the profile's own file lost too | refuses, no file is changed (as before) |

**New against the old branch:** `team/update-one` now also sets aside a later planet's save that a power cut left cut under its own name. For the first planet this is refused on purpose (`if cut and i == 0`): a whole game can have stood under that name. **For the save thread to decide:** a power cut just after the very first save can leave exactly that file, and that player still has only Start over or Delete.

## How it was tested

**Not run yet**: the tests wait in the queue of this laptop.

## UNTESTED

- The drawn and the exported game, and a real power cut.
- By hand: a new game, the game ended during its first save, then CONTINUE. The opening should play and the message should come up about two seconds after the loading screen. Whether the opening film covers it was not looked at.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
