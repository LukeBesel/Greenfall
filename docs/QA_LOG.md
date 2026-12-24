# QA log (second Claude owns this file)

## The whole game in one save, on the final version, 24 December 2026

One save on `78f636347` (batch twenty-six), from the opening on Verdance through the stories of all five planets to the real ending. The test player, no graphics card, game minutes. No script error in any step, no crash, no progress lost.

| Step | Result |
|---|---|
| Verdance, opening to the flight to Ochre | done at minute 129 |
| Ochre until Tidewell opens | done at minute 204 |
| Tidewell until Rime opens | done at minute 236, 31% clean |
| Rime until Anvil opens | done at minute 211, 17% clean; about 40 of these minutes were the test player standing still (below) |
| Anvil, all 19 bases and the home light | done at minute 225, 26% clean |
| Anvil's Museum | built |
| Last cleaning, in the order Anvil, Rime, Tidewell, Ochre, Verdance | each reached 100%, played its finish and stayed at 100% after Continue |
| Flight home, film, credits, free play, Continue | works, all five planets still at 100% |

**STAGED:** the ground still dirty before the last cleaning was handed over by the script, all but one block per planet, which Lumi cleaned with the scoop: 74% of Anvil, 39% of Rime, 38% of Verdance and 12% of Tidewell. On Ochre nothing was handed over: its crews had finished it while Lumi was away. The run was stopped and continued between all steps, twice by stopping the program in the middle of play.

**The tools from later planets, on `08de3fc22`.** Rime counts no further than 80% without Anvil's Heat Core, Tidewell no further than 75% and 90% without the Cryo Beacon and the Heat Core. With tools really earned, both reached 100%, played their finish and stayed at 100% after Continue. It was tried in both orders: Rime cleaned after the core was found, and Rime's ground clean before it (the count waited at 80%, and the finish began on landing with the core, also after the program was stopped in the middle of the finish). The ground was handed over here too. The game says once why the count stops, and the card says "Fly to Anvil". The bar at the top shows the ground, so it can read 100% while the map says 80% restored.

**Side by side from their landings, on `08de3fc22`:** Tidewell until Rime opens (minute 239) and Anvil through its whole story to minute 340. Ten older saves were loaded, played, quit and continued, and one went back to `78f636347`: nothing lost.

**Again with the repairs after the Windows test, on `e773cdc33`.** All passed, no script error: a new game from the opening to the flight to Ochre (minute 129); Rime from its landing until Anvil opens (minute 170), with the repaired skating chapter; Anvil through its whole story (home light at minute 225), with the repaired train chapter; the save above flown from Anvil to Rime, Tidewell and Verdance with a quit and Continue on each; the ending, credits, free play and Continue. Ochre and Tidewell were not played through again on it.

**The test player's own slips, not the game's:** at Rime's Relay Ridge it stood 7.4 m from the receiver, which lets go of Lumi beyond 6 m, and tried again and again. After a restart it walked up and finished the job at once. The visit check presses the pause key on landing; where a planet's finish film starts on landing, that key skips the film.

**UNTESTED:** a real person, the look of the finishes and the ending on a screen, and a planet cleaned to 100% without any help in this save (Verdance and Ochre were, in other runs).

## Seven testers side by side, 23 December 2026 (branch `team/p1-checks`)

All on `706e8315` (team/lead with PRs 288 and 291). No run got stuck for good. The fixes are in the pull request of this branch, each with a test that fails without it.

| Area | What ran | Result |
|---|---|---|
| Full runs | 4 players, 2 of them to 100% of the ground | nobody blocked; times in [PACING.md](PACING.md) |
| Quit and continue | 121 quit points from a new game to free play, about 150 loads, 40 kills during a write (`tools/quit_check.sh`) | nothing earned lost or paid twice; 2 small bugs fixed |
| Controller | `--walk-controller`, `--walk-controller-more`, `--walk-pad`, `--walk-pad-screens`, `--walk-pad-title` | 5 bugs fixed, 2 of them serious |
| Odd order | 7 live runs with a temporary script that places Lumi and gives money | no dead end; one wrong arrow fixed |
| Texts | every string read against code and data, no line seen live | about 20 fixed in six languages |
| Story code | read for dead ends, flights and new game at 10 frames a second | 2 safety fixes |
| Saves | 17 damage cases, full and read-only disk, 3 profiles, 14 older saves | 7 bugs fixed, 3 of them serious |

**Open after this round:** the wait for the Haul Bug's Parts after unlucky finds; a gap at Gantry Works yard (32.9, -16.3) that Lumi only left
with a hop; "DONE" instead of the reward on "Clean 5 hexes" (`--walk-opening-full` exits 1 for it); no arrow on "Boost the signal tower" with no
money and clean ground around; Steam Cloud picks the newest save without telling the player; the credits say "Esc" on a controller.
**UNTESTED:** a real person, a real controller, real Steam Cloud, Windows and Mac file locks, looks, sound, frame rate.

## Planet 1's hours against Lucas's targets, and a new player on batch thirteen, 23 December 2026

Four new games, nothing handed over, seed 4471, game minutes, no graphics card. N1, N2 and the slow player ran on `06a5573b`, N3 on `418a4040f` (batch thirteen). Between those two only planets 2 to 5 changed.

| Measured | N1 | N2 | N3 (batch thirteen) | Slow player |
|---|---:|---:|---:|---:|
| Base level 2 | 17.8 | 17.3 | 19.5 | 25.7 |
| Town 2 awake | 58.7 | 54.7 | 59.7 | 73.1 |
| Town 6 awake | 95.0 | 91.0 | 94.6 | 121.6 |
| 15% clean | 124.9 | 118.5 | 126.0 | 151.0 |
| Free play after the ending | 126.6 | 121.6 | 126.8 | 153.7 |
| 50% | 174.7 | 170.1 | not played | 209.0 |
| 75% | 205.5 | 204.0 | not played | 252.1 |
| 90% | 244.5 | 235.7 | not played | 295.6 |
| 100% of the ground | 275.1 | 268.9 | not played | 340.2 |

**For a person (estimate, not measured):**

| | Normal player times 1.5 | Slow player as it is | Lucas's target |
|---|---:|---:|---:|
| 15% | 3.0 to 3.2 hours | 2.5 hours | 2.5 to 3 hours |
| 100% | 6.7 to 6.9 hours | 5.7 hours | about 7 hours |

The factor 1.5 stays a guess until somebody new has been timed. The slow player already has pauses and wrong turns built in, so it is not multiplied. **No change suggested:** both are on target. If the first timed person needs clearly more than 3 hours to 15%, look first at the 30 minutes between town 6 and 15%, which are cleaning by percentage only. No lever there has been tested. A shorter west bank was tried before and the ending came no sooner.

