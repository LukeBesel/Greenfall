# Which awards can share one campaign?

At `e6725bd5b` the five open planets offer **122 cards**. I found no pair that forces an either/or choice in a fresh campaign. One profile can visit all five planets and keep its awards. Staying in one world slot cannot complete the set. The biggest risks are leaving the cleaner rescue until the shores are clean, trying to finish 30 research projects off Verdance and bringing forward a save that skipped Tidewell's notebooks.

This is a source and data audit. A full 122-card run, the placement of every scenery object and the frequency of overlapping toasts still need a player run.

| First visit | Cards in the Codex | What changed |
|---|---:|---|
| Verdance | 110 | Includes five secret cards and goals for later in the journey |
| Ochre | 113 | Three local cards appear |
| Tidewell | 116 | Three more |
| Rime | 119 | Three more |
| Anvil | 122 | Last three |

Of 138 definitions in `data/achievements.json`, 16 are held back. The 100 Steam IDs match `docs/steam/achievements.csv`. The other 22 active cards are in-game only, including all 12 local cards. An earned local card stays visible on return. A closed planet build filters the list further (`systems/achievements.gd:27–63`, `systems/homeward.gd:51–61`, `systems/one_planet.gd:16–20`).

## When to look

Hours start again at each landing. The windows below are opportunities, especially for optional play. I estimated the windows from [recorded test routes](../PACING.md). Verdance's steady run had a robot at 8.8 minutes, the west bank done at 39.5, six bases at 99.1 and 15% at 121.8. Ochre opened the way onward at minute 190. The 26 December runs took 224 minutes on Tidewell and 175 on Rime. Anvil's old 212 minutes to the 20% story mark predate two chapters of roughly 17 and 18 minutes (`PACING.md` lines 20–65, 81–110 and 239).

### First landing and free play

| Verdance hours | Action | Card IDs |
|---|---|---|
| 0–1 | Scoop, clear cells, press a first bale and try a perfect press | `first_scoop` `hex_1` `hex_10` `cube_1` `perfect_1` |
| 0–1 | First income, upgrade, research, robot and kilometre | `earn_1k` `upgrade_1` `research_1` `robot_1` `distance_1k` |
| 0–1 onward | Collect Parts and a shard, add Codex entries, build the bridge after the west bank | `parts_10` `shard_1` `codex_20` `trail_bellford_bridge_1` |
| 0–1 onward | Win a yard game, reach both Master scores, try outdoor throws | `yard_first` `yard_toss_master` `yard_cans_master` `throw_save_trip` `throw_arc` `throw_bin` `throw_far` |
| 1–2 | First hour of play, three additional bases, crew and cleanup | `time_1h` `trail_hubs_woken_3` `robot_5` `hex_50` `hex_100` `hex_250` |
| 1–2 onward | Lift level 2, lab, field equipment and filtered air | `lift_large` `research_10` `tractor` `rocket_cargo` `air` |
| 1–2 onward | First gardens, 25 Thriving hexes, one district, 2% then 5% on Verdance | `bloom_50` `restored_1` `restored_25` `bloom_meadow` `bloom_district` `bloom_verdance` `bloom_evergreen` |
| 1–2 onward | Repair outposts, build a charging pad, search the wilds and camp | `outpost_1` `outpost_3` `outpost_charge` `curio_5` `curio_15` `campfire` `wild_curio` |
| 1–2 onward | Cat care, a companion walk, deer and fish | `pet_cat` `adopt_cat` `trail_cat_friend_1` `trail_cat_styled_1` `trail_cat_walk` `spot_deer` `lake_fish` |
| 1–2 onward | Help a cleaner, win a race, win Flag Hunt, sweep one planet's courses | `trail_rescue` `race_first_win` `race_flag_hunt` `races_planet` |
| 1–2 onward | First 25 other awards, discs, scans and Lumi levels | `ach_25` `trail_cds_found_3` `trail_glim_scans_10` `trail_lumi_levels_10` |
| 2+ or revisit | Keep pressing manually while material remains | `pure_10` `lumpy_10` `perfect_50` `cube_100` `cube_1000` |
| 2+ or revisit | Local material weights and totals | `kg_metal` `kg_plastic` `kg_glass` `kg_rubber` `kg_electronics` `kg_paper` `kg_total` `kg_10t` |
| 2+ or revisit | Earnings, fleet, upgrades, travel, a base at level 5 and paid projects | `earn_100k` `earn_1m` `robot_15` `upgrade_50` `distance_10k` `hub_5` `research_all` |
| 2+ or revisit | Restore land, complete the album, finish wild and Verdance finds | `trail_hexes_restored_100` `trail_hexes_restored_1000` `extras_album_4` `wild_curio_all` `curio_all` |
| 2+ or revisit | Style robots and decorate, including all 18 kinds | `builder_mix` `builder_maker` `builder_hats` `late_decor_1` `late_decor_25` `late_decor_all` `late_charm_25` |

