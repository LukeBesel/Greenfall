# After the last story step

**Anvil can go 30 percentage points without a change of task.** On a fresh campaign the last mandatory wake alone costs 78 trillion Ingots. At those earnings the game skips six actions because their rewards are so small. Between the home light and 50% the card can run 25 → 35 → 50 with no other job. If the player has already picked up four workers' keepsakes, the run can reach 65%.

**That is a gap on the main card.** A crew favour, a race, a building project or a side base can be available without a place in the goal queue. The little optional line can also be empty. No planet percentage guarantees it a live suggestion.

Source audit of the full five-world campaign at `05c0b9477e62`. The eight commits through `704c571097c7` leave the inputs unchanged. The figures below come from the route data and the code that decides which rows to show. **UNTESTED in Godot.** The spans are differences in clean share, with no assumed play speed.

| Planet | All goal rows | Percentage marks left | Other jobs left | Marks with no other job just before them | Longest run if those jobs still need doing |
|---|---:|---:|---:|---:|---|
| Ochre | 29 | 15 | 6 | 9 | 80–100%, 20 points |
| Tidewell | 15 | 8 | 7 including the drive | 2 | 75–100%, 25 points |
| Rime | 26 | 10 | 16 | 1 | 70–90%, 20 points |
| Anvil | 42 | 7 | 5 | 3 | 20–50%, 30 points |
| Total | 112 | 40 | 34 | 15 | |

## How to read the counts

