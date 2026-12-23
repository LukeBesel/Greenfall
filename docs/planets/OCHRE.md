# Ochre

Planet 2: a desert strip mine under two suns. Money is Glass. Each worker on Ochre adds a section
to this file for their piece.

## Guided play

Ochre's card from the landing to 100%. The data is `data/ochre_route.json` (the steps and goals),
`data/planets/ochre/chapters.json`, `story.json` and `hubs_text.json` (chapters, reasons, base
text; they reach the game through the shared files `data/chapters.json`,
`data/story_reasons.json` and `data/planets.json`). `tests/test_ochre_route.gd` checks all of it.
To change a line, edit it in those files; ids are save keys and must not be renamed.

The story in one breath: the miners dug Ochre first and left everything where it fell. Lumi
clears their depot, wakes the fallen Bucket Wheel to grind the slag, opens the spring under the
dome (the first green), takes power for the trip home from the wind pump and the sun mirrors and
fuel from the parked haul truck OH-7 (a lizard, "Load 42", lives under it). At 15% WREN gets a fix
on the call for help: it comes from the next world. From there the goals run to 100%, where the
spring breaks through and runs across the pit (the finish film is another piece).

### How the card works here

- **Story steps** (`objectives`) run one at a time, landing to 15%. Each has a title, a one-line
  why on the card (`desc`) and a line WREN says as it starts (`lines`). WREN is silent until the
  signal tower stands, so step 1's line is never heard; the card and Juno carry it.
- `{"hub": k}` in the file stands for base k's generated steps: a rocket upgrade when the rocket
  cannot keep k bases, "Fly to the next base" (the why is the base's `reason` in
  `data/planets.json`), "Wake base k of 6" (the why is `goal_reasons.by_planet.ochre` in
  `data/story_reasons.json`). At the base the card follows its local jobs (clean 6 hexes, build
  its workbench, wake the landmark).
- At 15% the engine puts the flight onward on the card. Back on Ochre, the **goals** take over,
  one at a time in file order, each with its own reason and a reward in Glass and Parts.
  A goal that already holds when its turn comes is paid quietly.
- Past 75% Ochre needs the Tide Pump and past 90% the Heat Core (`data/homeward.json`
  `needs_tech`); the 80% and 95% goals say so on the card.
- Order that other tests lean on: `ochre_depot` first, `tower` second, base 2 third, nothing of
  Ochre's own between `ochre_power` and `hub_wake_5`, `ochre_exit` last.

### The story steps

