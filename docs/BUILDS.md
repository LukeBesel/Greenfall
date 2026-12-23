# Test builds: how to start one

For testers. What to try in the game is in [PLAYTEST.md](PLAYTEST.md). The builds are made with
`tools/make_builds.sh GODOT OUT_FOLDER` (it needs Godot 4.7.2 and its export templates).

## What you get

- `Greenfall-mac-<commit>.zip`: the Mac app, for Apple and Intel chips.
- `Greenfall-windows-<commit>.zip`: the Windows game, 64 bit.
- `SHA256SUMS.txt`: a checksum for every file, to see that a download is whole.

A big file comes in parts: `...zip.partaa`, `...zip.partab`. Get all parts, then join them.

## Join the parts

Mac (Terminal, in the folder with the parts):

```
cat Greenfall-mac-<commit>.zip.part* > Greenfall-mac-<commit>.zip
shasum -a 256 Greenfall-mac-<commit>.zip
```

Windows (Command Prompt, not PowerShell, in the folder with the parts):

```
copy /b Greenfall-windows-<commit>.zip.partaa+Greenfall-windows-<commit>.zip.partab Greenfall-windows-<commit>.zip
certutil -hashfile Greenfall-windows-<commit>.zip SHA256
```

The long number must be the one beside that zip in `SHA256SUMS.txt`. If it is not, a part is
missing or broken: get it again.

## Start on a Mac

1. Double-click the zip, then move **Greenfall.app** to Applications.
2. Open it. The app has no paid Apple signature, so the Mac stops the first start.
   - macOS 15 or newer: close the warning, open **System Settings > Privacy & Security**, scroll
     down and choose **Open Anyway**.
   - Older macOS: right-click the app, choose **Open**, then **Open** again.
   - If neither works, in Terminal: `xattr -dr com.apple.quarantine /Applications/Greenfall.app`
3. The first start takes longer and may stutter for a minute while the graphics are prepared.

## Start on Windows

1. Right-click the zip and choose **Extract All**. Do not start the game from inside the zip.
2. Keep `Greenfall.pck` beside `Greenfall.exe` and open `Greenfall.exe`.
3. Windows may show **Windows protected your PC**. Choose **More info**, then **Run anyway**.

## Saves and logs

The game saves every minute and when you quit. Quit before you copy a save.

| | Folder |
|---|---|
| Mac | `~/Library/Application Support/Godot/app_userdata/Greenfall` (Finder: Shift-Command-G) |
| Windows | `%APPDATA%\Godot\app_userdata\Greenfall` (paste it into the Explorer address bar) |

Saves are in `saves_round`. The log of the last start is `logs/godot.log`, older ones lie beside
it. Send the log with a report of a crash, a black screen or a start that fails.

## Options for testing

Options are typed after the program in a terminal. The game's own options come after a lone `--`.

```
Mac:      /Applications/Greenfall.app/Contents/MacOS/Greenfall --rendering-driver opengl3 -- --no-intro --quality=0
Windows:  Greenfall.exe --rendering-driver opengl3 -- --no-intro --quality=0
```

- `--no-intro` skips the opening film.
- `--quality=0` starts on the lowest picture quality (0 to 3) for this start. Use it on a slow laptop.
- `--rendering-driver opengl3` uses the simple renderer. Try it when the screen stays black, the
  game closes at once or the picture is broken. It goes before the `--`.
- `--fresh` starts a new game and leaves your saves alone.
