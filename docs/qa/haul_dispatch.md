# Haul Bug routes and receipts

Godot 4.7.2 on Linux, headless, 12 December 2026. All times below are
elapsed game seconds. A normal-speed input walk established the symptom.
Isolated movement tests then held the queue and the robot upgrades fixed.
Their timings are useful for comparing choices on the same map. They do
not predict the time a person takes to play the game.

## Garden Row

The first block on the normal-speed walk left nine player bales on
162061, 178–193 m from Garden Row (160941). The saved shoreline had a
12-step dry route. But the crew only noticed bales within 110 m of Lumi.
All nine remained in the same place 4,538 game seconds later, after the
sixth base and orbital flight. The local Haul Bug had spent another
231 seconds idle.

An isolated replay used those nine positions and values, the saved
shoreline, half-second movement steps and one Mk I of each role. The
Haul Bug joined the Scoopie 3.5 seconds later. Lumi stayed at the yard for
180 seconds and then left. Each run gave the hauler 750 seconds. These
are crew records without town walls or additional player presses. Each
Scoopie produced 24 bales. Earnings below are before display rounding at
the starting trade multiplier of 0.3125.

| Dispatch | First sale from Scoopie hire | Bales sold | Cubes earned |
|---|---:|---:|---:|
| Only near Lumi | 49.5 s | 23 | 39.22 |
| Immediately collect the distant pile | 149.5 s | 32 | 151.23 |
| Finish the first nearby handoff, then collect | 49.5 s | 32 | 151.23 |

The last rule keeps the first nearby delivery quick while Lumi is there.
The driver can start on the distant pile immediately if hired alone.
[Crew handoff tests](../../tests/test_crew_handoff.gd) cover leaving the
yard, Continue, another yard's driver, reserved bales, moving bales,
scales and blocked pickups after the camera leaves.

### When Lumi takes over

In a second test the driver set out for one of the nine bales. Lumi took
it five seconds later, with 178 m left to reach the pickup. A fresh bale
was ready at the Bay. Completing the obsolete route delayed the next sale
by 118.5 seconds and sent the driver 419.8 m. Releasing the job at pickup
reduced this to seven seconds and 19.6 m. Both runs credited the one new
bale for five cubes. Lumi kept the original. The tests also cover a
driver with a bale already on the fork.

## Fairground

The first local Haul Bug sale came 149 seconds after hiring on the earned
walk. In the intervening autosave the driver already held three bales
and had driven about 83 m away from the pad. A building at a hex centre
forced a 282.6 m path between two cells just 49.3 m apart. An open street
ran beside it.

A separate A/B run used Verdance seed 4471, the Fairground town and
machines, and a fresh Mk I hauler at cell 77699. Seven saved player bales
were on 77153. Three crew bales appeared on 77698 at 31, 62 and 89 seconds
if the run was still in progress. The three picked up before the autosave
had no saved pickup positions, so both runs omitted them. At 0.05 s per
movement step the first six-bale receipt took 278.15 s over 1,070.5 m
on the old route and 39.95 s over 140.8 m with the street check. Speed,
capacity and payout rules were held constant.

## Gantry Works

The mixed queue came from an earned save just after the repair. Nine player
bales were beside the working outpost at 61233, with three crew bales at
the yard. The driver kept leaving the outpost to fill its fork. It could
also choose that outpost while already beside the yard's own pad.

A local test restored this driver, cargo and queue, used the town geometry
and placed the outpost at the recorded site rounded to a metre. No new
production ran. With 0.1 s movement steps and a six-slot fork, the old
driver took 213.0 s to sell its first load and 219.6 s to sell all twelve.
The revised driver sold six at 13.9 s and another three at 18.2 s, then
sold the last three at the yard at 125.1 s. It travelled 480.2 m in
total, down from 850.3 m. With the station disabled the same queue took
522.6 s to clear at the yard alone.

With just the three yard bales available, the loaded leg took 101.8 s
to the wrong destination and 2.1 s to the local pad. With just the nine
outpost bales, both runs sold all nine at the outpost in 18.2 s.

## Stack Works

Separate saved queues from the earned run give a useful comparison for
buying a station. At 11% clean, the existing crew cleared 18 bales in
56.4 s at its yard. Placing a working station at 116355 in the fixture
cut that to 25.3 s. At 14% clean, 21 bales took 95.7 s with the yard alone
and 58.1 s with the same station. Fifteen went to the yard and six to the
station. Trying 27398 instead saved no time in either test. The actual
run had no station at these sites.

## First dispatch after Continue

