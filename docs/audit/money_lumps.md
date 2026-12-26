# Why Anvil pays in bursts

**Check a Haul Bug unloading Lumi's bales first.** A bale keeps its pressed value and earns the trade rate in force when it sells. A single stop can sell several bales together. Anvil multiplies each sale by 3.5 with every far base built. Moving from two to three far bases can turn the same five bales from 19,425 Ingots into 67,987. The Scrap Cutter's own five bales in the example below earn just 703 after that wake.

This is a source audit of `31e8c85eba885afc89f5d33061f3f51e80c7223d` and a set of calculations. I had two wallet changes from G84 in the 26 December orders at 09:45 UTC. I had no itemized log, save, or new game run. All prices and rewards are unchanged.

## Which payments fit the two jumps?

| Anvil reading after an empty landing | Net change | If it spans one 60 s sample | Equivalent hand bales with 3 far bases |
|---|---:|---:|---:|
| Around minute 31, 6,400 → 70,000 | +63,600 | 1,060/s | 4.68 |
| Around minute 36, another 98,000 | +98,000 | 1,633/s | 7.21 |

The second number is a **change**. We have neither its opening balance nor the intervening transactions. A balance difference includes spending. If the two samples are farther apart, divide by their actual elapsed seconds. Neither burst is a sustained hourly rate. A first landing has zero local money and crew. Lumi keeps portable tools, and Anvil grants research below tier 5 (`docs/PACING.md:229–239`, `systems/homeward.gd:1010–1063`, `systems/cradle_mode.gd:824–835,883–891`, `data/planets/anvil/homeward.json:1`).

### The price at the scale

Let n count **built sites other than home**. For a normal sale, trade factor T = growth^n / 3.2. Growth is 3.5 on Ochre, Tidewell and Anvil, 2 on Rime. The following table holds Cinder Gate at level 3 and the bin at tier 1 to isolate the effect. Early rows show a price comparison, even if the base was smaller in the run. Bale counts are equivalents at the reference price before any other income or spending.

| n | T | One of Lumi's bales | One Mk I Cutter bale, direct | Bales for +63,600 / +98,000 | Next wake price |
|---:|---:|---:|---:|---:|---:|
| 0 | 0.3125 | 317 | 3 | 200.54 / 309.01 | 600 |
| 1 | 1.0938 | 1,110 | 11 | 57.30 / 88.29 | 2,400 |
| 2 | 3.8281 | 3,885 | 40 | 16.37 / 25.23 | 9,600 |
| 3 | 13.3984 | 13,597 | 141 | 4.68 / 7.21 | 38,000 |
| 4 | 46.8945 | 47,591 | 492 | 1.34 / 2.06 | 200,000 |
| 5 | 164.1309 | 166,567 | 1,723 | 0.38 / 0.59 | 610,000 |

`automation/hub.gd:92–153` merges `data/hub.json:4` with the planet's `homeward.json`. `planet/sites/hub_purpose.gd:403–415` spends the wake price, grants the gift and marks the site built. `planet/sites/site_manager.gd:656–660` invalidates the cached count immediately. The bill counts prior wakes (`planet/sites/hub_plan.gd:295–300,361–365`). Upgrading the home base alone adds a scale bonus. It cannot give another ×3.5.

**Check the order of events.** The route puts Coilworks, Furnace Row and Tipple Junction before the 30-hex card. Slagback Quarry follows the night shift, before the 60-hex card (`data/planets/anvil/route.json:4–29`). A wake does not by itself sell anything. If Tipple Junction opened in the first interval, its own 9,600 cost and 9,000 gift reduce the wallet by 600. Five of the reference bales with a 3% streak instead of 9% then give a net 63,644. Seven at 12% give 97,801 before other transactions. These examples show a possible scale of sale. They do not identify the streak, cargo or wake minute.

With two far bases, one ordinary fork of the reference bales falls well short of both changes. Look for multiple deliveries, stronger tools, or another source. With four bases, a pair alone pays about 95,181. At eight bases including home, T reaches 2,010.60. The Anvil tuning note records 16–52 million Ingots/min then (`data/planets/anvil/homeward.json:1`). This is a check on the growth late in play, separate from the new landing.

