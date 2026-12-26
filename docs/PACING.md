# Pacing sheet

How long the game takes, measured. Newest first. Lucas's targets for Verdance: 2.5 to 3 hours to 15% clean, about 7 hours to 100%.
Nobody has timed a first-time player yet: every time below is a test player's, and "a person" is a guess (1.5 times as long).

| Looking for | Where |
|---|---|
| The prices and speeds themselves | [ADJUSTING.md](ADJUSTING.md), "Pacing, prices and gates" |
| The formulas, and how to tune a planet | [BALANCE.md](BALANCE.md) |
| Every step of each run | [QA_LOG.md](QA_LOG.md) |
| Runs and estimates from 11 to 21 December | [archive/PACING_2026-12-13.md](archive/PACING_2026-12-13.md) |

**After changing a price or a step** (minutes, no drawn game):

- `godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_opening_pace.gd -gexit`: the opening, from an empty wallet to the Haul Bug, with five ways to spend.
- The same with `test_verdance_departure.gd`: all six bases and the Mk V drive from one wallet.
- `python3 tools/verdance_pace.py --gaps`: every wait over 6 minutes, for seven play styles. `--trace` prints each purchase.
- The real game at 8 times the speed: `tools/full_run.gd` (its head has the command).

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

## Lumi's own bales on Tidewell, Rime and Anvil, 26 December 2026

He lands there with every upgrade he has (they stay his), and a bale of his was worth about seventy times what it is worth at the start: each time a Haul Bug sold a few that had lain about, the wallet jumped by ten times the price of the next base. `far_hub.own_bale` in the planet's homeward.json (0.3) multiplies his bales and loose loads there. Robots' bales, goals and base gifts pay as before. Money in hand when the card asks for the next base, as a multiple of its price (test player, landing with nothing):

| | before | with 0.3 |
| --- | --- | --- |
| Tidewell, bases 7 to 9 | 6 to 7 | 0 to 2 |
| Anvil, bases 2 to 8 | 1.4 to 21 | 0 to 3.6 |

`tools/whole_game.gd --whole-game=play --whole-game-empty=1 --own-bale=X` tries another value from a landing save.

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

Still long: a player who never browses waits 14.5 minutes between Mk II cleaners and the 13% goal, with only the cleanup and the drive left. That one wait grew from 11.2, because the bases before it now come sooner. The tables in the archive were made before these prices.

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

Still long: 41 to 54 has no purchase. It holds the bridge repair, the east bank and the walk to Garden Row. The pace model now uses the live block count. It used 1% of the bank (16 blocks) before, so the older tables (now in the archive) have the bridge too early.

## Five-world campaign

Verdance opens its next route at 15% clean. Each later world's own share is `leave.pct` in `data/planets/<id>/homeward.json` (table at the top). Each exit beat grants its contribution once. Fully restored worlds also count on older profiles. A first landing starts from nothing (Lucas, 26 Dec 2026): no money, no Parts, no robots, robots at level 1. Lumi's own upgrades and the research stay.

| World | Drive for arrival | Fuel + power | Running fuel / power |
|---|---|---:|---:|
| Verdance | Start | 2 + 2 | 2 / 2 |
| Ochre | Mk V | 1 + 3 | 3 / 5 |
| Tidewell | Mk V | 3 + 1 | 6 / 6 |
| Rime | Mk VI | 3 + 1 | 9 / 7 |
| Anvil | Mk VI | 1 + 3 | 10 / 10 |

From nothing to the next planet, one test player each on 26 Dec 2026 (minutes of play after the landing; a person takes about 1.5 times as long): Tidewell 224, Rime 175 (168 with the old supplies). The first robot stands after 1.5 to 3.5 minutes. Parts never ran short.

Anvil has no onward planet and no `leave` block. Its exit beat uses the fallback in `data/homeward.json` (`chart_at`, 50% clean). Confirm that the last gift points to remaining cleanup and that a save and reload never award a second gift.

### Weather gear

The Upgrades tab offers equipment once the relevant destination is charted. Level I blocks 65% of incoming stress and level II blocks 100%. Verify that the price uses the current world's currency. Both upgrades stay with Lumi on departure and on returns to older world saves. Run `tests/test_climate_upgrades.gd` for the chart, purchase, arrival and reload checks.

| Equipment | First purchase | Second purchase |
|---|---|---|
| Air Conditioner | 800 once Ochre is charted | 3,200 once Anvil is charted |
| Heater | 1,200 once Rime is charted | 3,600 after waking a remote base on Rime |

| Drive | Additional gate | Local money | Parts |
|---|---|---:|---:|
| Mk V Orbital | Verdance at 15%, six named bases awake and the rocket repaired | 1,200,000 | 300 |
| Mk VI Interplanetary | Tidewell at 25% and its story step `tw_pct25` | 1,200,000 | 500 |
| Mk VII Homeward | Full meters, all five worlds restored, at Landing Yard on Verdance | 0 | 0 |

Run `godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_launch_affordability.gd -gexit` to test overspending before Mk V and Mk VI. The fixture starts 0.1 percentage points below the local departure threshold with an empty wallet and one established crew at every main base (six on Verdance, twelve on Tidewell) on a reduced globe. Each crew has two Mk II Scoopies and one Mk II Haul Bug, and one Parts Finder works for all. After earning the drive price, buy the optional fifth base level, check the refused launch purchase keeps both balances intact and let the crews earn the shortfall. Only active crew work advances the simulation. Measure the actual journey from landing to departure separately on a fresh profile.

**Finish check** — leave one world just below completion, verify the map identifies it and the rocket is blocked, then finish that world. Build Mk VII, plant the final seed by hand and launch in a separate interaction. Confirm that the crew's work persists after the credits.

Sources — data/{homeward,story_arc}.json, systems/{story_arc,homeward,homeward_director}.gd and tests/test_story_arc.gd. Recheck after changing route gates or costs. For a timed comparison use the autoplay command in [TOOLS.md](TOOLS.md) and retain a fresh report outside the tracked historical reports.

### What the test crews prove

Each tested remote station has its own workbench, locker, Bot Bay, two Scoopies and one Haul Bug. The local scale receives that crew's bales. The wake requirement is smaller. A station with just one Scoopie can wake, but its bales need the player or a Haul Bug for local sales.

On another planet, saved crews accumulate work during active play. Return after at least 120 seconds to apply it at the configured half rate (planets 2 to 5 also follow `data/crew_pace.json`, "away"). A single absence is capped at 24 hours. Work completed on land enters automatic regrowth. Time spent paused or with the game closed does not count.