### Outer route and returns

| Planet and local hours | Action | Card IDs |
|---|---|---|
| Ochre, landing to 3+ | First off-world arrival, then Sam's line, six photo sites and OH-7's garden | `home_landed` `ochre_lamp_line` `ochre_photos` `ochre_load_42` |
| Tidewell, later in hours 0–4 | Deep water, bell, storm and the drive onward | `tidewell_whale` `tidewell_bell` `tidewell_storm` `home_drive_6` |
| Rime, landing then hours 1–3+ | Third outer world, lake after base 9, hall after 10, all 16 bases | `biome_3` `rime_lake` `rime_hall` `rime_bases` |
| Anvil, hours 0–4+ | Driver's book before the home light, all 20 bases | `anvil_nine` `anvil_home_light` `anvil_bases` |
| Any visits, hours vary | Eight shards, ten species, six photos and six radio songs | `shard_all` `naturalist` `wild_photos` `extras_radio_6` |
| All five visited, returns | Fifth flight on first return if travelling straight out, 11 robot types, 21 landmarks, finish the museum on Anvil | `trail_planet_flights_5` `robot_types` `landmarks_all` `museum_complete` |
| After the last tools, no measured finish time | Reach 100% on two, four, five planets, recover all four relics | `home_planets_2` `home_planets_4` `home_planets_5` `home_relics` |
| Final departure and return home | Homecoming and the 14th radio song if the other 13 are unlocked | `home_homecoming` `extras_radio_all` |

## What can block a complete save?

**Count long projects on one planet.** Travel keeps the earliest award stamp, Codex entries, shards, museum finds, trinkets and unlocked songs. It does not add together the worlds' work hours, distance, earnings, bale counts, material weights or completed projects. Wildlife also checks the shared animal entries and picture trinkets. Homeward copies visits, flights, restored planets, drive and relics back into each world's stats (`systems/locker_items.gd:106–136,214–236`, `systems/achievements.gd:129–186`, `systems/homeward.gd:706–724`).

* **Do the 30 projects on Verdance.** The 39 research entries include six study-only entries and Pump Works needs the Tide Pump. With the usual Salvage Logic and Wild Mint grants, 39 − 6 − 1 − 2 leaves exactly 30 regular completions at level 5 before later tools. Grants and story plans give no credit. Arriving on Ochre, Tidewell, Rime and Anvil grants 15, 15, 20 and 25 entries respectively. Even counting every remaining entry leaves at most 24, 24, 19 or 14 there. See `systems/research.gd:382–416`, `systems/homeward.gd:1038–1042` and `tests/test_research.gd:91–142`.
* **Rescue before the last shore is clean.** Keep two cleaners at one base. A working cleaner 25–55 m away must be on its own dirty sand or mud job, outside a nearby sweep. Approach within 4 m in 240 seconds. Going beyond 180 m cancels the chance. With no eligible dirt the event cannot start until some returns. Save material for Parts, manual bales and outdoor throws too (`robots/sphere/sphere_crew.gd:2579–2615`).
* **Check old Tidewell saves.** With `tw_harbour_answered` already set, a skipped chapter can have its numeric completion filled in while its required notebook key is missing. Check `tw_song`, `tw_lost` and `tw_wind` alongside `tw_song_deep`, `tw_lost_home` and `tw_wind_lamp` respectively. If all three keys and awards are absent, that save has at most 119 reachable cards unless the notebooks can be created again. See `tests/test_planet_achievements.gd:184–205`, `planet/planets/tidewell/song_run.gd:136–141,207–218`, `planet/planets/tidewell/lost_run.gd:79–103,152–160` and `planet/planets/tidewell/wind_run.gd:65–70,187–192`.
* **Check race seeds and old records.** The five course files match today's seeds. A mismatched older Verdance seed leaves no Flag Hunt. Another planet can still give Local Champion. Repeating a recorded win or Master score cannot repair a lost first-win or mastery stat, and an equal throw cannot repair a missing best-distance stat (`planet/races/races.gd:102–115,719–724`, `planet/games/yard_games.gd:115–124,342–369`).

### What to check on return trips

