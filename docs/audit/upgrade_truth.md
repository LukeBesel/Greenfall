# What a level buys on the five globes

G153 • source audit at `a90c1c7b6` • 22 ordinary definitions, 28 generated fleet upgrades, 39 projects and two story plans. The additional tables cover the five Juno tracks and the separate level systems. The quoted descriptions are the **incoming** text. A dagger means the accompanying patch revises the wording. All stat names and IDs remain unchanged.

## Where a purchase can make no difference

- **Rocket Cargo** has no Mk IV offer on any normal later planet. Ochre and Tidewell need drive V, Rime and Anvil VI. Once the drive reaches V, the offer stops at III because the ship already has IV’s equipment. The project still leads to Dune Charts. See Ship.
- **Wild Mint** cannot add an outdoor species on Ochre, Rime or Anvil. Only Tidewell permits it among the four. All four already know this project on normal first landing. **Hedgerows** has the same species problem on Rime, but the growth factor still applies. See Garden.
- **Hover Jets** add no water access on Tidewell. The equipment travels and can still matter elsewhere. **Air Conditioner** affects Ochre and Anvil, **Heater** affects Rime, and neither changes Tidewell.
- **Detector Coil** and **Signal Finder** are retired, hidden and blocked. Keeping the keys lets old save data retain the levels.
- **Six optional studies** count as projects but equip nothing on the five globes. Three are prerequisites and three end their branch. Their descriptions already say study. The original flat-district gates in `planet/frontiers.gd:102–118` are a different route.
- **Observatory Optics** cannot improve an existing telescope or open it any earlier after base level 4. A Skimmer project does nothing for a Dredger. Once motors hit road speed, more motor power may change only a sweep or a fork, or neither. A waterer working its usual job at the cap has no faster watering step from Speed.

### What is actually known on landing

`core/planet_files.gd:59–63` merges each `data/planets/<id>/homeward.json` into the index. `systems/cradle_mode.gd:782–809` starts a fresh slot. `systems/homeward.gd:1014–1042` grants projects whose tier is **strictly below** the arrival tier. The grants have real effects, with no extra money, robots or player-finished project count from those four arrival records. These counts exclude heirlooms, subsequent gifts and older saves. Story plans live outside the project list.

| Planet | Arrival tier | Known project tiers | Projects granted | Drive needed |
| --- | ---: | --- | ---: | ---: |
| Ochre | 3 | 0–2 | 15 | V |
| Tidewell | 3 | 0–2 | 15 | V |
| Rime | 4 | 0–3 | 20 | VI |
| Anvil | 5 | 0–4 | 25 | VI |

The project list, queue and timer are in local flags. The grant path bypasses the store and its prerequisites. See `systems/research.gd:35–45,64–83,136–168,195–213,359–416`. Portable tool levels travel by maximum, capped to definition, in `systems/cradle_mode.gd:828–837`. A robot level or a machine level is local. Of 19 travel flags, 17 belong to active upgrades.

### How I read the numbers

- `autoload/Economy.gd:50–88,115–141,476–483` starts from `data/patch.json` or `data/robots.json`. Additions accumulate before each percentage upgrade’s factor `1 + amount × level`. A +10% level bought twice gives ×1.2 at that step. Research then adds and multiplies. Profile, design and base effects follow. The stated numbers are inputs before final caps, rounding and local conditions.
- `systems/research.gd:429–457,492–524` builds modifiers only for effects with a stat. Flags can add a line to the card. A reader must still check the project ID for anything to happen. `auto_sort` and `tractor_beam` have real stat effects but no separate mode switch. `ui/research_panel.gd:192–195` displays description and generated effects together.
- A normal purchase needs the gates at `autoload/Economy.gd:257–298`. Auto Bale, Auto Collect and Magnetizer can be shown before departure but require a later planet or the recorded Ochre visit to buy. The three machine levels require their built machine in `automation/stations.gd:96–105`. Station plans permit paid construction via `systems/camp/hub_builds.gd:90,131,192` and `automation/stations.gd:156–189`.

## Lumi and machines

