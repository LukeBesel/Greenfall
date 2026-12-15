# Verdance's last block

The [first flight](first_orbit.md) earns the ship emblem at 15% and six
restored main stations. The leaf and **Lights on the Wend** belong to the
return trip. The final counted block and all four later tools must be in
place. A crew forecast alone cannot earn them.

## Repeat the focused checks

Run from an imported project with Godot 4.7.2. On Linux, isolate the tests
from player profiles.

```sh
(
  set -eu
  work=$(mktemp -d)
  export XDG_DATA_HOME="$work/data" XDG_CONFIG_HOME="$work/config" XDG_CACHE_HOME="$work/cache"
  mkdir -p "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
  godot --headless --path . -s addons/gut/gut_cmdln.gd \
    -gtest=res://tests/test_homeward.gd,res://tests/test_one_planet_ending.gd,res://tests/test_remote_progress.gd,res://tests/test_story_arc.gd,res://tests/test_orbit_keepsakes.gd,res://tests/test_far_yard.gd \
    -gexit -glog=1
)
```

The Homeward tests leave a real crew one dirty block, raise the cap on
later worlds, apply one parked-work claim and verify the second and fifth
restoration milestones. An older profile with a 100% best and no letter
must still have a full live survey and every required tool. Recovery keeps
the existing relics and heirloom picks. A map, hop or flight can hold the
title, and a new flight can interrupt WREN before her turn.

## Check the trip for a missing tool

When Verdance reaches its 68% limit, select Ochre in the system map.
Look for **Earn Deep Drill at 25% on Ochre.** After landing, check the
same target on the local map and the unlocked Ochre memo in the Codex.
The Story Arc tests keep the depot at 100% while the planet has 1,374 of
5,499 counted blocks. The next block earns the drill, retires the hint
and raises Verdance's limit to 80%. Dune Charts still needs Rocket Cargo
and the research fee. An older save already at 100% keeps that credit
without asking for another cleanup or granting a free drill.

## Paid ten-yard survey and tool milestones