| # | Chapter | Step id | On the card | Beam goes to | Why (card) | WREN says |
|---|---|---|---|---|---|---|
| 1 | 1. Two suns | `ochre_depot` | Clean 3 hexes on Ochre | the outlined hex | Clear the old depot so we can trace the miners' tracks. | A trail of slag leads from the depot to a wheel as tall as a house. |
| 2 | 1. Two suns | `tower` | Build the signal tower | workbench, Build tab * | Workbench, Build tab. Then WREN can talk to you. | Build the tower, Lumi. Then I can stay with you. |
| 3 | 2. The Fallen Wheel | `hub_fly_2` | Fly to the next base (The Fallen Wheel) | the rocket | The big digger's wheel still turns. Clear it and it can grind the slag for us. | (the why) |
| 4 | 2. The Fallen Wheel | `hub_wake_2` | Wake base 2 of 6 | the base's own jobs, then its Bucket Wheel | Clear the Bucket Wheel and wake it. It grinds slag into sand a Sifter can clean. | (the why) |
| 5 | 3. A depot of our own | `ochre_bay` | Build the Bot Bay | workbench, Build tab * | Workbench, Build tab. The depot needs its own workshop. | The miners left their robot workshop in its crate. Let's unpack it. |
| 6 | 3. A depot of our own | `ochre_base2` | Rebuild the depot to level 2 | workbench, Upgrades tab | Workbench, Upgrades tab. Room for one more robot. | Put a roof on the old depot, Lumi. The crew will need the shade. |
| 7 | 3. A depot of our own | `ochre_sifter` | Build a Sand Sifter | the Bot Bay | At the Bot Bay. Its drum sifts trash out of the sand. | Ochre has a robot of its own. Soft tyres, so it never sinks in a dune. |
| 8 | 3. A depot of our own | `ochre_hex20` | Clean 20 hexes on Ochre | the outlined hex | Follow the marker. Your Sand Sifter's hexes count too. | The wheel has ground the slag fine. Let the Sifter take the sand and you take the rest. |
| 9 | 4. Water under glass | `hub_fly_3` | Fly to the next base (Spring Terraces) | the rocket | There is water under that dome. Water means green, even here. | (the why) |
| 10 | 4. Water under glass | `hub_wake_3` | Wake base 3 of 6 | the base's own jobs, then its Spring Dome | Open the Spring Dome. The first green on Ochre starts at the water. | (the why) |
| 11 | 4. Water under glass | `ochre_green` | Clean 2% of Ochre | the outlined hex | Clean the marked hexes. Grass follows the water downhill. | Look at the terraces, Lumi. That is the first green Ochre has grown since the mine closed. |
| 12 | 4. Water under glass | `ochre_base3` | Rebuild the depot to level 3 | workbench, Upgrades tab | Workbench, Upgrades tab. The spring can water a real depot. | There is water on Ochre now. The depot can grow with it. |
| 13 | 4. Water under glass | `ochre_seed` | Clean 5% of Ochre | the outlined hex | Clean marked hexes near any base. Your crews help too. | The wind used to carry dust across the whole pit. Today it carried a seed. |
| 14 | 4. Water under glass | `ochre_power` | Clean 10% of Ochre | the outlined hex | Fly to new bases. Each one you wake cleans while you’re away. | The spring’s flowing again, Lumi. That wind pump could help power our flight home. |
| 15 | 5. Wind and mirrors | `rocket_tier_2` | Upgrade the rocket to Mk II | workbench, rocket row | Fit Mk II Glide at the workbench to reach Bench Cut, up on the pit's rim. | (the why) |
| 16 | 5. Wind and mirrors | `hub_fly_4` | Fly to the next base (Bench Cut) | the rocket | The wind never stops in the pit. Wake the wind pump and it makes power for home. | (the why) |
| 17 | 5. Wind and mirrors | `hub_wake_4` | Wake base 4 of 6 | the base's own jobs, then its Wind Pump | Wake the Wind Pump on the top bench. It is the first of our power for home. | (the why) |
| 18 | 5. Wind and mirrors | `hub_fly_5` | Fly to the next base (Mirror Field) | the rocket | Two suns and a field of mirrors. Clean them and they fill the rest of our power. | (the why) |
| 19 | 5. Wind and mirrors | `hub_wake_5` | Wake base 5 of 6 | the base's own jobs, then its Sun Mirrors | Turn the Sun Mirrors back to the suns. They fill the rest of our power. | (the why) |
| 20 | 5. Wind and mirrors | `ochre_sifters3` | Run 3 Sand Sifters | the Bot Bay | At the Bot Bay. Sifters clear the sand round the mirrors. | The mirrors stand knee deep in sand. Sifters can clear it without a scratch. |
| 21 | 5. Wind and mirrors | `ochre_charge` | Clean 12% of Ochre | the outlined hex | Clean marked hexes near any base. Every crew counts. | Wind and two suns, Lumi. That is all of Ochre's power. Now we need a full tank. |
| 22 | 6. Load 42 | `rocket_tier_3` | Upgrade the rocket to Mk III | workbench, rocket row | Fit Mk III Halo at the workbench. Truck Stop OH-7 is a long way out. | (the why) |
| 23 | 6. Load 42 | `hub_fly_6` | Fly to the next base (Truck Stop OH-7) | the rocket | The truck's tank is still full. That fuel is for our last flight home. | (the why) |
| 24 | 6. Load 42 | `hub_wake_6` | Wake base 6 of 6 | the base's own jobs, then its Haul Truck OH-7 | Clear haul truck OH-7 and tap its tank. Mind the lizard under the bumper. | (the why) |
| 25 | 6. Load 42 | `ochre_exit` | Clean 15% of Ochre | the outlined hex | Help the crews clear the dust while WREN traces the signal. | There's a voice under the static. Let's see if we can get a fix on it. |