| Upgrade | Incoming description | Per level and cap | Where the value acts |
| --- | --- | --- | --- |
| Baler † `baler` | Pack trash into bales. Press at the check mark for a bonus. Sell bales at the scale by the bin. | `baler_unlocked` +1 × 1 | The scale pays and burns the load. `automation/depot.gd:346–379`. Press enabled at ≥1. Grading checks fill at ejection. A full chest can cross the top of the band. See `core/pace.gd:37–38,353–359` and `player/patch.gd:1449,1540`. The normal bin closes when fitted. |
| Lift Strength `lift_strength` | Level 1 lifts jerrycans and crates. Level 2 adds tyres, TVs and fridges. | `lift_class` +1 × 2 | Ranks 0/1/2. Size thresholds 1.5 and 2.5 by base model volume, with preclassified pieces taking priority. Jerrycans 1.6/1.8, crates 2, tyre 3, TV 3.5. Fridges are alternate looks in `data/junk_looks.json`. `core/pace.gd:19–20,33–34,78–116`, `player/patch.gd:1175–1197`. |
| Chest Size `compartment_size` | Hold more loose trash between trips to the bin. | `capacity` +5 × 25 | Starts at 12. Caps the loose and incoming load, including the load before pressing. `player/patch.gd:485,1099–1116`, `ui/bench_lists.gd:53–56,87–95` changes the destination after the Baler. |
| Scoop Width `scoop_width` | A wider sweep. | `scoop_width` +0.2 × 20 | Widens manual target selection from 1.4. The passive nearest-loose search uses reach alone. `player/patch.gd:1179–1180`. |
| Hover Speed `tread_speed` | Lumi moves faster. | `move_speed` +10% × 20 | Base 4.6 m/s before multipliers. Drives Lumi’s motion, subject to ground, input and boost. `player/patch.gd:808–843`. |
| Boost Cell `boost_cell` | Lumi boosts for longer before the charge runs out. | `boost_seconds` +2.5 × 6 | Base 5 seconds. Increases the boost budget. The sled gets twice the duration. `player/patch.gd:837–843`. |
| Carry Stack `carry_stack` | Carry one more bale to the scale per trip. | `carry_stack` +1 × 9 | Base one, applies to Lumi’s bale stack. Separate from a Haul Bug’s fork. `player/patch.gd:500`. |
| Bale Pressure † `compactor_pressure` | New bales are worth more. | `cube_value_mult` +12% × 30 | Increases the multiplier used when Lumi presses. Stored bales retain their price. Requires the Baler. See Pay below. |
| Scoop Speed `scoop_speed` | Scoop faster. Collecting trash gives Lumi XP to level up. Tool upgrades use his best level across all planets. | `scoop_rate` +40% × 15 | Reduces the pulse interval from the rate starting at 3. XP belongs to pickups. The upgrade does not multiply XP. `player/patch.gd:1159–1168,1203`, `autoload/Economy.gd:216–224`. |
| Auto Bale † `auto_compactor` | Presses a bale by itself when the chest is full. A perfect bale pressed by hand still makes more cubes. | `auto_compactor` +1 × 1 | Full load starts the same press as the manual action. Perfect timing is easier by hand. Both routes can earn Perfect. `core/pace.gd:62–74`, `player/patch.gd:1395–1411,1434–1442,1540`. |
| Auto Collect `auto_collect` | Walk near loose trash and Lumi picks it up. Only takes what he can lift. | `auto_collect` +1 × 1 | Switchable. Needs room, enabled input, loose liftable trash and a free press window. `core/pace.gd:47–59`, `player/patch.gd:1109–1115,1179,1197`. |
| Magnetizer `magnet_arm` | Pulls loose trash to a running scoop. Each level reaches further. | `magnet_radius` +0.6 × 6 | Adds to reach for pulling and increases the candidate limit. Requires active scooping, manual or automatic. `player/patch.gd:1109–1115,1148–1158`. |
| Detector Coil `detector_range` | Finds buried parts from further away. | `detector_range` +25% × 6 | Retired. Base 16 in the old table. No current purchase or normal globe effect. `ui/bench_lists.gd:159–162`. |
| Belt Drive `belt_speed` | A stronger motor on the conveyor. Bales ride faster. | `belt_speed` +20% × 10 | Conveyor only. Belt speed times its local multiplier, independent of a crew’s road speed. `automation/stations.gd:126–134`, `automation/conveyor.gd:107`. |
| Baler Hydraulics `baler_speed` | Higher pump pressure. The auto-baler presses faster. | `baler_speed` +20% × 10 | Auto-Baler only. Press time divided by the multiplier. No effect on Lumi’s ram. `automation/auto_baler.gd:173`. |
| Recycler Yield † `recycler_yield` | More Parts from every bale. | `recycler_yield` +15% × 12 | Recycler only. Both components of Parts scale before rounding. No change to the 25% bale-value payment. `automation/recycler.gd:97–121`. |
| Scoop Reach `laser_reach` | Pick up trash from further away. | `scoop_reach` +0.4 × 10 | Base 2.4. Extends both searches and the starting radius of the magnet. `player/patch.gd:1157,1179–1180`. |
| Scoop Size `multi_lock` | Pick up one more piece at a time. | `pickup_count` +1 × 4 | One more grab per pulse from a starting count of one. Grabs can land on the same large piece or stop for a full load. The live text in `ui/bench_lists.gd:56–57` already says this. `player/patch.gd:1170–1186`. |
| Signal Finder `signal_finder` | Rare buried parts show a violet beam. | `signal_finder` +1 × 1 | Retired alongside Detector Coil. No current purchase or normal globe effect. `autoload/Economy.gd:275–277`. |
| Hover Jets † `hover_jets` | Stronger jets. Lumi floats across lakes. | `hover_water` +1 × 1 | Enables water travel at ≥1. Redundant on Tidewell and while already covered by the sled. `player/patch.gd:555–560`, `planet/planets/tidewell/env.gd:270,330`, `player/vehicle.gd:416`. |
| Air Conditioner `air_conditioner` | Slows overheating on hot worlds. The second level stops it completely. | `air_conditioner` 65 / 100% | Ochre chart then Anvil chart. 65% then 100% heat resistance. No matching module on Tidewell or Rime. See Climate below. |
| Heater `heater` | Slows cooling on icy worlds. At level 2, Lumi stays warm. | `heater` 65 / 100% | Rime chart then Rime wake. 65% then 100% cold resistance. No matching module on Ochre, Tidewell or Anvil. See Climate below. |

