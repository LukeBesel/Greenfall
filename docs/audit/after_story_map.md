# A single pass through the 32 favours

**Take the hosts in base order on each planet.** With all five local stories finished and the hosts awake, each of the 32 favours can be visited on the same pass. Start at Landing Yard, finish at Old Smelt. The numbered entries below give the stops. For someone already on Anvil, start with 27–32 and wrap round to 1–26. Skip completed favours.

**No base has a favour, a race and a yard game together.** Landing Yard has races and a yard game. Spring Terraces and Lantern Lake each have races and a favour. Crane Court and Bench Cut each have a yard game and a favour. Those five are all the overlaps.

**31 bases have none of the three. Each still has a keepsake.** A player can already have picked it up by the end of the story. Whether a particular save has anything left depends on what the player did along the way. The ten **Pick** rows have the weakest case for a return near first departure using the criteria below.

## Following the route

Each line gives local **order / site**. Order is the authored path. Site is the persistent location number used by scripts and saves. A leading + means an extra beyond the main path. A player who only wakes main bases misses **seven hosts** at Bus Depot, Crane Court, Tank Hill, Lake Light, Cold Store, Mess Hall and Old Smelt.

1. Finish the main path on each planet and allow for the rocket's base limit, the wake costs and the normal fares. The next main base appears in order. Finishing the main path lists all extras. Already visited and woken sites stay listed. Upgrade before attempting a new site over the limit.
2. Use the local rocket picker to go directly from one host to the next. Select by name because the picker sorts ordinary stops by distance. Read the local note or board and finish that favour before leaving. There is no need to follow radio requests across the planet.
3. From the last host use the rocket's planet list. Each flight lands at site 0. An already visited planet keeps its route, subject to normal launch checks including weather and rocket readiness. This gives **32 non-home host stops and four planet changes** from the first home pad. Each host is unique. This minimizes repeat host visits, with no claim about shortest distance or elapsed time.

For all 12 races and all three yard games, play at the same stops and arrival pads and add **Coilworks** before Slagback Quarry. That takes the total to 33 non-home stops. For all twelve Tidewell chess bottles too, begin at Saltpan Landing, include Coral Reach, Bell Moorings and Sunk Pier, and put **Corran Rig last on Tidewell**. Its board can then catch up and Lumi can play the last move. That takes 36 non-home stops. This assumes unobstructed placement and all prerequisites met. A failed placement or unfinished job can still cost a return visit.

Travel checks are in `planet/sites/hub_plan.gd` (entries, main_total, listed, at_limit), `planet/sites/orbit_sites.gd` (picker, destinations, _arrive), `systems/homeward.gd` (flight_blocker) and `ui/system_map.gd` (launch_blocker). The bottle conditions are in `planet/planets/tidewell/fun_chess.gd` (due, BOARD_SITE, BOTTLES).

## The 66 bases

A dash in one activity column means no entry in that list. **Open** and **Pick** both mean the three lists are empty at this site. Keepsakes are authored site finds. The next column gives other examples, including one-time content. TV denotes a vision slot. Marks give whole-planet clean percentages, in order. Parties depend on the local base share. A mark or party can already be over.

