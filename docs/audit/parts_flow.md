# Where Parts go in the first hour

Scope is the first visit to each later world in `3040868762cc25c7c76b423076f6b2db4a16adf0`. This is a source audit and a worked example. No game run or price change. Line numbers below refer to that revision. Planet filenames in the tables are relative to `data/planets/<world>/`.

**Lumi's scoop is the largest source in this example.** At the mix below, 407 units of loose trash pay about 48 from material and 51 from finds. Three hexes' worth would cover Anvil's first three wakes and the three local Bot Bays combined, with about 107 left. The gates still require a crew, clean land, local money and jobs. On Anvil the first three wake gifts put just 40 Parts back. A Finder and Recycler can keep paying after the scoop slows.

## What was measured

The test player in G77 (26 December, 08:17 UTC orders) started Anvil empty. The wallet shows what remains after purchases.

| Anvil interval | Opening → closing Parts | Change | Net Parts/h at that pace |
|---|---:|---:|---:|
| 0–10 min | 0 → 385 | +385 | 2,310 |
| 10–38 min | 385 → 3,800 | +3,415 | 7,318 |
| 0–38 min combined | 0 → 3,800 | +3,800 | 6,000 |

The net rate in the second interval is over three times the rate in the first. The snapshots give no item counts, paid orders or balance between samples. Gross income equals the change plus spending. Neither endpoint reaches even the lower scoop threshold of 5,000. A temporary crossing between them is possible.

`docs/PACING.md:229–239` confirms the empty starts, the first robot at 1.5–3.5 minutes and no Parts shortage on the Tidewell and Rime runs. The older balances in lines 69–77 include carried supplies. In this revision `systems/cradle_mode.gd:777–817` starts a new slot with `own_parts`, so `systems/campaign_parts.gd:142–154` skips restoring a shared wallet. Each arrival grants research only (`systems/homeward.gd:1010–1042`, `data/planets/ochre/homeward.json:2`, `data/planets/tidewell/homeward.json:2`, `data/planets/rime/homeward.json:2`, `data/planets/anvil/homeward.json:1`). Earlier slots may differ.

## A comparable hour on each planet

The tables price the same amount of hand cleaning in four different opening routes. Each number is Parts for **one hour**, so it is also the rate in Parts/h for that hour. A one-time gift contributes once. Do not repeat it in a second hour.

- Start at zero. Use an upgraded scoop and no optional find buffs. Give Lumi 16,280 units of loose trash in 14,800 delivered bites, averaging 1.10 units and 4.11 bites per second across the hour. Use the unmodified type weights for both volumes and bite counts. That is 40 hexes' worth of volume. Give Lumi 40 first clears separately. Partial cells, swept remnants and shared work mean those counts can differ.
- Use rounded wake times from a route estimate, in minutes since landing. Anchors are `docs/PACING.md:20–65,81–94` (Rime reaching base 3 around minute 22, Tidewell approaching base 6 around 41, Ochre's later lamp roads around 97, Anvil's 20% much later). These help place each route in its first hour. The individual minutes and amounts of work below are assumptions. The tables stop at a completed wake, without charging a partial next yard.
- Put one Finder to work from minute 12 once Haul Bug Plans are open. Assume 60 successful searches by minute 60. Allocate both first clears and searches uniformly across their active minutes, rounding cumulative counts to the nearest integer with halves up. Lists run from zero far bases through the last wake, in order. Further crew activity can meet route milestones, including Tidewell's 100 clears. It earns no extra personal hex salvage.
- Use 25,000 total Lumi XP and an available keepsake. Include the paid home Bay, no optional event or Parts-paying request, and no early completion of side goals unless listed. The Recycler examples use full 12-unit bales with a dominant type outside metal, plastic and glass, base yield. Incoming bales can use trash that already paid on pickup.
- Quote every scoop below the wallet threshold. Spending through the hour keeps that plausible. These are conditional expectations, without a simulation of individual rolls or purchase times. Each example subtracts a specified set of purchases. Local currency, research time and travel may delay any of them. Gross totals use unrounded values, then display one decimal. Sub-unit balances accumulate separately.

## Ochre

Estimated wakes in minutes 12, 28, 44, 54. The Fallen Wheel and Bench Cut alone more than cover the 213 in wake fees. The three Sand Sifters answer the local fleet step (route.json:10–11,16,20).