The way to 100% is cleaning time on Verdance alone. The recorded number stops at 68% until Ochre's tool comes home, so the trips to the other planets come on top. The three runs to 100% end with exit 1 for that reason: the finish moment needs the four tools. It passed with them, see the Anvil trip below.

**A new player on `418a4040f`:** new game to free play with five quits and loads (at 7.8, 7.9, 10.1, 14.2% and in free play), each with everything kept. No script errors, no stretch with an empty card. I read every card and message in order: each card names one next step. One thing was puzzling and is fixed (PR 277): WREN said "contract" and "Tokens are waiting", but the board is called Requests and tokens no longer exist. On cleaning steps the light beam is off while the outlined block is near, up to 3 minutes at Garden Row and Gantry Works. That is on purpose.

Script slips, not the game: a Bot Bay visit during WREN's memory film, one claim skipped after a failed walk (75 others worked), three walks to the bridge from a far town. **Not looked at:** pictures, frame rate, a real person.

Commands: as in the launch run below, the slow player with `--slow-player`, then `--full-run --full-clean` on the same save.

## Solid trash, real trips for the other tools, random keys, every screen at four sizes, 23 December 2026 (branch `team/tool-trips`)


## One save from a new game to the last planet, 23 December 2026 (branch `team/whole-game`)


## One save from a new game to the last planet, 23 December 2026 (branch `team/whole-game`)

One save, nothing handed over: Verdance by `--full-run` with real keys and clicks, the later planets by the pacing bot, every flight with real keys and clicks. The script sets Lumi down beside the rocket instead of walking there. Built on `c290a70f` with PR 242. No graphics card, one run.

| Planet | Minutes there until the next planet opened (15%) | Robots then |
|---|---:|---:|
| Verdance | 136.9 | 26 |
| Ochre | 86.6 | 53 |
| Tidewell | 83.8 (Mk VI drive paid at 85.1) | 58 |
| Rime | 123.7 | 75 |
| Anvil | its Museum paid (750,000 Ingots, 300 Parts) at 54.9, planet at 5.1% | 49 |

Ochre, Tidewell and Rime are far under the 200, 240 and 280 minutes aimed for. A save that starts on Ochre with `--planet-start` was at 3.2% after 95 minutes, so measure the length of a planet on an earned save. Anvil's own story to 15% was not played here: UNTESTED on this save.

**Passed on all four flights:** launch from the map, the drive bought by a click, the planet's own money, the arrival crew given once, the save of every planet behind, a flight back with its pay, the Museum offered on the planet left, quit and Continue before and after each flight with the same crew, money, drive and share. All five Museums were built with earned money and stood after Continue (the first four on copies of the save).

**Fixed here:** a trash pile stacked again while it was still spreading threw a script error every frame (115 on Ochre). PR 245 has since replaced that code, so the fix and its test are gone again.

**Fixed elsewhere:** on Rime a hover-sled parked by the rocket took E while the screen offered the flight list (fixed on `team/last-tenth`, needed to pass the way on to Anvil). "The Cradle Answers" played after Lumi had been to every planet and introduced them (PR 265).

**Not fixed here, with the planet threads:** robots left on Ochre and Tidewell soon run out of work. All of them stand at the home base, because the other bases ask for a bench only. By the game's own estimate Ochre gained 1.0 point in 86 minutes away; Verdance, with a crew at each of six bases, gained 21.1 in 82. For the same reason Rime stood still at 13.4%: home ground clean, 67 robots idle. The card named the next base, but the bot did not go; it now hires four robots at another base then.

**Ochre again with its new base crews (`8f02ad6e`):** 37 robots at five bases when Lumi leaves at 15%. The game's estimate is 18.4, 29.6, 37.4 and 39.9 points after 1, 2, 3 and 4 hours away (it was 1.0 and then nothing). A real trip of 290 s paid what was estimated: 1.67 points. This was before the slowdown after 15%.

**Tidewell again with its new base crews (`06a5573b`):** 15% after 66.8 game minutes, 45 robots at seven bases (83.8 minutes and 58 robots with the old steps). By the game's estimate it then gains 23.6, 37.1, 42.8 and 43.1 points after 1 to 4 hours away; it was 0.7 and then nothing.

**Tidewell's whole story from the earned landing (`bbeaa18e` with PR 286, one run of the pacing bot, no graphics card).** It has the longer island jobs, but not yet the chapter "The last mail". The save starts with 754 Parts and the hand tools earned on Verdance and Ochre.

| Milestone | Game minute on Tidewell | Planet clean | Robots |
|---|---:|---:|---:|
| Seventh of nine bases awake | 66.2 | 16.8% | 47 |
| Eighth base awake | 81.5 | 26.8% | 65 |
| Ninth base awake | 91.7 | 33.4% | 78 |
| The harbour radio answered, the story ends | 92.3 | 33.8% | 79 |

15% fell at about minute 63.5 (interpolated between two status lines); the flight to Rime was offered on the card only after the story. The wallet held 389 million Salt at the end, just before the Mk VI drive was paid. No script errors, and the bot never stood still for good: all five island jobs were done, the eighth base's in 5.7 minutes and the ninth's in 3.0. The aim for Tidewell is 240 minutes to 15% on this measure.

**Old saves in newer versions, 23 December 2026 (the pacing bot, no graphics card).** Each save was loaded, compared with what it held, and played on. No script errors in these runs.

| Save | Loaded in | What happened |
|---|---|---|
| Just after landing on Ochre, Tidewell, Rime and Anvil (minute 4.5) | `7d2b2cfb` | Money and robots as saved; each was played to minute 20 and woke at least one more base |
| Ochre, minute 165, the save that stood still at the stone | `fcb26ac8` | The last chapter is played to its end at minute 179.9 |
| Tidewell, minute 85, six bases, from before the island jobs | `fcb26ac8` | Goes on to its seventh base |
| Tidewell, minute 94, the end of its older story | `fcb26ac8` | Takes up the mail boat, then flies to base 10 of 12 |
| Rime, minute 124, 15.0% clean, seven bases | `fcb26ac8` | Plays on to minute 136 |
| Anvil, minute 55, four bases | `fcb26ac8` | Flies to its fifth base |

The five late saves were loaded again in batch twenty-four (`d89ac13a`): all carry on the same way (Ochre only to minute 176). Two script errors came up, both from a treasure's letter that was still waiting when its base left the world; nothing was lost, and `team/letter-flight` fixes it.

UNTESTED: whether a base that was woken before it had its job shows the work as done on screen; the bot did not go back to one.

A test that sets `SaveManager.dev_dir` switches the autosave on. If its minute runs out during the test, it writes the empty game over the test's save (one false failure in `test_remote_progress.gd`; its clock is now set back first).

**Three hours away, with the slowdown after 15% (`418a4040`, STAGED: the hours were set, the landing is real).** The first number is the landing, the second what the map had said.