### What makes a bale worth that much?

Use a mixed load at 93% fill, a 9% streak, Chest Size 20 and Bale Pressure 20 brought from a previous world. Actual levels matter. The game permits 25 and 30 respectively. Assume no design, heirloom, decorative or frontier bonus.

```
mixed value per volume unit = (1.2×1 + 1.6×0.6 + 0.7×0.85 + 0.7×0.75 + 0.45×1.6 + 0.9×0.5) / 5.55
                            = 0.801802
chest = (12 + 5×20) × 1.20 = 134.4
value multiplier = (1 + 0.12×20) × 1.15 × 1.20 × 1.10 = 5.1612
pressed value = 134.4 × 0.93 × 0.801802 × 5.1612 × 1.5 × 1.09 ≈ 845.70
normal scale sale = pressed value × (bin multiplier + home bonus) × (1 + scale bonus) × frontier factor × T
```

- The six material weights approximate **volume** in this calculation. The game uses actual volume by type. The sequence is metal, plastic, glass, rubber, electronics and paper (`data/junk.json:4–48`). Biome and piece sizes can change the mix. A pure load doubles its own material value. A Perfect load multiplies by 1.5. A heavy overfill can incur ×0.8, with the hand press floored at the loose rate. Loose trash before the press earns material value ×1.3 × value multiplier × T (`autoload/Economy.gd:407–452`, `core/pace.gd:336–353`, `data/patch.json:4–25,29–43`).
- Bigger Hopper raises capacity 20%. Auto-Sort raises value 15%. Heavy Junk and Long Nights add ×1.20 and ×1.10 on Anvil. Heavy Junk also slows scooping by 10%. Research grants and modifiers apply on an empty landing. See `data/upgrades.json:35–50,114–133`, `data/research.json:28–29`, `data/cradle.json:20–25`, `autoload/Economy.gd:114–132` and `systems/cradle_mode.gd:694–705`.
- Autoplay tries to press at 90% or more, sometimes earlier. The best streak tier reached while filling gives 3% per 30 points up to 15% (`tools/autoplay.gd:1130–1146`, `player/patch.gd:1535–1546`, `systems/events.gd:586–615`, `systems/streak.gd:34–35,54–60,83–92`, `data/events.json:33`).
- At a normal scale the default bin gives 1, level 3 home adds 0.20. A tier 3 bin would give 1.18 instead of 1, raising this sale to 15,637 at n = 3. Autoplay can build the bin. I found no routine Anvil purchase of a bin upgrade. A bare outpost starts at 1 and adds its own bonus through the separate scale factor (`automation/depot.gd:119–128,341–359`, `automation/hub.gd:49–50`, `data/hub.json:7–11`, `data/trash_bin.json:4–8`, `data/outposts.json:8–11`, `tools/autoplay.gd:834–837,1894–2044`).
- At n = 3, Chest 15 and Pressure 10 give 6,834 per equivalent 93% load. Chest 25 and Pressure 30 give 22,503. A larger chest increases the amount per handoff. Pressure raises income per unit.

### How one delivery reaches the wallet

A reachable loose bale can be adopted after 3 s at rest. Pads, feeders, proximity to the depot and access affect eligibility. The record keeps the raw price and strips the trade factor out of its fallback value. A Haul Bug has six slots before upgrades. Drip Blueprint and Haul Routes grant one more each on Anvil. It can unload before filling the fork (`robots/sphere/sphere_bales.gd:16–24,342–386,409–442`, `robots/sphere/sphere_robot_kinds.gd:104–112`, `data/robots.json:71–85`, `data/research.json:35,57`).

At unloading, raw hand bales and outpost cargo go through the scale's factor once. Ordinary robot cargo sold directly gets T once. The two subtotals go into one crew credit. Cargo actually placed on the conveyor waits for its own sale or recycling. In particular, a crew credit can include hand bales. Counting robot-made bales alone will miss the largest potential payment. I found no second multiplication by T on these paths (`robots/sphere/sphere_crew.gd:3186–3199,3217–3263,4296–4309,4472–4489`, `automation/depot.gd:341–359`).

