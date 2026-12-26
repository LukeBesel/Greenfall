Requested by Lucas

## What was wrong

At the workbench Esc did nothing while the mouse rested on a button with a hint. Seen by hand four times: right after buying something the button turns grey, its hint comes up under the resting mouse, and Esc only takes the hint away. Pressing it again did not help while the mouse stayed where it was: the page closed only after the mouse moved, or with Tab or the Close button.

The hint the player sees is ours (`ui/tooltip_panel.gd`). Godot still opens its own tooltip popup as well, and `ui/ui_theme.gd` draws it as nothing. When `ui_cancel` arrives and that popup exists, Godot's viewport (`Viewport::_gui_input_event`, 4.7.2) closes it and marks the press as handled, so no page's `_unhandled_input` ever sees it. By the same code, every page that goes back in `_unhandled_input` has this fault, and so does B on a controller while the mouse rests on such a button.

## What was changed

`ui/ui_feel.gd`: on `ui_cancel`, `_input` frees Godot's invisible popup. `_input` runs before Godot's own handling, so Godot finds no popup and the press goes on to the page.

- `free()` and not `queue_free()`: Godot only forgets the popup when it is really deleted, which has to happen within the same event. Godot clears its own pointer to the popup on deletion, and deletes it directly itself when it replaces one.
- The popup is found with `get_embedded_subwindows()`, not by walking up from the hovered control, so it is also found when the page moved under a resting mouse. This relies on popups being embedded in the game window, which is Godot's default and is not changed in this project.
- A very long `gui/timers/tooltip_delay_sec` was considered and rejected: Godot starts a new timer for every few pixels of mouse movement and keeps each one until it runs out.

The workbench itself is unchanged.

## How it was tested

- Tested on 9852426c5; the branch starts at f71a4071d, where these files are the same.
- The cause was read in the source of Godot 4.7.2.
- New test in `tests/test_focus_nav.gd`: `test_the_first_esc_goes_back_while_the_mouse_rests_on_a_dim_button`, once with B and once with Esc. On Windows, from source, without a window: it fails without the repair and passes with it.
- All 19 tests of that file and the 115 of the four others that hold these keys pass, but one: `tests/test_overlay_keys.gd` stops at a warning about a texture of the parked car (`covered_car_1k.gltf`, invalid UID). It stops there without the repair too (18 of 19).

## UNTESTED

- UNTESTED: by hand at the workbench, in the pause menu, and in an exported build.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
