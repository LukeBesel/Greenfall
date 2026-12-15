# Lumi’s first job on Ochre

Use a copy of an earned Mk V profile from [First orbit](first_orbit.md).
Keep the original Verdance saves and the profile together. At the Old Haul
Depot, spend a moment on the pad before moving. Check the first job and
try an immediate return on separate copies.

## What to check

1. WREN tells Lumi that the pad can take him back to Verdance at any time.
   The rocket should offer that flight at zero local progress. The miners’
   site closure notice goes into the Codex.
2. The first job is to clean three hexes. Given Lift Strength II, Juno
   should point out a block right away. Follow the light, scoop, press a
   bale and watch the local crew. Three Scoopies and one Haul Bug work
   this yard. A pilot who skipped Lift can still use the crew. If no nearby
   block can be finished by hand, the workbench offers Lift.
3. After the third clear, empty any outstanding load. Follow Juno back to
   the rocket and choose The Fallen Wheel. The digger can grind slag. Clear
   six local hexes, build a workbench and wake the wheel.
4. Buy a further tread level with Glass. Return to Verdance and use Continue
   twice. Check the new level, the original cube balance and the original
   purchase count on Verdance. Fly back to Ochre and check that the
   upgrade cost came out of the Glass balance exactly once.

## Earned flight observations

Two runs started from copies of the same paid Mk V checkpoint with 16
robots on Verdance. Each landed at an unvisited Old Haul Depot. For each
sample, take the six rings around Lumi on the pad and count materialized
dirty land at hub zero, excluding locked and water tiles. Apply
`Pace.hex_clearable` separately for each Lift class. The number of loaded
tiles can vary between runs.

| Sample | Lift 0 | Lift I | Lift II | Gear at touchdown |
| --- | --- | --- | --- | --- |
| Earlier flight, 8.3 seconds | 0 of 70 | 0 of 70 | 70 of 70 | Lift 0. The two purchases cost 550 Glass. |
| With carried equipment, 8.2 seconds | 0 of 66 | 0 of 66 | 66 of 66 | Lift II. The guide marked a block immediately. |

The second landing save contained Baler 1, Lift Strength 2, Chest Size 6,
Scoop Size 3, Scoop Speed 5, Scoop Width 3 and Tread Speed 2. Capacity was
45.36 with the local modifiers. Before the radio order changed, WREN
explained the free return 15.8 seconds into the new slot at normal speed.
Juno took over at 23.3 seconds. The Codex notice had gone first.
All four local workers were active 6–21 metres from the player at the
first sample. Their centres were outside the initial camera view. Keep the
crew count on the touchdown strip. At the rocket handoff a Scoopie and the
Haul Bug were in view. These are headless camera checks. Verify actual
occlusion separately in a rendered scene.

The cleanup used movement, scoop and press controls at 4× simulation speed.
The crew earned the first clear and the card advanced after three clears.
Juno named The Fallen Wheel at 105.1 seconds of game time and the marker
matched the parked rocket. Lumi pressed 11 bales, including eight perfect
ones, and sold none by hand. The crew pressed nine. The save recorded
5.73 Glass in crew sales and 493.35 Glass from notes. Total Glass rose
from 4,000 to 5,004.33 and Parts from 5,837 to 5,990 with no purchases.

The first field bench and wake together cost 750 Glass and 30 Parts.
Reserving that much from the initial kit leaves 3,250 Glass. A further
tread level cost 135, the next chest level 486, cooling 800 and Auto
Bale 2,500. The pilot can afford cooling and another chest level while
keeping the wake money. Buying cooling and Auto Bale together would leave
the pilot 50 Glass short until more cleanup pays out.

### Welcome and checkpoint timing

For the radio check, start the stopwatch on the inbound `HubHop.hopped`
signal. Stay on the pad. Count a line when the title has released the
bar and the visible subtitle panel reaches 75% opacity. Check the work
card separately. Look for the free return, then Juno’s local instructions.
The closure notice should already be in the Codex when the pilot gains
control. If Lumi finishes the job early, the optional notice can stay
in the journal without interrupting the next instruction.

The headless #218 replay ran both flights at 1× from the earned Mk V
save. The landing checkpoint and controls were available on the signal
frame. The card already named the three hexes and pointed 36.8 m to a
block. All 54 loaded blocks in the six rings were clearable with Lift II.
WREN’s return directions crossed the opacity threshold at +5.2 seconds
and finished at +11.1. Juno explained the carried tools and selling
bales for glass at +12.8. The optional Codex notice followed at +20.2.

After 25 seconds on the pad, the pilot selected Verdance without doing
any local work. The landing restored all 16 robots and the wallet.
The card offered 20,000 cubes and 50 Parts for taking Verdance from
15.16% to 16%. The rocket could already fly back to Ochre.

