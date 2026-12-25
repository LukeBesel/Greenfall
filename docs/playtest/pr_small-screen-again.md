Requested by Lucas

**State: needs a review.** `team/playtest-small-screen`, made new on today's `team/update-one`.

## What was wrong

On a 1366x768 laptop the window opens with its title bar above the top edge of the screen. The picture is 720 rows high and the room above the taskbar is only 720 rows too, so the title bar has no place: the X cannot be clicked and the window cannot be moved. Quit in the menu works.

## What changed

- `autoload/Settings.gd`: new `fit_window()`. On Windows, a window of the usual size that does not fit with its frame is maximized. Settings asks at the start and again when the player goes back from the full screen to the window. A window that fits stays as it is, and so does any other size.
- `tests/test_settings.gd`: `test_a_window_too_tall_for_a_small_laptop_is_maximized`.

The old branch asked in `autoload/FirstPicture.gd`, before the first picture was drawn. That file belongs to the graphics threads now, so it is not touched here. The difference: on such a screen the window is maximized a moment later, when Settings starts, while the first picture is up. The first picture follows a new size by itself (`_paint()`). Whoever owns `FirstPicture.gd` can ask earlier.

## How it was tested

**Not run yet**: the tests wait in the queue of this laptop.

The old branch was measured on 24 December in the drawn game, with a window of 1900x1120 standing in for the small screen: maximized at the start and after the full screen. That was with the call in `FirstPicture.gd`, not with this one.

## UNTESTED

- The drawn game with this branch: neither the start nor the way back from the full screen was looked at.
- A real 1366x768 screen, two screens of different size, an exported build.
- Linux and macOS stay as they were: `fit_window()` ends at its first line there.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