| Source | Parts/h | Rule and inputs |
|---|---:|---|
| Lumi, material | 1927.2 | 16,280 units at the mix below. `scenes/slice.gd:153–167`. |
| Lumi, finds | 2049.0 | 110.4 expected rolls that pay × 18.56. `player/patch.gd:1715–1754`. |
| First clears | 74 | 8, 11, 10, 7, 4 clears by phase. `systems/hex_salvage.gd:21–38`. |
| Ordinary robots / Finder | 374 | Ordinary work pays 0. Searches by phase 0, 20, 20, 13, 7. `robots/sphere/sphere_crew.gd:3286–3300`. |
| Recycler | 0.0 | Research below tier 3 known. Leave the Recycler unresearched this hour. `automation/recycler.gd:97–119`. |
| Goals | 0 | First goal pays 100 at 20%, well beyond the 3% route step here (route.json:21,61). |
| Wake gifts | 320 | 120, 0, 200, 0 on bases 2–5. `planet.json:100–136`. |
| Home Bot Bay | 55 | Once on purchase. `ui/bench_tiers.gd:123–138`. |
| Lumi levels / research | 25 | 10 + 15 at levels 5 and 10. Research pays 0 directly. `systems/lumi_level.gd:97–109,252–276`. |
| Other offers | 0 | No extra Parts claimed. `systems/contracts.gd:514–517`, `systems/events.gd:653–671`. |
| **Gross** | **4824.2** | Before purchases. |
| **Spent** | **−957** | Selected purchases below. |
| **Balance change** | **+3867.2** | From zero, before rounding to wallet units. |

**What the hour buys**

- Home Bay, levels 2–3 and Research Desk cost 170.
- Wakes cost 30 + 42 + 59 + 82 = 213. 4 far Bays cost 80. One outpost costs 26.
- 3 Sand Sifters (255), 3 Scoopies (110), 2 Haul Bugs (88) and one Parts Finder (15) cost 468 at the Bay.

## Tidewell

Estimated wakes in minutes 11, 20, 30, 38, 53. Two Dredgers are on the route. The example includes a third, covers Coral Reach and exceeds the ten-robot step (route.json:42,86,111–164,207–236). Five outposts and both tower upgrades still cost less than the five wake gifts.

| Source | Parts/h | Rule and inputs |
|---|---:|---|
| Lumi, material | 1927.2 | 16,280 units at the mix below. `scenes/slice.gd:153–167`. |
| Lumi, finds | 2049.0 | 110.4 expected rolls that pay × 18.56. `player/patch.gd:1715–1754`. |
| First clears | 90 | 7, 6, 7, 5, 10, 5 clears by phase. `systems/hex_salvage.gd:21–38`. |
| Ordinary robots / Finder | 486 | Ordinary work pays 0. Searches by phase 0, 10, 13, 10, 18, 9. `robots/sphere/sphere_crew.gd:3286–3300`. |
| Recycler | 0.0 | Research below tier 3 known. Leave the Recycler unresearched this hour. `automation/recycler.gd:97–119`. |
| Goals | 0 | First goal gives 300 for drive Mk VI (route.json:1052–1061). Budget no drive until its 25% gate. |
| Wake gifts | 1400 | 200, 300, 200, 300, 400 on bases 2–6. `planet.json:8–15`. |
| Home Bot Bay | 55 | Once on purchase. `ui/bench_tiers.gd:123–138`. |
| Lumi levels / research | 25 | 10 + 15 at levels 5 and 10. Research pays 0 directly. `systems/lumi_level.gd:97–109,252–276`. |
| Other offers | 0 | No extra Parts claimed. `systems/contracts.gd:514–517`, `systems/events.gd:653–671`. |
| **Gross** | **6032.2** | Before purchases. |
| **Spent** | **−1994** | Selected purchases below. |
| **Balance change** | **+4038.2** | From zero, before rounding to wallet units. |

**What the hour buys**

- Home Bay, levels 2–3 and Research Desk cost 170. Signal Tower II + III cost 60 + 300 = 360.
- Wakes cost 30 + 42 + 59 + 82 + 60 = 273. 5 far Bays cost 100. 5 outposts cost 26 + 42 + 67 + 107 + 171 = 413.
- 3 Dredgers (292), 5 Scoopies (225), 3 Haul Bugs (146) and one Parts Finder (15) cost 678 at the Bay.

## Rime

Estimated wakes in minutes 14, 28, 37, 51. Three Frost Plows, the Recycler and three requests are explicit steps (route.json:28–43,81–96). Choose local-money requests. A Parts template adds the amount on that offer.