### Pay

Lumi’s manual and automatic presses both reach `Economy.evaluate_cube(contents, cap)` at `player/patch.gd:1540`. Default grading checks the same fill and overfill band at `autoload/Economy.gd:407–455`. The manual action can stop earlier. A separate hand-press multiplier does not exist. `core/pace.gd:342–359` also uses the value multiplier for loose deposits while allowed. In the shipped configuration loose dumping ends with the Baler. That makes a pre-Baler Auto-Sort grant relevant to loose trash, whereas Bale Pressure itself requires a Baler. Crew bales use efficiency. The station press supplies its own 0.85 multiplier and disables grading at `automation/auto_baler.gd:191`.

### Climate

`data/planets/<id>/planet.json` selects the module. `autoload/Economy.gd:185–211` reads the chart levels, and `systems/thermal_control.gd:24–37,59–69,114–128` samples resistance and clears exposure at full protection. The level itself is not a percentage. The normal campaign limits which level is available, even on a hot or icy planet.

## Research

The row shows the real mechanical effect first. A plan describes eligibility. Construction still costs resources. Study-only rows count when completed at the desk. Lettered dependencies can be read in `data/research.json` under `requires` and `requires_tech`.

| Project | Incoming description | Value or gate | Reader and consequence |
| --- | --- | --- | --- |
| Scoop Beam † `scoop_beam` | A soft blue guide beam on the scoop. Lumi reaches a little further. | `scoop_reach` +0.5 | Reach only. The beam is already part of Lumi’s model. `player/patch.gd:1179–1180`, `player/patch_model.gd:567`. |
| Wide Beam † `wide_beam` | Spread the beam into a fan. Each sweep catches more. | `scoop_width` +20% | Manual target width. No extra lock. `player/patch.gd:1170–1180`. |
| Bigger Chest `bigger_hopper` | Fold-out side panels. The chest holds more. | `capacity` +20% | Chest capacity. `player/patch.gd:485,496`. The fold-out panels are flavour. |
| Auto-Sort † `auto_sort` | A small sorting comb in the intake. Cleaner bales are worth more. | `cube_value_mult` +15% | Pay. Applies to Lumi’s own loads. No cleanliness test or sort toggle. See the note on flags. |
| Field Magnet † `field_magnet` | Loose bits hop toward the scoop on their own. | `magnet_radius` +0.8 | Pull with a running scoop, including passive collection. No autonomous pickup by this node alone. `player/patch.gd:1109–1115,1148–1158`. |
| Tractor Beam † `tractor_beam` | Trash lifts, floats and glides into the chest. | `scoop_rate` +30%, `scoop_reach` +1 | Shorter pickup interval and longer reach. The pull and lift animation exists before this project. `player/patch.gd:1179–1203`. |
| Salvage Logic † `salvage_logic` | Lumi rewrites the base's old assembly logic. The base can build a robot again: the Scoopie. | `scoopie.speed` +10%, `haulbug.speed` +10%, Robot `scoopie` | Scoopie plan plus two motors. Building the first Bot Bay can grant the plan. The Haul Bug still needs its own plans. `systems/camp/bot_bay.gd:147`. |
| Seedling Blueprint † `seedling_blueprint` | Opens the Seedling, a robot that plants clean ground. Every Scoopie also gets a second gripper and picks up trash faster. | Robot `seedling`, `scoopie.scoop_rate` +15% | Seedling plan and faster Scoopie intake. Tending plants the ground. No second-gripper condition. See Fleet. |
| Drip Blueprint `drip_blueprint` | Opens the Drip, a robot that waters new plants. Every Haul Bug also carries one more bale. | Robot `drip`, `haulbug.carry` +1 | Drip plan and one extra base fork slot for Haul Bugs, before load scaling. See Fleet. |
| Bale Tuning † `bale_tuning` | Tighter presses on every Scoopie. Bigger, denser bales. | `scoopie.capacity` +20%, `scoopie.efficiency` +0.1 | Scoopie hopper and value per unit. The efficiency addition precedes the Mk multiplier. No purity grade. See Fleet. |
| Multibot Blueprint `multibot_blueprint` | Opens the Multibot, which can clean, haul, plant or water. | Robot `multibot` | Permits building the four-role model. `robots/fleet.gd:128–138`, `robots/sphere/sphere_robot_kinds.gd:63–71`, `sphere_fleet.gd:198–203`. |
| Swarm Sync `swarm_sync` | All your robots keep one beat. Every one moves faster. | All 11 motors +15% | All 11 motors. Same road caps as the paid Speed upgrades. No universal 15% cut in job time. |
| Soil Survey `soil_survey` | Sniff, poke, log. Lumi's field notes pay a bit more. | `data_gain` +15% | Notes. Increases earnings on the existing triggers. |
| Hardy Nettles `hardy_weeds` | Nettles come up by themselves on clean ground. They sting, but the soil likes them. | Plant `nettle` | Nettle becomes eligible on all four later worlds. Garden. |
| Wild Mint † `wild_mint` | Mint comes up on its own over the cleared hexes. A fresh green smell drifts over them. | Plant `mint` | Garden. Tidewell allows it. No ordinary mint outdoors on Ochre, Rime or Anvil. Still a prerequisite for Pollinator Survey. Granted on arrival on all four. |
| Pollinator Survey † `pollinator_survey` | Count the visitors. The bees are back: clean ground greens much faster. | `plant_growth` +75%, `data_gain` +10% | Garden and Notes. No need for a particular insect to be present. |
| Hedgerows † `hedgerows` | Little hedges grow in by themselves. Birds will need somewhere to sit. Clean ground greens a little faster again. | Plant `hedge`, `plant_growth` +25% | Garden. Hedge excluded on Rime outdoors. The growth bonus still works there. |
| Evergreen Saplings `evergreens` | Tiny pines take root by themselves. In a hundred years, a forest. | Plant `pine`, `plant_growth` +15% | Garden. Pine is cold-hardy. Growth applies to all species. |
| Water Testing `water_testing` | Dip strips and a lot of squinting. The lakes are sick, not dead. | `lake_clarity` +0.1 | Water. Affects appearance and clarity checks. Leaves floating pieces in place. |
| Skimmer Floats `big_tanks` | Bigger floats on every Skimmer. It nets more before it heads for the shore. | `skimmer.capacity` +20% | Skimmer hopper only. The Tidewell Dredger has a separate capacity stat. |
| Lake Nets `spray_heads` | A wider net. Skimmers take floating trash faster. | `skimmer.scoop_rate` +25% | Skimmer intake only. No change to net width or the Dredger. |
| Silt Filters † `silt_filters` | Layered sand and charcoal. Murky water turns glassy. | `lake_clarity` +0.25 | Water. Less visible murk for the same junk. No free cleanup. |
| Shore Pumps `pump_lines` | Pumps at the shore stir the still water. Skimmers move faster. | `skimmer.speed` +20% | Skimmer motor only, subject to the speed cap. No current or pump simulation required. |
| Clear Springs † `irrigation` | The old springs run clean again. The lakes clear, and the land round them greens faster. | `lake_clarity` +0.25, `plant_growth` +10% | Water and Garden, with no distance check. The extra drain reduction in `plants/garden.gd:706,731–735` is bypassed in automatic growth. |
| Field Notebook † `field_notebook` | Lumi starts keeping tidy notes. Research goes a bit quicker. | `research_speed` +10%, `data_gain` +10% | Notes and future study durations. A timer already started keeps its stored duration. `systems/research.gd:221–222,371`. |
| Conveyor Belts `conveyor` | Rollers salvaged from an old shop till. Bales can ride to the scale. | Gate `conveyor` | Station plan. Allows construction. Needs a working line and a bale at the hopper. `automation/conveyor.gd:107–116,304–310`. |
| Auto-Baler `auto_baler` | Build a base press. Cleaner robots tip in their loads and it makes bales. | Gate `auto_baler` | Station plan. Serves nearby cleaners. Independent of Lumi’s Auto Bale switch. `robots/sphere/sphere_crew.gd:663–707`. |
| Haul Routes `haul_routes` | Painted lines on the ground. Haul Bugs drive faster and carry one more bale. | `haulbug.speed` +20%, `haulbug.carry` +1 | Haul Bug motor and base fork. No painted route is required. See Fleet. |
| Recycler `recycler` | Grinds bales into Parts. That trash is gone for good. | Gate `recycler` | Station plan. Also pays a quarter of the bale’s value and adds filtered air. `automation/recycler.gd:97–127`. |
| Rocket Cargo † `rocket_cargo` | Required for the Mk IV rocket. | Gate `rocket_cargo` | Only the optional Mk IV offer reads this requirement. Normal arrivals at Mk V or above cannot buy that hull. Still opens Dune Charts. See Ship. |
| Observatory Optics `observatory` | Lenses from an old planetarium. Build a Telescope before base level 4 and watch your crews on other worlds. | Gate `observatory` | Early-build alternative to local level 4. No extra benefit once eligible or built. `automation/telescope.gd:93–95,109–126`, `data/builds.json`. |
| Dune Charts `dune_charts` | Optional study of desert winds. Needed for Ark Beacon. | Project count | Study only. Deep Drill required. Leads to Ark Beacon. |
| Thermal Lance `thermal_lance` | Optional study of heated beams. Needed for Heat Pumps. | Project count | Study only. Heat Core required. Leads to Heat Pumps. No equipped beam. |
| Heat Pumps `heat_pumps` | Optional study of heat transfer in frozen ground. | Project count | Study only. A terminal project. No change to Rime exposure. |
| Dune Fences `dune_fences` | Optional study of windbreaks. Needed for Cold-Hardy Plants. | Project count | Study only. Leads to Cold-Hardy Plants. No barrier added to the globe. |
| Cold-Hardy Plants `cold_hardy_seeds` | Optional study of ferns and mosses that survive frost. | Project count | Study only. A terminal project. Does not change cold-hardiness or unlock mint. |
| Dew Catchers † `dew_condensers` | Cold fins pull water out of the night air. Dry ground greens faster. | `plant_growth` +10% | Garden everywhere. The old district tank regeneration rule in `robots/water_net.gd:55–59,201` belongs to the flat Fleet. |
| Pump Works `pump_works` | Skimmers move faster and collect floating trash more quickly. | `skimmer.speed` +20%, `skimmer.scoop_rate` +20% | Skimmer motor and intake only. Tide Pump required. A Dredger-only crew sees neither bonus. |
| Ark Beacon `ark_beacon` | Optional study of the ark's signal. You can fly home without it. | Project count | Study only. Cryo Beacon required. A terminal project, optional for the trip home. |