The departure save already held 163 clears and 1.54 million cubes on
the Landing Yard crew’s log. That shift spanned about 87 minutes across
the earlier base visits. The wallet grew by about 171,525 cubes between
the departure and return checkpoints. A yard report should name the
last visit, leave the balance alone and stay read on Continue. The
[return test](../../tests/test_unattended_base.gd) checks that a short
shift or an existing planet-wide report keeps this extra line quiet.

On the 1× repeat the yard report cleared from the landing save and
appeared at +2.4 seconds. WREN welcomed Lumi at +10.1. Juno explained
the optional cleanup at +17.3. Pause, Quit and Continue kept the
16% target, all 16 robots, the free flight and the Ochre memo. Neither
the welcome nor the report repeated in the nine seconds after Continue.

The archived #07 save has 4.5 seconds on Ochre’s local play clock at the
checkpoint. That value dates the save. Its profile already records the
greeting and the memo. Two passes over a copy of that profile preserved
the entry without replaying either message.

## Continue to the Fallen Wheel

Resume the three-block save and check the 11 loose bales before boarding.
An earlier run treated the rippled sand and the gaps between the depot
buildings as solid walls. In the corrected run all 11 entered the crew
queue within four seconds. Check that the original bale values transfer
once. Each bale should remain visible until the Haul Bug picks it up.
The four workers stayed at the depot when Lumi boarded.

The replay from the first depot check to the Spring Terraces objective took
524 seconds of game time, including a steering delay at the wheel. Flight ran at 1×
and cleanup at 4×. Lumi used the open lane around the rim, cleared six
blocks and pressed 55 bales. With no local Haul Bug those new bales stayed
at the Wheel. The crew at the depot made seven sales worth 164.08 Glass
after touchdown. The workbench debited 150 Glass, then the landmark
debited 600 Glass and 30 Parts. The card pointed back to the ship and the
free flight to Verdance was still available.

Run `test_ochre_haul` to check the 11 saved positions and drive a Haul Bug
from each yard to a bale and back. Both trips should avoid solid equipment
and pay out exactly once.

For the approach, resume the Wheel landing and follow Juno’s light. The
1× headless replay steered the camera toward the visible ground marks
and used the normal forward key. The walk to the first marked block took
22.5 seconds. Lumi stayed at least 15.50 metres from the wheel centre and
made no contact with the rig, warning boards or barrels. Run
`test_glim_projection` to check the turn on the slope and the water guard.

## Optional local hauler

Repeat the flight from Verdance on a fresh copy. The kit’s Haul Bug
unlocks its plans at the depot without a separate announcement. Skimmer
plans still need a local unlock. The paid Mk V replay landed with the
Haul Bug plans and a level-one depot. In the earlier hauler test, before
the welcome changed, the Codex notice came first at 7.4 seconds, WREN’s
return instructions at 17.2 and Juno’s first job at 24.6. The walk around
the rig took 18.4 seconds at 1× with no contacts.

Press loose bales at the Wheel and leave them clear of the pads. Juno
suggested a local crew once, 1.1 seconds after the first block cleared.
At two of six blocks, the depot crew could reach none of the 18 loose
bales. Build a Bot Bay here for 450 Glass and 20 Parts, then hire the
second Haul Bug for 540 Glass and 48 Parts. The local crew took all 18
into its queue and the first delivery paid 163.11 Glass. The next block
stayed marked. Cleanup and purchasing ran at 4×. In `test_glim_guide`,
check that the suggestion disappears with even one unit short of the
combined crew, bench and wake costs of 1,740 Glass and 98 Parts.

## Through the Spring Terraces

Continue from the paid Wheel with no local hires. Fly to Spring Terraces,
follow Juno through the three garden walls and head for the marked block.
The 1× flight from the Wheel took 25 seconds. In the first guided replay
Lumi reached the block in 32 seconds without touching the ship or a wall.
The six clears took 421 game seconds from the first marker, including
the walk. Cleanup ran at 4×. Lumi pressed 56 bales and the longest gap
between clears was 71 seconds. While Lumi worked here the Wheel advanced
from 6 to 23 clean blocks on its own. The depot crew sold five bales for
262.12 Glass.

Follow the marks back to the bench spot. Pay 150 Glass to build it and
check the turn around the new solid workbench. The Spring Dome accepts
2,400 Glass and 42 Parts from the inner bed within 11 metres of its
console. Run `test_glim_projection` with the parked Mk V, the actual
terrace gates and the newly fitted bench.

On a fresh Continue from the six clears the 1× walk back took 48.9
seconds. Loose bales slowed Lumi on the outer slope. Two marks led
around the bench to the Dome prompt in another 1.1 seconds. Pressing
interact from 9.9 metres paid the listed price. WREN spoke about the
wind pump. After the 1,500 Glass reward appeared, Juno suggested waking
Bench Cut for 200 Parts. The 10% card kept its cleanup marker and
the advice to fly while other bases work.