| Source | Parts/h | Rule and inputs |
|---|---:|---|
| Lumi, material | 1927.2 | 16,280 units at the mix below. `scenes/slice.gd:153–167`. |
| Lumi, finds | 2049.0 | 110.4 expected rolls that pay × 18.56. `player/patch.gd:1715–1754`. |
| First clears | 76 | 9, 10, 6, 9, 6 clears by phase. `systems/hex_salvage.gd:21–38`. Carry 0.5. |
| Ordinary robots / Finder | 394 | Ordinary work pays 0. Searches by phase 3, 17, 11, 18, 11. `robots/sphere/sphere_crew.gd:3286–3300`. |
| Recycler | 289.2 | Research below tier 4 known. Recycle the 12 bales requested in route.json:81–83. `automation/recycler.gd:97–119`. |
| Goals | 0 | Skip the optional ice block, worth 80 if completed. Next is 150 at 15% (route.json:280–281). |
| Wake gifts | 640 | 200, 0, 40, 400 on bases 2–5. `planet.json:220–231`. |
| Home Bot Bay | 55 | Once on purchase. `ui/bench_tiers.gd:123–138`. |
| Lumi levels / research | 25 | 10 + 15 at levels 5 and 10. Research pays 0 directly. `systems/lumi_level.gd:97–109,252–276`. |
| Other offers | 0 | No extra Parts claimed. `systems/contracts.gd:514–517`, `systems/events.gd:653–671`. |
| **Gross** | **5455.4** | Before purchases. |
| **Spent** | **−1112** | Selected purchases below. |
| **Balance change** | **+4343.4** | From zero, before rounding to wallet units. |

**What the hour buys**

- Home Bay, levels 2–3 and Research Desk cost 170. Request Board costs 150. Conveyor and Recycler cost 12 + 45 = 57.
- Wakes cost 30 + 36 + 43 + 52 = 161. 4 far Bays cost 80. One outpost costs 26.
- 3 Frost Plows (255), 3 Scoopies (110), 2 Haul Bugs (88) and one Parts Finder (15) cost 468 at the Bay.

## Anvil

Estimated wakes in minutes 17, 28, 47. The home upgrades and first Cutter come before the 30-hex step (route.json:7–19). The 20- and 40-hex goals add 20 and 30 if earlier requirements clear. The modeled hourly net trails the measured pace through minute 38. A faster scoop, more recycled bales, fewer purchases or other rewards could close that gap.

| Source | Parts/h | Rule and inputs |
|---|---:|---|
| Lumi, material | 1927.2 | 16,280 units at the mix below. `scenes/slice.gd:153–167`. |
| Lumi, finds | 2049.0 | 110.4 expected rolls that pay × 18.56. `player/patch.gd:1715–1754`. |
| First clears | 69 | 11, 8, 12, 9 clears by phase. `systems/hex_salvage.gd:21–38`. Carry 0.5. |
| Ordinary robots / Finder | 340 | Ordinary work pays 0. Searches by phase 6, 14, 24, 16. `robots/sphere/sphere_crew.gd:3286–3300`. |
| Recycler | 867.6 | Research below tier 5 known. Recycle 36 bales, for example 144 feeder admissions at one in four. `automation/recycler.gd:97–119`. |
| Goals | 10 | Pay the first 10-bale goal after the scoop, press and perfect bale. Stop at a prior unmet condition before the 20-hex goal (route.json:70–83). |
| Wake gifts | 40 | 0, 40, 0 on bases 2–4. `planet.json:198–203`. |
| Home Bot Bay | 55 | Once on purchase. `ui/bench_tiers.gd:123–138`. |
| Lumi levels / research | 25 | 10 + 15 at levels 5 and 10. Research pays 0 directly. `systems/lumi_level.gd:97–109,252–276`. |
| Other offers | 0 | No extra Parts claimed. `systems/contracts.gd:514–517`, `systems/events.gd:653–671`. |
| **Gross** | **5382.8** | Before purchases. |
| **Spent** | **−789** | Selected purchases below. |
| **Balance change** | **+4593.8** | From zero, before rounding to wallet units. |

**What the hour buys**

- Home Bay, levels 2–3 and Research Desk cost 170. Conveyor and Recycler cost 12 + 45 = 57.
- Wakes cost 30 + 42 + 59 = 131. 3 far Bays cost 60. 2 outposts cost 26 + 42 = 68.
- 1 Scrap Cutter (90), 3 Scoopies (110), 2 Haul Bugs (88) and one Parts Finder (15) cost 303 at the Bay.

