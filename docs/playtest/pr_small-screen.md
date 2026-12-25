Requested by Lucas

## What was wrong

On a small laptop screen the window opens with its title bar above the top edge of the screen. The game starts with a 1280x720 picture and Godot puts that picture in the middle of the room above the taskbar. On a 1366x768 screen this room is only 720 rows high, so the title bar has no place: the X can't be clicked and the window can't be moved. The picture itself can be seen whole, and Quit in the menu works.

## What was changed

- `autoload/FirstPicture.gd`: new `fit_screen()`, called before the first picture is drawn. On Windows, a window of the usual size that does not fit with its frame is maximized. A size asked for on the command line stays, and so does a window that fits.
- `autoload/Settings.gd`, `apply_display()`: the same question again when the player goes back from the full screen to the window.

## How it was tested

- Tested on f71a4071d on Windows 11, from source (Godot 4.7.2), each start with an empty user folder. The screen here is 1920x1200 at 150 % with a room of 1920x1128, so a usual size of 1900x1120 stood in for 1280x720 on 1366x768. Measured from outside in real pixels, 9 s after the start:

| | Without the repair | With it |
|---|---|---|
| Too tall for the screen | picture at row 4, so the title bar lies above the screen | maximized, picture from row 34 to the last row above the taskbar |
| The same with `--no-first-picture` | | the same |
| Into the full screen and back, as the settings page does it | | maximized again |
| The usual 1280x720, which fits here | | stays 1280x720 in the middle |

- New test in `tests/test_first_picture.gd`: `test_a_window_too_tall_for_a_small_laptop_is_maximized`. All 10 tests of that file pass. So do all 25 of `tests/test_settings.gd`.

## UNTESTED

- UNTESTED: a real 1366x768 screen, and an exported build with the repair.
- UNTESTED: two screens of different size.
- Linux and macOS stay as they were: `fit_screen()` ends at its first line there.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