### Garden

`systems/research.gd:654–668,772–774` restores eligible weights. `plants/garden.gd:391,671–689` multiplies them by `Frontiers.planet_mult` in `planet/frontiers.gd:420–437`. `data/plants.json` excludes mint explicitly on Ochre and Anvil. Rime uses the Frozen Port cold-hardy filter outdoors. Only nettle and pine among the four pass it. The code has a greenhouse exception when a hex has a growth bonus. I found no current globe writer putting a greenhouse there. Species unlocks affect future draws. Existing plants stay put.

| Outdoor species once known | Ochre | Tidewell | Rime | Anvil |
| --- | --- | --- | --- | --- |
| Nettle | Yes | Yes | Yes | Yes |
| Mint | No | Yes | No | No |
| Hedge | Yes | Yes | No | Yes |
| Pine | Yes | Yes | Yes | Yes |

With `player_planting` false, the growth stat increases the sowing chance on eligible clean land (`plants/auto_grow.gd:83–116`) and stage progress (`plants/garden.gd:696–743`). No test for shore distance, dry ground or pollinator proximity gates these multipliers. Growth applies even where a new species is barred.

### Notes and water

`systems/research.gd:124,674–690,754–771` gives 10, 3, 0, 20 and 1 notes for a clean hex, restored hex, bloom, shard and robot bale respectively under automatic growth. Multiply notes by data gain, then by 10 for the payout through the local wallet. A zero bloom award remains zero. Field Notebook applies the separate speed bonus to the denominator of the next project’s duration at line 222.