## How to recalculate income

**Two payments at pickup.** `planet/orbit/sphere_field.gd:33–35,142–146,384–418,611–623,1368–1374` normalizes a cell to 407 units. In `player/patch.gd:1286–1289,1370–1382` each delivered bite (normally up to 1.22 units) rolls for a part, then pays by volume. A large piece can roll more than once. The base rate is 3 pulses/s with one target (`data/patch.json:4–8`). Scoop Speed adds 40% per level and Scoop Size adds targets (`data/upgrades.json:133–142,284–293`, `player/patch.gd:1180–1196`). The reference rate assumes portable upgrades and time actually spent cleaning.

For volumes M, P, G of metal, plastic and glass, material Parts = `0.30 M + 0.12 P + 0.15 G` (`data/hub.json:5`). For metal and electronics bite counts m, e, expected finds = `0.012 m + 0.06 e` (`data/robots.json:557–560`). The roll weights 50/28/14/6/2% pay 5/12/30/75/200 respectively. Mean 18.56 per successful find (`data/parts.json:4–8`, `systems/robot_parts.gd:15–27`). Rusty through Legendary pay those amounts once, even though the find counter goes up by one.

For this comparison the metal/plastic/glass/rubber/electronics/paper weights are 1.2/1.6/0.7/0.7/0.45/0.9, total 5.55 (`data/junk.json:4,14,27,32,39,47`). That gives 0.118378 Parts per volume unit and 0.007459 finds per bite. Spawn weights describe pieces. Actual volumes, bag substitutions, biome swaps, material choice and final short bites change both averages. Replace them with collected volume and bite counts by type when a log exists.

**When the rate changes.** The design buff can multiply the roll chance by 1.08 and the Echo codex unlock by 1.2 (`data/designs.json:9`, `player/patch.gd:1715–1720`). Together they add about 607 Parts at this volume before throttling. The first Haul Bug luck floor requires a short `hex10` or `haul` card and a qualifying bite (`systems/haul_luck.gd:21–39`, `data/parts.json:20`). The four later routes have their own step IDs. No guaranteed roll is budgeted.

At or above `max(5,000, next rocket's Parts price)`, multiply material and find chance by 0.25. The value of a successful find stays unchanged. Check the actual local rocket tier. Mk IV next means 10,000, while no next tier means 5,000 (`systems/robot_parts.gd:32–37`, `data/parts.json:22`, `automation/rocket_tiers.gd:22–25,45–46`, `data/rockets.json:5–7`). Spending below the threshold restores the full rate. The two scoop rows together would give 994.1/h at continuous quarter rate versus 3,976.2/h at full rate. With half the same work on either side they give 2,485.1/h. With 20 or 60 equivalents entirely below the threshold they give 1,988.1 or 5,964.3/h. These are sensitivities for the scoop alone.

**Hexes and robots.** Only a first clear attributed to Lumi calls the personal payment (`scenes/slice_orbit.gd:558–563`). It pays `1 + 0.5 × hubs_woken` with the fractional remainder saved in `salvage_acc` (`data/parts.json:21`). Wallet fractions from other sources use `whole_carry` (`autoload/GameState.gd:225–245`). A crew's ordinary clear skips this payment. A fleet can still supply bales, meet goals and generate XP.

One Parts Finder can be owned or ordered (`robots/sphere/sphere_fleet.gd:136–142`). It needs Haul Bug Plans, for example 420 s after the first robot with four hexes cleared, or base level 3 with Salvage Logic (`data/research.json:9–12`, `data/robots.json:111–121`). Each new eligible dirty cell takes 15 work units and pays `2 × (1 + built far bases)`. At work rate 1 that means at most 240 uninterrupted searches/h, 480 Parts/h at home alone or 1,920/h at three far bases. Travel, invalidated targets and upgrades change that. Use the actual built count (`automation/hub.gd:126–140`, `robots/sphere/sphere_crew.gd:1651–1656,2621–2629,3286–3300`). The examples assume each wake and build coincide. Omitting the Finder removes the matching income row and saves 15.

**Recycler.** A processed bale with volume V, fill F clamped to 0.25–1.2, yield Y and dominant material rate d pays

```
flat = max(1, round(10 × (0.5 + F) × clamp(V / 12, 0, 1) × Y))
Parts = round_to_tenth(flat + 4 × V × d × Y)
```