Walk back to the rocket and choose Bench Cut before the survey reaches
550 blocks. In the paid trial Ochre had 65 of 5,499 blocks cleared
after touchdown. Juno pointed to a local block by the Wind Pump.
Check for one card showing 0 of 6 and a free flight back to Verdance.
In `test_hub_plan`, leave before building the bench and return. The
six local clears should still count. Waking the Wind Pump pays 200
Parts once. When the survey reaches 10%, the next unpaid job takes
over, even for a pilot who already reached Mirror Field.

## From the Wind Pump back to Verdance

Continue the same paid Bench Cut landing. The first walk to a marked
block took 17.4 seconds at 1×. All six clears including that walk took
408 game seconds, with cleanup at 4×. Lumi pressed 55 bales. The longest
interval between clears was 74.7 seconds. Spring advanced from 6 to 23
clean blocks and the Wheel from 23 to 45 while Lumi worked. Old Haul
Depot sold four bales for 732.50 Glass.

The walk back to the bench spot took 44.6 seconds at 1×. Pay 150 Glass
for the bench and follow Juno to the Wind Pump. It charged 9,600 Glass
and 59 Parts, awarded 200 Parts once and returned to the survey at
125 of 550 blocks. The next Old Haul Depot bale earned 641.56 Glass.
That sale reflects the new 3.5× trade increase across Ochre.

In a separate 1× replay from the same six clears, following Juno to the
bench took 43.9 seconds and the pump took a further 2.6 seconds. With no
local hauler and too little Glass for the mirrors, Juno explained the
new prices once. Follow the marks past the repaired truck. The survey
switched from block 73269 to 73860 as Lumi passed the quarry exit.
Reaching the marked block took 56.1 seconds. Pick up a freshly pressed
bale and check that the marks switch to the local scale. The walk back
took 44.2 seconds and the scale paid 969.80 Glass exactly once. The
survey resumed immediately. The walk probe logged a stale miss at the
last stride. It sampled 1.75 m just before Lumi unloaded inside the
1.70 m pad at 1.60 m. No fallback movement was used.

In `test_glim_projection`, keep the first block marked to check the
longer route behind the quarry wall too. Before repair, the ordinary
land route leads to the bench. After repair the extra front wheel on
the truck narrows the lane. Check that the marks go around the truck
with room for Lumi and that the ordinary route still handles the cliffs
beyond the quarry apron.

Take the rocket to Verdance with both crews on duty. After 1,747 seconds
of play on Ochre the 16 robots on Verdance earned 31,725.63 cubes and
cleaned 253 blocks. Both amounts matched the landing estimate. Verdance
went from 1,323 to 1,576 of 8,726 blocks and offered 19% next. After
154 seconds there, Ochre’s four robots had a projected two blocks and
66.69 Glass. Both flights remained free. In `test_remote_progress`,
leave the Telescope open through the 120 second minimum and a care
package. Reopen it after a long stay. The view and the landing estimate
should agree, even after a crew has cleared all reachable ground.

### Balance check

Keep the active trade bonus and away rates separate. The measured
away rates were about 26 Glass per minute on Ochre and 1,090 cubes per
minute on Verdance. With 29,563 Glass after the pump, the next decision
is how to cover 8,587 Glass for the bench and mirrors. That takes about
nine similar manual sales or 14 sales like the depot crew’s last one.
The 4,000 Glass from the mirrors arrives after the repair. The next
bench and Truck Stop OH-7 cost 200,150 Glass and 60 Parts. The
[Deep Drill replay](ochre_drill.md) compares paid crews and hand sales
through the truck and two optional stops. A free visit to Verdance
should reward the player without turning repeated planet changes into
the fastest way to fund repairs.

## Equipment and local progress

All 17 personal upgrades in [upgrades.json](../../data/upgrades.json) use
`travels`. On departure the profile records each tool’s highest paid
level, capped at its configured maximum. Visiting a slot with a higher
local level keeps that level. A pre-change save contributes its levels
when the pilot next leaves it, including through the title picker.

The workbench shows fully fitted tools as done even if this yard still
needs a higher base level to sell them. A partly improved Magnet Arm
keeps working while its next level waits for the local Workshop. Research,
yard machinery, local money and robot training keep their own rules.
Rich Salvage and local research can still change the effective chest capacity.
Check the equipment level as well as the displayed stat.

Use the GUT suites `test_campaign_parts` and `test_climate_upgrades` to
check compressed saves, old slots, maximum levels, bench states and profile
isolation. A fresh pilot still starts with the small chest and no Baler.
In `test_cradle_mode`, verify
that visiting named planets never advances Seed Mission. Only extra worlds
grown from the vault earn that badge. Existing badges retain their dates.