| Planet | Order / site | Base | Stop and favour | Race | Yard game | Keepsake | Other local content | Gap |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Verdance | 1 / 0 | Landing Yard | — | Town Dash, Flag Hunt, Ring Road | Trash Toss | Tin Rocket | TV · party · marks 10/55/100 | — |
| Verdance | 2 / 9 | Garden Row | — | — | — | Gran's Seed Tin | TV · party · marks 13/60 | **Pick** |
| Verdance | 3 / 7 | Gantry Works | — | — | — | Work Whistle | party · marks 15/65 | **Pick** |
| Verdance | 4 / 8 | Signal Heights | — | — | — | Hand Radio | TV · party · marks 20/70 | **Pick** |
| Verdance | 5 / 2 | Fairground | 1. The middle key | — | — | Ride Token | TV · party · marks 25/75 | — |
| Verdance | 6 / 4 | Stack Works | 2. The first shift | — | — | Harmonica | TV · party · marks 30/80 | — |
| Verdance | +7 / 5 | Bus Depot | 3. The last bus | — | — | — | party · marks 35/85 | — |
| Verdance | +8 / 1 | Crane Court | 4. The kite in the branches | — | Can Alley | — | party · marks 40/90 | — |
| Verdance | +9 / 3 | Tank Hill | 5. The dry tap | — | — | — | party · marks 45/95 | — |
| Verdance | +10 / 6 | Lake Light | 6. The low roof | — | — | — | party · marks 50/68/97 | — |
| Ochre | 1 / 0 | Old Haul Depot | — | — | — | Sam's Lunch Tin, True Weight | late works · marks 1/3/45/50/95 | Open |
| Ochre | 2 / 1 | The Fallen Wheel | — | — | — | Shift Tally, Digger Driver's Cushion | marks 2/75 | **Pick** |
| Ochre | 3 / 2 | Spring Terraces | 7. The tea break | Dune Slalom, Sandstorm Run | — | Dust Goggles, Patched Watering Can | TV · marks 4/85/100 | — |
| Ochre | 4 / 3 | Bench Cut | 8. A shelter from the sand | — | Beetle Bop | Peach Tin Windmill, Shell from the Pit Wall | TV · party · marks 25/65 | — |
| Ochre | 5 / 4 | Mirror Field | 9. Glasses for two suns | — | — | Mirror-Fried Egg, Sundial for Two Suns | TV · party · marks 20/60 | — |
| Ochre | 6 / 5 | Truck Stop OH-7 | 10. A spare for OH-7 | — | — | Order Bell, Lizard's First Dish | TV · party · marks 30/55 | — |
| Ochre | 7 / 6 | Slag Dunes | 11. The smelter’s buttons | — | — | Furnace Clogs, Marbles from the Pour | TV · party · marks 40/70/90 | — |
| Ochre | 8 / 7 | Sun-Glass Flats | 12. The last sheet of glass | — | — | Rain Gauge, Boat for a Glass Sea | marks 35/80 | — |
| Tidewell | 1 / 0 | Saltpan Landing | — | Stone Arch Run, Lost Buoys, Grand Regatta | — | Keeper's Log | late works · chess bottle · marks 2/100 | — |
| Tidewell | 2 / 1 | North Quay | 13. Room for three pictures | — | — | Lamp Oil Can | band · chess bottle · TV · party · marks 4 | — |
| Tidewell | 3 / 2 | Corran Rig | 14. One last leak | — | — | Radio Headset | chess bottle + board | — |
| Tidewell | 4 / 3 | The Ore Barge | 15. A landmark for the boats | — | — | Borrowed Teapot | chess bottle · TV · marks 10/75 | — |
| Tidewell | 5 / 4 | Coral Reach | — | — | — | Diving Mask, Reef Slate | chess bottle · TV · marks 15 | Open |
| Tidewell | 6 / 5 | Bell Moorings | — | — | — | Bell Cosy, Knot Board | chess bottle · TV · party · marks 20/90 | Open |
| Tidewell | 7 / 6 | Pim's Hill | 16. The harbour call | — | — | Growing Stick, Cardboard Spyglass | chess bottle · party · marks 25 | — |
| Tidewell | 8 / 7 | Old Ferry Dock | 17. The shadow on the sail | — | — | Half a Tuba, Ticket Punch | chess bottle · TV · marks 6 | — |
| Tidewell | 9 / 8 | Kelp Shallows | 18. A crab out for a walk | — | — | Kelp Forecast, Kelp Fiddle | chess bottle · marks 40 | — |
| Tidewell | 10 / 9 | Tern Rocks | 19. Three empty perches | — | — | Tern Hat, Tally Counter | chess bottle · party · marks 70 | — |
| Tidewell | 11 / 10 | Sunk Pier | — | — | — | Mouse Bed, Can of Sea Air | chess bottle · marks 30/60 | **Pick** |
| Tidewell | 12 / 11 | Far Rig | 20. Nobody’s on the line | — | — | Rig in a Bottle, Rail Lantern | chess bottle · marks 50 | — |
| Rime | 1 / 0 | Drill Camp | — | — | — | Thermos | late works · ice (breakfast, snowball) · marks 1/4/50/90/95/100 | Open |
| Rime | 2 / 1 | Thaw Springs | 21. Two ducklings | — | — | One Mitten | ice (alarm) · TV · party · marks 10 | — |
| Rime | 3 / 2 | Derrick Nine | — | — | — | Pocket Thermometer | ice (washing) · marks 20 | **Pick** |
| Rime | 4 / 3 | Lantern Lake | 22. The ferry lamps | Ice Ring, Frost Flags | — | Fishing Bell | ice (letterbox) · TV · marks 40 | — |
| Rime | 5 / 4 | Melt Works | — | — | — | Ice Tongs in Sleeves | ice (snowman) · marks 30 | **Pick** |
| Rime | 6 / 5 | The Borehole | — | — | — | The Last Drill Bit | look down again · ice (chess) · TV · marks 75 | Open |
| Rime | 7 / 6 | Glasshouse Ridge | 23. Six pots of beans | — | — | Coat Hanger | ice (radio) · party · marks 70 | — |
| Rime | 8 / 14 | Weather Hut | 24. Three weather vanes | — | — | Cold Recorder | ice (deckchair) · marks 55 | — |
| Rime | 9 / 13 | Ferry Cut | — | — | — | Ice Saw | ice (cards) · marks 60 | **Pick** |
| Rime | 10 / 15 | Pipe Bend | — | — | — | Pipe Toast Rack | ice (football) · marks 65 | **Pick** |
| Rime | 11 / 8 | Relay Ridge | — | — | — | Memo Spike | reread memos · ice (skis) · marks 80 | Open |
| Rime | +12 / 7 | Snowcat Depot | — | — | — | Engine's Hot Water Bottle | drive the snowcat · ice (paint) | Open |
| Rime | +13 / 9 | Cold Store | 25. Flour under a leaky roof | — | — | Tin of Peaches | ice (cake) · party | — |
| Rime | +14 / 10 | Mess Hall | 26. The night shift’s supper | — | — | Coffee Timer | ice (swing) · marks 85 | — |
| Rime | +15 / 11 | Ice Road Halt | — | — | — | Nuts and Bolts Draughts | ice (hat) | **Pick** |
| Rime | +16 / 12 | North Shaft | — | — | — | Tally Slate | ring bells · ice (bath) · party | Open |
| Anvil | 1 / 0 | Cinder Gate | — | — | — | Approved Stamp | late works · TV · marks 1/2/20/30/40/50/65/80/90/100 | Open |
| Anvil | 2 / 1 | Coilworks | — | Night Express, Double Shift | — | Adding Machine Roll | pull the crane's lever · marks 3 | — |
| Anvil | 3 / 2 | Furnace Row | — | — | — | Desk Nameplate | ring the dinner bell · marks 10 | Open |
| Anvil | 4 / 3 | Tipple Junction | — | — | — | Flat Spoon | throw the signal lever · marks 5 | Open |
| Anvil | 5 / 4 | Slagback Quarry | 27. Nine paving stones | — | — | Winch Bell | turn the winch wheel | — |
| Anvil | 6 / 5 | Stillwater Towers | — | — | — | Fishing Line | open the valve · TV · party | Open |
| Anvil | 7 / 6 | Barge Cut | 28. The keeper’s barges | — | — | Depth Stick | pull the loader's lever | — |
| Anvil | 8 / 13 | Bucket Bend | — | — | — | Wheel Tooth | pull the starting chain | Open |
| Anvil | 9 / 11 | Raincatch | 29. Water for the kettle | — | — | Upside-Down Umbrella | pull the rain chain · party | — |
| Anvil | 10 / 12 | Kiln Street | — | — | — | First Teapot | pull the damper chain · marks 15 | Open |
| Anvil | 11 / 10 | Switchback Yard | — | — | — | Wheel Chock | let the ball go · drum bowling | Open |
| Anvil | 12 / 17 | Roundhouse End | — | — | — | Breakfast Shovel | turn the turntable · party | Open |
| Anvil | 13 / 16 | Blackglass Cut | — | — | — | Slag Mirror | tap the glass · slag curling · marks 35 | Open |
| Anvil | 14 / 18 | Pipe Orchard | — | — | — | Pipe With a Nest | open the old valve · party | Open |
| Anvil | 15 / 14 | Twin Flues | 30. The two flues | — | — | Tin Telephone | pull the flue chain · TV | — |
| Anvil | 16 / 15 | Ribbon Mill | — | — | — | Steel Bow | wind the last strip · marks 25 | Open |
| Anvil | 17 / 9 | Tallstack | 31. The supper bell | — | — | Plumb Bob | try the tower post · TV | — |
| Anvil | 18 / 19 | Lantern Court | — | — | — | Last Match | light a paper lantern · TV | Open |
| Anvil | 19 / 7 | The Pour | — | — | — | Clock With No Hands | work the small bellows | Open |
| Anvil | +20 / 8 | Old Smelt | 32. A vine cutting | — | — | Hard Hat | water the old frame | — |

