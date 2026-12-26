# Landing with an empty yard

G168 · Campaign, first visit, seconds 0–300 · Source at `20c122b26`

The biggest gap is between the **first full chest** and the **first bale burned**. On Verdance the checklist teaches a loose dump. On the other four worlds a carried Baler can already have closed that option, the first card asks for three clean hexes, and the new bin can still tell Lumi to walk up with loose trash. WREN cannot help until the player builds a tower. A useful first change would be to correct that one existing bin prompt on all four worlds.

## How to read the clocks

* Start the stopwatch when Lumi can move. On a flight this is the step off the rocket (`HubHop.hopped`). On Verdance it is the handoff after the crash. Loading, the approach and time spent reading menus are outside this comparison. Pauses, open screens and subtitle queues affect different clocks in the game.
* Times tied to buttons are a **worked route**, in seconds, to compare the same actions on different planets. They are neither a speed target nor a recording. Normal English text, guide on, no other dialogue, no Heirloom kit, no return visit. Assume a carried Baler and a repaired Juno on planets 2–5. Times tied to a game event below are measured from that event, even if it occurs much later or never.
* A player arriving from another world keeps portable Lumi upgrades, locker progress and research. Arrival research unlocks tiers strictly below 3, 3, 4 and 5 respectively. A grant does not count as completing a new local project. The ordinary yard starts without local money, Parts, robots, a bin, bench or signal tower. No crew level comes over. The separate Heirloom start kit and an established save can change this. The old checklist and crash briefing are already dismissed.
* Source follows `systems/cradle_mode.gd:785–823`, `systems/homeward.gd:1014–1049`, `systems/research.gd` (`grant`), `ui/bench_tiers.gd` (`legacy_tier`) and `planet/sites/hub_hop.gd:431–465`. The empty-wallet harness in `tools/whole_game.gd` can repair the bench directly. It cannot tell us when a person notices a bare building spot.

## The common clock on planets 2–5

| Second | What is on screen or audible | What Lumi can do |
| --- | --- | --- |
| Before 0 | The loader waits for the floor. The approach can be skipped. | Leave this variable wait out of the five minutes. |
| 0–1.75 | A base and planet title takes the upper corner. The card starts on three hexes. On a watched arrival the canopy and step down take 0.30 + 1.45 s if left alone. | Walk to interrupt the climb. There is no need to wait for the title, memo or radio. |
| 1.75–5.40 | The banner fades in for 0.50, holds 4.00, fades out for 0.90. Its hush lasts about 4.95 from its start. No WREN. | Follow the marker or find either free building spot. The title gives the world type and modifiers. It does not give a first shopping list. |
| 5.40–12 | Once the bar is available, a found Juno can offer the local cue below. | In this example build the trash bin at 12. The bin and scale stand immediately. |
| 12–26 | At **14**, if no loose dump has registered, the normal build can send “Trash bin built. Walk up to it to empty your chest.” | With the Baler, press a load and take the bale to the scale. Walking up with a loose load instead can get “The bin only takes bales now. Press [%s] to make one for the scale.” The game fills in the binding. |
| 26–28.60 | Build the free bench. This is a real 2.60 s input hold, followed by “Workbench built! Press %s at it to buy upgrades.” | Use the bench when it finishes. The bin and bench can also be built in the other order. |
| 28.60–75 | Sample clean finishes at 45, 60 and 75. Pickups, the timed press, the scale and the marker can occupy all this time. | Each clear advances the first card. After even one ordinary clear there is enough for a tower if the money is still there. A player who struggles to finish a hex can burn a bale instead. |
| 75–90 | The next card points to the signal tower under Base. In this trace, buy it and close the bench at 90. | First signal costs 50. A player who already installed it need not buy twice. Until it stands, every later radio time below can slide past 300. |
| 90–125 | The welcome competes with story lines. Press and burn bales whenever possible. | Bales already burned can count toward the next target. A completed step's queued explanation may disappear. |
| 125–195 | Optional example only, if 180 money and **35 Parts** are in hand at 125. Build the Bot Bay and place a Scoopie order at 135. | Keep clearing. At 195, after 60 active assembly seconds, the ready notice can name the bay. Loading, launch and queueing can move this later. |
| 195–300 | On that branch collect at the ordering bay, say at 200. A ready robot still needs releasing. | If short on Parts, continue by hand. See the planet rows below for what actually advances the story. |