One Scrap Cutter bale of 20 crew units is worth 20 × 0.75 × 0.7 = 10.5 before trade. A Mk I Cutter working continuously in sight takes 2.4 × 0.35 × 0.9 = 0.756 units/s. At n = 3 that gives about 319 Ingots/min in direct sales per Cutter before travel, interruptions or delivery delays. Anvil's unseen pace starts at 30% and falls to 10% at 2% cleaned. Non-native cleaners also work at 70% of their usual ground pace. The crew ledger uses 63 units per ordinary land hex. Do not price 407 crew units for it (`data/robots.json:474–492`, `data/crew_pace.json:46–56`, `core/crew_rate.gd:9–21,53–57`, `core/sphere_work.gd:9–14`, `planet/orbit/sphere_field.gd:18`, `robots/sphere/sphere_crew.gd:263–299,2643–2645,3798–3822`).

## Other sources to check

| Source | What it can pay and when |
|---|---|
| Landmark gifts | Coilworks, Furnace Row, Tipple Junction and Slagback Quarry give 2,500, 5,000, 9,000 and 15,000 once. Their respective wake costs are 600, 2,400, 9,600 and 38,000. The combined net for all four is −19,100 before the yard and crew bills. `data/planets/anvil/planet.json:201–204`, `planet/sites/hub_plan.gd:432–491`. |
| Goals | The first four together have a face value of 1,600. Through 40 clean hexes the first 14 total 26,600. Through the next robot and 80-hex goals the first 19 total 62,600. The card folds up to three consecutive eligible goals per normal story completion, stopping at the first unmet requirement. The largest such group in those 19 pays 24,000. The three just before 25% can pay 60,000 only after barriers including 120 clears, 200 sales and 10 builds. The 25% goal itself is later than the 20% mark recorded at minute 212 in `docs/PACING.md:90`. |
| Bloom | **61,800 + 1,800 = 63,600 exactly.** Check `bloom_done` for `wide_bloom` and `first_meadow`. Wide Bloom needs six thriving districts or 3% of the entire survey. The latter is roughly 17,695 land cells at frequency 256 and 10% water. First Meadow needs 25 Thriving hexes. Those thresholds are far apart on a fresh world. This exact match is weak evidence by itself. The card counts land in base regions, so 3% on that card alone cannot establish this payment. Evergreen gives 253,000 at 12 thriving districts or 5% of the survey. `data/bloom.json:2–18`, `systems/bloom.gd:66–109,129–136,262–301`, `planet/planet_data.gd:287–299`, `planet/orbit/globe_spec.gd:41–42`, `planet/sites/site_manager.gd:663–669`, `data/planets/anvil/planet.json:3–6`. |
| Requests | **Zero from normal Anvil autoplay.** `tools/autoplay.gd:1828–1835,1957–1963` requires the active key `contracts_done`. Of the four later routes only Rime asks for that (`data/planets/rime/route.json:102–105`). A person can claim a completed request at the board. Cash offers use 90/120/150/180 seconds by tier, set at offer creation with breaks at 12/40/100 clean hexes. Parts offers pay zero local money. `systems/contracts.gd:65–71,106–113,507–524`, `data/events.json:36–47`. |
| Events | Supply Drop is off and Rain Shower excludes Anvil and Rime. Resolving Robot Hiccup after five robots or photographing a Wildlife Visit after the photo lesson and hex level 4 can give 50 s or 60 s of income, subject to the cap below. `data/events.json:3–24`, `systems/events.gd:102–124,666–671,1106–1118,1255–1271`. |
| Lumi levels | On reaching level L, take the 30 s quote below and clamp it between 5L and the larger of 8 × L^1.5 and 0.004 × total earned, then round. For example at level 10 with 100,000 earned, at most 400. `systems/lumi_level.gd:86–92,272–282`, `data/lumi_level.json:27–37`. |
| Recycler and Auto-Baler | The Recycler pays 25% of raw bale value with Parts. It skips the scale and T. Our 845.70 bale yields 211.43 local money that way at any n. The Auto-Baler uses 0.85 for value and skips Perfect grading. Its bales can still reach the scale. `automation/recycler.gd:97–121`, `automation/auto_baler.gd:191,242`, `data/stations.json:10–18,25–29`. |
| Away crews | **Zero on the first uninterrupted visit.** Closed-game time earns nothing. Only visited worlds other than the current one accrue play seconds. On return, a crew with a valid claim can collect after 120 s away, up to 24 h of play, using the planet's own T. The remote factor is 0.5 before pace and boosts. Above twice the next wake cost, pay eases over a scale of one such bill. The in-world return message for a local yard reads a log of money already paid. `systems/remote_progress.gd:15–24,71–79,157–166,455–471,553–559,614–626,647–705`, `data/telescope.json:10–16`, `planet/orbit/orbit_crews.gd:259–294`. |