Use d = 0.30/0.12/0.15 for metal/plastic/glass, otherwise their mean 0.19. At F = Y = 1 and V = 12 the respective payments are 29.4, 20.8, 22.2 and 24.1. Every extra 10 fallback bales adds 241 Parts. Processing takes 3.2 s per bale before feed delays, with one quarter of bale value in local money. Yield starts at 1 and gains 15% per upgrade (`data/stations.json:25–29`, `data/patch.json:18`, `data/upgrades.json:251–263`, `automation/stations.gd:133–134`, `automation/recycler.gd:97–121,201`).

A new feeder defaults to off. `tools/autoplay.gd:2023–2043,2127–2132` actually sets one in four when supplied despite the comment, and one in two when short or on a recycling card. This counts feeder admissions only (`automation/stations.gd:22–23,43–44,303–309`, `automation/conveyor.gd:298–311`). A human can leave routing off or feed manually. Zero Recycler throughput removes 867.6/h from the Anvil example. At 144 admissions, changing from one in four to one in two adds another 867.6.

**Lumi and research.** A new slot starts Lumi at level 1 (`data/cradle.json:5`, `systems/lumi_level.gd:114–119`). XP sources include 1 per scoop, 25 per clear and 20 per completed research project. Level L needs `round(150 × L^1.5)` to advance. Cumulative thresholds for 5, 10 and 15 are 2,553, 16,657 and 47,995 XP. Each fifth level gives a part of rarity `min(3, floor(L / 15))` plus `5 + 5 × floor(L / 10)`. An exhausted keepsake pool adds 15 each tenth level (`data/lumi_level.json:3–35`, `systems/lumi_level.gd:45–49,97–109,152–161,252–276`). Reaching only level 5 removes 15 from each example.

Field notes pay local money (`systems/research.gd:674–687`). Arrival grants projects **below** tier 3/3/4/5 respectively. A grant does not count as a finished project (`systems/research.gd:396–410`). Hence Rime and Anvil can buy the Recycler when the station is available. Ochre and Tidewell ordinarily need Auto-Baler research, home level 4, 1,600 local money and 150 s for Recycler research (`data/research.json:56–58`, `automation/stations.gd:150–169`). All still pay for the machine.

**One-time and contingent payments.** A wake increments the stat and pays its authored gift once (`planet/sites/hub_plan.gd:432–463,472–492`). Goal rows come from each planet's own chain. A story step can absorb up to three consecutive earned rows and stops at the first unmet row (`story/planet_steps.gd:177–184`, `story/objectives.gd:733–739,1975–1976,2106`, `story/goals.gd:392–408,436–466`). Reaching a later target alone does not release that money.

Requests can pay 25–130 Parts each at offer tiers split at 12/40/100 hexes. A Vintage part on the seventh track step is worth 75 (`data/events.json:36–46,50–56`, `systems/contracts.gd:66–71,514–517,601`). A handled Robot Hiccup can add 40–90 once five robots are present. Supply Drop is disabled (`data/events.json:6–19`, `systems/events.gd:1082–1099`). No event frequency is inferred. The optional fragment listener in `systems/robot_builder.gd:509–514,544–549` needs a live RobotBuilder node. I found no such mount in the globe slice and excluded it.

## Prices and alternatives

The four purchase lists use the same price rules. Availability depends on unlocks and local money. Only the named purchases are in each sample bill.

| Purchase | Parts price | Gate and source |
|---|---:|---|
| Home Bot Bay | 35, then +55 | First tower and a clear. Only the home purchase brings the grant. `data/workbench.json:11–14`, `systems/camp/hub_builds.gd:350–351`. |
| Home levels 2/3/4/5 | 40/70/80/90 | Buy in sequence. `data/hub.json:8–11`, `automation/hub.gd:174–179`. |
| Research Desk / Request Board | 25/150 | Home levels 2/3 respectively, after the preceding bench tier. `data/workbench.json:13–14`. |
| Signal Tower I/II/III/IV | 0/60/300/1,200 | The first still costs 50 local money. `data/signal_tower.json:6–9`, `story/signal_tower.gd:52`. |
| Bin II/III/IV/V | 0/10/30/80 | Progressive bin upgrades. `data/trash_bin.json:5–8`. |
| Conveyor / Auto-baler / Recycler | 12/30/45 | Research and then construction. `data/stations.json:6,13,25`. |
| Far bench / Bay / Locker / Sled Post | 0/20/120/40 | Prices at each yard. A bench costs only local money. `data/planets.json:15–21`, `planet/sites/far_yard.gd:160–163`. |
| Outpost repair, then upgrades | 26 initially, upgrades 60/155 | Repair costs `ceil(26 × 1.6^repaired)`. Assume cumulative on the globe. `data/outposts.json:6–11`, `automation/outposts.gd:227–232,356–362,399–405`. |
| Far wake | 30 initially | See below. Each payment precedes its gift. |
| Manual robot | 15–140 for first of type | Bay order formula below. Robot Mk steps cost 200/700/2,000 per type (`robots/fleet.gd:238–263`). |
| Bot Fabricator | 300 then 250/600 | Ochre after two wakes, others from Tidewell onward. `data/fabricator.json:17–35`, `robots/fabricator/bot_fabricator.gd:115–149,176–180`. |