| Left at | Points cleaned | Paid |
|---|---:|---:|
| Ochre, 17.1% | 21.953 / 21.953 | 10.0 million Glass |
| Tidewell, 15.0% | 30.536 / 30.547 | 372 million Salt |
| Tidewell, 45.7% | 10.058 / 10.058 | 145 million Salt |

Before PR 272 the landing left out the planet's own pace and gave more than the map said (Ochre left at 40.6%: 16.8 and 11.5). The pay is far more than Tidewell costs; the planets thread is lowering it. An older save whose robots all stand at a finished home base still gains nothing.

**Ochre's whole story from an earned landing (`0a27d995`, one run of the pacing bot, no graphics card):**

| Milestone | Game minute on Ochre |
|---|---:|
| 15%, Tidewell opens | about 67 |
| All eight bases awake | 87 |
| The switch is thrown | 152.9 |
| The garden stands, the story ends | 179.2, about 9 of them standing still |

The planet was 87.7% clean then, with 71 robots and 1.6 billion Glass in the wallet. In the last chapter a bale beside the stone on OH-3's road took E: up, down, up again, and the stone was never rolled aside. A person could have carried the bale away. Fixed: the stones, gates, crates and beds of "The last order", and the switch, now have E before a bale. The run went on from its save at that spot, with the fix.

**Three hours away with the lower pay (`0a27d995`, STAGED hours):** Tidewell left at 15.0% gave 30.5 points and 19.5 million Salt (372 million before). Ochre left at 17.1% with 2.0 million Glass gave 22.0 points and 327,000 Glass (10.0 million before). The map had promised the same.

**The credits to their own end:** with no key pressed they run 101 s and give the game back by themselves.

**The real ending, same save (STAGED ground, on `c93c7528` with the sled fix, and the way home and the ending again on `8f02ad6e`).** All counted hexes were handed over except one per planet, which Lumi cleaned with the scoop key, the very last one on Anvil:

- Rime, Tidewell, Verdance and Anvil went to 100% on that hex (98, 161, 173 and 291 pieces), each with its finish moment and relic, and stayed at 100% after Continue.
- Ochre was fully clean before the other planets' tools were on board. It counted 75%, and finished by itself when Lumi came back with the Tide Pump and the Heat Core. The tools never block each other: Heat Core, Cryo Beacon, Tide Pump, Deep Drill is an order that works.
- Home on Verdance: the last drive by a click, the last seed, the launch, the ending (once skipped, once watched to its end), the credits, free play, quit and Continue. The ending stays done.
- A fully clean Rime takes less time per frame than a dirty one (11.6 and 26 ms, 78 and 76 robots, no graphics card). `process_ms` in the `[orbit-perf]` lines says the opposite; do not compare planets with it.

UNTESTED: how the ending looks and sounds, and cleaning whole planets by play.

**Run it:** the two Verdance commands below, then on the same `--save-dir`, copying the save folder after each: `--orbit --no-intro --whole-game=play --autoplay --far-chain-max=1000000 --time-scale=8`, `--orbit --no-intro --whole-game=fly`, and so on. For the ending: `--whole-game=clean` on each planet, `=visit --whole-game-to=K` between them, Anvil last, then home and `--whole-game=home` (with `--watch-homecoming` for the whole film). `--whole-game=museum` and `=crews` are for a look aside (tools/whole_game.gd).

## Solid trash, real trips for the other tools, random keys, every screen at four sizes, 23 December 2026 (branch `team/tool-trips`)

**Planet 1 has not become longer since trash is solid (PR 223).** New game to the ending with real keys, seed 4471, game minutes, no graphics card, build `c93c7528`. The first column is the range of four runs from before. C ended 1.6 minutes later than the slowest of those, A and D earlier than all of them: that is the spread between runs.

| Milestone | Before | A (never hops) | C (hops) | D (PR 252 merged in) |
|---|---:|---:|---:|---:|
| Landing Yard base level 2 | 17.1 to 20.2 | 18.0 | 18.2 | 18.5 |
| West bank done | 42.9 to 43.7 | 39.5 | 43.2 | 41.3 |
| Base 2 awake | 58.8 to 61.2 | 60.1 | 62.3 | 57.9 |
| Base 3 awake | 69.8 to 72.6 | 71.6 | 71.6 | 69.0 |
| Base 4 awake | 77.5 to 82.6 | 78.1 | 82.3 | 76.8 |
| Base 5 awake | 87.5 to 95.9 | 91.7 | 91.7 | 86.6 |
| Base 6 awake | 97.1 to 104.2 | 100.5 | 101.2 | 95.3 |
| 10% clean | 108.3 to 112.8 | 107.0 | 114.4 | 106.7 |
| 15% clean | 123.4 to 126.2 | 121.9 | 128.3 | 122.2 |
| Free play after the ending | 124.3 to 127.9 | 121.9 | 129.5 | 123.0 |

**What did get slower:** the long walk to Garden Row. Before: 215 to 291 seconds, no snags. A: 355 seconds, 12 snags. C: 428 seconds, 27 snags. D: 274 seconds, no snags, with 24 hops; D had PR 252 and a walker that hops on this walk, so the two cannot be told apart. The total hides it, because robots earn in the meantime.

**One player stood still for good** between two pieces of trash near the west bridge (four tries of 150 seconds). That was the script: it hopped over bales but never over trash. Checked with real keys by the trash piles thread: Lumi gets out in at least 7 of 8 directions. `walk_opening.gd` and `walk_journey.gd` hop onto trash now, as a person would.

**The real trips for the tools, nothing handed over.** One save after the ending, each planet played by the pacing bot to 25%, flights by clicks on the real buttons, standing at the rocket set by the script.

| Tool | Planet | Minutes there until the tool | Flight home | Verdance's limit |
|---|---|---:|---|---|
| Tide Pump | Tidewell | 121 | worked | 80 to 90% |
| Cryo Beacon | Rime | 212 (the bot had nothing left in its area from minute 91 and stood idle) | worked | stayed at 90% on that build; in today's order it gives 90 to 97% |
| Heat Core | Anvil | 229 (first 193 on the older build, the rest on `06a5573b` with PR 241) | worked | 97 to 100%, all of it counted at once |

**Rime's flight list did not open at first**, each time from the same save. Bales stood beside the rocket, and a bale in reach takes E before the rocket. The screen says so; my script read the rocket's own prompt instead. It walks to a free side now. A player may have to do the same.

**Anvil, PASS, and Verdance at 100% with tools earned for real.** The save opened on the newest game without an error (71 robots, 2.2 million Ingots kept). After the flight home all 61 robots of Verdance were there and nothing clean was lost. Closed and started again: 100%, 26,366 Parts as on landing, the finish moment is marked as played, Lumi takes input, the card says "Build the Museum" (`--full-run --full-clean` on that save). The minutes are a bot's and not a target: an earlier try stopped for good at 24.3% after 318 minutes, because the bot only cleaned at the fifth base and never built it up and woke it, so no further base opened. That was the script; the card named the step the whole time. Not looked at: the finish as a picture, since this ran without a screen.

