# Long stretches on the goal card, Ochre to Anvil

**Check Tidewell 75–90% first.** At the measured 0.44 percentage points per game minute, a full 15 points takes 34.1 minutes. At Tern Rocks the player could count terns while the crews work. A return at 85% leaves just 11.4 minutes, so check the actual time on the card before offering anything.

[The pacing sheet](../PACING.md#L81-L94) times openings and one late cleaning rate. It has no continuous record of time on each card. These are **candidates for a wait over 15 minutes**. No current run establishes that a particular card stayed up that long. This audit uses the routes at `31e8c85eb`.

## Where to look

- Six full Tidewell gaps clear 15 game minutes at the measured rate. The two five-point gaps only clear it under the sheet's first-player estimate.
- Six Anvil gaps and eight Rime gaps clear 15 game minutes in both models below. The first two Rime gaps sit on the boundary. The first Anvil gap and each single Ochre gap need the first-player estimate or slower progress.

### When one percentage follows another

A new number can leave the player doing the same job. These stretches exceed 15 game minutes if all points remain. Keep counting through a change of number, stopping for a different task, a tool limit or a flight. The first Ochre pair assumes the story already paid for B shift's camps.

| Planet | From | To | Game minutes | One local option |
|---|---:|---:|---:|---|
| Ochre | 30% | 35 → 40% | 21.4–22.0 | Bench Cut kites |
| Ochre | 45% | 50 → 55% | 21.4–22.0 | Truck Stop OH-7 film |
| Ochre | 55% | 60 → 65% | 21.4–22.0 | Mirror Field ball |
| Ochre | 65% | 70 → 75 → 80% | 32.1–33.0 | Patched Watering Can at Spring Terraces |
| Ochre | 80% | 85 → 90 → 95 → 100% | 42.9–44.0 | Marbles from the Pour at Slag Dunes |
| Tidewell | 60% | 70 → 75% | 34.1 | Shadow show at Old Ferry Dock |
| Tidewell | 75% | 90 → 100% | 56.8 | Far Rig telephone |
| Rime | 70% | 80 → 90% | 60–72 | Mess Hall night shift order |

### Existing stops by percentage

Minutes are **game / estimated first player** for all the points between marks. Start with the share already clean when the percentage actually appears. Numbers in parentheses are zero-based site IDs from each `planet.json`. Pick only an activity available at the player's current base. Each row gives one example. An eligible nearby example from another row on the same planet works too.

| Planet | From | To | Minutes ([PACING](../PACING.md#L92-L94)) | Optional offer at this site |
|---|---:|---:|---:|---|
| Ochre | 25% | 30% | 10.7–11.0 / 16.1–16.5 | Spring Terraces (2) · Foot race — Sandstorm Run |
| Ochre | 30% | 35% | 10.7–11.0 / 16.1–16.5 | Bench Cut (3) · Evening — fly your kite |
| Ochre | 35% | 40% | 10.7–11.0 / 16.1–16.5 | Mirror Field (4) · Find Mirror-Fried Egg |
| Ochre | 40% | 45% | 10.7–11.0 / 16.1–16.5 | Slag Dunes (6) · Evening — conduct the band |
| Ochre | 45% | 50% | 10.7–11.0 / 16.1–16.5 | Truck Stop OH-7 (5) · Evening — start the film |
| Ochre | 50% | 55% | 10.7–11.0 / 16.1–16.5 | Sun-Glass Flats (7) · Find Rain Gauge |
| Ochre | 55% | 60% | 10.7–11.0 / 16.1–16.5 | Old Haul Depot (0) · Find True Weight |
| Ochre | 60% | 65% | 10.7–11.0 / 16.1–16.5 | Mirror Field (4) · Evening — light up the ball |
| Ochre | 65% | 70% | 10.7–11.0 / 16.1–16.5 | Spring Terraces (2) · Find Patched Watering Can |
| Ochre | 70% | 75% | 10.7–11.0 / 16.1–16.5 | Bench Cut (3) · Find Peach Tin Windmill |
| Ochre | 75% | 80% | 10.7–11.0 / 16.1–16.5 | The Fallen Wheel (1) · Find Digger Driver's Cushion |
| Ochre | 80% | 85% | 10.7–11.0 / 16.1–16.5 | Truck Stop OH-7 (5) · Find Order Bell |
| Ochre | 85% | 90% | 10.7–11.0 / 16.1–16.5 | Slag Dunes (6) · Find Marbles from the Pour |
| Ochre | 90% | 95% | 10.7–11.0 / 16.1–16.5 | Bench Cut (3) · Find Shell from the Pit Wall |
| Ochre | 95% | 100% | 10.7–11.0 / 16.1–16.5 | Sun-Glass Flats (7) · Find Boat for a Glass Sea |
| Tidewell | 25% | 30% (`tw_pct30`) | 11.4 / 17.0 | North Quay (1) · Evening — wind up the crab |
| Tidewell | 30% | 40% (`tw_sea20`) | 22.7 / 34.1 | Pim's Hill (6) · Favour — tune the five bottles |
| Tidewell | 40% | 50% (`tw_sea50`) | 22.7 / 34.1 | The Ore Barge (3) · CD — Salt and Sails |
| Tidewell | 50% | 60% (`tw_g_pct60`) | 22.7 / 34.1 | Kelp Shallows (8) · Favour — walk the crab home |
| Tidewell | 60% | 70% (`tw_g_pct70`) | 22.7 / 34.1 | Old Ferry Dock (7) · Favour — make one shadow on the sail |
| Tidewell | 70% | 75% (`tw_sea75`) | 11.4 / 17.0 | Bell Moorings (5) · Evening — pull the cord (rope octopus) |
| Tidewell | 75% | 90% (`tw_g_pct90`) | 34.1 / 51.1 | Tern Rocks (9) · Favour — Three empty perches |
| Tidewell | 90% | 100% (`tw_sea100`) | 22.7 / 34.1 | Far Rig (11) · Favour — reassemble the phone |
| Rime | 10% | 15% | 15.0–18.0 / 22.5–27.0 | Lantern Lake (3) · Foot race — Frost Flags |
| Rime | 15% | 20% | 15.0–18.0 / 22.5–27.0 | Thaw Springs (1) · Favour — bring both ducklings to the tub |
| Rime | 20% | 30% | 30.0–36.0 / 45.0–54.0 | Melt Works (4) · Find Ice Tongs in Sleeves |
| Rime | 30% | 40% | 30.0–36.0 / 45.0–54.0 | Thaw Springs (1) · CD — Aurora Drift |
| Rime | 40% | 50% | 30.0–36.0 / 45.0–54.0 | Glasshouse Ridge (6) · Evening — slide the lamp (tin sunflower) |
| Rime | 50% | 60% | 30.0–36.0 / 45.0–54.0 | Weather Hut (14) · Favour — turn the arrows to match the flag |
| Rime | 60% | 70% | 30.0–36.0 / 45.0–54.0 | The Borehole (5) · Find The Last Drill Bit |
| Rime | 70% | 80% | 30.0–36.0 / 45.0–54.0 | Cold Store (9) · Favour — move the crates to stand 3 |
| Rime | 80% | 90% | 30.0–36.0 / 45.0–54.0 | Mess Hall (10) · Favour — pack the night shift's order |
| Rime | 90% | 100% | 30.0–36.0 / 45.0–54.0 | North Shaft (12) · Evening — raise the sun |
| Anvil | 20% | 25% | 14.2–14.6 / 21.3–21.9 | Coilworks (1) · Foot race — Double Shift |
| Anvil | 25% | 35% | 28.4–29.2 / 42.6–43.8 | Slagback Quarry (4) · Favour — weigh nine paving stones |
| Anvil | 35% | 50% | 42.6–43.8 / 63.9–65.6 | Tipple Junction (3) · CD — Ember Market |
| Anvil | 50% | 65% | 42.6–43.8 / 63.9–65.6 | Barge Cut (6) · Favour — order the model barges |
| Anvil | 65% | 80% | 42.6–43.8 / 63.9–65.6 | Tallstack (9) · Favour — set the supper bell for six |
| Anvil | 80% | 90% | 28.4–29.2 / 42.6–43.8 | Raincatch (11) · Favour — measure four litres for the kettle |
| Anvil | 90% | 100% | 28.4–29.2 / 42.6–43.8 | Twin Flues (14) · Favour — sweep both flues |

### What interrupts a stretch

Read `objectives` first, then `goals` in each [planet's](../../data/planets/) `route.json`. Use `target` for the percentage. For instance, `tw_sea20` means 40%. The other late goal IDs follow `ochre_pct_N`, `rime_pctN` and `anvil_g_pctN`, with N the target. Ochre's 20% and 25% goals are already covered by the story's 25% exit. Its six side jobs have matching story steps, including the camps between 35 and 40.

Only count time with percentage work on the card. [Objectives](../../story/objectives.gd#L410-L428) gives the first flight onward and [local wake-ups](../../story/objectives.gd#L461-L537) their own turns. [Survey routing](../../story/survey_route.gd#L291-L324) can change the title to the next stop. [Goals](../../story/goals.gd#L121-L151) can skip small jobs and [fold earned ones](../../story/goals.gd#L386-L407) into earlier payments. Crews can work during all of this.

- **Ochre** can still ask for Sand Sifter Mk II before 35%, Dune Charts before 45%, a CD before 50%, five decorations before 60%, a robot part before 70% and Dew Catchers before 85%.
- **Tidewell** puts the drive before 30%, the base upgrade and four keepsakes before 40%, six Dredgers before 50%, ten decorations before 60%, 25 robots before 70% and nine keepsakes before 90%.
- **Rime** has other jobs before every mark except 90%. They include waking every base before 80% and Heat Pumps before 100%.
- **Anvil** has other jobs before every mark. The home light follows 20% and can absorb part or all of the first five points. Four lost things, the Scrap Cutter upgrade, decor and animal photos can each break up the late run.

On a return, [the extra survey](../../story/goals.gd#L84-L117) adds at most 1.25 points when created. [The fallback land card](../../story/objectives.gd#L676-L700) asks for at most five points once local goals run out. Use the five-point estimates above if that fallback appears. Every normal route already ends at 100%.

Check [tool limits](../../systems/homeward.gd#L485-L502) separately. Above 75% Ochre needs the Tide Pump from Tidewell and Tidewell needs the Cryo Beacon from Rime. Above 80% on Rime or 90% on Ochre and Tidewell, check for Anvil's Heat Core. Each comes at 25% on its source planet ([tech](../../data/homeward.json), each planet's `homeward.json` under `needs_tech`). Leave a missing tool or a required trip in front. Count only progress that can actually be made.

### Story checks

No two of the 15 story percentage steps are adjacent. A step with more main bases ahead can also [offer a flight](../../story/planet_steps.gd#L249-L256). Earlier individual waits lack start times. If one lasts over 15 minutes, use only an already open foot race or visible find at a visited base. At Tidewell's Coral Reach (4), for example, check the Diving Mask.

| Planet | Story marks | Evidence in game minutes |
|---|---|---|
| Ochre | 1, 2, 3, 4, 25% | [23 Dec](../PACING.md#L87) gives 24.7% at 202 and 25% at 204, a two-minute tail. [25 Dec](../PACING.md#L59-L65) gives 25% at 188 and the flight at 190. The earlier 23-minute run of lamp roads was job time. |
| Tidewell | 2, 4, 6, 25% | [23 Dec](../PACING.md#L88) gives the opening at 248 including an old crane delay. [25 Dec](../PACING.md#L46-L48) gives 30% at 239, already past the story mark and at the first later one. |
| Rime | 1, 4, 9, 10% | [23 Dec](../PACING.md#L89) gives 9.6% at 178 and 10% at 181. [25 Dec](../PACING.md#L20-L33) records the old 11 minutes of 10% alone. The 168–183 interval after base 11 woke includes saving for the Ice Run and riding it. |
| Anvil | 5, 20% | [23 Dec](../PACING.md#L90) gives 20% at 212 before Engine Nine and The home light were added. Keep their 17 and 18 minutes separate. The [50% exit beat](../PACING.md#L241) is a different milestone. |

The [26 Dec starts from nothing](../PACING.md#L239) took 224 minutes on Tidewell and 175 on Rime to open the next planet. Those totals include every job. Avoid subtracting times from different runs.

### How to reproduce the estimates

Divide remaining percentage points by points per game minute. Multiply by [1.5](../PACING.md#L4) for the first-player guess. For example, at 0.44 a wait exceeds 15 game minutes only when **more than 6.6 points** remain. The first-player guess crosses 15 above 4.4 points. A time exactly at 15 falls outside the test.

- **Tidewell** uses [0.44 measured](../PACING.md#L94) with the final crew setting. The sheet has no completed run to 100% with these values.
- **Ochre** uses the older [crew notes](../../data/crew_pace.json), 25% at 204 and 74% at 273. Scale 49/69 by 0.16/0.25 for unseen crews or 0.23/0.35 for away crews.
- **Anvil** uses the same file's older 0.8 points per minute scaled by 0.11/0.25 or 0.15/0.35. The 21% pace already matches the later setting.
- **Rime** has the weakest estimate. Use the three-minute tail above solely as a scenario. Approximate its pace by the 10% endpoint of the interpolated curve. Scale 0.4/3 by 0.25/0.12 or 0.35/0.14 after the exit. A fresh ten-point run would test this assumption.

The pairs show two illustrative scenarios. Actual times can fall outside them. [Crew pacing](../../robots/sphere/sphere_crew.gd#L282-L325) leaves travel and robots in sight alone. Crew size, Lumi's work and time away all matter. As a check, scaling Tidewell's older 5.7 points in seven minutes by 0.11/0.25 gives 0.36, below its measured 0.44. Time the visible card before acting on a close call.

### When an offer is safe

Use [#524](https://github.com/LukeBesel/Greenfall/pull/524) as a Verdance precedent only. Keep the goal, reward and marker. Give radio, films, job instructions and active games priority. Stay quiet if the player has already done the activity or no local candidate is ready.

- **Foot races** need an awake base, an open start and a clear course. Check for an unwon race in [the courses](../../data/races.json) and [race checks](../../planet/races/races.gd#L218-L267).
- **Finds and CDs** must be placed, revealed and unclaimed. Check the actual hex and [first CD flag](../../story/treasures.gd#L385-L404). The CD examples use the first eligible tracks with files and the first `cd_sites` slots in [treasures](../../data/treasures.json). Recheck [the site's current allocation](../../story/treasures.gd#L163-L188) before naming one.
- **Evenings** need half of the **local base** cleaned at least once (`party_at` in each `evenings.json`). Check [due and unfinished](../../story/town_evenings.gd#L96-L110) and [a party actually present](../../story/town_evenings.gd#L174-L200) in calm weather.
- **Favours** need the awake site's unfinished job in place. Check the [Tidewell board](../../planet/planets/tidewell/fun_favours.gd#L133-L152) after `tw_harbour_answered`, [Rime pennant](../../planet/planets/rime/fun/favours.gd#L34-L88) after the story or [Anvil bench](../../planet/planets/anvil/fun/favours.gd#L22-L72) after the story and `anvil_light_lit`.