- Take the `goals` array in each linked route in file order. Count **goal rows from 1**, independently of the story index. Use `target`, even when the ID suggests another number. Each row gives the next percentage goal and the other work immediately **before** it. A dash means no intervening job. Players can do many of these jobs earlier.
- Start at the last percentage required by the story. Assume its linked jobs paid, the first CD found on Verdance, all extra actions still outstanding and tools available when needed. Assume earnings below the small-reward cutoffs on the first three worlds and at least the last compulsory wake price on Anvil. From 112 rows subtract Ochre's eight covered rows and Anvil's 30 covered or skipped rows to get 74. Consecutive marks without a different job form one run, even if the card briefly shows a receipt.
- On a return at share S, drop already earned goals in order. For a run A–B with a job still outstanding at B, the remaining clean distance is `max(0, B − max(A, S))` points. If that job already holds, join to the following run. Travel, an unfinished earlier task and a missing tool can change what the player actually sees.
- [PlanetSteps.goals](../../story/planet_steps.gd#L223) substitutes the local list. [Goals.current](../../story/goals.gd#L163) can return three indices. The [driven card](../../story/objectives.gd#L421) uses only the first. [The chapter list](../../ui/goals_page.gd#L426) does not expose the next two titles. At the end of a story step [Objectives](../../story/objectives.gd#L2103) pays linked jobs and folds up to three consecutive earned goals. At story end and later [the front pass](../../story/objectives.gd#L2215) folds the unseen earned prefix until a pending or previously displayed job. Already paid IDs stay paid.
- [The first reachable onward flight](../../story/objectives.gd#L458) takes the card until the next world has been visited, subject to the chart, discovery and drive checks. This can cover the entire first stay after the story. A return survey, if offered, is **appended** behind a later planet's own list [including its 100% row](../../story/goals.gd#L108). It cannot fill a gap halfway through. An accepted parcel, the museum, a local wake step or the final trip home can also take priority.

## Ochre

[Route](../../data/planets/ochre/route.json) · [Story gate and tools](../../data/planets/ochre/homeward.json)

All 8 bases belong to the story. `ochre_exit` requires 25%, so rows 1 and 3 already hold. Rows 2, 4, 7, 9, 12 and 14 are the mirrors, gates, organ, camps, bells and photos paid by the story. [The linked-pay test](../../tests/test_goals_ochre_anvil.gd#L179) checks the next row is 5. On a first departure Mk V already reaches Tidewell.

| Clean share | Goal row | Work before the mark | What can change it |
|---|---:|---|---|
| 25–30% | 5 | — | The story has already paid for watering the six gardens. |
| 30–35% | 8 | 6 · Sand Sifter Mk II | The story requires eight Sifters. One model upgrade costs 5,400 Glass and 200 Parts. |
| 35–40% | 10 | — | B shift's camps already paid. |
| 40–45% | 13 | 11 · Dune Charts | Needs Rocket Cargo and the Deep Drill from Ochre at 25%. |
| 45–50% | 16 | 15 · A CD found on Ochre | With no starter CD the counter returns 1,000 and this goal folds. It also drops out if unmet above 4 trillion Glass earned. |
| 50–55% | 17 | — | Without the CD task the run from 40% can reach 55%. |
| 55–60% | 19 | 18 · Place five decorations | The story already requires home level 5 for Garden Mode. |
| 60–65% | 20 | — | Continues the run from 55%. |
| 65–70% | 22 | 21 · Fit one robot part | Needs the Locker, a robot and a compatible owned part. Equipping a different nonempty part counts. |
| 70–75% | 23 | — | First restoration limit. |
| 75–80% | 24 | — | Tide Pump from Tidewell at 25% for credit beyond 75%. |
| 80–85% | 26 | 25 · Dew Catchers | After Clear Springs. This is the last different job. |
| 85–90% | 27 | — | Second restoration limit. |
| 90–95% | 28 | — | Heat Core from Anvil at 25% for credit beyond 90%. |
| 95–100% | 29 | — | Fourth successive cleaning mark. |

With both tools, finishing the research early merges 65–80 and 80–100 into **35 points** if the Locker job is the last remaining action. For example, a return at 83% with the part fitted and study complete leaves 17 points.

## Tidewell

[Route](../../data/planets/tidewell/route.json) · [Story gate and tools](../../data/planets/tidewell/homeward.json)

The harbour answer and `tw_pct25` come after all 12 bases. Mk VI needs the 25% departure gate and 1,200,000 Salt plus 500 Parts when built on Tidewell. [Homeward.progress_blocker](../../systems/homeward.gd#L238) uses the planet's departure rule in place of the generic 15% in the drive data. Building it makes the flight to Rime eligible. On a normal return the drive already holds, leaving at most six action rows.

| Clean share | Goal row | Work before the mark | What can change it |
|---|---:|---|---|
| 25–30% | 2 | 1 · Build the Mk VI drive | The onward flight can cover the 30% goal. |
| 30–40% | 5 | 3 · Saltpan Landing level 5, then 4 · four outer keepsakes | Story needs level 4. The next level costs 150,000 Salt and 90 Parts. Row 5 is `tw_sea20`, target 0.40. |
| 40–50% | 7 | 6 · Six Dredgers | The story asks for four. Crews on other islands count. |
| 50–60% | 9 | 8 · Place ten decorations | The earlier level 5 job opens Garden Mode. |
| 60–70% | 11 | 10 · 25 robots | The explicit story target is 15. Use the whole fleet, with role limits at each base. |
| 70–75% | 12 | — | First restoration limit. |
| 75–90% | 14 | 13 · Nine outer keepsakes in total | Five more if four have been collected. Cryo Beacon from Rime at 25% for credit beyond 75%. |
| 90–100% | 15 | — | Heat Core from Anvil at 25% for the last ten points of credit. |

The [17 outer keepsakes](../../data/planets/tidewell/treasures.json) are one at the Ore Barge and two each at sites 4–11. Ruth's set is separate. Nothing locks the ninth to 75%. If it was picked up before the 25th robot, the next four marks can run **60 → 70 → 75 → 90 → 100**, 40 points. At 85% on return that leaves 15.

## Rime

[Route](../../data/planets/rime/route.json) · [Story gate and tools](../../data/planets/rime/homeward.json)

The story requires 11 of 16 bases, the Ice Run ride and 10% for `rime_exit`. Mk VI reaches Anvil. **Sort by [hub order](../../planet/sites/hub_plan.gd#L92)**. The five optional stops are Snowcat Depot, Cold Store, Mess Hall, Ice Road Halt and North Shaft. Weather Hut, Ferry Cut, Pipe Bend and Relay Ridge are already on the story path.

| Clean share | Goal row | Work before the mark | What can change it |
|---|---:|---|---|
| 10–15% | 2 | 1 · Lean on clear ice | The [ice scenes](../../planet/planets/rime/fun/ice_blocks.gd#L17) include two at Drill Camp. |
| 15–20% | 6 | 3 · Snowbot scarf, 4 · eight Frost Plows, 5 · six crew finds | Scarf at Lantern Lake, site 3. Story asks for five Plows. Only five finds are eligible at 15%. |
| 20–30% | 9 | 7 · Photograph three species, 8 · wake a base | 11 far wakes means 12 total. Any of the five extra bases can supply it. |
| 30–40% | 12 | 10 · Play a song, 11 · 3,000 Lush hexes | A successful radio play counts. Resuming does not. Level 4 or higher counts, so automatic growth can finish row 11. |
| 40–50% | 15 | 13 · Six other people's keepsakes, 14 · Frost Plow Mk II | Eight of 13 keepsakes are at story bases. Mk II costs 5,400 Ice and 200 Parts. |
| 50–60% | 18 | 16 · Five decorations, 17 · Cold-Hardy Plants | Home already needs level 5. Research after Dune Fences. |
| 60–70% | 21 | 19 · Meet five species, 20 · See the low lights | Photos also record sightings. The lights depend on weather, night and event scheduling. |
| 70–80% | 23 | 22 · Wake every base | 15 far wakes. Four remain if only row 8 was done. |
| 80–90% | 24 | — | Heat Core from Anvil at 25% for credit beyond 80%. |
| 90–100% | 26 | 25 · Heat Pumps | The prerequisite Thermal Lance needs the Heat Core. A player without it may need to leave even with 100% of the local land clear. |

**The sixth flag can turn into three points of hidden cleaning.** [Crew finds](../../data/planets/rime/finds.json) first unlock at 1.5, 2.5, 5, 9, 13 and 18%. At 15%, with five collected, the next eligible item is Quiet Bell at 18%. [CrewFinds](../../story/crew_finds.gd#L63) allows just two uncollected flags at a time. It needs suitable nearby ground and an interval between placements. It can fall back to clean ground after 60 seconds without a suitable crew clear. Eligibility at 18% does not guarantee immediate placement. There are 14 further thresholds from 24% through 97%, independent of the goal queue.

Each extra base has a local job before its paid wake. The [next five prices](../../automation/hub.gd#L105) starting at ten far wakes total **16,010,000 Ice and 1,390 Parts** before yard costs. [Rime's data](../../data/planets/rime/planet.json) supplies the local jobs. The rocket lists all five once the main bases are awake. If all five are awake before row 22, the run after the lights can extend from 60% to 90%.

At exceptionally high local earnings the same small-reward filter can remove the two wake goals, Lush and the two studies. In route order, rows 8, 11, 17, 22 and 25 go quiet when unmet above 400 billion, 600 billion, 1.1 trillion, 1.5 trillion and 2.5 trillion Ice respectively. These thresholds describe the filter. Actual earnings depend on play.

## Anvil

[Route](../../data/planets/anvil/route.json) · [Wake prices](../../data/planets/anvil/homeward.json)

19 of 20 bases are on the story path. `anvil_count` asks for 20%, then **seven** casting and home-light steps still follow. Use the actual share when `anvil_light_on` finishes. The Heat Core comes at 25%. There is no next planet. [The fuel and power beat](../../systems/story_arc.gd#L352) uses `chart_at` at 50%. Neither milestone puts a new local task between the cleaning marks.

| Clean share | Goal row | Work before the mark at normal story earnings | What can change it |
|---|---:|---|---|
| 20–25% | 26 | — | Rows 1–25 are paid or skipped, including the radio at row 25. |
| 25–35% | 30 | — | Rows 27–29 are skipped if unmet. |
| 35–50% | 33 | — | Rows 31–32 are skipped if unmet. |
| 50–65% | 35 | 34 · Four workers' keepsakes | 16 of 17 are on the main path. Edwin's three are separate. |
| 65–80% | 38 | 36 · Scrap Cutter Mk III, 37 · Photograph one species | Six Cutters already required. If still Mk I, both upgrades together cost 397,800 Ingots and 900 Parts. |
| 80–90% | 40 | 39 · Place three kinds of decoration | Three copies of the same kind give one kind. |
| 90–100% | 42 | 41 · Photograph three species total | Two more if only row 37 was earned. |

Old Smelt, site 8, is listed once the main path is awake. Its bin, six clean hexes, bench and wake can break the run. Waking the 20th base alone needs **300 trillion Ingots and 350 Parts**. It is optional in the list. Its region still counts toward the planet.

### Reproduce the missing actions

1. For a normal new Anvil sum `Hub.far_cost(n, Homeward.planet_index("anvil"))["cubes"]` for n = 0 through 17. [HubPurpose.wake](../../planet/sites/hub_purpose.gd#L418) spends the current far-wake price. The sum is **107,792,333,360,600** Ingots. The Pour alone, n = 17, costs **78,000,000,000,000** plus 340 Parts. Test and developer free wakes bypass that spend.
2. In [the existing test fixture](../../tests/test_goal_hands.gd#L61) call `_land("anvil")`. Leave the seven `JOBS` counters unmet and IDs unpaid. Set `GameState.stats["cubes_earned_total"] = BigNum.from_float(78000000000000.0).serialize()`. Even this one wake gives a conservative income case. [Spending](../../autoload/GameState.gd#L167) does not reduce the earned counter.
3. For each ID read `var i := _job(id)`. Check `_goals.value_of(i) < _goals.target_of(i)`, then `_goals.is_done(i)` and the stored `goals_done` list separately. [Goals._too_late](../../story/goals.gd#L128) and `_pays_nothing` treat the first six as done but unpaid. The seventh is still pending. The existing test at 1.8 quadrillion checks the counters of all seven and visibility of only the photo.
4. For an independent queue check, [the late-bales fixture](../../tests/test_goals_late_bales.gd) expects `anvil_g_pct25` first at high earnings and `anvil_g_pct50` with the 25% and 35% IDs paid. That helper uses `Goals.current()` without a live survey. The live card also folds reached percentages.

| Row and ID after `anvil_g_` | Intended action | Listed Ingots | `pay_least` | Nominal earned cutoff |
|---|---|---:|---:|---:|
| 25 · `cool` | Play the radio | 1,500 | 150 | 150 million |
| 27 · `bots500` | Scoopie Mk II | 30,000 | 3,000 | 3 billion |
| 28 · `hex200` | Place a decoration | 40,000 | 4,000 | 4 billion |
| 29 · `earn1m` | Fit a part | 60,000 | 6,000 | 6 billion |
| 31 · `crew20` | Haul Bug Mk II | 40,000 | 4,000 | 4 billion |
| 32 · `hex300` | Reach six charm | 60,000 | 6,000 | 6 billion |
| 37 · `hex400` | Photograph an animal | 80,000 | 8,000 | Exempt via `trail` |

The filter compares **listed** positive money to `earned × 0.00001`, skipping unmet, unprotected jobs below it. At 78 trillion that is **780 million**. Extra Parts do not rescue rows 28 and 32. Rows with only Parts, a `trail` key or type `planet_pct` are exempt. An action achieved anyway can still fold and pay. [The lead's payment limit](../../story/goals.gd#L326) applies separately at payout. It limits the award using 10% of earnings and the `pay_least` floor. At these earnings the listed award already fits. Raising the floor alone would leave visibility unchanged.

**Proposed separate change for the lead.** Preserve the six intended action rows explicitly in the visibility check, for example by reading a boolean on just those rows in `_pays_nothing`. Keep the existing pay calculation, Parts, counters, save IDs and earned-action folding. A broad exemption for every `pay_least` row would bring back the old production jobs too, including 200 bales. Keep `trail` for genuine targets. It also controls guidance. Test high earnings with each of the seven actions unmet, then earned and reloaded. Keep the late-bales 25/50 expectations with the action IDs already paid, and test the newly visible sequence on a fresh list. Retain the [90% retirement rule](../../story/goals.gd#L128) for unmet bale sales. With all six outstanding, the longest cleaning run in the first 50% falls from 30 to **15 points**.

## What else can be open?

Figures in pairs count sites or items on the required path, then across the whole planet. These are finite opportunities before prior completions, placement, weather and affordability checks. The optional line can be blank in any band.

| Planet | Extra bases | Favours | Other people's keepsakes | Evenings | Race courses | Home projects available to start, before cost |
|---|---:|---:|---:|---:|---:|---|
| Ochre | 0 | 6 / 6 | 13 / 13 | 4 / 4 | 2 | Two at 200 million Glass each. Long Slide needs Night Sun stage 3. |
| Tidewell | 0 | 8 / 8 | 17 / 17 | 4 / 4 | 3 | Three, cheapest 4 billion Salt. |
| Rime | 5 | 4 / 6 | 8 / 13 | 2 / 4 | 2 | Two unstarted at 20 million Ice each. The story already needs Ice Run stage 1. |
| Anvil | 1 | 5 / 6 | 16 / 17 | 4 / 4 | 2 | Three, cheapest 30 trillion Ingots. |

- [The card](../../ui/objective_card.gd#L995) can add [one optional line](../../story/asides.gd#L101) on a plain survey. It checks the current awake base for a ready evening, placed unfinished favour, revealed find or disc, and checks ready unwon races. It can fall back to a race elsewhere. A radio strip, substep, flight direction, busy pilot or occupied activity can suppress it. At a quiet yard with nothing left in sight and no eligible unwon race, the count is **zero**, even when a repair is waiting at another yard. [Favours in progress](../../ui/favour_guide.gd) lists only begun, unfinished notes.
- Favour sites by **site number** are [Ochre](../../planet/planets/ochre/favours/favour_rules.gd) 2–7, [Tidewell](../../planet/planets/tidewell/fun_favours.json) 1, 2, 3, 6, 7, 8, 9, 11, [Rime](../../planet/planets/rime/fun/favours.json) 1, 3, 6, 9, 10, 14 and [Anvil](../../planet/planets/anvil/fun/favour_rules.gd) 4, 6, 8, 9, 11, 14. They need an awake site and a place to stand. Ochre can offer them before the story ends. Tidewell needs the harbour answered. Rime and Anvil require the last story step. Anvil also checks the home light.
- Each planet's `evenings.json` has four towns at [50% of that town](../../story/town_evenings.gd#L96). [Finds](../../story/treasures.gd#L385) need their own hex clean. The [race boards](../../planet/races/races.gd#L218) need clear courses and awake sites for foot or sled, the sled where applicable, or Tidewell's delivered mail and boat. Grand Regatta follows Stone Arch Run. Ochre also has [Beetle Bop](../../data/yard_games.json) at Bench Cut. Later-world asides do not list yard games or [home building projects](../../data/late_works.json). The latter open on [main wakes](../../systems/late/late_works.gd#L89), subject to prior stages.
- The [survey marker](../../story/survey_route.gd#L258) may say where to fly for more trash. A [listed side yard](../../planet/sites/hub_plan.gd#L334) can show its own steps on arrival. A [late radio line](../../story/late_radio.gd#L31) is commentary. The four routes contain 6, 6, 6 and 0 paired late thresholds in table order. None creates another paid action.

## Live ground, campaign credit and counters

[SiteManager](../../planet/sites/site_manager.gd#L676) counts eligible land in all base regions once, including sleeping ones under [the shared rule](../../data/hub.json). [Goals.planet_pct](../../story/goals.gd#L278) uses that live fraction with a floor at an already earned departure if building changed the count. [Homeward.store_current](../../systems/homeward.gd#L671) separately keeps the highest credited share, subject to a [tool limit](../../systems/homeward.gd#L486). A player can keep clearing ground and satisfy a local percentage goal beyond that limit. Campaign credit waits for the [missing tool](../../data/homeward.json) and an updated survey. For instance, 85% local Tidewell without the Cryo Beacon can mean just 75% credited. Mk VII requires all five fully credited, full fuel and power and the home yard. It can take priority over unfinished optional jobs.

Further checks draw on [planet-specific tallies](../../story/planet_steps.gd#L30), [research prerequisites](../../data/research.json), [robot prices](../../data/robots.json) and [tier costs](../../robots/fleet.gd#L236), [fleet totals](../../robots/sphere/sphere_fleet.gd#L250), [Garden Mode](../../systems/decor.gd#L124), [Locker fits](../../systems/robot_builder.gd#L270) and [photographs](../../fauna/fauna.gd#L3555). Applying [the Rime eligibility test](../../tests/test_rime_goals.gd#L306) to the shared and local fauna gives seven possible species on Rime and nine on Anvil. A matching region still needs suitable habitat. [Rime's lights](../../planet/planets/rime/fun/lights.gd#L113) also need clear enough weather and darkness. A task can therefore be next in the queue while the player waits for the right conditions.
