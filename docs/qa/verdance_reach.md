# Verdance crew coverage after departure

## Back to the crane after a supply trip

History: since 23 December 2026 the wreck cannot fly before the repair, and
`--walk-opening-gantry-supply` is gone.

The Windpump save came from the [second driver route](verdance_opening.md#a-second-driver-on-the-return-crossing).
Launch with `--walk-opening-gantry` on a copy of that save. The pilot
paid 2,000 cubes and 100 Parts for the rocket. The first climb failed
and left a bent frame on the pad at Gantry Works. The direct route
reached the crane at 67.1 game minutes.

On another copy, add `--walk-opening-gantry-supply=out`. Fly the
damaged ship back to Garden Row before fixing the crane. Restart
with `--walk-opening-gantry-supply=back` and Continue. At 60.6 minutes
the card said **Back to Gantry Works**. Return boarded the ship for
that town. The flight hid the HUD, returned control on landing and
saved the new pad with the frame still bent. The crash happened once.

The pilot cleared a first block, opened both machines and hired a
Scoopie and Haul Bug. Within 32 game seconds the driver sold a load
for 344.24 cubes. The outpost cost 450 cubes and 26 Parts. The
crane cost 2,400 cubes and 42 Parts. The plates went on at 68.2
minutes with eight workers and 14 local sales. The next job was
**Boost the signal tower**.

The keyboard runs used headless Godot 4.7.2 on Linux at 4×, with a
1440 × 900 viewport and 520 ms scripted reactions. The return run
scored 44 Perfect presses out of 44. Both detour legs reported zero
guide faults. Quitting the test immediately after the landing save
interrupted the town’s walking checks. A verbose repeat waited for
Garden Row to finish checking the ground before quitting. Juno named
the return stop and the process exited cleanly. The landing save
check still runs the moment the pilot regains control.

The keyboard log still showed 1 / 2 restored towns beside the repair.
The updated card replaces that count with the distance to the rocket.
Check the last few metres at normal speed. The distance should give
way to the boarding prompt and the flight list should select the
unfinished repair. Up should reach Landing Yard in one press.

A simulated controller confirmed the same trip from the same detour
save in a separate process. The card showed **Rocket** inside boarding
range and Confirm chose Gantry Works. The local driver's first sale was
356.72 cubes after 37 seconds. The plates went on at 68.0 minutes.

A separate sale test primes the Garden Row price, pays the crane
and delivers a second load in the same frame. A 32-unit load pays
35 cubes before the repair and 122.5 after it. The crew ledger and
wallet both have to use the new rate immediately.

## Finding the builder after Continue

Copy the repaired Gantry save and use `--walk-opening-route=4` with
`--walk-opening-fabricator --walk-opening-builder-invite`. In the
4× keyboard run, WREN explained the tower first. At 68.4 game
minutes Juno asked “Want a bot that builds bots? Look in Build →
Machines.” The signal tower remained the objective. The table cost
5,000 cubes and 200 Parts. Opening the Bot Bay selected the stopped
builder. At 68.6 minutes the pilot started the default two-cleaner,
one-driver mix with protected savings.

When the Signal Mast woke at 74.7 minutes, the saved roster had
13 workers. The first automatic Scoopie, Ratchet-8, had cleared a
Gantry block and pressed eight bales. Fuse-11 had hauled six loads
at Landing Yard. Grommet-12 had just arrived at Garden Row. The
fourth order was a Scoopie at 8.56% with 150 cubes and 30 Parts
already paid. The two manual hires at Signal Heights made 14 sales.

A separate process continued with `--walk-opening-route=5` and
`--walk-opening-fabricator`. The same Scoopie was 8.6% built. The line
dispatched Pip-13 to Signal Heights before charging for another order.
By the time Lumi earned the fuel cell at Fairground, Pip had pressed ten
bales and cleared two blocks at Signal Heights. The Big Wheel cost
38,000 cubes and 82 Parts. The save at 82.2 game minutes had 18 workers,
six built automatically. The next Scoopie was 82.67% complete. Both legs
had zero automated guidance faults. The guide audit missed a momentary
instruction to head home while Gantry’s local workbench was loading.

After the fix, a simulated controller resumed the repaired ship at
Gantry. The tower stayed on the card with no detour to Landing Yard.
The workbench marker was 0.0 m from the local machine. The guide
offered the optional builder at 68.3 minutes. Confirm highlighted
Start without spending. The second press started production. The
[regression](../../tests/test_hub_plan.gd) also checks that a town
with no paid bench still offers a flight home.

For a first playtest, linger at the workbench after the crane. Try
buying the table before Juno speaks and verify the next reminder points
to the Bot Bay. Try returning with one Part missing from the protected
budget. The optional tip should wait. A manual purchase stays available
as soon as the table alone is affordable.

### Finding the plans with little money

After repairing the frame, open **Bot Bay → Fabricator** before buying the machine. Leave the first hiring row as the default. The plans should show **Workbench → Upgrades → Base**, a separate table price, an example worker with build time, and the protected balance. At 4,999 cubes and 200 Parts the machine needs one more cube. Give it that last cube. The shortage now describes the first order. It should change again when the order and reserve are covered. Confirm must leave the wallet alone and stay quiet. Buy the table at the workbench, then confirm the same Bay category now opens on the stopped line.

The [720p audit](../../tools/audit_fabricator.gd) with `--quote` checked the plans and the workbench in seven languages at 100%, 125% and 150% scale. All 21 layouts passed. The isolated OpenGL screenshots show the [standard panel](../progress/verdance_bay_plans.png) and [large text](../progress/verdance_bay_plans_large.png). This fixture stages a wallet with only the machine price and a drive still to buy. The reserve rises to 1,200,000 cubes in that case. At the larger scale the small arm icon leaves room for the full amounts.

### Following one priority order to the survey

Continue the 82.2-minute Fairground checkpoint with `--walk-opening-route=6 --walk-opening-fabricator`. In the scripted keyboard run, the prepaid Scoopie arrived as Tin-18. Lumi paid for Mk III and the fifth base level, flew to Stack Works, staffed the yard and paid 200,000 cubes and 60 Parts for the Tall Stack. By 92.7 minutes Tin had cleared six blocks and pressed 21 bales back at Fairground. There were 26 workers, including 12 automatic hires. The crew needed another 828 eligible blocks for departure.

On a copy of the Stack Works save, use `--walk-opening-drive=first --walk-opening-arms --walk-opening-priority --walk-opening-model-offers --walk-opening-fabricator` with the same 4× keyboard input and 520 ms response. The paid Scoopie finished before the priority order. **Build next** waited for the drive reserve and charged exactly 150 cubes and 30 Parts. Pip-29 went to Signal Heights. The next automatic order was a Haul Bug from the original mix. The drive was funded at 99.2 minutes. The Bot Bay opened on the offered arm upgrades at 9% and 11%. Each kept the 1,200,000 cubes and 300 Parts intact. The build interval went from 120 to 90 seconds at 103.1 minutes and to 60 seconds at 108.4.

At 116.8 minutes, 1,311 of 8,727 cells qualified. That leg included 14 new automatic orders and a 277.7-second wait while the reserve held. The 27th automatic worker arrived on the walk to the rocket. Lumi paid for Mk V at 117.2 minutes, visited Ochre for the first time and returned immediately. At 117.3 minutes the save had 1,333 qualifying cells and 43 workers. Their names, jobs, bases, slots, models and tiers matched at touchdown. The next prepaid Scoopie progressed from 33.33% at boarding to 41.11% once control returned. The line stayed on, and the reserve dropped back to 12,500 cubes and 300 Parts.

The automated guide audit reported zero faults. The run used earned saves from separate processes and answered all 217 press cues on the final leg perfectly. Compare against the [active-time estimate](../archive/PACING_2026-12-13.md#estimated-active-minutes-to-leave-verdance) with a new player. The replay predates the Bot Bay preview and the new hiring directions. Check the optional second Scoopie prompt while the beam is pointing toward a dirty block. The text should name the Bot Bay and the Bay should select that hire.

Continuing with `--walk-opening-drive=return`, the crews reached 1,397 eligible blocks with nine personal sales still recorded. Juno named Bus Depot and Confirm selected it. At touchdown the line had produced two more workers, bringing the fleet to 45. A matching cleanup marker was 14 m from Lumi. The ground checks finished and the new save recorded 1,434 of 8,689 eligible blocks at 119.3 game minutes.

A separate `--walk-opening-drive=yard` run continued from that Bus Depot landing. The first block took 62.8 game seconds. The Bay showed ten bales with no driver. After hiring the Haul Bug, the first sale occurred within 36 game seconds. By the time Lumi paid 610,000 cubes and 160 Parts to relight the Last Bus, the local crew had sold 12 loads. At 124.1 minutes the game saved the two workers, the repair and 1,698 qualifying cells. The next destination appeared and the guide audit reported zero faults.

### When a driver has already claimed the last bale

Continue that Bus Depot save with `--walk-opening-drive=next`. A trace of
the original assignment showed the lone Bus Depot driver taking its final
pickup. Fairground had 20 reachable unclaimed bales and three drivers.
The builder sent a second Haul Bug to Bus Depot anyway. In one run that
worker sold seven bales and spent 103.7 game seconds idle before the wake.

The builder now checks for uncovered pickups after balancing the crews.
A first partner and a backlog warning still come first. A prepaid driver
finishing on Continue can wait one distant crew update for the saved
drivers to claim their jobs. The [employment tests](../../tests/test_crew_employment.gd)
cover an idle driver, a claimed last bale, a third yard and reversed site
order. The [builder tests](../../tests/test_bot_fabricator.gd) cover a
resumed payment with and without the crew clock.

The 4× keyboard replay sent Gizmo-52 to Fairground. At 129.3 game minutes
the driver carried 12 bales with no idle time recorded. The load still
needed to reach the scale. Lake Light made its own first sale within 35
game seconds and had 12 local sales by the Lighthouse repair. The repair
cost 2,500,000 cubes and 230 Parts. The save held 2,031 of 8,659 eligible
blocks. These runs used scripted inputs, with 32 perfect presses on the
second run. They do not measure typical player income.

Check the card and beam on the frame the Lighthouse wakes. With nine
manual sales the earlier build could briefly ask for the tenth before
offering the next flight. The [story regression](../../tests/test_story_arc.gd)
checks for the flight immediately, with the manual goal still unpaid.

### Keeping the Fairground load through the next trip

Continue the Lighthouse save with `--walk-opening-drive=next`. In the 4×
keyboard run Gizmo-52 kept the 12 bales in transit. The next saved sample
had 12 hauled and empty forks. Fairground had credited 323,437.57 cubes,
matching the sale. At Crane Court the new local driver sold within 30 game
seconds. The Tower Crane wake cost 9,800,000 cubes and 320 Parts, with
16 local sales at 134.9 minutes. The card went directly to Tank Hill.

From that ground save the fleet earned Verdance Bloom during the hop.
The original run played the Cradle while the pod was airborne and failed
the landing control check. Repeat from `tower573` in the private kit. Check
that the log reports the hop and the saved pad before the Cradle answers.
Wait for control after the last line, then verify that Juno points to the
first cleanable block. The corrected run showed a fully visible marker
10 m from Lumi. Reward waves can accrue throughout the trip.

## The first survey on return

Continue the [keyboard round trip](../archive/PACING_2026-12-13.md#one-priority-order-by-primary-click)
with `--walk-opening-drive=return`, then use `yard` on a copy of that landing.
For each further flight use `next`. These were headless 4× runs with a
520 ms press response at 1440 × 900. Times below are game minutes.

Lumi had sold eight bales by hand. The crew brought the survey to 1,397
of 8,727 eligible blocks at 112.7 minutes. The card named Bus Depot.
Confirm selected it and the first marker pointed to a reachable block
14 m from Lumi when the arrival title cleared. Continue kept the local job.
The survey denominator changes as each new town rules out blocks under
buildings. Each save matched the map at the time of landing or repair.

| Repair | Minute | Local blocks | Time to first driver sale | Local sales by repair | Cubes and Parts paid |
|---|---:|---:|---:|---:|---:|
| Last Bus | 117.8 | 4 | 36 s | 12 | 610,000 and 160 |
| Lighthouse | 122.6 | 4 | 27 s | 10 | 2,500,000 and 230 |
| Tower Crane | 128.1 | 4 | 30 s | 12 | 9,800,000 and 320 |
| Hill Tank | 134.3 | 4 | 30 s | 13 | 39,000,000 and 440 |

The last leg landed with 64 workers, 43 built automatically, and a Haul
Bug at 78%. The Cradle answered during cleanup. After the repair all
ten towns were awake and both the map and the save showed 2,884 of
8,586 blocks. The next card asked for 35%. The guide reported no faults.

The first run hit 32 of 33 press cues. One appeared with only 507 ms
left when a message cleared. A countdown now has to be visible after
the HUD settles to continue on the next frame. Replaying from Crane
Court with the same 520 ms reaction hit all 34 cues. This is a scripted
timing check. On a laptop, try pressing C through the Cradle exchange
and check the first prompt after dialogue clears.

The [story tests](../../tests/test_story_arc.gd) also cover a different
route. Finish the starter jobs before the survey. A personal challenge
can stay on the card while Juno names an optional stop. Open the picker
within 25 seconds of the line and confirm the suggested flight. Wait
longer and the normal selection returns. A new mission or lost capacity
takes precedence. On a save with the starter sales job still open, visit
every extra town but leave one landmark unfinished. The flight back
should show that town’s actual repair progress and keep the manual sale
count intact.

### Keep a half-cleared block in view

At Tank Hill the 8× keyboard replay continued from 3,008 of 8,586 blocks.
After 5.1 game minutes the crews had cleared 435 more. The card changed
to 45% and the save matched the map. The Fabricator had built 55 of 78
workers and was 84% through a Haul Bug. Its reserve was still 12,500
cubes and 300 Parts.

At 34% after the return flight, start a block and point at its neighbor.
When the crew reaches 35% elsewhere, the card should move to 40% and
the outline should stay with the piece you started. Finish the block
and check that the next one lights up. At the 68% tool limit, follow
the new flight instruction. The [survey test](../../tests/test_last_verdance.gd)
stages 100 counted blocks to check all three transitions.

### When Verdance needs the drill

At 35%, the drill is optional. Open the rocket and confirm a local
flight. At 68% with no drill, press Return once. The planet map should
open with Ochre selected. No launch should start. Choose **Bases on this
planet** and confirm that the list selects a local flight again.

The [rocket tests](../../tests/test_rocket_picker_input.gd) stage these
two cards with nine local destinations on a 1280 × 720 screen at 125%.
Keyboard and controller checks include moving down from **Other planets**
to the first local row and back up before confirming.

Park at a distant base, walk far enough to unload it, then save and
Continue. Juno and the amber marker should point to the saved pad until
the town appears, then to the boarding point. With the town hidden,
the [staged test](../../tests/test_last_verdance.gd) used to send both
to the center of Verdance.

For the return, the [picker test](../../tests/test_rocket_picker_input.gd)
reloads a staged profile with 1,375 of 5,499 blocks clean on Ochre.
The Deep Drill is aboard and Tidewell is open. Choose **Other planets**,
move right from Ochre to Verdance, and confirm once to zoom. A second
confirmation should press **Launch** once. This checks the keyboard
and controller inputs up to the button press.

### Confirming the first flight

At the pad, a player following Juno could press Return and fly to a
local base while the card told them to choose Other planets. The earlier
walk clicked the right button directly. The new check failed on that
same earned Stack Works save before a local flight could start.

On a copy of the funded six-base save, add
`--walk-opening-confirm-flight` to `--walk-opening-drive=first` with
`--walk-opening-fabricator`. Start with the keyboard or controller.
Open the list beside the rocket. Each confirmation should do one thing.

1. Open Other planets with Ochre selected.
2. Zoom to Ochre without spending.
3. Fit Mk V for 1,200,000 cubes and 300 Parts.
4. Launch after the player has read the briefing.

The keyboard and controller walks at 4× each paid once and kept all 38
workers on immediate return. The saved survey matched the map at
1,344 of 8,727 blocks on keyboard and 1,341 on controller.
The return leg selected Other planets with the pointer. The
[flight tests](../../tests/test_rocket_picker_input.gd) also check the
local fallback and buying on Verdance after switching cards. An explicit
choice of **Bases on this planet** should always lead to the local list.

After the loading and yard obstacle changes, the 4× keyboard and
controller runs both returned at 1,338 of 8,727. Each started from
the same earned 1,314-block save. Neither paid a sale during the 43
ascent frames. All 38 workers kept their names, jobs, homes and tiers.
The prepaid Scoopie went from 77.11% at boarding to 84.44% at touchdown
and 84.89% on regaining control. Both saved counts matched the map
and Juno reported zero guide faults. These are scripted checkpoint
replays. Use a new profile for a first-time pacing test.

### Mac package round trip

The [eac1c823 playtest](https://github.com/LukeBesel/Greenfall/tree/f459abd779df3367282717df88f5daa9b1f6574d)
passed both CPU and resource signature checks. Its packaged data
passed the 4× controller trip above on a Linux release runtime,
including the first confirmation opening Other planets. The saved
survey matched the map at 1,338 of 8,727 on return. Check the full
app on a Mac for Finder launch, Metal rendering, keyboard focus and
trackpad controls.

The earlier universal Mac playtest 155b422c passed ZIP integrity, executable
permissions, both signed code page lists and all signed resources.
The [package check](../../tools/check_mac_playtest.py) rejected test
copies with a truncated second slice, a changed byte in either CPU’s
code, a changed Info.plist or an altered resource manifest.

A Linux release runtime loaded the exact bundled game data at 4× from
an earned 15% save. The player bought Mk V and returned immediately.
All 38 workers stayed with their bases. The same prepaid Scoopie went
from 75.78% at boarding to 83.56% when control returned. The save and
map agreed on 1,339 of 8,727 counted blocks. Check native launch,
Gatekeeper and input on real Apple hardware separately.

### The full crew at the tool limit

Continue the 40% save from the keyboard run above at 8×. The script
left Lumi at Tank Hill and checked the real crew every five game
seconds. At 150.9 game minutes the map showed 4,299 of 8,586 blocks
clean with 88 workers. The last ten slots filled by 160.9 minutes.
At 167.5 minutes the objective named the Deep Drill. The final save
had 5,840 counted blocks clean, 98 workers and 75 automatic hires.
The Fabricator reported no room and kept the 12,500 cube and 300 Part
reserve. The run logged zero guide faults.

Fairground and Garden Row were clear. Landing Yard had 662 counted
blocks left, with six jobs claimed. Tank Hill also had 662 left,
with seven claimed. Both still had work even with a full roster.
The survey stops here to check the tool requirement. The planet
still needs the drill for further restoration credit.

### Continue with eight sales

The first 8× replay of the Hill Tank landing briefly showed **Sell 10
bales** at eight before returning to **Clean Verdance to 35%**. The
crew crossed that mark while Lumi stood still. At 135.8 game minutes
the map and save agreed on 3,015 of 8,586 counted blocks. There were
73 workers, including 50 automatic hires, and a Scoopie was 84% built.
The target moved to 40%.

On the replay after the fix, the first logged card read **Clean
Verdance to 35%**. This run ended with 3,008 blocks, 73 workers and
the next Scoopie at 75%. The original and both replay saves each
had eight personal sales and no payment for the ten-sale goal.

On Continue, check the first visible frame before an objective update.
The saved survey should already be on the card. The eight hand sales
should remain available in Goals with no extra credit or lost progress.

## A useful first hire

On a fresh inland Bay, unlock the Skimmer while the first cleaner and
driver cost more than the wallet holds. Check that the card and Bay agree
on saving for the cleaner. A floating pickup at another yard cannot employ
this Skimmer. The [Bay test](../../tests/test_hub_plan.gd) adds one local
pickup, verifies the Skimmer offer, then clears it to retire that offer.

[Fabricator tests](../../tests/test_bot_fabricator.gd) load a yard where
a Multibot checked for work just before the last Scoopie emptied its
hopper. The idle Multibot takes the lone bale without a new 400 cube,
40 Part charge. A second bale or an active cleaning assignment still
justifies a driver.

## Pay each load once

Save on the pad with a Haul Bug carrying a bale. Watch the crew total from liftoff until the loading screen appears. The pad save is the last record of this world, so new sales must wait. On return, the same driver should finish the trip and earn one receipt. Repeat on a local hop between Verdance yards. The crews should keep working through that flight.

The [fork test](../../tests/test_crew_handoff.gd) advances a loaded driver for eight seconds after boarding. The [scale](../../tests/test_haul_scale.gd) and [machine](../../tests/test_stations.gd) checks stage a loose bale, a moving press and belt, and a fully timed recycler. Clearing the departure flag simulates a canceled launch. Check that the machines resume from the same point and the ready loads pay once.

A headless 4× controller replay from the earned 15% save checked 43 frames of the ascent from Verdance. Crew sales held steady until the loader. All 38 workers retained their identities, jobs, bases and tiers through immediate return. The same prepaid Scoopie went from 76.67% on boarding to 84.00% at touchdown and 84.44% when the controls returned. The next job was 16% clean.

### Sales on the first playable frame

Use the [three-hauler check](https://github.com/LukeBesel/Greenfall/tree/569d19dd85df6e872c2040035393ebd3fabb1d68/tools/claude)
with a separate profile. Run the save step with `--vd31-ring=1` and
load at 8×. The probe stages three Haul Bugs with six bales each.
Check the first playable balance against the value on disk. Let each
driver sell once, then compare the total with the uninterrupted run.

The December 13 headless replay showed 0.00 cubes on disk and on the
first playable frame (642). The first pair sold on frame 654 and the
last on 667. Both runs paid 1,144.69 cubes for three full loads. No
payment arrived under the loading screen. The fork and scale tests
also hold the incoming yard under cover for eight seconds. Before the
fix, both paid during that interval.

## One Part short of Mk V

With six main bases awake and the survey complete, check the last Part with the [drive tests](../../tests/test_last_verdance.gd). Give Lumi the drive's exact cube price and one fewer Part than the bill. A first clear can pay Parts even beyond the normal 14-ring search. A previously paid block cannot. Clear the last local block, then check the named yard, rocket prompt and initial destination selection. Once there, follow Juno to fresh ground. As soon as crew income covers the drive, the rocket becomes the destination again.

Try a completed cube request followed by a completed Parts request. The bench should select the Parts reward. A nearby dig prompt takes priority while it is active. A carried bale should not trigger another flight. The tests use a staged two-yard globe. During a full playthrough, check the compact card and Juno's beam when this happens between crew sales.

## An empty wallet at the Bay

Buy the table, start the line and leave too little to pay for a single worker. Both the mix and Build next should explain that earning more starts the build automatically. The order is unpaid until it shows a receipt. Turn the reserve off, then pause. The paused line should never promise an automatic restart. Resume and pay for one worker through cleanup. Check the crew count and wallet after Continue.

## Reproduce the range checks

From the imported project root with Godot 4.7.2, run the following checks.

```sh
godot --headless --path . -s addons/gut/gut_cmdln.gd \
  -gtest=res://tests/test_verdance_coverage.gd,res://tests/test_shard_return.gd,res://tests/test_remote_progress.gd,res://tests/test_unattended_base.gd,res://tests/test_bellford_crew.gd \
  -gexit -glog=1
```

[The coverage tests](../../tests/test_verdance_coverage.gd) take a snapshot
of a staffed yard before its landmark wakes. An hour elsewhere initially clears
only the block in ring 16. Waking the yard adds rings 17 and 18 to both the
forecast and the actual cleanup. Ring 19 stays dirty. Returning after enough
work for 1½ blocks leaves half of the second block for the next visit.

The same checks cover local work before departure, a disconnected island,
a yard with no crew, a hauler alone, lake jobs, home and a different planet.
Finishing a block and clearing half of another locally leaves just one quarter
of their original combined load to sell on return.

## What an old save shows

The map and telescope can read a parked planet without building its terrain.
They use the crew totals in `orbit.crew_regions` from its last save. Older
totals cover only 16 rings at a far yard. Its forecast can therefore stop
early until the first return. A save with no totals still uses the existing
approximation in [RemoteProgress](../../systems/remote_progress.gd).

On landing, [OrbitCrews](../../planet/orbit/orbit_crews.gd) rebuilds the work
area from the restored grid, water, bridge and landmark state. Only staffed,
awakened far yards on Verdance get the full land survey. A cleaner must still
have a route there. The stored forecast sets no limit on the work or payout.
The landing message reports the measured change. The next save writes the
larger survey for future trips. No save conversion or special payment is needed.

To check this on an older campaign, work on a separate copy. Leave the old
Verdance slot parked while playing elsewhere long enough for a crew to reach
the old edge. Compare the map with the first `[away] landed` line on return.
The measured gain can exceed the old estimate. Save, depart again and
compare a fresh estimate with the next landing. A second load with no new
away time must give no additional payout. Play elsewhere counts from two
minutes to 24 hours per stay at half rate. Closing the game earns nothing.

## A live ten-town survey from the Hill Tank

Start with a copy of the paid [last side-town save](../archive/PACING_2026-12-13.md#finish-the-four-side-towns). Use the same profile and slot in a dedicated test directory. This run watches the regular crew, sales, yard keepers and Fabricator with Lumi standing at Tank Hill. It does not mark blocks, add money or grant tools.

```sh
godot --headless --path . --fixed-fps 30 --audio-driver Dummy --resolution 1280x720 -- \
  --orbit --no-steam --no-intro --save-dir=survey48 --walk-opening --walk-opening-full \
  --walk-opening-pad --walk-opening-drive=survey --walk-opening-fabricator \
  --walk-opening-survey-to=35 --time-scale=8
```

At 126.1 game minutes the save had 53 workers and 2,887 of 8,584 blocks clean. The crew's work areas and land routes covered all 5,697 remaining blocks. The number of blocks left varied sharply between yards.

| Yard | Dirty at start | Cleaners at start | Dirty at 35% | Cleaners at 35% |
|---|---:|---:|---:|---:|
| Landing Yard | 811 | 2 | 809 | 2 |
| Garden Row | 338 | 4 | 320 | 4 |
| Gantry Works | 448 | 4 | 433 | 4 |
| Signal Heights | 439 | 4 | 420 | 4 |
| Fairground | 27 | 5 | 17 | 5 |
| Stack Works | 669 | 4 | 652 | 4 |
| Bus Depot | 763 | 2 | 751 | 2 |
| Lake Light | 505 | 2 | 494 | 2 |
| Crane Court | 932 | 3 | 918 | 3 |
| Tank Hill | 765 | 1 | 764 | 2 |

The accelerated run saved at 3,006 clean blocks, 127.5 game minutes and 54 workers. The 30th automatic worker joined Tank Hill. The next order was a Scoopie at 54%. The wallet held 448,260,776 cubes and 8,732 Parts. The save matched the live map. These are accelerated simulation results with no manual pickups during this leg.

A fresh process reloaded the same 3,006 of 8,584 blocks and two Tank Hill cleaners. The one-time Juno cue for the optional Deep Drill trip was recorded before the reload and remained recorded afterwards. The [story fixture](../../tests/test_story_arc.gd) separately checks the mandatory instruction at 68%.

The continuing run reached 4,296 of 8,584 blocks at 142.9 game minutes. Fairground was at 552 of 552 with five idle cleaners. The four at Garden Row had 119 blocks left. Tank Hill had four cleaners and 723 blocks left. Landing Yard had two cleaners and 806 blocks left. The wallet read 2,685,937,393 cubes and 16,152 Parts. The live run began before the new Fabricator demand check.

Reconciliation from the 35% save to a subsequent 145.44-minute autosave accounted for 1,082 new bales. Haulers sold 1,053, the ground queue grew by 41 and cargo in transit fell by 12. Crew sales accounted for 2,467,054,494.67 cubes. Other production added 964,247.95 and rewards added 187,660,162. Purchases used 2,100. The resulting balance change was 2,655,676,804.62. Nine working far towns give a trade multiplier of about 24,630 in this profile.

At 160.3 game minutes, the first five-second sample across the 68% gate had 5,842 of 8,584 blocks clean. The landing save matched the live map. The objective named the Deep Drill and Verdance remained unrestored. Garden Row and Fairground had both cleared all counted land. The same crew passed 6,011 blocks at 162.5 minutes, with 72 workers and no player pickups during this leg.

Landing Yard advanced from 131 to 135 of 940 between 35% and the tool gate. Comparing the 127.5 and 160.51 minute saves showed its two cleaners' lifetime totals grow from 94 and 92 to 151 and 148. Only four of those 113 blocks moved the survey. The rest paid normally on the wider banks.

The subsequent routing change applies at Bellford after all ten towns wake and the bridge opens. An automatic cleaner now looks for reachable, unclaimed survey blocks before the outer streets. Explicit zones still win. Uncounted work still pays and remains available when every counted job is claimed or finished. On the [bridge fixture](../../tests/test_bellford_crew.gd), a distant cleaner started on an uncounted job site. It crossed the repaired bridge, cleared the counted block first, went back for the outer load and earned a payment with a Haul Bug. When a paid driver can help at a yard, even its final bale beats an empty yard. Hiring another driver still checks whether an idle driver can take that bale.

The live 8× run started on the earlier rules. At 178.5 game minutes the crew reached 6,870 of 8,584 blocks. Landing Yard had 756 left and Tank Hill had 581 left. This measures cleared land. Without the drill, Verdance still shows the restoration limit. A separate Continue at 68% recorded both Juno’s earlier optional invitation and the new explanation of the limit. On a fresh copy of the 160.51-minute save with counted streets prioritized, the crew reached 6,439 of 8,584 at 169.04 game minutes. Landing Yard went from 135 to 171 of 940. The original two cleaners added 10 and 15 cells, the new hire added 11, and all 36 contributed. The older run took another 9½ game minutes to reach 184 at that yard. The comparison covers this save and these crews. It does not measure a typical player's time.

Continue a copy without `--walk-opening-survey-to` for the longer check. The walker saves at 50%, the tool limit, 80%, 95% and 99%. It checks the actual counts for the final block and the Deep Drill instruction separately. Fifteen game minutes without a counted clear triggers a yard report and a checkpoint for diagnosis. The deadline is confined to the test. Use the last report to distinguish an idle crew, an unreachable block and work outside the survey.

### Flying an idle worker back to Tank Hill

Use a separate copy of an earned ten-town save at Tank Hill. The staging copy used here has 5,612 of 8,584 blocks clean, 69 workers, an unfinished job at Tank Hill and the builder running. The destination picker must offer a useful worker from a completed town. A job claim or delivery can change that offer.

```sh
godot --headless --path . --fixed-fps 30 --audio-driver Dummy --resolution 1280x720 -- \
  --orbit --no-steam --no-intro --save-dir=ride51 --walk-opening --walk-opening-full \
  --walk-opening-pad --walk-opening-drive=pickup --walk-opening-fabricator --time-scale=4
```

The [walk](../../tools/walk_opening_drive.gd) checks the pickup immediately after Home, navigates to Fly and then chooses a passenger on the return leg. The passenger should still belong to the source during the flight. At touchdown the worker's home changes to Tank Hill in both the live list and the automatic save. Existing workers stay at their original yards, even when two robots have the same name. New automatic hires may join during either flight. In the 4× controller run, Home followed by the first pickup selected Garden Row. The return offered a Scoopie. Both full landings restored movement and saved the new pad. Only the chosen worker changed base in the live crew and the automatic save. The first run reported unfinished physics objects on exit. A rebuilt town now has to finish its own ground checks and the walk waits for them after testing the touchdown save. The verbose 4× replay from the same Garden Row pickup passed both ground checks, both saves and the roster comparison. It exited without the previous object or resource warnings.

### Checking the first return

Continue a private copy of a paid Verdance save at Stack Works before the first launch. After the line has started and the priority order has been delivered, use the following options with the [controller walk](../../tools/walk_opening_drive.gd).

```sh
--walk-opening --walk-opening-full --walk-opening-pad --walk-opening-rhythm --walk-opening-reaction-ms=320 --walk-opening-drive=first --walk-opening-arms --walk-opening-fabricator --time-scale=4 --clarity-log --clarity-strict
```

Compare the saved Verdance roster **at boarding** with the touchdown save. A build can finish on the walk to the ramp. Each worker should keep its slot, model, name, tier and home. An appended worker needs a matching delivery in the builder totals. Without a delivery, the same paid order must keep its receipt and at least its original progress. Check the mix, arm level and protected savings setting. The reserve amount can fall after Mk V is paid.

On December 13 a 4× replay from the earned 14% checkpoint reached the 15% survey at 110.2 game minutes. All 39 workers matched at touchdown and the paid Scoopie progressed from 14.89% to 22.22%. The guide check counted zero faults across scenes, including the hopscotch find just before the chart opened. A second replay also checked the live launch panel. It showed one Deep Drill explanation and allowed immediate return. The 39 workers matched again. The paid order moved from 34.00% to 41.33% with zero guide faults across scenes. The earlier scene-by-scene summary could report a clean landing after a crowded departure.

The replay after the Haul Bug and refit changes resumed at 14.00%. At 1,310 of 8,726 blocks the rocket accepted 1.2 million cubes and 300 Parts. The pilot landed on Ochre and flew straight back. All six Verdance bases, the drive, the reserve and all 39 workers matched. The paid Scoopie went from 24.89% at boarding to 32.22% at touchdown and 32.67% when control returned. No guide faults were recorded. This segment took 88.5 game seconds to reach the departure threshold, bringing the scripted save to 110.2 minutes. The 3½–5 hour target still needs a human playtest.

### Following a paid cleaner through Continue

Load the earned Signal Heights save with a Scoopie already on the line. The [walk](../../tools/walk_opening_route.gd) reads the saved model, progress and charge. It watches the first delivery and follows that worker by slot and home while Lumi moves on. Manual hires during the trip have separate receipts. The walk can detect an extra charge after Continue. It cannot reconstruct a debit before the save.

On December 13 the 4× check resumed at 4.3% assembly with 150 cubes and 30 Parts paid. Grommet-12 arrived in slot 12 at Signal Heights without a second charge. When the Big Wheel restarted at 77.8 game minutes, the same worker had cleared two blocks and pressed nine bales. The guide reported no faults.

Open **Build next** while the first robot is assembling. Queue a more expensive model. The progress bar stays on the paid job. The help below the queued model shows what is still missing after savings. Earn the difference and confirm that the shortfall disappears. The staged [panel audit](../../tools/audit_fabricator.gd) passed 5,785 checks across 21 layouts and 357 controller stops at 1280 × 720.

### Following a cleaner after the first return

The [paid assembly screens](../archive/VISUAL_AUDIT.md#december-13--assembly-after-landing) show Nib-38 travelling to work at Fairground and Stack Works as the likely destination of the next paid Scoopie. The image uses a copy of the earlier 4× return. On a separate 1× return from the same 14% branch, Nib-38 still held slot 38. The line had already charged for the next worker and saved 20.11% progress at Mk III.

An isolated copy of that 1× return ran unattended at 4× with 30 fixed frames per second. Nib-38’s own junk counter rose from zero to 0.54096 after 47.47 game seconds. At 48 seconds Widget-39 reached Stack Works in slot 39, matching the actual delivery record. The live crew went from 39 to 40. The wallet gained 828,460.72 cubes overall during the observation. Other workers were also selling, so that balance is a fleet result.

For a controlled dispatch check, use [crew employment](../../tests/test_crew_employment.gd) to give two staffed yards one driver each and two versus nineteen loose bales. The larger queue gets the extra driver while both are under the backlog threshold. Reverse the yard order after a save, remove all but three loads from the busier yard and reserve one of those three. A delivery now sees equal demand and chooses the smaller crew. The preview never claims a bale.

### Giving a new worker the last job

With a single dirty block and enough money for two workers, the Fabricator could pay again while the first cleaner was still waiting for the distant crew to update. The [regression tests](../../tests/test_bot_fabricator.gd) reproduced a second Scoopie costing 150 cubes and 30 Parts. With a driver already waiting in the default mix the extra purchase was a Haul Bug costing 400 cubes and 40 Parts.

On Verdance, new automatic payments now wait for arriving workers to look for work or receive a direct order. Test with a paid delivery, a restored crew and a shuttle passenger. Let the builder run first, even for twice a crew step. The wallet should show a single debit until another job opens. Add a dirty neighbour and check that it starts hiring again. Build next still puts an explicit order first and paid work continues. Continue rebuilds the list of workers waiting for their first job from the crew itself. No fields were added to the save.

The December 13 headless check passed 248 tests in nine suites, including worker transfers, remote earnings and the unattended base. The one-block cases use staged fields.

### Reading the protected balance

In **Bot Bay → Fabricator → Build speed**, check the [staged example](../progress/verdance_arm_preview.png) with a paid Scoopie at 42%. The arm cuts the remaining time from 70 to 53 seconds. Buying it from a balance of 31,000 cubes and 475 Parts leaves 11,000 and 275. The amber line should quote the 1,500 cubes and 25 Parts needed to refill savings. Switch protection off and the warning should disappear. Repeat with the drive reserve. A second click on an old offer must never buy another arm.

When every pickup is on hold after a failed route, wait through the retry interval. The automatic line must keep the 400 cubes and 40 Parts for a driver until work is reachable again. The [Fabricator tests](../../tests/test_bot_fabricator.gd) check the wallet even if the preview opened before the route stalled.

After Gantry Works, leave Landing Yard at Workshop level. With protection on and 12,900 cubes and 350 Parts, queue a Haul Bug. Both menus should show a 40 Part shortfall. Earn 40 Parts and check that the driver starts, leaving the full 350 Parts for the Depot. Upgrade to the Depot and look for the usual 300 Part reserve. Repeat with protection off to check that a deliberate override can still spend those funds.

In Bot Fabricator and Build next, a Haul Bug shows its real charge of 400 cubes and 40 Parts. With the standard reserve on, put 12,900 cubes and 339 Parts in a test wallet. Only the Parts price should be short. Queue stays available. Turn protection off and on without changing the wallet. The Parts price should switch each time. Earn one Part with protection on. Assembly can now start and leave 12,500 cubes and 300 Parts untouched. Repeat when the drive reserve replaces the standard reserve. The recipe should stay the same.

The December 13 [controller audit](../../tools/audit_fabricator.gd) passed 5,743 checks in 21 layouts with 357 controller stops. Its staged drive reserve leaves enough Parts for a Haul Bug and too few spendable cubes. Both menus correctly mute only the cube amount. The numbers on the recipe stay at 400 and 40. The staged run covers seven languages at three UI scales, all at 1280 × 720.

At 720p with enlarged text, scroll to the last mix control. Go directly
from **Bot Fabricator** to **Build next**. The paid receipt and summary
should be visible without scrolling back. Scroll down with two fingers.
When the balance updates, the controls should stay where you left them.
Repeat in reverse. The headless input audit reproduced 63 failed checks
before the fix and passed all 6,695 afterward across 21 layouts, including
14 with scrolling. It injected trackpad events on Linux.

[Buy a faster arm](../../tests/test_bot_fabricator.gd) during a paid Scoopie
print and leave a queued Haul Bug one Part short of the protected balance.
Save, Continue and let the cleaner finish. Check that **Saving** explains
that assembly resumes automatically. One more Part starts the driver once
and leaves the full reserve in the wallet.

### One robot ahead of the mix

On Verdance, choose **Bot Bay → Fabricator → Build next**. The [720p capture](../progress/verdance_build_next.png) shows the staged menu while a paid Scoopie is 42% complete. The blue cube and gold gear beside each model show the price for one robot. The bar tracks the current build. The counter shows whether the single extra slot is taken.

1. Set the automatic mix to cleaners. With a bale to collect, queue one Haul Bug. Check that the Scoopie finishes first and the usual mix remains unchanged.
2. Keep the reserve on. Stop one cube short of the driver price plus the reserve. The order waits for a sale. **Cancel** removes an unpaid request, including while paused or using the shuttle. An explicit order still builds if the last job disappears. The menu warns when that happens.
3. Let a crew sale pay the difference. At assembly start the Fabricator charges the price once, leaves protected funds in the wallet and frees the extra slot. Hold Return on **Cancel** as the last cube comes in. Wait for **Queue** to appear and release Return after a second. The line should still have one paid worker and no waiting order. A fresh Return press can order another. Continue from a save during the build and watch for one delivery followed by the usual mix.

The December 12 [controller audit](../../tools/audit_fabricator.gd) staged four eligible models, three deliveries and a paid build. It reached 357 controller stops over 21 combinations of language and scale. All 5,470 checks passed, including queueing, cancellation, the return path after rebuilding the list and D-pad navigation through all three deliveries. The [Fabricator tests](../../tests/test_bot_fabricator.gd) exercise payment, saved state and crew production separately. The staged yard supplies its own demand. Timing, discovery and the choice to keep a pending order need live player observation.

### Checking the destination before payment

The [Build next panel](../progress/verdance_build_routes.png) projects an open yard for each eligible model. It samples the crew every two seconds. The actual dispatch checks the work again at delivery. When two yards both need a first driver, or two staffed yards both have a backlog, compare reachable, unclaimed bales per driver before comparing crew sizes. This includes Multibots assigned to hauling. A queue choice never reserves a bale.

A December 13 replay loaded a private copy of the earned Stack Works save at 13.04%. With a Scoopie 42% built, the script opened the local Bay and pressed the Haul Bug button. The estimate was Signal Heights. Gizmo-36 finished first. The wallet lost exactly 400 cubes and 40 Parts at assembly start. Piston-37 reached Signal Heights and the next two automatic orders each cost 150 cubes and 30 Parts. The drive reserve stayed funded at all three debits. At 183.4 simulated seconds the new driver's log showed 12 bales hauled. This check used a fixed 30 fps and 3× time, with no purchases or progress grants outside the game controls.

The separate staged [controller audit](../../tools/audit_fabricator.gd) reached 357 stops and passed 5,638 checks across 21 layouts at 720p. It checks the projected destination in both the visible title and the accessible button name. The [crew handoff tests](../../tests/test_crew_handoff.gd) cover competing backlogs, claimed bales and impassable terrain. In a first-time run, ask where a queued worker will go and what could change before it arrives.

The [crew employment checks](../../tests/test_crew_employment.gd) put an idle driver at each of two yards. One yard has one bale and the other has two. A new Haul Bug or Multibot should take the third bale at the second yard. If the work disappears during assembly, send the paid worker where there is a covered load before choosing an empty yard. Do not charge for a fresh automatic hire on that fallback alone.

### Following one paid order from Stack Works

Start from an earned copy after the sixth wake, with the upgraded Fabricator running, the drive reserve on and a free Build next slot. Use a separate save directory. The controller walk writes new checkpoints.

```sh
godot --headless --fixed-fps 30 --path . -- --orbit --no-steam --no-intro --save-dir=qa_order --walk-opening --walk-opening-full --walk-opening-pad --walk-opening-rhythm --walk-opening-reaction-ms=320 --walk-opening-drive=first --walk-opening-fabricator --walk-opening-arms --walk-opening-priority --time-scale=1
```

The 1× walk continued at 81.4 game minutes. The D-pad selected a Haul Bug ahead of the forecast Scoopie. The paid worker already in assembly finished first. The requested driver waited in SAVING for 145.9 game seconds. Assembly then charged 400 cubes and 40 Parts while keeping the Mk V budget available. Dibs-26 arrived at Garden Row in slot 26. The next automatic order was a Scoopie from the original mix of two cleaners to one driver. The 7% checkpoint still had Dibs-26 at Garden Row, carrying a bale. At 15%, Dibs-26 had hauled 47 bales. The line placed 14 paid orders during the drive leg and kept the drive funds available through every purchase. The [return save](../archive/PACING_2026-12-13.md#an-extra-driver-at-stack-works) kept the same worker, all six bases and the paid assembly.

**Interrupted assembly.** A second, isolated Godot process loaded a copy of the same save at 6.61% progress on the prepaid driver. At 3× with no further input, wallet listeners saw no debit until the driver was delivered. The same named Haul Bug arrived at the same site and slot. The line spent 150 cubes and 30 Parts on the next Scoopie, preserving the drive reserve. The new Haul Bug had made a delivery after 159.5 game seconds from Continue. This checks simulation and persistence, independent of how fast a person plays.

**Checking the saved assignment.** A later 4× replay started with the same sixth wake. The new payment check summed all deductions during the payment tick. It found 400 cubes and 40 Parts, then matched the new receipt at delivery and at the 15% gate. The original mix bought another Scoopie. Dibs-26 had hauled 41 bales by departure. The return save still held the Garden Row receipt in slot 26 after the latest three deliveries had changed. The in-progress build went from 28% to 63% and the ground save had 1,332 blocks clear. Use this replay for the receipt and charge checks, and the 1× run above for the normal game clock.

### Tracking a delivery

For a new **Build next** request on Verdance, open [Robot Command](../progress/verdance_command_request.png) at any yard. Look for the model under **Bot Fabricator**, its name, its assigned yard and the job in progress. Watch the driver fetch a bale and carry it home. Travel away, let the next three automatic hires arrive, then save and continue. The requested driver should still appear. A replacement request takes over only on delivery. Sending the driver to another base retires the old line. Saves made before this addition have no record of which delivery came from a request.

Press Down from **Build next** to read the three most recent deliveries. Each line shows the worker and destination. The cyan text updates while the report is visible. B returns to **Build next**. The [720p capture](../progress/verdance_build_next.png) uses staged cleaning, carrying and baler activity. The controller audit drives the D-pad all the way through the report without helping it scroll.

The activity belongs to the worker at the saved position in the crew roster. Transfers leave that position intact. The [new hire](../../tests/test_crew_handoff.gd) and [shuttle](../../tests/test_crew_ride.gd) tests use workers with identical names and models, then reload and move one. An old receipt without a roster position still shows its destination. If the worker moves away, that destination loses its live line. Check that an arriving delivery never moves focus into the purchase controls.

In a separate headless 4× replay from the earned ten-town save, Bolt-92’s receipt showed “On my way to work.” after transfer from Fairground to Landing Yard. Its collected junk rose from 3,654.35 to 3,654.90. Continue matched the worker and restored 56.8 seconds on the timer. Rivet-17 and Tin-18 moved to Landing Yard on the next two shuttles and collected 90.88 and 0.54 more units respectively before the checks. The next save kept all three roster positions and destinations, with 6,143 of 8,584 blocks clear. No automatic hire charged during the transfers. This checks the saved roster and worker activity. It does not measure human pacing or rendering performance.

The [Multibot check](../../tests/test_crew_employment.gd) sends one helper to two yards with three bales between them. Each yard has one idle driver. The new worker heads for the yard with two bales and claims the extra load. A paid helper still prefers a yard with covered loads to an empty one if all the work is taken before assembly finishes.

### What Verdance Bloom means

At 129.6 game minutes in the keyboard replay, the Verdance Bloom
achievement described the Cradle coming home. WREN reported a denied
landing at 129.8 minutes. The achievement now uses the same description
as the [Bloom milestone](../../data/bloom.json). The Cradle has picked
up Lumi’s signal. A completed survey, a fully restored world and the
flight home each have their own conditions.

### Moving workers at the hiring limit

With the shuttle off, the earned save moved from 5,840 to 6,873
counted blocks in 16.7 game minutes at 8×. The 80% checkpoint had
98 workers. The Fabricator had made 50 Scoopies and 25 Haul Bugs.
Fairground, Lake Light, Gantry Works, Signal Heights and Garden Row
had 30 idle cleaners between them. Landing Yard still had 591 counted
blocks left and Tank Hill had 600. The map matched the save.

At 1280 × 720, the [Bot Bay audit](../../tools/audit_fabricator.gd)
checked 21 layouts across seven languages at 100%, 125% and 150%.
It reached all 357 controls and passed 6,800 checks, including cases
where the last slot filled with the panel open.

At 98 of 98 workers and with all ten towns awake, compare **Bot
Fabricator** and **Build next**. Both should explain that Crew shuttle
moves spare robots for free. Turn it on. Check its next dispatch time
beside the hiring limit. Stopping the shuttle keeps the crew count
unchanged. The offer should disappear once every surveyed street is
clear.

Use a copy of the earned full crew save with
`--walk-opening-drive=shuttle --walk-opening-fabricator`. The first
trip must keep every slot occupied, record the worker’s original and
new yards, and produce work at the destination. Run the same command
on the saved dispatch to check the remaining timer and two more trips.

In two headless Godot runs at 4×, the controller switched the full
crew to the shuttle. Tack-78 moved from Fairground to Landing Yard.
Continue on keyboard restored 55.6 seconds on the clock. Rivet-17
left Fairground for Tank Hill after 55.6 seconds and Tin-18 left
for Landing Yard 60 seconds later. All three cleaned at their new
yards. The save kept 98 workers, 75 automatic builds, three trips
and no paid order. Both runs recorded zero guide faults. The final
autosave counted 6,993 of 8,586 blocks. The Deep Drill was still
needed for full restoration credit.

### Finishing the survey with 98 workers

An accelerated headless run left the shuttle on after the paid return
to Verdance. All ten yards were awake. The crew had 98 workers, including
75 built automatically. The player made no new purchases during the
final stretch. The clock below includes the earlier route on this save.

| Game minutes | Streets cleared | Work still visible on the map |
| ---: | ---: | --- |
| 191.3 | 7,192 / 8,586 | Continue with the shuttle on |
| 244.2 | 8,157 / 8,586 | 160 at Landing Yard and 269 at Tank Hill |
| 277.2 | 8,501 / 8,586 | 85 at Tank Hill |
| 296.9 | 8,586 / 8,586 | All ten yards clear, shuttle idle |

At 8,585 the gap since the previous clear reached 260 game seconds.
Check whether a player can tell what the crew is doing during that gap.
Juno spoke once at 8,586. The rocket selected Ochre for the Deep Drill.
On Continue Juno stayed quiet, the shuttle had no destination, and the
crew kept its 12,500 cubes and 300 Parts in reserve. Both checks recorded
zero guide faults. The survey finished with restoration credit still
capped at 68% pending the tool. This checks an automated route at 8×.
A timed player session is still needed for the departure target.

The backup at 296.0 minutes still had one counted street at Tank Hill.
Tack-95 was three metres from it. Three other cleaners went on to complete
jobs in ring 21, beyond the 18-ring survey. The gap between counted clears
can include paid work beyond the map boundary.

After the tenth yard wakes, an unassigned cleaner now takes the nearest
reachable survey job first. If another robot already has that street, the
cleaner can pick up work beyond the boundary. A painted order still wins.
The [coverage test](../../tests/test_verdance_coverage.gd) checks this with
a robot parked directly on the extra job. Replaying the backup reached
8,586, saved the single Juno line and selected the tool flight. That backup
starts too late to measure the change in the gap. Repeat from 95% to
compare both timings on the same crew.

### Crew shuttle at the Fabricator

After all ten towns wake, open the Bot Bay and choose **Fabricator → Crew shuttle → Use shuttle**. If the table is paused, resume it. Any paid robot finishes first. The shuttle then checks once a minute for an idle worker at a completed yard with a spare cleaner or hauler. It leaves at least one of that role, respects zone calls and only sends a worker to an open Bay with work and room. A passenger selection or local flight holds the shuttle clock.

Recent deliveries shows the robot’s name and both yards. **Resume hiring** restores the saved mix and queue. With an order ready, check its name, price and whether the reserve blocks payment. Switching is free. A ready order can charge on the next tick. A paused or full line says **Stop shuttle** and gives the reason. A transfer should leave cubes, Parts and the number of builds unchanged. The setting starts off on new and older saves.

Before switching to shuttle mode, let a Scoopie reach 75% and request a Haul Bug through Build next. Leave the reserve one Part short. **Resume hiring** should list the Scoopie in progress, the queued Haul Bug and the price of the Haul Bug. The reserve line should show one missing Part. Add one Part and check that the price becomes affordable. Leave the shuttle on for another check. The queued Haul Bug should wait for **Resume hiring**. Only starting the new order should spend the money. If no specific request is queued, the mix can change when a paid worker arrives.

To test with a copy of the 68% save and the next Scoopie already paid for, use the survey command above with `--walk-opening-drive=shuttle --time-scale=4` in place of the survey mode, stop and speed options. The walker uses the Bot Bay, verifies a single paid delivery and relocation, checks the saved roster and waits for that worker to collect or haul at the destination.

The first 4× run started at 5,856 of 8,584 land hexes with 71 workers. Lumi used a controller to open the Fabricator and switch modes. The existing Scoopie finished, followed by Bolt-92 moving from Fairground to Landing Yard. Recent deliveries showed both names. The 162.48-minute save kept 72 workers and 56.8 seconds on the shuttle clock. Bolt-92’s collected junk increased from 3,654.35 to 3,654.90 in the new yard. No new automatic payment fired.

Run the same command on a copy of that checkpoint to test Continue. The replay saw 56.7 seconds remaining on its first tick and carried Bolt-92’s assignment forward. The next two Scoopies moved from Fairground to Landing Yard after 56.8 and 60.0 seconds. Rivet-17 collected another 101.16 units and Tin-18 collected 0.54 by the time each was checked. The roster held at 72 with no automatic charge. The next ground save at 164.43 minutes recorded 6,140 of 8,584 land hexes and all three dispatches in order.

In the follow-up 8× run, the shuttle crew reached 6,872 of 8,584 blocks at 175.3 game minutes, with 72 workers. The previous hiring run passed the same 80% threshold at 178.5 minutes and 6,870 blocks. The newer run also prioritizes counted streets at Bellford and resumed twice. This comparison measures both changes together.

At the 95% checkpoint, both branches saved exactly 8,156 of 8,584 counted blocks clean. Each of the remaining 428 blocks was reachable. The time is the scripted game clock, including play before the split.

| Route | Game minutes | Robots | Landing Yard clean | Tank Hill clean |
| --- | ---: | ---: | ---: | ---: |
| Continued hiring, earlier routing | 234.3 | 98 | 684 / 940 | 597 / 769 |
| Crew shuttle and revised street priorities | 205.5 | 72 | 824 / 940 | 457 / 769 |

The second route got here 28.8 game minutes earlier. It had 11 cleaners working in each of the last two yards, compared with 10 in each on the first route. The change in where they worked matters. Landing Yard was 140 blocks further along and Tank Hill was 140 behind. Both branches later hit the same 8,500-block mark. The earlier run took 257.3 minutes and had 84 reachable blocks left at Landing Yard. The shuttle run took 229.9 minutes and had 84 reachable blocks left at Tank Hill.

The shuttle crew cleared the last block at 240.8 game minutes. The final save and the live map both showed 8,584 of 8,584. The roster held at 72 with 48 automatic builds. The line was still protecting 12,500 cubes and 300 Parts. The objective pointed to the Deep Drill and Verdance still had 68% restoration credit. These clocks include time after the round trip and all four optional towns. They cannot establish how long a person takes to reach the first flight.

The earlier hiring run finished at 289.9 game minutes with 98 workers. The shuttle branch finished 49.1 game minutes earlier with 26 fewer workers. The older crew once went 385 game seconds without another counted block at Landing Yard. Both runs ultimately passed without player intervention. The comparison includes the updated Bellford priorities, differences in crew placement and the two shuttle reloads. It does not isolate the effect of one option.

### Dispatch and restoration on Continue

The [Fabricator regression](../../tests/test_bot_fabricator.gd) gives a distant yard one dirty block and a paid cleaner finishing as the crew shuttle becomes available. It runs again with a serialized crew. Before the fix the shuttle checked that block while it still looked vacant and reset its 60-second timer. Now the check stays due until the worker claims its first job. Both cases check the real crew and use a callback to observe dispatch eligibility.

The [restoration check](../../tests/test_homeward.gd) stages a completed Verdance survey with the title already shown. Three recent radio starts keep WREN's report pending. The test reloads the profile during the report and finishes the last page using the real subtitle bar. Only then is the saved report cleared. [Subtitle tests](../../tests/test_subtitles.gd) also interrupt a longer line and verify that another WREN message cannot finish it. These are state and playback checks. A live player still needs to judge the pause after the last street lights up.

### Replaying the final street

Copy the 99% shuttle checkpoint and add `--walk-opening-streets` to the survey command, with `--walk-opening-survey-to=100` and `--time-scale=8`. Repeat from a copy of the resulting save. The first run checks when Juno speaks, the number of lines, the Deep Drill instruction and the flag written by SaveManager. The second checks that the flag suppresses the repeat after Continue.

The first replay started at 8,500 blocks, all 84 remaining in Tank Hill. It reached 8,584 at 240.2 game minutes, including a 20-second observation interval. Juno spoke once at 8,584. The next process loaded all 8,584 blocks, kept the same 72 workers and gave no duplicate line. Both saves kept the tool instruction and 48 automatic hires. Earnings continued while the second run was open. These checks cover the capped survey, separate from the [full restoration checks](#a-full-survey-and-an-unfinished-homeward-journey).

A further Continue on this save verified the rocket default and the Fabricator together. The shuttle showed **Idle · 10 of 10 bases clean** while the rocket selected Ochre. The 48 automatic builds and both reserves survived. During the observation interval, the wallet gained 2,408,337 cubes and 33 Parts. An idle shuttle stops moving workers. It leaves the existing crew on the job and keeps paid hiring off until the player switches modes.

[Staged picker tests](../../tests/test_story_arc.gd) cover the next tool destinations and the Mk VI purchase button. On Verdance, the first selection follows the restoration objective when eligible. An explicit choice still takes priority and the ordinary survey opens locally. These are menu tests with staged unlocks. The earned replay above ends with the Deep Drill still away.

## Saved route 218

The following measurements used an isolated copy of the earned return save.
The route had played for 148.2 minutes on seed 4471, frequency 128, shore
version 5. The saved water mask selects the flipped Wend. The bridge was
repaired. The survey showed 1,323 of 8,726 blocks clean (15.16%). The six
yards had eight Mk IV Scoopies, eight Mk III Haul Bugs and 42 waiting bales.

| Yard | Remaining in old forecast | Remaining within reach after wake |
| --- | ---: | ---: |
| Landing Yard | 830 | 830 |
| Garden Row | 431 | 583 |
| Gantry Works | 492 | 702 |
| Signal Heights | 509 | 719 |
| Fairground | 205 | 329 |
| Stack Works | 684 | 894 |
| Total | 3,151 | 4,057 |

The existing crew can now finish 5,380 of 8,726 surveyed blocks (61.65%),
up from 4,474 (51.27%). The other 3,346 belong to Bus Depot, Crane Court,
Tank Hill and Lake Light. With all ten staffed, the old range left 1,536
surveyed blocks beyond the crews' reach. The full survey covers all 8,726
on this save. Bellford also has 998 dirty blocks outside the survey on this
route. They take work and pay normally without raising the percentage.

For the first landing, the test kept the original saved summary and supplied
the maximum 86,400 seconds of play elsewhere in memory. The old snapshot
predicted a gain of 36.110 percentage points and 516,446 cubes. The actual
landing gained 46.493 points and 629,460.3666 cubes in the wallet. A fresh
summary for the same starting cells predicted 629,460.3744 cubes, within
0.01 of the payment. Calling `RemoteProgress.arrive` again returned no work
and left the wallet unchanged.

## Time spent on other planets

For each row, start with the same saved cells, restore the crew and take a
new region summary. Sample `RemoteProgress.estimate` at one-minute intervals
without a care package. Compare the last predicted count with a full stay
of actual catch-up. The time column gives the first minute at the final
survey count for that roster.

| Setup | After 1 hour | After 4 hours | Final survey | Minutes |
| --- | ---: | ---: | ---: | ---: |
| Six earned yards, 16 workers | 21.2% | 39.2% | 5,380 | 659 |
| Ten modeled yards, 24 workers | 24.1% | 51.2% | 8,726 | 940 |
| Ten modeled yards, 31 workers | 29.4% | 72.3% | 8,726 | 534 |

The last two rows model a Mk IV Scoopie and Mk III Haul Bug at each new
yard. The last adds another Mk IV at Crane Court, Bus Depot, Tank Hill,
Signal Heights, Gantry Works, Landing Yard and Lake Light. The model excludes
time spent earning, building and hiring. In each case the final forecast
matched the actual surveyed count and the original 42 bales remained.

These are physical survey results. [Homeward](../../systems/homeward.gd)
still limited campaign progress to 68% on this profile. The Deep Drill,
Tide Pump, Cryo Beacon and Heat Core remove the respective 68%, 80%, 90%
and 97% limits. Finishing the land alone never grants those technologies.

## Time spent on Verdance

The local comparison restored the starting cells for the 31-worker model
and left Lumi at Landing Yard. The test advanced `SphereCrew.run_far` in
half-second steps and `BaseKeepers` every two seconds, updating the yard
levels from their survey shares each minute. It used the saved shoreline,
roads and bridge, with no rendered workers, hand pickups or player sales.
It models crew jobs and keepers while the planet is active. It does not
measure walking, construction, production in the foreground or travel.

| Minutes | Survey clean | Unfinished at home | Unfinished elsewhere | Bales in queue |
| ---: | ---: | ---: | ---: | ---: |
| 0 | 15.16% | 830 | 6,573 | 42 |
| 60 | 61.35% | 699 | 2,674 | 187 |
| 120 | 93.33% | 495 | 87 | 196 |
| 150 | 95.79% | 367 | 0 | 182 |
| 180 | 97.65% | 205 | 0 | 162 |

Keepers finished 4,083 blocks in other towns. The three home Scoopies
cleared 290 surveyed blocks during the last hour. At that rate the last
205 would take another 42 minutes, or roughly 3 hours 40 minutes from the
modeled start. The trial stopped at 180 minutes. Jobs farther from the
depot and work outside the survey can change that estimate.

At two hours only Crane Court and Landing Yard still had dirty survey
blocks. A player can work on the remaining home blocks and carry bales
while keepers finish Crane Court. Keepers skip the nearest yard and never
clear Landing Yard on Verdance. Moving to another town lets a woken far
yard's keepers finish the edges when its ground crews run out of local jobs.

## Finding the last block

Run `godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_last_verdance.gd -gexit`.
[This fixture](../../tests/test_last_verdance.gd) puts two yards on opposite
sides of a small globe with the final technologies unlocked. The survey
extends four rings beyond the usual pickup search. At 99% a last block in
ring 18 must draw Juno and the marker to the same place without forcing the
distant debris to load. The repaired Wend route goes by the near ramp and
the deck first.

When the last block is at Crane Court, check the name on the task, the
holographic map and the system map. A locked destination must never be
recommended. On landing the marker leads to the block and the system map
reports the local yard percentage. If a crew has already cleared the block,
the old flight suggestion and marker must both disappear.

## A full survey and an unfinished homeward journey

The [Juno guide checks](../../tests/test_glim_guide.gd) cover the last street with all ten towns awake. At 8,583 of 8,584 blocks the drill instruction still has the floor. After the last block Juno acknowledges all ten towns once, including across Continue. If the crew finished before Lumi saw the drill limit, the line includes that limit. The rocket card still points to the tool. Only full restoration gets WREN’s ceremony.

The local survey counts clean land around the ten bases. A fully cleared
survey can show **100% clean** while the system map shows **68% restored**.
On the system map, select Verdance. The line under the bar identifies the
next tool, its source and how much of that world to restore.

Check the [same map row](../../tests/test_system_map.gd) on a save with no
Deep Drill. At 80% land cleared, the row should show **80.00% clean · 68.00%
restored**. The green bar stays at 68%. After an hour of [remote
work](../../tests/test_remote_progress.gd), only the growing cleanup estimate
gets a tilde. Return to the yard to confirm the actual count. Earning the
tool can increase restoration without paying a second time for those streets.

On an older return save with the local mast offline, complete the last
block after earning every tool. Save after the leaf appears, Continue and
repair the mast. Listen for [WREN's reply](../../tests/test_homeward.gd)
once. The leaf should stay closed on the second visit.

| Lowest missing tool | Where to earn it | Credited limit while missing |
| --- | --- | ---: |
| Deep Drill | 25% of Ochre | 68% |
| Tide Pump | 25% of Tidewell | 80% |
| Cryo Beacon | 25% of Rime | 90% |
| Heat Core | 25% of Anvil | 97% |
| All four earned | Return to Verdance for a live survey | 100% |

[Homeward](../../systems/homeward.gd) takes the lowest applicable limit in
[the planet data](../../data/homeward.json). A tool from a world closed in
the current release cannot impose a limit. Each tool lifts the
limit in the order the planets open. The system never takes away progress already credited.

Cleared land remains cleared at the limit. The map can read a parked
world's saved survey as soon as a tool is earned. On returning, the live
survey credits any additional progress, including work done by crews.
No second cleanup is required. The first credited 100% records Verdance's
restoration. [HomewardDirector](../../systems/homeward_director.gd) can
resume a pending celebration after Continue without replaying a finished one.

The cap, alternative tool order and first restoration are covered by
[the Homeward tests](../../tests/test_homeward.gd) and
[the story tests](../../tests/test_story_arc.gd).

## Earned return from 07_Orbit

This trial started from a separate copy of the 1× route's `07_Orbit/p1`.
The original slot was 134.43 minutes into the game, back on Verdance with
the Mk V drive, the Mk III rocket, six yards awake, a level-five home base
and no later tools. The original survey was 1,318/8,726. The eight Mk IV
Scoopies and eight Mk III Haul Bugs had 143 bales waiting. The wallet held
8,375,610 cubes and 6,257 Parts.

At each new town, pick a destination available in the rocket list, clear
one reachable block, pay for the workbench and Bot Bay, then hire one
Scoopie and one Haul Bug. Let the pair bring the local count to four and
pay for the wake. Every fee was affordable at that point.

| Stop | Game minutes since return | First block | Bites | Crew wait | Wake fee in cubes | Parts | Survey clean |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Bus Depot | 4.13 | 58101 | 377 | 112 s | 610,000 | 160 | 1,442 |
| Crane Court | 8.12 | 9047 | 391 | 110 s | 2,500,000 | 230 | 1,585 |
| Tank Hill | 12.24 | 5702 | 367 | 110 s | 9,800,000 | 320 | 1,756 |
| Lake Light | 16.32 | 41562 | 367 | 110 s | 39,000,000 | 440 | 1,944 |

Return to Landing Yard and hire three more Scoopies and one Haul Bug.
The ten-yard checkpoint at 16.48 minutes held 42,597,522 cubes, 5,759
Parts, 28 robots and 64 waiting bales. The survey showed 1,950/8,726.
The 16% return job was paid once.

This is a simulation of the game rules with no grants or injected clears.
It uses the saved water mask, bridge, yard pads, inventories and worker
locations. It advances robots as distant records in one-second steps,
with keepers on their normal two-second timer. At each first block the
trial takes liftable pieces using the actual field and chest rules. Each
of the 36 full loads is pressed, valued and sold through the depot.
The route spent 499 seconds on pickups, presses and an allowance for
walking, 48 seconds on five flights and 442 seconds waiting for helpers.
The walking allowance uses a round trip to the block at 5 m/s and three
seconds per full load for handling. The trial checks each destination and
uses the landing signal. It omits real-time input, collision and animation,
menu time and garden stipends. Use these times to compare work and waits.

### From ten staffed yards to the last block

The clock below starts on return to Landing Yard, 16.48 minutes into
the trial. Lumi stayed there. All ten crews and the town keepers continued
working without more scooping, sales by hand or purchases. Each entry
counts clean blocks within the survey.

| Yard | Robots | Start | +60 min | +120 min | +150 min | +180 min | Total |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Landing Yard | 8 | 163 | 403 | 578 | 761 | 902 | 940 |
| Garden Row | 2 | 398 | 733 | 914 | 914 | 914 | 914 |
| Gantry Works | 2 | 368 | 704 | 997 | 997 | 997 | 997 |
| Signal Heights | 2 | 337 | 654 | 982 | 982 | 982 | 982 |
| Fairground | 2 | 301 | 552 | 552 | 552 | 552 | 552 |
| Stack Works | 4 | 254 | 734 | 995 | 995 | 995 | 995 |
| Bus Depot | 2 | 61 | 362 | 697 | 875 | 908 | 908 |
| Crane Court | 2 | 42 | 339 | 673 | 852 | 1020 | 1026 |
| Tank Hill | 2 | 22 | 287 | 622 | 793 | 799 | 799 |
| Lake Light | 2 | 4 | 307 | 613 | 613 | 613 | 613 |
| Survey | 28 | 1950 | 5075 | 7623 | 8334 | 8682 | 8726 |

At +78 minutes the first sample above 68% had 5,955 clean blocks.
The system map gave the next step, “Earn Deep Drill at 25% on Ochre.”
The last incomplete block, 152858 at Landing Yard, was reachable and
unclaimed when saved at 8,725/8,726. After loading that slot through
Continue the crew finished the block in 35.1 seconds. The full survey
took 199 minutes 41.6 seconds from the table's start, or 3 hours 36 minutes
10.7 seconds from `07_Orbit`, including the four additional yards.

Another Continue restored 8,726/8,726, 28 robots, 339 waiting bales,
9,823,493,438 cubes and 49,193 Parts. The globe headline showed “100.00 %
of the ground around your bases is clean.” Credited restoration remained
at 68% with the Ochre instruction. No restoration celebration or relic
was issued. This run verifies the full ground survey without later tools.
The credited 100% case is covered separately by the tests above.

### Taking an idle worker back to Landing Yard

This branch used an isolated copy of the 60-minute checkpoint above.
The full game ran headless at 1× with a 1280×720 window and 125% UI scale.
The earlier simulation supplied the saved crew. Both flights used the
actual boarding prompts and destination buttons. No worker was added.

1. Skip the pending Cradle scene with Back. With the Mk V already fitted,
   the closing message points to the solar map. The first live reading
   was 5,076/8,726, with Fairground at 552/552 and Landing Yard at 403/940.
2. Press E at Landing Yard. Fairground says “Pick up a robot here.”
   Choose its ordinary Fly button and let the entire flight play.
3. At Fairground press E and select Landing Yard. Right focuses
   “Fly with Scoopie” for Widget-39. Left returns to solo Fly.
   Right followed by Back closes the menu and leaves all 28 workers
   where they were.
4. Reopen the list, choose the Scoopie and confirm. The departure save
   still puts Widget-39 at Fairground, cell 77699. A midair save is
   refused. Skip after the input guard expires. The landing save and
   live crew now put Widget-39 at Landing Yard, cell 99758.
5. Quit from Pause and click Continue. The Mk III Scoopie was already
   moving to a job at home. All 28 names, models and tiers were preserved.
   The other 27 assignments matched the original checkpoint.

The route passed 44 checks. A repeat with the planting and initial
focus checks below passed all 51. The first Home button was visible
before scrolling on both openings. Both launch saves, both landing
saves and the Continue save held unique lists of unfinished planting
cells. The source profile and both planet saves matched their original
SHA-256 checksums. The smaller
[passenger tests](../../tests/test_crew_ride.gd) exercise the same
departure and landing saves with both a full flight and a skip.

### The Cradle's reply on Continue

On another copy of this checkpoint, let the ark appear before pressing
Back. The gap after the opening fade fell from 2,662 to 463 ms in two
full-game headless runs at 1×. The corresponding frame used 2,315 and
348 ms of CPU time. The new shot took 293 ms of that CPU time to build,
including Verdance, the ark and the four distant worlds. The player
regained control, the solar map reminder appeared and both the Charter
and Buried Worlds records were available. All three original save
checksums were unchanged.

The [film tests](../../tests/test_v11film.gd) also skip during the fade.
That input bypasses the set entirely. A normal reply omits the two
unseen interiors and the loose escape pod. The opening film still gets
all three sets. The timing above excludes GPU rendering and depends
on what else was running on the machine.

### Resuming the garden at this checkpoint

The accelerated crew trial left 4,116 first level credits pending among
5,479 tracked cells. This is a stress case. Ordinary play samples the
garden every second. A loaded profile that has already recorded the
credits receives none of them again.

On the same machine the first level check in the full game took 73.54 s
when each credit recalculated every bonus. Updating the running totals
reduced that check to 2.71 s. With the remaining sampling changes a
third run measured 1.53 s. These are wall times on a shared CPU. An
isolated replay verified all 4,116 promotions and the same rewards.

The [garden tests](../../tests/test_garden_save.gd) check that a pending
planting pass resumes after a save, rejects invalid cells and stops while
paused. In a separate fixed-seed run with the checkpoint's 5,479 cells,
five complete planting passes produced identical slot positions, species,
growth, serialized cells and next random draw at simulated 13 and 60 fps.
At 60 fps the median planting cost per frame was 6.5 ms.

In the third full-game run the garden took a median of 4 ms across the
first 215 live frames. The 95th percentile was 23 ms and the maximum
was 76 ms. Before dividing each two-second planting pass across frames,
the same garden had repeated 745–1,541 ms spikes. These measurements
cover garden updates alone, with rendering disabled.

### Hauling after the survey

Four independent trials each loaded that same completed slot for ten
more minutes with the revised pickup rule and seed 4471 for bale placement.
The Landing Yard crew started with 338 bales on the ground
and 12 on forks. All 338 were reachable, spread over 270 blocks at a mean
distance of 426 m from home. Bellford's wider work area still had 217
dirty blocks beyond the survey. In each trial the five Scoopies cleared
81 of them and made 100 more bales. Other yards are excluded below.

| Landing Yard haulers | Additional cubes / Parts paid | Bales per trip | Bales sold | Gross cubes per minute | Waiting | On forks |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 3 Mk III | 0 / 0 | 12 | 96 | 22.73 million | 336 | 18 |
| 3 Mk IV | 60,000 / 2,000 | 20 | 120 | 28.44 million | 300 | 30 |
| 7 Mk III | 131,252 / 2,299 | 12 | 180 | 42.67 million | 218 | 52 |
| 7 Mk IV | 191,252 / 4,299 | 20 | 200 | 47.44 million | 200 | 50 |

Each row accounts for all 450 bales. Only bales delivered to a scale
earned cubes. There were no failed routes or recorded stalls. The three
original Haul Bugs spent 1,687 of their combined 1,800 seconds driving
and delivered eight full loads. Travel time and new work explain the
queue. Four more haulers nearly doubled deliveries at the existing tier.
These are short samples from a late-game economy with all ten yards
awake. The last trip in progress can shift the comparison by a full load.

### Older streets on the Wend

At +120 minutes Landing Yard had 242 reachable bales across 196 west-bank
blocks, at most two per block. The prior priority rule needed a full load
on one east-bank block. A Mk III fork held 12. The work nearest the depot
could keep winning while old bales waited in distant streets.

Replay the +120 minute save for 30 minutes with the same random seed
(4471) for both runs. Let the three original Haul Bugs work normally.
Track a bale across checkpoints by its block, direction, contents and
value. Of the bales still waiting at +120, 71 were present at +30.

| Pickup rule | Of those 71 still waiting | New bales picked up | Bales sold | Waiting | On forks | Gross cubes |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Full east-bank pile only | 71 | 220 | 240 | 278 | 21 | 569,831,582 |
| Also cover scattered loads | 67 | 219 | 240 | 280 | 19 | 569,855,505 |

Both runs started with nine bales aboard, made 288 more, sold 20 full
loads and ended with 299 unsold. The second run picked up four long-waiting
bales including the oldest. Neither run recorded a failed route or stall.
Time on the road changed from 5,125 to 5,127 seconds across three drivers.

On every fourth full-load trip the lead home hauler can now start at
the oldest waiting bale if two full loads on that bank predate
the nearest job. The rule checks only reachable, unclaimed work. Ordinary
trips and forks already carrying bales keep their prior routes. A solo
driver skips alternate turns. [The bridge tests](../../tests/test_haul_bridge_load.gd)
cover both banks, failed routes, claims, partial loads, real delivery
and queue order after Continue.

The completed-slot trials above were also repeated with the old rule
and matching seed. On three Mk III haulers the first 12 bales in the
queue saw no pickups under the old rule and all 12 under the revised rule.
Both crews delivered 96. The two Mk IV setups also matched their controls.
With seven Mk III haulers the old rule sold 192, one more full trip than
the revised rule. At the ten-minute cutoff the revised crew had eight
more bales aboard and four more on the ground.

## Local return reports

The original flight to Garden Row showed three separate messages. At
150 m from the pad the robot report appeared during descent. On landing
the town title and a second percentage message arrived together. The
125-second visit before flying home earned money but missed the three-minute
cutoff for a report.

Replay the local trips on a fresh copy of `07_Orbit/p1` and a separate
copy of the paid Fallen Wheel save on Ochre (seed 4471, 637 s, 6/769
blocks). At the Wheel, use one copy as it stands and buy the Bot Bay,
Scoopie and Haul Bug in another. The comparison ran the real crew,
keeper and garden level ticks, local payout and arrival handlers. The
fixture checked the rocket list, simulated 9.6 seconds of flight and
placed Lumi at the pad
three seconds before landing or on the landing signal for a skip.
Durations below exclude flight time.

| Return | Prior report | New line on the title |
| --- | --- | --- |
| Garden Row, old save | 65 robot clears, sales and a separate 34% gain | 65 cleared · +673.73K cubes |
| Landing Yard after 125 s | None | 8 cleared · +103.77K cubes · +28 parts |
| Garden Row after 240 s | 7 robot clears, 174.44K cubes and a separate 2% gain | 22 cleared · +175.43K cubes · +75 parts |
| Fallen Wheel after 120 s | 1% gain | 7 cleared · +336 glass · +11 parts |
| Fallen Wheel after 240 s, keeper alone | 1% gain | 10 cleared · +452 glass · +14 parts |

The second Garden Row report included seven robot and fifteen keeper
clears. The crew sold 174,438.24 cubes of bales. The clears earned
445.50 cubes immediately and 550 cubes on the first Clean level samples.
One keeper clear happened during departure. The yard log retained it until
touchdown. The title also showed 36% clean.

Continue between a clear and its first level sample restores the pending
block from the recorded clean land. The next regular sample pays once.
Only an unread shift can include that payment. A report already shown at
touchdown cannot appear again when the level changes. Later garden growth
and stipends are separate.

The paired runs checked twelve landings against the opening log, new
sales, cleanup awards and actual Parts credits. No extra report appeared
during descent, at touchdown or on the next two nearby checks. Reading
the report never changed the wallet. [The unattended base tests](../../tests/test_unattended_base.gd)
cover both landing timings, a save and reload, assignment outside a yard,
and a 1280 × 720 title with large values.

At 1280 × 720 the title rendered one earnings line in English for both
earned examples. The same layout held 1,234 clears, 987,654,321 in local
money and 12,345 Parts on one line in German, Spanish, French, Japanese,
Brazilian Portuguese and Simplified Chinese. These were isolated title
renders at the default text size.

Older yard logs kept robot clears and sales. They did not record keeper
clears, cleanup bonuses or Parts by yard. The first return shows only
what the log contains. New work adds those details from each payment.
Walking home keeps the three-minute threshold. Interplanetary arrivals
have their own report.

## Finding the next town after orbit

The first flight still takes six working bases. Returning from Ochre or
waking a side town expands the count to all ten Verdance yards. Landing
Yard counts as awake. The rocket keeps counting lit bases while the HUD
switches to fully cleaned regions once every base is awake. Waking a town
and finishing its streets are separate milestones. Both map surveys include
the side towns in their clean count once the network expands. The card
keeps six route rows and a local headline to fit the available space.
[The map test](../../tests/test_v5map.gd) checks a clean side town both
there and from Landing Yard, including overlapping and empty regions.

In the [picker input test](../../tests/test_rocket_picker_input.gd), open
the rocket at a far pad with Lake Light marked as the next survey stop.
Enter or A picks Lake Light. Up goes to Home. Cancel and reopen with no
survey and Home has focus. The [hub tests](../../tests/test_hub_plan.gd)
also check the steps from 6/6 to 6/10 through 10/10. These are staged
controller and keyboard checks.

In a separate 4× scripted replay from an earned Stack Works save, Lumi
returned immediately from Ochre with 1,353 of 8,726 blocks cleared, 39
robots and another Scoopie in assembly. The guide recorded zero faults.
The Landing Yard radio showed 94 clears, +1M cubes and +274 Parts in a
single message. It reports work since the last yard visit, including work
before launch from Stack Works. No second payment is due on landing.

![Landing Yard earnings in the radio panel](../progress/verdance_return_radio.png)

This is an isolated Godot render of the replay totals at 1280 × 720. Check
the complete amounts in each language and the blue cube on a sale. A shift
with Parts and no sale uses a gold gear. On a narrow screen with extra
large subtitles, let each page finish. The [radio tests](../../tests/test_subtitle_place.gd)
cover refreshing the totals while waiting and reading the last amount
after a long first page. Board during a page and it resumes after the
flight. Board during fade-out and the next unread page comes first.
Neither spends another radio turn. A first-time player's route and pace still need
a playtest.
