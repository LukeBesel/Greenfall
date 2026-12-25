Requested by Lucas

# A new game whose very first save was cut off can be started again with CONTINUE

## What was wrong
- Steps: start a new game and lose power, or have the game killed, during the very first save. Only half a file is left. Start the game again and press CONTINUE.
- CONTINUE was shown, but it opened the Profiles page, and CONTINUE there said that the save could not be read. The only way out was Start over or Delete.

## What changed
- `systems/cradle_mode.gd`: the rule for a later planet's cut first save holds for a profile's only planet too. The half file is kept as `.broken`, the game starts from the beginning under the same profile name, and the player is told with the sentence the game already has for this. The state in memory is blanked first, so no cubes of another profile get into the new game.
- `ui/main_menu.gd`: CONTINUE on the title does this directly. CONTINUE on the Profiles page does it for the other profiles.
- New test: `tests/test_wave_saves_first_cut.gd`.
- No new words, nothing new in the saved games. What was played before the cut save (about the first minute) is lost, as before.

| Beside the half file | What CONTINUE does |
|---|---|
| nothing | starts the new game again, half file kept (new) |
| a whole backup | loads the backup (as before) |
| a backup or save that cannot be read | refuses, no file is changed (as before) |
| more planets in the profile | refuses the first planet, no file is changed (as before) |
| the profile's own file lost too | refuses, no file is changed (as before) |

## How it was tested
Windows laptop, 24 December, from source, on `f71a4071d` (`team/lead` has only changed `docs/PLAYTEST_TASKS.md` since). Every run with an empty `APPDATA` folder of its own.

| Tests | Without the repair | With it |
|---|---|---|
| `tests/test_wave_saves_first_cut.gd` (new, 6 tests) | 4 fail | 5 pass, 1 fails on this laptop, see below |
| `test_profiles`, `test_profile_rewards`, `test_title_menu_fit`, `test_save_damage`, `test_cradle_mode` | not run | 68 of 68 pass |

The one that still fails here is `test_continue_on_the_title_starts_it`. Its own checks all pass. GUT counts three engine warnings as errors: the title's stage loads `covered_car_1k.gltf`, `lubricant_spray_1k.gltf` and `cement_bag_1k.gltf`, and this laptop's import has other texture UIDs for them. Other tests that build the title fail here in the same way without any repair. **Please run it once on your computer before merging.**

## UNTESTED
- Found by reading. The exported game was not started with it, and there was no real power cut.
- By hand: a new game, the game ended during its first save, then CONTINUE. The opening should play, and the message should come up about two seconds after the loading screen. Whether the opening film covers that message was not looked at.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
