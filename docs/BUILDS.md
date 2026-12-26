# Test builds: how to start one

For testers. What to try in the game is in [PLAYTEST.md](PLAYTEST.md). How the builds are made is at the end.

## What you get

- `Greenfall-mac-<commit>.zip`: the Mac app, for Apple and Intel chips (only when made on a Mac).
- `Greenfall-windows-<commit>.zip`: the Windows game, 64 bit.
- `SHA256SUMS.txt`: a checksum for every file, to see that a download is whole.

A big file made on a Mac comes in parts: `...zip.partaa`, `...zip.partab`. Get all parts, then join
them. A zip made on Windows is whole: go straight to "Start on Windows".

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
   **On an older Intel Mac, wait and don't quit:** the first start of a new copy of the app took about 3 minutes to
   the title there, and the loading picture only came after 53 seconds. Opening a save for the first time took another
   3 minutes. After that it was 27 and 36 seconds. macOS prepares the graphics once for each new copy of the app.

## Start on Windows

1. Right-click the zip and choose **Extract All**. Do not start the game from inside the zip.
2. Keep `Greenfall.pck` beside `Greenfall.exe` and open `Greenfall.exe`.
3. Windows may show **Windows protected your PC**. Choose **More info**, then **Run anyway**.
4. Wait for the title. On our test laptop (16 GB of memory, no graphics card of its own) the first start took 35 to 41
   seconds, later ones 33 to 35, and 94 right after the laptop itself was restarted. A new game or **Continue** took another 16 to 57. The loading picture can stand still for
   some seconds in between; on a computer that has never run the game it may be longer.

## Saves and logs

The game saves every minute, when you click away from it and when you quit. Quit before you copy a save, and before you shut the
computer down: Windows does not tell the game that it is shutting down, so what you played since the last save can be lost.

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

## Making the builds

On the Windows test laptop it takes 13 to 18 minutes. You need Godot 4.7.2 and its export templates, 10 GB of free space, and an output folder that does not
sync to a cloud. The last commit is built; work that is not committed stays out.

```
tools/make_builds.sh GODOT OUT_FOLDER
```

- **On a Mac** it makes the Mac app and the Windows game. The Mac app is started once. Of the Windows game
  only the pack is started, with the Mac's Godot: `Greenfall.exe` itself is not run.
- **On Windows** run the same command in Git Bash. It makes the Windows game only, because the Mac app
  needs a Mac. It needs nothing but Git for Windows and the PowerShell that comes with Windows. The zip is
  unpacked into `OUT_FOLDER/unpacked`, compared with the export, and `Greenfall.exe` is started from there
  without a window. It uses its own user folder, so your saves and settings stay untouched. The unpacked
  game stays there, ready to play.

A script error, a crash or a game that never gets ready stops the run with a line that starts with `FAIL`.
The logs are in the output folder: `import.log`, `windows.log` and, on Windows, `start/start.log`.