\* The beam goes to the workbench for the tower and the Bot Bay only once the small hook in
`/workspace/shared_patches/story.patch` is in `story/objectives.gd`; without it the beam stays on
the next dirty hex while the card says "Workbench, Build tab".

Planet-% steps show the engine's own title on the card ("Clean 5% of base areas").

### Chapters

| # | Title | Starts at | WREN as it starts | Said as it ends |
|---|---|---|---|---|
| 1 | Two suns | `ochre_depot` | Two suns up, Lumi. Start where the miners stopped. | The old depot is clear, and WREN is on the air. |
| 2 | The Fallen Wheel | `hub_fly_2` | The big wheel fell the day the mine closed. It can still turn. | The Bucket Wheel is turning again. |
| 3 | A depot of our own | `ochre_bay` | They left this depot as it fell. Let's make it ours. | The depot has a Bot Bay, a roof and a Sand Sifter. |
| 4 | Water under glass | `hub_fly_3` | There is water under Ochre. I can hear it in the old pipes. | The spring is open, and grass is following it. |
| 5 | Wind and mirrors | `rocket_tier_2` | Now the power, Lumi. Wind from the pit and light from two suns. | The wind pump and the mirrors are charging the rocket. |
| 6 | Load 42 | `rocket_tier_3` | One haul truck never left. Its tank is still full. | OH-7's fuel is aboard, and WREN has a fix on the call. |
| 7 | The whole pit | `ochre_pct_20` | The crews can hold Ochre now. Every hex from here is a gift. | Ochre is clean. The spring runs across the pit. |

Chapter 7 starts at a goal. That needs the three-line hook in `story/chapters.gd` from the patch
(the chapter list read only `data/goals.json`); without it chapter 6 stays on the card.

### Goals, 15% to 100%