The [ten-yard simulation](verdance_reach.md#earned-return-from-07_orbit)
left all 8,726 counted blocks clean, the bridge repaired, 28 robots active
and 339 bales waiting. On a separate copy, Continue restored the 42 paid
goals and the 68% limit. The next optional job was **Find a memory shard**.
The card now points to the rocket and the next tool while that limit holds.
Visiting an unfinished yard still brings up its local work.

To reproduce the boundary check, use a copy of that save with a test
profile. For each source world in flight order, call
`Homeward.store_current` there at 0.24999 and again at 0.25. The first
sample must leave its tool locked. The second must award it. Return to
the saved Verdance globe and record its real survey each time. This
stages the four remote readings and measures neither remote work nor
flight time.

| Tool earned | Verdance credit | Card at the rocket |
| --- | ---: | --- |
| None | 68% | Deep Drill on Ochre |
| Deep Drill | 80% | Tide Pump on Tidewell |
| Tide Pump | 90% | Build Mk VI under Other planets → Rime, then earn the Cryo Beacon |
| Cryo Beacon | 90% | Heat Core on Anvil |
| Heat Core | 100% | The optional shard job can resume |

On a capped Verdance survey the objective card keeps the destination
visible after the first eight seconds. The Mk VI purchase uses the same
cube and gear chips as other purchases. With one Part missing, check that
the card still gives the rocket route. It must not suggest digging through
a cleared yard. Once both balances cover the drive the prices fold away.
Buying it leaves the destination in place for the tool trip. This sequence
is covered in the Story Arc suite.

The isolated replay passed 72 assertions. Mk VI cost 1,200,000 cubes
and 500 Parts on Verdance. Continue kept 9,822,293,437.89 cubes, 48,693
Parts, all four tools and one pending restoration title. No further
land, water, garden, shard or research task was needed for that title.

The Story Arc tests also accept a survey at 5,933/8,726 blocks, leave
for Tidewell and unlock Mk VI. Block 5,934 earns the original 68% job's
20,000 cubes and 50 Parts. The same reward is due once if the crew
finishes during a longer absence and all five planets are already
restored when Lumi returns. A fresh visit with no outstanding job in
these late states pays nothing.

## Purchases on the route

Mk III supplies every base on each of the five planets. The optional
Mk IV hull shows landing gear and pods earlier. Mk V already includes
both, so its owner can still buy any missing supply upgrades through
Mk III. The [rocket checks](../../tests/test_rocket_tiers.gd) exercise
both purchase controls and repeat a click on an outdated quote.

At Tidewell's first yard, clean three hexes and sell three bales. On a
fresh landing, the workbench sells the **Bot Bay** for 180 Salt and
35 Parts. Go to that machine to buy the **Dredger** for 1,100 Salt and
80 Parts. The five starter workers leave room for this water specialist.
The [arrival checks](../../tests/test_away_objectives.gd) also cover
returning to a yard the crew cleared in Lumi's absence. If the Bay still
requires a local clean, the card shows that step first. Building the Bay
leaves the robot job open until a Dredger joins the crew.

## Tools and paid research

The four tools arrive automatically at their source worlds' survey
milestones. A pilot can leave the Research Desk idle and still finish
Verdance. [Research](../../systems/research.gd) charges the current
world's money when work starts or enters the queue. Cancelling before
completion refunds that fee.

The workbench and Codex show how many of the 39 listed projects the
current world knows. This includes starter plans. WREN's Haul Bug and
Skimmer plans sit outside the tree. The separate **Paid projects finished**
stat rises only when a project completes. It advances local project goals,
the Lab Coat achievement at 10 and Know-It-All at 30. Ten also meets the
project requirement for the Nova design, which still needs a Locker.
Each world keeps its own project count. Earned achievements travel.

| World | Free listed projects | Projects left to pay for |
| --- | ---: | ---: |
| Verdance after the Bot Bay and Garden Row gifts | 2 | 37 |
| Ochre | 15 | 24 |
| Tidewell | 15 | 24 |
| Rime | 20 | 19 |
| Anvil | 25 | 14 |

The [research test](../../tests/test_research.gd) uses a level-five
Verdance yard with both free plans. Skip the six optional studies and
projects that need later tools. Complete the other 30 in tier order.
The budget is 84,550 cubes. The listed durations total 92 minutes
before research speed bonuses. The test advances the research clock
and checks the actual fees, prerequisites and achievement threshold.
The other worlds' kits leave too few paid projects for that threshold.

### Potential uses for optional studies

Today these six studies add to the paid count and can meet the listed
prerequisites. Pump Works is separate and improves Skimmer speed and
scoop rate. The ideas below would need design, tuning and playtesting.
Keep restoration and the trip home available without these studies.

| Study | Current follow-up | Possible future use |
| --- | --- | --- |
| Dune Charts | Ark Beacon | Mark a sheltered pickup route in dusty weather. |
| Thermal Lance | Heat Pumps | Reduce pickup time for frozen debris. |
| Heat Pumps | None | Slow cold buildup near a staffed base. |
| Dune Fences | Cold-Hardy Plants | Shelter a small planted area during sandstorms. |
| Cold-Hardy Plants | None | Help young plants on Rime survive a cold snap. |
| Ark Beacon | None | Let the crew report the last dirty block at a distant base. |

## Staged return at normal speed

The headless check used an isolated copy of earned checkpoint #07 after
its first round trip. The Mk V, 16 workers, tier 2 signal and 1,319 of
8,726 blocks came from play. A temporary probe staged the remaining land,
later-world milestones and 1,800 seconds of active play elsewhere. This
checks the handoff and Continue. It does not measure campaign duration.

1. On a copy, choose a dirty counted block within a remote cleaner's
   working range. Leave it at 0.25 and clear the other counted land with
   `SphereWork.write_cell`. In the same frame record the survey and call
   `Homeward.travel_to_planet(1, tree)`. Socket-52's block was 160997 at
   hub 160941. The departing slot saved 8,725 of 8,726. The best was
   capped at 68%.
2. On Ochre, stage the four 25% milestones through `Homeward.grant_techs`,
   complete Ochre with `Homeward.store_current` and add 1,800 seconds to
   Verdance with `RemoteProgress.add_away`. Save both the profile and
   current world. The forecast reached 100%. The earned best stayed at
   68% and Verdance still showed its ship.
3. Use **E → Other planets → Verdance → Launch** and let the approach
   finish. The crew claimed 1,813 seconds of work, clearing 59 cells
   overall and the last counted block. The landing card showed 100% clean.
   The 75% core film finished before the single **Verdance · 100% restored**
   title. The Codex held the letter and the map heading changed to a leaf.
4. Once the leaf has opened, while the title is still up, choose
   **Esc → Quit → Continue**. Before Quit the profile held both the
   shown title and the pending WREN line.
   After Continue, WREN spoke once with the loader closed. The pending
   marker cleared on disk. The title stayed dismissed.

All 49 checks passed with no engine errors or warnings. Continue retained
8,726 of 8,726, one letter, one relic and one heirloom pick, the two-world
achievement, claim ID 1 and the same 7,314.1348896 cubes of parked income.
At each checkpoint the probe read `VerdanceEmblem.restored` on the live
system map's `_planet_heading(0)`. The ship and leaf occupied the same
124 × 24 slot, and the leaf persisted after Continue.

### Interrupting the first fade

The 100% survey immediately earns **Lights on the Wend**. Keep the ship
from the first flight on the map until the title is visible and the leaf
has opened, 1.25 seconds into the animation. Previously, opening the map
on the first transparent frame left the title marked as seen. A departure
and Continue skipped the title and showed the leaf without its reveal.

The Homeward regression exercises an immediate map opening followed by
another takeoff. Its last two clean blocks have already reached planted
and growing states. The tool arrives on Anvil. After a return to Verdance,
the two-world achievement and the letter are earned even when the title
is interrupted. Continue on Anvil still shows the ship. Returning to
Verdance with reduced motion displays the title and the finished leaf.
Both Codex records remain available, each once. The single relic and
heirloom pick still belong to Anvil.

Repeat steps 1–3 above on a new copy of #07. Press **M** as the
restoration title starts to appear. Keep the map open for at least
1.5 seconds. Close it with **M** and immediately choose **Esc → Quit**.
Then use Continue twice, quitting the second time after the leaf opens
and before WREN speaks.

| Checkpoint | Visible result | Saved result |
| --- | --- | --- |
| First fade interrupted at 5.4% opacity | M opens, ship remains on the system map | Letter earned, title and WREN still to come |
| First Continue | The queued 75% Bloom Core scene finishes. The title returns at full opacity with the leaf open at 1.28 s. | Title seen, WREN pending |
| Second Continue | WREN speaks once with the loader closed. The title stays dismissed. | Leaf retained, voice delivered, both letters present once |

This headless 1× replay passed 66 checks with no engine errors or
warnings. All 8,726 surveyed cells were clean at landing and at both
restarts. The claim ID stayed at 1 and income stayed at 7,314.1348896
cubes. The achievement, relic and heirloom totals matched the first
run. Checksums of all six source save and backup files were unchanged.

## From first orbit to the last light

The earned 1× `07_Orbit` walk crossed 15% at 1,309 of 8,726 surveyed
blocks. All six main stations were awake. At 134.0 active minutes the
home meters showed 2/10 fuel and 2/10 power. The pilot bought Mk V for
1,200,000 cubes and 300 Parts at 134.4 minutes. The first landing on
Ochre and the immediate return kept one **First orbit** record. The
Story Arc tests check WREN's crew handoff, the two meter values and the
single reason to visit Ochre. The walk log records the meters and travel.

The [fresh departure simulation](../../tests/test_verdance_departure.gd)
uses a separate 8,680-block map and starts its clock at the first hire.
With Lumi helping after Stack Works, the crew could afford Mk V at 15%
after 162.4 minutes. Leaving the last stretch to the robots reached 15%
at 163.5 minutes and funded Mk V at 167.5. Both runs checked the actual
debit and the unlocked Ochre flight.

The final survey checks in [test_homeward.gd](../../tests/test_homeward.gd)
stage four completed worlds, all four tools and a fifth world at 99.99%.
These checks use the real survey credit, leaf animation, radio queue,
drive purchase and seed bed. They do not measure the hours to finish
all five worlds.

* Finish Verdance last. Let the leaf open and buy Mk VII at Landing Yard.
  Before the fix, WREN praised the planet and nine seconds after the
  reveal asked Lumi to build the rocket he had just finished. The card
  already said **Plant the last seed**. Listen now for a single line.
  “I left one light on for you, Lumi. You lit up five whole worlds.”
* Finish Anvil last with the map open. The letter takes the first turn.
  Continue, restore the radio and interrupt the queued line with a flight.
  WREN gets one turn after landing. The card directs Lumi to Landing Yard.
  A further Continue keeps the Codex entry and pick count without a replay.
  A previously finished profile has no pending line.
* Plant while that report is waiting. WREN's invitation to come home
  takes its place. The active task becomes **Launch home**. The full
  Homecoming film checks each planet's credited survey, just like Mk VII.
  A rounded system average with a block left cannot earn that version.
