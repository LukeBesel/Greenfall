Requested by Lucas

## What was wrong

On Windows, closing the window while the first GREENFALL picture shows (the X, or Alt+F4) left the game running without a window. Seen in the exported build of 8d898c5f0, with the X at 10 s and at 20 s after the start: the window was gone after 0.3 s, but the program went on loading, started the title music and was still there 60 s later with 2.9 GB. Only the task manager could end it.

`autoload/FirstPicture.gd` handles the window's messages with `DisplayServer.force_process_and_drop_events()`. While events are dropped, Godot 4.7.2 passes every message on to `DefWindowProcW`, and Windows answers a close request there by destroying the window. The engine and the game never hear of it.

## What was changed

`autoload/FirstPicture.gd`: right after the messages, `_frame()` asks whether the window still exists. If it is gone, the game writes `[first-picture] the window was closed: ending` to its log and ends its process, the same way it already does when the loader is stuck. Nothing of a game is loaded at that point, so nothing can be lost.

- The question is the size of the window with its frame. Godot asks Windows for it at that moment, and only a destroyed window has none. A minimized window still has one.
- `window_get_size()` would be wrong here: it is zero for a minimized window too.
- When the engine itself holds the window for minimized, it answers from memory, and that can be zero for a healthy window. `window_can_draw()` is false then, and the check says nothing.
- The check comes in the same call that handled the close, so the watch for a stuck loader does not get to start the game again.
- Linux, macOS and headless runs leave the check at its first condition.

Rejected: `DisplayServer.process_events()`. The root window has no callbacks yet, so the X would do nothing at all during the picture. Dragging the window would also run a whole engine frame before the scene tree is set up, and keys pressed during the picture would reach the game's input state.

## How it was tested

- Tested on 9852426c5; the branch starts at f71a4071d, where these files are the same.
- The cause and the repair were read in the source of Godot 4.7.2.
- On Windows 11, from source (Godot 4.7.2, debug version), 1280x720 window, each start with an empty user folder. The window was closed, minimized or moved from outside, by the same messages Windows sends:

| During the picture | Without the repair | With it |
|---|---|---|
| X at 10 s | still running 45 s later, no window | gone after 0.5 s |
| X at 6 s | | gone after 0.4 s |
| Minimized at 9 s, closed 3 s later | | gone after 0.6 s |
| Minimized at 9 s, back 8 s later | | goes on to the title, window there, X there closes it |
| Moved and resized six times | | goes on to the title, window there, X there closes it |

- No second game was left or opened in any of them.
- All 10 tests of `tests/test_first_picture.gd` pass, the new one with them: `test_a_closed_window_is_noticed_with_its_message`. It only holds the check in its place; the real proof is the table above.
- The exported game without the repair was watched for seven minutes after the X: it never ended by itself, used 2.7 GB and wrote 2 MB of errors into its log.

## UNTESTED

- UNTESTED: an exported build with the repair.
- UNTESTED: Alt+F4 and closing from the taskbar (both send the same message), fullscreen.
- UNTESTED: Win+D, a locked screen, and the laptop's sleep during the picture.
- UNTESTED: Linux and macOS. The check ends at its first condition there.

Not covered: a game started minimized (a shortcut set to that) and closed during the picture still goes on without a window, as before.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