Wake number n+1, with n already awake away from home, costs `nice(30 × 1.4^n)`, except Rime uses 1.2. Round to a whole number below 100, then to two leading digits. The fifth far wake on Ochre, Tidewell and Anvil has the 60 override. Tidewell and Anvil also have later overrides, including Anvil's base 9 at 240 rising by 10 each to 350 at base 20 (`data/hub.json:4`, `data/planets/tidewell/homeward.json:4–5`, `data/planets/rime/homeward.json:3`, `data/planets/anvil/homeward.json:1`, `automation/hub.gd:92–123`, `planet/sites/hub_plan.gd:295–300,361–365`, `planet/sites/hub_purpose.gd:394–406`). The sample yard counts use default and custom build, robot and outpost steps (`planet/sites/hub_plan.gd:171–195`).

A Bay charges `ceil(base × 1.2^priced_count)`. Count existing paid robots of the same type and queued Bay orders, excluding Fabricator production (`robots/fleet.gd:173–193`, `robots/sphere/sphere_fleet.gd:145–161`, `core/currencies.gd:328–329`). First prices are 30 Scoopie, 40 Haul Bug, 15 Finder, 70 Sand Sifter or Frost Plow, 80 Dredger and 90 Scrap Cutter (`data/robots.json:4,20,82,118,327,380,433,486`). The Fabricator instead charges `ceil(base × 0.35)` every time. A Scoopie costs 11 and a Haul Bug 14. The default 3:1 mix spends 47 per four builds, roughly 176/h at four minutes each or 705/h at one minute each, assuming uninterrupted production and room in the fleet.

The local rocket tier travels (`systems/homeward.gd:1087–1094`). Avoid automatically charging Mk II (150) or Mk III (local money only) on each world. Mk IV costs 10,000 if it is next and researched. The distinct Mk VI drive costs 500 on Tidewell after the 25% story gate, then its goal can return 300 (`data/rockets.json:5–7`, `docs/PACING.md:252–256`). No drive purchase is assumed in the hour.

## Three small changes to test separately

1. **Slow the scoop earlier on later worlds.** Trial the existing quarter share above 1,500 in place of 5,000 for new local wallets. Preserve the higher next-rocket reserve. For 20 equivalents collected while the wallet sits between those two limits, gross falls by 1,491.1. Check the opening Bay and first Haul Bug times, and whether buying a robot restores full income immediately. This is the first trial I would run for Anvil.
2. **Reduce the Recycler's material bonus on later worlds.** Test a material multiplier of 2 instead of 4 while keeping the flat payment. A full fallback bale would pay 19.6 instead of 24.1. That removes 54 on the twelve-bale Rime step and 162 in the Anvil example. Check the appeal of recycling against a full-price sale. For scale, removing the hex bonus per wake would save just 29 on Anvil and would touch every hand cleaner.
3. **Let the Fabricator use a little more of the surplus.** Trial the later-world `cost_mult` at 0.50 instead of 0.35, keeping the manual Bay and its first hires unchanged. The default four builds rise from 47 to 65. At a robot per minute that spends 270 more per full working hour. Paused or unaffordable lines spend nothing extra. Check that protected funds and crew supply at the next wake still work.

For the next run, log incoming Parts by reason, outgoing bills, cumulative feeder admissions and actual recycled volume, Finder searches, first clears by owner and minutes over the threshold. Sample at 10, 38 and 60 minutes. Compare the same save with routing off and with the test player's routing. That isolates a likely difference between a player and autoplay before changing any price.
