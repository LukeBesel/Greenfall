# Playtest report: real Windows laptop

**Newest, 25 December 01:50: PASS for `b1e8dd474` by hand on Windows.** Exported build, new player, empty folder, 1280x720, Low (chosen by the game itself). About 30 minutes of play, the game open for 41 minutes: new game, quit and continued twice from the pause menu, a real Alt+F4 in the middle of play and continued, closed at the end. Nothing lost, no crash, no error line in the log. **The frame rate is NOT part of this pass:** see the table. The scripted tests of this version did not run (the laptop restarted by itself at 00:58); they run on `2c7914e1d`, the version you ask for now. `ce28a6d89` keeps its PASS from 24 December, `8d898c5f0` stays FAIL.

**The laptop was in a bad state for speed, so read all times below with care:** battery at 17 % at the start and 7 % at the end, the charger's plug loses contact about once a second (connected in 112 of 266 checks), and the laptop slows itself down then.

| What | Result |
|---|---|
| Very first start, right after the laptop was restarted | window after 21.7 s, title after 94.1 s |
| First new game | film after 111 s, the longest single picture 5.8 s; Windows called the game "not answering" once in it |
| Quit from the pause menu, twice | title again after 5.3 s and 6.7 s, the save written at that moment |
| CONTINUE after it, twice | 35.1 s and 37.6 s; same place, same cubes, Parts, chest, upgrades, tower, level: all there |
| Real Alt+F4 in the middle of play | closed at once and saved at that moment |
| Started again, CONTINUE | window 5.3 s, title 67.4 s, then 53.3 s; 35 cubes, 7 Parts, chest 10 of 17, hex 5 %, two CDs: all there |
| Closed at the end | 1.6 s, saved while closing |
| Speed test (F9), Low | 10 frames a second on average, 2 in the slowest 1 %, longest 681 ms. **Not a fair number** at 11 % battery; `ce28a6d89` had 23. It is measured again with a working charger |
| Memory | the game used up to 4.5 GB; the least free memory of the laptop was **72 MB** of 16 GB, with the helpers' programs beside it |

Played: radio, workbench, bin, bigger chest, two CDs, level 2, Baler, four bales, signal tower with WREN's first words, map, goals. Not reached by hand: a robot, a second base, a flight.

Seen while playing, for you to decide:

- **The Baler pays less than no Baler.** Before it, a chest of 17 loose pieces paid 5 to 6 cubes at the bin. After buying it for 80 cubes, the bin takes no loose trash any more, and the bales paid 4 (17 pieces), 3 (13 pieces) and 5 (15 pieces, pressed at the check mark). So the first thing a new player saves up for makes each load slower and worth less, until the 40 cubes for three bales come. Four bales only, so please look at the numbers.
- **The speed test says "F9 or Esc closes this", but Esc opens the pause menu underneath it** and closes it again; the result stays on top. Only F9 closes it.
- The chest can show more than it holds ("18 / 17").
- The signal tower's text said "makes her clearer". `406a3e753` no longer has it.

**What was found with `f7eff10b7`, the version before it (stopped for `b1e8dd474`).** By script, exported build, Low, charger in:

| What | Result |
|---|---|
| A save made by `ce28a6d89` opened in the update | everything there: 2 robots, 3 upgrades, 3,235 Parts, 61,273 cubes; the game keeps a copy of the old save first. Opened a second time: fine |
| Closing and forced ending at 12 moments (loading, workbench, bale in hand, sled, robot being built, just after buying, Alt+F4, ended like in Task Manager, rocket flight twice, opening film) | 12 of 12 load again. A normal close loses nothing. A forced end loses 3 to 7 seconds of play, 42 seconds in one case, and what was bought in that time |
| Windows shuts down with the game open | loads again, but **closing wrote no save**: the last one was 42 seconds old, the last upgrade was gone |
| Ended in the middle of saving, 20 times | 20 of 20 start with one of the two whole saves |
| The save at Gantry Works that crashed `8d898c5f0` | 2 of 2 good: loaded, still running a minute later, closed normally, no error line. The laptop had only 95 MB and 13 MB of memory left at the worst moment |
| First start of a new player, empty folder | window after 3.3 s, title after 55.1 s, with the helpers at work beside it |
| Damaged saves (files cut, emptied, missing) | **not tested.** The refused save was my test's fault, not the game's: it switched off the loading picture too early. Repaired, runs on `b1e8dd474` |
| Ten quits in a row, two windows, a bale before the first save, cut saves by the new table, flight to Tidewell, frame rate | **not tested**, they run on `b1e8dd474` |

**Message to the lead, 25 December, from the Windows laptop.** Lucas has closed the laptop work for today. Everything is stopped, and it does not start again by itself.

- **Ready to merge** (reviewed; tests passed on `6f32fbec2`; nobody has seen them drawn): `anvil-small` `6a6900879`, `tale-verdance` `127c4e338`, `fun-anvil` `a8c6edfba`, `fun-tidewell` `367205863`. `docs-tidy` `e0ece6bcd` holds only papers.
- **Do not merge yet** (last commit begins with "UNFINISHED"): `bugs-anvil`, `bugs-tidewell-one`, `drift-tidewell`, `faster-plays`, `favours-tidewell`, `goals-tidewell`, `icons-missing`, `marks-anvil`, `night-shift`, `planet-six`, `visions-tidewell`, `wren-heard`. All other branches that are not marked READY still need a review or a test result.
- **Windows test of `40a4e7d58`:** saving, quitting, Continue and 2 of 2 loads at Gantry Works passed by script. **No 30 minutes by hand, so no pass or fail.** Not run: the flight, frame rate, a third Gantry load, more forced ends, bales, two windows. `f58f42088` is not built here.
- **Free to take over:** every row that says "stopped" in [PLAYTEST_CLAIMS.md](PLAYTEST_CLAIMS.md).

**The big team, 25 December 22:18.** No helper works now: Lucas closed the work for today, and the laptop does not start again by itself. Who does what: [PLAYTEST_CLAIMS.md](PLAYTEST_CLAIMS.md).

**Stopped for now, 25 December 22:01.** All helpers are stopped and their work is saved. 12 branches have a last commit that begins with "UNFINISHED, do not merge yet": please leave those until it is finished and reviewed. The 30 minutes by hand on `40a4e7d58` are **not done**: the game was started at 21:52 with an empty folder and closed again before play began, so there is no pass or fail. The laptop slept from 20:42 to 21:40. Still to run on `40a4e7d58`: the flight, one more load at Gantry Works, more quitting and forced ends, bales, two windows, frame rate.

**`40a4e7d58` by script on the exported Windows build, Low: saving and loading are fine, no crash so far.** Its series began at 15:21, so by your rule it is finished first; then `7f9b4e9fe` (seen at 20:17), or whatever your list names by then, is built and tested. By hand: nothing yet, **the screen has been locked since at least 14:32.**

| What (`40a4e7d58`) | Result |
|---|---|
| Ten times in a row save, quit, start, Continue | 10 of 10: same place, Parts, robots, upgrades; an eleventh start too |
| A save of an older version opened in this one, twice | fine both times |
| Save file cut in half; save and its backup cut in half; profile cut in half | 3 of 3: the newest whole copy is loaded, the message says how old it is, the damaged file is kept |
| Save, backup and all four copies cut in half | the game says it could not read the save, opens the profiles page and changes no file |
| Closing and forced ending at 13 moments (loading, workbench, bale, sled, robot, just after buying, Alt+F4, Task Manager, flight, film) | 13 of 13 load again. A normal close loses nothing; a forced end loses 3 to 7 seconds, 42 in one case, and what was bought in them |
| Windows shuts down with the game open | loads again, but **closing still wrote no save**: 42 seconds of play and the last upgrade were gone |
| Ended in the middle of saving, 20 times | 20 of 20 start with a whole save |
| The save at Gantry Works that crashed `8d898c5f0` | 2 of 2 so far: open after 87 s and 146 s, still running a minute later, closed normally. In the second one only 43 MB of memory were free at the worst moment |
| Two windows of the game on one save | **not tested**: first my own script could not copy a long path, then my limit stopped it at 122 MB of free memory with 33 helpers beside it. It needs a quiet moment |
| A bale before the first save | **not tested**: the same path fault in my script. Repaired, asked again |
| 27 kinds of damage by table | 25 as the table expects; in the other two the game now loads a copy from its history where my old table expected "nothing to load". That is better, my table is out of date |
| Flight to Tidewell, one more load at Gantry Works, more quitting and forced ends, frame rate | not run yet |

Times are not a measure of speed: many helpers worked beside it.

**Ready to merge** (reviewed, tests passed on `6f32fbec2`, nobody has seen them drawn): `anvil-small` `6a6900879`, `tale-verdance` `127c4e338`, `fun-anvil` `a8c6edfba`, `fun-tidewell` (newest commit). `docs-tidy` `e0ece6bcd` holds only papers and is fitted to `f58f42088`. You merged `clean-marks` and `marks-rime` already: `marks-rime` passed its 27 tests on `f58f42088`, its review goes on.

**Tests of what you merged today, on `6f32fbec2`, all passed:** tale-ochre (260), next-step (193), fun-verdance (90), bugs-rime-rest (73), bugs-ochre (56), bugs-late (35), bugs-tidewell-two (19). **Two real failures in `road-folk`, which is merged too:** `test_road_lifts` ("a road runs over its hex", Ochre) and `test_planet_files` (`road_folk.json` is not in the list of known files). Whether your later commits repaired them is being checked; else a repair comes on top.

**Failed, sent back:**

| Branch | What failed | State |
|---|---|---|
| `base-wake` `9d09f69cb` | nothing woke at six bases, one thing of Ochre missing after a load, a paid Sled Post lost in `test_far_yard` | by reading all three are faults of the tests, not of the game (bases counted as awake by number across planets; `test_hub_sites` leaves a short time budget behind that `test_far_yard` then runs with). I first blamed the branch for the Sled Post; that was wrong. Tests repaired, asked again |
| `yard-decor` `4b64385e2` | Lumi's nose went into the heron | repaired with four more faults, tests asked again |
| `wip-rest` `ffa6635ed` | asking whether the rocket is built wrote an empty record into the save (`systems/camp/yard_builds.gd:48`) | repaired, tests asked again |
| `tidewell-chess` `a12e9c006` | "flown to site 3": the test looked too early, see below | test repaired, asked again |
| `achievements` | one picture is missing in the codex | being repaired |
| `tests-anvil`, `tests-rime` | turf pieces keep a mesh; solids with nothing below them at Rime's further bases | being looked at: game or test |

**New by reading or from logs, for you to decide:**
- `planet/orbit/hub_frame.gd:126`: whoever flies on soon after a load or a landing stands at the new base while the game takes the old one as current for some seconds (seen in a test log at Tidewell; `hub_purpose.gd:142` sets it back). The new base's outposts and finds come late. It puts itself right. Left alone, because all planets share the file.
- `story/objectives.gd:905` overwrites a goal's `desc`, so Tidewell's cleaning goals never show their own line. `goals-tidewell` checks it.

**The charger:** its plug loses contact all the time; the battery stays near 40 %. From about 15:43 to 16:43 the laptop slept and nothing moved; since then the app holds it awake. Somebody has to look at the plug; below 12 % nothing heavy starts here.