**The tool order** was wrong when the first two trips ran (the cards led to Rime, Verdance needed Anvil's tool first). It is fixed in `team/lead`. On Rime the wallet rose from 2.8 to 74 million in 13 minutes while Lumi worked. The planets thread puts that down to the bot no longer paying for new bases (worked out, not run again). `heap_settle.gd` (lines 222 and 252) logged 365 "Out of bounds" errors in 66 minutes on Rime; the trash piles thread has it.

**Random keys, clicks, menus, pausing, saving and quitting at bad moments.** More than 4 hours of game time, from a new game and from a save after the ending, with other dice at each start. The game was closed or killed more than 50 times, often with a screen open; every start had everything the last save held, the controls always came back and there was no script error. Three alarms were the check's own: robots earn while the file is written, a save made between two bases starts at the nearest one, and a slow frame at 6 times speed is over a second of play time.

**Screens in French and German (two of the three longest languages) at 1280x720, 1920x1080, 3440x1440 and 1500x1000.** The layout check covers both languages, at normal and 1.25 text size on one late save. The pictures are French at normal size, and I looked at them. Fixed: the rocket list did not refit after the window shrank; the tabs above the music list could not be reached with a controller; long corner messages lost their end; the robots page and its hints overlapped; "Mk V" broke over two lines; two sentences ran together in the settings; a comma as thousands mark. Left alone: at 1280 wide Juno's bar covers the tail of the money panel, and the map's list names six bases only.

**UNTESTED:** a real person, frame rate, other languages by eye, a real controller.

Commands: `--walk-planets --walk-planets-tool --tool-trip-last=4` on a save after the ending; `--full-run --random-soak=25 --random-soak-seed=N`, again and again on one save; `--ui-audit --ui-audit-locales=fr,de --ui-audit-sizes=...` (`tools/ui_audit_run.gd`). The whole test set on this branch with `team/lead` c93c7528: 4,477 pass, 2 pending, 1 failure from my own change, fixed.


| Planet | Minutes there until the next planet opened (15%) | Robots then |
|---|---:|---:|
| Verdance | 136.9 | 26 |
| Ochre | 86.6 | 53 |
| Tidewell | 83.8 (Mk VI drive paid at 85.1) | 58 |
| Rime | 123.7 | 75 |
| Anvil | its Museum paid (750,000 Ingots, 300 Parts) at 54.9, planet at 5.1% | 49 |

Ochre, Tidewell and Rime are far under the 200, 240 and 280 minutes aimed for. A save that starts on Ochre with `--planet-start` was at 3.2% after 95 minutes, so measure the length of a planet on an earned save. Anvil's own story to 15% was not played here: UNTESTED on this save.

**Passed on all four flights:** launch from the map, the drive bought by a click, the planet's own money, the arrival crew given once, the save of every planet behind, a flight back with its pay, the Museum offered on the planet left, quit and Continue before and after each flight with the same crew, money, drive and share. All five Museums were built with earned money and stood after Continue (the first four on copies of the save).

**Fixed here:** a trash pile stacked again while it was still spreading threw a script error every frame (115 on Ochre). PR 245 has since replaced that code, so the fix and its test are gone again.

**Fixed elsewhere:** on Rime a hover-sled parked by the rocket took E while the screen offered the flight list (fixed on `team/last-tenth`, needed to pass the way on to Anvil). "The Cradle Answers" played after Lumi had been to every planet and introduced them (PR 265).

**Not fixed here, with the planet threads:** robots left on Ochre and Tidewell soon run out of work. All of them stand at the home base, because the other bases ask for a bench only. By the game's own estimate Ochre gained 1.0 point in 86 minutes away; Verdance, with a crew at each of six bases, gained 21.1 in 82. For the same reason Rime stood still at 13.4%: home ground clean, 67 robots idle. The card named the next base, but the bot did not go; it now hires four robots at another base then.

**The real ending, same save (STAGED ground, on `c93c7528` with the sled fix, and the way home and the ending again on `8f02ad6e`).** All counted hexes were handed over except one per planet, which Lumi cleaned with the scoop key, the very last one on Anvil:

- Rime, Tidewell, Verdance and Anvil went to 100% on that hex (98, 161, 173 and 291 pieces), each with its finish moment and relic, and stayed at 100% after Continue.
- Ochre was fully clean before the other planets' tools were on board. It counted 75%, and finished by itself when Lumi came back with the Tide Pump and the Heat Core. The tools never block each other: Heat Core, Cryo Beacon, Tide Pump, Deep Drill is an order that works.
- Home on Verdance: the last drive by a click, the last seed, the launch, the ending (once skipped, once watched to its end), the credits, free play, quit and Continue. The ending stays done.
- A fully clean Rime takes less time per frame than a dirty one (11.6 and 26 ms, 78 and 76 robots, no graphics card). `process_ms` in the `[orbit-perf]` lines says the opposite; do not compare planets with it.

UNTESTED: how the ending looks and sounds, and cleaning whole planets by play.

**Run it:** the two Verdance commands below, then on the same `--save-dir`, copying the save folder after each: `--orbit --no-intro --whole-game=play --autoplay --far-chain-max=1000000 --time-scale=8`, `--orbit --no-intro --whole-game=fly`, and so on. For the ending: `--whole-game=clean` on each planet, `=visit --whole-game-to=K` between them, Anvil last, then home and `--whole-game=home` (with `--watch-homecoming` for the whole film). `--whole-game=museum` and `=crews` are for a look aside (tools/whole_game.gd).



## The last tenth, the way to towns 7 to 10, and the real trip to Ochre, 23 December 2026 (branch `team/last-tenth`)

**From 90% of a planet on, finished crews go where trash is left.** Before, robots only worked round their own base, and a clean base's cleaners swept streets that do not count. Now its cleaners, and its haulers once no bale waits there, ride to the base with the most ground left per cleaner (`move_on` in `data/robots.json`, `CrewRide.move_on`). Water robots, planters, waterers, finders, robots Lumi can see and robots called to painted ground stay. Nothing changes before 90%, so the 15% ending cannot move.

| Clean | Before (minute) | Now (minute) |
|---|---:|---:|
| 50% | 172.2 | 170.5 |
| 75% | 213.1 | 205.2 |
| 90% | 262.8 | 246.0 |
| 95% | 295.8 | 253.1 |
| 100% | 363.4 | 275.8 |
| **90 to 100%** | **100.6** | **29.8** |

Same normal player from the same save after the ending, one run each, game minutes. The 17 minutes up to 90% are chance between two runs, because the rule is off until then: the fair number is the last tenth. Times 1.5, 100% comes at about 6.9 hours for a person (target 7). Both runs start after the ending, so they do not measure the 15%; nothing in this change acts before 90% or before the ending.

**The game says why the number stops.** Once for each limit: "Verdance counts as 68% clean for now. The rest needs Deep Drill from Ochre. Trash you clear still counts later." Any planet with a limit gets it.

**The card says what to do meanwhile.** Under "Build the Mk V drive": the next town without a crew, one at a time (Lake Light first), and once Lumi is there, the card leads that town's wake-up. With all towns awake: clean on, or which tool is next.

**The map shows the last ground.** From 90% each base's name says how many hexes it has left, with a dot on every dirty patch.

**The real trip for the Deep Drill, nothing handed over: PASS.** From the finished save: the Mk V drive bought with earned cubes and Parts, the flight to Ochre, 133 minutes of the pacing bot there to 25% (59 robots at the end), the flight home. Verdance went from 68 to 80% at once, all 61 robots were still there, and the 80% line and the card named Tidewell's Tide Pump. The flights are clicks on the real buttons, standing at the rocket is set by the script, and Ochre is played by `tools/autoplay.gd`, which is not a person.

**Bug found on that trip and fixed:** with the hover-sled parked beside the rocket, the screen offered the flight list but E rode the sled. Prompt and key now ask the same question: the nearer one has E, and after a ride the rocket or machine has it.

**UNTESTED:** the trips for the other three tools, crews moving on in a long run on planets 2 to 5 (checked STAGED on each real globe: 40 blocks left at the last base, clean 3 to 4 minutes later), screen sizes, a real person.

Commands: `--full-run --full-clean` as below, `--walk-planets --walk-planets-tool` on a save after the ending.


## One save from a new game through the planets, 23 December 2026 (branch `team/whole-game`)

One save, nothing handed over: Verdance by `--full-run` with real keys and clicks, the later planets by the pacing bot, every flight with real keys and clicks. The script sets Lumi down beside the rocket instead of walking there. Built on `c290a70f` with PR 242. No graphics card, one run.

| Planet | Minutes there until the next planet opened (15%) | Robots then |
|---|---:|---:|
| Verdance | 136.9 | 26 |
| Ochre | 86.6 | 53 |
| Tidewell | 83.8 (Mk VI drive paid at 85.1) | 58 |
| Rime, Anvil | UNTESTED so far | |

Ochre and Tidewell are far under the 200 and 240 minutes aimed for. A save that starts on Ochre with `--planet-start` was at 3.2% after 95 minutes, so measure the length of a planet on an earned save.

**Passed at Ochre, Tidewell and Rime:** launch from the map, the drive bought by a click, the planet's own money, the arrival crew given once, the save of every planet behind, a flight back with its pay, the Museum offered on the planet left, quit and Continue before and after each flight with the same crew, money, drive and share. Verdance's Museum was built for 500,000 cubes on a copy of the save and stood after Continue.

**Fixed here:** a trash pile stacked again while it was still spreading threw a script error every frame (115 on Ochre).

**Not fixed here, with the planet threads:** robots left on Ochre and Tidewell soon run out of work. All of them stand at the home base, because the other bases ask for a bench only. By the game's own estimate Ochre gained 1.0 point in 86 minutes away; Verdance, with a crew at each of six bases, gained 21.1 in 82.

**Run it:** the two Verdance commands below, then on the same `--save-dir`, copying the save folder after each: `--orbit --no-intro --whole-game=play --autoplay --far-chain-max=1000000 --time-scale=8`, `--orbit --no-intro --whole-game=fly`, and so on. `--whole-game=museum`, `=visit --whole-game-to=0` and `=crews` are for a look aside (tools/whole_game.gd).


## Can anyone get stuck, how long for a person, and 15% to 100%, 23 December 2026 (branch `team/stuck-players`)

**Nobody got stuck for good.** Scripted players with real keys and clicks, planet seed 4471, game minutes, no graphics card, one run each, builds `08c1b02b` and later. No script errors in the game in any of them.

| Player | From | Free play after the ending |
|---|---|---:|
| Buys badly: every cube and Part into the dearest thing nobody asks for | base 3 (minute 66) | 128.3 |
| Buys badly | minute 15 | 149.1, about 5 of them my script tripping over a bale |
| A minute of random keys and clicks before each town and at each percent | base 3 | 125.9 |
| Random keys, other dice (seed 7) | minute 15 | 131.6 |

**One dead end found: Garden Row with Lift Strength 1.** The walk in stopped 200 m short of the blocks Lift 1 can finish, with no outline and no arrow (0 of 112 laid blocks there could be finished). PR 229 leads the player on. The blocks themselves exist at every town: 43 to 94 within 130 m of each pad (`--hex-audit-hubs --hex-audit-lift=1`). On `b23e8a750` the same save builds the trash bin, cleans four blocks and has Garden Row awake 8.3 minutes after loading.

**How much slower is a person?** `--slow-player` reads each new card, looks around, stops on long walks and takes a wrong turn now and then; `=2` doubles it. My guesses at a first-time player, not a measurement.

| Milestone | Normal | Slow | Twice as slow |
|---|---:|---:|---:|
| West bank done | 42.9 | 52.3 | 70.4 |
| Base 2 awake | 58.8 | 74.1 | 104.8 |
| Base 3 awake | 69.9 | 89.3 | 118.0 |
| Base 4 awake | 77.9 | 99.2 | 138.1 |
| Base 5 awake | 89.3 | 113.3 | 149.6 |
| Base 6 awake | 97.9 | 125.7 | 161.8 |
| 15% clean | 122.5 | 150.6 | 196.8 |
| Free play | 125.2 | 153.1 | 200.2 |

About 8 minutes of the last column are my script standing in an open menu. So the factor is about 1.25 to 1.6 over the planet, and up to 1.8 in the first hour. It shrinks later because robots clean by the clock. Use 1.5 until the laptop has timed a real first game.

**15% to 100%, normal player, every town woken**

| Clean | Minute | | Clean | Minute |
|---|---:|---|---|---:|
| 15% | 125.2 | | 65% | 191.3 |
| 25% | 138.3 | | 70% | 198.3 |
| 35% | 152.8 | | 75% | 213.1 |
| 45% | 166.1 | | 80% | 230.3 |
| 50% | 172.2 | | 85% | 244.9 |
| 60% | 184.5 | | 90% | 262.8 |

95% came at 295.8 and 100% (8,574 of 8,574 blocks) at 363.4. That is 238 minutes after the ending. Times 1.25 to 1.5 a person needs 5 to 6 hours for it, so about 7.5 to 9 hours to 100% with the first part. Lucas's target is about 7. Nothing stopped the climb.

**The finish moment works, STAGED.** On the finished save I handed over the four other planets' tools, which a real player earns by visiting them. The recorded share went from 68 to 100% at once, the 75% and 100% lines came 6 seconds apart, the finish played and Lumi could move again. Not played: earning the tools for real and coming back.

**A new game on `b23e8a750`, start to free play: 125.4 minutes.** Trash bin built at every landing, no script errors, two script slips at the bridge.

**What hurts there, worst first**
1. **The number stops while the trash still goes.** By design the recorded share holds at 68% until Ochre's Deep Drill, then 80, 90 and 97%. My player passed 68% at about minute 196 and cleaned 25 points more that the planet's recorded number does not show. The card says "Build the Mk V drive" all that time.
2. **The last quarter drags.** 50 to 70% took 26 minutes, 70 to 90% took 65, 90 to 100% took 101. Robots only work round their own base. From minute 260 seven of the ten towns were clean and their crews had nothing left to add, while one town's ground took the last 60 minutes. My player had 100 to 200 million cubes and hired few extra robots, so a keen buyer is faster. An offer to move a finished town's crew to a dirty one would shorten this most.
3. **Nothing points to towns 7 to 10.** After the ending no block is outlined and no goal names them. With six towns and no player the crews level off near 55%.

**UNTESTED:** screen sizes, frame rate, feel, sound, the shores of the far bases, a real person.

Commands: the two of the launch run below, plus `--full-run-spender`, `--full-run-random=60 --full-run-random-seed=7`, `--slow-player=2`, or `--full-clean` on a save from after the ending. Flags are described at the top of `tools/full_run.gd` and `tools/full_clean.gd`.

## Limited boost, and away pay, 23 December 2026

**Limited boost does not slow the first hour.** One scripted run each, same planet, game minutes. The boosting players hold boost on every open stretch longer than 10 m; none bought a Boost Cell.

| Milestone | No boost, `3da44a1a` | Limited boost, `3da44a1a` | Free boost, `66ea2448` |
|---|---:|---:|---:|
| West bank done | 40.4 | 41.3 | 40.2 |
| Base 2 awake | 56.8 | 57.2 | 55.5 |
| Base 3 awake | 68.4 | 68.1 | 66.7 |

The gaps are inside the noise of single runs. In the first hour cleaning and saving take the time, not walking. The free-boost run stopped twice because the script pressed E at the CD player while still sliding past the workbench, and went on from its last save.

**Launch run on `f346e5058` with PR 209 merged in: Planet 1 can be finished.** Two scripted players, no early film.

| Player | Result |
|---|---|
| Follows the goals, no early tips, no boost | Free play after the ending at 124.3 min, no script errors in the game |
| Follows the goals, boosts | Ending film at 122.3 min. The run then stopped: a test flag beginning with `walk-` lets the page of numbers close by itself, and the script still wanted to read it. The flag is now `--hurry` |

Three times a new base's Workbench was not built on the first E. The boosting script had slid out of reach while the prompt it had read was still the old one. It now steps back to the spot, as a player would, and the replay built it both times.

**Away pay (bug hunt, PR 214): no change proposed.** With nine far bases the trade multiplier is 3.5^9 / 3.2, about 24,600, against 164 at the ending with five. Robots Lumi left behind work at half their rate, so 16.9 million in ten minutes for two robots is half of what the same two earn while he is there. The size comes from the trade multiplier, not from being away. After the ending it follows the same easing as idle money. From reading the code and the numbers in PR 214, not from a new run.

**Care package: no change proposed.** The cap of 300 is counted before the trade multiplier, so 400 Glass can add up to about 49,000 cubes on a Verdance with five far bases. One load there sells for 47,000 to 280,000. Capping after the multiplier would leave 300 cubes, which is nothing by then. From reading, not from a run.

**walk_planets** now fails on a doubled robot (PR 220). It ran and passed.

## Launch run and the two slow spots, 23 December 2026 (branch `team/slow-spots`)

**Planet 1 can be played from a new game to the ending, with nothing blocking it.** Five scripted players, real keys and clicks, no graphics card, no early film (`--no-intro`), planet seed 4471:

| Player | Build | Ending reached |
|---|---|---:|
| Follows the goals, 5 Continues | `ffae1da6c` | 126.2 min |
| No early tips, robots at most one a minute | `0ac4bfeb0` | 131.9 min |
| Forced quit eight times, then Continue | `ffae1da6c`, then `0ac4bfeb0` | 130.2 min |
| Launch run, follows the goals | `966cd5704` | 122.9 min |
| Launch run, no early tips | `966cd5704` | 128.2 min |

No script errors in any of them. Commands: `--fresh --orbit --no-intro --walk-opening --walk-opening-full --walk-opening-crew --full-run-log --clarity-log --time-scale=6`, then `--orbit --no-intro --full-run --ending-auto --full-run-reload=5,14 --clarity-log --time-scale=8` on the same save. Do not add another `--seed`: real players always get 4471.

**What was slow, and what changed**
1. **"Clean the west bank" without the early robot tips.** After two and a half minutes on a bank the card now offers the next robot the Bay can build without touching the bridge money, shows its clock, then leads back to the Bay. A player who hires only what the card asks for finished the bank at minute 42.5; without the change at 48.2. Same start save (minute 18), one run each.
2. **From the last base to 15% was only cleaning.** From 8% the card points once to this town's unwatched old TV, from 11.5% to its hidden keepsake. Each gives up after two and a half minutes. In the replay the TV was watched at 9.9% and the harmonica hint came at about 12.4%. The unlock stays at 15%. It adds something to do, it does not make the stretch shorter.
3. **"Fill the trash bin 3 times" counted a visit with one piece.** After the first unload only a load of three quarters of the chest counts. Small loads still pay.

**Left as it is**
- A full chest pays about 5 cubes while saving for the Baler. My player sees the same as the laptop tester, and it is what the data says. It needs 13 loads, about 75 seconds of perfect play; the tester at 8 to 13 frames a second needed over 5 minutes. A Baler at 60 cubes was tried: `test_verdance_departure` then failed, because the first two upgrades could both be bought at once and there was no choice left. The price stays 80.
- Flight worries from the bug hunt, checked by reading the code only: the price is flat, and the flight list opens only beside the rocket, over a kilometre from any other base, so the listed and charged price agree. The wait for a town to be built could only hang if the town were freed while building, and Lumi is parked 260 m away while towns are freed past 650 m.

**What still hurts, worst first**
1. Frame rate and loading on weak laptops, and the graphics hang on the 2019 Intel MacBooks (other threads).
2. The stretch from the last base to 15% is still over 20 minutes.
3. Saving for the Baler is slow for a real person on a slow computer.
4. After the ending the money levels off near 14 million after two idle hours, with little to spend it on.

**UNTESTED:** a player who makes bad purchases, one who presses everything at random, screen sizes, frame rate, feel, sound, and the shores of the far bases.

## Flights and the wreck, 23 December 2026 (branch `team/flight-cost`)

- **A rocket flight between bases now costs cubes (Lucas).** The price is `far_hub.flight` in `data/hub.json` (200) times the trade multiplier: 770 with two bases awake, 2,700 with three, 9,400 with four. The flight list shows it under each Fly button. A short wallet pays what it has and still flies. The first climb that ends in the crash is free. Trips to other planets are still free: the drive is what they cost. The fare is taken after the lift-off save, so a quit in the air loses nothing.
- **Pacing:** two replays from saves, one each. Minute 85 on: 15% clean at 126.7 (126.0 before). Minute 15 on: the fifth base woke at 93.3 (95.9 before). One run each, so differences of a few minutes are noise.
- **QA-009, the wreck could fly (Lucas).** Reproduced on `team/lead` c40a59145: Continue at Gantry Works after the crash, and the wreck flew to Garden Row and back. It was built that way, for supply trips. Now nothing flies it or opens the flight list until the Gantry Crane wakes: not E, the planet map, another planet or a saved game. The rocket's line says what repairs it.
- **The repair needs no flight:** from the crash save with 0 cubes and 0 Parts, a scripted player woke the crane after 6.2 game minutes at Gantry Works, with a Seedling as its robot. A first try stalled only because the script insisted on a dearer Scoopie.
- An older save with the wreck already parked at another base can still fly, so it can get back to the crane.

## Update, 23 December 2026 (cloud, `team/qa` 127b7a467, with `team/lead` 3115194cf merged)

- **Requests 8 and 11, the empty stretch: much better.** One new run from minute 15 on `127b7a467`: the west bank was done at 43.6, Juno offered the Depot at 50.3 and it was bought at 51.3. The gap is 8.1 minutes (43.2 to 51.3), down from 14.3. The next one, the walk to Garden Row, is 5.7 minutes.
- **Request 12, the unpaid outpost: a player can hit it (QA-007).** Fixed. That it is what happened in the lead's run is likely, not proven.
- **Request 13, money after the ending: fixed (QA-008).** See the table. The cleaning is the same, block for block.
- **Memory during idle play: not a leak.** With robots and base keepers frozen for 409 seconds, static memory rose 0.2 MB. It grows about 22 KB for each block cleaned, plus about 4 MB when a song plays for the first time. A fully clean planet should add very roughly 100 MB (estimate). Not measured: graphics memory, travel, menus. The largest part, `Garden._paving`, could be packed to save about 24 MB in this save if memory gets tight.
- **Request 14, a beat between base 6 and the ending: use the last vision TV.** It already stands in base 6's town (Tall Stack, slot 5 in `data/visions.json`, planned for minute 115). When 10% is reached, put it on the card with the beam: "Something is still switched on in Tall Stack". WREN's line follows the vision, then the card goes back to 13%. That splits 23 minutes of percent goals in the middle and needs no new art. Skip the card if the TV was already found.

| Idle from the finished save, 31 robots | Blocks clean | Cubes before the fix | Cubes after |
|---|---:|---:|---:|
| Start, minute 128.6 | 1,445 | 2.08 million | 2.08 million |
| Minute 155.2 | 2,816 | 19.45 million | 8.75 million |
| Minute 191.5 | 4,291 | 41.7 million (minute 192) | 12.70 million |

Full unit suite on `127b7a467`, after merging the lead's newest code: 3,906 tests, 3,904 passed, 0 failed, 2 retired. The idle runs are one each, before (`2b6534dc6`) and after the fix, on slightly different code.

## Summary, 22 December 2026, second pass (cloud run, no graphics card)

Planet 1 can be finished. Two scripted players used real keys and clicks from a new save to the ending and on into free play, with nobody stuck for good, on `5bf57d3b`.

| Player | Ending | Longest time with nothing bought or opened | Result |
|---|---|---|---|
| Follows every goal | 2 h 08 min | 13.9 min (42.6 to 56.6) | PASS |
| Ignores the Haul Bug for the first 38 minutes or so | 2 h 14 min | 13.1 min (50.8 to 63.9) | PASS |

- **Open blockers:** none found.
- **Cannot be judged here:** frame rate, feel, looks in motion, sound, controller feel. See "For the Mac" below.

**Top problems, worst first**
1. Minutes 43 to 57 are empty. Both players bought nothing between the west bank and Garden Row while holding up to 18,000 cubes and 1,500 Parts. `379fec1e` has Juno offer the Depot before the walk, but in a new run (minutes 15 to 69, `2b6534dc`) the offer held back: 8,512 cubes and 750 Parts at minute 51.7 against 7,500 and 70 for the Depot plus everything Garden Row will cost. The gap was 14.3 minutes (43.7 to 58.0). The reserve is too careful: home robots earned about 6,000 cubes during the walk, and Lumi arrived with 14,578. Counting that income, or reserving only the first Garden Row purchases, would let the offer show.
2. "Clean the west bank" stays on the card for 25 minutes, three times longer than any other goal. There is plenty to buy in it (about 10 upgrades every 5 minutes), but the goal itself does not change. A halfway beat at 25 blocks would help.
3. After base 6 cubes stop mattering. The goal follower reached 790,000 cubes with 184 Parts before shopping again, and free play starts with 1.8 million cubes and 63 Parts. Parts are the only real price by then.
4. From base 6 to the ending is 23 minutes of percent goals (10, 13, 15), about 8 minutes each, with no new place or machine.
5. After the ending the game plays itself. Left alone for 64 minutes with 31 robots, the finished save went from 1,445 to 4,324 of 8,725 blocks (17% to 50%) and from 2 to 42 million cubes with no key pressed. The Mk V drive (1.2 million cubes, 300 Parts) became affordable on its own. Good for an idle player, but it leaves little for Lumi to do.
6. Real speed on a weak laptop: see `docs/PLAYTEST_REPORT.md` on `team/playtest`.

**Improved since the first pass:** the west bank takes 25 minutes instead of stalling past 46, failed saves warn the player, a full planet no longer blocks a new base, quitting to the title is clean.

**Next step:** replay minutes 43 to 58 once the Depot offer is loosened, then a player who makes bad purchases and one who presses everything at random. Neither has been run.

## What was run

| Check | Build | Result |
|---|---|---|
| Unit tests of the changed areas after merging the lead's speed work, 6 files | `9caf2b6a` | 167 passed, 0 failed. The full suite was not run again on this build |
| All unit tests, 351 files, three parts at once (`addons/gut/gut_cmdln.gd -gtest=...`) | `2b6534dc` | 3,783 tests: 3,781 passed, 0 failed, 2 retired |
| Full run, follows goals: `--walk-opening --walk-opening-full --walk-opening-crew --walk-opening-assist --walk-opening-early-haul --intro --time-scale=6`, then `--full-run --ending-auto --full-run-reload=5,10,14 --time-scale=8` | `5bf57d3b` | 1 run. The opening part exits 1 on a check that expected the old ten blocks. The rest passes, with quit and Continue at 5, 10, 14% and in free play |
| Full run, ignores the Haul Bug, same second command | `5bf57d3b` | 1 run, passes. Four of its five slips are the script looking for a Haul Bug upgrade before it owned one |
| `tools/check_exit.sh`, start-to-finish walks | `5bf57d3b` | 35 walks: 27 passed, 8 failed. Five failed on QA-005 (`walk_home`, `beam_audit`, `walk_radio`, `walk_treasures`, `walk_planets`); `walk_home` also expected the old ten hexes and 100 blocks. Three were the checks themselves on a busy machine: `old_planting` quit before its save was written, `walk_travel_all` waited in real time, `walk_pad` is under request 9 below |
| The eight that failed, again after the fixes | `2b6534dc`, `9caf2b6a` | All pass: `walk_home`, `beam_audit`, `walk_radio`, `walk_treasures` and `old_planting` on `2b6534dc`; `walk_pad`, `walk_planets` and `walk_travel_all` on `9caf2b6a` |
| One hour of game time left idle from the finished save, 8x | `2b6534dc` | No script errors, robots keep working. Memory 1,893 MB after 8 minutes, 1,975 MB after 63: a slow climb of about 1.5 MB a minute, not yet known if it stops. One run |

Seed 4471 (the one every player gets), headless, 4 processor cores. Times are game minutes. The script knows where to go, so a new player will be slower.

## Bugs

| ID | Severity | Steps | Expected | Actual | Evidence | Status |
|---|---|---|---|---|---|---|
| QA-001 | Blocker, late in Planet 1, only with a very large crew | Fill Verdance to 98 robots (the Bot Fabricator does it alone), then land at a base that is still asleep and reach the step "Build a robot at the Bot Bay" | The base gets its first robot and can be woken | The Bay says "No room for more robots." A base needs one local robot before it wakes, the Crew page can only send robots to a base that is awake, and robots cannot be removed, so the base stays asleep for good | `test_bot_fabricator.gd` `test_full_planet_still_lets_a_new_base_hire_its_first_robot` fails before the fix, passes after. Found by reading the code, then reproduced in the test, not in a played save | Fixed on `team/qa` |
| QA-002 | Major | Play with a full disk, or with the save file held by another program | The player hears about it | Every save fails without a word. The last good save stays, everything after it is lost on quit | `test_save_damage.gd` `test_a_failed_save_tells_the_player_and_keeps_the_last_one` | Fixed on `team/qa`: a warning at once, then every five minutes, in all languages |
| QA-003 | Major (pacing) | New game, follow the goals | Something new to do or buy every few minutes | "Clean the west bank" needs 100 blocks before the bridge can be repaired. The scripted player got the card at minute 17.6 and had 57 of 100 at minute 46, with 5,900 cubes and 1,180 Parts and nothing asking for them. `tools/verdance_pace.py` assumes 16 blocks, so its "no wait over six minutes" was not about the real game | autoplay, 8x, seed 4471, `c57056c3`, one run, stopped at minute 46 | Fixed by the lead in `c36cf5cc`: 50 blocks. West bank done at 43.5 and 51.3 minutes in two full runs |
| QA-004 | Minor | Pause, Quit to title while saving fails | A warning before the game leaves | `ui/pause_menu.gd` `_quit_to_title` ignores a failed save and leaves. The QA-002 warning goes away with the scene | Read in the code, UNTESTED in play | Fixed by the lead in `5bf57d3b`: the game stays open and offers to leave without saving. UNTESTED in play |
| QA-005 | Minor | Play, then Quit to title | No errors | For the frames between leaving the world and freeing it, the input lock asked a world outside the tree about open screens: 42 script errors in the home walk. The player sees nothing | `walk_home`, `beam_audit`, `walk_radio`, `walk_treasures` on `5bf57d3b`; `test_screen_input.gd` `test_a_world_on_its_way_out_answers_without_an_error` fails before the fix, passes after | Fixed on `team/qa` |
| QA-007 | Major | Clear a ruined outpost's block so bales lie by its sign, have the money, press E at the sign | The outpost is repaired | E picks the bale up, puts it down, picks it up again. Nothing is paid, and for a third of a second the screen still offers the repair | Reproduced in the real game scene with real key presses; `test_interact_priority.gd` `test_a_bale_does_not_take_e_from_a_payable_outpost_repair` fails before the fix, passes after | Fixed on `team/qa`. Paid upgrades of a repaired outpost still lose E to a bale: open, minor |
| QA-008 | Major | Finish Planet 1 and leave the game running | Robots clean on, money stays meaningful | 2 to 42 million cubes in 64 idle minutes. Every bale is multiplied by about 164 once six bases are awake (3.5 for each base) and nothing is left to buy | Idle runs above, `test_after_ending_pay.gd` | Fixed on `team/qa`: after the ending, crew sales and away pay count in full up to 3 million cubes and less above it. Spending brings full pay back. Before the ending, on other planets and for Lumi's own sales nothing changes. Numbers in `data/currencies.json` `after_ending` |
| QA-006 | Minor | Stand at the Bot Bay with a bale lying next to it | "Open the Bot Bay" | Once in two full runs the prompt was "pick up bale" instead, so E took the bale. | Full run, minute 47.1, one SLIP | Open, low priority |

## Answers to docs/QA_REQUESTS.md

- **1, test suite:** see the table above. Run in the cloud, not on the Mac.
- **3, planting and watering robots:** both players built and used them and the ending counted about 64,000 plants. A tended hex pays only 8 cubes (read in the code), so they are bought for looks, not income. Whether the land visibly changes: UNTESTED.
- **4, first helper bot:** minute 8.7 and 9.2 in the two runs. Second one at 12.4, Haul Bug at 14.8. A person will be slower.
- **8, new pacing:** yes, minutes 43 to 57 feel empty on paper. See problem 1.
- **9, the flaky opening walk:** `walk_opening` passed once here on `5bf57d3b`. On `c57056c3` the outlined hex did move after Continue (99759 at 12% to 25024 at 22%), so a player can see that. The first hex did stick at 94% once, in `walk_pad`: the script kept pushing into the notch between two bales. The way back was open, so a player steps out. The script planned its way round as if bales were not there; it now goes round them. `walk_pad` passed after the change, one run.
- **2, 5, 6, 7, 10:** UNTESTED.

## For the Mac

Frame rate in the start yard, beside a big pile and with 30 robots. Loading on the second start. Whether the walk to Garden Row (5 minutes) is pleasant. Whether planting and watering visibly change the land. Whether the cleaning sounds tire after ten minutes. Controller only, title to second base.