## What the lists mean

I joined the hubs in `data/planets.json` (Verdance) and `data/planets/<planet>/planet.json` by planet and site. Verdance's favour definitions key on hub ID. The race join uses `course.site` in `data/races.json`, the yard game join uses `site` in `data/yard_games.json`. These are start locations. A track passing a different base does not give it a second start.

The cross-check gives **32 favour hosts, five race hosts and three yard game hosts**. Subtract the five double entries to get 35 distinct bases covered. The gaps by world are 3 of 10, 2 of 8, 3 of 12, 10 of 16 and 13 of 20. The 62 bases with a keepsake include all 31 gaps. The other four are Verdance's extra favour hosts. I counted only the site rows in `data/treasures.json` and the planets' own `treasures.json` files. CDs, mobile crew finds, general cleaning, photographs and planet-wide challenges are outside this count.

### When the hosts actually open

The local scripts below are under `planet/planets/<planet>/`. Consult `systems/favour_index.gd` for saved completions and `ui/favour_guide.gd` for the list. The numbers here are a suggested route through the locations.

- **Verdance and Ochre** can offer a note before the last story step. The local hooks and `favours/favours.gd` check the correct awake yard and whether it is available to use. Let the scene finish building and put down anything carried. See `data/verdance_favours.json` and Ochre's `favours/favour_rules.gd` and `favour_words.gd`.
- **Tidewell** uses `tw_harbour_answered` before the 25% clean step. After answering, read the board under the orange pennant on the awake island. Allow over three seconds to settle, or over twelve if the outpost is catching up. Failed placement gets another search after twenty seconds. The radio prefers the current eligible island, then tries sites 6, 8, 3, 1, 2, 7, 9, 11. Reading the board starts the favour independently. See `fun.gd`, `fun_favours.gd` and `fun_favours_words.gd`.
- **Rime** checks that the story chain exists and is exhausted. Come within 96 m of an awake host and let races, films and interruptions clear. See `fun/favours.gd` and `fun/favours.json`.
- **Anvil** requires both an exhausted, nonempty story chain and `anvil_light_lit`. The bench search runs at an awake, standing host before the radio cooldown check. See `fun/favours.gd` and `fun/favour_rules.gd`.
- **Land races and yard games** need home or an awake host. Clear the course. Ring Road, Dune Slalom, Ice Ring and Night Express also need a sled. Boat races need the mail route finished and the boat present. Win Stone Arch Run to reveal Grand Regatta. Boats push trash aside. See `planet/races/races.gd` and `planet/games/yard_games.gd`.

