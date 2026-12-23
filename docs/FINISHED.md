# When is Greenfall finished?

Lucas, 23 Dec 2026: "finish up this game soon". No new content after the last batch (23 Dec, 23:00 UTC). From then on only real bugs are fixed: crashes, getting stuck, lost progress, unreadable or broken screens.

The game counts as finished when every line in part 1 is crossed off, for the version that is handed out. A line is crossed off only when somebody ran it, with the commit and where. A new version starts again at "open" for the lines marked *each version*.

## 1. Must be true

| | What | State |
|---|---|---|
| [ ] | All unit tests pass (*each version*) | open for the last batch |
| [ ] | All automatic play-throughs pass (*each version*): crash film, first ten minutes, all bases of Planet 1, ending, travel, later planets, museums, save and load, controller | open for the last batch. 4d873be9b: 56 groups ran, 52 passed, 4 failed. Two of those passed when run again (first ten minutes, travel with an old save), one was the test's own sample save (corrected, passes), one was a wrong button after Settings on a controller (fixed, being run again) |
| [ ] | Each of the five planets can be played to 100% and left again, without cheats | open. Anvil: a goal was missing, fixed in the last batch. To be confirmed for all five in the last batch |
| [ ] | Old saves load and go on, nothing lost (*each version*) | open for the last batch |
| [ ] | The Mac app starts for the first time on a clean Mac account, reaches the title and the game, no error in the log (*each version*) | done for d2e6d8aca: 69 and 65 s, longest stop 1.2 s. Open for the last batch |
| [ ] | The Windows version starts, plays 30 minutes, saves, loads and quits on the Dell | partly: 418a4040f (23 Dec) started three times, 80 s the first time, no error in the logs, played for some minutes. 30 minutes with save and load are open. Needs the Dell (docs/PLAYTEST_TASKS.md, job 0) |
| [ ] | It is playable on the Dell on Low | 418a4040f: 24.6 FPS on average on Low, slowest 1% at 8 FPS, on a busy laptop. New number needed for the last batch, then Lucas decides whether that is enough or the needed hardware is set higher |
| [ ] | No freeze or crash in one hour on an Intel MacBook | **open.** The graphics hang was seen on both Intel MacBooks and is not proven gone. If it stays, Intel Macs are left out of the supported list, or Lucas decides on PR 273 |
| [ ] | Every screen readable and usable with a mouse and with a controller | automatic check: open for the last batch. A real controller was never tried |
| [ ] | One person who doesn't know the game plays the first 30 minutes without help | open. Needs Lucas or a friend |

## 2. Before it is sold (not needed to call the game finished)

- The seven Suno songs: made on a free plan, which doesn't allow selling. Remake on a paid plan, replace, or leave them out.
- A trademark check of the name (GreedFall is one letter away).
- Lucas approves the store text and the AI disclosure in docs/steam/STORE_TEXT.md.
- Signing and notarizing the Mac app with an Apple developer account; without it, macOS warns on other people's Macs (docs/steam/README.md, part 6).

## 3. Known and accepted for now

- The first start prepares graphics for about a minute. Later starts take a few seconds.
- Autosaving in a very late save can hold the picture for about 0.05 s.
- Translations are complete, but no native speaker has read them.
- The highest graphics setting (Ultra) hasn't been tried on hardware meant for it.