| # | Goal id | On the card | Done when | Why (card) | Reward |
|---|---|---|---|---|---|
| 1 | `ochre_sam_1` | Find one of Sam's things | 1 of Sam Okafor's things found | Sam Okafor worked B shift here. His lunch tin is under the trash by the depot. | 20,000 Glass |
| 2 | `ochre_pct_20` | Clean 20% of Ochre | 20% of base areas clean | One fifth of the pit. The crews keep cleaning while you are away. | 60,000 Glass, 100 Parts |
| 3 | `ochre_pct_25` | Clean 25% of Ochre | 25% of base areas clean | At 25% the miners' Deep Drill is ours. Verdance needs it. | 80,000 Glass, 150 Parts |
| 4 | `hub_fly_7` | Fly to Slag Dunes | landed at base 7 | Slag Dunes, at the rocket. The old smelter there made every brick of Glass. | 20,000 Glass |
| 5 | `hub_wake_7` | Wake base 7 of 8 | base 7 woken | Light the Smelter Stack. Its crew can clear the dunes of waste rock. | 100,000 Glass, 100 Parts |
| 6 | `ochre_pct_30` | Clean 30% of Ochre | 30% of base areas clean | The dust is thinner now. You can see the far rim of the pit. | 100,000 Glass, 150 Parts |
| 7 | `ochre_sam_2` | Find two of Sam's things | 2 of Sam Okafor's things found | Sam's shift tally is under the trash at the Fallen Wheel. | 40,000 Glass |
| 8 | `ochre_base4` | Rebuild the depot to level 4 | home depot at level 4 | Workbench, Upgrades tab. Sun panels for the depot's roof. | 60,000 Glass |
| 9 | `ochre_sifters5` | Run 5 Sand Sifters | 5 Sand Sifters in the crew | Five drums turning. The dunes between the bases are theirs. | 40,000 Glass |
| 10 | `ochre_pct_35` | Clean 35% of Ochre | 35% of base areas clean | Grass is holding on the pit's first step. It is the hardest one. | 120,000 Glass, 150 Parts |
| 11 | `hub_fly_8` | Fly to Sun-Glass Flats | landed at base 8 | Sun-Glass Flats, at the rocket. The suns melted the sand there to glass. | 40,000 Glass |
| 12 | `hub_wake_8` | Wake base 8 of 8 | base 8 woken | Raise the Survey Mast. From the flats it can see all eight bases. | 200,000 Glass, 150 Parts |
| 13 | `ochre_pct_40` | Clean 40% of Ochre | 40% of base areas clean | Eight crews at work. Ochre has not been this busy since the mine. | 150,000 Glass, 200 Parts |
| 14 | `ochre_sam_3` | Find all three of Sam's things | 3 of Sam Okafor's things found | Sam's dust goggles are under the trash at Spring Terraces. | 80,000 Glass, 100 Parts |
| 15 | `ochre_pct_45` | Clean 45% of Ochre | 45% of base areas clean | The spring has reached the second terrace. Keep the hexes round it clean. | 180,000 Glass, 200 Parts |
| 16 | `ochre_cd_1` | Find a CD on Ochre | 1 CD found | The miners left their music too. CDs hide under trash near the bases. | 40,000 Glass |
| 17 | `ochre_pct_50` | Clean 50% of Ochre | 50% of base areas clean | Half the pit. WREN has kept a truck log to read you at the halfway mark. | 250,000 Glass, 300 Parts |
| 18 | `ochre_base5` | Rebuild the depot to level 5 | home depot at level 5 | Workbench, Upgrades tab. A garden yard, here where nothing grew. | 150,000 Glass |
| 19 | `ochre_pct_55` | Clean 55% of Ochre | 55% of base areas clean | More green than dust now. The lizards are out on the warm stones. | 250,000 Glass, 200 Parts |
| 20 | `ochre_pct_60` | Clean 60% of Ochre | 60% of base areas clean | The mirrors run clean all day. The rocket's cells are nearly full. | 300,000 Glass, 200 Parts |
| 21 | `ochre_pct_65` | Clean 65% of Ochre | 65% of base areas clean | The ramps are clear, top to bottom. You can walk the whole pit. | 300,000 Glass, 200 Parts |
| 22 | `ochre_pct_70` | Clean 70% of Ochre | 70% of base areas clean | The wind carries seed now, not dust. Follow the marker. | 350,000 Glass, 200 Parts |
| 23 | `ochre_pct_75` | Clean 75% of Ochre | 75% of base areas clean | Three quarters. The last of it lies deeper than these tools reach. | 400,000 Glass, 300 Parts |
| 24 | `ochre_pct_80` | Clean 80% of Ochre | 80% of base areas clean | Past 75%, Ochre needs the Tide Pump. It is found on Tidewell. | 400,000 Glass, 300 Parts |
| 25 | `ochre_pct_85` | Clean 85% of Ochre | 85% of base areas clean | The pump lifts the spring to the dry benches. Clean where it runs. | 450,000 Glass, 300 Parts |
| 26 | `ochre_pct_90` | Clean 90% of Ochre | 90% of base areas clean | Nine tenths. Only the baked ground round the smelter is left. | 500,000 Glass, 400 Parts |
| 27 | `ochre_pct_95` | Clean 95% of Ochre | 95% of base areas clean | Past 90%, Ochre needs the Heat Core. It is found on Anvil. | 500,000 Glass, 400 Parts |
| 28 | `ochre_pct_100` | Clean all of Ochre | 100% of base areas clean | The last ground. Then the spring breaks through and runs across the pit. | 1,000,000 Glass, 500 Parts |

Sam's three things lie under the trash at the depot, the Fallen Wheel and Spring Terraces
(`data/treasures.json`); the CDs under the trash at the Fallen Wheel and Spring Terraces. Each
sits in the list after the cleaning that uncovers it.

### Not in the chain yet (needs shared code)

- **Load 42 the lizard** has no flag or stat, so no goal can ask the player to visit him.
- **Curiosities**: no goal, because nothing guarantees one is placed on Ochre, and a goal that
  cannot complete would hold every goal after it.
- The home depot's Locker and CD Player have no step: a `build` step works in the engine, but
  both need depot level 2 and the card has no way to say so.