The planet's goal chain replaces the shared one. A row with `pay_least` pays up to its face value, limited by the larger of that floor and 10% of lifetime local earnings, rounding a reduced amount down to two significant digits. The next row reads the updated earnings. Several story steps can finish in one minute. The three-row limit applies to one fold. See `story/planet_steps.gd:177–184`, `story/objectives.gd:733–739,1974–1976,2103–2110`, `story/goals.gd:326–342,392–408,436–466`, `data/planets/anvil/route.json:70–95`.

**What the income figure means.** For s seconds, local production rate R per second and lifetime production P, the cash quote is

```
share = s / 90
quote = round(min(max(40, R×s, 0.004×P×share), max(40, max(1,000, 0.05×P)×share)))
```

At P = 100,000, a 90 s request can pay at most 5,000, a 180 s request 10,000 and a 60 s event 3,333. Even at the most generous request tier a single claim of 63,600 needs about 636,000 production and a high enough recent rate. A 98,000 claim needs about 980,000. For a 60 s event those floors are about 1.91 million and 2.94 million.

`autoload/GameState.gd:120–181,293–348` keeps up to 60 s of production samples. It divides by the age of the oldest remaining sample, clamped to 10–60 s. After a quiet spell, a single 63,600 sale could briefly quote 6,360/s. The separate crew rate includes worker deliveries only. Away credits count toward P without entering the live window. Goals, wake gifts, Bloom payouts, level awards, events and requests count toward total earned without feeding either P or R. Refunds enter neither total. See `systems/events.gd:128–142` and `data/events.json:4`.

### Clear bonuses and field notes

A first clean pays 20 + 0.25 × the recorded hex total. An ordinary heap with physical pieces typically has total 407, giving 121.75. A distant unmaterialized cell has total 1, giving 20.25. A repeat gets the flat 20. A tracked land hex reaching Clean adds 25 once when sampled. Water, hub land, unpaid race clears and landing catch-up have different paths. See `scenes/slice_orbit.gd:536–547,575–582`, `autoload/Economy.gd:490–492`, `data/planet.json:14–15`, `planet/orbit/sphere_field.gd:418–443,1399–1403`, `core/sphere_work.gd:77–93`, `plants/hex_levels.gd:69–87,372–383`, `data/hex_levels.json:11–24`.

With automatic growth, each ordinary clear adds 10 field notes. A restored hex adds 3, a shard 20 and a robot bale 1, even before delivery. Blooms give zero. The base note price of 10 grows to 12.65 on Ochre and Tidewell (Soil Survey ×1.15 and Field Notebook ×1.10), 13.915 on Rime and Anvil (also Pollinator Survey ×1.10), using only arrival research. The grass and wildlife stipends together are capped at 90/min. See `systems/research.gd:14,122–126,429–457,682–689,739–771`, `data/research.json:3–5,40,43,54`, `plants/hex_levels.gd:243–264`.

Planting and watering by robots pay 8 apiece on completion per hex (`data/plants.json:6–7`, `robots/sphere/crew_tending.gd:192–201`). Scrap beetles can pay 100 × T rounded, but that encounter loads only on Verdance (`scenes/slice_orbit.gd:796–797`, `planet/sites/scrap_beetles.gd:103–106`, `data/scrap_beetles.json:3`).