A copy of the earned six-base Stack Works save had 14 workers and
175 queued bales. A headless logic replay loaded the saved water mask,
rebuilt the two ramps and ran three alternating pairs with and without
the incremental road search. The advice tick visited 1,630 land cells
instead of 19,827. On the test host its median main-thread CPU time
fell from 33.4 ms to 3.8 ms. The first pass over saved work regions fell
from 39.8 ms to 26.1 ms. These measurements exclude rendering and
scene construction. Wall time varied with other processes.

The nearest pickups can now reuse a partially surveyed road network.
A true island still requires the complete search. The same workers chose
the same first jobs. The connected cells used to credit work while away,
including their order, and all six complete road maps matched. Closing
and reopening the bridge invalidated the previous home map.

## Picking up a bale in a busy yard

A second replay used the same 175 saved bales and the position of a
crew bale on Bellford cell 152694. Five were within pickup range. The
first 60 records in view put the closest physical bale 68.76 m away.
Keeping the previous view from cell 152860 put it 74.08 m away.

Both cases now let Lumi pick up any of the five. Moving between the
two cells replaced five of 60 bodies. Another 100 updates with Lumi
stationary replaced none. Pressing E left one bale on Lumi's stack and
174 in the crew's records, with no sale. The extra proximity check
raised main-thread time from 0.16 to about 0.3 ms per update in this
fixture. The checks run every 0.3 seconds.

## Bellford delivery routes after Stack Works

The earned run on Verdance seed 4471 used the flipped river and the
repaired bridge. At 93.6 game minutes, 163 of 175 queued bales belonged
to Bellford. At 134.4 minutes on the return from Ochre, 124 remained.
The two cleaners pressed 182 more bales in between. The two drivers
delivered 221 and arrived back with empty forks. Neither logged a stall.
Twenty-five remaining bales lay beyond the usual 346 m range but within
the area served by the repaired bridge. `--bale-watch` now checks these
jobs against the same reach rules as the drivers and counts actual cargo.

Two isolated replays held the starting bales and upgrades fixed. Both
used the saved water mask, both ramps and the town's 1,992 collision
circles. With only the yard open, the hex search sent a full truck
round the southern fringe to avoid buildings at block centres. The
new route checks a street between the blocks, keeping the original
route wherever walls or water cut across the lane.

| Starting queue and crew | Previous route | Street check | Street and bridge station | All three stations |
| --- | ---: | ---: | ---: | ---: |
| 163 bales at Stack Works, two Mk II drivers working offscreen | 2,216.5 s | 1,515.0 s | 1,150.0 s | 1,038.5 s |
| 124 bales on return, two Mk III drivers with Lumi at the yard | 1,058.7 s | 881.2 s | 769.0 s | 603.2 s |

These are times to sell the existing Bellford queue with no new bales.
The offscreen replay stepped by 0.5 s and the return by 0.1 s, using
visible drivers near Lumi. On return the last of 38 hand-pressed bales
sold at 352.7 s, down from 500.1 s. Both drivers then set off together,
so the longest interval between receipts grew from 167.2 to 199.8 s.
Opening all stations cut that interval to 110.5 s.

The actual saves had no Bellford stations. The station trials assumed
the site had been cleared and repaired. The first repair costs 450 cubes
and 26 Parts. The station by the bridge (152665) took 48 return bales.
With all three open the north station (100362) took the other 76.
The western station (6305) was too far from these piles to help.

With both Mk II cleaners also working in the offscreen replay, the first
20 game minutes yielded 91 deliveries on the old route, 112 with the
street check, and 161 with the street and the bridge station. Adding a
third Mk II driver in the fixture brought the yard-only team to 154 and
the team with the bridge station to 182. Crew tiers stayed fixed. With
cleaners working, the exact totals depend on where new bales land.

## Checking the Bot Bay against the drivers

The paid Stack Works and Orbit checkpoints had Speed I and Bales
carried I. Their Bot Bays both quoted 4.44 → 4.91 m/s for Speed II
and 7 → 8 bales for the wider fork. Both crews already drove at the
6 m/s road limit. The extra motor power increased their carrying
capacity instead.

We loaded the saved research, model and upgrade levels in isolation.
For each option we compared the Bot Bay with the driver's speed and
whole fork slots, resetting to the same starting levels each time.
All figures below are **bales per trip for one Haul Bug**. Road speed
stayed at 6 m/s in every trial.

