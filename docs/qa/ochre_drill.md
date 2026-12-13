# Earning the Deep Drill on Ochre

Use a copy of the paid campaign from [the first flight](first_orbit.md).
Both worlds remain playable. The tool belongs to the campaign once the
survey reaches 25% on Ochre. It raises Verdance’s limit from 68% to 80%.
Lumi can leave at any time. The survey awards the tool automatically.
No purchase or research queue is required to take it home.

## The first fifteen minutes

The following are **separate saves** on the same paid route. Times are
Ochre’s play clock. Some cleanup ran at 4×. See the
[ground checks](ochre_kit.md) for the actual walks and controls.

| Elapsed | Paid progress | Glass | Parts | Workers |
| --- | --- | ---: | ---: | ---: |
| 0m31 | Old Haul Depot, 0 of 5,499 | 4,000 | 5,837 | 4 |
| 5m17 | Optional Haul Bug at the Wheel, 9 clear | 6,334 | 6,437 | 5 |
| 10m37 | Wheel awake with no local hire, 21 clear | 11,056 | 6,889 | 4 |
| 11m20 | Spring Terraces landing on that route, 25 clear | 12,036 | 6,895 | 4 |
| 19m47 | Spring survey, 63 clear | 20,664 | 7,346 | 4 |
| 28m46 | Wind Pump paid, 125 clear | 29,505 | 8,019 | 4 |

The starter crew stays at the depot. Clear three blocks, then fly to
the Fallen Wheel and clear six there. A workbench and the wheel cost
750 Glass and 30 Parts together. At the wheel, press bales near the
marked block. Once enough are waiting, Juno can suggest a local Bot Bay
and Haul Bug. This costs 990 Glass and 68 Parts with just the four
starting workers. The full wheel and bench bill stays in reserve.
On the branch without the hire, 55 loose bales remained at the Wheel.
A yard’s own maintenance crews clean counted blocks while Lumi is at
another site on Ochre. They do not collect these bales.

## The two largest repairs

Start from the paid Wind Pump. Each new stop requires six local blocks,
a 150 Glass workbench and a separate repair. Prices below include the
bench. The gift arrives **after** payment.

| Destination | Glass | Parts | Gift |
| --- | ---: | ---: | --- |
| Mirror Field | 38,150 | 82 | 4,000 Glass |
| Truck Stop OH-7 | 200,150 | 60 | 300 Parts |

Each repair multiplies the previous sale rate by 3.5. The trade factor
on a raw sale is `3.5 ^ awake_far_bases / 3.2`. For example, before
the mirrors it was 13.3984, after the mirrors 46.8945 and after OH-7
164.1309. The debug line showing ×150 is relative to the starting
scale. A roughly 970 Glass hand sale at the pump is therefore worth
about 3,395 at the mirrors with the same load and equipment.

Robot-pressed bales use `units × 0.75 × efficiency` before trade.
Lumi’s own bales keep their grade and materials when adopted. A Haul Bug
delivering one uses the same sale factor as carrying it to the yard
scale by hand. Check `test_crew_handoff` for tracked deliveries.

A separate replay gave the four starting workers 5, 10 and 15 minutes
with no help. They cleared 6, 15 and 23 blocks respectively, leaving
4,207, 4,448 and 4,713 Glass. Their direct sales were 63, 121 and
182 Glass. The rest of the gain included first-clean income. The copy
resumed through the profile from the first return to Verdance, so the
shared wallet already held 5,876 Parts at the start of this check.

## What the player can change

Use three **separate copies** of the 125-block save. At the Wind Pump
this particular pilot had 55 loose bales nearby, in addition to the ones
at the Wheel and Spring. A local Haul Bug can collect these while Lumi is
on the next job. In a check that left Lumi at the pump, buying the local
Bay and Haul Bug for 990 Glass and 68 Parts led to these deliveries.

| Minutes after purchase | Local trips | Glass paid for the pile | Total Glass in wallet |
| ---: | ---: | ---: | ---: |
| 3 | 2 | 14,695 | 44,257 |
| 6 | 4 | 29,820 | 60,417 |
| 9 | 6 | 44,147 | 75,778 |
| 12 | 7 | 50,699 | 84,030 |

The last receipt agreed with the sum of the 55 raw values times the
scale’s 13.3984 factor. No balance was added on hiring. The depot crew
sold another 3,236 Glass in the same twelve minutes.