**For Lucas, before a release** (every one of the game's 1,827 files had a line in `docs/ASSET_SOURCES.md` this afternoon, branch `asset-sources`): seven Suno songs are for personal use only (known). New: Rime's `wind.ogg` and `tread.ogg` (Freesound 117136 and 842553) have no known maker or licence; somebody must read both pages.

**For the lead, in files that are yours** (read, not run):
- `story/objectives.gd` `_catch_up`, `_fold_front`, `_chapter_turn`: Ochre's story lines never come twice or in the wrong order, but some are skipped for good, in old saves past 60 % and in new games when crews clean while Lumi is away. Cure: keep the owed pages and tell them in order.
- `story/objectives.gd:2119`: if level 4 is bought before base 4 wakes, "Four bases are awake" follows directly after the waking notice.

**Handed in from 19:55 to 20:45.** Everything here was read by a second helper, except where it says "in review"; tests are asked for:

| Branch | What changes |
|---|---|
| `bugs-tidewell-two` `22421465c`, on top of what you merged | a letter or page opened under the map, the robots page or a flight; on Rime the page after three last scenes could be closed into a game that runs behind the pause menu |
| `bugs-ochre` `3e9e0492d`, on top | after quitting in Ochre's last scene, Continue began it unseen behind the loading picture; Lumi slid on from boost or sled in both films; firewood hung beside the ship |
| `bugs-rime-rest` `d7515092e`, on top | trash could lie out of reach inside an ice block; one block never stood |
| `bugs-fauna` `a441c8c08`, on top (G6), in review | sleeping animals keep room for their whole body; the arctic fox has a face again (its legs stay pale, that needs a new skin); no foam, reeds or lily pads in Rime's ice (the beige patch) |
| `road-folk` `a660d6ab1`, on top | the friends keep off the race courses; both test failures should be cured (one by you), not proven yet |
| `visions-ochre` `4e1b850fb`, on top | the small snail's head was inside the big one's tail |
| `tidewell-treasures` `f37888711`, `anvil-animals` `1d431ecda`, on top | lighter models; no fault found on the new bodies |
| `base-lines` `fbe733b11` | seven of the 111 lines said again what somebody had just said: written anew |
| `achievements` `59166766b` | missing picture, and a wrong "0 / 16" away from the planet |
| `evenings-ochre` `cea2f947f`, in review | four of Ochre's bases celebrate once when half clean: kites, mirror ball, film night, glass band. Shared part for all planets, guide `docs/EVENINGS.md` |
| `goals-rime` `feae7422e`, in review | 26 small goals beside the story, there were 3 |
| `marks-tidewell` `e37dbc9d8`, `marks-ochre` `c4aa3da58`, in review | something lasting at the "Clean N%" steps |
| `tests-rime` `51b518e14`, `planet-six` `d3d740ec3`, in review | tests; a guide for whoever builds planet six |

`night-shift`: 214 of 215 tests passed. In `test_the_whole_chapter_in_one_go` something is asked for that is not there (`Cannot call method 'get' on a null value`, twice); its reviewer looks for the cause.

**New jobs since 19:55:** a wake-up of its own for every base on Ochre, Tidewell and Rime, sentences for Anvil (A6 to A9); evenings on Tidewell, Rime and Anvil (B11 to B13); faster play-throughs (A22); five old notes (D16); two bug hunts in what is new since `40a4e7d58`; and small jobs that grew out of today's finds (see the claims).

**Seen by reading, not repaired:** goats have no lying-down action and sink to the belly when they sleep; the museum's goat photo probably shows a deer (`systems/museum_small.gd:155`); animals with the new skins are loaded when they first appear (`fauna/fauna_rig.gd:90`, `:152`), which may stop the picture for a moment; only 1 of Rime's 16 songs has a file; `fun.gd` names `docs/planets/RIME_FUN.md`, which does not exist.
**Also waiting:** `tale-tidewell` `9fb521627`, `tale-anvil` `e62e6b738` (tests), `asset-sources` `0371e9804` (review).

**Being looked at:** a reviewer counted 60 of WREN's 71 lines on Tidewell's route that seem never to be heard (`"radio": true` is missing). Job `wren-heard` checks it on all five planets.

**Small things:** 37 of 2,705 `.uid` files hold a number too large for 63 bits (for example `planet/planets/anvil/anvil_heat.gd.uid`); nothing should break by it. `systems/ship_style.gd:105` "Every planet has a color of its own" is not true for Verdance; Spanish, French and Portuguese write the Locker in lower case in the radio line.
**`2c7914e1d` in an exported Windows build: built and started without a fault, then replaced by `40a4e7d58`.** No verdict: only about three minutes of play.
- First start with an empty user folder: ready after 62.7 s in the start check, title after 67.9 s by hand. The window was there after 5.4 s. What it shows before the loading picture: not measured, the screen was locked. The graphics driver kept its own cache.
- New game: film after about a minute of loading. Radio, music screen, workbench, first trash, full chest: all as they should be. Quit from the pause menu went to the title, and CONTINUE was there; not pressed yet. Low was chosen by the game.
- One moment without an answer (at 10:29, while the new game loaded). Log: no script error, six warnings about texture ids of outside models.

**Found and repaired since the morning, on top of what you merged:**
- `team/playtest-fun-anvil` `8b6fb2bb8`: the ball could share a hex with a canteen chair and hold E there; after Continue the run could stand on a chair or on Edwin's nameplate. Its three tests wait here.
- `team/playtest-clean-marks` `6b540f225`: reviewed, three faults repaired (a mark's line could be cut off by "Goal complete"; marks could start in a race; they came only after the loading picture had gone). 129 tests passed before the review, the run after it waits. Ochre's 21 marks and new ones for Tidewell, Rime and Anvil are being written on it.
- `team/playtest-look-verdance` `d58943ae4`: window boxes floated 5 cm off some sills, repaired; second test run waits.
- `team/playtest-wip-rest` `dc4e775e2`: the rocket prepared ahead, against the stop of 11.7 s. Reviewed, no fault found; tests wait, the time saved is not measured.

**The Baler, answered** (read at `b394755c1`, calculated, not played; 17-unit chest, average small trash): loose 5.2 cubes, ordinary bale 4.0 before and at least 5.2 now, check-mark bale 5.7. So in `b1e8dd474` it did pay less than loose trash; your `69b3907c5` repaired that. The gain is still small. If you want more: `cube.perfect_mult` in `data/patch.json` from 1.5 to 1.7 makes 6.5 (`test_bale_handoff` holds 1.5).

**Seen, not repaired, not ours:**
- `systems/events.gd:220` `_paused` does not ask for races: a world event can start in the middle of one.
- `assets/yard/reclaimer.glb` has about 57,700 triangles near and 9,300 far; `docs/ART_PIPELINE.md` asks for at most 9,000 and 700. Ochre's `haul_truck.glb` and `excavator.glb` are similar.
- `street_wakes.json`, "tune": "who closed the curtain?" does not fit look-verdance's curtains in every window.
- `story/eggs.gd` about 1360: finds that start by walking up never play WREN's line. `data/signal_tower.json:2`, `data/research.json:7`, `docs/STORY_ARC.md:29`: notes still say "she" for WREN.
- Three screens call `world.refresh_rocket()`, which does not exist (harmless). `slice_orbit.gd` `_lumi_save_pos` does not ask for a statue.
Results of the test runs of 24 December, for the record. Each branch's own tests, on Windows, headless, up to 12 branches merged into one run:

| Result | Branches |
|---|---|
| All pass | look-anvil 129, clean-marks 129, bugs-fauna 119, tale-rime 297, wip-rest 50, fun-anvil 40, bugs-travel's bales 57 (small repairs came after some of these runs; those run again). **Corrected:** look-rime stood here with 70. Those were for an older state, `0a44670b9`; the one after it had a test file that did not load. Repaired in `7ea9b48a2`, runs again |
| All pass but one or a few, repaired since, second run still to come | look-ochre 68 of 69, fun-ochre 41 of 42, tale-anvil 154 of 155, tale-tidewell 103 of 104, robot-character 125 of 126 (a time limit), tests-gaps, sled-again, bugs-travel, look-verdance, tale-ochre |
| Did not load | fun-rime, repaired, runs again |
| One failure that is not its own | sled-post-again 242 of 243: the German "Außenposten reparieren" is too wide for the goal card. It is only in `team/playtest-words-de-es` (`locale/de.po:6270`); `team/update-one` has the shorter "Posten reparieren". Please shorten it before that branch is merged |

**Six more repairs from this laptop's other session**, each with a test that fails before and passes after (merged by you since): `team/playtest-hunt-locker-tabs`, `-hunt-launch-pad`, `-hunt-film-under-map`, `-hunt-core-film-still`, `-hunt-radio-look`, `-hunt-nine-climb-down`.

**Seen by the helpers outside their own files, for you (by reading, not tried in the game):**

- `planet/sites/orbit_sites.gd:616`: when the rocket turns solid round Lumi (just built, or an old save), Lumi is put beside it without looking, even into a statue. The same fault after a flight is repaired in bugs-travel; this one is being added there.
- `robots/kinds/keeper_post.gd:17` is never called: players never see the Keeper.
- `planet/sites/hub_hop.gd:647`: the rocket's collision shape is built within one picture.
- `story/objectives.gd:3669`: the route lines of Rime and most of Tidewell's stay silent, they lack `"radio": true`.
- `planet/sites/site_manager.gd:166`: bases that already stand never hear that the land around them got cleaner.
- `data/planets/ochre/route.json:63`: "Keep the hexes round it clean" is misleading.
- `data/planets/rime/visions.json:10` gives away the ending at the lake; `planet.json:241` says year 17, other lines say after year 30; `planet.json:235` still says the mine sent the memos.
- `art/kit/kit_surface.gdshader:188`: the dust is brown on Rime too.
- Lumi wading in walled-in water is never rescued (`player/patch.gd`, `can_hop`).
**Three small repairs are pushed, each tested on Windows, with its text in `docs/playtest/` on the branch:** `team/playtest-close-first` (the game that runs on without a window), `team/playtest-esc-under-hint`, `team/playtest-two-hints`. A fourth came at 14:55: `team/playtest-small-screen`. A fifth at 15:49: `team/playtest-first-cut` (a new game whose very first save was cut off starts again with CONTINUE; 4 of its 6 tests fail without it. One still fails on this laptop only because of the texture warnings it always shows here: please run it once on your computer). It merges with `5729f44c0` without a conflict. The first four start at f71a4071d. **Leave `two-hints` out:** `5729f44c0` repairs the same fault in a better way (PR 396). The other twelve pushed repairs merge with `5729f44c0` without a conflict (checked on 24 December, 15:51). Only if you want `two-hints` anyway: it and your `team/robot-lamp` each add a test at the same place in `tests/test_guide_clarity.gd`; keep both. All other pairs of our repairs and your seven newest branches merge without a conflict.

## For the next test on this laptop (lead, 22 December 2026)

Test `6c2371a52` or later. Same steps as below, plus:

1. **Set Low and High by hand** in Settings before each frame rate test. This copy already has saved settings, so the new automatic Low start for built-in graphics does not apply to it.
2. **Second start after a normal play:** play about five minutes, quit from the menu, start again, and time title and New Game or Continue to playable. The game now closes faster, and we need to know whether that makes the next start slower.
3. Write down: seconds of blank window, whether the first picture moves, any black or flashing picture in the first half minute, whether the last save is there after quitting, and how long quitting takes.

Worst problems first. "Played" means real keyboard and mouse on the real screen. Anything found by reading code or by a scripted run is marked.

**Tested:** `team/lead` at c57056c3, run from source with Godot 4.7.2 (debug build, not an exported game). An exported build may load differently: UNTESTED.

### ce28a6d89, the version with your crash fix, on Windows (24 December, 11:45, finished 17:47): PASS

Exactly `ce28a6d89`, built once with `tools/make_builds.sh` (13 minutes, start check passed, checksum right, no error line). **Verdict: PASS.** First start of a new player, empty folder, to the title: 35.7 s, window after 1.9 s, charger connected.

**Part 3, 30 minutes by hand on Low: PASS (24 December, 16:58 to 17:47).** Exported build, 1280x720 in a window, empty user folder, real keys and mouse. Low was chosen by the game itself. On battery until 16:55, then with the charger.

| | |
|---|---|
| Very first start | window after 2.8 s, title after 40.1 s (on battery) |
| First new game | 44.3 s to the film, longest single frame 3.0 s |
| Quit from the pause menu | title again after about 4 s; the save was written at that moment, a backup beside it, nothing left over |
| Started again, CONTINUE | same spot, same 44 cubes, 9 Parts, same hex at 15% |
| Real Alt+F4 in the middle of play | closed within 2 s and saved at that moment. CONTINUE: full chest, 10 Parts, hex 19%, all there. This was UNTESTED until now |
| Quit with a bale in hand, CONTINUE | the bale is still in Lumi's hands, the Baler still bought |
| Low, Medium, High and back while standing in Bellford | works, no crash, no black picture |
| Speed test (F9) on Low | 23 frames a second on average, 6 in the slowest 1%, longest frame 740 ms. **28 helper programs were working on the laptop at the same time.** On 418a4040f it was 24.6, by script on this version 26.8 |
| CONTINUE takes | 48 s, 50 s and 29 s. The first two were slowed down by the helpers, also the title (54 s and 49 s to "scripts ready") |
| Most memory | 4.3 GB in the first half hour |

Played: workbench, bin, chest upgrade, one song on a CD, level 2, Baler, first bale. Not reached by hand: a robot, a second base, a flight. Those are covered by the scripted part only. Small things seen: the yellow line over Lumi is hard to read in front of houses (repaired in the update, PR 392); the yard's curb stops Lumi in one place and needs a jump.

**New bug, found here now: close the window during the first picture, and the game runs on without a window.** Exported build, new empty folder, the window's X (`WM_CLOSE`) 10 s and 20 s after the start, while the GREENFALL picture shows. The window is gone after 0.3 s, but `Greenfall.exe` was still there a minute later both times, with 2.9 GB of memory. Its log goes on to the title and starts the title music. The player has a game that is not there, by the log with music, and can only end it in the task manager; until then it slows down the next start. No save is at risk: none is loaded yet. Seen with the build of 8d898c5f0 and with that of ce28a6d89. Watched for seven minutes there: it never ended by itself, still 2.7 GB, and it wrote 2 MB of errors into its log. *Cause, by reading:* the picture drops all window messages (`force_process_and_drop_events`), Windows then takes the window away, and nobody tells the game. 35 s after the start, when the picture is over, the X closes the game properly. **Repaired in `team/playtest-close-first`:** on real Windows the game is gone 0.4 to 0.6 s after the X, also from a minimized window; minimizing, restoring, moving and resizing do not end it.

**Part 1, the save at Gantry Works on Low: good, your fix works.** Every try with a fresh copy of the save in an empty user folder, `--quality=0`.

| | 8d898c5f0, without the fix | ce28a6d89, with it |
|---|---|---|
| Exported Windows build | **3 of 6 crashed** while loading, all at the same offset | **10 of 10 good:** world open after 72 to 87 s, still running 76 s later (the first three) or 21 s later, closed normally, no error line |
| From source, Godot's debug version, one run each | `BUG, indexing did not unpair geometries from light` twice, then signal 11 | no such line, still running a minute later, closed normally |

The old build does not crash every time, so ten loads were needed: at its rate of one in two, ten good ones by luck would be about 1 in 1,000. Least free memory in the good ones: 490 MB of 16 GB.

**Part 2, saving: works by script, nothing lost.** Exported build, Low, 1280x720, 13:25 to 13:36, an `APPDATA` folder of its own. The game was brought to each moment by a script, ended, started again and continued with the title's Continue. No save error and no other error line in any log. By hand is still open.

| Ended how | What was there after CONTINUE |
|---|---|
| New game, two robots, closed with the X | everything |
| Ended by force in the middle of loading | the save untouched, the next CONTINUE fine |
| By force at the open workbench, 3 s after a save | everything, 3 s of play gone |
| X with a bale in hand | everything, saved while closing |
| By force on the sled, 4 s after a save | everything, the sled 3 m from Lumi |
| By force just after a paid robot rolled out | all three robots |
| By force 7 s after a save, an upgrade bought in between | the game as at that save: upgrade gone, its 60 cubes back |

Second round, 15:14 to 15:27:

| Ended how | What was there after CONTINUE |
|---|---|
| By force, as the task manager does, 42 s after a save | the game as at that save, 41 s of play gone |
| The messages Windows sends when it shuts down, 42 s after a save | the same: **the game does not save when Windows shuts down**, known since 23 December |
| X in the middle of a rocket flight | everything but the last 4 s |
| By force in the middle of a flight | the same |
| X during the opening film | the film starts again, nothing lost |
| Alt+F4 | **UNTESTED.** The script can only send the message Windows makes of it, and Windows ignores that one while a game holds the mouse. The engine has its own way for the real keys: next time by hand |

**Part 3, the frame rate, by script:** a little better than `418a4040f` on every setting. Exported build, 1280x720, 3D at 75 %, one game, two minutes of walking and then the speed test (F9) on each setting, 14:25 to 14:41. The charger was connected at the start and not at the end (its plug loses contact), so read the numbers with care. No error in the log.

| Quality | Average | Slowest 1% | Longest frame | 418a4040f, by hand |
|---|---|---|---|---|
| Low | **26.8 FPS** | 7.5 | 222 ms | 24.6 / 8.3 / 196 ms |
| Medium | 23.1 FPS | 7.0 | 205 ms | 18.0 / 7.0 / 193 ms |
| High | 19.7 FPS | 6.3 | 259 ms | 16.5 / 6.5 / 198 ms |

**Slow NEW GAME, looked into:** the one load of 169 s (44 s without a new picture) did not come back in six more starts as a new player: 43 to 49 s, longest picture 2.8 to 3.7 s. Not the reason: a busy processor (up to 93 %), a new program folder (three starts), the charger (it lost contact just as often in the quick ones). **What does slow it down is a graphics driver that has to make the pipelines itself.** Forced twice with a different texture filter in `override.cfg` (the driver then knows none of the 3D pipelines, its own cache is not touched):

| New player, New Game on Low | Load | Longest picture |
|---|---|---|
| driver knows the pipelines | 42.6 s | 3.2 s |
| driver has to make them, first try | 55.1 s | **13.4 s** |
| driver has to make them, second try | 62.0 s | **13.3 s** |

So a real first player on such a laptop sees the loading picture stand still for about 13 s, perhaps longer: 44 s was seen once. It is not a freeze for good. `ShaderPreheat` had said "all ready" after 7 s in each of these, and the stop came after it, in the warm-up (`[warmup] waited 15585 ms for pipelines`). Your `team/title-still` and `team/fewer-pipelines` work on the same place, so nothing is built here; this laptop can measure them the same way. UNTESTED: a computer where the game has really never run.

**Part 4, the way out: works, and it reaches the title now.** `-- --stuck-loader`, exported build, new empty user folder, 13:00. After 191.3 s the log said `the loader stands still: starting again without the picture`, the first game was gone (exit code 0) and a new one opened by itself with `--no-first-picture`. It reached the title 222 s after the first start. Twelve seconds later exactly one game was open and answering, and the X closed it in 0.5 s. (11dc4597a skipped the title here.) Seen from the outside by a script and in the logs, not by eye.

**Your sign for "good" does not work in an exported game.** Godot prints `BUG, indexing did not unpair geometries from light` only in its debug version (`#ifdef DEBUG_ENABLED`, `renderer_scene_cull.cpp:614` and `:842` in 4.7.2). An exported game never writes that line, not even when it crashes. For an exported game only repeated loads and the crash records of Windows count. From source the line does appear, see above.

**A second search through the code of ce28a6d89, by reading only** (crashes, stuck players, lost progress, broken screens; 11 areas): no fault that should stop a hand-out. Eight small real ones were found. All eight are repaired and pushed, each on its own branch with a test that fails without the repair. They merge into `team/lead` one after the other without a conflict, as the other session here tried. Tested from source without a window, UNTESTED by hand and in an exported game:

| Branch | What a player could meet |
|---|---|
| `team/playtest-hunt-pause-juno` | Controller: Start on Juno's Robots page opened the pause menu under her tabs; B then let the game run on behind the open menu. Can happen early |
| `team/playtest-hunt-lake` | Rime, the skating chapter: a wrong line under Lumi was removed at the end of a round and read once more. A script error from source, perhaps a crash in the exported game |
| `team/playtest-hunt-ark-bridge` | After the ending: travel to a planet whose save and backup can't be read left the screen up for good |
| `team/playtest-hunt-film-hud` | Controller: its battery dies during a film, the pause menu opens and the film ends behind it. Afterwards the cubes, the goal card and the tools were gone until the map was opened and closed |
| `team/playtest-hunt-map-in-flight` | Tab during a rocket flight opened the map with nothing useful on it |
| `team/playtest-hunt-star-map-base` | G or J on the base map opened from the star map: the star map came back under the new page and then stood there without a mouse pointer until Esc |
| `team/playtest-hunt-crew-letter` | Rime: the letter for the last crew find could open over the map, count as read and never come again |
| `team/playtest-hunt-ending-still` | The Verdance ending film, started from a boost or the sled: Lumi slid out of the picture |

One test in four of the files stops at the known texture warning of the parked car or the spray can, not at a repair.

**Three questions for you from the same search** (nothing is built):

- Mk II to IV of the Parts Finder, Seedling and Drip do not work faster, although the shop says so: `work_rate` is missing in `_TIER_STATS` (`autoload/Economy.gd:432`). Repair it, or change the shop's text?
- The Recharge Pad's "Robots passing over it run 40% faster" is only true for the robots of the old flat game (`automation/outposts.gd:626`). Take the promise out?
- After the true ending, the old Verdance finale and credits play once on each other planet (`systems/homeward.gd:1204`). `tests/test_homeward.gd:300` asks for it. Is it meant that way for the campaign's four planets?

### Final candidate 8d898c5f0 on Windows (24 December, 10:20 to 12:00): FAIL

**8d898c5f0: FAIL on this Windows laptop, on Low, because of one crash: the save at Gantry Works.** Your crash is real on Windows too. So the version to finish is `ce28a6d89` or later, never this one.

| `tests/fixtures/gantry_low`, exported build of 8d898c5f0, each try with a fresh copy in an empty folder | Result |
|---|---|
| First try, 11:39 | Loaded, still running 75 s after the world opened, closed normally |
| **Second try, 11:43** | **Crashed by itself 90 s after the start, while the world was loading** |
| **Third try, 11:58** | **Crashed by itself 86 s after the start, while the world was loading** |

- Windows recorded an access violation (0xC0000005) inside `Greenfall.exe`, both times at the same offset, 0x29f2bd4: one fault, not chance. The log of the second try ends after `[hubframe] asleep (between hubs)`; in the good try the next lines are the ones that set up Gantry Works. The player sees the game vanish while loading.
- The logs have no line `did not unpair` and no error line at all (why: see ce28a6d89 above).
- **It does not crash every time here.** Three good loads of `ce28a6d89` could be luck, so I will do at least ten.
- Too little memory is hardly the cause: at the lowest point 189 MB were free in the second try, but 820 MB in the third.

**Everything else was good.** 30 minutes of play by the game's own clock, by hand, in the first town: no crash, no freeze, never stuck, no lost progress, no error line. The details follow.

Exactly `8d898c5f0`, built once with `tools/make_builds.sh` (18 minutes, no failure, checksum right). Real keyboard and mouse, 1280x720 window, charger connected (its plug lost contact in 13 of 645 readings). An empty user folder of its own; the player's own saves were not touched. The game chose Low by itself.

| | 8d898c5f0 | 418a4040f |
|---|---|---|
| **First start, empty folder, to the title** | **41.0 s** (window after 3.5 s, first picture after 6.6 s) | 33 to 39 s |
| Later starts to the title | 33.1 s and 35.2 s | |
| NEW GAME to the opening film | 45.7 s | 35 to 41 s |
| CONTINUE to playing | 31.2 s and 32.8 s; 16.1 s when the title was reached from a running game | |
| **Frame rate, Low (F9)** | **28.0 on average, 11.7 in the slowest 1%** | 24.6 and 8.3 |
| Longest frame in F9 | 186 ms | 196 ms |
| Longest stop while loading | 3.5 s, during NEW GAME | 2.6 to 3.0 s |

- **F9 by part:** standing 28, walking in the yard 24, boosting down the street 23, looking at the lake 27, scooping 28, by the big pile 36, map 31.
- **Freezes: none.** The window answered in every one of 645 readings, about one every 5 s. Longest stop in play: 0.39 s, and once 0.67 s right after the world opened.
- **Errors: none** in the three logs. 6 to 9 warnings each, all "invalid UID" of four art files, harmless.
- **Memory:** 1.6 to 4.1 GB in play, at most 4.5 GB while a world loads. Least free: 1018 MB of 16 GB, with the laptop's other programs open.

**Saving, by hand: nothing was lost.**

| What was done | After CONTINUE |
|---|---|
| Quit from the pause menu, then Quit on the title, game started again | 36 cubes, 9 Parts, chest, task and place: all there |
| Window closed with its X in the pause menu, 17 of 17 in the chest, game started again | 55 cubes, full chest, hex 24% clean, same spot: all there |
| Quit from the pause menu, CONTINUE on the title | Juno, repaired a minute before, is there; hex 46% clean |

**Played:** opening film to its end, bench repaired, bin built, bigger chest, a CD found, Level 2, Baler, bales burned, signal tower, WREN's first words, a walk of about 100 m through the town and back with a bale, Juno repaired. Map, goals and Lumi's page open and close.

**Found, smallest harm last. None of them holds a player up for good:**

1. **Esc does nothing while the mouse rests on a button that shows a hint.** Seen four times at the workbench, always right after buying something with the mouse: the button turns grey, its hint appears under the resting mouse, and Esc only takes the hint away. Pressing it again and again did not close the page. Moving the mouse, Tab or the Close button work. *Cause, by reading:* Godot still opens its own tooltip, drawn as nothing in `ui/ui_theme.gd:160`. On Esc Godot closes that and counts the press as used, before `_unhandled_input` in `ui/upgrades_screen.gd:629` sees it. **Repaired in `team/playtest-esc-under-hint`,** with a test that fails without it. Every page with hints that closes in `_unhandled_input` should have it: UNTESTED there.
2. **Two hints lie on top of each other and can't be read** for a moment when the chest is full for the first time after buying the Baler: "Your chest is full. Press …" (`story/objectives.gd:3656`) and "Nothing here fits. Press …" (`core/pace.gd:303`). The card at the top right says the same, so the player still knows what to do. Picture: `docs/playtest/s8_two_hints.jpg`. **Repaired in `team/playtest-two-hints`,** with a test that fails without it.
3. Walking backwards against a house wall puts the camera steeply above Lumi, with a ledge in the picture. Two steps away and it is right again. *Looked up in the code: meant that way (`planet/sphere/sphere_cam.gd:108`), not a fault.*
4. The chest can read "18 / 17" for a moment. *Also meant that way: the last piece may go over the limit (`player/compartment.gd:28`).*

**UNTESTED on 8d898c5f0:** Medium and High, a change of the setting while playing, the late game's frame rate (Shift+F9), Alt+F4 in play, shutting Windows down with the game open, the way out (`-- --stuck-loader`). The last one works on `ce28a6d89`.

**Still open in the code, found by reading only, none of them new in this version:**

- The game opened twice on one save: the older window can overwrite the newer progress (`autoload/SaveManager.gd:463`).
- Windows shutting down with the game open can cost up to about 60 s of play, the time since the last save (`SaveManager.gd:404`).
- On a 1366x768 screen the window opens with its title bar above the top edge of the screen: the X can't be clicked and the window can't be moved. (Written here before as "the lowest rows lie under the taskbar": measured in a real window, that is wrong.) **Repaired in `team/playtest-small-screen`:** such a window opens maximized; a window that fits stays as it was.
- A damaged save with two planets loses its Parts; a power cut during the very first save can cost that save. **The second one is repaired in `team/playtest-first-cut`** (24 December, 15:49; half a file is kept, the game starts again).
- The Locker at a far base first shows a locked page (`ui/locker_panel.gd:50`).
- A game that restarted itself from a frozen loader has no such protection a second time.

### Final test of 11dc4597a, the joined version (24 December, replaced by 8d898c5f0)

Your new order is read (`team/lead` 0598a8f84). The exported Windows build of `11dc4597a` is made (01:14). Everything below this section is from before it. No second fix is made: our own small repair of the freeze was not pushed and is dropped.

| | Part | State |
|---|---|---|
| 1 | Save, quit, continue | **done by script, works** |
| 2 | First starts | **45 of 45 good** in 46 minutes, then stopped for 8d898c5f0 |
| 3 | The way out | **restarts itself, but skips the title**; to be repeated on 8d898c5f0 |
| 4 | 30 minutes by hand on Low, frame rate | on 8d898c5f0 instead |
| 5 | Two open results of `team/playtest-saves` | the 48 test files are done, two real windows are open |

**Part 1, saving: works in the exported Windows build of 11dc4597a. Nothing was lost, no save error in any log.** Built once with `tools/make_builds.sh` (18 minutes, no failure, its start check passed). Played by a script in the real `Greenfall.exe`, Low, 1280x720, charger connected, 01:15 to 01:30, in an `APPDATA` folder of its own. The player's own saves were not touched.

| In the exported game | Result |
|---|---|
| NEW GAME with an empty save folder, a little work (a first robot woken, one built, trash picked up), close with the window's X | Saved: `slot_0.save`, `profile.save` with its `.bak`. The world opened in 53.7 s, longest stop in it 0.6 s |
| CONTINUE, game ended by force in the middle of loading | The save is untouched, the next CONTINUE is fine |
| Ended by force at the open workbench, 3 s after a save | Everything is there |
| Closed with the X with a bale in hand (this start stood still on e773cdc33) | Everything is there, saved while closing |
| Ended by force on the sled, 4 s after a save | Everything is there, the sled stands beside Lumi, 3 s of play gone |
| Ended by force just after a paid robot rolled out, 6 s after a save | All three robots are there, 3 s of play gone |
| Ended by force just after buying an upgrade, 7 s after a save | The game is as at that save: upgrade gone, its 60 cubes back, 4 s of play gone |
| Second save over the first | Works in every one of these: `slot_0.save` is new, the one before is `slot_0.save.bak`, no `.tmp` left |

- Eight starts in a row reached the title or the game, none stood still. Scripts ready after 35 to 38 s, then 7 to 8 s to the title; CONTINUE takes 54 to 57 s.
- Least free memory while a world loads: 515 MB of 16 GB, with the other programs of this laptop open.
- UNTESTED here: several minutes of play by hand before the save. That is part 4.

**Part 2, first starts: 45 of 45 good.** (24 December, 01:30 to 02:16.) Each with a new, empty `APPDATA` folder and `-- --orbit --no-intro`; the game writes its settings and shader files there, checked in the first run. None stuck, none crashed, no error line. A 46th was running when the laptop went to sleep, see part 3. On e773cdc33 5 of 32 starts stood still.

| | Starts | Shortest | Longest | Longest stop between two pictures |
|---|---|---|---|---|
| Laptop otherwise quiet | 30 | 37.0 s | 54.3 s | 1.7 s |
| Seven other programs working at full speed beside it | 15 | 53.9 s | 57.9 s | 1.7 s |

Time from the start of the program to the line `scripts ready`. The charger's plug lost its contact in 12 of the 45, that made no difference. Not done: the full two hours, because the order changed to 8d898c5f0.

**Part 3, the way out: the game frees itself, but in 11dc4597a it does not come back to the title.** Two cases, both with a new, empty user folder:

- **`-- --stuck-loader`** (10:07): 192 s after the start the log said `the loader stands still: starting again without the picture`. The first game closed, a second one opened by itself, only one was left, no error line. **But it skipped the title and began a new game with its opening film.** 8d898c5f0 says it repairs this ("After starting itself again the game shows the title"): to be repeated there.
- **For real:** the 46th first start was on its first picture when the laptop went to sleep at 02:16. When it woke at 10:05 the same line came, the game closed, a new one opened right away and loaded the world to the end (51 s, longest stop 1.0 s; this start had `--orbit`, so no title was expected).
- So the watch counts the time asleep as standing still. A player who closes the lid during the first loading picture gets one restart after opening it. Nothing is lost by it, because no game is loaded yet.
- The new game writes to `logs/godot.log` in the user folder, not to the file named with `--log-file`.

**The freeze on the first picture, from this side: 5 of 32 starts with a window of `e773cdc33` on this laptop.** So it is not rare on Windows, about one start in six. These numbers are what `11dc4597a` has to beat.

- **Where it stood still:** both starts whose files were recorded stopped inside one line, `story/treasure_props.gd:17`. It is a static variable that loads the seven scripts of `story/things/` while the file itself is still being loaded, and each of the seven preloads that file. One start stopped after the second of the seven, the other after the first.
- **This fits your explanation** in `autoload/FirstPicture.gd` (a compiling worker waits for a job that another worker took). It is the only line in the game's own scripts that we found loading other scripts in a static variable.
- **The line is still in 11dc4597a.** With your plain thread it should do no harm, that is what part 2 tests. Anything that loads this file on one of Godot's workers later could still meet it. For a later version: load the seven on first use.
- The line is in f4181369 and later, not in 418a4040f, 4d873be9 or `main`.

### Final test of e773cdc33, the candidate with your save fix (24 December, replaced by 11dc4597a)

**24 December 01:00: the exported game of e773cdc33 sometimes never gets past the first picture. 5 of 32 starts with a window. Your 11dc4597a has a repair for it.** The player sees the loading picture for good. Only ending the game helps; the next start usually works.

- **Cause:** `story/treasure_props.gd:17`, `static var THINGS: Array = [...].map(... load("res://story/things/%s.gd"))`. It loads seven scripts while the file itself is still being loaded on the start's loader thread, and each of the seven preloads `treasure_props.gd`. Now and then that never ends.
- **New:** the line is in f4181369 and in e773cdc33. It is not in 418a4040f, 4d873be9 or `main`. **So f4181369 and `team/lead` have it too.**
- **How it was found:** the exported game was started again and again with a copy of `FirstPicture.gd` that writes down what it waits for and which files are in. Twice it was stuck in the first of the three waiting loops, on `res://autoload/Settings.gd` (which pulls in all scripts), with all 228 early files read. In the start whose files were recorded, the last one in was `story/things/ochre.gd`, the second of the seven. `tidewell.gd`, the next one, never came. A good start goes through all seven in about 1.2 s.
- **It is not a crash and not slow:** the window answers, 2.5 GB are free, the loader thread only sleeps and wakes. Minutes later nothing had changed. No error in the log.

**The answer to step 1: your save fix works in the exported Windows game. NEW GAME, save, quit, CONTINUE, a second save over the first and a copy of an older save all went right.** Built with `tools/make_builds.sh` from exactly e773cdc33 (19 minutes, no failure, the start check passed). Played by a script in the real `Greenfall.exe` with its window, 1280x720 on Low, not by hand; battery at 8 to 10%, charger with a loose contact.

| In the exported game of e773cdc33 | Result |
|---|---|
| NEW GAME with an empty save folder | **Starts now.** The profile is written under its real name, with a `.bak`. In f4181369 nothing happened here |
| ... until the new world is open, a little work, close with the window's X | **Works.** Loading 53.8 s, longest frame 1.2 s, two robots built, the first trash picked up. The game is in `slot_0.save`. An earlier try was stopped by the test itself: only 332 MB of memory were free while the world was loading (its own limit is 400, another program on the laptop took 760 MB at that time). No crash seen |
| ... CONTINUE with that new game | **Works.** It was opened three times in a row: once ended by force in the middle of loading (the save was not touched), once ended by force at the open workbench 3 seconds after a save, once closed with the X. Nothing was lost |
| CONTINUE with a copy of an older save (a new game written by the exported 4d873be9) | Opens. 75 of 78 compared values are the same, among them cubes, Parts, robots, upgrades and the task card. The other three are play time, Lumi's place and the distance to the sled: the script had already put him at the workbench, so his place after this first CONTINUE is not checked |
| Second save over the first | `slot_0.save` is new, the one before it is `slot_0.save.bak`, no `.tmp` is left |
| Game ended by force as in Task Manager, started again, CONTINUE | Everything is there, Lumi stands where he was. 2 seconds of play were gone, the save was 3 seconds old |
| Ended by force 5 s after a save, just after a paid robot had rolled out | All three robots are there. 2 seconds of play were gone |
| Ended by force 8 s after a save, just after buying an upgrade | The game is as it was at that save: the upgrade is gone and its 60 cubes are back. 4 seconds of play were gone |
| Ended by force on the sled, 4 s after a save | Everything is there, the sled stands beside Lumi. 2 seconds of play were gone |
| Ended by force in the middle of play, 42 s after a save (as in Task Manager) | The game is as it was at that save. 30 seconds of play were gone, with an upgrade bought in them; 862 cubes less than before the end |
| **Alt+F4** | **Open question.** The message Windows makes of Alt+F4 was sent to the window. 40 s later the game was still running and had not saved. Whether the message arrived is not known, and a real Alt+F4 needs a person or the unlocked screen. At the title the same message closes the game after 2.1 s (00:29), so it does arrive there. The test in play is repeated |
| Windows shutdown | The two messages of a shutdown were sent: the game wrote no save, the last one was 42 s old. At the title it answers them with yes and stays open. So up to a minute of play is lost when Windows shuts down with the game open. The save on disk was whole. Whether it opens is not checked yet, the test ran out of memory (336 MB free) |
| Closed with the X with a bale in hand | Not judged yet, it was this start that stood still |
| Closed with the window's X | Saves, and closes without the question about quitting without saving |
| Save errors in the log | None. No `ERROR` line in any of these starts |

| Step | State |
|---|---|
| 1. Save fix in an exported Windows build | **Done, all right, by script.** By hand it comes with step 2. Still open: a bale in hand, Alt+F4, flight, film |
| 2. Job 0, 30 minutes on Low by hand | Waits for the build and for the laptop's screen (the screen saver is on since 21:36, only a person at the laptop can end it) |
| 3. Frame rate on Low | After step 2 |
| 4. The two open results of `team/playtest-saves` | **The test files are done, all passed.** The two real windows are still open, they need the screen too |

**Your repairs in e773cdc33, tested on Windows without a window** (23:35 to 00:28, own user folder per run). The save tests, your own changed tests, and the tests this laptop had written for the same places before your commit came:

| Place | Your tests | This laptop's tests |
|---|---|---|
| Saving, 11 files | 82 of 83. The one is `test_the_title_asks_by_itself` again: three warnings about picture ids of old models, not about saving | |
| Codex freeze | passed | 2 of 2: no page turns in a circle any more |
| Skating round | passed | 4 of 6. **Every round ends, and a stuck save goes on by itself.** The two failures are one small error, see below |
| Heat pipe and snow marker, quit on the last piece | passed | 6 of 6 |
| Crane, quit while a ring settles | passed | 2 of 3. A new save counts the ring. **A save that is already stuck is not freed** |
| Train | passed | 3 of 4. **The wagon does not couple in front any more, can still be fetched, and a stuck save is freed.** The failure is this laptop's test: it looks for a message, and you show a hint line instead |
| Camera robot, films under Juno's pages | passed | |
| Block on Rime taken back while it sinks (not in your commit) | | 1 of 2: the block still stays invisible. Small, nobody gets stuck |

- **Small error when a skating round ends** (`tales/lake.gd`): `_drop_line` removes the lines of the round, but `_under` can still name one of them. `_physics_process` then looks up `_lines[_under]`, which is gone. By the code that is one error in the log and one frame without the skates' tick; the next frame is right again. Repair: in `_drop_line`, `if key == _under: _under = ""`.
- **Crane:** a save made by an older version in which the ring is down but was never counted stays as it is. Only testers can have one, and it is very rare. This laptop's repair for it was to load the state "done" as "wind" in `from_state`, so that the ring is set down once more.
- Nothing is built here for either of them.

**Step 4 in numbers** (`team/playtest-saves`, 84f347ce9, tests run on 4f152d44b, after which only the pull request text changed): 250 of 250 tests in 29 files. 19 save test files 206 of 206, the 10 open files 44 of 44. `test_old_saves` is 8 of 8 now. `test_bughunt_decor_spots` failed once (1 of 2) because of an old imported model in this laptop's copy, and passes 2 of 2 after importing it again. The text is `docs/playtest/pr_saves.md`.

- **Merging it with `team/batch-twenty-six`:** one line of `SaveManager.gd` clashes, `back.close()`: take yours. The word lists clash too: take yours and add the branch's four texts again.
- **Not run on it:** 18 more test files since the last merge, named in the pull request text.
- **Known limits:** no screen lists the copies of a game that was not chosen; an older version of the game running beside this one still writes over its save.

The laptop's battery is at 5% and the charger's plug has a loose contact. If this report stops here, that is why.

### STOP for f4181369, d7fcb7a6b and `team/lead` as it is: on Windows a new player cannot start, and no save is written (23 December, 22:40)

**Please don't release or hand out f4181369, or `team/lead` d7fcb7a6b, for Windows. Every save fails there, each time.** One line repairs it.

**Your message of 22:25 is read: you make the fix, this laptop makes no second one.** `team/playtest-fix-save-windows` (6ba65294) was pushed at 22:17, before that message came. It holds the one line, a test that only Windows can fail, and nothing else. Use it or leave it; nothing more is done on it here, and yours goes first. As soon as your branch is named in the task file, this laptop builds the exported game with it and does your four steps. Until then: the open results of `team/playtest-saves` and jobs that need no save. No exported game with my own line was made.

- **What happens:** the save is written as `slot_0.save.tmp`, but it never becomes `slot_0.save`. `SaveManager.write_dict` returns "not saved". The same goes for the profile file and every other file written that way.
- **Seen in the finished Windows game (f4181369, exported build, 22:08):** with an empty save folder the title came up, NEW GAME was called, and nothing happened. The loading screen did not come within 15 seconds. The code says why: NEW GAME writes the new profile first (`CradleMode.reset_all`) and stops when that fails. A click on the title's button does nothing; in the box that asks for the name the line "The game could not be saved. Check for free disk space." shows up. This start was made by a script that calls the title's own function, not by a hand on the mouse.
- **With an older game, by the code, not seen yet:** the same line at every save, and at closing the window the question whether to quit without saving. Continue probably finds the newest game, because it also reads the `.tmp` file.
- **Since when:** commit c4f8c5804 ("a write cut by a full disk never replaces the good save"), 23 December 17:22. 4d873be9 and 418a4040f are fine.
- **Why the lead's tests don't show it:** the new code keeps the checked file open until the function ends. Linux renames an open file, Windows refuses.

| `write_dict`, taken word for word from each version, run by itself on Windows | Saves that landed |
|---|---|
| 4d873be9 | 80 of 80 |
| **f4181369** | **0 of 40** |
| f4181369 with the one line | 80 of 80 |

The real function in the whole project, started without a window (`team/playtest-saves`, which holds the same lines): 0 of 3. A second try right after the function has returned works at once. **Save tests on Windows, 19 files, on `team/playtest-saves` (which holds f4181369): 74 of 206 pass without the line, 206 of 206 with it** (4f152d44, 22:15). Among them are the 25 tests for the game open twice on one profile.

**The repair, in `autoload/SaveManager.gd`, `write_dict`:** the file has to be closed by hand after it has been compared, before the rename.

```gdscript
		return false
	back.close()  # Windows does not rename a file that is still open
	back = null
	# Write-then-rename so a crash mid-save never corrupts the previous save, which stays as .bak.
```

**On d7fcb7a6b itself, 22:31 to 22:38, without a window, battery with a loose charger:** four save test files without the line 5 of 11, with it 11 of 11. Ten save test files with it: 80 of 81. The one that failed is `test_the_title_asks_by_itself` in `test_cloud_versions`: three warnings about picture ids of the models covered_car, lubricant_spray and cement_bag, which the test counts as errors. It is not about saving. Whether the ids are wrong in the repository or only in this copy is not checked. This tree also held my other small repairs, among them the one for a very rare cut first save, which changes `SaveManager.gd` too.

**UNTESTED:** an exported Windows game with any fix, and playing it by hand. `main` does not have the fault.

### Also new: a possible freeze in the Codex, and places on the later planets where a player gets stuck for good (23 December, 22:10)

Helpers read the new code of f4181369 for crashes, dead ends, lost progress and broken screens. **Found by reading, not played.** For each one a test and a small repair are written; they run tonight, and what passes comes as a small branch.

| | What the player does | Where | Smallest repair |
|---|---|---|---|
| **Freeze, the Codex, early in the game.** Found by calculation | Opens the Codex with Juno's button on a 16:9 screen at interface scale 1.0 (1280x720, 1920x1080 …) and picks a found entry with a picture and four lines of text, for example metal, paper or the pigeon. The page's scroll bar comes and goes without end inside one frame. The game stands still for some seconds or longer. About 10 entries in English | `ui/codex_screen.gd:572`, `:400` | One line in `CodexScreen.split()`: the detail pane's `vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE` |
| **Rime, skating chapter** (card step 40 of 62). Likely to happen | Joins the right line a little late, skates to the end, follows the marker back and pushes off again. The line is whole, but the round never ends, also after Continue. **The way to the next planet hangs on it** | `planet/planets/rime/tales/lake.gd:526`, `:544`, `:127` | End the round whenever its right line is whole, in `_carve` and in `_catch_up` (this also frees stuck saves) |
| **Anvil, train job**, second station. Likely to happen | Sets the points to the side track and drives in forwards. The wagon couples to the front, the job only counts wagons behind, and no key lets go. No later story step can start. The 100% finish still can | `planet/planets/anvil/rail_line.gd:775`, `engine_nine.gd:618`, `:989` | Only the wagon that is meant to be pushed may couple in front; on loading, put a wrongly coupled one back |
| **Rime, heat pipe job (10th base)** and **snow marker job (15th base)**. Rare | Quits within half a second of the last bolt, notch or lamp. After Continue all is in place, but it never counts, and that base can never be woken. The story and the way to the next planet go on. After the tenth base the rocket never lists the six bases behind it, and Rime's late works never open | `rime/jobs/pulse.gd:823`, `:1130`; `rime/jobs/roadmen.gd:488` | When the job is laid out again, finish it if everything is in place |
| **Anvil, crane job** in the last chapter. Very rare | Quits in the fifth of a second in which a ring settles. After Continue it lies in place but never counts | `planet/planets/anvil/cast_crane.gd`, `from_state` | Set it down again on loading |

Read the same way and clean: Verdance (the first planet), Ochre, Tidewell, and the shared base of all late jobs. Small ones: on Rime, a block can come back invisible after a bell rung within 0.7 s, and the last film of the lens chapter can start under an open Codex; the crew's closing letter there can get lost if the player quits within 4 s.

### What could still cost progress or lock a player out in f4181369 (23 December, 21:20)

All the bug fixes made on this laptop, 24 sets and three larger branches, were compared with f4181369 by reading. **These are left, worst first. None is a crash. They are found by reading the code, not seen in the game, except where it says so.** Everything else is comfort, looks, wording or speed and waits until after the finish.

| | What the player does and sees | Where | Fix |
|---|---|---|---|
| **Lost progress** | The game is open twice on one profile. The older window saves over the newer one, then over its backup too. Seen in two real windows on an older version | `autoload/SaveManager.gd:503`, `systems/cradle_mode.gd:299`, `ui/main_menu.gd:780` | `team/playtest-saves` cd5af7af, on f4181369. Tests run tonight. It is large (+363 lines); leaving it as a known problem is possible too |
| **Lost progress** | Builds the camera robot (400 cubes, 80 Parts, "one build for the whole game"), flies to the next planet: robot and photo mode are gone there and must be paid for again | `systems/locker_items.gd:80`, `:213` | Written, not pushed yet. Its test fails without the fix and passes with it, on 4d873be9 |
| **Lost progress?** | After a flight to another planet the achievement counts start again (900 of 1,000 becomes 0). Nothing is erased, but the planets are never added up | `systems/achievements.gd:104`, `:159`, `ui/codex_screen.gd:1087` | **Question for the lead: is a count per planet intended?** If not, a fix is written |
| **Lost progress, rare** | Two or more planets, and the newest save of one is damaged: the backup loads, but Parts spent in the last minute are gone together with what they bought | `systems/campaign_parts.gd:79`, `:109` | None. The repair is delicate, described on request |
| **Broken screen** | A story film starts by itself while Juno's goals or robots page is open: the tabs lie over the film. If it ends under such a page, display, camera and controls may stay away | `story/core_charge.gd:243`, `systems/homeward_director.gd:524`, `systems/bloom.gd:410`, `story/cine.gd:233` | Written, not pushed yet. One of its tests still has a mistake of its own |
| **Broken screen** | On a 1366x768 screen the title bar of the 1280x720 window lies above the top edge of the screen (measured on 24 December; written here before as "the lowest rows lie under the taskbar"). Way out: full screen in Settings | `autoload/Settings.gd:1047`, `project.godot:42` | **Pushed on 24 December:** `team/playtest-small-screen` |
| **Stuck, very rare** | Power cut during the very first save of a new game: CONTINUE says the save can't be read, each time. Way out: Start over, about a minute is lost | `systems/cradle_mode.gd:861`, `ui/main_menu.gd:781` | **Pushed on 24 December:** `team/playtest-first-cut` |

The written fixes get tested on f4181369 next, then each goes out as a small branch of its own. Which of them still go into the final version is the lead's choice.

### Final test, job 0 on the newest `team/lead` f4181369 (23 December, 21:40, in progress)

**The Windows build of f4181369 is made and starts.** It holds 08de3fc22. Building took 17 minutes, zip and unpacked copy are the same, and the start check passes. Since 21:20 it is open as a real first start of a new player: an empty user folder, no saved settings, no test options.

| First start of a new player, exported build, 1280x720, Low, 21:20 | f4181369 | 418a4040f |
|---|---|---|
| Window there | 3.9 s | not noted |
| First picture | 5.8 s | not noted |
| **Start to the title** | **40.3 s** | 38.6 s |
| Longest frame until the title | 0.8 s | not noted |
| Quality the game chooses by itself | Low, 75% render scale | Low |
| Errors in the log | 0 (6 warnings about picture ids, no effect seen) | |
| Least free memory at the title | 1026 MB of 16 GB | |

The charger's contact was loose during this start too (off when it began), so read 40.3 s as "about the same as before". It is still far from the goal of 15 s. In the first 17 minutes on the title it answered every time it was asked.

**Not done yet: New Game, the 30 minutes by hand, saving, quitting and Continue, and the frame rate.** The laptop's screen saver came on at the moment the game was ready, so nothing could be seen or played. It goes on as soon as the screen is back. Until then the test files run.

**`team/playtest-saves`** is merged with f4181369 and pushed (cd5af7af). (Out of date: finished since, see the top of this report.) On the state before (ded14347) 173 of 173 tests in 14 files passed. The 10 open files there: `test_bughunt_ending_play` 4 of 8 passed, `test_bughunt_decor_spots` 1 of 2, `test_bughunt_decor_robots` 5 of 6, the others not reached.

**The laptop slept from about 18:50 to 21:00**, so nothing ran in that time.

**4d873be9, measured by script at 18:01** (exported build, 1280x720, screen locked, 92 standbys during the four starts, so read the times as "not better than"):

| | First start | Second start | Third start | New player, everything empty |
|---|---|---|---|---|
| Start to the title | 35.2 s | 31.5 s | 33.3 s | 34.1 s |
| New Game to the film | stopped | 49.2 s | 42.2 s | stopped |
| Longest frame during New Game | | 8.6 s | 4.3 s | |
| Least free memory | **389 MB** | 414 MB | 403 MB | **395 MB** |

- **Memory is tight:** 4.5 to 5.3 GB of the laptop's 16 GB were free before each start and about 400 MB at the lowest point. Two starts were ended by my own script, whose limit is 400 MB. The game itself did not crash.
- **A new player on this graphics chip starts on Low**, 75% render scale, in a 1280x720 window. The game chose it by itself ("integrated GPU").
- No error in any of the four logs, one warning each.
- Its zip is whole. The start check of `tools/make_builds.sh` failed the first time: on Windows it always waits 60 seconds, and the loaded laptop was not ready by then. With 240 seconds it passes ("OK: the exported game starts, ready in 24614 ms"). A patch for `tools/check_export.sh` that reads `CHECK_S` on Windows too is in use here.

### For the lead: how our fixes fitted your batch 26 (23 December, 16:35, out of date: the batch is in f4181369 now)

`team/batch-twenty-six` (at 12588ab9) already holds 318 commits on top of `team/lead` 4d873be9. I merged each of our sets of bug fixes onto it alone, on paper only (`git merge-tree`, nothing was run). Job 24's branch (`wip-hitches`) is in your batch already; ours adds the tests to the same code.

| Fits without a clash | Clashes, in these files |
|---|---|
| hitches (job 24), map, movement and camera, controller, sound, story, windows and screens, house yards | **bench lists:** `ui/bench_lists.gd` |
| | **extras:** `data/codex.json`, `tests/test_one_planet.gd`, `ui/extras_panel.gd` |
| | **goals:** `ui/codex_screen.gd` |
| | **graphics chip:** `planet/sphere/sphere_ground.gdshader` |
| | **hints:** `player/patch.gd`, `scenes/slice_orbit.gd`, `story/interactables.gd`, `systems/usb_clues.gd` |
| | **on-screen display:** `ui/event_hud.gd` |
| | **Juno:** `ui/glim_panel.gd`, `ui/lens_overlay.gd` |
| | **landing:** `systems/bloom.gd` |
| | **language change:** `autoload/Economy.gd` |
| | **memory:** `plants/garden.gd` |
| | **gardens and trees:** `planet/sites/yard_keep_out.gd` |
| | **robots:** `robots/sphere/sphere_crew.gd` |
| | **settings:** `ui/globe_view.gd`, `ui/photo_mode.gd` |
| | **mouse and photo mode:** six language files, `ui/codex_screen.gd`, `ui/extras_panel.gd`, `ui/photo_panel.gd` |

Three helpers are reading every bug against your batch now: already mended there, still needed, or needed with a small change. That list comes here next. Our branches stay on 4d873be9, as the task list says.

**None of these sets is pushed yet, and none has been tested.** They are tested together first, and each bug gets a small branch of its own only when its test has failed on the old code and passed on the new.

### Read this before any number from this laptop (23 December, 16:00)

**The charger's contact is loose, and that spoils measurements.** Windows' own log shows the power changing 16 to 60 times a minute, all day. While the screen is off, Windows also goes into standby and back each time: 585 times between 15:00 and 15:50.

- **Correction to the robot test and the first starts below:** the run with 1,000 robots was in standby 91 times, 72 of its 409 seconds. So its averages come out too low, and its longest frames of 1 to 3 s may be the standby and not the game. The frames of over 20 s and of 38 s are not explained by it: no single standby lasted longer than 3.3 s.
- **Also the speed test of job 0** (418a4040f): the screen was on, so there was no standby, but the power changed 175 times between 11:40 and 11:54. The longest frame of that test was 196 ms, so no stall is in the 24.6 frames a second.
- What is not affected: whether a start reaches play, and whether all robots are there after Continue.
- The robot test, the first starts and the speed test get repeated when the charger holds and the screen stays on. Only a person at the laptop can see to that. I change no power settings.

### Job 4: frame rate, the list of costs (in progress)

**The graphics chip alone does not allow 30 frames a second on Low yet.** Low, 1280x720, Vulkan. In the speed test of 418a4040f (24.6 on average) the chip needed 33.1 ms a frame on average (25 to 43), over 33 ms in four of its seven parts. The processor needed 40.6 ms: drawing 12.9 (about half of it waiting for the chip), scripts 12.4, physics 5.4, between frames 5.1, engine 4.9.

What the chip spends its time on: b5526428 from source, start yard, one thing switched off at a time. The rows overlap. With nothing switched, the check itself came out at up to 5 ms, so the small values prove nothing yet.

| Part of the picture | ms a frame |
|---|---|
| The whole 3D picture | 18.0 |
| Start town | 7.9 |
| Sky and lights changing every frame (one pair only) | 7.1 |
| Trash lying about (one pair only), of it the far ring 6.3 | 6.8 |
| Full instead of 75% 3D size | 6.7 |
| Street furniture | 4.0 |
| Light and shade on surfaces | 3.9 |
| Light from the sky | 3.8 |
| Sky behind it all | 2.8 |

**Correction, 16:05:** an earlier version of this table had "drawing solid things twice, depth first, 10.1 ms". That number was wrong: switching the depth pass off in a running game leaves solid things out of the picture. It gets measured again with the setting off from the start.

No gain to be seen from sun shadow, FXAA, fog, decals, lamps, particles and near trash. **Not measured yet:** scripts one by one, d3d12 and opengl3 (d3d12 starts, but its first load took 151 s against 45 s and the run ended before a result), before and after PRs 260 and 262, 1920x1080, many robots. The full list with its conditions is `docs/playtest/fps_costs.md` on `team/playtest-fps`.

### Robot crews and first starts, 23 December, 15:06 to 15:42 (in progress)

**1,000 robots survive a save and Continue. The frame rate was 12, but the laptop kept dropping into standby (see above), so that number is too low. With 300 robots one frame took over 20 seconds and the run was stopped.** Scripted runs, nobody at the keyboard and the screen locked. No other game or test ran.

| Robots (job 16) | Average | Slowest 1% | Longest frame | Peak memory | Saving | After Continue |
|---|---|---|---|---|---|---|
| 300 | no result | | **over 20 s, run stopped** | 4.3 GB | | not counted |
| 1,000 | **12.4** | 0.9 | 2.9 s | 4.3 GB | 0.24 s | all 1,000 there, none changed |
| 1,000, map open | 15.0 | 1.0 | 1.2 s | 4.2 GB | 0.24 s | all 1,000 there, none changed |
| 3,000 | no result | | | 4.0 GB | | not counted |

- Commit c93c7528, exported build, 1280x720, Vulkan. This is an older version: again on the newest one later.
- The two runs that finished were cut at their time limit, after 246 s with 3,027 and 3,687 frames.
- **300:** I don't know yet what the long frame was. The first start on Light below also had one, of 38 s, in another part of the game. The run gets repeated.
- **3,000:** my script stopped it because only 475 MB of the laptop's 16 GB were free (its limit is 500). That is no proof that the game can't do it.
- The laptop was not restarted right before, as the job asks. 5.8 to 6.0 GB were free at each start. The charger was plugged in, but Windows saw it drop out in 10 to 25% of the checks.
- For the limits on robots: please wait for the repeated run.

**First starts on Light without the fix (job 17): 5 of 5 reached play, none stood still for good.** Commit c93c7528, Light chosen in the settings, `--no-intro --fresh --load-report`, `shader_cache` empty each time. **But the first one had a single frame of 38 seconds:** 117 s from start to play, `[loader] ready` at 87.4 s, longest frame in the stage "build". The other four took 71 to 73 s, with `[loader] ready` at 46.8 to 48.1 s and a longest frame of 1.1 to 1.8 s. The five with the fix and the five on Standard are next in line.

**Next:** the newest `team/lead`, 4d873be9, is being built for job 0. Measuring it by hand has to wait: the laptop has been locked since about noon. A script for the start times is being written.

**Building, not pushed yet:** about 60 small bug fixes from reading the code (controller, windows, settings, movement, sound, map, hints, story, workbench, flights, plants, base building). Each has a test that has to fail on the old code first. Only the three sound fixes have been through that so far: 3 of 5 tests fail on the old code, all 5 pass on the new one (the other two pass on both, as planned). As you ask, each bug gets a branch of its own.

### Job 0: version 418a4040f, played on 23 December, 11:22 to 11:55

**A first start takes 80 seconds instead of 406, and the frame rate is up on both settings. Loading is not at the goal yet, and the game stays below 30 frames a second.** Exported Windows build, 1280x720 in a window, Standard (Forward+, Vulkan), charger connected at every start. Real mouse and keyboard.

| | First report | First start | Second start | Third start | Goal |
|---|---|---|---|---|---|
| Double click to the title | | 38.6 s (an earlier try: 36.7 s) | **35.0 s** | **33.5 s** | 15 s |
| New Game to the film | | 40.9 s | **39.4 s** | **35.0 s** | 25 s |
| Both together | **406 s** | **79.5 s** | 74.4 s | 68.5 s | 40 s |
| Longest frame during New Game | | 3.0 s | 2.6 s | 2.8 s | |

| Speed test (F9) | First report | Average | Slowest 1% | Longest frame |
|---|---|---|---|---|
| Low | 13 to 17 | **24.6** | 8.3 | 196 ms |
| Medium | | 18.0 | 7.0 | 193 ms |
| High | 8 to 13 | **16.5** | 6.5 | 198 ms |

- **The old numbers are not measured the same way:** the 406 s were on High and from source, these starts are the exported build on Medium. The old frame rates were read off the screen while playing, not from the speed test.
- **No ERROR and no WARNING line** in any of the logs.
- "First start" means an empty `shader_cache` (the old folder was renamed and is back now) and an empty save folder. The graphics driver keeps shaders of its own, which I did not touch, so a truly new computer can be slower.
- **The laptop was not quiet.** No other game or test ran, but Windows' own services (scan, search index, file sync) kept the processor 67 to 85% busy right before each start, and 1.0 to 2.0 GB of memory were free while playing. On a quiet computer the numbers should be better: UNTESTED.
- The three speed tests were done in one game, in the order Medium, High, Low. Before Medium I walked for a little under two minutes. After each change of the setting it was only about 25 seconds, not the two minutes you asked for. The chest was full (12 of 12) after a few seconds, so most of it was walking and pushing trash, not scooping.
- The starts ran on Medium, because the settings saved on this laptop say so. What a new player gets on this graphics chip: UNTESTED in this version.
- Closing the window took 1.1 to 1.2 s.
- What went well by hand: the first picture comes 2 to 3 s after the start, the loading screen says that the first start takes longer, Esc skips the film, and the first three hints (workbench, scooping, bin) were clear.

**Not a bug, only for the next tester:** clicks on the Settings page did nothing at first. A window of the program that drives the mouse lay over the right part of the game and took them, as in session 1. Nothing to do in the game.

### Where to pick up

Jobs come from `docs/PLAYTEST_TASKS.md` on `team/lead`. Fetch it first. State on 23 December, 16:35, with the job numbers of 4d873be9:

| Job | State |
|---|---|
| 0 newest version | 418a4040f measured by hand (below). 4d873be9 is built: import 7 min 33 s, export until 13 min 3 s, zip until 16 min 35 s, unpacked without a difference after 18 min 8 s, no script error. **Its start check failed:** the game gets 60 seconds and was still loading, on a fully loaded laptop with 68 standbys in those five minutes. The check runs again with 240 seconds. The first ten minutes by hand need an unlocked screen |
| 1 timed first game | Not begun, needs an unlocked screen. The helpers keep story details in separate files, so that it is still played like a new person |
| 2 saves | Pushed, now with 4d873be9 merged in (ded14347). 118 of 118 tests in six files passed before that merge. `test_old_saves` fails on 845c0f41 of team/lead too, with the same engine message, and has no result on our branch yet. The merged state is not tested yet. Two real windows need an unlocked screen |
| 3 loading | Pushed, marked "in progress" (db95a623). 10 of 336 tests failed at the last run, 3 of them unexplained. The next turn checks that the game before and after the change really reaches the title and play; times are taken when the charger holds |
| 4 frame rate | List of costs pushed. Fixes for the graphics chip are written, their measurement is next in line |
| 5 sled and boost | Pushed (bfad5aa5) with 4d873be9 merged in and the points of the code review mended. The six newest repairs have not run yet, their tests are in line |
| 6 Sled Post | Pushed, tests in line |
| 8 windows, screens; 24 hitches branch | Written and looked over by a second helper, not pushed, tests in line |
| 18 languages | Menus branch pushed (cb599eb9), marked "in progress", its last tests in line. The language change in play is a set of its own, not pushed, tests in line |
| 15 forced closes | A script that ends the game at eleven moments and cuts a save off 20 times is ready and in line |
| 16 robots, 17 first starts | Half done, see below. To be repeated once the charger holds |
| 23 whole test suite | In line behind everything else, runs overnight in pieces |
| 7, 9 to 13, 19 to 22 | By hand, need an unlocked screen |
| 14 one hour, 25 smooth for hours | Need a charger that holds |

Besides these jobs, smaller bugs in other parts of the game were found by reading and fixed, each with a test: about 120 small commits in 24 sets. They are being reviewed by a second helper and get tested together on 4d873be9. Only what passes gets pushed, one small branch per bug.

**For the lead: the laptop cannot open pull requests**, because the GitHub command line tool is not installed there. It pushes the branches and puts each pull request's text into `docs/playtest`. Please open them from the branches.

### Ready for a pull request

This laptop cannot open pull requests, so please open them from here. The base is `team/lead`.

| Job | Branch | Commit | Text | Still open |
|---|---|---|---|---|
| 2, saves with two windows | `team/playtest-saves` | ded14347 | [pr_saves.md](playtest/pr_saves.md) | Both points of the code review are fixed. 48 more test files are running now, then two real windows. **Please wait for those two results** |

One command made the zip, unpacked it elsewhere and started the game from there: 15 min 13 s, no script errors. The job also asks that the unpacked game is played. I will do that by hand and note it here.

### State on 23 December, 11:00

- **The laptop was restarted at 10:38.** Nothing ran from about 07:40 until then. The Windows service that held several gigabytes is back to 0.07 GB, but only about 2 GB of 16 were free ten minutes after the restart.
- **Next: job 0, version `418a4040f`.** It is being built now and gets measured before anything else. No other game or test runs meanwhile.
- **After that:** the robot test (job 10), the helpers' tests by turns, the timed first game (job 0b) and the hour without stopping (job 11).
- **The new table of owners answers two questions below:** the loading branch now takes its lines in others' files, except the one in `systems/shader_preheat.gd`. The Sled Post branch goes on too. The bugs of the hover-sled and the boost get a branch as well, `team/playtest-sled-bugs`.
- **About the ten first starts below:** they chose Light with `--rendering-method mobile`, which you have ruled out since. c93c7528 is older than PR 263, so there was no fix to skip, but the 15 starts you ask for will be done as you describe, with Light chosen in the settings.

### State on 23 December, 07:30

**Loading time (job 2): faster, not at the goal, and not pushed yet.** Exported build, 1280x720, Low. Both versions ran by turns between 06:59 and 07:11, three starts each. All six starts reached the opening film.

| | c93c7528, three starts | Middle | Draft, three starts | Middle | Goal |
|---|---|---|---|---|---|
| Start of the program to the title | 40.6 / 39.3 / 42.9 s | **40.6 s** | 37.0 / 31.2 / 33.8 s | **33.8 s** | 15 s |
| New Game to the film | 46.5 / 43.2 / 48.5 s | **46.5 s** | 37.5 / 36.9 / 39.0 s | **37.5 s** | 25 s |
| Longest frame during New Game | 3.7 / 3.4 / 4.3 s | **3.7 s** | 1.6 / 1.4 / 1.7 s | **1.6 s** | |

- The charger reading changed between these starts.
- Two changes that brought nothing have been taken out since, and the branch is merged with a503a5c5. That version is not compiled, tested or timed yet. It gets pushed when its tests pass.
- What is left is mostly in files with owners. The title waits for the scripts of the whole game. In New Game it is the shaders (4 s), the trash (8 to 10 s), and the warm-up with the film's rehearsal (4 to 5 s).
- The question below about lines in others' files now covers **six files**: `planet/sphere/sphere_motor.gd` also names the whole game.

**First starts that never finish: 0 of 10 stood still, but only 5 of 10 could load to the end.** Exported c93c7528, 1280x720, `--no-intro --fresh --load-report` plus `--orbit`, Light and Standard by turns, 07:23 to 07:37. Every start had an empty user folder, so no `shader_cache` and no settings.

| Start | Light (Mobile) | Standard (Forward+) |
|---|---|---|
| 1 | stopped by my script, 181 MB of memory free | ready after 117 s, longest frame 13.8 s |
| 2 | stopped by my script, 327 MB free | stopped by my script, 178 MB free |
| 3 | stopped by my script, 344 MB free | ready after 78 s, longest frame 0.7 s |
| 4 | ready after 109 s, longest frame 0.9 s | stopped by my script, 337 MB free |
| 5 | ready after 78 s, longest frame 0.8 s | ready after 77 s, longest frame 0.7 s |

- "Ready after" counts from the start of the program. `[loader] ready` itself says, Light: 78.3 s and 47.3 s; Standard: 85.8 s, 47.7 s and 45.4 s.
- **All ten got through the shader step** (`[preheat] waited`, "all ready: true"). It took 43.7 s in the very first Light start, then 12.5 to 14.0 s on Light and 10.6 to 12.2 s on Standard.
- The five stopped starts were still writing to their logs. They say nothing about a freeze later in the load.
- The graphics driver probably keeps shaders of its own, which I did not empty. Then only the first start of each kind was truly a first one (my guess, from the 43.7 s).
- No errors in any log. The charger dropped out in some of the starts.
- **This does not show that Light is safe on this laptop.** I will repeat it with more free memory, on a version with PR 263.
- For your question about earlier versions: none of the 20 starts counted in sessions 3 and 4 stood still for good. All were on Standard, and most were not very first starts, so they say little about this bug. In session 1 the film stayed black for 147 s and then went on.

**The sign in front of Lumi (job 4), corrected:** I wrote here that the problem is still there with the lead's changes. That was wrong. The lead's version keeps Lumi visible, but the camera jumps 2.85 m in one frame at each pass. The helper's fix leaves the camera where it is and takes the board out of the view instead. Its new test passes, 2 of 2; on the lead's code both fail, because of that jump. Pictures from the running game come next, then the push.

**For the lead: `test_shopfronts` fails on c93c7528 without any change of ours,** 19 of 20 pass. `test_kit_glazing_is_translucent_without_changing_the_cached_lod` finds 5 parts where it expects 4 (line 86). Not checked on a503a5c5.

**Saves (job 6):** all points of the code review are worked on, and the tests are waiting for their turn.

### State on 23 December, 05:30

- **Lost time, my mistake:** from about 01:00 to 05:52 my queue for the helpers took much of the processor, at first all of it: a test of 10 seconds needed 5 minutes. My first repair at 05:25 was wrong too, and still used 3 cores. The second one is measured: five waiting jobs use 0.03 cores together. No speed number from those hours is in this report, and the helpers measure theirs again.
- **Robot test (job 10), first try:** the warm-up with 50 robots stopped itself after 60 seconds, because only 478 MB of memory was free. The game had taken 1.4 GB by then and was still loading. A Windows service holds 3.2 GB that only a restart frees, so the real runs wait for a restart.
- **Newest version:** the test build is being made from c93c7528. The robot test and the one-hour run will use it.
- **Job 8 has started,** because PR 186 is merged: branch `team/playtest-sled-post`. I take the merge as the end of the leave-alone rule for `systems/camp/sled_post.gd`, `data/builds.json` and `planet/sites/far_yard.gd`. Tell me if that is wrong.
- **The stop when the map opens:** the lead's b93ab962 already changes this, so the helper now only measures what is left.
- **Question for the lead, loading time (job 2):** may `team/playtest-load` change seven lines in five files that belong to others? The title should load only its own scripts, but these lines name parts of the game, so it waits for those too: about 240,000 lines of scripts instead of about 63,000 (counted, not timed yet). They are in `player/patch_model.gd` (about 1082), `systems/camp/yard_models.gd:59`, `systems/glim/glim.gd:233`, `systems/shader_preheat.gd:138` and `story/space_stage.gd:243`, `:450`, `:451`. Until you say yes they stay out of the branch. Both versions get timed here, and the lines will be in this report as a patch with the seconds they save.

## Session 6, 23 December 2026 (night): Planet 1 by hand, part 1

**Tested:** `team/lead` at 3da44a1a, exported Windows build, 1280x720, Low, new game, keyboard and mouse. The opening film was skipped. The charger dropped in and out. Other work was running on the laptop, so no speed numbers count here.

**Stopped after about 3 minutes of play, at "Save up for the Baler", 14 of 80 cubes.** The game is saved and goes on from there.

| Minute | What I saw |
|---|---|
| 0 to 1 | Workbench fixed at once. The first chest of 12 was full after about 10 seconds in the pile behind it. |
| 1 | Walking from that pile back to the bin, the "Old Town" sign covered half the picture. This is the second game in which it got in the way. |
| 1 to 2 | First dump paid 35 cubes. The workbench opened on the right row, and Chest Size cost exactly that. |
| 2 to 3 | Full chests of 17 paid about 5 to 7 cubes each. |

- **Confusing:** the streets are covered in flat papers that cannot be picked up. I walked over them for 7 seconds, got nothing, and thought scooping was off.
- **Good:** the red fire in the bin is there, and it reads well from a distance.
- **Good:** the key hints at the bottom right now say Tab for the map, J for goals and V for the lens.

### For job 6: a save can probably be lost with two copies open

**Confirmed on 23 December, and fixed on `team/playtest-saves`** (see "Ready for a pull request"). With two real windows of the unfixed game, the older one wrote 1,000 cubes over the newer one's 10,000, and soon the backup was gone too.

Found by reading code, not reproduced yet. Nothing stops a second copy of the game, and saving never checks what is on disk (`autoload/SaveManager.gd`). So an older window can write over a newer save, and over its backup. I had two copies open by accident today. A fix is being made on `team/playtest-saves`.

### For job 5: likely bugs in the sled and the boost

Found by reading 77efd212. **None of them has been tried in the game yet**; that comes next. Surest first.

1. **E gets on the sled although the screen offers something else.** The sled takes E whenever it is within 3 m (`player/vehicle.gd:140`), but the prompt puts the workbench, machines and rocket first (`scenes/slice_orbit.gd:633`). Try: ride to the workbench, get off, press E at "Open the workbench".
2. **A save during a call leaves the sled in the air.** Its height in flight is saved and put back (`planet/sites/orbit_sites.gd:1014`, `:1030`), and nothing lowers it. Try: Juno, Call vehicle, Esc within a second, quit to the title, Continue.
3. **Getting off at speed throws Lumi far.** He keeps the sled's speed (`player/vehicle.gd:237`): about 23 m at level 1 boost and 55 m at level 3, by calculation. This may be on purpose.
4. **The double tap survives the pause menu.** `planet/sphere/sphere_input.gd:212` does not clear it. Try: double-tap and hold W, Esc, let go, hold W again, Esc. Lumi should walk, but boosts.
5. **Getting off in mid-air parks the sled there** (`player/vehicle.gd:249`).
6. **A called sled flies in a straight line, through buildings** (`player/sled_call.gd:97`).
7. **On planets with heat or cold, holding boost while the thermostat refuses it still uses up the charge** (`player/patch.gd:738`).

The job list says beetles take cubes' worth of junk. In the code a bump shakes at most 0.9 units out of the chest, and they can be scooped back.

### For job 9: the four other planets, read before landing

Found by reading 77efd212. **Nobody has landed there on this laptop yet.**

- **The start options in the job list do not show what players see.** `--orbit-planet=NAME` changes the globe, but the campaign stays on Verdance: no cubes, no Parts, a broken workbench. I will land with them as asked, then again with `--planet-start=NAME --rocket`, which starts that planet's own campaign and kit.

Likely problems, to check by hand:

1. **"Clean 3 hexes" may not be possible with the starting Lift.** Light trash around the start is set for the town planets only (`planet/orbit/orbit_planet.gd:125`). `docs/qa/ochre_kit.md` measured this on Ochre: 0 of 70 hexes at Lift 0 or I, all 70 at Lift II, and there the workbench offers Lift. For Tidewell, Rime and Anvil it is a guess.
2. **No rocket for "fly to base 2"** in a start by option (`planet/sites/orbit_sites.gd:301`). A real flight brings the rocket along, so players should not meet this.
3. **Tidewell:** with `--orbit-planet`, Lumi probably cannot cross water, because floating is set up only when globe and campaign match (`homeward_director.gd:195`).
4. **A Verdance line on other planets:** "Verdance has a spare at Garden Row" can be spoken after the tower (`data/objectives.json:7`). `--planet-start` skips it.
5. **Ochre's own mining trash never appears:** its planet file picks `dust_dunes`, so `ochre/junk_biome.json` is not used. Maybe on purpose.
6. **Rime:** "Wake it for parts." has a small p in Parts.

Every file named in the four planets' data exists.

### For job 10: the robot test script on Windows

From reading `tools/big_crews/run.sh`, not from a run:

- It runs without a window at a fixed 60 steps a second, so it gives no real frame rate, and it cannot open the map.
- On Windows and Mac its test saves land in the player's own folder and stay there. Godot ignores the `XDG_` folders it sets.
- Memory is read from `/proc`, so outside Linux it reads -1 and its memory limit never works.
- It always ends with exit code 0, even after "reload FAIL".

A version for this laptop is written, with its own save folder, but has not run yet.

### For job 11: speed over a long run

**The one-hour run on the new version has not been done yet.** Two things are known before it:

**Measured, from a log of 22 December (older build from source, Low, scripted play, 34 minutes, charger not logged):**

| Minutes | FPS, average | Worst frame of each second, average | Triangles |
|---|---|---|---|
| 0-10 | 14.5 | 64 ms | 3.87 M |
| 10-20 | 14.5 | 78 ms | 3.60 M |
| 20-30 | 12.5 | 101 ms | 3.23 M |
| 30-34 | 12.2 | 98 ms | 3.14 M |

So it got slower while it drew less. That points to script time and not to drawing, but heat is not ruled out: the processor's clock was not logged. The one-hour run logs it.

**By reading 77efd212, not proven.** What can cost more as the town grows, most likely first:

1. Robots, every frame (`sphere_bot.gd:114`, `sphere_crew.gd:2453`).
2. Plants: every plant slot ever made is looped over twice a second (`garden.gd:512`), every clean tile once a second (`hex_levels.gd:161`).
3. Animals, at most 90 (`fauna.gd:1300`).
4. Bales run on every physics step, also when parked (`junk_cube.gd:124`).
5. The autosave every 60 seconds loops over all 163,842 tiles (`sphere_field.gd:1043`).

### For job 8: the Sled Post at far bases, plan ready

It waits for PR 186. **Nothing is built yet.** From reading d29a0530 and `team/base-upgrades`:

- **PR 186 does not merge cleanly into team/lead now** (tried without touching any branch): conflicts in `ui/bench_lists.gd` and all files in `locale/`.
- **Where the work is:** mostly `planet/sites/far_yard.gd` and `systems/camp/sled_post.gd`, plus a price and one line in `data/builds.json`. The call itself needs no change, and old saves need no conversion.
- **One trap:** `systems/camp/sled_post.gd:39` compares only the name of what was built. With several posts, building the one at home would make every far post appear.
- **Question for the lead:** may I change `systems/camp/`, `data/builds.json` and `planet/sites/far_yard.gd` once PR 186 is merged? They are on the leave-alone list, and the list does not say when that ends.
- **Tidewell, to check:** the decks there stand 0.75 m above the ground, but a called sled lands at ground height, so it may end up under the deck. That code is in `player/`.

## Session 5, 22 December 2026 (late night): the real Windows build

**Tested:** `team/lead` at 3876a68a, merged into `team/playtest` as 98017bfb. Exported "Windows Desktop", release, Godot 4.7.2: `Greenfall.exe` 104 MB and `Greenfall.pck` 823 MB. 1280x720 window. Charger read as connected each time I checked.

**It opens, reaches the title, starts a new game, plays, saves and closes.** Three starts, no error in the logs.

![The Windows build on Low, after about a minute of play](playtest/s5_windows_build.jpg)

### Problems, worst first

1. **`tools/make_builds.sh` cannot make the Windows build on Windows.** It stopped after 13 minutes with `tools/check_export.sh: line 10: ditto: command not found` (exit code 127). `ditto` exists only on a Mac, and the Mac app is made first, so the script never reaches Windows. Further down it also needs `zip`, which Git Bash here does not have. I exported the preset directly instead: 153 s, exit code 0.
2. **About 22 FPS on Low.** See below.
3. **A new game stops for about 3 s while it loads.** The longest frame was 3.3 s and 3.1 s, and Windows marked the window as not responding for a moment in the second one.
4. **The import crashed again**, inside the build script (`Segmentation fault`). The script tried again by itself and got through. That is twice tonight.

### Times

| | First start | Second start | From source, 01e4c5ca |
|---|---|---|---|
| First picture | 3.6 s | 3.1 s | about 3 s |
| Scripts ready | 24.2 s | 29.7 s | 79 to 82 s |
| **Title** | **about 35 s** | **about 39 s** | about 90 to 94 s |
| **New Game to the film** | **47.2 s** | **35.2 s** | 41.7 s |
| Longest frame in that load | 3.3 s | 3.1 s | 4.2 s |

- **The slow start is mostly a matter of running from source.** The build reaches the title in well under half the time.
- "New Game to the film" is the load in the log. I skipped the film with Esc, and play began right after.
- The first start had a black window for up to 2.7 s before the first picture.
- This laptop has run the game from source many times and both share one user folder, so **a player's very first start may be slower: UNTESTED**.

### Speed and options

Third start, with `--print-fps -- --no-intro --quality=0`: it went straight into the last save, 61 s after I started it. I walked and scooped with the keyboard.

| | Average FPS | Lowest second |
|---|---|---|
| First minute | 20.6 | 13 |
| After a minute (48 s) | **22.4** | 18 |

Closing took 0.42 s, 0.21 s and 0.19 s, by close message from the pause menu.

### Windows warning and docs/BUILDS.md

- No Windows warning. But I started it from a script, on the computer that made it. **A downloaded zip opened by double-click is UNTESTED**, and `Greenfall.exe` is not signed, so expect "Windows protected your PC".
- docs/BUILDS.md says the builds are made with `tools/make_builds.sh`. It should say that this needs a Mac.
- Right in docs/BUILDS.md: the save folder, and the options after a lone `--`.
- Not tried: joining the parts, the checksum, Extract All, `--rendering-driver opengl3`.

### The opening film on Low

Once, in the Windows build on 3876a68a: `Greenfall.exe -- --fresh --orbit --intro --quality=0`. Times come from the film's own log.

**It never stopped.** The longest wait between two pictures was 0.19 s, in the shot "seal" (54.6 to 60.1 s). The log gives the longest wait per shot, not the exact second.

| Shots | Film time | Longest wait | Pictures per second |
|---|---|---|---|
| planet to release | 0 to 65.9 s | 0.19 s | 34 to 51 |
| apart to impact | 65.9 to 84.2 s | 0.15 s | 25 to 51 |
| **dust to alone, in the city** | 84.2 to 118.7 s | 0.18 s | **22 to 26** |
| handoff | 118.7 to 122.1 s | not measured | not measured |

- The city shots look clearly less smooth than the shots in space.
- The picture fades in from black at the start. No white or broken picture in 15 screenshots. No sound was checked.
- I pressed Esc at 121.2 s by mistake, so the last second is UNTESTED.
- 16.3 s of the load goes to drawing the film once ahead of time. It works: only 49 shader pipelines were made during the film.

### Likely causes, found by reading code and logs

Nothing in this part was measured or tried in the game. It is here to save you time.

- **The 3 s stop in a new game:** the film's space stage is built twice in one frame, first for the rehearsal (`story/film_rehearsal.gd:62`), then for the film (`story/intro.gd:683`). In my film run the log gives 3.19 s and 0.33 s for them, out of a longest frame of 3.78 s. Main suspect inside it: seven plant and can models loaded and simplified on the spot (`story/space_stage.gd:431`, `:523`) and missing from `data/orbit_preload.json`. Smallest try: add them there.
- **The sign that hides Lumi:** the board has a collider only in its broken version (`planet/street_dressing.gd:2653`), so the camera cannot see it. All bases use the same sign. Smallest try: give the whole one its box too, then check that Lumi's jump does not hit it.
- **The import crash is two different crashes**, both inside Godot. After 123 s: a worker thread in the middle of the import, probably in the OGG files. After 284 s: everything was already imported, so probably while Godot closed. The font named in the log is a false lead. Running it again is enough. If the first kind comes back, try `import/use_multiple_threads=false` under `[editor]`.
- **The long frame when the map opens:** each opening rebuilds the whole globe in script, about 10,242 hexes (`ui/globe_view.gd:473`, `ui/sphere_map_mesh.gd:33`). The docs give about 50 ms for it, so most of the 360 to 450 ms is unexplained. `--bench` with `--hitch` should split it.
- **Speed, first suspects:** robots in the late game (`robots/sphere/sphere_bot.gd:114`); far junk drawn all round the planet, also behind the camera (`planet/orbit/sphere_junk_view.gd:21`); Low keeping full 3D size at 1920x1080 (`systems/quality_detect.gd:125`).
- **Saving for the Baler:** a full chest of 17 pays about 5.5 cubes by the rules, which matches the 5 I got. That makes about 10 loads. After the Baler, a plain bale pays less (about 4.3) than the bin did; only a bale pressed on the check pays more. The next long wait is the first hex, up to 27 loads.
- **Texts that say something else than the code counts:** "Fill the trash bin 3 times" counts any visit (`core/pace.gd:344`). "Clean the glowing hex" counts any hex (`story/objectives.gd:1271`). "Clean the west bank" is done after about 50 blocks, not all (`planet/bellford/bellford.gd:312`).

## Session 4, 22 December 2026 (late night): the loading screen fix

**Tested:** `team/lead` at 01e4c5ca (holds 9ad22c41), merged into `team/playtest` as db7219b0. Low graphics, 1280x720 window, from source with Godot 4.7.2 (debug build).

**Conditions:** the charger read as disconnected in 5 of 10 checks during the ten starts, and the battery stayed near 63%. Still open: the Claude app that runs these tests, Edge background pages, sync and security software.

### The count: 0 of 10 starts stood still

Ten starts in a row with `--fresh --orbit --no-intro`. Every one got past the loading screen, and the game was still drawing about 6 seconds later.

| Start | Playing after | Scripts ready | Load | Longest frame in the load |
|---|---|---|---|---|
| 1, first of this version | 124.8 s | 76.2 s | 43.4 s | 1.0 s |
| 2 | 109.7 s | 71.5 s | 33.3 s | 1.0 s |
| 3 | 113.3 s | 73.3 s | 35.8 s | 1.2 s |
| 4 | 110.8 s | 72.1 s | 33.6 s | 1.1 s |
| 5 | 109.0 s | 73.2 s | 31.3 s | 0.9 s |
| 6 | 110.0 s | 72.9 s | 32.7 s | 1.2 s |
| 7 | 116.2 s | 75.3 s | 36.9 s | 1.2 s |
| 8 | 110.1 s | 69.9 s | 35.7 s | 1.2 s |
| 9 | 114.2 s | 74.2 s | 35.2 s | 1.0 s |
| 10 | 116.8 s | 78.1 s | 34.0 s | 0.9 s |

This computer never stood still on 76c06353 either (0 of 10). It has 12 processor threads, so **it cannot show that the fix works** for computers with few.

### Problems, worst first

1. **It still takes about 90 s to reach the title.** 80 to 82 s of that is before "scripts ready". Steps: start the game, read the log.
2. **The "Old Town" sign can hide Lumi completely.** Steps: walk left from the trash bin, past the sign, with the camera facing the street. The camera stays behind the sign.

![The sign fills the view and Lumi is gone](playtest/s4_sign_hides_lumi.jpg)

3. **Saving for the Baler is still slow.** Full chests of 17 paid about 5 cubes. After 5 minutes I had 47 of 80.
4. **"Fill the bin 3 times" counts any load, even one or two pieces.** I walked past the bin with a few pieces and it was done after one full chest. The code counts visits, not full loads (`junk_dumps` in `core/pace.gd`).
5. **The first import after the merge crashed** after 123 s with an access violation (exit code -1073741819) and no error message. The last line in the log was `source_code_pro.fnt`. The second try worked in 266 s. Seen once.

### Starts from the title

| | New game | Continue | Continue |
|---|---|---|---|
| **Title** | **about 91 s** | **about 94 s** | **about 90 s** |
| Longest frame before the title | 0.7 s | 0.9 s | 0.8 s |
| **To playing** | **41.7 s** | **35.9 s** | **34.2 s** |
| Longest frame in that load | 4.2 s | 0.9 s | 1.0 s |

- **The long stop just before the title is gone.** It was 6 to 8 s on 76c06353.
- A new game still has one frame of 4.2 s while it loads.
- No black, white or flashing picture in the screenshots. I did not record video, so short flashes are UNTESTED.
- The title now shows only Continue, Profiles, Settings and Quit. Start over asks first, with Cancel selected.
- These ran after the ten starts, so none of them is the first start of this version.

### Closing

| | After about 20 s | After 5 minutes |
|---|---|---|
| Close to process gone | **0.24 s** | **0.25 s** |
| Continue brought it back | yes: same place, 14 m from the goal | yes: 47 cubes, 12 Parts, chest 14 / 17, area 11% clean, same place |

As in session 3, I sent the close message that the X sends, from the pause menu. These were not mouse clicks.

### Speed at 1920x1080

One run each. **The charger dropped out during all four**, most in the late-game runs, so read these as low estimates. The Claude window covered the game while they ran.

| | Low | High | Low, late game | High, late game |
|---|---|---|---|---|
| **Average FPS** | **18** | **11** | **15** | **11** |
| Slowest 1% | 6 | 4 | 5 | 5 |
| Longest frame, all while opening the map | 400 ms | 454 ms | 367 ms | 360 ms |
| Memory, most seen | 3.3 GB | 3.7 GB | 3.7 GB | 3.8 GB |
| Beside the biggest trash pile | 20 | 13 | none on the route | none on the route |
| Graphics chip time per frame | 31 to 55 ms | 62 to 106 ms | 28 to 49 ms | 56 to 83 ms |
| Load | 36.0 s | 37.2 s | 37.3 s | 35.8 s |
| Charger connected | 19 of 21 checks | 16 of 21 | 10 of 20 | 13 of 21 |
| Average FPS on 76c06353, charger always on | 18 | 10 | 14 | 10 |

- About the same as 76c06353, on worse power. Still far below 60 FPS.
- On Low the game now draws less: 1,025 draw calls on average against 1,233, and the graphics chip needs less time per frame.

## Session 3, 22 December 2026 (night): the lead's job list

**Tested:** `team/lead` at 76c06353 (holds ffae1da6c), merged into `team/playtest` as 27dee419. The later commit 02315313 only adds this report. Low graphics, 1280x720 window, run from source with Godot 4.7.2 (debug build).

**Conditions:** charger connected, battery rising from 45% to 58%. Still open: the Claude app that runs these tests, Edge background pages, sync and security software. 2.7 GB of memory was free before the first start.

### Questions for the lead

1. **Should jobs 1 and 2 use `--no-intro`?** Run from source, it skips the title screen and goes straight into the last save. It also turns the quick close off: that close took 11.6 s. So I used a plain start (`--path .`) and skipped the film with Esc. Is that what you want?
2. **Is 2 to 8 cubes for a full chest on purpose** after the first load pays 35? See problem 2.

### Problems, worst first

1. **The title takes about 95 s on every start, and freezes for 6 to 8 s just before it appears.** Steps: start the game, read the log. The "scripts ready" line comes at 76 to 82 s. Then `main_menu.tscn` has one frame of 5.8 to 8.5 s, and the window does not answer Windows during it.
2. **Saving for the Baler is a slow stretch.** Steps: new game, repair the bench, buy Chest Size, fill the chest and empty it at the bin. The first load of 12 paid 35 cubes. Later loads paid 7, 4 and 6 for a full 17, and 2 to 3 for two loads I did not check for fullness. The Baler costs 80. After 5 minutes I had 51.
3. **The chest can show more than it holds:** "13 / 12" after scooping on the way to the workbench. Seen once.
4. **Opening the workbench turns scooping off** and nothing says so. With the X key, the next walk through trash picked up nothing until I pressed X again.

### Job 1: starts

Nothing was cleared. Start 1 was the first start of this version, after the import. It used `--no-intro`, so it has no title time.

| | Start 1, first of this version | Start 2, new game | Start 3, new game | Start 4, Continue | Start 5, Continue |
|---|---|---|---|---|---|
| First picture | 3.5 s | 4.1 s | 3.7 s | 3.5 s | 3.1 s |
| Scripts ready | 88.3 s | 80.1 s | 82.4 s | 75.9 s | 77.0 s |
| **Title** | no title | **about 95 s** | **about 93 s** | **about 90 s** | **about 92 s** |
| Longest frame before the title | - | 8.5 s | 5.8 s | 6.6 s | 7.6 s |
| **To playing** | 40.4 s | **51.1 s** | **43.2 s** | **37.6 s** | **38.2 s** |
| Longest frame in that load | 1.1 s | 3.9 s | 4.3 s | 0.9 s | 1.0 s |

- Title times are added up from the log (sounds ready plus the title's own load).
- New Game times stop when the film starts. I then skipped it with Esc.
- One more start, continuing an older save, loaded in 37.1 s.
- **No black, white or flashing picture seen**, but I looked at single screenshots, not a recording. Flashes between them are UNTESTED.
- Better than 47b7a092: a new game loaded in 43 to 51 s here on Low, against 76.5 s there on High.

### Job 2: closing

| | After about 20 s | After about 2.5 minutes | After 5 minutes |
|---|---|---|---|
| Close to process gone | **0.22 s** | **0.27 s** | **0.24 s** |
| Save written at that moment | yes | yes | yes |
| Continue brought it back | yes: same place, same goal | not checked | yes: 51 cubes, 12 Parts, chest 17 / 17, area 24% clean, 10 m from the goal |

- Only the camera direction is different after Continue.
- **These were not mouse clicks on the X.** Another window covered the corner, so I sent the game the same close message that the X sends, from the pause menu. A real click on X was timed on the version before: 0.16 s.
- Two more closes from the pause menu took 0.18 s and 0.40 s.
- The same message did nothing while the game was running and holding the mouse. A player cannot click X in that state either. Closing from the taskbar while playing is UNTESTED.

### Job 3: speed at 1920x1080

Each test ran once, with the charger connected in every check. The Claude window covered the game while they ran. Whether that changes the numbers is UNTESTED.

| | Low | High | Low, late game | High, late game |
|---|---|---|---|---|
| **Average FPS** | **18** | **10** | **14** | **10** |
| Slowest 1% | 7 | 4 | 6 | 4 |
| Longest frame, all while opening the map | 390 ms | 488 ms | 346 ms | 612 ms |
| Memory, most seen | 4.0 GB | 3.6 GB | 3.8 GB | 3.8 GB |
| Beside the biggest trash pile | 21 | 12 | none on the route | none on the route |
| Graphics chip time per frame | 39 to 60 ms | 75 to 124 ms | 34 to 48 ms | 76 to 97 ms |
| Load | 38.5 s | 47.7 s | 36.7 s | 39.4 s |
| Average FPS on 47b7a092 | 15, partly on battery | 10, partly on battery | 13 | 10 |

- **Still far below 60 FPS.** Low is a little faster than on 47b7a092, but steadier power explains part of that.
- Free memory fell to between 145 and 430 MB during the runs, so the computer was short of memory.
- In the late game the game's own work is 33 to 53 ms a frame, on top of the graphics chip.

**Loading screen:** all 10 starts on 76c06353 (6 plain or `--no-intro`, 4 speed tests) got past it. None stood still. This computer has 12 processor threads.

## Session 2, 22 December 2026 (evening): the faster version

**Tested:** `team/lead` at 47b7a092, merged into `team/playtest` as 4f16d628. Same laptop, run from source with Godot 4.7.2 (debug build). An exported build is UNTESTED.

**Conditions:** charger connected in most checks, but the battery still fell from 29% to 26%. 1 to 3.5 GB of memory was free. Quality was set in the settings file for the starts, and with `--quality` for the speed tests.

### Old and new side by side

| | Session 1 (c57056c3) | This version (47b7a092) |
|---|---|---|
| Blank window at the start | 67 to 78 s | **3 to 7 s**, then a moving picture |
| Closing with X | 35 to 97 s, High | **0.16 s, Low** |
| Speed test, Low, 1280x720 | 16 FPS | **20 FPS** |
| Speed test, High, 1280x720 | 9 FPS | **13 FPS** |
| Late game, Low, 1280x720 | 7 FPS | **14 FPS** |
| Late game, High, 1280x720 | 6 FPS | **13 FPS** |
| Longest late-game freeze, Low | 3.4 s | **0.25 s** |
| Most memory used, first game on High | 8.0 GB | not measured; 2.5 GB seen during the film |

Clearly faster, above all in the late game. Still far from a steady 60 FPS everywhere.

### Starts

Started the way a player would, with no test options. For start 1 the shader files and planet grids saved by the old version were set aside, so the game had to make them again. The graphics driver's own cache was not cleared.

| | Start 1, High, new game | Start 2, High, Continue | Start 3, Low, Continue | Start 4, Low, Continue |
|---|---|---|---|---|
| "[first-picture] drawn" | 6,721 ms | 3,973 ms | 3,291 ms | 3,375 ms |
| "scripts ready at" | 77,296 ms | 76,476 ms | 73,325 ms | 76,288 ms |
| Longest gap between two pictures | 186 ms | 187 ms | 197 ms | 174 ms |
| Title screen ready | 104 s | 93 s | 89 s | 91 s |
| New Game or Continue to playing | **76 s** | **45 s** | **41 s** | **44 s** |
| Longest frame in that load | 4.8 s | 0.8 s | 0.8 s | 0.9 s |

- The window is dark for about 3 to 7 s, then the planet picture appears and its bar moves. In session 1 it was blank for 67 to 78 s.
- The wait itself is still there. Scripts take 73 to 77 s to get ready on every start, which is most of the time to the title.
- **The second load is not faster.** Start 4 followed four minutes of normal play with one pause, and took 44 s against 41 s before it. One pair of runs, so treat the difference as noise.
- No flashing or black picture was seen after the first picture appeared. The picture was sampled about twice a second, so a shorter flash could be missed. For part of the time another window covered the right side of the game.
- The window stops answering for 5 to 6 s just before the title appears.
- The first start now says "The first start takes longer. After that it is quick."

![First load](playtest/s2_first_load.jpg)

### Closing with the X button

| | Low, after 4 minutes | Low, after 5.2 minutes | High |
|---|---|---|---|
| Click on X to process gone | **0.16 s** | **0.16 s** | not timed, closed within 5 s |

- Session 1 took 35 to 97 s on High.
- The save was written at the moment of closing each time.
- Continue brought back Lumi's place, the repaired workbench, a full chest (12 of 12), Parts, cubes and the goal. After the 5-minute session Continue was not checked.
- During play the game holds the mouse, so a player has to press Esc before the X can be clicked.

### Speed test

**Same test as session 1** (`--bench --bench-scale=0.6`, 1280x720, one run each). The charger stayed connected in all of these. In session 1 it dropped out, so part of the gain may come from steadier power.

| Frames a second | Low, old | Low, new | High, old | High, new | Low late, old | Low late, new | High late, old | High late, new |
|---|---|---|---|---|---|---|---|---|
| **Average** | 16 | **20** | 9 | **13** | 7 | **14** | 6 | **13** |
| Slowest 1% | 5 | 8 | 1 | 5 | 1 | 6 | 1 | 6 |
| Longest frame, ms | 432 | 324 | 1,421 | 321 | 3,353 | 253 | 2,641 | 318 |
| Memory, most seen | not noted | 4.4 GB | not noted | 4.3 GB | not noted | 3.9 GB | not noted | 4.4 GB |

**At 1920x1080** (`--resolution 1920x1080`, full route, one run each):

| | Low | High | Low, late game | High, late game |
|---|---|---|---|---|
| **Average FPS** | **15** | **10** | **13** | **10** |
| Slowest 1% | 3 | 4 | 6 | 5 |
| Longest frame, ms | 2,187 (opening the map) | 538 | 402 | 344 |
| Beside the biggest trash pile | 17 | 12 | none on the route | none on the route |
| Graphics chip time per frame, ms | 44 to 67 | 79 to 117 | 28 to 39 | 50 to 86 |
| Memory, most seen | 3.2 GB | 3.7 GB | 3.8 GB | 3.9 GB |
| Charger connected | 17 of 24 checks | 13 of 23 checks | all | all |

- The first two 1920x1080 runs were partly on battery, so they may read low.
- 60 FPS leaves 16.7 ms for a frame. At 1920x1080 the graphics chip alone needs more than that in every run.
- In the late game the game's own work (`process_ms`) is also large: 31 to 58 ms a frame.
- `--bench-late` without `--bench` never starts the test. The game loads and waits. Both options are needed.

### Problems in this version, worst first

**A. Every speed test is still far below 60 FPS.** Tables above. Steps: the commands above.

**B. Getting the scripts ready takes 73 to 77 s on every start.** The picture moves now, but the title still needs about 90 s. Steps: start the game, read the `[first-picture]` lines.

**C. Near the workbench there is a dead zone where Tab does nothing.**
- Steps: own enough cubes for an upgrade, walk toward the bench, stop about 4 m away, press Tab.
- Seen: the marker over the bench has already gone, no "Open the workbench" prompt shows, and Tab only shows the key hints. The message "Move closer to the workbench" did not come back.
- Cause (read in code): the bench opens within 3.2 m (`slice_orbit.gd`, `BENCH_RANGE`), and the message is shown once per save (`bench_hint_seen`).

![Close to the bench, but Tab does nothing](playtest/s2_bench_gap.jpg)

**D. Saving 80 cubes for the Baler felt slow.** Played: most full chests of 17 paid about 5 to 8 cubes, so it took about ten minutes of play spread over three sessions. My steering was clumsy, so a person will be quicker. The card's marker sat on the workbench for part of this, while its text said to empty the chest at the bin.

### Session 1 problems, checked again

Numbers are the ones used under Session 1.

| Old problem | Now |
|---|---|
| 1. High by default | **Partly checked.** With High already saved, the title now asks once and offers Low (picture below). A brand new install starting on Low is UNTESTED. |
| 2, 3. Low frame rates | **Better, not solved.** See the speed test. |
| 4. Long first launch, nothing explains it | **Better.** 180 s of waiting for a first new game on High (title 104 s, then 76 s), against 406 s. The screen says the first start takes longer. |
| 5. Black freeze before the film | **Not seen** in one first start. It had more free memory than last time. |
| 6. Slow closing | **Gone on Low.** High was not timed. |
| 7. Quick taps lost | UNTESTED. |
| 8. Settings ignore clicks | **Not a game problem: my mistake.** Another window on this computer lay over part of the game and took the clicks. With the game uncovered, all 15 clicks worked. |
| 9. Left arrow goes forward | **Fixed.** Played: `‹` steps back, `›` steps forward (HUD and Language). |
| 10. Confusing workbench message | **Better.** It says "Move closer to the workbench." once. See C. |
| 11. Film meteors | UNTESTED, the film was skipped. |
| 12, 13, 14 | UNTESTED. |

![The title asks about High](playtest/s2_quality_question.jpg)

![The new workbench message](playtest/s2_move_closer.jpg)


## Session 1, 22 December 2026

### The computer

| | |
|---|---|
| Laptop | Dell Pro 14 PC14250 |
| Processor | Intel Core 7 150U, 10 cores, 12 threads |
| Graphics | Intel(R) Graphics (built in), driver 32.0.101.7092, Vulkan, Forward+ |
| Memory | 16 GB, shared with the graphics chip |
| Screen | 1920x1200 at 60 Hz. The game ran in its default 1280x720 window |
| Disk | 512 GB NVMe SSD |
| System | Windows 11 Pro |

Things that make these numbers worse than a clean computer would show:
- Everyday office apps and security software were running. 0.4 to 3.6 GB of memory was free.
- The charger kept connecting and disconnecting, so some of the time was on battery.
- The project sits in a folder that syncs to the cloud.

### Launch times

| | First launch, High | Second launch, High | Third launch, Low |
|---|---|---|---|
| Window appears | 2.0 s | 2.5 s | not measured |
| Window blank and not responding until | about 78 s | about 73 s | about 67 s |
| Ready (start of film, or in play) | **406 s** | **162 s** | **122 s** |
| Longest single frame while loading | 18.8 s | 4.7 s | 4.1 s |
| Game memory | 8.0 GB | 7.4 GB | 3.7 GB |

The first import of the assets took 492 s. Players never see that step.

### Problems

**1. On the default setting the game runs at 8 to 13 FPS on this laptop.**
- Steps: new game on a laptop with built-in Intel graphics, change nothing, reach the start yard.
- Seen: High is picked. Start yard 10 to 12 FPS, town shots in the film 9 to 13 FPS, pause menu 8 to 14 FPS. Target is 60.
- Cause (read in code): `QualityDetect.first_run_quality()` always returns High unless the graphics chip is marked "weak", and built-in chips are not. This follows the owner's 15 November choice of High as default. `pick()` itself chooses Low for this chip. The later speed check that would step the quality down is saved as already done (`quality_probe_done=true`).
- docs/PERFORMANCE.md still says built-in graphics start on Low.

![Start yard on High](playtest/s1_yard_high.jpg)

**2. Low is far below 60 FPS too.**
- Steps: Settings, Quality preset, Low, restart the game, walk into the street.
- Seen: 13 to 17 FPS in the yard and street, 12 to 17 FPS beside big trash piles, 6 to 13 while they were cleared. One stall to 2 FPS on first walking into the street.
- The game's own work each frame looks like the biggest cost, more than drawing. See "Where the time goes on Low".
- One suspect (read in code): physics runs 120 times a second (`project.godot`), so at 16 FPS every frame has to do about 7 physics steps. Low does not reduce this.

![Beside a pile on Low](playtest/s1_pile_low.jpg)

**3. The late game with 26 robots averages 6 to 7 FPS, on High and on Low.**
- Steps: `--fresh --orbit --no-intro --quality=0 --bench --bench-late --bench-scale=0.6`.
- Seen: 7 FPS average, 1 FPS in the slowest 1%, one frame of 3.4 s while boosting down the street. Details under Speed test.

**4. The first launch takes almost 7 minutes, and nothing explains why.**
- Steps: delete the game's user folder, start the game.
- Seen: about 78 s of blank window that Windows calls "not responding", then a loading screen that stays on "Setting the scene" for minutes.
- `ShaderPreheat.first_time` exists so the loading screen can say this is a one-time step, but nothing reads it.
- The blank window came back on every launch, so it is not only first-time shader work. Four more timed launches on Low, with about 4 GB of memory free:

| Launch | Project folder | Loading screen starts | Ready | Not responding |
|---|---|---|---|---|
| 1 | synced | 63.9 s | 107.4 s | 62.6 s |
| 2 | copy outside the synced folder | 59.5 s | 102.4 s | 57.8 s |
| 3 | copy outside the synced folder | 58.1 s | 101.6 s | 56.3 s |
| 4 | synced | 62.7 s | 105.5 s | 60.6 s |

- So cloud syncing is not the main cause. It costs about 5 s at most.
- The minute passes before the game's own startup scripts begin (log and save-folder times). The processor is busy then. The best guess is loading the autoload scripts and everything they pull in. To check: launch with `--verbose` and time the lines.
- A loading message cannot cover this part, because the loading screen does not exist yet. An exported build may be faster: UNTESTED.

![Loading screen at 37% after 220 s](playtest/s1_first_load_37pct.jpg)

**5. After loading "finished", the opening film froze on black for 147 seconds.**
- Steps: first launch on High with about 0.5 GB of memory free.
- Seen: one frame took 131 s. Clicking Resume later froze the game for another 45 s.
- The game held 8 GB and Windows was swapping memory to disk (about 10,000 pages a second), so low memory is the likely cause. A 16 GB computer with normal apps open is a common setup.

![Black screen](playtest/s1_black_freeze.jpg)

**6. Closing the game takes 35 to 97 seconds on High.**
- Steps: play on High, close the window.
- Seen: 97 s with memory nearly full, 35 s the second time. The window stays up, not responding.

**7. Quick taps are lost at low frame rates.**
- Steps: Settings, Controls, Scoop button, Toggle. At about 15 FPS, tap the scoop button very quickly.
- Seen: instant taps of X and left click did nothing several times. A press of 0.15 s or longer worked.
- Cause (read in code): `sphere_input.gd` `_update_scoop()` looks at whether the button is down now, so a press and release inside one frame is never seen. My taps were machine-fast; a person's quick tap can also be shorter than a 65 to 100 ms frame.

**8. WITHDRAWN: "Mouse clicks in Settings often do nothing."** Not a game problem. Another window covered part of the game and took the clicks. See Session 2.
- Steps: pause, Settings, click the Quality preset value.
- Seen: several clicks on Quality preset, Scoop button, More settings and one tab were ignored, some of them slow and deliberate. Other clicks in the same menu worked. The keyboard always worked. Please check by hand: my clicks were automated.

![Settings ignoring clicks](playtest/s1_settings_click.jpg)

**9. Clicking the left arrow of a setting goes forward.** FIXED in 47b7a092, played. (In session 1 this was only read in code.)
- `settings_panel.gd` `_cycler()`: any mouse click steps by +1, wherever it lands. Clicking "‹" on High would give Ultra.

**10. A confusing workbench message.**
- Steps: stand in the start yard about 4 m from the workbench, press Tab.
- Seen: "Upgrades need a workbench. Head back to the base." Lumi is already at the base. "Move closer to the workbench" would be clearer.

![Workbench message](playtest/s1_bench_message.jpg)

**11. The meteors in the opening film look unfinished.**
- Steps: watch the opening film to the meteor shot.
- Seen: plain white balls with flat, straight streaks, next to a detailed ship.

![Meteors](playtest/s1_film_meteors.jpg)

**12. Test trap: the title screen wipes a save opened with `--save-dir`.** Players are not affected.
- Steps: play with `--save-dir=NAME`, quit, start again with `--menu --save-dir=NAME`, wait on the title for two minutes, close.
- Seen: a save with 26 minutes played and 2.94K cubes became an empty new game. The backup was overwritten too.
- Cause (read in code): the title turns saving off with `SaveManager.enabled = false`, but `save_game()` still saves whenever `--save-dir` is set. The 60 s autosave then writes the title's blank state.
- Normal play has no `--save-dir`, so by code the title does not save. Not timed in a normal run.
**13. The camera can end up against a building, looking straight down.** Seen once, after a test tool placed Lumi there.
- Steps: the command under Big trash piles, appliances heap. A wall fills the lower half of the screen and Lumi is hidden near the top.
- NOT confirmed by walking there.

![Camera against a wall](playtest/s1_camera_wall.jpg)

**14. The small text in the credits is hard to read at 1280x720.** Picture under Ending film.

### What worked
Played by hand: the film's subtitles, pausing when the window loses focus, repairing the workbench, picking up trash, the first Part, emptying the bin (35 cubes), buying Chest Size 1, saving and continuing after two restarts. The tutorial text changed itself to match the toggle scoop setting.

### Speed test
The game's own test (`--bench --bench-scale=0.6`), 1280x720, one run of about 41 s each. The charger was connected in about two thirds of the checks, so treat these as rough.

| Frames a second | Low | Low, late game (26 robots) | High | High, late game (26 robots) |
|---|---|---|---|---|
| **Average** | **16** | **7** | **9** | **6** |
| Slowest 1% | 5 | 1 | 1 | 1 |
| Longest frame | 432 ms | 3,353 ms | 1,421 ms | 2,641 ms |
| Standing in the yard | 16 | 7 | 11 | 4 |
| Walking in the yard | 15 | 6 | 11 | 6 |
| Boosting down the main street | 13 | 5 | 8 | 7 |
| Looking over the lake | 17 | 7 | 11 | 4 |
| Scooping | 17 | 9 | 7 | 8 |
| Opening the map | 19 | 6 | 7 | 6 |

- The late game is set up in memory by the test (126 grown hexes, 26 robots). Nobody played up to it.
- In the late-game runs Lumi moved only 7 m (Low) and 12 m (High) and scooped nothing, against 80 m and 13 pieces in the normal run, so its route did not play out properly.
- Both late-game runs also logged a script error: `Resumed function '_beat_memory()' after await, but class instance is gone` at `story/core_charge.gd:348`.

### Where the time goes on Low
Measured with `--perf-split` (Lumi standing still, vsync off) and `--bench --bench-scale=0.6`. One run each, in a separate copy of the project. Only the physics rate was changed there, from 120 to 60 steps a second.

| | 120 steps (as shipped) | 60 steps |
|---|---|---|
| Frame time, running normally (three readings) | 63, 45, 42 ms | 37, 23, 41 ms |
| Frame time, game paused, same picture | 19 ms | 19 ms |
| Frame time, no 3D drawn | 29 ms | 11 ms |
| Speed test average | 17 FPS | 20 FPS |

- At the shipped rate, pausing cuts the frame time by more than half, so scripts and physics cost more than drawing the scene.
- Even paused, 19 ms is slower than the 16.7 ms that 60 FPS needs.
- Halving the physics rate helped a little. It would not reach 60 FPS alone, and how the game feels at 60 steps was not checked.
- Readings of the same scene differ by up to 20 ms, and the charger was connected in only about half of the checks. Treat small differences as noise.

### Big trash piles
Command: `--fresh --orbit --no-intro --quality=0 --save-dir=piles --pile-shots=FOLDER --pile-clear --perf`. The game's own tool places Lumi beside the largest nearby heap of each kind. One reading each, on Low.

| Heap | Pieces | FPS |
|---|---|---|
| Street | 119 | 12 |
| Bags | 45 | 16 |
| Scrap | 51 | 12 |
| Tires | 42 | 14 |
| Appliances | 43 | 17 |
| Landfill (biggest) | 164 | 17 |

While the tool cleared the heaps, 3-second readings were 5.7 to 12.9 FPS. It also saves pictures then, which slows the game, so real play may be faster.

![Landfill heap on Low](playtest/s1_landfill_low.jpg)

### First robot (scripted run)
- Command: `--fresh --orbit --no-intro --quality=0 --save-dir=walkfull --walk-opening --walk-opening-full --perf`, normal speed, on the real screen.
- It drives the game with simulated key and mouse input and earns every price. Nobody played this part by hand.
- Result: PASS. The first robot rolled out after 10.7 game minutes, about 14 minutes with loading.
- Frame rate on Low: 15.1 FPS average, lowest 3-second reading 5.4.
- 16 of its 20 bales were overfull and 4 were Perfect. The script does not aim for Perfect here, so this does not show what a person would get.

### First robot again, at double speed (scripted run)
- Command: the same walk with `--walk-opening-crew --time-scale=2`, new save `walkcrew`.
- Result: FAIL, exit 1, so it never went on to the two-cleaner crew or the bridge. The first robot was still built, after 10.6 game minutes. Average 9 FPS.
- Two checks failed: the workbench prompt text was empty when Lumi stood at the bench, and the use button did not pick up a bale ("bale none m away").
- The prompt failure did not come back at normal speed. The bale failure did: see the next run.

### Two cleaners and the first hauler (scripted run, normal speed)
- Command: `--fresh --orbit --no-intro --quality=0 --save-dir=walkcrew1x --walk-opening --walk-opening-full --walk-opening-crew --perf`.
- Result: FAIL after 36 minutes. The second cleaner was built after 16.3 game minutes. The hauler (Haul Bug) was not, so the paid route to the bridge never started.
- Average 13.6 FPS on Low, lowest 3-second reading 7.8.
- First failure: a new bale disappeared about two seconds after it was pressed, before the script could pick it up. This was near the yard at (-6.5, 2.5). It also happened in the double-speed run.
- Not a lost bale: in the double-speed run the count right after this step was 9 made and 9 sold. By code, a loose bale touching the scale plate is sold and paid at once. The script did not expect that. The normal-speed run looks the same, but its save was wiped by problem 12, so that one is not proven.
- Worth a fix in `tools/walk_opening.gd` so the walk does not fail at random.
- The other three failures follow from it: the script went to buy the hauler with 38 of the 40 Parts it costs.

### Bridge (scripted run, normal speed)
- Command: `--fresh --orbit --no-intro --quality=0 --save-dir=bridge --walk-bellford --perf`.
- Result: PASS, exit 0, no logged errors.
- Shown: the broken bridge holds Lumi back, the repair is refused when one Part short, E repairs it for the exact price, and Lumi walks over to the east bank. The repair is in the save data; reloading it was not tested.
- Shortcuts: a new save, with the cleaning and the Parts given by the test and Lumi placed at the start points. Nobody earned their way to the bridge.
- About 17 FPS on Low, from only 8 readings.

### Later bases: Garden Row and Gantry Works (scripted run, normal speed)
- Command: `--fresh --orbit --no-intro --quality=0 --save-dir=stations --walk-stations --perf`.
- Result: ALL PASS, exit 0, 9.3 minutes, no logged errors.
- At each base Lumi landed, the Workbench, Locker and Bot Bay were built, and two Scoopies and a Haul Bug were made. In 150 s each crew worked 2 hexes and earned 14 cubes.
- Shortcuts: home crew and money given by the test. Nobody earned their way there.
- 13.8 FPS average on Low, lowest 3-second reading 8.1.
- The other later bases: UNTESTED.

### Title screen
- Command: `--menu --save-dir=walkcrew1x --perf`. It came up and looks finished, with Continue showing the save's planet, time and cubes.
- Mostly 37 to 48 FPS. The menu buttons, Continue included, were NOT tested.

![Title screen](playtest/s1_title.jpg)

### Ending walk (scripted run, normal speed)
- Command: `--orbit --no-intro --quality=0 --save-dir=walkend2 --close-planets --walk-travel --perf --fresh --walk-travel-ending`.
- Result: the whole ending played. With six stations awake the goal turned to "Go home", standing by the signal tower started the film, its 6 lines were said, the credits rolled and were skipped with a key, the controls came back, and it did not play twice.
- One check failed, so the run exits 1: "nothing said about 'fuel'". It looks like a false alarm. The only logged line with that word is the Fairground's own wake line, "Forty summers on one fuel cell" (`data/planets.json`). The check wants no talk of fuel for leaving.
- Shortcuts: the six stations were woken by the test, and `--close-planets` picks the one-planet version. The default version has the later planets open and its ending comes at 15% clean: reaching that one is UNTESTED.
- Average 8.5 FPS on Low, from 21 readings.
- An earlier try without `--close-planets` never reached the ending. That was the wrong setting for this test, not a game bug.
- Loading the save made after the ending (`--walk-travel-end`): the ending did not come back, the goals went on and Lumi could move. The save holds all six stations and marks the ending as done. The run still exits 1, because one check wants a level 5 drive and 15% clean, which this version of the ending does not give. That check needs updating.
### Ending film (played directly by the game's own option)
- Command: `--fresh --orbit --no-intro --quality=0 --save-dir=film --verdance-ending=4 --ending-shots=user://gf_shots/film --perf`.
- Result: the film, stats, credits and "Next: Ochre" card all came up, and the game went on afterwards. Exit 0, no logged errors.
- The space shots mostly ran at 38 to 43 FPS on Low. Town shots were mostly 19 to 26. One cut to space gave a 5.8 FPS reading and a frame of about 3 s.
- The credits' small text is hard to read at 1280x720.
- It started from an empty save, so the zeros in the stats and the unchanged "after" yard are expected.
- NOT tested: reaching the ending from a real save at 15% clean.

![Ending film, step by step](playtest/s1_ending_film_sheet.jpg)

### Not tested yet
- Reaching the bridge, later bases, late game or ending by playing. All were set up by test tools.
- The other later bases.
- Title screen buttons, controller, sound, full screen, an exported build.