**Why the two prices feel different.** For an ordinary first hand clean of volume V the field pays 20 + 0.25V, and the notes at data gain 1 pay another 10 × 10. These two payments are separate from the bale rate. Three such clears give at least 360 before spending. Less 50 and 180 leaves at least 130. At the first base the fixed hand reward is only one Part per new hex. Three fixed Parts leave **32** to find for the Bay via more clears and salvage. The Bay also needs a tower and one clear. Its first purchase grants 150 and 55 Parts plus Salvage Logic. That covers one 150 / 30 Scoopie. It cannot finance every specialist. All three steps in this example are earned locally.

Source for these rows includes `ui/world_banner.gd`, `planet/sites/hub_purpose.gd:1161–1226`, `data/planets.json` (hop defaults), `systems/camp/camp.gd:261–305,506–524`, `core/pace.gd` (`dump_allowed`), `Depot` (bin refusal), `data/patch.json`, `scenes/slice_orbit.gd:541–562`, `systems/research.gd:682–690,734–742`, `systems/hex_salvage.gd`, `data/planet.json`, `data/signal_tower.json`, `data/workbench.json`, `data/robots.json` and `robots/sphere/sphere_fleet.gd:154–241`.

## When a voice can actually get through

The first Codex memo is a notice for later reading. Ochre records it on touchdown. The other three schedule it **6 s from setup**, then wait for loading and any flight, adding 1.75 s if they waited on the hop and see a climb. It may therefore reach the title window. If the radio is already live it can wait for a line. WREN's welcome remains due until the tower works. There is no Verdance wake line or first-robot speech on these four worlds.

Juno checks every 0.35 s. An ordinary topic needs three eligible checks (1.05 s of stability credit), a free bar, a found companion, guides enabled, the card revealed and no open screen, checklist, WREN backlog or card hold. There is an 11 s gap after a cue. A full load or a heavy piece can change the subject. Treat the Juno quotes below as candidates, never simultaneous instructions. Requested directions in `ways` do not automatically join this queue.

Let **W** be the first visible WREN welcome, here modelled at 90.000. Shift the whole row if the bench stays open, the bar is busy or the tower moves. For each English chunk of n characters allow max(2.5, 1.2 + 0.055n, n/15) + 1.05 seconds with normal text speed. Add 0.60 between WREN lines, with at least 8 s between paced starts on return. The ordinary budget is three starts per 32 visible bar seconds. Warnings have an extra slot. Hush, competing lines, translation and longer holds can move these **estimates** later.

| World | First message at W | Further starts from W | Example starts in seconds |
| --- | --- | --- | --- |
| Ochre | Two suns, a garden and the pad back to Verdance | None in this welcome | 90 |
| Tidewell | The seed, the old radio and the gardeners | +10.435 rate | 90, 100.435 |
| Rime | The sound of a lake | +10.105 rocket fuel, +18.105 rate | 90, 100.105, 108.105 |
| Anvil | One office light still on | +8.000 rate | 90, 98 |

The rate line is already in `StoryArc.arrive_lines` at this revision. “Scrap is worth less here, Lumi, so your bales start at 30% of the usual price before bonuses.” That means a **starting** factor. With planet modifiers alone, personal bale factors relative to the same base are 1.30 on Ochre, 0.30 on Tidewell, 0.33 on Rime and 0.396 on Anvil. This line may arrive **after** the first bale burns. Rime uses all three starts even before an objective line is due.