## Which ten to visit before adding anything

Compare the configured departure percentages in `homeward.json`, at 15% clean on Verdance, 25% on Ochre and Tidewell, and 10% on Rime. Those are reference points. Story, repair and travel checks still apply, and a player may stay much longer. At each of the 31 gaps I first looked for a substantial project, a local machine or a distinct hands-on activity still usable at that point. I treated reading, automatic reactions and a one-time scene as weaker reasons for another visit.

- **Three homes** have three staged late works apiece after the main bases are restored. See `data/late_works.json` and `systems/late/late_works.gd`.
- **Twelve other Anvil gaps** are among 19 remote sites with repeatable controls. The table quotes the prompts in `data/planets/anvil/fun/machines_a.json` and `machines_b.json`. Their namesake scripts check the awake site. Switchback Yard and Blackglass Cut also have separate throwing games at 30% **local** clean (`fun/bowling.gd` and its data).
- **Four Rime gaps** retain actions after the job. Look down again at The Borehole, reread the relay memos, drive the snowcat or ring the North Shaft bells. See `jobs/shaft.gd` (213–226), `memos.gd` (385–399), `snowcat.gd` (277) and `bells.gd` (346–348).
- **Two Tidewell gaps** already have hands-on boot toys at 15% and 20% clean. See `marks/tw_boot_slide.gd` and `marks/tw_boot_chart.gd` at Coral Reach and Bell Moorings.

