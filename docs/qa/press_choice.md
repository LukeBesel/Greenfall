# From hand pressing to an automatic scoop

The first press should feel worth learning. Later the player can spend that time choosing a block, tracking a crew or finishing a request. [Moon Sweepers](https://store.steampowered.com/app/5335510/Moon_Sweepers/) ties larger loads and faster tools to deliveries. [Its player reviews](https://steamcommunity.com/app/5335510/reviews/) also describe stretches where automation leaves little for a player to do. Greenfall tests for both outcomes. The opening asks the player to act, then the crew helps earn a choice about how to work.

## First press

These checks used separate fresh saves on Verdance. The scripted player skipped the intro, took Chest Size first, used the normal controls at 1× and waited 220 ms after noticing a visible cue. These are fast input checks. The [human pace estimate](../archive/PACING_2026-12-13.md#estimated-active-minutes-to-leave-verdance) includes learning and exploring.

| Check | Sales to Juno | Juno | First hire | Perfect / presses | Cues answered in band |
| --- | ---: | ---: | ---: | ---: | ---: |
| [Controller 22](verdance_opening.md#live-check-after-the-change) | 8 | 3.4 min | 5.0 min | 20 / 21 | 16 / 16 |
| Keyboard and mouse, OpenGL, 1440 × 810 before timing fix | 9 | 3.6 min | 5.2 min | 18 / 22 | 16 / 17 |
| Keyboard and mouse, headless, 30 frames per game second | 9 | 3.8 min | 5.6 min | 22 / 24 | 21 / 21 |

Nine loads paid for the press. The card then read “Sell 3 bales” and named the current binding. The keyboard runs got three Perfect bales, the one-time 40-cube goal payment on sale three and no overfill penalty. Holding through a check can still overfill the chest.

### Radio handoff

![The mouse button and check share the interaction line during Juno’s call](../progress/verdance_press_radio.png)

In this staged 1280 × 720 Godot check, a copy of a first-crew save started beside the Bot Bay. Lumi held a 94% load and Juno spoke. The station held the interaction line for 1.3 seconds, then Dig held it for 0.2 seconds. The timed key used none of its second during either action. The shot shows the key after the line cleared. The dock stayed hidden. A held scoop still needs at least 400 ms to the next pickup for a new offer. The shot also uses the softer sun filter tested on the same OpenGL Low view. The lamp shadow on the paving lost its sawtooth edge with the original single pass and 2048 atlas. Software rendering cannot establish frame rate on a handheld.

A save immediately after the third sale could fall between payment and the next objective check. The first live check on Continue now credits the earned Perfect bonus and shows the +40 even while the card fades in. A second Continue, an ordinary third sale and a previously paid Perfect award no duplicate bonus. The focused Godot run passed 250 tests across 15 suites.

![First clean with the earned payment in the upper right and both wallet marks visible](../progress/verdance_first_payment.png)

A fresh controller walk skipped the intro, bought Chest Size first and responded 320 ms after each offer. The OpenGL High viewport ran at native 1280 × 720. The software renderer drew three selected moments during a 1× fixed-step walk at 30 ticks per game second. All 22 presses earned Perfect. The three-sale handoff awarded the extra 40 once. The guide matched the task on 12 checks. Juno came online at 3.6 game minutes and the first Scoopie at 5.3. The capture shows the first street payment 0.53 game seconds after clearing the block. The +122 counts whole cubes added to the spendable balance including the fraction Lumi had already earned. This walk measures a practiced script with no time spent reading.

The earlier frame at the first CD showed WREN talking while the card gave a keyboard shortcut to a controller player. The card now waits until speech ends. It points to Radio or Juno settings in Pause for controller players. Tests cover changing devices while the card waits, plus the next line of dialogue. The updated sequence still needs a fresh controller capture.

### Response window

A second windowed replay reproduced the miss at 402.81 game seconds on its test clock. As the radio faded the prompt appeared at 99.04% full with only 167 ms to the next pickup. After a 220 ms reaction the load was 106.21% full. For one frame the button and check were still visible.

The key needs 400 ms of lead time for a new offer while scooping with room left. The check still marks a valid load. A running countdown stays visible and releasing the scoop stops the timer. A fresh reservation over the limit removes the check immediately. The normal 550 ms window and the actual grading rule are unchanged.

The next 1440 × 810 windowed input run used the OpenGL viewport and live UI state with continuous drawing disabled on the software renderer. It reached Juno after nine sales at 3.9 minutes and the first hire at 5.6. Of 23 bales, 21 earned Perfect, including all 19 responses at 220 ms. Two went over capacity without reaching the red penalty. The route and loads can vary between runs. The original 167 ms case is also covered directly in `tests/test_bale_handoff.gd`.

Two fresh controller runs at 320 ms took the same route, one headless and one with a High 1440 × 810 viewport at native scale. The windowed run drew three selected frames and advanced the remainder at 30 fixed ticks per second with continuous rendering disabled. In both runs, all 18 responses hit. Out of 22 bales, 19 earned Perfect and three went over capacity without a red penalty. Juno came online at 3.6 game minutes and Scoopie joined at 5.3. These are scripted input timings. They measure the response window, not hardware frame rate or the time a new player will take to learn the route.

A later controller run exposed three offers with 317 ms left while the player was still holding Scoop. That was long enough to show the key under the earlier 300 ms rule. A 320 ms response landed at 103.2%, 104.5% and 105.4% of capacity. The 400 ms rule leaves two additional input frames at 30 Hz. An already visible key keeps counting down and a player who releases Scoop can still press at any valid fill. The pickup interval, live load and 550 ms Perfect window stay unchanged.

The next 30 Hz controller walk at 320 ms answered all 15 offers with Perfect. Of 21 bales total, 17 were Perfect and four went over full. The first Scoopie left the Bay at 5.3 game minutes. This was a scripted route through one opening.

Pilot 29a exposed a second case after a turn between pickups. When Scoop was released at 90.78%, the offer had no deadline. Immediately pressing Scoop again changed the reservation to 98.29%. The new bite inherited the first offer with 317 ms left. At 320 ms the load had gone to 105.46%. A continuing offer now belongs to one reserved total. Landing a piece keeps the same total. Taking another piece starts a fresh check against the time left. Releasing Scoop still lets Lumi press at 98.29%.

The next fresh headless controller run answered all 15 cues in time, including after a release. Of 21 loads, 18 were Perfect, three were over full and none lost value. A separate Continue used a copy of Pilot 29a with the Bot Bay built and all 14 unsold bales still on the ground. At the workbench the shared A button would interact when the scripted pilot meant to hop. The walker now uses the same test for nearby prompts as Lumi before choosing a sidestep. The original save stayed unchanged. The copy reached the Bay, hired Scoopie and handed control back at the three-block job.

![Juno guides Lumi through the first cleanup while Sunbaked plays](../progress/first_sweep.png)

Pilot 30a drew this frame 1.43 game seconds after Juno pointed across the bench. Play continued while “Sunbaked” played. The radio replaced the XP gauge and the bench prompt cleared as Lumi worked. One lamp post crossed the sightline at the bin earlier in the route. This run used the normal follow camera, High at 1440 × 810 and a 320 ms controller response. It reached Juno at 3.4 minutes and the first hire at 5.2. It answered 15 of 15 cues in band, earned 18 Perfect bales out of 21 and matched card and guide on 11 checks. The OpenGL software renderer drew three frames on demand during the fixed-rate walk. There is no frame-rate measurement here.

The Linux release pack from `b365f925` ran the same controller route on another empty profile. It reported 15 of 15 cues answered in band, 17 Perfect and four overfull loads, nine bales sold and a first hire at 5.1 game minutes. This checks the release data and simulated controls. It does not measure how long a new player needs.

Use `--walk-opening --walk-opening-direct --walk-opening-rhythm --time-scale=1` in a separate fresh game, with `--walk-opening-pad` for controller input. The response defaults to 220 ms. Set `--walk-opening-reaction-ms=320` to check a slower input against the same rules. The walk fails on any missed response and logs the gauge, real fill including flight, pending volume, next pickup and ejected load.

## At Stack Works

The [older route](../archive/PACING_2026-12-13.md#normal-speed-input-walk--december-1112-central) needed 405 presses from the last wake to the launch threshold. To test the alternative, the 1× continuation started on a copy of the independent 218 route at 612 of 8,726 blocks, 1,760,806 cubes and 2,965 Parts. The earlier section of that route ran at 4×. Lumi had Chest Size VI, the Baler, Salvage Logic and Scoop Beam.

| Workbench selection | Cubes paid | Parts paid | Base research time |
| --- | ---: | ---: | ---: |
| Wide Beam | 600 | 0 | 60 s |
| Field Notebook | 250 | 0 | 30 s |
| Conveyor Belts | 3,000 | 0 | 180 s |
| Auto-Baler | 4,500 | 0 | 240 s |
| Request Board | 8,000 | 150 | Immediate |

The card kept the hex as the cleanup target. Interacting at the local workbench opened each matching tab and selected the purchase. Lumi paid the displayed prices through the buttons while the crew kept working. The launch reserve stayed intact after every checkout. One project started and three queued.

The first board drew a shared press job, a clean-block job and a Perfect job. The clean-block job finished after 14.6 game seconds on the ground. The shared counter reached 8/54, including Lumi’s single bale. A single click collected the clean-block Parts, put the slot on cooldown and saved 1,915,879 cubes and 3,011 Parts. The next shared count was 10/54 when the radio cleared.

### Once the plans are ready

The four projects ran in the background. Over the remaining 434.3 game seconds Lumi made 78 bales. The crew at Stack Works and Lumi went from 28 to 50 clean local blocks. The longest interval between local clears was 48.3 seconds. Lumi cashed in three completed jobs at the bench, including a Perfect request. The next recommendation was “Fit Auto Bale at the bench. Hold LMB to keep going.”

We copied that checkpoint at 7,533.5 game seconds. One player bought the portable kit for 2,500 cubes. The second resumed without buying it. Both used the same scripted survey at 1×, returning to the next highlighted piece after each load. Loads pressed by hand include a two-second wait after the tap. This checks the choice offered to a player. It does not measure the fastest possible hand pressing.

| Mode | Game seconds | Items scooped | Bales | Perfect bales | Longest local gap | Blocks, all bases |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Hand | 60.6 | 328 | 8 | 2 | 26.0 s | 22 |
| Automatic | 60.8 | 497 | 13 | 0 | 25.4 s | 24 |

All thirteen automatic loads earned ordinary value. Both saves retained the full launch budget. The automatic minute had more pickups and fewer Perfect bonuses. Travel, the bench visit and crew timing can change which blocks clear, so the difference of two planetary blocks is not a forecast of time saved to orbit.

### Three minutes with the same crew

We continued four copies of the earned pre-install save at Stack Works. All began on the same 797 of 8,726 eligible blocks, with 51 cleared locally and three robots on that shift. We used a headless walk at 30 fixed frames per second and 120 physics ticks per second at normal game speed. The control left Lumi parked in play at the bench. Its robots could work normally. The other three walks used the usual cleanup route and target selection. The Auto Bale player paid 2,500 cubes before the sample started.

| Work | Game seconds | Lumi pickups | Lumi bales | Perfect | Bale value | Crew bales | Local blocks | All qualifying blocks | Parts gained |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Crew only | 180.0 | 0 | 0 | 0 | 0 | 58 | 7 | 63 | 234 |
| Hand press on full loads | 180.7 | 1,137 | 29 | 8 | 1,095.5 | 58 | 10 | 66 | 399 |
| Timed hand press | 181.1 | 1,129 | 31 | 29 | 1,423.5 | 58 | 10 | 66 | 671 |
| Automatic | 180.0 | 1,490 | 37 | 0 | 1,276.6 | 59 | 11 | 68 | 492 |

Auto Bale picked up 32% more pieces than the timed press. Its longest pause between local clears was 28.2 seconds, compared with 31.6 seconds for the timed press and 30.8 seconds for a hand press on full loads. The player responding to the cue earned Perfect on all 29 responses, plus two overfull bales without a penalty. Those 31 bales had 11.5% more total face value than the 37 automatic ones. Bale value is the sum for Lumi at ejection, before hauling, depot multipliers or payment. The crew runs all staffed yards. The Parts column includes incidental finds. A local clear counts toward the planet only when it meets the usual survey rules.

An earlier trial released Scoop on the cue, walked toward another item and held Scoop again before pressing while pieces were in flight. The corrected walker sends the press as soon as it releases Scoop and waits for ejection before continuing. No game timing changed for this experiment. The source profile and slot matched their original checksums after the four runs.

Repeat with separate copies of the same pre-install save, changing only `--walk-opening-requests` between `crew`, `manual` and `press`, and add `--walk-opening-sample=180` to the command below. For timed presses use `manual` with `--walk-opening-rhythm --walk-opening-reaction-ms=320`. The live walk finishes the current scoop or timed press before stopping. That is why it can run slightly beyond three minutes. The control checks for crew work and zero manual pickups. All four verify that the drive is still funded.

### Returning to hand pressing

The same fitted save reached Upgrades, Lumi and Auto Bale, clicked “Press by hand” and closed the bench with Tab. After a process restart, the panel remembered the choice. The D-pad reached Auto Bale, A restored automation and Y returned control to Lumi. The saved kit stayed at level one and neither action counted as buying an upgrade. The [campaign test](../../tests/test_climate_upgrades.gd) also checks that a visit to Ochre keeps the setting. The [hatch test](../../tests/test_bale_handoff.gd) switches modes around an already committed full load and gets exactly one bale.

## Repeat on an isolated profile

Use an earned copy with the six main stations awake, Mk III bench, an unclaimed Mk V drive and the above prerequisites. The commands write checkpoints into the selected QA profile. Keep the original separate.

```sh
godot --headless --fixed-fps 30 --path . -- --orbit --no-intro --no-steam --walk-opening --walk-opening-full --walk-opening-requests --time-scale=1 --save-dir=qa_board
```

Run the same command with `--walk-opening-requests=press` to continue through the research queue, claims, kit purchase and first minute. The walk writes a separate checkpoint before fitting the kit. Copy the profile at the “checkpoint plans” line and run that copy with `--walk-opening-requests=manual` for the control. Use a separate save directory for each run.

To test the switch, open the fitted copy with `--walk-opening-requests=hand`. Restart on a copy of its result with `--walk-opening-requests=auto --walk-opening-pad`. Both runs read the saved profile to confirm the result.

The [request walk](../../tools/walk_opening_requests.gd) checks the selected row, actual spend, launch reserve, claim and save. The [budget tests](../../tests/test_launch_jobs.gd) also exercise a full research queue, exactly enough for the press, a one-unit shortage, an already fitted kit and the final 2% when the guide stops suggesting new purchases.