* The 25% tools lift Verdance's successive 68%, 80%, 90% and 97% limits. Ochre and Tidewell have limits of 75% then 90%, Rime 80%. Rime opens Anvil at 10% plus its story, so check for the beacon before leaving. Tidewell requires 25% and its story to open the way to Mk VI. Mk VII requires five complete surveys and full home meters. Plant the last seed and launch from the home complex (`data/homeward.json:7,36–51`, `data/planets/<id>/homeward.json`, `systems/homeward.gd:235–247,672–724`, `systems/homeward_director.gd:1140–1148`).
* The rocket reveals side towns after the main path. Rime needs the 11 main bases plus Snowcat Depot, Cold Store, Mess Hall, Ice Road Halt and North Shaft. Anvil needs all 19 main bases plus Old Smelt. These totals include the landing base (`planet/sites/hub_plan.gd:125–138,334–344`, `systems/achievements.gd:183–184`).
* The 21 landmark IDs fit exactly. Twelve common IDs plus two from Ochre's `dust_dunes`, two on Tidewell, four on Rime and one on Anvil leave no spare. Full cleanup fills junk entries. Approach scenery such as `dead_quiver_trunk`, `ocean_buoy` and `namaqualand_rocks_01`. Verify all nine extras actually spawn before promising a full set. The 11 robot entries also need all four local types (`core/planet_look.gd:49–94`, `data/junk.json`, `data/robots.json`, `systems/codex.gd:68–78,215–267`).
* Verdance's 36 curiosities include seven wild finds and `welcome_home` at site 4. The full museum checks 41 curiosities plus its other exhibits in the built museum on Anvil. The two `new_world` finds accept an outer campaign slot at its starting district even with the Ark's new-world option hidden (`story/eggs.gd:87–118,292–300`, `story/egg_props_late.gd:39–45`, `systems/museum.gd:190–228,269–305`).

## Which awards can land in one minute?

The first seven rows can share one check when all listed cards are still locked. The last row uses a separate clock.

| Trigger | Overlap |
|---|---|
| First bale pressed perfectly | First bale and first perfect bale. Purity can also count. Perfect and lumpy require separate bales. |
| First yard victory at Master score | First win plus that game's secret. |
| First throw lands in a bin from at least 20 m | Both public throw goals and the hidden bin goal. At 35 m it can also unlock the long throw. |
| Flag Hunt victory | Its secret plus the first race win if played first, or Local Champion if it finishes the planet. |
| Last custom slot filled with the third Settler part | Both robot outfit awards. The three pieces are shell, optic and glider. |
| First wild find is campfire, or the seventh wild find is Verdance's 36th | Campfire plus first wild, or both completion cards. |
| Fourth outer survey reaches 100% | Last relic plus fourth planet if Verdance is unfinished, otherwise last relic plus fifth planet. |
| Homecoming with the other 13 tracks unlocked | Radio checks every two seconds while running, so both can appear close together. |

See `player/patch.gd:1558–1571`, `planet/games/free_throw.gd:157–177`, the game and race writers above, `systems/robot_builder.gd:204–218,297–301`, `systems/homeward.gd:685–714` and `systems/extras/radio.gd:107–154,343–349`.

**Any 25th award** can add the count card on the same one-second poll. The checker makes two passes. A historic stamp for a higher threshold can backdate a lower one, so equal timestamps alone cannot prove a burst. Only the first check after loading folds more than three awards into one notice. Later checks announce each individually (`systems/achievements.gd:90–98,205–246,297–329`).

## What the player cannot easily infer

The Codex hides names, requirements and meters for exactly **five** cards (`ui/codex_screen.gd:1068–1140`). Master scores are on the yard boards, 24 in Trash Toss and 20 in Can Alley. Flag Hunt on Verdance has its own secret. The least signposted are the 35 m outdoor throw and the 20 m bin. After winning Trash Toss, use Follow view with material in the chest. Winning Can Alley adds throw speed. A small distance hint on that board would help without spoiling either number (`data/yard_games.json:5–41`, `planet/games/free_throw.gd:36–45`).

Several visible goals also deserve clearer hints.

* Tell players which planet holds their paid project count and when to look for a stuck cleaner.
* A restored tile and a Thriving tile use different counters. First Meadow checks 25 level-5 cells on Verdance. The district checks 60% of tracked entries. Verdance Bloom takes 2% or the Cradle's return, Evergreen 5% or twelve Thriving districts (`data/bloom.json:6–18`, `systems/bloom.gd:48–74,269–285`, `plants/hex_levels.gd:302–313`).
* The four album pictures are automatic at arrival, half clean, 25% Thriving and level 5. The fourteen radio tracks come from the base radio, separate from found CDs. Visit each outer planet and reach level 5 there. Ochre, Tidewell and Anvil each have an extra track at level 3. The other keys are the starting track, ten cleaned hexes and Homecoming (`systems/extras/album.gd:100–115,193–208,286–307`, `data/radio.json`).

## Held back

These 16 definitions cannot be newly earned through the current checklist. Keep them out of a 100% run even when an older save still carries their stamps (`data/homeward.json:18–21`).

`biome_1` `data_500` `hub_2` `extras_retire_1` `extras_visits_5` `home_answered` `late_bridge` `late_world_1` `late_world_3` `late_heirloom_1` `late_heirloom_20` `late_starseeds_100` `late_older_pod` `ark_1` `ark_10` `late_eggs_40`