That leaves **ten candidates**. The selection is a design judgement. The table keeps the other local content visible so that a change to the criterion is easy to check.

1. **Garden Row, Gantry Works and Signal Heights.** The first garden pots at 13%, 15% and 20% let Lumi read seed tickets (`marks/seat_garden.gd`, slot 0). The next pots wait until 60%, 65% and 70%. All three crews have a party at full local clean.
2. **The Fallen Wheel.** A little digger responds to a visit at 2%. The wheel ride comes at 75%. See Ochre's `marks/little_digger.gd` and `marks/wheel_seats.gd`.
3. **Sunk Pier.** The chess letter may still be there. Both boot marks come after first departure at 30% and 60%. See Tidewell's `marks/tw_boot_crate.gd` and `marks/tw_first_pair.gd`.
4. **Derrick Nine, Melt Works, Ferry Cut, Pipe Bend and Ice Road Halt.** Each has a frozen scene near the trail. Lean for 7.5 seconds of melting to free it once (`fun/ice_blocks.gd`, PLACES and MELT_S). The first four have kettle marks at 20%, 30%, 60% and 65%. Start with **Ice Road Halt**, an extra base with no kettle even at 100%. Check the Rime pacing proposal before adding a second demand at Pipe Bend.

For the remaining columns see `story/vision_tvs.gd`, `story/town_evenings.gd` and `systems/marks/clean_marks.gd`. Verdance uses `data/visions.json` and `data/town_evenings.json`. The later planets use their own `visions.json` and `evenings.json`. Each planet owns its `marks.json`. A party is due once at full local clean on Verdance and half local clean at the four listed towns on each later planet.

### Existing data hooks for a small return visit

The closest fit is a new keepsake in the planet's own `treasures.json`. Append a stable ID at the chosen site, reuse a supported `kind` from `story/treasure_props.gd` and give the item a nearby search area. `story/treasures.gd` reads these in `others`, preserves saved spots before placing new finds and skips kept IDs. The item can outlast the story, but this reader has **no story-complete gate**. A crowded yard can also fail placement. Test a new save and an existing clean yard, reach the item on foot, pick it up once, save, reload and revisit.

Three constraints matter before shipping. Verdance would need a `things_verdance` tally, for which `systems/museum.gd` reads planet-local `museum.json`. Check available display space. The Ochre and Tidewell treasure tests currently assert exactly 13 and 17 local extras. Preserve the checks for the original sets if extending them. Finally, a new clean mark needs its own behaviour and count checks. Changing a caption on a seed ticket, boot toy or ice scene cannot create a new independently saved interaction.

Source audit at `0972f5e15`. I checked the joins, unlock predicates and route against the authored data and scripts. Placement, flight times and the state of a particular player's save need an in-game pass.