Card changes are polled at 0.25 s with a 1.5 s hold after completion. At 50 unchanged eligible seconds (30 on Strong) a nudge can open the hint. Progress resets the delay. A lost-player cue takes 300 qualifying seconds (180 on Strong). Coming 3 m closer can restart that clock, and standing idle beyond 20 s stops adding time. Do not count on a rescue at second 300. A previous museum prompt also needs signal, step progress and 60 quiet seconds. Planet news waits at least 300. Optional chatter, weather, the player's request for directions and one-off finds are outside the scheduled starts.

See `systems/homeward_director.gd:705–719,756–820`, `systems/story_arc.gd:315–324`, `tests/test_own_bale_words.gd`, `story/wren.gd:238–254,354–454`, `ui/subtitles.gd:217–274,473–478`, `systems/glim/glim_guide.gd:6–93,704–726`, `story/objectives.gd` (`complete`, `_narrate`, `NUDGE_S`, `LOST_S`), `systems/museum_guide.gd` and `story/planet_news.gd`. World rows below use the `planet.json`, `route.json`, `chapters.json` and `story.json` files in each `data/planets/<id>/` folder, with memo titles from `data/homeward.json`.

## Verdance · the comparison

On a separate film clock, the English Normal shot schedule puts WREN at about 8.40 (a green place), 14.86 (sleepers), 25.06 (the garden), 35.62 (meteors), 49.16 (the tray), 54.76 (let go), 60.96 (engines) and 66.38 (signal breaks). At 99.98 WREN asks Lumi to uncover seeds, then at 106.69 to fix the bench and earn cubes at the bin for a tower. The calculated reel is about **122.26 s** before handoff. Loading, skipping and text speed change the wall clock. A five-minute watch from film start can therefore include only about 178 s of play.

| Second of play | Words, work and quiet |
| --- | --- |
| 0–1.60 | Watched handoff gives control, then the guide card at about +1 and marks from +1.2 during the HUD fade. Skip uses the cut and can replay the missing brief. |
| 1.60–15 | The checklist leads to a broken workbench. In this example interact at 10 and finish the repair at 12.60. The receipt sends Lumi to earn cubes at the bin. |
| 15–45 | Pick up trash, holding or toggling according to settings. Eight pickups or a full chest advance the step. Build the bin on its spot, then walk up for a first loose dump. |
| 45–90 | Buy an upgrade. The first loose dump counts even if small and can cover a shortfall for the 35-cube Chest Size. Later dumps need at least 75% fill to count toward three. Earnings alone can look like missed progress. |
| 90–195 | Bigger chest, Baler for 80, then three bales at the scale. Early purchases can skip satisfied steps. Until the tower, the radio silence follows the broken signal. |
| 195–300 | If the player reaches the 50-cube tower, WREN wakes and can explain the Cradle and Garden Row's spare lift coil. Once the tower unlocks Repair Juno, the job costs 80 and 25 Parts. Otherwise the player is still earning, pressing or finding the next station. |

**Three proposals**

1. At handoff after a skip, check that the missing sentence about the bin survives opening the bench straight away.
2. Put the 75% rule on the three-load card after the first dump. Show it when a partial load paid without advancing the count.
3. At the Baler purchase swap the bin instruction to the bound press action and the scale. Use that same instruction when an experienced Lumi builds a bin on another world.

See `story/intro.gd:414–442,482–509,3177–3246`, `story/tutorial.gd:9–15,160–180`, `core/pace.gd:366–385`, `data/objectives.json`, `data/upgrades.json`, `data/camp.json` and `systems/glim/glim_director.gd:592–597`.

## Ochre · Old Haul Depot