Base keepers also clear cells while Lumi is elsewhere on the same planet. Anvil uses (2 + 0.5 × extra levels + 0.3 × robots) × local away pace per minute at each eligible far base. At level 2 with one robot and 30% pace, 0.84 distant land cells/min would earn about 155/min including notes and Clean. These are ordinary clear payments. Do not count them a second time as crew income (`planet/sites/base_keepers.gd:48–88,115–146`, `data/hub.json:4`).

## A comparable first hour

Use the same hypothetical wake minutes as the G77 Parts estimate. This is a price comparison with fixed quantities of work. It does not forecast when a player can afford each unlock. In particular that schedule gives Anvil **two** far bases at minute 31. The five-bale explanation above needs the third to have opened earlier.

| Input | Ochre | Tidewell | Rime | Anvil |
|---|---:|---:|---:|---:|
| Minutes of far wakes | 12, 28, 44, 54 | 11, 20, 30, 38, 53 | 14, 28, 37, 51 | 17, 28, 47 |
| Arrival grants tiers below | 3 | 3 | 4 | 5 |
| Chest volume | 120.96 | 134.4 | 134.4 | 134.4 |
| Value multiplier | 4.42 | 3.40 | 4.301 | 5.1612 |
| Hand bale before scale and trade | 651.83 | 557.12 | 704.75 | 845.70 |
| Direct Scoopie bale before trade | 5.40 | 5.40 | 7.56 | 7.56 |
| Distant land clears | 10 | 60 | 10 | 20 |

- Sell two reference bales per minute at home. For this comparison also buy home levels 2 and 3 at the times of the first two far wakes. Those are separate purchases. Rich Salvage gives Ochre ×0.90 capacity and ×1.30 value. Tidewell has neither. Rime has Long Nights. See the four `data/planets/<world>/homeward.json` files and `data/cradle.json:20–25`.
- Add 26 full Scoopie sales at minutes 9.5, 11.5, …, 59.5. Use 12 × 0.75 × 0.6 or, with Bale Tuning, 14.4 × 0.75 × 0.7 (`data/robots.json:8–26`, `data/research.json:36`). The robot row prices only this sample of deliveries. Also count 40 fresh land cells with pieces, the distant cells above, Clean on all, 10 notes per clear and one per robot bale.
- Include the Bot Bay's 150 one-time kit on purchase (`ui/bench_tiers.gd:123–137`), site gifts in data order and four completed Anvil goals at full value. This assumes enough earnings when they fold. Assume no other money goals, including Ochre 20%, Tidewell 30% and Rime 15%. See the four `planet.json` hub lists and `route.json` lines 61, 1117–1140, 310–311 and 70–73 respectively.

| Local money in one hour | Ochre Glass | Tidewell Salt | Rime Ice | Anvil Ingots |
|---|---:|---:|---:|---:|
| Hand bales | 775,571 | 2,687,116 | 174,074 | 532,528 |
| Scoopie | 1,337 | 5,742 | 399 | 1,029 |
| Wake gifts | 5,500 | 60,000 | 4,000 | 16,500 |
| Bot Bay kit | 150 | 150 | 150 | 150 |
| Clear and Clean | 6,323 | 8,585 | 6,323 | 6,775 |
| Field notes | 6,654 | 12,979 | 7,319 | 8,711 |
| Selected goals | 0 | 0 | 0 | 1,600 |
| **Sample receipts** | **795,535** | **2,774,572** | **192,265** | **567,293** |
| Home purchases | 8,730 | 8,730 | 8,730 | 8,730 |
| Wake bills | 50,600 | 250,600 | 24,100 | 12,600 |
| Far benches and Bays | 2,400 | 3,000 | 2,400 | 1,800 |
| Robot purchases | 5,773 | 8,205 | 5,773 | 3,317 |
| Other machines and board | 0 | 0 | 9,750 | 1,750 |
| **Selected bills** | **67,503** | **270,535** | **50,753** | **28,197** |
| **Receipts less these bills** | **728,032** | **2,504,037** | **141,512** | **539,096** |

Totals use unrounded receipts. Other hires' work, stipends, restoration, shards, levels, events, claims, recycling, flights, extra equipment and upgrades are outside this comparison. Each world starts with an empty wallet. Parts can delay these purchases.