`planet/sites/sphere_water.gd:347–351` applies 60% of clamped clarity against the dirty share. Together the three projects supply 0.60, removing 0.36 of the visual penalty on fully dirty water before any other effects. `planet/planets/tidewell/env.gd:357` and `fauna/fauna.gd:270` also consult clarity. The later planet mixes all include water (0.08 / 0.62 / 0.06 / 0.10 in campaign order). No project erases a trash piece by improving clarity.

### Story plans

`systems/research.gd:529–546,561–621` checks the robot’s own `requires_research`. The plans follow their prerequisites. Earlier alternatives below can replace the timer and hex pair. Neither plan consumes a desk slot.

| Plan | What the hint says | Actual test and result |
| --- | --- | --- |
| Haul Bug Plans | Keep your Scoopie busy. | After Salvage Logic, 420 seconds since the first robot and 4 cleaned hexes, or an owned Haul Bug, level 3, a haul request or the qualifying Verdance yard backlog. Also opens Parts Finder. The card lists only Haul Bug. |
| Skimmer Plans | Clean more hexes or raise the base to 3. | After Haul Bug Plans, 2,100 seconds and 6 cleaned hexes, or ownership or level 3. Opens Skimmer. |

## Fleet

`autoload/Economy.gd:69–88` generates `bot_<type>_<stat>` and a description of “Every [model] you have.” This is a model-wide level on the current world. `robots/kinds/planet_robots.gd:54–79` normally offers specialists on their home planet, also allowing one already owned. Each level is separate from the Mk tier.