For the three routes below, add a Bot Bay, a Scoopie and a Haul Bug at
each new stop. Keep the original four at Old Haul Depot. Pay each bench
and repair as soon as its turn comes and funds allow, checking after
each block in the active routes.

| Route from Wind Pump | Time to repair mirrors | Time earning the truck bill after its bench | Time to repair truck | First sample with drill | Paid blocks at sample |
| --- | ---: | ---: | ---: | ---: | ---: |
| Sell one block per town and let the crews do the rest | 12m05 | 60m22 | 90m29 | 91m39 | 1,390 |
| Keep selling by hand through both repairs | 11m28 | 14m09 | 42m38 | 82m47 | 1,387 |
| Also hire at the pump and visit both optional towns | 11m28 | 9m30 | 37m59 | 77m04 | 1,387 |

The first route’s post-bench wallet went from 43,953 to 55,785, 68,211
and 79,843 Glass in three five-minute intervals. By the time OH-7 was
awake, 519 bales were still waiting across the planet. On the second
route Lumi’s hand sales earned 134,744 through OH-7. Over nine
minutes of funding the wallet rose from 143,613 to 161,608,
182,221 and 200,706 Glass in three-minute samples. The last block was
finished before payment. Both pilots returned to the depot after OH-7
and let crews finish the survey.

The third pilot flew on. Slag Dunes had 304,685 Glass available after
its bench. The wallet passed 610,000 at the 63-minute sample. The
Smelter Stack charged 610,000 Glass and 160 Parts and awarded 6,000 Glass.
At Sun-Glass Flats the survey reached 25% before the workbench and
2,500,000 Glass repair. Reading the saved profile and local slot
confirmed `deep_drill`, 13 workers, 1,387 of 5,499 and an unpaid Survey
Mast. The first two profiles also held the drill. The threshold is
1,375 full blocks. The displayed times are sampling points.

## How to check

These comparisons use a headless rules replay of the earned grid, saved
field, robot positions, real wallets and local jobs. They estimate the
choice between doing and delegating work. They do not measure controller
speed. The field came from seed 4471 at frequency 109. The replay restored
the crew, ran `SphereCrew.run_far` in one-second steps and ticked
`BaseKeepers` at most two seconds apart. Worker travel used the distant
simulation throughout. It omitted rendered obstacles and simulated no
income from a closed game. The local flights used the two flight legs,
spool, landing and fades, 9.6 seconds of work time. The live flight
includes boarding, scene preparation and disembarkation.

For each hand-worked block the probe chose reachable, unclaimed dirty
land in the town and applied the saved Lift check, individual bites,
chest and press rules. At each full load it advanced the scoop and press
time, a straight round trip to the hub centre at 5 m/s and three seconds
for the handoff. It passed the resulting bale to the depot’s sale path.
Steering, menus, combo timing and player mistakes are outside this
comparison. The controller observations in [the first job](ochre_kit.md)
remain the basis for actual travel times.

For a manual check, leave loose bales at Bench Cut. Juno should quote a
local hire only when there is a reachable pile worth at least twice the
purchase price, leaving the next bench and repair Parts covered. Try a
hand sale and then picking up another bale. The mark must go to the
scale when carrying it. At the truck, leave after buying the workbench
with the 10% survey done. Fly back to Mirror Field. The marker must point
to the free return flight, never the paid mirrors. On landing at the
truck, check the local money line and 200,000 Glass bill. With the money
on hand the marker moves from sale work to the truck.

At Slag Dunes before 25%, expand Goals to see the survey above this
town’s job. Leave and return before purchasing the bench. Check that
the survey takes over again on departure, after the wake or as soon
as the needed blocks are clear. Run `test_hub_plan` and
`test_glim_guide` for these cards, purchase thresholds and hauler cues.
The fuel in the parked truck is part of the story. The campaign meter
adds Ochre’s one fuel and three power on the 25% radio update.

## Taking the drill home

Use a fresh copy of the third route at Sun-Glass Flats. The return test
ran the full game headless at 1×. From the title, click Continue, press E
beside the ship and choose **Other planets**. Select Verdance with Left
or Right. Look for **Deep Drill lets you restore up to 80% here.**
Tidewell is already available on the same Mk V. Select **Launch** for
Verdance and let the flight play.

