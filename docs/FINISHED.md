# When is Greenfall finished?

Lucas, 23 Dec 2026: "finish up this game soon". No new content after the last batch (23 Dec, 23:00 UTC). From then on only real bugs are fixed: crashes, getting stuck, lost progress, unreadable or broken screens.

The game counts as finished when every line in part 1 is crossed off, for the version that is handed out. A line is crossed off only when somebody ran it, with the commit and where. A new version starts again at "open" for the lines marked *each version*.

**Now: ready to play on the Mac, not finished. Not on Windows:** from `08de3fc22` on, every save fails there and NEW GAME does nothing (found on the Dell, 24 Dec). The Windows zips of `08de3fc2` and `d7fcb7a6` are put aside; the newest one from before that fault is `fdb13343`. Both platforms are built again from the commit with the save fix. Since 24 Dec, 02:20 UTC the Mac app is `a246f178`: the same game with the changed lamp code for the 2019 Intel MacBooks (PR 273). That change is a test, not proof that the graphics hang is gone. To undo it, revert the merge `a246f1780` and build again. The app from before it is in `Previous Mac app`, beside this repository on Lucas's Mac. The finished app `a246f178` has run on a 2019 Intel MacBook (see the table). **The first start can freeze on the loading picture** in every version with the old `autoload/FirstPicture.gd`, `a246f178` included: seen once on 24 Dec, then 7 times in 80 first starts with the Mac kept busy on purpose. Closing the game and opening it again helps. Fixed in `a8ac4fbad` (branch team/start-freeze), not in a finished app yet.

## 1. Must be true

| | What | State |
|---|---|---|
| [x] | All unit tests pass (*each version*) | 08de3fc22: all 618 test files, in the cloud |
| [x] | All automatic play-throughs pass (*each version*): crash film, first ten minutes, all bases of Planet 1, ending, travel, later planets, museums, save and load, controller | 08de3fc22, on the lead's Mac: all 57 passed, 55 at once. The controller run (`walk_pad`) failed twice at the first marked patch and then passed twice: the test player sometimes gives up on trash too early, the game was not changed. The travel run (`walk_travel_all`) failed twice and passed once the test player waited half a second: it pressed A sooner than the rocket's list accepts after opening (`ui/tap_guard.gd`, on purpose) |
| [ ] | Each of the five planets can be played to 100% and left again, without cheats | all five were taken to 100% by the test player in the cloud, nothing stuck or lost, as reported on 24 Dec. Not all of it on one version: Verdance came from an older save, Tidewell and Anvil were played partly on earlier versions, Ochre's robots were sped up near the end, and Rime's finish was only seen with Anvil's Heat Core given by hand. Anvil on c92ed877f: from 94.5% through the last base and the finish. Still running: the whole game in one save |
| [x] | Old saves load and go on, nothing lost (*each version*) | 08de3fc22: the automatic checks, and on the Mac a copy of a real save from 19 Nov (save version 4) opened, played, was saved, closed and continued. All 8 cleaned areas, the robot and the cubes were there |
| [x] | The Mac app starts for the first time on a clean Mac account, reaches the title and the game, no error in the log (*each version*) | 08de3fc22: 65 s, longest stop 1.1 s, no error in the log. Tried with a new app id and an empty home folder on the lead's Mac, not on a separate Mac account. a246f178: 64 s, no error; opened the normal way with its window and played 5 minutes; the 19 Nov save copy opened, was saved and continued |
| [ ] | The Windows version of **exactly the final commit** starts, begins a new game, plays 30 minutes, saves, quits and continues on the Dell (*each version*). Without this line no version is handed out for Windows: our own tests run only on Linux and Mac | **failed on 08de3fc22**: every save fails on Windows, because a file is still open while it is renamed, and NEW GAME does nothing. The fix is being made. Before that, 418a4040f (23 Dec) started three times on the Dell, 80 s the first time, and played for some minutes. Needs the Dell (docs/PLAYTEST_TASKS.md, first part) |
| [ ] | It is playable on the Dell on Low | 418a4040f: 24.6 FPS on average on Low, slowest 1% at 8 FPS, on a busy laptop. New number needed for 08de3fc22, then Lucas decides whether that is enough or the needed hardware is set higher |
| [x] | No freeze or crash in one hour on an Intel MacBook | 08de3fc22 with the patched engine, started as Godot, as reported on 24 Dec: 69 minutes on Low (29.8 FPS in the middle walk) and 66 minutes on High (11 to 13 FPS), no hang, on two 2019 Intel MacBooks. The finished app a246f178, also as reported: 29 minutes on High (14 to 20 FPS) without a hang, about 14 times quit and continued, first start 154 s, longest stop 16.5 s; it picks Low by itself. The cause of the graphics hang was never seen directly, so this is not proof that it is gone |
| [ ] | The first start never stays on the loading picture (*each version*) | on the lead's Mac, run from source: the fix a8ac4fbad with 90 first starts, 80 of them four at a time, and 520 with the versions of the fix just before it: none froze. If nothing loads for three minutes the game starts itself again; seen after 181 s with `--stuck-loader`. After that it shows the title like any start (until 24 Dec, 08:20 UTC it went straight into the game that was played last, or a new one; no save was harmed in the test). The longest standstill of a start that worked was 12 s, with ten games and twenty busy loops at once. Open: the finished app, both Intel MacBooks, Windows |
| [ ] | Every screen readable and usable with a mouse and with a controller | the automatic check with a controller passed on 78f636347. A real controller was never tried |
| [ ] | One person who doesn't know the game plays the first 30 minutes without help | open. Needs Lucas or a friend |

## 2. Before it is sold (not needed to call the game finished)

- The seven Suno songs: made on a free plan, which doesn't allow selling. Remake on a paid plan, replace, or leave them out.
- A trademark check of the name (GreedFall is one letter away).
- Lucas approves the store text and the AI disclosure in docs/steam/STORE_TEXT.md.
- Signing and notarizing the Mac app with an Apple developer account; without it, macOS warns on other people's Macs (docs/steam/README.md, part 6).

## 3. Known and accepted for now

- One first start in 610 crashed on the lead's Mac (24 Dec, 05:46 UTC, a segmentation fault), while several models loaded at once on threads of their own. The crash was inside the engine's renderer (`Godot 4.7.2`, arm64, offsets 0x431e8e4 < 0x417f03c < 0x3b015b4 < 0x322a204), before anything of a game was loaded, so nothing can be lost. It did not come back in 400 more starts, 200 of them with the models loaded one at a time, so there is nothing to show that this would help. Opening the game again is enough.
- The first start prepares graphics for about a minute. Later starts take a few seconds.
- Autosaving in a very late save can hold the picture for about 0.05 s.
- Translations are complete, but no native speaker has read them.
- The highest graphics setting (Ultra) hasn't been tried on hardware meant for it.