| Model and upgrade | Stat at Mk I | Per level and cap | Where it acts |
| --- | --- | --- | --- |
| Scoopie · Speed | `scoopie.speed` 1.6 | +12% × 15 | Motor, including sweep ceiling |
| Scoopie · Pick-up speed | `scoopie.scoop_rate` 1.4 | +15% × 15 | Intake pace |
| Scoopie · Load | `scoopie.capacity` 12 | +3 × 15 | Hopper threshold |
| Scoopie · Bale quality | `scoopie.efficiency` 0.6 | +10% × 20 | Value per unit |
| Haul Bug · Speed | `haulbug.speed` 3.6 | +12% × 15 | Motor, then fork slots |
| Haul Bug · Bales carried | `haulbug.carry` 6 | +1 × 5 | Fork slots |
| Parts Finder · Search speed | `finder.work_rate` 1 | +20% × 5 | Time to find Parts |
| Seedling · Speed | `seedling.speed` 1.6 | +12% × 15 | Motor, also sweep if helping |
| Seedling · Work speed | `seedling.work_rate` 1 | +15% × 15 | Tending time |
| Drip · Speed | `drip.speed` 1.8 | +12% × 15 | Motor, also sweep if helping |
| Drip · Work speed | `drip.work_rate` 1 | +15% × 15 | Tending time |
| Drip · Water tank | `drip.tank` 24 | +8 × 10 | Water and refill time |
| Skimmer · Hover Fans | `skimmer.speed` 1.8 | +12% × 15 | Motor, including sweep ceiling |
| Skimmer · Net Winch | `skimmer.scoop_rate` 1.5 | +15% × 15 | Intake pace |
| Skimmer · Bigger Net | `skimmer.capacity` 14 | +3 × 15 | Hopper threshold |
| Multibot · Speed | `multibot.speed` 1.6 | +12% × 15 | Motor, sweep or fork by job |
| Frost Plow · Track Motors | `frost_plow.speed` 1.3 | +12% × 15 | Motor, including sweep ceiling |
| Frost Plow · Warmer Blade | `frost_plow.scoop_rate` 2 | +15% × 15 | Intake pace |
| Frost Plow · Load | `frost_plow.capacity` 16 | +3 × 15 | Hopper threshold |
| Sand Sifter · Speed | `sand_sifter.speed` 2 | +12% × 15 | Motor, including sweep ceiling |
| Sand Sifter · Faster Drum | `sand_sifter.scoop_rate` 1.6 | +15% × 15 | Intake pace |
| Sand Sifter · Bigger Drum | `sand_sifter.capacity` 14 | +3 × 15 | Hopper threshold |
| Dredger · Water Jets | `dredger.speed` 1.6 | +12% × 15 | Motor, including sweep ceiling |
| Dredger · Crane Winch | `dredger.scoop_rate` 1.8 | +15% × 15 | Intake pace |
| Dredger · Deeper Hold | `dredger.capacity` 18 | +3 × 15 | Hopper threshold |
| Scrap Cutter · Track Motors | `scrap_cutter.speed` 1.2 | +12% × 15 | Motor, including sweep ceiling |
| Scrap Cutter · Sharper Saw | `scrap_cutter.scoop_rate` 2.4 | +15% × 15 | Intake pace |
| Scrap Cutter · Load | `scrap_cutter.capacity` 20 | +3 × 15 | Hopper threshold |