| Second | Words, work and quiet |
| --- | --- |
| 0–5.40 | The closure memo at touchdown is “Site closure notice, Ochre Open Pit 1”. The card wants three clean hexes at the old depot. |
| 5.40–28.60 | With the travelling Baler and an ordinary hex target Juno explains that the tools came along and bales pay 30% more Glass. Otherwise he can say “Three hexes, Lumi. Let's see where those tracks go.” A Lift Strength target changes the tip. Put up the scale and bench. |
| 28.60–75 | Clear the marked ground. An overweight last piece can hold the counter still. Earn Glass from other loads, check the bench's Lift Strength row and come back. Continuous full-sun boost outside shelter can warn at 32.24 s of exposure and cut boost at 52 s without cooling gear. |
| 75–90 | “WREN can't hear us yet. The tower is in the workbench, under Base.” Building it buys contact. The first clear can already have covered it. |
| 90–125 | “Two suns over Ochre. Enough light for a garden. You can fly back to Verdance from this pad.” On `ochre_sam_1` WREN can mention the name still on a lunch tin. |
| 125–300 | Clean the marked treasure hex near the depot, then interact at the glint. One local find advances the counter. The next route is the Fallen Wheel, then Sam's second thing and the Bay. There is no need to watch an assembly at the first depot to find the tin. |

**Three proposals**

1. After building the bin with a Baler, replace the loose-load toast with the bound press action and scale destination. Keep the loose version available without a Baler.
2. If a heavy piece blocks the first marker and Lift is unaffordable, show the Glass still needed alongside the existing Lift tip. Keep pointing to work the player can do.
3. When the first marked treasure hex clears, keep the interact symbol on the glint until collection. Test leaving to buy the tower and returning to an already clear hex.

## Tidewell · Saltpan Landing

| Second | Words, work and quiet |
| --- | --- |
| 0–5.40 | “Dredging schedule, final revision” can go to the Codex. The harbour radio in the story is distinct from a working signal tower. |
| 5.40–28.60 | “Clear a little ground by the pad, Lumi. Then we listen.” Use the free spots. A first bale can pay the reduced rate before anyone explains it. |
| 28.60–75 | Three local clears around the landing pad. Work reachable edges. Tidewell does not require the player to commission a boat just to build the home tower. |
| 75–90 | “This radio only plays the harbour's old call. A tower would let WREN through.” The tower costs 50 Salt. |
| 90–125 | At 90 WREN remembers a seed kept safe for 300 years and mentions a message from the gardeners. At about 100.44 the rate follows. If `tw_salt` still stands, WREN can explain that the islanders paid in Salt. Burn three bales, counting any credited early ones. |
| 125–300 | `tw_dredger` starts the underwater chapter. “Most of the trash here is under the water, Lumi.” Juno can explain that a Dredger leaves bales on shore. The first Dredger costs **1,100 Salt and 80 Parts**, beyond the Bay grant by 950 / 25 if starting with only the grant. A Scoopie cannot satisfy this card. Keep clearing and burning bales on shore during the 60 s build. After release the route asks for a keepsake, then North Quay. |

**Three proposals**

1. Put the base rate on the first scale estimate before Lumi burns the bale. Keep the radio's memory of the gardeners intact.
2. On the Dredger card, while the Bay is missing show its own two costs and requirements. After purchase switch to the Dredger shortfall. Avoid encouraging a second purchase to discover the real cost.
3. Replace the build hint for an ordered Dredger with the collection bay and time remaining. Once ready, point back to that bay before asking about the keepsake.

## Rime · Drill Camp

| Second | Words, work and quiet |
| --- | --- |
| 0–5.40 | “Core tap report, Rime” can go to the Codex. No first-landing grant of Ice or a Heater. |
| 5.40–28.60 | “Clear three hexes, Lumi. Is that steam coming out of the snow?” Build close to the camp. Shelter helps immediately. |
| 28.60–75 | Work the three markers. Outside, an unprotected player standing idle can reach the cold warning after 31 s in a dark whiteout or about 70.45 s at clear noon. Working or boosting can warm the motors. |
| 75–90 | “My radio only hears wind. A signal tower would reach WREN.” Pay 50 Ice and close the bench. |
| 90–125 | At 90 WREN wants Lumi to hear a lake. WREN explains rocket fuel at 100.11 and the starting bale rate at 108.11. The miners' Ice explanation for `rime_ice` can be pushed beyond 122 by the ordinary pacing window. The scale already works. |
| 125–300 | **Forty** credited bales are required. If three are in at 125, finishing by 300 would take 37 in 175 s, about one every 4.73 s. A quiet card here can mean repeated trips for the whole remaining window. The next card asks for a Heater (first base price 1,200 Ice, 65% resistance), then the route goes to Thaw Springs. Fitting the Heater earlier can help. |