The 1,387/5,499 survey stayed on Ochre with the 13 workers, their local
upgrades, 1,226,264 Glass and 26.60 units in Lumi’s chest. The rocket
left pad 7. On Verdance it touched down at Landing Yard. The old home
wallet’s 5,437 Parts was superseded by the **same 13,137 Parts** present
on departure. The fractional carry was unchanged. All 16 home workers
kept their names, roles, yards and tiers. The eleven paid upgrade levels
and five local plans matched the original slot. The chest here held 13.00
units from the earlier visit.

The parked counter in this save contained 1,742 seconds from actual play.
The later detached work comparison above never advanced that counter.
The claim used 1,756 seconds by touchdown. The forecast and the restored
field agreed on 257 additional blocks, from 1,323 to 1,580 of 8,726.
These are the changes between the parked and landed Verdance slots.

| Source | Cubes |
| --- | ---: |
| Parked wallet | 8,324,088.03 |
| One parked crew claim | +31,885.46 |
| Live robot deliveries during the approach | +166,423.23 |
| First flight goal | +5,000 |
| Research notes, wildlife and garden | +77 |
| Wallet at touchdown | 8,527,473.72 |

The card offered **Clean Verdance to 19%** and marked block 152856
at home. All nine local destinations remained available. After 12 seconds,
pause, quit and click Continue. The saved survey was 1,586/8,726. The
marker moved to block 25169 and the 19% target stayed. The landing claim
remained number 1 with precisely the same income. The Bloom Core, which
measures plant and settlement progress separately, rose from 68% to 80%
and the pending 75% story scene played after Continue.

### Five minutes back at Landing Yard

For a repeatable comparison, advance distant workers in one-second
steps and town keepers every two seconds. Leave Lumi at the ship.
Use seed 4471. This measures production under the crew rules and omits
rendering, walking, hand sales and new planting. On the 16-worker
Continue above, the first five one-minute readings were 1,613, 1,643,
1,670, 1,703 and 1,732 clean blocks. The 19% job paid in the third
minute, once 1,658 were clean. Crew sales totalled 1,882,570 cubes.

For a separate late campaign comparison, make two copies of the
[ten-yard trial](verdance_reach.md#earned-return-from-07_orbit) at
+90 minutes. Each starts with 28 workers and 203 waiting bales. On
the second copy only, apply the earned 1,387/5,499 Ochre fraction via
`Homeward.store_current` on Ochre, then return. Leave the clock, wallet
and staff identical. This isolates the drill from time worked away.

| Minutes | Blocks clean in both copies | Restoration before drill | Restoration with drill |
| ---: | ---: | ---: | ---: |
| 0 | 6,570 | 68% | 75.29% |
| 1 | 6,615 | 68% | 75.81% |
| 2 | 6,667 | 68% | 76.40% |
| 3 | 6,715 | 68% | 76.95% |
| 4 | 6,759 | 68% | 77.46% |
| 5 | 6,800 | 68% | 77.93% |

The percentages here are rounded for comparison. Both teams cleared
230 blocks including 163 from town keepers, sold 323,003,492 cubes of
bales and had 218 bales waiting. The drill immediately credited the
land already clean. The new 76% job marked block 25321 beside Landing
Yard and paid 20,000 cubes and 50 Parts in the second minute. Its
threshold was 6,632 clean blocks. The higher lifetime earnings also
raised Lumi’s level 37 payout by 80 cubes, exactly 0.4% of the job.
The other copy still pointed to the drill on Ochre.

Check `test_story_arc` for the case where the old job finishes during
the trip. It pays once, then the next job appears on that same visit.
Continue one block short to confirm the 76% target holds. While the
job is active, M names the tool and its new limit under the planet
total. A named flight takes priority. The tool note clears on payment.
At 960×540, check all six rows and the Solar system button. With long
French or Spanish yard names the button used to start at y=557. It now
fits at y=441–481. The four successive tool notes fit in all seven
languages and the expanded test locale. At 853×480 the control hints
and survey panel also stayed clear of each other.

### Optional upgrades

On a copy of the 16-worker return, advance only the research timer.
Pay for Field Notebook, Wide Beam, Conveyor Belts and Auto-Baler in
order. The four projects cost 8,350 cubes and take 7m46 together.
With Chest Size 6, installing Auto Bale costs another 2,500 cubes.
Continue with Bigger Chest, Auto-Sort, Recycler, Haul Routes, Rocket
Cargo and Dune Charts. The whole sequence including Auto Bale costs
36,350 cubes and takes 27m46. These are optional purchases. The
drill is already working when Lumi lands.