Readers below are in `robots/sphere/` unless a full path is given.

- **Motor**. `sphere_robot_kinds.gd:74–112` caps the road at 6 m/s for Haul Bugs and 3.4 for everything else. `sphere_crew.gd:2658–2660,3471–3476` permits the uncapped stat to raise the sweep ceiling when moving between pickups. A capped Seedling or Drip gets no extra planting or watering speed from the motor. An idle tender can help clean (`sphere_crew.gd:3147–3150`).
- **Fork**. Nominal slots times the ratio of raw to road speed, limited to ×1–2, rounded down. `sphere_robot_kinds.gd:104–112` and `sphere_crew.gd:4335`. Additional drive levels can leave both road and slots unchanged. For example a Mk IV Haul Bug starts at 14.4 m/s raw, already above twice 6, so base carry 6 gives 12 slots even before buying Speed.
- **Intake and hopper**. `sphere_crew.gd:2654–2655,3077,3463–3476,3820–3840` uses rate × 0.315 × terrain and late pace in work units per second. The hopper sets the unloading threshold, subject to the job ending. Units and efficiency set a dropped bale’s value (`core/crew_rate.gd:14–50`). Away estimates use saved rate and efficiency without a lane simulation. A tending job has zero away pickup rate. See `sphere_crew.gd:4619–4627`.
- **Work**. Parts Finder needs 15 work units to finish a cell, then credits once (`sphere_crew.gd:3334–3348`). Tending uses 4 seconds divided by work rate per step, plus 2.5 seconds walking per step for a far robot (`data/plants.json` crew, `crew_tending.gd:139–182`). Drip’s tank determines the refill threshold and refill time (`sphere_crew.gd:3036–3041,3138–3140`).
- **Mk tiers**. The four factors 1, 1.5, 2.4 and 4 apply to speed, pickup, work, capacity and efficiency. Tank size, refill rate and fork count do not receive that direct multiplier. Tier can still change the fork through Speed. See `data/robots.json` and `autoload/Economy.gd:475–483`.