| Checkpoint | Current | Speed II for 160 cubes | Wider fork for 500 cubes | Next model |
| --- | ---: | ---: | ---: | ---: |
| Stack Works, seven Mk II drivers | 7 | 8 | 8 | 12 |
| Orbit, eight Mk III drivers | 12 | 13 | 14 | 20 |

The Bay now shows those two figures and counts only reachable,
unclaimed bales at this base. With a driver already here, a large
queue and no room or budget for another hire, it can select an
affordable upgrade that improves the trip. It preserves a funded
drive and the mission's selected row. The player confirms the purchase.
The [crew handoff tests](../../tests/test_crew_handoff.gd) cover
one bale, separate yards, a full crew and purchases with Enter,
controller A and the mouse.

## A distant queue while Lumi works at Stack Works

In the earned #218 replay, the 8% checkpoint had 15 robots and 168
uncollected bales. Landing Yard held 135 of them (111 from cleaners,
24 from Lumi), Stack Works held 28 and the other four bases shared five.
After the paid Mk III and sixteenth hire at Stack Works, the queue there
fell to two by 9%. Landing Yard still held 110. Crew counts alone made
it look as though the wrong base needed another driver.

We replayed the 9% save with the saved water, bridge, Landing Yard streets
and all six crews. After dispatch, one home bale was claimed, leaving
109 for pickup. Command and the rocket list now show that queue. At the
staffed Stack Works Bot Bay the suggested Speed III costs 256 cubes,
leaves the full Mk V budget and upgrades all eight drivers on Verdance.
Both available upgrades add two whole slots per driver at the road limit.
Earlier at 8%, the same Bay still suggests a local driver.

Each trial restored the same save and ran ten game minutes of crew
movement in half-second steps. The test paid through the Bay action.
No further manual presses, player pickups or purchases entered the
comparison. Figures cover **Landing Yard only**.

| Purchase | Slots per driver | Made | Delivered | Awaiting pickup | In transit | Gross cubes |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| None | 15 | 49 | 90 | 75 | 9 | 311,413 |
| Speed III for 256 cubes | 17 | 49 | 100 | 67 | 7 | 386,471 |
| Bales carried III for 1,000 cubes | 17 | 49 | 100 | 67 | 7 | 386,471 |

These are offscreen replay results. Individual routes, cargo values and
trips still underway affect the totals. At Stack Works, the same trials
delivered 65, 64 and 64 bales. The player can keep working locally or
use the rocket to hire at the busy yard. An explicit mission selection,
a local shortage or an unfunded drive takes priority over a distant offer.

## Watching the forks and the scale

The [worker load tests](../../tests/test_worker_load.gd) place a real
strapped bale 2.4 m ahead of a nearby Mk IV Haul Bug, inside its 2.5 m
pickup radius. Speed IV and two fork levels allow a 17-bale trip.
We measured the distance from the physical bale to its displayed
replacement after one frame at 60 Hz in the same compact yard.

| Pickup and load | Earlier display | Current display |
| --- | ---: | ---: |
| First bale, first frame | 1.549 m | 0.037 m |
| Ninth bale, first frame | 3.104 m | 0.026 m |
| Actual lifts across 17 pickups | 8 | 17 |
| Bale and strap pairs allocated | 36 | 8 |

The live bale keeps its colours and Perfect markings. At eight displayed
bales the top slot receives each further pickup. The fork count and saved
load still include every bale. A separate 720p check followed six visible
bales into the bin, with the truck free to leave immediately.

For the 17-bale sale, each bale was worth 3 before the test scale's
0.3125 multiplier. Both runs paid 15.9375 on arrival. The movement into
the chute uses only the existing display meshes. Continuing during it
cannot trigger another payout. Reduced motion seats and releases the
load immediately. A conveyor still takes physical cubes and pays when
they reach its scale.

## Regression checks

Run from the imported project root.

```sh
godot --headless --path . -s addons/gut/gut_cmdln.gd \
  -gtest=res://tests/test_haul_street.gd,res://tests/test_haul_scale.gd,res://tests/test_haul_bridge_load.gd,res://tests/test_crew_scale.gd,res://tests/test_bellford_crew.gd,res://tests/test_bale_access.gd,res://tests/test_crew_handoff.gd,res://tests/test_worker_load.gd,res://tests/test_worker_detail.gd -gexit
```

The small fixtures check a dry bend and a matching lake, fallback across
a station change and Continue, local and outpost ledgers, a full and a
partial drop before leaving the station, and Bellford's cross-river turns.
Both visible and distant drivers use the street when the two ramps stay
in order. A rebuilt wall or water on the street rules it out.
They exercise the route and payment rules without requiring a campaign save.
