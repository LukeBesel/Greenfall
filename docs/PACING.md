# Pacing sheet · 13 December 2026

## Rime from its landing, 25 December 2026

A test player from an earned landing with 12,700 Ice. Bases and trips already take turns: the walk after the old tracks after base 4, the light between 7 and 8, the skating lake after 9, the hall after 10. Prices were 6 to 90% of the wallet up to base 10. Only base 11 is small change: 400,000 of 49 million Ice, 1%, because the crew earns through the 25 minutes of the hall. The price is left as it is. What the Ice is for comes right after: the old crew's Ice Run for 15 million, and a ride down it (`planet/planets/rime/tales/wish.gd`). Before, the last 11 minutes had only "Clean 10%" on the card. Bases 6 to 9 also got an order of their own (`data/planets/rime/planet.json`). `tests/test_rime_pace.gd` holds all prices to one curve, and a dearer base 11 would need a run of its own first.

| Base | Reached at minute | In the wallet | Price |
|---|---:|---:|---:|
| 3 | 22 | 10,600 | 3,600 |
| 5 | 44 | 20,600 | 12,000 |
| 7 | 75 | 620,000 | 38,000 |
| 9 | 101 | 143,000 | 120,000 |
| 10 | 115 | 26,000, enough by minute 117 | 220,000 |
| 11 | 142 | 49 million | 400,000 |

With the new last chapter a second play from the same landing reached base 11 at minute 159, had it awake at 168 and Anvil open at 183. It bought a Skimmer upgrade for 39 million just before the Ice Run and then saved for it from minute 169 to 180, most of that at the first price of 30 million.

## Tidewell from base 6 to base 12, 25 December 2026

Bases 6 to 9 followed each other without a trip between them, and from base 10 on the prices were small change. Now the mail goes out in four parts between bases 6 and 10, and the whale's song, the mangroves and the lost ferry each stand between two bases. The left column is the third Mac's old play from its own landing, the right one a test player here from minute 41. They are two runs with two wallets.

| | Before | With |
|---|---|---|
| Minutes 41 to 124 | bases 6, 7, 8, 9 back to back, then 26 minutes of mail | 6, mail boat, 7, mail quay, 8, mail ferry, 9, last mail |
| Price of base 9, share of the wallet | 9.8 million of 55 million, 18% | 40 million of 361 million, 11% |
| Price of base 10 | 39 million of 3.6 billion, 1% | 1.2 billion of 2.8 billion, 42% |
| Price of base 11 | 160 million of 4.0 billion, 4% | 3 billion of 7.4 billion, 40% |
| Price of base 12 | 630 million of 45.7 billion, 1% | 12 billion of 28.3 billion, 42% |
| Rime opens | minute 223 | minute 239 (30% clean) |

The right run still had the longer work at bases 6, 8 and 9 (three outposts, nine crates, twelve heads of kelp; now one, six and nine), which took it 12, 17 and 12 minutes. How much time the shorter work saves is not measured. The test player could pay every base on arrival. The prices are in `data/planets/tidewell/homeward.json`, `cost_override`.

## Ochre after its last base, 25 December 2026

Eight lamp roads followed each other from about minute 97 to 170. Three of the hand-made jobs now stand between them, each at the base where the road before it ends, and a step leads to the drawings of the late works. Test player from the earned landing save, one run each:

| | Before | With |
|---|---|---|
| The next planet opens (25%) | minute 192 and 201 | minute 190, 12,612 Parts |
| The three jobs | after the story, at 20% to 30% | minutes 99, 128 and 150, one to two and a half minutes each |

With camps, glass bells and Sam's pictures between the lamp roads too, the same save and the same test player, the version before and after, one run each:

| | Before | With |
|---|---|---|
| Longest stretch of nothing but lamp roads | 23 minutes | about 8 minutes |
| 25% clean | minute 191 | minute 188 |
| The way to Tidewell opens | minute 212, about 20 of them lost at the seventh base | minute 190 |

The test player knows the answers of these jobs. The three pay 30 to 50 million Glass, about three to five minutes of income then. The cleaning goals pay 20 to 150 million Glass on Ochre, 1.5 to 12 billion Salt on Tidewell, 5 and 10 million on Rime and 5 to 40 trillion Ingots on Anvil (before: 30,000 to 1 million). That is half a minute to a few minutes of income at that hour. On Rime and Anvil such a goal never pays more than a tenth of all that was earned there (`pay_least` in route.json), because Anvil's income grows ten thousandfold with its last bases. Money stays on its planet. The run was played before the cleaning goals on Ochre were raised; only the one at 20% comes earlier than the opening.

## Parts pile up late: Lumi's scoop finds fewer from 5,000 on, 25 December 2026

Late on a planet Lumi's wide, fast scoop found about 700 Parts a minute with nothing left to buy, and they went along to the next planet, where a drive costs 500. Counted by source: nearly all of it was the scoop (scrap and robot parts), not bases, goals or robots. Since then the scoop finds a quarter as many while the wallet holds 5,000 or more, or the price of the next rocket if that is higher (Mk IV: 10,000). `full_store` in data/parts.json, `RobotParts.scoop_share()`. Nothing is taken from a save; everything else pays in full.

| Test player, same start | Without | With |
|---|---|---|
| Ochre until the next planet opens | minute 203, 20,787 Parts | minute 194, 13,619 Parts |
| Tidewell, minute 250 | 42,550 Parts (landed with 23,240) | 11,621 Parts (landed with 492) |
| Rime, minute 168 (both landed with 1,572) | 6,137 Parts, 12,452 at most | 5,092 Parts, 10,410 at most |

The Tidewell runs did not start with the same wallet: the first carries Ochre's old pile. Neither reached the next planet: the test player did not know how to work the light in the storm night. It does now.

## When the next planet opens on planets 2 to 5, 23 December 2026 (final values)

The way onward opens at a clean share plus the last step of the planet's story. Test player from the earned landing saves, game minutes.

| Planet | Clean share | Opened at | Note |
|---|---:|---:|---|
| Ochre | 25% | 204 | 24.7% clean when the story ended at 202 |
| Tidewell | 25% | 248 | about 14 minutes of it lost at the Far Rig's crane by an older test player |
| Rime | 10% | 181 | With all fifteen base jobs and three chapters: base 11 awake at 170, story done at 178 with 9.6% clean. Roughly half an hour of it lost by the test player at the ice belts of Melt Works; the same job played with real keys passes |
| Anvil | 20%, the last mark of its story | 212 | before Engine Nine (17 minutes) and The home light (18) |

A person needs about 1.5 times as long (a guess), and longer in Rime's puzzles, whose answers the test player knows.

After the story the crews out of sight work slower (`data/crew_pace.json`, "after"), so 100% stays a goal of its own. Measured on Tidewell with the final value: 0.44 points a minute, 100% near minute 390. Ochre's and Anvil's values are worked out from the speed with the old one. No planet was played to 100% with them.

## Still on target on the newest version, 23 December 2026 (evening)

One run each on `706e8315`, game minutes. "Steady" uses the same opening flags as the older runs, so compare that one. "Normal" stands idle early on.

| Milestone | Steady | Older runs | Normal | Slow player | Older slow | Careless buyer |
|---|---:|---:|---:|---:|---:|---:|
| First robot | 8.8 | 8.6 to 8.8 | 9.5 | 13.8 | 15.6 | 9.5 |
| Haul Bug | 16.4 | 16.1 to 16.3 | 18.4 | 32.0 | 24.4 | 18.4 |
| West bank done | 39.5 | 38.1 to 40.9 | 45.3 | 60.8 | 51.5 | 50.6 |
| Base 6 awake | 99.1 | 91.0 to 95.1 | 104.1 | 132.2 | 121.6 | 142.4 |
| 15% clean | 121.8 | 118.5 to 123.3 | 130.2 | 156.7 | 149.9 | 139.3 |
| Free play | 125.4 | 121.6 to 126.6 | 133.0 | 160.9 | 153.7 | 147.5 |
| 100% of the ground | not run | 269 to 275 | 277.3 | 351.6 | 340.2 | not run |

For a person at 1.5 times (a guess): 3.0 to 3.3 hours to 15%, 6.9 hours to 100%. The one weak spot is luck: 3 of 23 openings waited 5 to 10
minutes for the Haul Bug's 40 Parts.

## Planet 1 is on Lucas's targets, 23 December 2026

Measured with everything merged up to batch thirteen: 15% at minutes 118.5 to 126 (slow player 151), 100% of the ground at 269 and 275 (slow player 340).
For a person that is about 2.5 to 3.2 hours and 5.7 to 6.9 hours (estimate). Targets: 2.5 to 3 and about 7. Nothing was changed.
Table and runs in [QA_LOG.md](QA_LOG.md).

## Solid trash does not make Planet 1 longer, 23 December 2026

Free play after the ending, new game, normal player: 124.3 to 127.9 minutes in four runs before trash was solid (PR 223),
121.9 and 129.5 after it, 123.0 with PR 252 (one hop is enough) merged in. The walk to Garden Row was the slow spot:
355 and 428 seconds instead of 215 to 291, and 274 again once the player hops and PR 252 is in.
Every step is in [QA_LOG.md](QA_LOG.md).

## The last tenth takes 30 minutes instead of 101, 23 December 2026

From 90% of a planet on, the crews of clean bases ride to where trash is left (data/robots.json `move_on`).
100% of Verdance's ground came at minute 275.8 instead of 363.4, about 6.9 hours for a person at 1.5 times.
Table and runs in [QA_LOG.md](QA_LOG.md).

## A shorter west bank gains nothing, 23 December 2026

Tried because the west bank is the longest single chore of the first hour: `west_blocks` 35 instead of 50 in
data/bellford.json. Same start save (minute 18), one run each, game minutes. **Not changed.** The chore ends
6 minutes sooner, but Lumi leaves with less money and fewer Parts, and buys the same things later.

| Milestone | 50 blocks | 35 blocks |
|---|---:|---:|
| West bank done | 42.9 | 36.8 |
| Base 3 awake | 69.9 | 67.9 |
| Base 5 awake | 89.3 | 87.1 |
| Base 6 awake | 97.9 | 98.1 |
| 15% clean | 122.5 | 125.6 |
| Free play after the ending | 125.2 | 128.4 |

Lucas's target for a person is 2.5 to 3 hours to the ending and about 7 hours to 100%. The slow test players need
153 and 200 minutes to the ending ([QA_LOG.md](QA_LOG.md)), so prices and counts stay until the laptop has timed
a real first game.

## The two slow spots, 23 December 2026

Same start save each, one run each, game minutes. Details in [QA_LOG.md](QA_LOG.md).

| Stretch | Before | After |
|---|---:|---:|
| West bank done, player hires only what the card asks for | 48.2 | 42.5 |
| 15% clean, from the last base at 97.8 | 120.2 | 120.3 |

## Two full runs to the ending, 22 December 2026 (build 5bf57d3b)

One headless run each, real keys and clicks, seed 4471, game minutes. The opening ran at 6x and
the rest at 8x. The script never gets lost, so read these as the fast end. Commands are in
[QA_LOG.md](QA_LOG.md).

| Milestone | Follows goals | Ignores the Haul Bug |
|---|---:|---:|
| First robot | 8.7 | 9.2 |
| Haul Bug | 14.8 | about 38 to 40 |
| West bank clean (50 blocks) | 43.5 | 51.3 |
| Base 2 awake | 61.2 | 68.6 |
| Base 3 awake | 72.6 | 80.6 |
| Base 4 awake | 82.7 | 88.0 |
| Base 5 awake | 95.9 | 101.6 |
| Base 6 awake | 104.2 | 110.2 |
| 10% clean | 113.0 | 118.9 |
| Free play after the ending | 127.9 | 133.8 |

Hiring the Haul Bug 25 minutes late costs about 6 minutes by the end. Skipping it is a mild
mistake, not a trap.

Longest goals on the card for the goal follower: Clean the west bank 25.3, Clean to 10% 8.5,
Clean to 13% 8.2, Fly to the next base 7.9, Clean the east bank 5.7, Walk to Garden Row 5.3.
Nothing was bought or opened from 42.6 to 56.6. With the cheaper, earlier Depot (`127b7a467`, one
run from minute 15) that gap is 43.2 to 51.3.

## Keyboard and trackpad controls through six bases

An earned keyboard route used X for the beam, C for timed presses,
E at machines and primary clicks in the menus. After the picker
change, Return confirmed the named flights to Fairground and Stack
Works. Each leg continued a copy of the previous save. The initial
Workshop leg ran at 1× with 650 ms reactions. Subsequent legs ran at
4× with 520 ms reactions. Times are game minutes in a headless Godot
run. Check pace, camera and readability separately with a new player.

| Milestone | Minutes | What changed |
|---|---:|---|
| Workshop available | 15.3 | Two cleaners and a driver worked at home |
| Both Wend banks | 41.8 | 32 west and 10 east |
| Garden Row arrival | 46.8 | Walked without boost, no stalls |
| Windpump | 52.6 | Earned the lift coil after five local sales |
| Failed climb | 53.3 | Regained control by the wreck |
| Gantry Crane | 60.1 | Hull repaired, Fabricator plans available |
| Signal Mast | 66.6 | One automatic hire, next driver at 92.4% on Continue |
| Big Wheel | 74.2 | Five automatic hires, Fuse-11 hauled 18 bales back home |
| Tall Stack | 84.7 | 24 workers, ten automatic, 460 of 8,727 blocks |