## Juno and other upgrades

`ui/bench_lists.gd:294–310` reads five tracks from `data/glim.json`. These are the effects from the initial value through the last upgrade in `systems/glim/glim_director.gd`.

| Track | Incoming description | Where it acts |
| --- | --- | --- |
| Lantern | A brighter, wider light at night. | Line 183. Range 6 / 8 / 10.5 / 13 and energy 1.1 / 1.35 / 1.6 / 1.9. |
| Hex Scanner | Shows the trash left in your hex. Upgrades reach the hexes around you and recharge faster. | Lines 432–455. Ring 0 / 0 / 1 / 2 and cooldown 8 / 4 / 4 / 3 seconds. First purchase only cuts cooldown. |
| Auto-Scan | Juno scans automatically, more often at each level. | Lines 493–504. Off, then 20 / 12 / 7 seconds when unblocked, with dirty non-base ground and no pulse active. |
| Tidy Tug | Small pieces slide toward Lumi. | Lines 618–638. Radius 0 / 3.5 / 5, maximum visual volume 0 / 0.4 / 0.6. Liftable only. Stops at 1.1 m. |
| Music | Play your collected CDs anywhere. Juno dances to the beat. | Line 513, `systems/glim/glim.gd:173–174` and `systems/tunes.gd:913–923,1021–1022`. Enables selection of found available songs and the beat. First disc has an exception. |

### Ship

`data/rockets.json` defines Mk I–IV. Supply limits are 3, 5, 99 and 99 bases. The UI presents 99 as every base. The fourth hull is optional. `automation/rocket_tiers.gd:40–65` checks the project. `ui/rockets_panel.gd:13–20,174` and `ui/bench_lists.gd:318–320` stop offering it from Mk V. `automation/ship_tiers.gd:20–29` uses the drive’s look. The separate drive levels V, VI and VII cover the near worlds, far worlds and journey home. The drive, charts and story still gate travel in `systems/homeward.gd:745–756,849–915`.

### At the base

| Level system | What is promised | Actual reader |
| --- | --- | --- |
| Base | Lean-to through Garden Yard, with scale improvements. | Local sale bonuses 0 / 10 / 20 / 35 / 50%. `automation/hub.gd:38–50,177–187`, `automation/depot.gd:123–125`. The yard art description is separate from the scale. Level does not build the rocket. |
| Workbench | Upgrades, robots, research and requests. | `data/workbench.json` and `ui/bench_tiers.gd:37–71,131`. Bot Bay requires a tower and one clean hex. The desk and board require base levels 2 and 3. Other gates still apply. |
| Fabricator | Build for the crew automatically and speed up the line. | Three levels. Verdance takes 120 / 90 / 60 s, the later campaign line 240 / 150 / 60 s per paid build. A level neither starts the line nor increases the fleet limit. Funds, capacity and delivery can delay the result. `data/fabricator.json`, `robots/fabricator/bot_fabricator.gd:187–213,1067–1099`. |
| Signal Tower | Better signal and WREN reception. | 0 / 25 / 50 / 75 / 100%. His voice stage tops out at tier III. The best relay travels but needs a local mast. `story/signal_tower.gd:28–46`, `story/wren.gd:70–81`, `systems/cradle_mode.gd:844–847`. |

## Handoff

I changed descriptions only. For the lead’s screens, consider wording the Auto Bale toggle as a choice of timing (`ui/bench_lists.gd:127`), showing a capped motor’s actual next gain or a dash (`ui/bench_bots.gd:123–156`), and omitting the extra “Unlocks” row for a stat-only change (`systems/research.gd:522–523`). The Haul Bug story card could mention Parts Finder. The data and gates stay as supplied.

This is a source and arithmetic check. In Godot, compare the fresh project list on each landing with the table above. Then compare equal loads pressed both ways, a capped Mk IV driver before and after a motor purchase, a Drip refill, Dredger versus Skimmer, and five outdoor species rolls with fixed slots and seeds on each planet. Check Tidewell crossing without jets and Mk IV visibility before and after drive V. Repeat after Continue and a planet return. Import, language checks and rendered layouts are still pending.