Home costs include 1,500 + 6,000 for levels, 180 + 1,000 for Bay and Desk and 50 for the tower. A rebuilt tower can recover its previous relay level. Each far bench and Bay costs 150 + 450. Add 250 + 1,500 for Conveyor and Recycler on Rime and Anvil and 8,000 for Rime's Request Board. Rime wakes start at 2,000 × 1.8^n, rounded to two significant digits. The other three start at 600 × 4^n with a 200,000 override at n = 4. A charged hop costs 200 × T rounded the same way. See `data/hub.json:4–11`, `data/workbench.json:11–14`, `data/signal_tower.json:6–9`, `story/signal_tower.gd:28–32,50–52`, `data/planets.json:21`, `data/stations.json:3–29`, `automation/hub.gd:105–123,156–159` and `planet/sites/orbit_sites.gd:1057`.

Price manual hires as ceil(base × 1.35^k), with k the count already priced of that type, including queued orders and excluding fabricator robots. Use three Scoopies, two Haul Bugs and a Finder, plus three Sand Sifters on Ochre, three Frost Plows on Rime or one Scrap Cutter on Anvil. Tidewell instead has five Scoopies, three Haul Bugs, a Finder and three Dredgers. See `data/robots.json:3,19,81,117,326,379,432,485`, `robots/fleet.gd:173–193`, `robots/sphere/sphere_fleet.gd:147–151` and `core/currencies.gd:328–329`.

**Sensitivity to the third wake** is large. Anvil's four phases pay 8,986, 22,385, 147,628 and 353,530 in hand sales. The last 13 minutes supply 66% of that hour's hand income. Move Tipple Junction from minute 47 to 31 and the same 32 bales earn an extra 310,796. A wake time is more useful here than the average hourly rate.

## How to settle it on the next run

1. Compare the two pairs of adjacent `log` rows around minutes 31 and 36 in `screenshots/autoplay_report.json`. Use `t`, `planet`, `cubes`, `earned`, `rate`, `hexes`, `goals`, `stats.robot_bales` and the `timeline` goal and request entries. `hub` is the home level. Get n and the trade change from the successful `[arc] … hub … restored … sales` lines and the built array. Check `bloom_done` and `goals_done` on both sides. See `tools/autoplay.gd:13–24,388–392,535–543,1520–1521,1961,3072–3090,3172–3175`.
2. On a diagnostic run record each sale's time, origin, raw value, cargo count, streak, scale factor, n, T and amount credited. Split adopted hand bales from robot work before they become one `CREW_SALE`. Record each reward ID, purchase and refund separately. A wake and unload can share a frame.
3. On a single uninterrupted landing reconcile wallet change = change in earned − spending + refunds, allowing for rounded snapshots. Only compare `rate` with live production. A matching total with a different payer would change which trial to run.

## Three small trials, one at a time

1. **Soften the excess on Anvil after the third wake.** Test only while another site remains. Try full local sale pay up to one next-wake bill, then ease over one bill using `Currencies.ease_over` (`core/currencies.gd:41–55`). Apply once to both hand and crew sale paths. Leave away pay and gifts alone. With a bill of 38,000 and 6,400 held, the five reference bales pay 58,480 instead of 67,987. Using the existing away threshold of two bills leaves this first payment intact. With 70,000 held, seven pay 40,153 or 58,674 respectively. Verify split and combined deliveries agree and spending restores headroom.
2. **Try Anvil pace 3.6 instead of 3.2.** Ordinary trade receipts drop 11.1% at every n. The five bales pay 60,433. The hour loses 59,284 in hand and Scoopie sales. Recheck flight prices, away estimates and time to the first hire. This also slows the opening.
3. **Try a 10% Heavy Junk value bonus on Anvil.** Keep the scoop penalty and other worlds unchanged. The five pay 62,321 and the hour loses 44,377 in hand sales. Direct robot bales keep their price. If kept, update the 20% description in `data/cradle.json:25` for this variant.

For each, compare the largest minute gain, the time to afford the next base in both currencies, the first Bot Bay and the last few wakes. Keep an unchanged run beside it. If Bloom or a goal accounts for the jump, revisit that reward before touching trade.