**Three proposals**

1. At the first cold warning, reuse the gauge to indicate the nearest built shelter and that working warms the motors. Drop the hint once sheltered or fully protected.
2. On the 40-bale card show short milestones at 10, 20 and 30 as ticks on the same counter. Keep progress and the threshold unchanged.
3. Show the Heater price alongside Ice savings before the fortieth bale if still unequipped. Let a cold player buy protection early. Avoid adding a fourth welcome line.

## Anvil · Cinder Gate

| Second | Words, work and quiet |
| --- | --- |
| 0–5.40 | “Board minutes, the final meeting” can go to the Codex. The opening job is another three hexes. |
| 5.40–28.60 | “Three hexes, Lumi. Follow my light.” Build the free stations. Check what air conditioning came from Ochre. |
| 28.60–75 | Clear near the gate. At full sun, no rain and no resistance, boosting continuously away from shelter can warn at 21.08 s of exposure and trip at 34 s. Walking cools. Carried resistance can lengthen or eliminate this interruption. |
| 75–90 | Juno can give the same Base-tab direction as on Ochre. Pay 50 Ingots to reach WREN. |
| 90–125 | “Anvil. One light in the whole office. Someone else has been keeping watch.” The rate follows at about 98. Juno's `anvil_ingots` cue names the scale and Ingots. Burn three bales. |
| 125–300 | `anvil_bay` asks for the Bay itself. “Give Cinder Gate a crew. Then we find out who kept that light on.” Buying the Bay can advance the route before a single robot is released. Ten total clean hexes come next, seven more if still at three. The first Scrap Cutter costs 1,300 / 90 and is optional here. Then find one of Edwin's things before Coilworks. |

**Three proposals**

1. Show the current cooling level beside the heat warning. Omit advice to buy a module the player already has at full protection.
2. Put the 35 Parts price and the current shortfall on the Bay card if Parts are the outstanding requirement. Point out hand clears as a guaranteed source at this stage.
3. When the Bay is bought, show the remaining clean count immediately, even with an order assembling. Keep a separate pickup reminder so a player can leave the yard confidently.

## How much time is actually empty?

Only the bench work in this sample imposes a fixed 2.60 s input hold during ordinary yard setup. Subtitle hush and muted WREN leave control with the player. Assembly leaves other jobs open. The strongest risks of **apparent** dead time are a first load sent to a closed loose bin, a last piece too heavy to lift, watching a queued order, and repeating a long bale count in the cold. Nothing in the four opening chains requires waiting for a memo to open or for a specific voice line to finish.

Exposure figures use `systems/thermal_control.gd:6–10,59–101` and each planet's settings. Start from zero outside the 29 m shelter at a built station and off restored ground. Warning is 62% of a full gauge. At Rime noon the idle rate is 0.44/50 per second, reaching full in 113.64 s, versus 1/50 in the dark snow. Heat examples use 1/52 and 1/34. Full load costs boost for up to 7 s, with recovery three times faster under shelter. Walking remains possible.

For a reality check, `docs/PACING.md:113,250` gives an earlier scripted first robot at 570 s Normal or 828 s Slow on Verdance. Its 26 December empty-start Tidewell and Rime test players put a first robot at 90–210 s and reported no Parts shortage. Those are aggregate observations, not a timestamp for the first specialist or a guarantee for a human. The 200 s example fits that range. No comparable second-by-second human logs were available for this audit. Verify at the controller with a no-tower run, a bale burned before signal and a fast tower before the third hex. Record first clear, first bale burned, first heard line, order and release separately.