Rivet-17 finished assembly at Fairground after Continue. When the Tall
Stack woke, that Scoopie had pressed 19 bales and cleared four blocks.
The active Haul Bug was 93% built. The drive still needed 1,200,000
cubes and 300 Parts to purchase. Another 850 surveyed blocks would
meet the departure threshold. This route includes deliberate early
purchases, fast navigation and consistent timing. Compare it with
the [regular play model](#estimated-active-minutes-to-leave-verdance) before tuning.

### One priority order by primary click

Continue a copy of the earned Tall Stack save with the same 4× inputs.
Use `--walk-opening-keys --walk-opening-drive=first --walk-opening-arms`
and `--walk-opening-priority --walk-opening-model-offers --walk-opening-fabricator`.
In the local Bay, click Fabricator, Build next and Queue beside the
Haul Bug. The requested model should lead the forecast while the
original production mix stays intact. Watch Saving until a new order
can leave enough for Mk V. Cancel remains available during that wait.

The reserve held for 397 game seconds. The first charge at assembly
was 400 cubes and 40 Parts. Dibs-26 arrived at Stack Works in slot 26.
The next automatic order was a Scoopie. The first faster arm was
offered at 9% and installed at 96.5 game minutes. At 99.1 minutes
Dibs-26 was fetching another bale with nine of twelve slots full.

The last arm was offered at 11% and fitted at 102.0 minutes. At 110.8
minutes the map counted 1,310 of 8,727 blocks. Dibs-26 had hauled 122
bales. There were 40 robots including 25 automatic hires. The line
completed its 89% Haul Bug on the walk to the pad. Mk V cost 1,200,000
cubes and 300 Parts at 111.4 minutes.

The immediate Ochre return preserved all 41 workers and the new paid
Scoopie. The order was 44.44% complete at boarding and 52.22% complete
when Lumi regained control. No extra Verdance sales occurred during
43 ascent frames. The save matched the live map at 1,334 blocks. The
drive reserve released to 12,500 cubes and 300 Parts. No guidance
faults were recorded. The script hit 236 of 236 Perfect cues on this
leg. At this land count, `python3 tools/verdance_pace.py --cells 8727`
projects 218.8 active minutes for the regular direct route. The gap
between that estimate and the keyboard run needs a first-time human
playtest before changing prices or adding more required clears.

### How much do random Parts help?

Run `python3 tools/verdance_pace.py --cells 8727 --part-drop-runs 100`.
This repeats the direct route with the same measured opening. Starting
after the first hire, each 1.22 units scooped by hand gets a 0.746%
chance of a bonus, based on the junk mix, metal and electronics drop
rates and rarity payouts. The normal salvage credit still applies.
The model treats bites independently even when several would come
from one piece. It excludes digging and random drops from crew work.

| Milestone in active minutes | Without bonus | Median of 100 seeds | 10th to 90th percentile |
|---|---:|---:|---:|
| First Haul Bug | 39.1 | 35.1 | 30.6–38.1 |
| Workshop | 55.6 | 48.9 | 48.1–51.1 |
| 15% survey | 218.3 | 216.1 | 215.6–216.6 |
| Mk V purchased | 218.8 | 216.6 | 216.1–217.1 |

The median Parts balance when saving for the Workshop was 17. The
10th and 90th percentiles were 0 and 104. Two [earned walks](qa/verdance_opening.md#from-the-haul-bug-to-the-workshop)
had 5 and 156 Parts after hiring the driver. The walk with five Parts also
searched for buried finds. Random Parts affect the first purchases
more than the departure time in this model. That still leaves a large
gap to the optimized run. Check how a new player finds the bridge,
hires drivers and starts automatic assembly before changing prices.

## Through Stack Works and back

A controller run chained earned saves from a fresh game through both Wend banks, the failed climb and all six main bases. At Stack Works the clock read 84.0 game minutes, with 445 of 8,727 blocks clean. The first flight opened at 1,310 blocks and 105.9 minutes. The player paid 1,200,000 cubes and 300 Parts at 106.3 and returned from Ochre at 106.4. The before and after counts include crew work during the walk to the rocket.

**Assembly.** The priority Haul Bug waited behind the paid order. The builder displayed Saving for the drive, then charged 400 cubes and 40 Parts once. Dibs-26 hauled at Stack Works and the line resumed the player's mix. Both arm upgrades landed, at 95.0 and 99.5 minutes. All 13 automatic purchases during this leg preserved the drive budget. The wallet delayed assembly for 280 game seconds in one stretch. On return all 38 workers retained their slots, names, assignments and tiers. The same paid Scoopie advanced from 66.89% at boarding to 74.67% when control returned.

**Where the controller had an advantage.** The final leg used 4× simulation with 320 ms press reactions and hit 194 of 194 cues. It bought Mk III cleaners at 6% before Juno offered them. The wallet covered the drive at 6.90%, leaving eight blocks before the original suggestion expired. The new offer can stay through 7% if no request needs the space. Add `--walk-opening-model-offers` to the [priority order run](qa/verdance_reach.md) to restrict model purchases at the survey stops to Juno's actual offers. Check the displayed prices, the highlighted Bay row and the drive balance. Human time to first flight still needs measurement against 210–300 active minutes.

### Waiting for the actual price

On a second copy the controller skipped Mk III at 6%, followed the offer at 7%, and opened the suggested row for all three model purchases. At 10.06% the Request Board showed its own 8,000 cubes and 150 Parts. At 15% the rocket card showed the drive price and the route through Other planets. The crossing opened at 106.3 minutes. The 38 workers on Verdance retained their assignments. This checked the offers at whole percentage stops. It did not time a new player reading the cards.

The outgoing Verdance save used to miss the drive bonus until the return when both goals paid together. A fresh run from that earned 15% save checked the new ordering. Purchase Mk V and launch without unpausing the game. On Ochre, read Verdance's saved goals. The drive should appear once and the landing should still be absent. Returning should retain both once. The [save test](../tests/test_verdance_departure.gd) isolates the two 5,000-cube rewards from ongoing crew sales.

## A paid assembly in orbit

The Linux desktop pack from 491b38d6 resumed a copy of a 14% controller save at 4×. The walker crossed the threshold at 1,311 of 8,726 blocks after another 89.5 game seconds. It paid 1,200,000 cubes and 300 Parts for Mk V, landed on Ochre and came straight home. All six bases and the identities, roles and tiers of 39 workers survived. The paid Scoopie stayed at 43.33% through boarding and reached 51.11% after touchdown and return to control. The Fabricator still protected 12,500 cubes and 300 Parts. There was no second charge for the Scoopie.

The optimized save reached 15% at 110.2 game minutes. That is early for the 210–300 minute target. The model for regular play is within the window, but the walker already knows the route and times its presses. Measure a first player’s time to first delivery, crossing, first flight and Mk V before raising a price. Watch whether each upgrade earns back the trip it costs.

## Hiring while the street is still marked

Start a fresh [two-hire walk](qa/verdance_opening.md#two-optional-hires). On the early route, Juno spoke at 457.4 game seconds with two blocks finished. The Bay charged 203 cubes and 36 Parts for the second Scoopie at 477.5. Both cleaners worked on the three-block goal. The fourth block unlocked the Haul Bug with 11 bales waiting. Its first sale paid 31.24 cubes. The script detected it 9.5 game seconds after the Bay interaction, then saw 15 further sales before the Workshop objective at 15.6 game minutes.

The second and third clears were still about 159 game seconds apart, including the Bay visit. The difference was what Lumi did during that time. Between the 8.0 and 9.1 minute samples, Lumi picked up 129 pieces and the two cleaners pressed three bales. In the earlier run, the walker turned back repeatedly near the workbench and picked up two pieces in that interval. The script now allows for the distance around buildings. Loot and paths vary. Check both hiring choices with a first-time player before changing costs or predicting play time.

## A choice after two sales

### Using both slots

After two sales, Carry Stack I costs eight cubes and Bale Pressure I
costs ten. In two keyboard walks without timed presses, the wallets
were 11 and eight. Requesting Pressure in the eight-cube run failed
the purchase check. The game offered Carry Stack and kept the third
sale open. Prices were unchanged.

On a fresh 4× keyboard walk, X and C with a 520 ms response left
12.60 cubes after two sales. Carry Stack cost eight. After sale three
Lumi had 94 whole cubes, including the 40-cube Perfect bonus. The
Signal Tower cost 50. While saving for Juno, Lumi took eight bales
to the scale in four trips. The counter went from three to eleven,
two at a time. Juno flew at 5.9 game minutes. The first driver sold
a load independently 8.4 game seconds after hiring. The Workshop
was available at 17.3 game minutes, with all 94 answered presses
graded Perfect and six other bales overfull. A controller run with
a 320 ms response and Chest Size bought first also delivered four
pairs and reached the first hire in 6.5 game minutes.

The keyboard run demonstrates the extra capacity. It does not measure the time saved against a
player walking the same route one bale at a time.

Use `--walk-opening-pairs` alongside
`--walk-opening-sale-tool=carry_stack` to check both receipts on each
walk to the scale while saving for Juno.

### Comparing purchases

The first unload bought Chest Size. The workbench shows what happens to the current load, including scrap in flight. A full starter chest reads 12 / 12 before fitting the upgrade and 12 / 17 afterwards. Where fractional bonuses would change the displayed quantity of scrap, the bench compares the two capacities instead.

A second sale can pay for a tool. The sale card briefly mentions the option. Expand Goals for the names or open the bench to see the first affordable tool. Carry Stack I lets Lumi hold two bales. Bale Pressure I adds 12% to newly pressed bales of the same scrap. It leaves existing bales alone. Either way the street stays marked and the third sale pays the earned Perfect bonus once.

| Fresh start | Cubes after buying | Cubes after sale three | Timed presses hit | Total bales made by hire | Game minutes to Scoopie |
|---|---:|---:|---:|---:|---:|
| Skip both tools | — | 105 | 22 / 22 | 22 | 6.1 |
| Carry Stack I | 6.91 | 97 | 22 / 22 | 23 | 6.4 |
| Bale Pressure I | 4.91 | 95 | 22 / 22 | 22 | 6.3 |

These are separate scripted runs with different salvage. The earlier no-purchase run provides a comparison. Both purchase runs spent earned cubes, unloaded nine times through the Baler and reached the next job after hiring Scoopie without a guidance fault. The Carry Stack run also pressed one overfull bale. The route still carries one at a time, so this measures access to the hire and leaves the time saved by pairing trips open.

Use a new isolated save for each run. Start Godot headless at 1280 × 720 and 30 fixed frames per second with `--orbit --no-steam --no-intro --fresh --walk-opening --walk-opening-full --walk-opening-direct --walk-opening-pad --walk-opening-rhythm --walk-opening-reaction-ms=320 --time-scale=4 --clarity-log --clarity-strict` after the argument separator. Add `--walk-opening-sale-tool=carry_stack` or `--walk-opening-sale-tool=compactor_pressure`. The driver steers by keyboard and uses controller actions. An earlier Pressure run hit 20 of 21 answered prompts. The driver now checks each physics tick during a sweep and still waits 320 ms. Juno waits for a break in scooping and pressing before teaching the scanner.

A final Pressure replay checked the visible compact card before opening Goals. At two sales it showed the optional upgrade alongside the last sale and its +40 reward. The run reached Scoopie in 6.5 game minutes with 22 of 22 answered presses inside the band.

On a normal-speed first playthrough, watch whether a player notices the offer without prompting, knows they can skip it, and tries carrying two bales or checks the sale amount. Watch the scanner lesson and listen for competing instructions. These scripts skip exploration and reading time. The [25-minute first hire and 3½–5 hour departure](#opening-playtest) still need player timing.

## Back on the ground after orbit

A series of 4× headless controller replays continued private copies of earned Verdance saves. The runner used 30 fixed frames per second and a 320 ms response setting. Movement to work sites used scripted keyboard input. The rocket test pressed controller confirm on the focused row. The times below measure game seconds from the local hires to the automated sale check. They do not predict how long a new player will spend exploring.

At 16% the first return job paid while Lumi still had nine personal sales. The rocket counted six of ten towns and selected Bus Depot. With seven awake it selected Lake Light from the far pad. The second flight kept a paid Scoopie in assembly from 12% to 54% with 12,500 cubes and 300 Parts protected. The arrival check waits for the town title to clear and verifies the beam against the walkable point for the first block.

| Yard | First automatic sale check | Local sales at repair | Cleared locally | Paid for the repair | Saved survey |
|---|---:|---:|---:|---|---:|
| Bus Depot | 41 s | 10 | 4 | Last Bus · 610,000 cubes and 160 Parts | 1,701 / 8,688 |
| Lake Light | 39 s | 9 | 4 | Lighthouse · 2,500,000 cubes and 230 Parts | 2,073 / 8,658 |
| Crane Court | 37 s | 9 | 4 | Tower Crane · 9,800,000 cubes and 320 Parts | 2,600 / 8,614 |
| Tank Hill | 38 s | 9 | 4 | Hill Tank · 39,000,000 cubes and 440 Parts | 3,072 / 8,584 |

Bus Depot previously logged 14 appearances of the sleeping landmark pin, including four alongside the beam. Replaying the same landing save logged zero. Juno still announced the funded repair. The first two passes finished with the next flight offered, matching save and survey counts, and zero guide faults. The Lake Light pass used a copy from the earlier Bus Depot run. In a human playtest, check whether Juno's directions are sufficient to find the first workbench and the landmark once the streets are clear.

At Crane Court the automatic build count went from 33 to 34 on the flight. The roster grew from 52 to 53. During the radio calls the short title showed “Build Workbench” and later “Wake Tower Crane”. The price reappeared after the call. A prior run flagged the Cradle scene as a burst of gameplay notifications. The scene waits for each subtitle to clear, but six Seed Ark waves were also sounding their fanfares over the conversation. The replay paid the waves and announced the latest one after the film, then paid the Tower Crane bill with zero guidance faults. The subtitle checks track the film's title and eight spoken lines separately from the gameplay radio limit. The shorter Bloom reward message was added after that replay.

On leaving Crane Court, the scripted driver initially walked into a fenced lane and timed out 45.8 metres short of its target. From the same save the driver planned a street approach from the landmark, followed the 62-point route with movement inputs and opened the ramp normally. The rocket showed nine of ten awake. Controller confirm flew to Tank Hill. The crew grew from 59 to 60 during the flight, including 39 automatic builds. The tenth repair paid out 300 Parts and the objective switched to clearing 40% of Verdance. The map and written save agreed on 3,072 of 8,584 blocks. The leg ended at 129.5 cumulative game minutes with zero guide faults. The path change only affects the test driver. Check in a live playtest whether the street from the Tower Crane to the pad is easy to find.

## Boarding and return at normal speed

A 1× controller replay continued a copy of the earned 14% Stack Works checkpoint at 30 fixed frames per second. It reached 1,309 of 8,726 eligible blocks in 1.5 more game minutes. The crew already had enough saved for the Mk V drive. One automatic payment respected the reserve. The pilot paid 1,200,000 cubes and 300 Parts for the drive, flew to Ochre and came straight back. Earlier sections of the same save ran at 4×. The accumulated 110.7 game minutes are a scripted result. The target of 3½–5 hours of active human play remains unverified.

The first replay caught four radio starts in 30 seconds when the HUD disappeared at boarding. A queued WREN line now keeps the radio timing it had when queued. New dialogue cued for a film still follows its own timing. Repeating the same route gave zero guide faults across scenes. The controller answered 14 press cues and hit all 14.

The survey ended with 38 workers. An automatic delivery brought the roster to 39 before boarding. The [flight audit](../tools/walk_opening_drive.gd) matched all 39 by slot, model, job, name, home yard and tier at boarding, touchdown and return to play. The same paid Scoopie went from 12.94% to 20.06% on landing and 20.11% when control returned. No duplicate payment. See the [first pickup after Continue](qa/verdance_reach.md#following-a-cleaner-after-the-first-return).

A 4× replay exposed another ordering case. WREN could start a new radio call during boarding even after earlier calls were held. Ordinary calls now wait while a flight or story shot holds the radio. The [Gantry flight check](../tests/test_shuttle_delivery.gd) fills the three regular radio slots, then flies the failed climb and checks that the warning still starts exactly once. Repeating the accelerated departure and immediate return gave zero guide faults and kept all 39 workers. Assembly moved from 14.89% at boarding to 22.22% on touchdown.

## Through Stack Works and back

A December 13 controller run continued the earned 77.7-minute Big Wheel save. Each leg used its own private copy, 30 fixed frames per second, 4× speed and a 320 ms scripted press response. All times below are on the game clock.

At Fairground the crew and Lumi earned the 100,000 cubes for Mk III in 116.9 seconds, then saved another 128.6 seconds for base level 5 at 150,000 cubes and 60 Parts. After landing, Lumi took 64.7 seconds to clear the first local block. The Stack Works pair made a sale 35 seconds after hiring. By the time Lumi paid 200,000 cubes and 60 Parts for the Tall Stack, that yard had four clear blocks and 14 sales.

| Checkpoint | Minutes | Eligible blocks clear | What changed |
|---|---:|---:|---|
| Sixth repair | 87.6 | 428 | 24 workers, 10 automatic deliveries |
| Arm II | 99.5 | 799 | 20,000 cubes and 200 Parts |
| Arm III | 103.9 | 976 | 200,000 cubes and 500 Parts |
| Scoopie Mk IV | 105.9 | 1,062 | 21 cleaners upgraded at once |
| 15% survey | 110.2 | 1,309 | Drive already funded, 23 automatic deliveries |
| Mk V fitted | 110.6 | 1,335 | First climb to orbit available |
| Back on Verdance | 110.7 | 1,339 | Six bases, 39 workers, 24 automatic deliveries |

With the drive reserve on, a priority Haul Bug waited 192.5 seconds for the balance to recover. The line charged 400 cubes and 40 Parts once, delivered Dibs-26 to Gantry Works and resumed its original mix. The driver hauled 62 bales before departure. All 13 automatic orders during cleanup left 1,200,000 cubes and 300 Parts for the drive. The ship could return from Ochre immediately. Both landings saved the pilot and ship. The next Scoopie was 29% built on return.

The [controller](../tools/walk_opening_drive.gd) hit 192 of 192 answered press cues on the last leg. Repeat the [earned route](#from-the-lift-coil-to-the-big-wheel) through route 6 and then use `--walk-opening-drive=first --walk-opening-arms --walk-opening-priority --walk-opening-fabricator --clarity-log`. Read the full log across scene changes. The first crossing logged four bar messages in 30 seconds even though the final scene reported zero faults.

The second trip confirmed that the [street price](archive/VISUAL_AUDIT.md#december-13--survey-prices-at-stack-works) matched the debit for both arms, Haul Bug Mk III and Scoopie Mk IV. Moving the chart announcement to the 15% reward card let WREN lead the briefing. Buying Mk V immediately could still start a fourth line about the Deep Drill. That explanation now sits beside Launch for the first unlocked trip. The [return check](qa/verdance_reach.md#checking-the-first-return) compares the saves on both sides of the flight.

**Timing still needs a player.** The [pace model](../tools/verdance_pace.py) now checks 210–300 minutes against the survey itself and reports the wait for Mk V separately. With 8,726 eligible blocks its regular route projects 218.3 minutes to the survey and 218.8 to purchase. It assumes much more time before the sixth repair than the automated route took. Record active 1× time to first hire, sixth repair, drive funding, 10%, 13%, 15% and checkout separately on a fresh, uncoached run before retuning.

## From the lift coil to the Big Wheel

These controller walks used private copies of earned saves at 4×, with 30 fixed frames per second and a scripted 320 ms response. The controller hit every press cue on the Gantry and Fairground legs. These are times on the game clock. A first-time player still needs to try the route without a script.

**First climb.** The 57.0-minute Garden Row save had a working Windpump. The launch pad charged 2,000 cubes and 100 Parts. The assembly bar now follows the seven-second build. A on the initial flight list selected Gantry Works. WREN explained the coil, invited Lumi to try orbit and warned about losing height. The previous run also played a second coil instruction from Juno. Asking Juno for help still works.

With the three cues, the strict guide check found zero bursts, zero faults and no stretch with an empty card. At Gantry the counter advances only for this yard. The fifth local clear included the ground around the outpost. The outpost charged 450 cubes and 26 Parts, then the crane charged 2,400 and 42. The frame was repaired at 64.6 minutes. A second walk with the funded repair price on the card checked the quote before reaching the sign, paid both amounts and reached the frame at 64.7 minutes. The compact repair row fits the cube and gear in all seven languages. Check whether players see the price while a bale is in reach and understand why they landed here.

**A working crew after Continue.** A separate run used a 64.5-minute Gantry save. The Fabricator cost 5,000 cubes and 200 Parts. The first Bay visit opened the stopped line with its reserve on. Starting the default two-cleaner, one-driver mix left Lumi free to fly. The local hires made their first sale 39 game seconds after the pair was ready. That sale alone says nothing about an automatic hire.

| Earned checkpoint | Game minutes | Automatic deliveries so far | Next order | Total crew |
|---|---:|---:|---|---:|
| Signal Mast repaired | 70.9 | 2 | Scoopie, 4% | 12 |
| Continue at Signal Heights | 70.9 | 2 | Scoopie, 4% | 12 |
| Big Wheel repaired | 77.7 | 5 | Scoopie, 32% | 17 |

Matching delivery names and slots to the saved roster showed that Ratchet-8 at Gantry rose from 4 to 19 bales and Fuse-11 at Landing Yard hauled 6. Grommet-12 made 9 bales at Signal Heights and Tack-15 made 4 at Garden Row. Both trips ended with the reserve still on. Fairground had four local clears and nine local sales. The Big Wheel gave Lumi the fuel cell. Watch the same handoff in person and check whether the player can tell where those extra workers went.

To repeat, start from copies of the corresponding earned saves. Use `--walk-opening --walk-opening-full --walk-opening-pad --walk-opening-rhythm --walk-opening-reaction-ms=320 --time-scale=4 --clarity-log`. Add `--walk-opening-gantry --clarity-strict` for the first climb or `--walk-opening-route=4 --walk-opening-fabricator` for Signal Heights. Continue that second save with route 5 and the Fabricator flag.

## From a delayed hire to a second crew

A scripted controller continued the earned 16.7-minute save on build `6f1977d4`. The player had waited until the three-block milestone to hire the second cleaner. This route bought the Workshop and both optional upgrades from the comparison below. All times are game time at 4×. The time includes menus, the core film, the walk around obstructions and the local delivery check.

| Event | Total minutes | Home crew sales since Continue | Cubes | Parts |
|---|---:|---:|---:|---:|
| Continue | 16.7 | 0 | 3,089 | 211 |
| Workshop and tools | 17.4 | 1 | 546 | 131 |
| Bridge repaired | 23.9 | 13 | 3,865 | 278 |
| East bank goal | 34.6 | 18 | 8,186 | 737 |
| Both banks complete | 45.5 | 30 | 12,321 | 1,329 |
| Garden Row on foot | 50.8 | 37 | 17,258 | 1,349 |
| Local crew delivered | 54.9 | 40 | 17,429 | 1,321 |
| Windpump paid and saved | 57.6 | 42 | 21,790 | 1,494 |

Garden Row sold its first load within 50 game seconds of hiring the driver. The crew sold five loads before Lumi spent 600 cubes and 30 Parts at the Windpump. The script saved the wake and advanced to the rocket. It answered all 236 timed prompts perfectly with a 320 ms reaction setting. A human player may spend more of that balance, miss the prompts or explore. The walker also retried a corner repeatedly near home and again on the way to the Garden Row bench. Check both approaches with a player. This run predates the updated Workshop and bridge quotes, hand-delivery directions and conveyor changes.

A second run on `b6c18a9b` used the later towns’ corner steering in the test driver on the bridge and Garden Row approaches. The driver spent 55.2 game seconds reaching and fixing the bridge after the previous milestone, down from 122.5. It reached the Garden Row bench in 45.4 seconds after clearing the first block, down from 101.4. The local crew sold its first load after 50 seconds. Windpump was paid at 56.8 minutes with 50 of 8,842 blocks clear. The script hit 238 of 238 answered cues and overfilled one bale. There were zero guide faults. These differences measure the test driver and changes between builds. They do not establish the time a player will take.

## Paying for a bigger scoop before the bridge

On December 13, two controller walks started from copies of the same [earned 17.8-minute save](qa/verdance_opening.md#saving-for-the-next-hire). Both bought the Workshop, Lift II, Scoop Speed II and Chest Size III. The second added Scoop Size II and Chest Size IV for 318 cubes total, leaving 718 cubes and 120 Parts. The extra purchases are optional. Once Lift II is fitted, the workbench explains the extra grabs if Lumi can afford Scoop Size II and still cover the bridge repair. It keeps the player's selection.

| Measured at 4× with a scripted controller | First loadout | With both extras |
|---|---:|---:|
| Time sweeping toward the bridge | 260.0 s | 242.1 s |
| Bridge fixed, total game minutes | 23.2 | 23.2 |
| First east bank clear | 197.1 s | 118.6 s |
| Longest wait between east bank clears, including the first | 197.1 s | 134.5 s |
| All nine east bank clears, excluding the crossing | 706.7 s | 640.2 s |
| Bales pressed on the east bank | 67 | 81 |
| Home crew loads sold during those clears | 3 | 5 |
| Ready to cross back, total game minutes | 35.5 | 34.5 |
| Both banks complete, total game minutes | 47.4 | 45.6 |

Use the same opening options for both copies. Remove the fresh start and early-hire flags, use `--walk-opening-garden` and add `--walk-opening-garden-tools` on the second copy only. Compare the east-bank segment before the return shopping trip. The two routes swept different pieces. Scoop Size and Chest Size changed together, so this does not isolate either tool's contribution. Check whether a new player notices the hint, chooses the extra capacity and enjoys the pace of pressing.

Both initial walks reached Garden Row and failed the same timing assertion. The old walkthrough checked the arrival after two real seconds, by which time the accelerated title had faded. It now verifies the visible title, opacity and reason two game seconds into arrival. Continuing from a copy of the 52.2-minute autosave showed the Windpump introduction, the first local clear and both builds. A local Scoopie and Haul Bug cost 274 cubes plus 44 Parts and 729 cubes plus 58 Parts respectively. They produced and sold independently within 51 game seconds. Six local sales and four local clears were recorded by the time 600 cubes and 30 Parts woke the Windpump at 59.0. These are game-clock readings across a reload. They exclude loading and menu time. The walking helper uses its own 3× setting on the road.

The second walk resumed from its own 50.2-minute autosave. The Garden Row title explained the spare lift coil while it was still visible. The new crew made its first delivery after 50 game seconds. At 57.0 minutes it had sold five loads and cleared four local blocks. Lumi paid the same Windpump price and Juno pointed to the shuttle. Both resumed walks logged zero guide faults. Use these timings to compare the routes. A person playing through the full trip without a reload may stop for different purchases, explore or take longer to find the crossing.

### From the second Scoopie to the Windpump

A fresh copy of the 17.2-minute crew save ran from the Workshop to the Windpump without a second reload on `042503ab`. The Workshop, Scoop Size II and Chest Size IV left 752 cubes and 57 Parts. The paid crossing at 22.6 minutes left 300 Parts. This run already had the money when the 16th west block cleared. Use the separate Bellford walk for the case where Lumi spends down to 24 Parts.

Nine east clears took 578.9 seconds of cleaning with a longest wait of 151 seconds between clears. The crew sold four loads during that work. After another driver and a second Workshop visit the two banks finished at 44.3 minutes. The 1.87 km walk to Garden Row took 332.9 game seconds. The home crew sold five more loads on the road. Garden Row's first local sale came 50 seconds after hiring the driver. At 55.7 minutes the Windpump woke with four blocks clear, two local robots and five local sales. The save and guide checks passed.

These are accelerated game-clock readings before the new breaker animation. The scripted player used `--walk-opening-garden-tools` with controller actions and keyboard steering, answered all 236 press cues perfectly and could choose detours around obstacles. Watch an uncoached player on the return from the east bank, and time the walk to Garden Row at normal speed before judging the pacing.

## Returning to the Bot Bay at 10%

The running Fabricator can still suggest Arm II after the 10% survey if Lumi missed it at 9%. The offer quotes 120 to 90 seconds per unit. It needs room for another worker and enough funds for the arm, the next order and the drive. At 11%, Arm III requires Arm II and the same checks. Buying either preserves the current build fraction. Check discovery on a first playthrough. The earlier timings below predate this second chance.

For a driver with only one bale left, lift the bale just before the next payment or let a depot take it. The automatic line should keep the money and wait for new work. The [automated check](../tests/test_bot_fabricator.gd) starts with an actual bale and a cached driver estimate, then tests both handoffs before the next visual sync. A fresh bale restarts the line and pays once.

## Opening playtest

Lucas's [December 11 brief](reference/lucas_dec11.txt) targets a first Scoopie around 25 minutes. The revised target for Verdance is **15% clean in 3½–5 hours**, with work at six main yards before departure. Record when the first Scoopie starts working alone, when the Haul Bug begins selling and how long the player goes without a new goal. Look for a new opportunity or payoff every 5–20 minutes and investigate any stretch of 10 minutes without guidance.

For a manual debug playtest, add `--clarity-log` to an isolated profile. Keep normal speed and leave autoplay off. Filter the local Godot output for `[clarity]` lines containing `departure t=`. The optional trace records game seconds at changes and once per minute while the same objective holds. A new process starts with a snapshot of the current state. The recording has no effect on rewards or saves.

- Compare the task, main bases, repairs and survey flags with the time on the card. The survey flag marks the 15% requirement.
- A funded drive may still need repairs. The buyable phase starts when all purchase requirements hold. Track how long it takes the player to notice.
- An installed drive can still be waiting for launch clearance. The launchable phase uses the system map’s check. Boarding means the pad accepted a departure request. Confirm the subsequent landing separately.
- Compare Lumi’s pickups (`scoops`) with bales pressed by robots (`crew_bales`). Depot sales can include crew deliveries. The trace includes surveyed blocks and both wallet balances. Use the changes to separate slow earnings from time spent exploring or reading. These are game seconds. A person still needs to record breaks and active time.

These are checkpoints in intended order. Record actual elapsed play time, available balances and longest wait for each on a fresh profile. No timed player run has been recorded for this revision. Prices below are individual purchases before bonuses. Counters are cumulative, so earlier work can satisfy later objectives.

| Checkpoint | What advances play | Cubes | Parts |
|---|---|---:|---:|
| Restart | Repair the bench, scoop 8 pieces and empty the chest | — | — |
| Chest Size I | First unload covers the gap to this upgrade. Buy it and reach 3 dumps in total | 35 | — |
| Baler | Unlock pressing, then sell 3 bales | 80 | — |
| Optional after 2 bales | Carry Stack I adds a slot. Bale Pressure I raises sale value by 12% | 8 or 10 | — |
| Signal Tower I | Restore WREN's connection | 50 | — |
| Juno | Repair the lantern companion | 80 | 25 |
| Bot Bay | Tower I and 1 clean hex. Grants Salvage Logic, 150 cubes and 55 Parts | 180 | 35 |
| First Scoopie | Starts the automation clock and leaves bales for collection | 150 | 30 |
| Second Scoopie | Guided after 3 clean hexes. Same-type cost scales with ownership | 203 | 36 |
| Haul Bug | Optional once a busy yard qualifies. Guided after 5 clean hexes. Sells both Lumi’s and the crew’s bales | 400 | 40 |
| Home Workshop | Upgrade home base to level 2 | 1,500 | 40 |
| Wend Bridge | On a fresh landing, clean 1% of West Bellford and repair the crossing. Reach 2% on each bank before leaving town | — | 25 |
| Garden Row yard | Walk to base 2, clear 1 local hex, buy a bench and Bot Bay | 600 | 20 |
| Garden Row Scoopie | Build the third Scoopie, then finish 4 local hexes together, including the first | 274 | 44 |
| Garden Row wake | Recover the lift coil and receive 3,000 cubes and 100 Parts | 600 | 30 |
| Mk I rocket | Spend the wake gift on the launch pad at Garden Row | 2,000 | 100 |
| Gantry Works yard | Fly to base 3, clear 1 local hex, buy a bench and Bot Bay | 600 | 20 |
| Gantry Works Scoopie | Build the fourth Scoopie and bring this yard to 4 clean hexes | 370 | 52 |
| Weigh Station | Clear at least 90% of one outpost hex and repair its scale | 450 | 26 |
| Gantry Works wake | Recover hull plates and receive 150 Parts | 2,400 | 42 |

- A pure bale doubles material value. A 90–100% fill multiplies value by 1.5. Together they pay 3× before other modifiers. The meter includes incoming pieces and highlights their share of the bar. A held manual scoop pauses for at least 0.42 seconds on entering the perfect band. Pressing locks in the displayed amount. A single overshoot up to 9% of capacity or 1.53 units, whichever is smaller, still earns the base price. More earns ×0.8. A bale Lumi presses never makes less than the same load thrown in loose (×1.3, `dump.mult` in `data/patch.json`), so ordinary and overstuffed bales make ×1.3. Crews and machines are not graded and keep ×1. Every overfill counts toward the lumpy bale achievement. The auto-growth Clean level lists 25 cubes. Growth after cleanup runs on the planet.
- On Verdance the early Haul Bug plan needs Salvage Logic and four clean hexes. It arrives after **420 seconds of play since the first robot** or sooner if Landing Yard has two working cleaners and six reachable, unclaimed bales. The Bot Bay sells the driver for the usual price. Lumi can keep cleaning the marked block and decide when to hire. Reaching the Haul Bug objective, base level 3 or an existing Haul Bug bypasses the last two conditions. Fast players should see the plans by the next research tick after the objective starts. Test a reload at this step.
- Check that the Bot Bay pays 150 cubes and 55 Parts once, including after a save and reload. This covers the entire first Scoopie even when building the Bay used the last cube. Same-type builds scale by 1.35 per robot for cubes and 1.2 for Parts. Round each price up after scaling. Bench upgrades also round each level up, including bulk buys.

### Busy Landing Yard · December 12

A fresh automated input walk with `--walk-opening-crew --walk-opening-assist --walk-opening-early-haul` at 4× bought both Scoopies through the Bay. Juno offered hauling at 672.9 game seconds with four cleared blocks and nine bales waiting. At 687.1 seconds the first Haul Bug cost 400 cubes and 40 Parts. Its first home sale was worth 30.66 cubes. Ten real clears advanced to the Workshop with a single driver. This tests players cleaning alongside their crew. The scripted walk hit 89 of 89 answered timing cues, so measure human pacing separately.

### The first sale and the next six blocks

Fresh 4× controller scripts with a 320 ms response to the press cue earned both Scoopies, one Haul Bug and the Workshop objective. The two initial walks confirmed the first bale bonus without a sale rate, then a rate based on the driver's first payment alone. The interval below starts when the script begins waiting after the purchase menu. The Workshop still costs 1,500 cubes and 80 Parts.

| Early choice | Hired at game second | First sale | Wait after menu | Longest gap on final sweep | Workshop objective |
| --- | ---: | ---: | ---: | ---: | ---: |
| Scoop Speed before the bigger chest | 771.5 | 29.06 cubes | 11.7 s | 128.3 s | 18.7 min |
| Chest first | 687.8 | 32.10 cubes | 7.4 s | 83.7 s | 17.6 min |
| Speed first, then two tools after hiring | 761.4 | 31.43 cubes | 7.4 s | 116.3 s | 17.1 min |

The third walk paid 110 cubes at the workbench and kept all 58 Parts. Lumi made 737 pickups and pressed 39 bales during the last 244.2 seconds to the tenth clear. A driver made 13 more sales. On a voluntary workbench visit while the ten-block job is active, the first extra grab can now come into focus once a driver is earning. Closing the bench leaves the next street marked. No purchase is automatic.

In the slower stretch Lumi and both Scoopies worked on separate blocks. A Scoopie finished the tenth while 37% of the junk remained in the block Lumi was working on. The card now shows partial progress on that next segment without advancing the paid count. The first walk also exposed four messages in 30 seconds near the Bay. After pausing hidden messages the chest-first walk peaked at three with no bursts.

Use `--walk-opening-pad --walk-opening-rhythm --walk-opening-reaction-ms=320` with the assisted early hire. Add `--walk-opening-direct` for the chest-first route. To measure a separate choice after the first automatic sale add `--walk-opening-haul-tools` and check the debits for Scoop Size I and Chest Size II at the bench. Loose bales, the crew's choice of streets and the timing of a Perfect press can differ between runs. These are observations from scripted inputs. Human pacing and how readily people discover the optional upgrades remain open.

### December 12 departure comparison

The [small-globe departure test](../tests/test_verdance_departure.gd) kept a single earned balance through the six bases and paid Mk V. With Lumi working alongside the crew on the final stretch, readiness came at 162.4 simulated minutes with 1,303 of 8,680 blocks clean. With the crew finishing alone it came at 168.5 minutes and 1,396 clean blocks. These are both below the 210–300 minute active-play target. This fixture uses a deterministic purchase schedule and omits full-scale navigation. Time first-time players through departure and immediate return on the actual globe before using these numbers to adjust costs.

### Feedback as the scoop speeds up

`test_job_fx.gd` runs the pickup animation at five simultaneous locks, 21 times a second. Watch a continuous two-second sweep of 210 pieces. The first 12 models should travel all the way to Lumi. As the scoop fills, small lights carry the overflow along the same arc, without adding more beams or flashes. At the starter rate each take still uses the actual model. The test feeds the effect directly and measures visual arrivals. The separate inventory timers still own payment, volume and XP.

At ejection, one line reports what the press achieved. The fill and purity bonus combine with the active streak, so a single-material Perfect bale reads ×3, or ×3.45 at a 15% streak. A final bite within the grace margin still counts toward the collection without showing a false penalty. The press leaves cash unchanged. Only a sale shows the credited amount, including the town and upgrade bonuses. The economy, handoff, sale, effects, press, opening and resume checks passed 58 tests and 757 assertions.

### A reason to keep sweeping while crews run

At 102.3 game minutes on the normal-speed route, Lumi had pressed 144 Perfect bales but only one Pure bale. One buried part and 11 metal-heavy bales would also have fallen short of a top-tier order. The previous board could roll all three slow requests at the same time, with neither a deadline nor a new slot until one paid out.

The full first-flight run ended with just one Pure bale in 902 manual presses. A normal five-lock pulse can mix materials before the player has time to react. Buying the Mk IV Request Board now gives the existing bale button another use. With an empty chest and the scoop aimed at ground scrap, press once to take one bite per lock, all of the first material. Small pieces disappear, heavy pieces lose only the amount actually lifted, and the bale still needs selling. The board shows the current binding until the first success and again while a Pure job is active. Holding Scoop keeps the regular speed and mixed loads.

A fresh board now posts two everyday requests and one specialist request. Everyday jobs count pickups, completed hexes or bales. The new shared job adds Lumi’s bales and the crews’ bales pressed **after** the request was posted. Selling them does not count them twice. The four tiers ask for 8, 16, 30 or 54 bales and pay 25, 40, 60 or 90 Parts. The board avoids repeating the just-claimed job if another eligible one is available. Current requests and earned rewards remain in place on existing saves.

The six-base save advanced from 497 manual and 545 crew bales to 582 manual and 719 crew bales in 580 game seconds. At that observed combined rate a 54-bale request would take about two minutes. The board was not installed on that input route. This is an estimate from the two counters. Check posting, credit through Continue and a single notice for simultaneous completions with `test_events.gd` and `test_requests_board.gd`.

### The first purchase

Juno points to Chest Size as soon as the first load pays for it. The bench selects the matching row. Any upgrade still counts, and the next two unloads advance the same three-load goal. If the player already owns Chest Size, those loads point toward the Baler.

| First choice | Loose loads before pressing | Baler | Juno repaired | First Scoopie |
|---|---:|---:|---:|---:|
| Scoop Speed, then Chest Size | 21 | 3.0 min | 5.4 min | 6.5 min |
| Chest Size first, first walk | 9 | 1.6 min | 4.8 min | 5.9 min |
| Chest Size first, new guidance | 9 | 1.6 min | 4.8 min | 6.0 min |

These are three headless input walks at 1× game time, from new saves with the intro skipped. The last run reached the first purchase at 27.5 seconds and checked the route against the current objective 17 times. The walker knows where to aim. It used simulated stick, trigger and D-pad inputs. A physical controller and player timings remain to be checked.

```sh
godot --headless --path . -- --fresh --orbit --no-intro --walk-opening --walk-opening-pad --walk-opening-direct --time-scale=1 --save-dir="first_$(date +%s)"
```

Replace `--walk-opening-direct` with `--walk-opening-full` to take the other upgrade first. Omit `--walk-opening-pad` to exercise keyboard and mouse.

### Reading the press cue

The controller driver can respond to the actual HUD instead of stopping only when the load is almost full. It checks the band, the bound button, focus and the visible panel, excludes radio and fades, holds the scoop for another 220 ms after noticing the cue, then releases and uses the normal press. The buried-part check still walks to a detector signal before pressing. The reaction delay is a test setting. This run used virtual controller events and a headless HUD, so it measures the logic that a player sees, without assessing physical controller latency.

```sh
godot --headless --path . -- --fresh --orbit --no-intro --walk-opening --walk-opening-pad --walk-opening-direct --walk-opening-rhythm --time-scale=1 --save-dir="rhythm_$(date +%s)"
```

Before changing the first Perfect reward, the two separate 1× Chest Size runs reached the Baler at 1.6 minutes. The ordinary driver made five Perfect bales out of 23 by the first Scoopie. Following the check, it made 24 out of 25, including all 21 cues it answered. One bale went over, within the grace margin. Just Right unlocked. The 25 loads had 437.4 in combined face value. Only 16 were sold, so this number cannot be read as cash earned. Juno took 5.3 minutes and the first Scoopie 6.5, with 108 cubes and 58 Parts left. Loose salvage, routes and finds differed across runs.

A keyboard check with the same delay reached Juno in 16 sales at 5.1 minutes and the first Scoopie at 6.4. All 18 answered cues landed inside the band, with 21 Perfect out of 24 presses overall.

The third sale now pays the existing 40-cube Perfect goal once if the player has already earned it. The objective card shows the amount in place of DONE. Selling three ordinary bales still powers the base and leaves the Perfect reward available later. On a fresh 1× controller run, three Perfect bales left 104 cubes at power and 54 after the tower. Juno took eight sales and 3.4 minutes. The first hire took 5.0 minutes with 20 Perfect bales in 21 presses, including all 16 answered cues. The player still had 13 unsold bales when the crew began. See [the live comparison and finite field](qa/verdance_opening.md) for the effect on remaining work.

### Earned route checks

Run `python3 tools/check_opening_economy.py` from the repository root after balancing. It models the first unload from JSON and checks that the chest is available, the Bot Bay kit covers the first Scoopie, and the Garden Row wake funds the rocket.

For a full input walk, use a new save directory on each run. The walker tests the intro controls, buys Scoop Speed before Chest Size, earns the money again and continues through the first independent Haul Bug sale.

```sh
opening_save="opening_$(date +%s)"
godot --headless --path . -- --fresh --orbit --intro --walk-opening --walk-opening-full --walk-opening-crew --time-scale=4 --save-dir="$opening_save"
```

The full variant uses normal rewards and skips reloads. Check the log for `[walk-opening] PASS` and the first home sale. The walk uses the crew's play clock, which pauses while loading. Each `ledger` line lists balances after the purchase and cumulative dumps, bales, grades, sales and clean hexes. The shorter `--walk-opening-crew-only` variant stages the starting conditions and purchase budgets, so exclude it from affordability comparisons.

Continue the same save to measure the route from the Workshop to Garden Row. This run advances the save. It leaves the player's inventory intact during the walk and will fail if the controls cannot reach a destination.

```sh
godot --headless --path . -- --orbit --no-intro --walk-opening --walk-opening-full --walk-opening-garden --time-scale=4 --save-dir="$opening_save"
```

Continue the Windpump save for the first rocket flight. This test checks the actual wallet debits for the rocket and outpost while the crews keep selling. It clicks Fly, follows the failed climb without skipping and checks that the damaged frame is saved at Gantry Works. There, the walker pays for a new crew, clears the marked outpost, repairs it and wakes the Gantry Crane.

```sh
godot --headless --path . -- --orbit --no-intro --walk-opening --walk-opening-full --walk-opening-gantry --time-scale=4 --save-dir="$opening_save"
```

For Signal Heights, Fairground and Stack Works, continue the Gantry save in order. Each route number names one destination and uses the previous wake as its starting point. The walker buys Tower II, the Research Desk, Scoop Beam, the Mk II rocket and base level 3 through the Gantry workbench. It checks the price of the next yard before buying optional fleet upgrades. The final leg tests buying shared upgrades before earning the Mk III rocket and base level 5.

```sh
for order in 4 5 6
do
    godot --headless --path . -- --orbit --no-intro --walk-opening --walk-opening-full --walk-opening-route="$order" --time-scale=4 --save-dir="$opening_save" || break
done
```

After a successful Stack Works wake, continue that save to earn the launch, install Mk V and fly to Ochre and back. The walker follows the live clean percentage, spends through the local Bot Bay and pays for the drive on the rocket's system map. At each whole percentage and major purchase it saves, reads back the qualifying counts and prints an `[earned-drive] checkpoint` line. Copy the isolated profile folder at those lines for separate recovery points. Reusing the command continues the latest save.

```sh
godot --headless --path . -- --orbit --no-intro --walk-opening --walk-opening-full --walk-opening-drive --time-scale=4 --save-dir="$opening_save"
```

The `[opening-garden]` lines include elapsed game seconds, both banks' counts and separate sale totals for Bellford and the current destination. The delivery check requires a local Scoopie to produce bales and a local Haul Bug to sell. Income from another base can help pay for the machines, but cannot pass the delivery check.

The walker can hire a second Haul Bug at home for 540 cubes and 48 Parts before upgrading its tools. Robot prices rise across the planet. Garden Row's optional hauler costs 729 cubes and 58 Parts as the third Haul Bug, bringing the local bill through the wake to 2,203 cubes and 152 Parts. With only one home hauler, the same yard costs 2,014 cubes and 142 Parts.

In the separate eight-minute backlog test in `tests/test_bellford_crew.gd`, 95 identical bales worth 10 units each started at the east ramp. Mk I haulers started at home. No one added more bales or helped with deliveries. One Haul Bug sold 18, one with an extra fork slot sold 21, and two sold 36. The test counts loaded and waiting bales separately from sales. The extra home hire was the faster way to clear this specific queue.

One four-times-speed walk on seed 4471 repaired Juno at 6.3 game minutes, hired Scoopies at 7.5 and 12.8, and hired a Haul Bug at 23.5. It took another 18 seconds to deliver a load. The player had made 17 bales, including nine perfect ones, and sold ten. Two detector finds helped pay for the second Scoopie. The crew reached the Workshop objective with 11 clean hexes.

We continued that earned save from autosaves while testing fixes. These are game-clock checkpoints across several runs. No money, inventory or progress was added between saves.

| Game minutes | Checkpoint | Cubes left | Parts left |
|---:|---|---:|---:|
| 25.5 | Bought the Workshop, Lift Strength II, Scoop Speed II and Chest Size III | 830 | 10 |
| 29.5 | Repaired the bridge after 16 west clears | 2,568 | 57 |
| 43.9 | Finished nine east clears, with 18 already clear in the west | 6,912 | 537 |
| 50.3 | Bought a second home Haul Bug with 112 bales waiting | 8,222 | 625 |
| 50.7 | Reached Scoop Size III, Scoop Speed V, Chest Size VI, Scoop Width III and Tread Speed II | 6,086 | 625 |
| 60.7 | Finished 32 west clears and 11 east clears | 11,682 | 1,263 |
| 66.1 | Reached Garden Row on foot | 16,664 | 1,267 |
| 67.5 | Finished the first local block | 17,207 | 1,342 |
| 68.3 | Built the local bench and Bot Bay, hired a Scoopie and a Haul Bug | 15,988 | 1,222 |
| 68.9 | Confirmed local bale production and the first local sale | 20,688 | 1,222 |
| 71.3 | Finished four local blocks and woke the Windpump | 25,415 | 1,421 |
| 71.6 | Built the Mk I rocket at Garden Row | 24,215 | 1,321 |
| 72.6 | Regained control beside the damaged rocket at Gantry Works | 26,193 | 1,325 |
| 74.0 | Cleared the first block, built the bench and Bot Bay, hired the two local robots | 27,674 | 1,268 |
| 74.6 | Confirmed local production and a sale at Gantry Works | 28,273 | 1,270 |
| 76.8 | Finished four local blocks at Gantry Works | 32,647 | 1,414 |
| 78.6 | Cleared the outpost block to 90% and paid for the scale | 35,231 | 1,441 |
| 79.4 | Woke the Gantry Crane, fitted the hull plates and received the Tower II objective | 33,965 | 1,554 |
| 80.2 | Paid for Tower II and the Research Desk and completed Scoop Beam | 32,087 | 1,440 |
| 80.4 | Upgraded the rocket to Mk II and the base to level 3 | 18,970 | 944 |
| 80.6 | Bought four fleet upgrades and kept the 12,028 cubes and 225 Parts needed at Signal Heights | 17,745 | 744 |
| 81.8 | Arrived with the repaired hull intact | 20,554 | 764 |
| 83.7 | Confirmed local production and the first sale at Signal Heights | 23,715 | 790 |
| 86.2 | Woke the Signal Mast and recovered the star chart | 38,597 | 1,105 |
| 89.1 | Earned enough for base level 4 at Signal Heights | 62,303 | 1,359 |
| 89.5 | Paid 60,000 cubes and 140 Parts for base level 4 | 11,860 | 1,226 |
| 90.1 | Arrived at Fairground | 14,663 | 1,246 |
| 91.5 | Hired the sixth Scoopie and sixth Haul Bug | 16,675 | 1,138 |
| 92.0 | Confirmed local production and a sale at Fairground | 25,017 | 1,156 |
| 93.9 | Finished the fourth block at Fairground | 51,084 | 1,316 |
| 94.4 | Woke the Big Wheel and recovered the Fuel Cell after Continue | 22,320 | 1,498 |
| 94.8 | Bought five fleet upgrades at Fairground | 34,728 | 1,310 |
| 96.5 | Earned the price of the Mk III rocket | 105,890 | 1,454 |
| 96.7 | Paid 100,000 cubes for Mk III at the Fairground workbench | 24,458 | 1,467 |
| 101.5 | Earned enough for base level 5 | 150,028 | 1,888 |
| 101.7 | Paid 150,000 cubes and 60 Parts at the same workbench | 20,745 | 1,840 |
| 102.4 | Landed at Stack Works | 29,059 | 1,867 |
| 103.3 | Cleared the first block at Stack Works | 60,183 | 1,970 |
| 103.8 | Paid for the workbench, Bot Bay, seventh Scoopie and seventh Haul Bug | 59,932 | 1,767 |
| 104.3 | Confirmed independent local production and the first sale at Stack Works | 99,727 | 1,791 |
| 106.0 | Completed the fourth local block | 210,797 | 2,004 |
| 106.3 | Paid 200,000 cubes and 60 Parts for the Tall Stack and fitted the thrusters | 38,737 | 2,347 |

The east bank took 13.8 game minutes of cleanup after the crossing. This run still had the earlier guide that turned back toward the ramp. On the return, the updated guide stayed on one block through the last piece. Consider spending some of the first Workshop balance on Scoop Size before crossing.

The final 11 west clears took 10.0 game minutes after the second Workshop visit. Lumi pressed 41 bales and the home crew sold eight loads. The longest interval between clears was 143 seconds. The walker repeatedly gave up on an eight-second detour around the shops during this stretch. It now allows more time to get around long rows of buildings.

Lumi walked 1,718 m in 319 game seconds to enter Garden Row. The guide stayed on course and WREN spoke at halfway and near the sea. Bellford cleared four more blocks and sold four loads while Lumi travelled. The first Garden Row block took 78 seconds. Within 39 seconds of hiring the local hauler, the local Scoopie had pressed a bale and the hauler had sold a load for 1.69 cubes. The table shows whole balances from all income sources. The last three clears took 131 seconds. At the Windpump save, the local Scoopie had pressed five bales, the local Haul Bug had sold 23 bales in ten loads, and the objective had moved to the rocket.

The first rocket charged 2,000 cubes and 100 Parts. The unskipped flight ended with the ship damaged on the Gantry Works pad. The first local block took 65 game seconds. A Scoopie and Haul Bug cost 370 cubes and 52 Parts, then 985 cubes and 70 Parts. The local crew produced and sold within 35 seconds. Haulers also take bales pressed by Lumi, so a first load can include earlier work.

The Gantry outpost started at 0% clear. The guide outlined the same block as the sign. After 57 seconds of cleanup and nine more bales, the card showed the repair price. Paying 450 cubes and 26 Parts repaired the scale. The frame stayed bent until Lumi woke the crane. At the resulting save, the Gantry crew had made nine bales and sold 35 in nine loads. The full local bill including the optional hauler was 4,805 cubes and 210 Parts before the 150-Part wake gift.

At Gantry, the five required upgrades cost 20,650 cubes and 620 Parts. With four Scoopies already working, Pick-up speed I cost 110 cubes and raised their combined pickup rate from 1.764 to 2.029 junk units per second. The Mk II model cost 900 cubes and 200 Parts and raised it to 3.043. These are rates while cleaning, excluding movement. A further 100 cubes raised the four Haul Bugs' ground speed from 3.96 to 4.44 m/s and 250 cubes added a seventh fork slot. The next local Scoopie at Signal Heights inherited both upgrades and worked at 0.761 units per second. The new pair produced and sold within 35 seconds.

Check Juno's crew line at Gantry Works, Signal Heights and Fairground. Once the local crew can both clean and haul, Juno can suggest Pick-up speed or the Mk II model at the Bot Bay. Each tip can play once. The price must leave enough for the wake and any outstanding Gantry outpost repair. If still short of a single Part or cube at the start of the last block, the normal town line should play. The mission marker stays on cleanup.

At Signal Heights, the 21,403-cube shortfall for base level 4 took 176 game seconds to cover. Lumi pressed 30 bales while the crews worked. The longest gap between local clears was 60 seconds. The bill at Fairground including both hires and the wake came to 41,067 cubes and 277 Parts, so the walker deferred optional fleet upgrades. The new crew produced and sold within 33 seconds. Its first sale brought in 5,474 whole cubes.

The first Fairground approach timed out at a corner. Replaying the autosave from seven game seconds before the fourth clear finished that block at 94.2 minutes and reached the Big Wheel by keyboard in 16.5 seconds. The replay used the same crew and earned inventory. Its balances include a different set of sales between the fourth block and the wake.

A separate replay started from the last autosave during the failed turn. Keyboard movement took Lumi from 21.8 m to 5.3 m from the Big Wheel in 4.8 game seconds. Pressing E charged exactly 38,000 cubes and 82 Parts. Steering the test walker more frequently around corners was sufficient. The route needed no change to player collision or interaction range.

At Fairground, 175 bales were waiting across five staffed bases. A second level of Pick-up speed, Haul Bug speed and fork capacity, the first Bale quality level and Mk II Haul Bugs together cost 3,396 cubes and 200 Parts. Six cleaners went from 4.564 to 5.160 units per second of active pickup. Haul Bug speed rose from 4.44 to 6 m/s and capacity from seven to nine bales. While saving for Mk III, Lumi pressed 15 bales in 101.5 game seconds. A rain shower also awarded about 12,600 cubes, so a dry run may take longer.

After Mk III, Lumi pressed another 43 bales in 289.7 game seconds to reach base level 5. The longest gap between local clears was 62.6 seconds. Both purchases led to the correct row on the Fairground workbench. The first block at Stack Works took 58.3 seconds. The two machines and two hires cost 3,931 cubes and 230 Parts before the wake.

The Stack Works crew produced and sold within 32 game seconds. The first delivery included player bales and paid 24,342 whole cubes. The next three blocks took 103.3 seconds and 16 more presses. A second shower paid about 26,510 cubes. Without it, this route would have needed another sale before the wake. At the sixth wake the local hauler had delivered 29 bales in ten loads and the new cleaner had made four. The save contained all five rocket pieces and 402/8,726 eligible hexes. Reaching 15% at that map size needs 1,309, leaving 907 to go.

For departure, compare the live `planet` counts in the walk log or `orbit.crew_regions.pct` in the save. The first home sale had 11/8,864 qualifying hexes, the Windpump 54/8,842, Gantry Crane 91/8,813, Signal Mast 147/8,769 and Big Wheel 236/8,757. As towns load, ground occupied by their buildings drops out of the denominator. At the Big Wheel the career counter showed 251 clean hexes, 15 more than the launch calculation accepted.

The walker skips the intro after checking the controls and seeks the nearest visible junk. It can locate already generated Parts up to 150 m away, well beyond the initial 16 m detector range. It still has to walk to each one and dig. In an earlier walk on the same seed the average straight-line distance from a filled chest to the bin was about 8 m, or 11 m to the scale after baling. The short-trip projection below uses 20 m round trips to show how much this choice alone matters. Real play also includes learning, aiming and exploring.

### Normal-speed input walk · December 11–12 Central

One profile earned this route with `--time-scale=1` and the [opening walker](../tools/walk_opening.gd). Minutes are the game clock. The walker uses the controls, aims quickly and knows where to search. It buys tools, clears jobs and pays the normal prices. The bridge and Gantry segments restarted from the last paid checkpoint after the driver missed an approach. Earlier attempts and time loading are excluded. The run spans builds, including fixes to steering and the manual press. This measures a fast scripted route. The 210–300 minute target still needs human playtests.

| Game minutes | What happened | First local sale after the hauler |
|---:|---|---:|
| 6.5 | First Scoopie at Landing Yard | |
| 10.6 | Second Scoopie | |
| 20.5 | First Haul Bug | About 16 s |
| 26.3 | Repaired the bridge | |
| 38.4 | Ninth east block | |
| 48.4 | Both banks ready, 32 west and 11 east | |
| 58.8 | Garden Row’s Windpump recovered | 35 s |
| 59.5 | Failed climb ended at Gantry Works | |
| 65.6 | Gantry Crane recovered | 32 s |
| 71.3 | Signal Mast recovered | 33 s |
| 76.8 | Landed at Fairground | |
| 84.0 | Big Wheel recovered, 258 of 8,757 eligible blocks clear | 149 s |
| 90.4 | First block cleared at Stack Works | |
| 91.4 | First independent sale at Stack Works | 29 s |
| 93.6 | Paid 200,000 cubes and 60 Parts to wake Tall Stack, recovered the thrusters and earned 400 Parts | |
| 95.5 | 437 land blocks clean, 5% | |
| 100.4 | 525 blocks clean, 6% | |
| 100.9 | Paid 4,500 cubes and 700 Parts to upgrade all eight Scoopies to Mk III | |
| 104.7 | 611 blocks clean, 7%, with 1,460,465 cubes and 3,513 Parts | |
| 108.8 | 701 of 8,726 land blocks clean, 8% | |
| 109.2 | Upgraded all Haul Bugs to Mk III, with 3,499 Parts left | |
| 109.3 | Hired another hauler at Stack Works | |
| 112.6 | 786 blocks clean, 9% | |
| 116.5 | 873 blocks clean, 10%. Stack Works had made 32 sales | |
| 120.4 | 962 blocks clean, 11% | |
| 124.3 | 1,050 blocks clean, 12% | |
| 124.6 | Took the Scoopies to Mk IV with 4,315 Parts left | |
| 127.6 | 1,137 blocks clean, 13% | |
| 130.9 | 1,223 blocks clean, 14% | |
| 134.0 | 1,309 blocks clean, 15%. Map open with 9,383,876 cubes, 6,122 Parts and 55 local sales at Stack Works | |
| 134.4 | Bought the drive for 1,200,000 cubes and 300 Parts, launched to Ochre and immediately flew back | |

The final leg started at 93.6 minutes on `f4011bbc`. The eleven cleanup intervals to 15% contained 405 manual presses, and the longest gap between local block clears in any interval was 54.5 seconds. The last one percent took 187 game seconds with 35 presses and two home sales. This profile never bought the optional Request Board.

Both unskipped legs reached the correct pad and saved the ship beside Lumi. The loader marked the outbound flight as First Orbit and cleared that state before the return. One record remained in both the profile and Codex. The return save had six bases, Mk V, 1,318/8,726 clear, 16 robots built, 33,169 pieces scooped, 902 personal bales (240 Perfect, one Pure) and 1,247 crew bales. Ochre was still at 0/5,499. The launch used the earlier upgrade rules. See [the later equipment replay](qa/ochre_kit.md) for the separate inherited Lift trial.

With six wakes, 403 of 8,726 eligible blocks were clear and the flight card called for 906 more. Eligibility changes with base construction.

The driver deliberately stands still for the first local sale to verify independent work. Players can keep scooping during that time. Fairground's first pile was just 49 metres away. The route treated buildings as occupying entire blocks. The driver made a long detour instead of taking an open street. Compare loaded and empty routes against the shoreline and building footprints before changing a robot's speed.

At Signal Mast, nine personal sales and 274 automated bales left an early ten-sale job on the HUD. The copied checkpoint now points to the next base. Money earned by a crew can pay for that upgrade. The remaining personal sale is still worth 80 cubes and pays once.

### December 12 replay through the sixth base

One ongoing save followed the controller route at normal simulation speed with a 320 ms response delay on press cues. The walker knew where to aim and when to buy. These measurements help compare routes. A first-time player still needs to test the 3½–5 hour departure target.

| Campaign checkpoint | Game minutes | First independent delivery after hiring a local hauler |
|---|---:|---:|
| Landing Yard, first and second Scoopie | 5.4 and 7.8 | |
| Landing Yard, Haul Bug | 15.2 | |
| Bridge repaired | 19.9 | |
| Both riverbanks ready | 40.6 | |
| Garden Row, Windpump | 51.9 | 50 s |
| Gantry Works, Crane | 59.1 | 37 s |
| Signal Heights, Mast | 64.9 | 38 s |
| Fairground, Big Wheel | 71.6 | 37 s |
| Mk III paid at Fairground | 74.3 | |
| Stack Works, touchdown | 78.2 | |
| Stack Works, automated delivery | 80.1 | 34 s |
| Tall Stack repaired for 200,000 cubes and 60 Parts, Rocket Thrusters recovered | 82.5 | |

Fairground took 37 seconds to deliver its first load, down from 149 in the earlier walk. At the Big Wheel, 201 of 8,757 eligible blocks were clear, compared with 258 at the same point previously. When the sixth base woke, 362 of 8,726 blocks were clear and the crew at Stack Works had recorded 13 sales. The flight still needed 947 more eligible blocks at that point.

Watch the first hauler offer in a blind playtest. The driver waited for ten cleared blocks. After the second Scoopie, it pressed 68 bales in 423 seconds before hiring a hauler, with a gap of nearly 150 seconds between two block clears. Check whether players notice the earlier offer and understand why their crew leaves bales on the ground.

The opening log at `9a62fbac` recorded a duplicate listener for the hiring cue. The current Juno guide replaces that listener when the optional tip becomes the active goal. The save continued through Fairground at `71cde243` and into Stack Works with the retired challenge removed.

### December 12 departure and return

The same 1× controller replay resumed at Tall Stack and reached **15% at 126.2 game minutes**. The last 947 blocks took 43.7 minutes. At 1,309/8,726 clear, Lumi had 10,980,564 cubes and 6,855 Parts. The map charged 1,200,000 cubes and 300 Parts for Mk V. Both flights played through. The return save at 126.8 minutes kept all six bases, the drive and 1,323 clear blocks.

The automated check passed (`active32/07_departure.log`). Its final leg scored 448 Perfect presses in 448 attempts and predates the optional Fabricator. Human completion time and the effect of buying the machine on the 3½–5 hour target remain unmeasured.

### Optional Bot Fabricator at Gantry Works

Waking the crane unlocks the [Bot Fabricator](../data/fabricator.json) under **Workbench → Upgrades → Base**. It starts paused. Use **Bot Bay → Fabricator** to change the default mix of two Scoopies per Haul Bug, start production or buy faster arms.

| Purchase | Cubes | Parts | Seconds per robot |
|---|---:|---:|---:|
| Fabricator | 5,000 | 200 | 120 |
| First upgrade | 20,000 | 200 | 90 |
| Second upgrade | 200,000 | 500 | 60 |

Each automated order costs the robot’s base price regardless of fleet size. **Keep in reserve** starts on. Production waits if an order would leave fewer than 12,500 cubes or 300 Parts. From the Tall Stack wake until Mk V is fitted, the cube reserve rises to 1,200,000. Manual purchases, including arm upgrades, can spend those savings. If the last automatic slot goes to a manual hire, the wallet immediately returns the actual cube and Parts payment for the displaced order. This works with the line paused. Continue also settles an older stranded payment once. A refund contributes nothing to earnings.

The Verdance line skips a model if no open yard has work for it. The next model still needs a nonzero share. A Haul Bug can meet a cleaner bringing in a load or collect a reachable unclaimed bale. With no eligible work the line keeps the wallet intact and checks again within two game seconds. The Bay says **Waiting for work** and drops the next order preview. A paid worker still ships. Manual hires and saved one-off orders take priority over the automatic mix.

The [4× Fabricator check](../tools/walk_fabricator.gd) passed with the Gantry wake, Bay, plans and funds staged. With an even mix, each Scoopie and Haul Bug pair cost 550 cubes and 70 Parts. The Landing Yard pair took 240.3 game seconds and sold four bales for 6.9 cubes. After the first upgrade, the Gantry pair took 180.0 seconds and sold three for 5.1 cubes. With the second upgrade, the Garden Row pair took 120.0 seconds and sold two for 3.4 cubes. All six workers appeared in the correct yard. The last three deliveries are visible in the Bot Bay with names, models and destination bases.

The first 4× run from the earned Gantry save continued through Signal Heights, Fairground and Stack Works at 65.6, 73.1 and 83.5 game minutes. It left 2, 5 and 10 automatic hires at those checkpoints. It also exposed a stale 3-to-1 mix on an unbuilt table in an older save. Seed the local recipe at purchase and leave an already purchased line alone.

A second copy of that save began with 27,370 cubes and 2,107 Parts at 59.1 game minutes. It verified the corrected 2-to-1 mix at purchase. Lumi started the line at 59.5 minutes. Manual purchases took the wallet down to 3,196 cubes before launch. Signal Heights still opened, its first pair sold a load within 38 game seconds, and its mast woke at 66.1 minutes. The builder had finished two robots and started a Scoopie. The save held 33,099 cubes and 1,351 Parts. Continue carried the order to Fairground and Stack Works. At 72.9 and 83.8 game minutes, the builder had made five and ten robots. The sixth wake left a crew of 24, 462/8,726 eligible blocks clean and 153,182 cubes and 2,262 Parts toward the final drive. Repeat with `--walk-opening-fabricator` on [routes 4, 5 and 6](../tools/walk_opening_route.gd), each on a copy of the preceding checkpoint.

Continue from that sixth wake with `--walk-opening-drive=first --walk-opening-fabricator`. On the 4× [flight check](../tools/walk_opening_drive.gd), the crew could afford Mk V by 7% at 88.9 game minutes. At 15% (1,309 of 8,726 blocks, 105.7 minutes) the wallet held 7,714,241 cubes and 2,754 Parts. The builder had delivered 19 of 35 robots. The flight reserve protected 1,200,000 cubes and 300 Parts from automatic spending until Lumi paid for Mk V at 106.0 minutes. All six yards, the paid drive and all 19 deliveries survived the first round trip. The Haul Bug in progress went from 56% to 75% and the reserve returned to 12,500 cubes and 300 Parts.

This scripted route hit 185 of 185 rhythm cues perfectly. It leaves a long stretch between affording the drive and clearing the last required streets. Time that stretch with a first-time player who explores, shops and misses cues before tuning the 3½–5 hour target. The older 1× route used a different crew and build, so the timing difference cannot isolate the builder's effect.

[Bot Bay controls](progress/gantry_fabricator_controls.png) and [arm upgrade](progress/gantry_fabricator_upgrade.png) show the live menus at 1280 × 720 with staged balances. The [gamepad audit](../tools/audit_fabricator.gd) reached all 210 control positions in seven languages across 100%, 125% and 150% interface scale. All seven default layouts fit the four-model roster without scrolling. At larger scales the view follows gamepad focus.

### Optional builder upgrades and the first town back

Add `--walk-opening-arms` to the funded route above. Use a fresh copy of the 83.8-minute Stack Works save. At 9% and 11% the Bot Bay opened directly on Build speed. The first extra arm cost 20,000 cubes and 200 Parts at 94.3 minutes. The next cost 200,000 cubes and 500 Parts at 99.0 minutes. Both kept the Mk V bill intact. Each offer also checks the next worker's cost and capacity. Skipping either leaves the cleanup marker in place. With only Parts missing for Mk V, follow Juno to scrap.

The upgraded line had finished 23 of 39 robots by the 15% checkpoint at 105.3 game minutes. The wallet held 7,782,261 cubes and 1,834 Parts. Lumi installed Mk V at 105.7 minutes. On return all 39 robots were present and the paid Scoopie advanced from 25% to 76%. The walker hit all 187 press cues perfectly. The earlier run with the original arms took 105.7 minutes to reach the cleanup checkpoint and had 19 automatic hires. Both runs used scripted inputs. The four extra workers arrived late in the survey and their impact on sustained restoration needs a longer comparison.

A separate run continued the earlier 35-robot save after its first round trip. During a 20-minute idle check at 8×, the crew moved from 1,326 to 2,682 clean blocks. After 16%, the card kept asking for a tenth personal sale while the crew grew to 45 workers. Automated sales must not increase Lumi's personal count. The updated card keeps the challenge available and uses a real unvisited destination from the local rocket menu.

| Reproduce on copies of the earned save at 4× | What happened |
| --- | --- |
| `--walk-opening-drive=return --walk-opening-fabricator` | The crew finished the survey at 1,397 of 8,726. The card pointed to Bus Depot. The flight played through, the landing saved and the builder delivered its 20th worker. The local task replaced the invitation. |
| `--walk-opening-drive=yard --walk-opening-fabricator` on the landing save | The first local block took 60.9 game seconds. Lumi paid for a bench and Bot Bay, then a Scoopie and a Haul Bug. The two workers made their own first sale within 45 seconds of hiring the driver. |
| Continue that same run | Four local blocks and seven local sales preceded the Last Bus repair. The wake cost 610,000 cubes and 160 Parts. At 111.0 minutes, the save held 1,639 of 8,688 blocks and the next destination was available. The survey denominator changes when a built site excludes ground under buildings. |

On fast runs, wait for the arrival site’s footprint probe to finish before exiting the test. A fixed 12 game seconds left collision queries in flight at shutdown. Waiting for the actual probe cleared the errors on the same landing.

The side-town run answered 21 of 21 press cues perfectly. Check whether first-time players notice the optional driver and understand that they can still fly to Ochre. At a restored yard, compare the last local street with [the active crew test](../tests/test_verdance_coverage.gd). It follows a cleaner beyond its old search distance, a sale by the same yard's driver and a return with no second payment. The [mixed crew check](../tests/test_remote_progress.gd) reverses hire order and compares earnings on the last partial load.

### Finish the four side towns

Starting with the Last Bus save, use `--walk-opening-drive=next --walk-opening-fabricator` once per town. Each leg continued a private copy of the previous save. The headless controller ran at 4× with a 320 ms response setting. Lumi followed the next flight, cleaned a block, bought the local bench, Bay, Scoopie and Haul Bug, waited for a real delivery, then finished the landmark. The other crews kept working throughout.

| Landmark | Total game minutes | Planet blocks | Local blocks and sales | First sale after Haul Bug | Repair in cubes and Parts |
| --- | ---: | ---: | --- | ---: | ---: |
| Lighthouse at Lake Light | 115.1 | 1,937 / 8,658 | 4 and 6 | 40 s | 2,500,000 and 230 |
| Tower Crane at Crane Court | 120.1 | 2,351 / 8,614 | 5 and 11 | 37 s | 9,800,000 and 320 |
| Hill Tank at Tank Hill | 126.1 | 2,887 / 8,584 | 4 and 10 | 38 s | 39,000,000 and 440 |

The builder had delivered 24 workers after Lake Light, 26 after Crane Court and 27 on arrival at Tank Hill. The crew lit the Cradle beacon during landing checks. The transmission finished, controls returned and the player could save and start the final crew. The route ended with all ten towns awake, 33.63% cleaned and a further land target. The walker hit 23, 28 and 20 perfect presses respectively and missed two cues at Tank Hill.

A useful first-time playtest here is whether the four repairs feel distinct. By the Hill Tank the pilot held over 312 million cubes before a 39 million purchase. Raising costs alone could leave a slower crew waiting. Compare the time spent choosing upgrades, finding the next street and watching the crew work with each base’s payoff.

### Check the gap between estimates and earned saves

The [pace model](../tools/verdance_pace.py) estimates 114.3 minutes to Gantry Works. The scripted controller reached it at 59.1 minutes, before buying the Fabricator. The regular route with manual hires estimates 197.6 minutes at Stack Works and the early controller run with upgraded arms took 83.8. Different early shopping, pressing, navigation and crew assumptions affect these comparisons. See the [single-arm estimates](#when-the-first-robot-arrives) for the effect of the reserve.

For a controlled comparison, start three 1× runs on copies of the same Gantry save. Use identical manual hires, model upgrades and routes. Leave the table unbuilt in one, start the standard line in the second and buy both arms in the third. At each base, at departure and 20 minutes after returning, record manual and crew sales separately, waiting loads, reserve pauses and new hires. In a separate fresh human playtest, record time spent reading, navigating, buying and learning to press. Check the interval between meaningful new actions, especially after the drive is funded.

### First comparison at normal speed

Two scripted controller runs at 1× started on copies of the same earned Gantry Works save at 59.1 minutes, with 27,370 cubes and 2,107 Parts. Both used the same manual purchases and a 320 ms press response. One bought the Fabricator for 5,000 cubes and 200 Parts and started its default mix with the reserve on. Neither bought an arm upgrade. This pair predates the new first-visit selection in the Bay.

| At Signal Heights | Manual hires only | Manual hires plus builder |
| --- | ---: | ---: |
| Balance just before the flight, cubes / Parts | 8,100 / 1,495 | 2,975 / 1,265 |
| First independent local sale | 39 s | 38 s |
| Local sales by mast repair | 13 | 12 |
| Game minutes at mast repair | 64.9 | 65.0 |
| Cleared blocks across Verdance | 128 | 132 |
| Balance after repair, cubes / Parts | 35,273 / 1,581 | 31,264 / 1,235 |

Both crews cleared the four local blocks and paid 9,600 cubes and 59 Parts for the mast. The builder had delivered one Scoopie and reached 82% on a Haul Bug. Starting the line left less to spend at the next stop, but neither run stalled there. Both hit 36 of 36 Perfect presses. This measures a single scripted leg. The longer comparison with upgraded arms and the first-time human timing are still open.

A follow-up replay at 4× checked the new Bay controls from the same starting save. After purchase, the first visit selected the paused line. One controller confirmation focused Start and the next started building. The replay reached the mast at 66.1 game minutes with 35 Perfect presses, a delivered Scoopie and Haul Bug, and another Scoopie 15% assembled. This separate replay verifies controls and deliveries. Use the matched runs above for the timing comparison.

### Continue from the mast to Fairground

After the dispatch changes, resume the two 1× saves with `--walk-opening-route=5` and the same controller settings. Keep `--walk-opening-fabricator` on the builder run. Continue restored its single automatic hire and the next Haul Bug at 82%. Both scripts deferred optional upgrades and bought the local workbench, Bay, Scoopie and Haul Bug.

| Observation | Manual hires only | Manual hires plus builder |
| --- | ---: | ---: |
| Earning the balance for base level 4 | 113.8 s | 131.5 s |
| Bales pressed during that interval | 22 | 25 |
| Longest gap between local clears | 61.4 s | 54.1 s |
| Cubes / Parts after buying level 4 | 13,269 / 1,643 | 10,104 / 1,246 |
| Touchdown at Fairground | 67.3 min | 67.7 min |
| First independent sale | 37 s | 37 s |
| Blocks clear by the sale check | 172 / 8,757 | 184 / 8,757 |
| Cubes / Parts at that check | 30,365 / 1,553 | 29,154 / 1,127 |
| Remaining Big Wheel clears | 126.5 s | 118.8 s |
| Longest gap during those clears | 68.0 s | 50.3 s |
| Total game minutes at repair | 71.7 | 71.8 |
| Planet blocks after repair | 205 / 8,757 | 219 / 8,757 |
| Cubes / Parts left | 28,056 / 1,944 | 38,978 / 1,518 |

The first independent sale was worth 5,301.97 cubes with manual hires and 5,086.76 with the builder. Two sales had registered locally on each profile when the controller checked. The builder profile dropped below its 12,500-cube reserve after the player bought the level. The reserve applies to automatic hires. The player can still spend those funds directly.

Both crews cleared four local blocks and paid 38,000 cubes and 82 Parts to repair the Big Wheel. Both saves offered the Mk III rocket next. The builder had delivered five robots in total and reached 23% on a Scoopie. The manual run made nine local sales and three home sales. The builder logged eight and five respectively. The scripts hit 54 of 54 and 57 of 57 Perfect presses. These timings include different numbers of presses and sale arrivals. They cannot isolate the effect of one worker or predict a new player’s time.

### Fairground to Stack Works at normal speed

Continue the two Big Wheel profiles with `--walk-opening-route=6` at 30 fixed frames per second and 1× game speed. Keep the 320 ms press response and use `--walk-opening-fabricator` only for the profile with an active builder. Both players visit the Bot Bay for fleet upgrades before funding the 100,000-cube Mk III and level 5 at 150,000 cubes plus 60 Parts. The builder starts with a paid Scoopie at 23%.

| Observation | Manual hires only | Manual hires plus builder |
| --- | ---: | ---: |
| Waiting at the home yard before upgrades | 161 bales | 142 bales |
| Waiting locally | 0 bales | 1 bale |
| Saving for Mk III | 114.8 s | 106.3 s |
| Saving for level 5 | 118.0 s | 151.6 s |
| Longest gap between local clears during either bill | 58.2 s | 63.4 s |
| Bales pressed during those bills | 44 | 46 |
| Touchdown at Stack Works | 76.7 min | 77.4 min |
| First block clear | 62.5 s | 55.8 s |
| First independent sale check after hiring | 36 s | 35 s |
| Planet blocks at that check | 305 / 8,726 | 362 / 8,726 |
| Remaining Tall Stack clears | 114.1 s | 112.6 s |
| Total game minutes at sixth repair | 80.8 | 81.4 |
| Clean blocks after repair | 342 / 8,726 | 416 / 8,726 |
| Cubes / Parts after repair | 48,461 / 2,511 | 118,712 / 2,152 |
| More blocks needed for launch | 967 | 893 |

Both scripts pressed 79 Perfect bales and spent 200,000 cubes and 60 Parts on Tall Stack. Both earned the thrusters and moved to the first survey objective. The builder delivered five additional robots on this leg, ten since Gantry. It had a paid Haul Bug at 2% progress, with 24 of 98 fleet slots occupied. The builder run finished 0.6 game minutes later with 74 more blocks clear, 70,251 more cubes and 359 fewer Parts. These are two scripted routes with different jobs and sales arriving at different times. They do not establish a human completion time or a guaranteed return on the investment.

The initial manual attempt stopped 55 m from the Fairground workbench. The walker repeated alternating sidesteps, and its next steering timeout fired before it tried walking forward. After adjusting the controller, the rerun from the Big Wheel save reached the bench and paid for Mk III 18.1 game seconds after earning the price. No movement, collision or travel rules changed. The walker drives its own keys and does not verify that a player can follow Juno’s light.

The new drive check records time when the active order would be affordable except for the reserve. Use `--walk-opening-drive=first --walk-opening-fabricator --walk-opening-arms` on a copy of the builder’s sixth repair. The check starts after loading Verdance and stops before opening the flight. It verifies the full drive balance after each automatic payment. A manual purchase can still draw down those savings.

#### What a landmark pays

A wake gift is a one-time award. Previously it also counted as a sale
for the next minute and raised the production floor used for event and
request rewards. On the December 13 [campaign check](../tests/test_campaign_parts.gd)
a crew sold 6,000 cubes over 50 seconds. Signal Heights then awarded
12,000 cubes. The wallet and lifetime earnings reached 18,000. Production
remained 6,000 and the 30-second quote stayed at 3,600 through Continue.
After the sale aged out, the 90-second quote returned to its 40-cube floor.
These figures come from a controlled test. Existing saves retain prior
income history. The change applies to new gifts.

#### First reserve hold

On the same builder route, the first automatic payment after the sixth repair waited 122.7 game seconds behind protected savings. Crew sales continued. At 6% the wallet held 1,219,917 cubes and 2,756 Parts. The player could already afford the 1,200,000-cube and 300-Part drive. The remaining requirement was restoration.

The 6% checkpoint had 526 clean blocks. Crews reached 535 while Lumi returned to the Bay and bought the Scoopie model upgrade. The next 76 clears took 136.3 game seconds, with 24 presses and a longest local gap of 38.7 seconds. The full 6% to 7% interval took 159.4 seconds for 85 blocks. At 88.3 minutes 611 of 8,726 blocks were clear. Watch for a player mistaking the temporary pause in hiring for a halt in crew earnings.

#### Paying for faster arms

On the linked 1× controller runs, the two saves first showed exactly the same number of clean blocks at the 5% checkpoint. Both crews bought another local Scoopie after waking Stack Works.

| Checkpoint | Manual hires | Manual hires and builder |
|---|---:|---:|
| 437 of 8,726 cleared | 86.1 min | 82.3 min |
| Cubes in wallet | 897,550 | 235,865 |
| Parts in wallet | 3,178 | 2,169 |
| Time since waking Stack Works | 5.3 min | 0.9 min |

The builder came in with 74 more blocks already clean, so the difference includes gains from work before Stack Works. The manual crew had more time for deliveries. Its 4% to 5% interval took 274.8 seconds. It was still selling and cleaning during this stretch.

The builder route bought Mk III Haul Bugs at 91.2 minutes. At both 9% and 11%, the Bot Bay opened to the suggested arm. Arm II cost 20,000 cubes and 200 Parts at 93.6 minutes. Arm III cost 200,000 cubes and 500 Parts at 98.1 minutes. After fitting it the save held 977 clean blocks, 4,830,216 cubes and 2,969 Parts. Both purchases left the full drive price available. The walker knows when to visit the Bay. Check whether a first-time player notices both offers.

For a manual crew with Mk III Scoopies and Pick-up speed I, the 10% card can suggest Pick-up speed II. This costs 176 cubes and no Parts. It raises each Mk III cleaner's working rate from 1.217 to 1.376 units per second. The [purchase test](../tests/test_launch_jobs.gd) checks the upgrade at two bases, preserves the drive price and leaves requests and claims on the card. Owners of a Fabricator keep the next arm cue, even if the builder is paused.

The above runs started before the new **SAVING** label. The [controller audit](../tools/audit_fabricator.gd) checked the label, drive amount and restart help separately in 21 layouts at 720p. For the payment itself, the [wallet test](../tests/test_sale_feedback.gd) gives a Haul Bug a 100-cube load with 50 cubes above the reserve. A 150-cube Scoopie starts while the payment is in flight. All 36 frames at 30 Hz stay at or above the protected amount.

#### First normal-speed flight with both builder upgrades

At the 6% checkpoints the manual route reached 527 clean blocks at 91.1 minutes and the builder reached 526 at 85.6. Both bought Mk III Scoopies on their next visit to the Bay. The builder reached 12% at 99.7 minutes and paid 22,500 cubes and 2,000 Parts to upgrade 21 Scoopies to Mk IV at 100.0 minutes.

| Builder checkpoint | Game minutes | Clean blocks of 8,726 | Cubes | Parts |
|---|---:|---:|---:|---:|
| 13% | 101.3 | 1,135 | 5,937,572 | 1,836 |
| 14% | 102.8 | 1,222 | 6,768,367 | 2,207 |
| 15% | 104.2 | 1,309 | 7,405,667 | 2,621 |
| Orbital drive fitted | 104.5 | 1,329 | 6,381,117 | 2,394 |
| Back at Landing Yard | 104.6 | 1,331 | 6,425,425 | 2,851 |

There was one 122.7-second hold and 14 automatic charges between the sixth repair and 15%. All 14 left the full drive balance available. The map charged exactly 1,200,000 cubes and 300 Parts. Crew earnings continued on the way to the ramp. The headless walk observed takeoff, loading and touchdown in both directions, returned without requiring any work on Ochre and kept a single First orbit entry. All six main bases and 39 workers remained, including 24 built automatically. The paid Scoopie went from 25% at the end of the survey to 60% on return. The reserve fell back to 12,500 cubes and 300 Parts.

The last three percentage points took 96.7, 89.6 and 86.2 game seconds. The script knew its destination and hit 211 of 211 Perfect presses on the drive leg. The timings combine earned saves at 1× and exclude time outside active simulation. This is a fast route through the existing game. It leaves the 210–300 minute first-player target unverified. In particular, time the 18.6 game minutes between funding the drive and the opening of the map with someone who has to discover the upgrades.

#### An extra driver at Stack Works

The [Build next controller run](qa/verdance_reach.md#following-one-paid-order-from-stack-works) resumed the 81.4-minute builder save at 1×. The player ordered one Haul Bug ahead of the usual mix. Mk III applied to all 12 Haul Bugs, including the ones at other bases. The driver at Garden Row hauled 47 bales by the time the drive opened.

| Checkpoint | Game minutes | Clean blocks of 8,726 | Cubes | Parts |
|---|---:|---:|---:|---:|
| 12% | 99.9 | 1,049 | 5,457,902 | 3,157 |
| 13% | 101.4 | 1,135 | 5,929,807 | 1,479 |
| 14% | 102.9 | 1,223 | 6,566,355 | 1,937 |
| 15% | 104.4 | 1,309 | 7,902,889 | 2,389 |
| Orbital drive fitted | 104.7 | 1,331 | 6,753,939 | 2,169 |
| Back at Landing Yard | 104.8 | 1,332 | 6,764,252 | 2,573 |

The map charged 1,200,000 cubes and 300 Parts. The return saved all six bases and 39 workers. The paid Scoopie advanced from 18% to 61% and the reserve returned to 12,500 cubes and 300 Parts. The profile and Codex each recorded First orbit once. The walk knew the route and made 218 of 218 Perfect presses during this leg. Its 0.2-minute difference from the prior builder run cannot establish a speed benefit or predict a first playthrough. The new persistent Robot Command report was added while this run was underway. The [separate replay](qa/verdance_reach.md#following-one-paid-order-from-stack-works) checks that the assignment survives travel.

#### Checking survey handoffs and the return

The December 13 controller replay at `2af1025d` resumed the same 81.4-minute Stack Works save at 4×. It bought a local cleaner, ordered a Haul Bug, upgraded the builder twice and reached the next two surveys without losing the pickup target to a missing-piece warning. Dibs-26 hauled 43 bales at Garden Row. The drive reserve held new purchases for 138.3 game seconds. The run logged 14 automatic orders during cleanup.

| Checkpoint | Game minutes | Clean blocks of 8,726 | Cubes | Parts |
|---|---:|---:|---:|---:|
| 10% | 95.8 | 875 | 3,880,336 | 2,742 |
| 13% | 101.6 | 1,137 | 5,851,574 | 1,330 |
| 14% | 103.0 | 1,222 | 6,576,597 | 1,662 |
| 15% | 104.5 | 1,309 | 7,502,065 | 2,126 |
| Orbital drive fitted | 105.1 | 1,347 | 7,217,414 | 2,013 |
| Back at Landing Yard | 105.2 | 1,350 | 7,228,174 | 2,427 |

Mk V cost exactly 1,200,000 cubes and 300 Parts. The system map allowed an immediate return without work on Ochre. The save retained six bases, 39 workers and one First orbit record. The paid Scoopie advanced from 31% to 99%. Protected funds returned to 12,500 cubes and 300 Parts. The walker hit 201 of 201 press cues perfectly. These game minutes describe scripted progress. The regular route in the [pacing model](#estimated-active-minutes-to-leave-verdance) estimates 220.1 active minutes. First-time human timing remains open.

#### Matched progress after the sixth repair

Both controller routes came from the same earned Gantry Works save. They followed the same landmarks. Each could add workers to a busy local yard. The manual route paid for an additional Haul Bug at Stack Works just before 100 minutes. The builder route invested in its arms. Both runs started before the change to check for available jobs before an automatic payment.

| Land cleared | Manual hires, game minutes | With builder, game minutes | Manual blocks | Builder blocks |
|---|---:|---:|---:|---:|
| 7% | 95.3 | 88.3 | 615 | 611 |
| 8% | 99.5 | 90.8 | 701 | 700 |
| 9% | 103.5 | 93.3 | 786 | 787 |
| 10% | 107.6 | 95.5 | 875 | 874 |
| 11% | 111.5 | 97.6 | 960 | 960 |
| 12% | 115.5 | 99.7 | 1,049 | 1,048 |
| 13% | 118.9 | 101.3 | 1,136 | 1,135 |
| 14% | 122.1 | 102.8 | 1,222 | 1,222 |
| 15% | 125.4 | 104.2 | 1,309 | 1,309 |
| Paid Mk V | 125.8 | 104.5 | 1,319 | 1,329 |
| Back on Verdance | 125.9 | 104.6 | 1,320 | 1,331 |

Both flights let Lumi leave Ochre immediately and save back on Verdance with six bases, the paid drive and the new street counts intact. On the manual route the return wallet read 11,119,045 cubes and 6,635 Parts. Its 482 Perfect presses out of 482 opportunities during this leg are a scripted upper bound on consistency.

The same 1× controller script reached the 1,309-block departure with the builder 21.2 game minutes earlier. Manual hiring left 11,993,744 cubes and 6,496 Parts at the threshold, compared with 7,405,667 cubes and 2,621 Parts with the builder. The mix of yard assignments differed too. The 3½–5 hour goal still needs first-time player runs, including time spent choosing routes, learning the Bay and finding upgrades.

Between 7% and 10% the builder crew cleared 263 blocks in 7.2 game minutes. The manual crew cleared 260 in 12.3 minutes. The faster route reached 10% with 4,217,121 cubes and 3,077 Parts. The other arrived with 5,108,077 cubes and 5,290 Parts. The two runs illustrate the trade between time and available savings. Neither measures a first-time player's pace.

The next percentage point took 236.8 game seconds on the manual route. At 11%, both runs had 960 clean blocks. The manual crew held 6,588,322 cubes and 5,861 Parts. The builder crew held 4,810,690 cubes and 3,439 Parts.

The [survey card](../ui/objective_card.gd) now gives each whole point from 10% through 15% a separate segment. Cyan advances with each block, and amber marks a full point. At this survey size the boundaries are 873, 960, 1,048, 1,135, 1,222 and 1,309. The [boundary test](../tests/test_missions.gd) covers Continue and one block short of each goal. Optional job prices can share the existing card. No award or new notification fires for intermediate points.

### East-bank sales while the crew grows

The first run left 64 bales on six east-bank cells for several trips. The drivers were busy delivering closer bales. Before distributing an extra driver to a smaller base, the Fabricator now checks for an unmatched cleaner and then for the same backlog of reachable, unclaimed loads shown at the Bot Bay.

With two or more home drivers and at least four full loads waiting east, the lead driver can pick up a full older pile every second trip. The other driver keeps making local sales. Ordinary fourth trips, scattered loads, blocked streets, claimed bales, solo drivers and partially loaded forks keep their existing rules.

The [eight-minute bridge test](../tests/test_haul_bridge_load.gd) reproduces the six pile sizes on a small test map with two drivers and continuing west-bank production. It counts only sales at the scale. The exact amounts reflect the test prices of 30 east and 5 west before the trade multiplier.

| Starting east queue | East sold | West sold | Cubes earned |
|---|---:|---:|---:|
| 64, before | 6 | 84 | 187.50 |
| 64, after | 12 | 66 | 215.62 |
| 12, before and after | 6 | 84 | 187.50 |

The busy case delivered more distant loads and earned 15% more while handling fewer bales overall. Verify this tradeoff with real street prices and travel distances when timing the next human run.

### Bellford to Garden Row with hover boost

The original walk covered 1,853 m in 352 game seconds. A replay from the same profile at 47.5 minutes earned the remaining two west-bank blocks and followed the same road. Juno named the bound boost control after WREN explained the Windpump. Holding Shift for the open 1.70 km took Lumi from 5.52 to 22.08 m/s without heat buildup. The whole walk covered 1,854 m in 108.4 game seconds, including two steering detours leaving town. WREN’s halfway and sea lines both played before Juno pointed out the Windpump and the first block to clear.

These are scripted movement times. The [journey walker](../tools/walk_journey.gd) used its default 3× clock on the original road leg and 1× on the replay. The roughly four minutes saved apply to the walk alone. The campaign times above still describe the original run.

The journey walker steers itself toward the road. A separate 1× check at 48.7 minutes followed Juno’s visible arrows from the last west-bank clear. The original directions left Lumi 33 m off the road after 35 seconds. Aiming for the painted entrance brought Lumi onto the road in 26.3 seconds over 134 m. Using just the movement keys let Lumi drift up to 2.7 m outside the lane. Turning the view with the arrows brought Lumi back onto it for 48 m of boost at up to 22 m/s. The [bridge test](../tests/test_bellford_crew.gd) checks the east-bank approach on the same survey.

### The road signs and the first hull

In a fresh staged survey the Garden Row pad began 1,870 m away. The [journey walker](../tools/walk_journey.gd) passed seven [windpump boards](archive/VISUAL_AUDIT.md#december-13--windpump-mileposts) at quarter-kilometre intervals. The arrival title appeared after 1,664 m of travel. The approach took 99.3 game seconds at 1× with 90.7 seconds on boost, averaging 17.89 m/s under boost versus a base walk speed of 4.60 m/s. Neither the halfway call nor the sighting of the sea was skipped. The road skimmed water without spending the Hover Jets hint. A sustained push against the shore still teaches the upgrade.

The test places Lumi outside the yard after reaching it. At 506 m out the card read 510 m back to Garden Row. On reentry, the local block count resumed. With an empty wallet Juno directed Lumi to salvage. With each bill covered the target moved to the Workbench, Bot Bay and first Scoopie, then to the Windpump and launch pad. Mk I cost 2,000 cubes and 100 Parts. During assembly the card showed progress and hid the paid bill and marker. Once the last piece landed the bench offered Mk II and the flight card named Gantry Works. After Quit and Continue the rocket stood at the same pad. Choosing home returned Lumi to Landing Yard.

Use a fresh isolated profile with `--orbit --no-intro --fresh --walk-journey --walk-journey-boost --walk-journey-scale=1 --clarity-log --clarity-strict` and 30 fixed frames per second. The walk stages the crossing, tower and story step, steers with mapped actions and inserts a full chest check. The travel time excludes that check and the town work. The station checks stage prices and positions. Measure the actual time to find the boost, read the boards, earn the bills and choose a destination separately with a first-time player.

### Scoop timing

At 120 physics ticks per second, three seconds of uninterrupted work produced 52 pulses each at Scoop Speed levels 12, 13 and 14. The game had rounded each wait up to a full tick. Keeping just the fraction of a tick between consecutive takes restores the purchased rates of 17.4, 18.6 and 19.8 pulses per second. The [continuous pickup check](../tests/test_bale_handoff.gd) isolates the tool from filling and pressing and checks all 16 levels at 60 and 120 Hz. A fresh hold starts immediately. Empty space and a long frame bank no extra pulses. The Perfect cue keeps its 0.55 seconds.

**Hatch timing.** The ram cycle is 1.7 seconds. Once the current load has landed, the hatch ejects at 68% of that cycle. On a smooth frame, holding Scoop with Auto Bale now starts refilling at about 1.16 seconds, the same as pressing by hand. That frees up to 0.54 seconds per load when there is another piece in reach. A second full load waits for the ram, even when the player releases Scoop. Test coverage includes a partial second load, the press finishing before the last incoming piece reaches the chest, a full load through a save round trip and disabled input.

**Streak timing.** The normal grace lasts 2.2 seconds. A 63-point streak left idle for 2.4 seconds now keeps 61.2 points, even if a single frame spans the entire pause. The gauge and drain use the same grace with Pixel equipped. Unloading loose scrap clears the peak for the old load while the live streak can continue. Check a slow delivery and the next bale separately.

### Choosing Auto Bale

Either starter project can lead to Auto Bale. A player who picked Field Notebook can now get a suggestion to research Scoop Beam with 250 cubes to spare after setting aside the Mk V price. The [research tests](../tests/test_launch_jobs.gd) take both routes through the workbench queue and the final kit purchase. They also check a one-cube shortfall, a one-Part shortfall and the cutoff for suggestions at 13% cleanup.

The [paid Stack Works walk](qa/press_choice.md#once-the-plans-are-ready) kept the player active while research ran. Lumi made 78 bales and cashed three jobs before installing the kit. On two copies of that save, a minute of following the cleanup marker produced 328 pickups by hand and 497 with Auto Bale. Only hand pressing scored Perfect in this pair. These are short scripted samples. The 3½–5 hour estimate still needs a human run, especially with the press fitted earlier.

### Checking a research refund

Select the timer or queue position in Research to inspect a paid project. The detail shows the refundable cubes and names the affected projects before cancellation. The mouse and touch action is **Cancel (refund)**. On a controller, use confirm on the selected project. Inspecting the timer alone keeps the queue running.

In the [research test](../tests/test_research.gd), start with Field Notebook and Salvage Logic known. Put Scoop Beam in progress with Wide Beam, Conveyor and Auto-Baler queued. Canceling Scoop Beam returns 5,350 cubes for the two beams and Auto-Baler. Conveyor starts using its original payment. The refund gives no new income credit. Check a queued project separately, including the time remaining on the active one.

### Precision press on return

After the round trip to Ochre, a copy of the six-base profile bought the Mk IV board for 8,000 cubes and 150 Parts. The board offered crew presses, pickups and Perfect bales. With four locks and three materials in range, a single empty-chest press took two bites of paper totaling 2.625. Its ejection moved the Pure count from one to two and manual presses from 902 to 903.

Picking up the bale and choosing Continue preserved one unpaid load and nine personal sales. The basic test walker got stuck approaching the rocket and hit an allocator error on exit. A fresh process with the later-town steering rules reached the same scale from the saved position. The 2.62496 face value paid 646.2553 at the upgraded yard, exactly once, leaving an empty stack and ten sales. No Pure order was active on this profile, so the run checks the item and payout only.

### Earned departure checks

This continuation starts at the paid Tall Stack wake. Game minutes use Verdance's play clock and include the earlier earned route. Elapsed minutes run from the moment the save was ready to play and include both flights and loads. The headless engine used a 4× time scale but advanced more slowly under system load. These timings measure the automated route. Human play speed remains unmeasured.

| Checkpoint | Game min | Elapsed min | Eligible clean | Cubes | Parts |
|---|---:|---:|---:|---:|---:|
| Stack Works wake | 106.3 | 0.0 | 402 | 38,737 | 2,347 |
| Second local Scoopie | 106.5 | 0.1 | 403 | 44,516 | 2,242 |
| 5% | 108.2 | 0.7 | 437 | 391,246 | 2,497 |
| 6% | 113.0 | 3.2 | 527 | 1,030,697 | 3,156 |
| Eight Mk III Scoopies | 113.3 | 3.3 | 531 | 1,042,393 | 2,470 |
| 7% | 116.9 | 5.5 | 612 | 1,760,806 | 2,965 |
| 8% | 121.0 | 8.5 | 700 | 2,395,150 | 3,780 |
| Seven Mk III Haul Bugs | 121.3 | 8.7 | 705 | 2,501,737 | 3,101 |
| Second local Haul Bug | 121.4 | 8.7 | 707 | 2,498,874 | 2,964 |
| 9% | 125.2 | 12.1 | 787 | 3,146,308 | 3,330 |
| 10% | 129.1 | 14.1 | 875 | 3,942,976 | 3,958 |
| 11% | 133.0 | 17.1 | 960 | 4,885,313 | 4,790 |
| 12% | 137.0 | 19.8 | 1,051 | 5,686,714 | 5,462 |
| Eight Mk IV Scoopies | 137.6 | 20.4 | 1,064 | 5,683,925 | 3,507 |
| 13% | 140.6 | 23.3 | 1,135 | 6,650,650 | 4,461 |
| 14% | 144.0 | 26.7 | 1,223 | 7,868,115 | 5,038 |
| 15% and departure unlocked | 147.6 | 29.6 | 1,311 | 9,343,502 | 5,688 |
| Mk V installed | 148.1 | 30.0 | 1,321 | 8,318,770 | 5,430 |
| Back from Ochre | 148.2 | 31.1 | 1,323 | 8,509,247 | 5,837 |

The wallet first covered Mk V between autosaves at 552 and 577 eligible clears, or 6.3–6.6%. The latter save had 1,448,641 cubes and 2,742 Parts, including about 92,790 cubes from rain. At this point 732 more hexes still needed cleaning.

Check the income against the actual inventory. Since the wake, Lumi pressed 79 bales and the robots pressed 170. The waiting pile fell by 11 bales and loaded forks held one fewer. That accounts for all 261 bales delivered. Total earnings grew by 1,415,630 cubes. Subtract 1,226 for the new cleaner and 4,500 for the model upgrade, then add the opening balance of 38,737 to reproduce the saved balance.

At 8%, Stack Works had enough local bales waiting to justify a second Haul Bug. The fleet model cost 12,000 cubes and 700 Parts. The extra hauler cost 3,269 cubes and 144 Parts. Verdance’s hauler queue fell from 168 bales at 8% to 116 at 9% and 94 at 10%. This count excludes loose bales awaiting pickup by the crew. Lumi pressed nine bales between 8% and 9%, compared with 35 during each adjacent stretch. The steering test sometimes turned back after eight seconds on the way to distant junk. Later runs allow the same extra time around buildings as the other town tests.

The Mk IV upgrade for all eight Scoopies cost 22,500 cubes and 2,000 Parts. Between 9% and 12%, the Mk III cleaners finished 8.7 hexes a minute. In the ten game minutes between the upgrade and departure, the Mk IV cleaners finished 13.0 a minute. Eligible progress from all sources rose from 22.3 to 24.8 hexes a minute. This comparison includes changes in travel and the places each crew worked.

At departure the career total was 1,405. A separate count of the paid cells within 18 neighbour steps of any base on this map matched all 1,311 qualifying clears. The other 94 were on the outskirts of Bellford, 19–27 steps from its base. Those jobs still produced bales the home crew could sell.

The 41.3 game minutes from the last wake to 15% included 333 player bales and 733 robot bales. The waiting pile shrank by 101 bales and loaded forks held four more, accounting for all 1,163 deliveries. During the cleanup stretches the longest observed interval between local clears was 68 seconds. With the drive funded about 32 game minutes before the gate opened, check whether players notice the optional Request Board and fleet upgrades during this stretch.

At the Stack Works ramp, E opened the rocket list. Choosing Other planets, Ochre and Build the drive charged exactly 1,200,000 cubes and 300 Parts while sales continued. Both flights played in full. Ochre saved four starter robots, 4,000 Glass and zero clean hexes. Its first arrival added 400 shared Parts. E at the ship offered the return immediately. The Verdance save after landing retained Mk V, six restored bases and all 16 robots. Comparing that inventory with the Tall Stack wake accounted for all 1,189 deliveries on Verdance.

### Opening economy comparisons

Run `godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_opening_pace.gd -gexit` to compare saving, buying a generator first, investing in Carry Stack and investing in Bale Pressure. Each route starts with an empty wallet and the same finite patch of generated junk. The crew works during collection and while Lumi waits for the Haul Bug plans. The test buys the hauler when eligible and lets the crew finish the ten-hex objective.

The `[opening-pace]` lines show prices, balances and manual loads, including loads spent waiting on Parts or clean hexes alone. The `[opening-trace]` lines show when each upgrade first becomes affordable and the longest gaps between opportunities, purchases, goal completions, level-ups, plans and the first autonomous sale. Repeated coin deposits do not reset the gap. Work seconds count scooping and pressing. Simulated time also includes crew-only work sampled at most ten seconds apart. Walking, shopping, aiming, streaks, finds and carrying a robot's bales to the scale are omitted.

On seed 4471 the first two timed sales on one block earn 10 whole cubes, enough for either starter perk. The existing 15-cube Baler reward waits for the first bale and pays with the sale goals at the third sale. The starter kit funds an immediate Scoopie at load 35 on the direct route and after either perk. Buying the generator first pushes that hire to load 49. The two-street comparison leaves bales in the field when there is enough in the wallet. With Chest Size first and timed presses, Lumi sells 11 of 27 bales before hiring. Holding the scoop to full increases that to 20 of 32. Try carrying two bales per trip when testing Carry Stack.

These calculations assume two Scoopies and a Haul Bug at home, one new Scoopie per remote yard and no optional purchases. Crew slots are local. Robot prices count matching robots across the planet. The totals are purchase prices before grants, sales and cleanup rewards.

| Stretch | Cubes | Parts | What to check |
|---|---:|---:|---|
| Landing Yard through Workshop | 2,678 | 246 | After the Bot Bay kit, source 2,528 cubes and 206 Parts. The Haul Bug should sell bales during the trip. |
| Bellford through the crossing | — | 25 | This brings the initial Parts requirement after the kit to 231. A player can repair the bridge early. |
| Garden Row through wake | 1,474 | 94 | The wake gift comes after the local purchases. Set aside 30 Parts for the windpump. |
| First launch | 2,000 | 100 | Waking Garden Row with no money left now funds launch in full, with 1,000 cubes left over. |
| Gantry Works through wake | 3,820 | 140 | Repair the local scale before waking the crane. Its 150-Part gift comes after the wake. |

**Opening check.** At the starting trade rate an exact 12-volume load of electronics pays 7.8 cubes (12 × 1.6 × 1.3 ÷ 3.2). The checklist immediately sends Lumi to buy an upgrade priced at 35. The first successful unload now raises the balance to the price of Chest Size I if needed. The existing saved dump counter prevents a second payment. A finished checklist, a prior upgrade or enough money already skips the credit.

**Early Baler check.** Buy the Baler after one or two unloads if other rewards cover it. The bin now takes bales, so the three-dump lesson retires and the saved count keeps the actual number of unloads.

**Travel check.** Garden Row targets 1,000–1,900 m on a fresh world when a suitable coast exists. Straight-line travel at the starting 4.6 m/s takes about 3.6–6.9 minutes, or 54–103 seconds at full 4× boost. Measure actual travel separately from collecting and finding a route. Both remote bases count local clears since arrival and cap the target at the remaining dirty land. If a crew has already finished the region, start with the machines. Waking the base still needs its local crew and payment.

**Heavy junk.** After repairing the bridge, check the east-bank hint. Players can let the two Scoopies cross and tackle large objects, or buy Lift Strength I for 50 cubes and II for 500 at the workbench. The regular projection includes both upgrades. Players who skip them depend on the crew to finish mixed hexes. When no crew has yet arrived, test whether the remaining unliftable trash exceeds 5% of the volume.

**Income check.** The trade factor before other bonuses is 0.3125 at home, 1.09375 after Garden Row and 3.828125 after Gantry Works. A new clean hex also pays 1, 1.5 and 2 Parts at those stages, including crew clears. Fractions carry over. At every wake record the time between meeting the final local requirement and affording the wake, especially after an optional robot purchase. Earlier autoplay timings in BALANCE.md used different trade rates and steps.

Sources — story/tutorial.gd, data/{objectives,patch,upgrades,signal_tower,camp,workbench,robots,research,hex_levels,hub,planets,journey,parts,outposts}.json, core/pace.gd, autoload/Economy.gd, ui/bench_tiers.gd, robots/fleet.gd, robots/sphere/sphere_fleet.gd, systems/{research,hex_salvage}.gd, planet/sites/{hub_plan,hub_purpose,far_yard}.gd and automation/{hub,outposts}.gd.

## Paying for the whole route

Run `godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_verdance_departure.gd -gexit`. Both runs start from a fresh wallet and use the same starter fixture as the opening tests. Each clears the river banks, buys every local machine and robot, repairs Gantry’s outpost, collects the five fittings, upgrades the rocket twice and pays for Mk V. The final test asks the system map whether it can fly to Ochre. Use `--walk-planets` to check the flight and return controls separately.

The test globe has ten synthetic regions and generated junk. It uses the measured Bellford bank sizes, gives the east bank no manual sales or help from crossing robots and buys Lift Strength II at the home bench. It models pose changes, landings and the first climb’s bent frame. The ordinary crew, keeper, objective, research, spending and cleanup systems do their work. Timing starts after the first unattended sale and the Workshop objective. The clock counts work and ten seconds per load for handling, with no navigation, reading or shopping. Use the estimate below for comparisons with the design target.

After Stack Works, check the card at 10%, 13% and 15%. Where a local crew needs more help, opening the Bot Bay should select the offered hire or model upgrade. A player who ignores the suggestion can carry on clearing the marked hex. The card shows the drive cost as departure approaches. Confirm that it stops recommending purchases once the launch budget is in hand.

In the `[departure]` log, check sales against the actual junk collected, subtracting unsold bales, cargo and hopper contents. With five far bases awake, the configured sale multiplier is 3.5⁵ ÷ 3.2, or about 164.13. The test applies it once and compares the result with the crew's receipts. The balance before launch includes the 1,200,000 cubes and 300 Parts for Mk V.

In a paired run on the 8,680-hex test globe, the last wake came at roughly 685 clean hexes. The active route hired a second local cleaner, upgraded both models and handled 148 more loads. It covered the drive cost after 12 minutes and reached 1,302 clean hexes after 34. The crew-only route took 40 minutes to cover both requirements. The largest gaps between a purchase opportunity or percentage milestone were 13 and 15 simulated minutes respectively. These times describe the stretch after Stack Works. Test the funded-drive hint in particular, since crews can still need time to reach 15%.

## When the first robot arrives

Buying the table and paying for the first robot are separate decisions. The workbench now shows the 5,000 cubes and 200 Parts for the table, a sample 120-second Scoopie order and the protected balance. If the table is affordable, the Build button now shows how much more the example Scoopie will need after purchase. The line can choose a Haul Bug instead if no cleaning jobs are available. At Gantry, a green confirmation replaces the shortfall at 17,650 cubes and 580 Parts. It confirms enough for construction, one Scoopie and the reserve. The same amount check runs in the tooltip. The 720p workbench check covered the shortfall, confirmation and return to a shortfall across seven languages and three interface sizes. The table alone is still available at its usual price. Start the line at the Bay. Before the Depot upgrade, a protected Scoopie can start at 12,650 cubes and 380 Parts. It spends 150 and 30, leaving 12,500 and 350. After the Depot the Parts reserve drops to 300. The thrusters raise the cube reserve to 1,200,000 until the drive is fitted.

Run `python3 tools/verdance_pace.py --cells 8727 --trace`. These are **projected active minutes**. The table starts with one arm and two Scoopies per Haul Bug. The model checks the wallet every 15 seconds or sooner at purchases and deliveries. It approximates dispatch from yard workloads and missing partners. It does not trace individual bales, walking paths or upgraded arms.

| Route | Table | First charge | First delivery | Built cleaners / haulers | Stack Works | 15% | Mk V |
|---|---:|---:|---:|---:|---:|---:|---:|
| Manual hires only | — | — | — | — | 197.6 | 218.3 | 218.8 |
| Start at Gantry | 115.8 | 163.3 | 165.3 | 12 / 6 | 202.8 | 207.8 | 213.1 |
| Save for the first order at Gantry | 130.3 | 130.3 | 132.3 | 13 / 6 | 202.6 | 206.1 | 212.6 |
| Start at Signal Heights | 150.1 | 159.3 | 161.3 | 11 / 5 | 196.1 | 203.3 | 206.6 |
| Gantry with early drivers and fleet tips | 115.3 | 162.3 | 164.3 | 10 / 5 | 197.1 | 203.3 | 205.8 |

Buying at Gantry leaves 341 cubes and 99 Parts on this route. The next 49.5 minutes include research, building the Depot, travel and staffing another yard. Only two minutes of that are assembly. Saving for the full order at Gantry puts the first automatic worker on the street 33 minutes sooner, despite buying the table 14½ minutes later. The model starts production at the Bay before buying Tower II. The previous model let Tower II spend its 900 cubes and 60 Parts first, which could leave a fully funded first order waiting.

For the effect of bonus Parts, run `python3 tools/verdance_pace.py --cells 8727 --part-drop-runs 100`. In these projections, the median first delivery was at 149.3 minutes when buying the table immediately and 130.1 when waiting to cover the order. The corresponding median waits after purchase were 34.5 and 2 minutes. Both routes paid for Mk V a little before the lower end of the target window, at 204.1 and 202.8 minutes. Check how much of the first unassisted run goes to exploration, reading and learning before adjusting the economy.

In a 4× controller run with a 320 ms press response, Lumi already had 20,475 cubes and 1,595 Parts at the Bay at 60.0 game minutes. The first delivery was visible by the 63.6-minute check at Signal Heights. The controller never experienced that long wait. Check how a first-time player reads the reserve and how long they spend working toward their first automatic hire before adjusting prices.

### Can a player miss Juno’s invitation?

The `Juno at bench` route in `python3 tools/verdance_pace.py --trace` takes early drivers and fleet tips and visits each story upgrade as soon as its price is covered. Between the Gantry repair and Stack Works it accepts the optional builder offer only if a first order leaves enough for both protected savings and the story purchase. The larger balance covers both. It never waits to trigger the tip.

On 8,864 cells the model reached 15% at 213.8 minutes without receiving the offer. Across bonus Part seeds 0–99 on each of 8,864 and 8,727 cells, no route had spare funds at these visits. Median survey times were 211.1 and 209.8 minutes. To repeat, run `Run(Route(land=n, builder_tip=True, early_haul=True, fleet_tips=True), drop_seed=i).play()` from `tools.verdance_pace` and check for `"Bot Fabricator"` in each run’s `times`. These estimates sample checkout opportunities only. In the [scripted return to Gantry](qa/verdance_reach.md#finding-the-builder-after-continue), Lumi arrived with enough surplus and Juno did speak. Test discovery with low savings as well as with an already funded table.

## No quiet stretch over six minutes · 22 December 2026

Run `python3 tools/verdance_pace.py --gaps` (Python 3.10 or newer). It lists every wait over 6 minutes between two new things, from the first robot to the drive, for seven play styles. Add `--trace` for each full ledger, and `--data FOLDER` to read another data folder and compare prices.

The older routes only buy a fixed list, so they show waits a player would fill with a small upgrade. The play styles also browse: every 3 minutes at a bench they take one optional thing that costs at most a quarter of the wallet for another tool level, or half for a new machine, robot or study. Once 60% of the next big bill is there, they only spend what is left over. Seedling, Drip, Parts Finder, Skimmer and Multibot are each bought once and add no cleaning or sales in the model.

| Style | Longest wait before | After | Waits over 6 min | Drive before | After |
|---|---:|---:|---:|---:|---:|
| Typical, looks every 3 min | 8.2 | 6.0 | 2 → 0 | 216 | 212 |
| Fast and focused | 6.8 | 5.5 | 1 → 0 | 191 | 190 |
| Slow explorer | 10.5 | 7.2 | 4 → 3 | 246 | 242 |
| 35% less salvage | 12.0 | 9.2 | 1 → 1 | 222 | 217 |
| Spends freely | 9.4 | 8.0 | 2 → 2 | 225 | 226 |
| Looks every 5 min | 13.8 | 11.0 | 4 → 5 | 223 | 215 |
| Never browses | 16.5 | 14.5 | 10 → 9 | 220 | 214 |

Prices changed: base level 2 Parts 80 → 40, level 3 9,000 cubes and 350 Parts → 7,500 and 70, level 4 60,000 and 140 → 40,000 and 80, level 5 Parts 60 → 90, Research Desk 2,500 and 60 → 1,000 and 25, Lift Strength II 500 → 350. Base level Parts now climb 40, 70, 80, 90. Keep levels 4 and 5 at two digits: 200 and 280 made the Spanish goal card hide its price row. With 40 Parts left over, the Wend Bridge (25 Parts) can be repaired while saving cubes for the Workshop.

Still long: a player who never browses waits 14.5 minutes between Mk II cleaners and the 13% goal, with only the cleanup and the drive left. That one wait grew from 11.2, because the bases before it now come sooner. The tables further down were made before these prices.

## Whole planet with the scripted player · 22 December 2026

`tools/full_run.gd` plays the real game at 8× from a fresh save to free play. Game minutes, one run each way, no person playing:

| Moment | Before | After |
|---|---:|---:|
| First robot | 7.7 | 7.7 |
| Second robot | 15.8 | 13.3 |
| Haul Bug | 28.2 | 17.3 |
| Base level 2 | 30.8 | 19.5 |
| West bank done | 67.0 | 41.3 |
| Bases 2, 3, 4, 5, 6 awake | 81, 91, 98, 104, 111 | 60, 70, 77, 83, 93 |
| 5% / 10% / 15% clean | 107 / 126 / 139 | 89 / 108 / 121 |
| Free play after the ending | 141 | 123 |
| Cubes held at free play | 3.9M | 1.8M |

What changed: 15 more Parts from the Bot Bay and 35 from three early goals, the Haul Bug guided after 5 clean hexes, 50 blocks on the west bank in steps of 5, and dearer crew upgrades (see BALANCE.md). The after column has two legs before 10% and one from that save. Luck matters: with few Parts finds the Haul Bug came at 20.5 in a trial with a goal of 6 hexes.

Still long: 41 to 54 has no purchase. It holds the bridge repair, the east bank and the walk to Garden Row. The pace model now uses the live block count. It used 1% of the bank (16 blocks) before, so the older tables in this file have the bridge too early.

## Estimated active minutes to leave Verdance

Run `python3 tools/verdance_pace.py --trace` for a projected purchase ledger and sensitivity comparisons. A fresh seed 4471 Bellford report counted 8,864 eligible land hexes, 1,599 on the west bank and 445 on the east. Repair opens at 16 west, the banks need 32 west and 9 east, and 15% requires 1,330 qualifying clears. The bank boundaries extend beyond the yard's region. The model estimates 14% overlap for east-bank work, counting only that share toward departure. Use `--cells N` to test a different planetary total.

These are estimates, rounded to the nearest active minute. A timed playtest is still needed. The departure column requires both six staffed bases and a paid Mk V. Some slower routes pass 15% well before they can pay.

| Route | Scoopie | Haul Bug | Both banks | Garden Row | Gantry Works | Sixth base | 15% | Departure |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Regular upgrades, two robots per remote yard | 23 | 39 | 78 | 95 | 114 | 198 | 219 | 220 |
| Hire the local Haul Bug immediately after the Scoopie | 23 | 39 | 78 | 95 | 114 | 198 | 219 | 220 |
| Same hiring order, take Juno's affordable fleet tips | 23 | 39 | 78 | 95 | 114 | 192 | 214 | 214 |
| 20 m round trips before the first hire | 19 | 36 | 74 | 91 | 111 | 194 | 216 | 216 |
| Four solo clears before each local robot | 23 | 39 | 78 | 105 | 132 | 218 | 233 | 234 |
| One cleaner per remote yard, no local hauler | 23 | 39 | 78 | 95 | 114 | 200 | 232 | 232 |
| Two cleaners and a hauler per remote yard | 23 | 39 | 78 | 95 | 115 | 197 | 206 | 210 |
| Chest Size first, timed presses across two blocks | 21 | 38 | 75 | 93 | 112 | 196 | 218 | 218 |
| Scoop Speed first, timed presses across two blocks | 22 | 37 | 76 | 93 | 113 | 196 | 218 | 218 |
| Chest Size first, held to full across two blocks | 24 | 37 | 77 | 94 | 112 | 208 | 222 | 227 |
| Scoop Speed first, held to full across two blocks | 26 | 36 | 77 | 94 | 112 | 208 | 221 | 226 |
| Buy a generator before hiring | 30 | 44 | 82 | 100 | 119 | 203 | 224 | 225 |
| 35% less manual salvage after hiring | 23 | 45 | 89 | 107 | 126 | 218 | 237 | 238 |
| No boost | 25 | 43 | 82 | 101 | 122 | 209 | 228 | 229 |
| Stop buying tools after Workshop | 23 | 39 | 78 | 97 | 121 | 250 | 237 | 278 |
| Required purchases only | 23 | 42 | 85 | 112 | 150 | 356 | 292 | 416 |
| More exploration, five optional Lockers | 30 | 51 | 96 | 117 | 154 | 267 | 271 | 286 |
| Short searches, frequent boost, focused work | 16 | 28 | 66 | 79 | 94 | 155 | 191 | 192 |

With early local haulers, the model leaves the full wake and Gantry repair prices untouched before accepting a fleet tip. Checking affordability only when hiring misses every tip on this route. Waiting through the start of the fourth block allows Pick-up speed at Gantry and Mk II cleaners at Fairground. The paired estimates fall from 219.8 to 214.3 minutes, including a reduction in delays for cubes alone from 31.2 to 27.0 minutes. If haulers deliver just 55% of production, the estimated saving falls to 2.5 minutes.

**What to observe.** On the regular route the second Scoopie arrives at minute 31 and the Workshop at 56. The longest gap between listed purchases or completions is 16½ minutes after the Haul Bug, while earning Parts for the Workshop. Check whether the first sale, visible work on the west bank and the upcoming bridge price guide the player through that stretch. A new Garden Row crew starts about 6½ minutes after arrival and helps with the remaining three clears. Waiting to hire until all four are done would take about 21½ minutes. The last four wakes are projected at 114, 146, 170 and 198 minutes, with equipment and rocket purchases in between. The 10% and 13% rewards arrive around minutes 198 and 210.

**Watch the late budget.** With only required purchases, almost 60 minutes can pass between the last percentage rewards and paying for the drive. Log which upgrade suggestions players notice before leaving Bellford and after each wake. The regular route improves Chest Size, Scoop Size, Carry Stack, Scoop Speed and Bale Pressure over time, and adds a local Haul Bug after each wake. The required-only route skips optional tools and remote haulers, buying the cheapest extra upgrades once the goal card asks for five. Both use two Scoopies and a hauler at home and pay for every yard, repair, drive and crew they use.

The `--trace` rows separate earning time from the half minute allowed for each purchase. On the regular route the Workshop takes 39 loads over 16 minutes, starting with 837 cubes and zero Parts. The [two earned walks](qa/verdance_opening.md#from-the-haul-bug-to-the-workshop) started with 156 and five Parts. The second found buried parts using a longer search range than the starting detector.

On the required-only route the Mk V bill arrives at minute 356.3 with 110,302 cubes and 5,992 Parts. Another 131 loads take 59.25 minutes. Manual sales pay 679,794 cubes and the crew earns 376,419 in sales. The regular route can pay immediately. Neither estimate includes Request rewards.

Try a [cube-paying Request](../tests/test_verdance_departure.gd) with the drive still short. The card should count pickups in the field, then lead to the local workbench to claim the reward. If a sale covers the bill first, Juno should lead directly to the rocket. The [optional board](../tests/test_launch_jobs.gd) costs 8,000 cubes and 150 Parts. Its suggestion near the bench reserves all 300 launch Parts and stops once the player has 90% of the cube price.

Once Mk V is funded, watch which upgrade comes up when one sale pays for either a Mk II Haul Bug or a Mk III Scoopie. The [large sale test](../tests/test_launch_jobs.gd) starts with 210 cubes above the drive price and adds 5,000. Juno suggests the lower-tier crew first when no higher-priority task is active. With equal tiers, cleaners come first. The price must leave the whole drive bill intact. Check that clearing the final two percentage points stays free of new purchase suggestions.

The [cleared-yard checks](../tests/test_last_verdance.gd) use a small test planet. At 10%, 13% and 15%, Juno can point beyond the normal 14-ring search to counted work in the 18th ring. Once the crew finishes the yard, the card names a working town reachable by a free hop. When only the drive bill remains, try selling a nearby loose bale before leaving. The [controller check](../tests/test_requests_board.gd) puts a Parts claim first on the board and verifies that the drive prompt selects the cube payment while leaving the Parts available.

**Assumptions.** The first hire uses work seconds and balances from the opening GUT test, plus seven minutes to learn, read and shop, 12 seconds handling each load and a 62 m round trip at 4.6 m/s with 40% of distance boosted. After hiring, the regular route spends 65% of available earning time on manual work, averages 92% full mixed bales, halves handling time and uses Carry Stack for fewer trips. The held-scoop comparison assumes half a bite of excess per bale, paying base value. The model steps in 15-second intervals, charges both river crossings and a separate 90% outpost cleanup, and excludes sales on the east bank. It estimates 84% cleaner uptime and 86% of production sold where a hauler works. Woken remote bases contribute their configured extra clears while Lumi is elsewhere, including 3.1 hexes per minute at level 2 with two robots. No closed-game work, buried finds, streaks or daily windfalls are assumed. Actual junk mix, travel, delivery queues and overlapping cleanup can change these results.

## Five-world campaign

Verdance opens its next route at 15% clean. Check each later world's own departure threshold in `data/homeward.json`. Each exit beat grants its contribution once. Fully restored worlds also count on older profiles. Arrival supplies below are the configured starting allocations for a new world, in local money and Parts.

| World | Drive for arrival | Arrival supplies | Robots | Fuel + power | Running fuel / power |
|---|---|---:|---:|---:|---:|
| Verdance | Start | — | 0 | 2 + 2 | 2 / 2 |
| Ochre | Mk V | 4,000 / 400 | 4 | 1 + 3 | 3 / 5 |
| Tidewell | Mk V | 5,000 / 500 | 5 | 3 + 1 | 6 / 6 |
| Rime | Mk VI | 10,000 / 1,000 | 7 | 3 + 1 | 9 / 7 |
| Anvil | Mk VI | 15,000 / 1,500 | 10 | 1 + 3 | 10 / 10 |

Anvil has no onward planet. Its exit uses the fallback chart threshold of 50% stored restoration. Confirm that the last gift points to remaining cleanup and that a save and reload never award a second gift.

### Weather gear

The Upgrades tab offers equipment once the relevant destination is charted. Level I blocks 65% of incoming stress and level II blocks 100%. Verify that the price uses the current world's currency. Both upgrades stay with Lumi on departure and on returns to older world saves. Run `tests/test_climate_upgrades.gd` for the chart, purchase, arrival and reload checks.

| Equipment | First purchase | Second purchase |
|---|---|---|
| Air Conditioner | 800 once Ochre is charted | 3,200 once Anvil is charted |
| Heater | 1,200 once Rime is charted | 3,600 after waking a remote base on Rime |

| Drive | Additional gate | Local money | Parts |
|---|---|---:|---:|
| Mk V Orbital | Verdance at 15%, six named bases awake and the rocket repaired | 1,200,000 | 300 |
| Mk VI Interplanetary | Tidewell at 15% | 1,200,000 | 500 |
| Mk VII Homeward | Full meters, all five worlds restored, at Landing Yard on Verdance | 0 | 0 |

Run `godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_launch_affordability.gd -gexit` to test overspending before Mk V and Mk VI. The fixture starts 0.1 percentage points below the local departure threshold with an empty wallet and six established crews on a reduced globe. Each crew has two Mk II Scoopies and one Mk II Haul Bug. After earning the drive price, buy the optional fifth base level, check the refused launch purchase keeps both balances intact and let the crews earn the shortfall. Only active crew work advances the simulation. Measure the actual journey from landing to departure separately on a fresh profile.

**Finish check** — leave one world just below completion, verify the map identifies it and the rocket is blocked, then finish that world. Build Mk VII, plant the final seed by hand and launch in a separate interaction. Confirm that the crew's work persists after the credits.

Sources — data/{homeward,story_arc}.json, systems/{story_arc,homeward,homeward_director}.gd and tests/test_story_arc.gd. Recheck after changing route gates or costs. For a timed comparison use the autoplay command in AGENTS.md and retain a fresh report outside the tracked historical reports.

### What the test crews prove

Each tested remote station has its own workbench, locker, Bot Bay, two Scoopies and one Haul Bug. The local scale receives that crew's bales. The wake requirement is smaller. A station with just one Scoopie can wake, but its bales need the player or a Haul Bug for local sales.

On another planet, saved crews accumulate work during active play. Return after at least 120 seconds to apply it at the configured half rate. A single absence is capped at 24 hours. Work completed on land enters automatic regrowth. Time spent paused or with the game closed does not count.
