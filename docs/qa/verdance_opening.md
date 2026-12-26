# Verdance from the first bin trip to departure

These checks compare three different measurements. The [opening walk](../../tools/walk_opening.gd) drives the game through its controls. The [seeded opening test](../../tests/test_opening_pace.gd) spends real prices on a small field and counts work without walking. The [projection](../../tools/verdance_pace.py) adds assumptions about finding trash, travel and later purchases. Player timings still need a playtest.

## Fresh start from the Mac ZIP

The eac1c823 archive contains the same data used for the [round trip](verdance_reach.md#mac-package-round-trip).
The Linux release runtime opened that data on a new profile at 4× with
a 1440 × 900 viewport, a fixed 30 fps and 520 ms scripted responses.
Use `--fresh --intro --walk-opening --walk-opening-full --walk-opening-keys`
with `--walk-opening-direct --walk-opening-rhythm --walk-opening-reaction-ms=520`
and `--clarity-log --clarity-strict` in an isolated profile.

Space paused and resumed the intro. Esc skipped it and left the pause
menu closed. The script bought Chest Size first and paid for every
purchase from play. At 6.8 game minutes the first Scoopie rolled out.
The next goal was three clean blocks. The ledger showed nine dumps,
23 bales, nine sales and one clean block. All 20 answered cues earned
Perfect and the other three bales were overfull. Twelve checks compared
the guide with the card and the audit found zero faults.

The script knew the route. A new player may spend more time looking for
the bin, learning to press a bale and choosing upgrades. Compare the
first hire with the 25-minute target at normal speed. Check the physical
trackpad and X/C prompts on macOS. The Linux run displayed mouse glyphs
while accepting keyboard controls.

For a second fresh run on the same package, add `--walk-opening-crew`,
`--walk-opening-assist` and `--walk-opening-early-haul`. The second
Scoopie joined at 10.7 game minutes. Juno offered a Haul Bug at four
clean blocks and seven waiting bales. The player could afford the
400 cubes and 40 Parts. The driver sold its first load for 32.04 cubes
8.4 game seconds after leaving the Bay. At 17 game minutes, 15 crew
sales and ten clean blocks, the guide went straight to the Workshop.
The longest interval between clears after hiring was 131.5 game seconds.
The audit found no guide faults. This checks the archive on Linux.
Native Mac input, frame times and new-player pacing remain unmeasured.

### Switching to keyboard during a full load

After installing the Baler, fill the chest. While the full-chest instruction is visible, switch from a controller to keyboard. Check the timing badge and the prompt on the same load. On a Mac with the standard bindings both should show **C** at the next objective update. Switch back before the message expires. It should show the controller button without extending the hold. Pressing the bale should clear the prompt at once.

The [prompt test](../../tests/test_input_glyphs.gd) exercises the Mac binding choice for X and C on Linux. The [HUD test](../../tests/test_v3clear.gd) changes devices on the same load. Test physical trackpad and controller switching on macOS separately.

## Following the first sale on the branch

For a build after eac1c823, hold scoop over fresh scrap through a
Perfect press. Pick up the ejected bale as soon as the prompt appears.
The card should offer pickup, then delivery while the hatch closes.
A fresh load can prompt another press once the hatch closes.

Turn away as the Haul Bug makes its first sale. Within the first
0.8 seconds the label should move to the wallet in place of the rate.
Repeat on another profile and sell a bale yourself at the same time.
Your sale takes the foreground. The driver label can wait up to three
seconds for a clear view. Neither action should add a second payment.
A change of save or a hidden wallet cancels a waiting label.

If Lumi has nine scale sales and the first driver is working, open
Goals with G. Look for an optional 9/10 note below the active job.
Direct Haul Bug sales pay the crew without advancing the scale count.
Carry the tenth bale to the scale or let a conveyor feed it there.
The note should disappear. Earlier goals can still delay the reward.

Let a worker finish the tenth block off camera. Look for the same
whole-cube gain as the wallet on the green completion card. This
figure covers that block alone. An optional goal can pay separately.

On the source branch a fresh run with the same controls and timings
confirmed a labeled first sale of 32.18 cubes and a tenth-block card
showing +121 cubes. The guide went to the Workshop at 17.3 game minutes
after 17 crew sales. Thirteen checks found no guide faults. The run
checked the live HUD state in the headless engine. Separate tests cover
the optional Goals note and the short gap between sale three and the
green completion flash.

## The first purchase and hire

For a trackpad check, press the Chest Size price, drag past its edge and
release. The wallet and level should stay unchanged. Tap the price once
to buy the upgrade. Opening a paid research timer should show the refund
before any cancellation.

A December 13 headless keyboard run at 1× used a new profile with a
650 ms scripted response. It deliberately bought Scoop Speed before
Chest Size. The wallet then had four cubes. A refused Chest Size purchase
correctly said 31 more were needed, but the same number appeared in the
field after a deposit raised the wallet to eight. Check that the shortage
now stays beside the live price and updates to 27 after that deposit.

The same run showed the first cleaner's name about 23 game seconds
after hiring. The Bay hint had used the third message slot and WREN
reacted before the name appeared. On a quick hire, look for the name
first. If the player waits, Juno can still explain the Bay. Keep the
three-message limit. A fresh 4× repeat with a 520 ms delay showed
the named greeting for Pip-15 in the same tenth of a game minute as
the purchase. WREN reacted afterwards. The earlier refusal still
showed the missing 31 cubes at the bench and queued no field message.

The second Scoopie cost 203 cubes and 36 Parts at 8.3 game minutes.
The Haul Bug cost 400 cubes and 40 Parts at 11.1 minutes and sold a
load for 29.63 cubes 10.3 seconds later. Ten clears led to the Workshop
in 15.3 game minutes with zero guidance faults and no message bursts.
The script earned Perfect on 97 of 97 answered cues across 102 bales.
It reads the HUD state on every physics tick. Measure first-time player
reactions separately.

## Crew deliveries and station prices

On December 13 a fresh keyboard run took both early hires. At 4× speed
with a scripted 520 ms response, it bought the second Scoopie after two
clears and the Haul Bug after five. The first automatic sale paid 31.05
cubes. The Workshop objective appeared at 15.6 game minutes. Juno logged
zero guide faults. The script answered 85 of 88 press cues and earned
Perfect on all 85. Check the following separately in live play.

- Save with Juno’s first crew delivery at the bottom of a two-bale stack.
  Continue and sell the top bale. The scale should stay marked until the
  offered bale sells or Lumi puts it down. A staged test on a copy of
  the earned save wrote this stack in one Godot process and loaded it
  in another. Each sale counted once. The pickup line stayed heard.
- Follow the early driver tip with 400 cubes and 39 Parts. Juno should
  point out how to earn the final Part. One more Part should make the
  hire available without changing the ten-block requirement.
- Start with 809 cubes at Belt Drive level zero. Hold Max for one level,
  receive one cube and release. Pay 300, see 510 left and get a fresh
  quote for the second level. If another purchase already changed the
  level, check that the old quote simply refreshes.
- At the cleaning frontier, try to move the auto-baler to the same spot.
  The preview can take three seconds to catch up. The live check should
  always protect the 40 cubes, including after a quick second click.
- Pause a half-built Scoopie with a Haul Bug queued under Build next.
  Leave one Part less than the price plus protected savings and reload.
  Look for both the missing Part and the instruction to restart the line.

At the centre of the Wend repair pad, a ready repair takes precedence
over picking up or dropping a bale. Walk to the rim to collect the bale
first. The separate drop control still works. A headless run using
`--fresh --orbit --no-intro --walk-bellford --walk-bellford-load`
staged the bank cleanup, Parts and cargo. E left the bridge closed
one Part short, then opened it for the exact price. Lumi carried the
same bale over the river and back. The save recorded the repair.

## Keyboard opening after the Mac export

On the branch after f3444fd5, check the approach to the broken workbench.
WASD changes to E only within reach. Back away without repairing it and
the movement keys should return without a green completion flash. Repeat
while WREN speaks. The controller shows the forward binding, then Interact.
Only the repair itself should move the checklist to the scoop.

Add `--walk-opening-keys` to the full, direct crew walk with assist, early
haul, rhythm and `--walk-opening-reaction-ms=520`. A fresh December 13
headless run used Linux at 1440 × 900, 30 fixed frames per second and 4×
simulation. It sent X and C for harvest and clicked purchases. Linux
continued to label the mouse buttons. The script samples the HUD's live
press state and waits before releasing X, then presses C. It does not
measure rendered frames or a person's response to a prompt.

The first run earned Perfect on 75 of 103 answered cues. On the 28 misses,
the next bite was 450–517 ms away when the script saw the cue. The manual
pause on entering the band now lasts at least 740 ms when there is room
for another bite. A new held-scoop prompt needs 600 ms left. Automatic
pressing, the Perfect band and the payout are unchanged.

The repeat earned Perfect on 97 of 97 answered cues and 98 of 102 total
bales. The first chest upgrade took one unload and 21.4 game seconds.
The script bought a Haul Bug at 655.6 game seconds. Its first delivery
paid 31.09 cubes. The run reached the Workshop objective at 17.2 game
minutes with ten clears and zero guidance faults. The runs used fresh
profiles, so the difference in total bales is not an estimate of player
speed.

A second fresh run used the controller with a 320 ms delay and held off
on the driver until the required Haul Bug step. The opening switched from
the left stick to A at the bench. The script hit 104 of 104 answered
cues, paid for the driver after ten clears, saw the first sale and
finished at 17.4 game minutes. Both routes reported zero guide faults.

Carry a stack during tower construction, Juno's repair, the Haul Bug
hire and the Workshop upgrade. Let one delivery cover the bill. Even if
Lumi passes heavy scrap, check that the remaining bale leads to the
scale. Empty hands should restore the intended purchase row. Before the
driver plans unlock, the objective still points to cleanup.

In the Fabricator, queue a Haul Bug under **Build next** while one Part
short of the protected balance. Set its automatic share to zero or let
the last job disappear. The main panel should keep the shortfall and
explain where to cancel the explicit order. Cancel, earn the last Part
and verify the driver costs nothing. A normal eligible order should
still explain automatic restart.

## Playing on a MacBook

Start in a fresh slot. Check the X prompt on the checklist, hold X until
the scoop starts and release it. After buying the Baler, press C in the
Perfect band. The chest should make one bale. Both mouse buttons still
work. Rebind the primary input for each action and check the checklist and
timing badge. Connect a controller and confirm both prompts switch again.

Use two fingers and pinch to zoom in the yard and on the globe. Turn the
globe and find Lumi. Close the map and check the yard camera returns to
the original distance. The keyboard check confirmed that holding X starts
the scoop, releasing X stops it and tapping C makes one bale. It uses a
staged Baler and supplies metal if the chest is empty. The December 13 [input](../../tools/walk_input.gd)
and [globe](../../tools/walk_map.gd) checks sent trackpad events at
1440 × 900 on Linux. The globe counted each gesture once. Finder launch,
physical input and Metal performance still need a Mac.

In Command view, pan with WASD, then aim with the trackpad. Press V on a
dirty block and check the robot's name. Press again on the same block.
The existing assignment should hold and the heading should explain why.
Try a clean block and an inaccessible one. Leave Command view and check
that V opens Lens again. On a controller, check right-stick click, then
remap Lens to a paint button and verify that painting still works.
The [Command tests](../../tests/test_v8bot.gd) exercise these inputs with
a staged crew. The layout audit runs keyboard, PlayStation and named
worker replies with an event active at five resolutions and four scales.

### Slow trackpad movement and the map

In Command view, pan with W and then move the pointer slowly toward a
different dirty block. The outline should follow that block. Use X to
paint and C to erase, then V to send a worker. Check the new target
after each action. A small motion back and forth should leave the
reticle centered. A click should select the pointer location immediately.

Assign = and − to Zoom in and Zoom out in Settings. Check both keys
in the yard and on the globe, first on a new profile and again after
turning the globe. The map should show the new keys. One press changes
the globe by one step. Closing the map should reveal the original yard
view. Try this alongside pinch, scroll and finding Lumi.

The English HUD audit checked 18 subtitle placements at 1280 × 800,
1440 × 900 and 1500 × 1000 at 100%, 125% and 150%. All 18 passed with
the caption visible and the level bar out of the way. Each sample gets
a fresh speech budget. In play, lines still have to wait their turn.

### Checking the workbench on a small screen

The 720p [station audit](../../tools/audit_fabricator.gd) ran with
`--stations` in seven languages at 100%, 125% and 150%. It reached 168
controls across the 21 layouts, including Buy and Max on each of the
three station cards. The 463 checks passed.

A separate headless [layout audit](../../tools/ui_audit_run.gd) used
`--stations --route=2 --bench-all --ui-audit --ui-audit-rows` with
`--ui-audit-screens=workbench --ui-audit-sizes=1280x720,1500x1000`
and `--ui-audit-scales=1.5 --ui-audit-locales=en,de,ja`. In English,
German and Japanese the checks opened 252 of 252 rows across both
window sizes with zero reported issues. This checks geometry and focus.
Check readability on a physical display separately.

### From a press to the scale

Press the first bale over a buried Part. With the chest empty and the
bale in reach, the three-sale card and the interaction prompt should
both use the pickup button. On Mac this is E by default. A Perfect
still shows the pending bonus. Try an ordinary bale too. After pickup,
the beam should point to the scale. Dropping a bale and walking away
should leave the press lesson available for the next load.

Buy Carry Stack I after two sales. Watch the existing delivery line
for the choice to stack or sell. Walk straight to the scale once, then
try pressing another bale while carrying the first. Check that a full
stack points to the scale and both bales pay. The option should stop
appearing after five sales.

Pass a working Scoopie while cleaning. Its status should stay out of
the way of the next pickup and timed press. Pause beside it to read
what it's doing. Command view still shows the selected worker’s status.

## From the first driver to the Workshop

### Two optional hires

Use the [fresh opening settings](../archive/PACING_2026-12-13.md#a-choice-after-two-sales) without a sale tool. Add `--walk-opening-crew --walk-opening-assist --walk-opening-early-haul --walk-opening-early-partner` with subtitles enabled. The script watches Juno’s visible caption before walking to the Bot Bay for each optional hire. Leave off `--walk-opening-early-partner` to keep clearing until the three-block goal is complete. Both routes use the normal wallet, plans and crew capacity.

On a controller, press a bale as the second Scoopie becomes affordable. Check that Juno waits until the press is over, then makes one offer. Ignore it and check that the street stays marked and the Parts lesson can still play. If you accept, look for the Scoopie price button on entry and the same street after closing the Bay. The third clear should go straight to the ten-block goal. In each goal the partial fill should move during the sweep while the numeric count holds steady.

See the [two compact cards](../archive/VISUAL_AUDIT.md#december-13--first-crew-progress). The early route hit all 79 answered cues and reached the Workshop. A separate deferred run reached the same step at 16.4 minutes with 98 of 99 hits. It failed the rhythm check. A 93.98% load showed the button when Scoop resumed with zero time before the next bite. After the 320 ms reaction, the load was already at 101.16%.

Repeat the [press handoff](../../tests/test_bale_handoff.gd) with a load in the Perfect band and a piece in flight. Let go of Scoop and watch for the button. Press Scoop again near litter. A pickup can now happen immediately, so the old button should disappear. The check still reports the actual grade. A continuous hold keeps the existing countdown. The grade boundaries, pickup interval and reaction setting are unchanged.

After the prompt fix, the deferred route reached the Workshop at 16.7 minutes and hit all 95 answered cues. It still made five overfull bales. Continue from a copy with `--walk-opening-garden --walk-opening-garden-tools` in place of the crew options. The [second leg](../archive/PACING_2026-12-13.md#from-a-delayed-hire-to-a-second-crew) hit 236 of 236 cues through the Windpump.

### Earning the bridge repair

After buying the Workshop, leave the Wend repair one Part short. Send a
bale into the Recycler with the bridge card on screen. Check that [the
automatic payout](../../tests/test_guide_clarity.gd) replaces the dig hint
with the repair quote and sends the next beam to the bridge controls.
The repair still waits for the player's input.

### A second driver on the return crossing

On the workbench, check the Workshop's two effects separately. The
scale bonus moves from +0% to +10%. Each crew can grow from three to
five robots. Sell a manual bale and a crew bale on the same Haul Bug.
The driver delivers the manual bale at the scale price and sells the
crew bale directly at the trade rate. At an outpost scale both bales
use that station's rate.

A scripted keyboard run on December 13 loaded a copy of the earned
17.3-minute Workshop save on Linux at 4×. It bought Lift Strength II,
Scoop Speed II and Chest Size III before the bridge. It took 296.4 game
seconds to clear the west approach and 746.9 more to clear the east.
The east leg included a story cutscene, 67 pressed bales and six
driver deliveries. Back near home, 89 bales awaited pickup. The script
bought a second Haul Bug, then more tools. The home crew made 11 sales
while Lumi finished the west bank and seven during the walk to Garden Row.

Check Juno's new suggestion on a repeat. The local scale offer has
priority at the ramp. On a regular west block, with a backlog and
exactly one driver, Juno can suggest another. The route stays on the
street and hiring is optional. For this save the check covers all
six bills below.

| Purchase | Cubes | Parts |
| --- | ---: | ---: |
| Second home Haul Bug | 540 | 48 |
| Garden Row workbench | 150 | 0 |
| Garden Row Bot Bay | 450 | 20 |
| Garden Row Scoopie | 274 | 44 |
| Garden Row Haul Bug after the home hire | 729 | 58 |
| Windpump | 600 | 30 |
| Total | 2,743 | 200 |

The scripted run reached Garden Row at 53.6 game minutes. The first
local driver sold a load 51 game seconds after the hire. At 59.6 game
minutes the local crew had made six sales and the Windpump was awake.
The save kept both crews and pointed to the shuttle. The guide logged
no faults. These measurements predate the new suggestion. They show
what the script could afford, not how a new player responds to advice.

Try with one Part less, then one cube less. In each case the optional
hire suggestion should stay silent. This budget controls advice only.
It never locks the wallet or places an automatic order.

### Passing the east bank shops

Two December 13 replays continued separate copies of the same ten-block
save at 17.2 game minutes. Each bought the Workshop and tools, then spent
the 25 Parts for the repair. These are scripted timings at 4×, with a
320 ms reaction setting. The walker hit every press it answered.

| Checkpoint | First replay | After the street and crew changes |
| --- | ---: | ---: |
| Bridge repaired, game minutes | 22.1 | 22.5 |
| Time to first east block | 154.8 s | 153.8 s |
| Time to nine east blocks | 638.5 s | 632.6 s |
| Bales pressed during those nine clears | 68 | 67 |
| Both banks paid, game minutes | 45.0 | 44.7 |

In the first replay, the eighth clear took 98.1 seconds, with 12 pickups
and no new press. The walker tried to squeeze between a wall and the
river in both directions. The second run chose different piles, so it
cannot measure the effect of moving that wall. The [street test](../../tests/test_bellford_crew.gd)
uses the actual new-game river cut. The first shop fails the setback and
the next shop stays. At street level, check the gap around (245, −30)
in yard metres. Walk north from the air conditioner to the pile and back.
In a separate 1× test with a staged starting position and empty hands,
stick input took Lumi roughly 20 metres north through the gap in 4.62 seconds
and back in 4.88 seconds. Neither leg entered the water.

The first trip continued on foot without boost, reaching Garden Row at
50.3 game minutes. A paid local Scoopie and Haul Bug made their first sale
in 50 game seconds. The Windpump gave up the coil at 56.1 minutes with
five local sales and 40 home sales since loading. The travel leg used
keyboard steering even though the cleanup used the controller. For the
stick route, add `--walk-travel-pad --walk-journey-boost --walk-journey-scale=1`.
The first attempt with these flags sent conflicting releases to the same
axis and stopped among street furniture after 44.5 seconds. After sending
a single signed value per stick axis, a copy of the 45.1-minute autosave
reached the Garden Row arrival trigger in 80.8 game seconds at 1×, with
no three-second stalls and two sales back home. Lumi covered 1,621 m.
The card measured 1,805 m to the pad at the start. Entering the town
counts as arrival before reaching the pad itself.

The same controller continued cleanup at 4×, installed the local bench
and Bay, and hired both robots. The driver sold the first load for 1.69
cubes. At 52.3 game minutes the Windpump was working, the new crew had
made six sales, and the rocket was the active job. The profile saved with
18,873 cubes and 1,658 Parts. This route used the earlier wake gift rules.

Continue at the Windpump with `--walk-opening-gantry` in place of the
Garden Row flags. The 4× replay paid 2,000 cubes and 100 Parts for the
rocket, boarded and reached the hard landing at 53.0 game minutes. The
controller cleared four Gantry blocks, repaired the outpost and fitted
the plates at 59.7 minutes. It recorded 12 local sales, six home sales
and zero guide faults. The run checked the assembly, flight and pad
states headlessly. Check the camera and motion visually in a desktop run.

On the next Garden Row visit with the Windpump still asleep, check
that Juno's first line asks for one clear. At the final wake step the
same subtitle slot should explain that bales will be worth 3.5× as much.
The subsequent lift coil reveal still belongs to the story.

### From Gantry to all six crews

The December 13 run continued the lift coil route through each save with
`--walk-opening-route=4 --walk-opening-fabricator`, then orders 5 and 6.
The script used the controller at 4× with the 320 ms reaction setting.
Every answered press in these three legs scored Perfect. The counts are
observations from an optimized route. A first-time player still needs to
test whether the menu decisions and time between upgrades feel right.

| At the wake | Game minutes | Clean blocks | Fleet | Built automatically | Next order in progress |
| --- | ---: | ---: | ---: | ---: | --- |
| Signal Heights | 66.0 | 131 | 11 | 1 | Haul Bug 72% |
| Fairground | 74.3 | 237 | 17 | 5 | Scoopie 85% |
| Stack Works | 84.0 | 445 | 24 | 10 | Haul Bug 69% |

The table at Gantry cost 5,000 cubes and 200 Parts. Its first Bay visit
opened the paused mix. Confirm highlighted Start, and the next press
started the line. The Depot cost 9,000 cubes and 350 Parts. The line
kept savings on. Both subsequent reloads finished the paid worker once
and delivered it to the expected roster slot. The six wakes left 865
more blocks before launch at the survey size shown at Stack Works.

Three details to check in the next desktop playtest came from that run.

- At Signal Heights, the Request Board tip used to arrive before a bench
  existed. Check for it after building a bench and earning the purchase
  price, including any Parts. Buying the board first should retire the tip.
- At half charge, listen for WREN as Lumi brightens. With speech captions
  on, her line should own the slot. With captions off, the 50% notice
  should replace it.
- Two Haul Bugs had the same name at different bases. The older save
  keeps both. New workers should have distinct names in the Bay and
  delivery receipts, including automatic deliveries to a remote base.

### On the way to the scale

1. Carry a bale from the east bank with the Wend open. Follow Juno to the ramp, cross and watch the target return to the scale. Repair an east-bank outpost and repeat nearby. The working local scale should win.
2. Set the feeder to recycle every fourth bale. Back up the sale belt and try loading a second bale repeatedly. It still belongs at the scale. The next two accepted bales should go to the scale and the recycler respectively.
3. Save with a bale on the turntable and another halfway up the recycler incline. Change the routing setting before saving. Continue should retain both destinations and the next bale number. A moving bale keeps its distance. The turntable restarts its animation. Save again halfway through recycling. Continue should show the smaller bale already between the drums. Only the remaining time should elapse before one payout. With three bales in the queue, a fourth stays on the belt until a slot opens. Saves without a timer restart the cycle. Old records without a destination still load on the hopper.
4. Check the home crew report while returning from a different yard. The amount should include crew bales that the scale paid for, once each, and exclude hand deliveries. The [two-launch check](../../tools/qa_depot_resume.gd) uses a staged mixed intake and the actual Continue button. On December 13 the first launch saved two sales worth 8.75 cubes. The next launch finished the other two for a total of 31.25 cubes, four sales and 16 XP. The settled save held no cargo.
5. After eight sales, carry two bales with the Bot Bay fully funded. Juno should lead to the scale until both hands are empty, then back to the Base list. Repeat before hiring the first and second robots. Check that a recommended Haul Bug keeps its price and selected row while the stack is in hand. Watch Juno as a driver picks up a loose bale that was in the walking path.
6. Open **Workbench → Upgrades → Machines → Bale stations**. With the fourth bale going to the recycler, check the destination before a driver drops off the next load. Enter the controls with A, move down through the available machines and right to Buy Max. Press B to return to the list. Confirm that the move price changes availability after a purchase and while the baler is busy.
7. Walk between two cars, cross on the zebra stripes and repeat after the block recovers. Watch for a tyre inside a kerb, a gap Lumi cannot pass or a tree growing through a bollard. At a distant yard, approach the landmark console from the landing area. Look back through the open face of a bus shelter while hopping beneath the roof.

A fresh 4× replay after the button fix used the same 320 ms delay. It left the second Scoopie until 10.4 game minutes, hired the Haul Bug after four clears and reached the Workshop at 16.7. The first automatic delivery paid 30.11 cubes and 17 more followed. The guide logged zero faults. All 95 answered cues scored Perfect. Of the other six bales, one was Perfect and five overfilled. This was a different field. The [focused test](../../tests/test_bale_handoff.gd) repeats the exact 93.98% reservation and immediate restart.

### A clear route past the Bay

The [Fairground test](../../tests/test_sphere_move.gd) replays the pad to the east bale, its return and a clear road. Compare a stock and a fully upgraded Haul Bug at 1×, 4× and 8×. The whole body should pass the back and sides of the Bay and reach the target. The nearest post once steered the driver into the back wall. In the live yard, watch two or more trips with other workers crossing the same space.

At Landing Yard, buy Carry Stack and bring one bale to the middle
of the Bot Bay pad. Leave a second bale at the controls. **E** should
open the Bay with the first bale still in hand. Step 1.8 m to the side,
pick up the second bale and step back to the middle. Opening the Bay
should keep both bales. Close the panel and press **Q** to put down
only the top bale. The [handoff test](../../tests/test_bale_handoff.gd)
checks the prompt and the action at each position.

Start again at Landing Yard. Check the open end of the Bay as a worker rolls out, then check after a reload. Build the Locker at another base while a robot is driving past. Its mesh should rise into view with the footprint already reserved. Fly away and back. Check that the crew goes around the parked rocket and takes the short route once the pad is empty.

### Earlier opening runs

In a fresh December 13 controller walk at 4×, the first Scoopie arrived at 6.0 game minutes and the second at 10.4. The plans unlocked after four blocks. At five blocks, Juno offered the Haul Bug with 16 bales waiting. Its first sale paid 31.57 cubes 10.6 game seconds after the Bay interaction. It sold 12 more loads while Lumi finished block ten. The Workshop came next at 17.3 game minutes with zero guide faults. The script hit 80 of 80 answered cues with a 320 ms reaction setting. Two bales overfilled. Check the gap between the second and third clears with a new player. The script took nearly 158 game seconds there.

The [handoff tests](../../tests/test_crew_handoff.gd) separately cover the case where Lumi makes the pile. Try six resting bales, then five made by the crew and one by Lumi. When only one hire fits the wallet and the plans are available, look for the driver before a second cleaner. Pick one bale up and check that the count falls. Reading the offer should leave the pile untouched until a driver joins.

Two things to watch with the first crew in Landing Yard.

* Stand near the Bot Bay with a loose bale at the console. At 1.55 m the prompt and action should open the Bay for either offered hire, even while Juno marks the street. Step back to 1.8 m to pick up the bale. After the offer expires the ordinary pickup range applies again. If the driver plans arrive first, the card shows the remaining cubes and Parts. The lamp detour waits for the last sale.
* Turn away from the scale between a Haul Bug payment and the next HUD update. Look for **Haulers** beside the balance. The payment flies and counts up once. A sale that stays in view identifies the hauler at the scale. Hiding the wallet leaves the introduction for a future delivery. Check this again with a conveyor, reduced motion and after Continue. The [automated checks](../../tests/test_sale_feedback.gd) force the camera turn between frames. A live camera test still matters.

The earlier assisted replay took a detour at ten clean blocks. At 1,110.5 game seconds the marker switched to the Bot Bay for a Haul Bug that had already made at least 16 sales. It changed to the workbench at 1,112.6. The walker followed that first marker and lost about 24 seconds. The live step now counts an early second robot or driver as soon as the corresponding cleanup finishes. Without the hire, the visit to the Bay still comes next.

In the new replay the first Scoopie arrived at 6.5 game minutes and the second at 10.8. Juno offered the driver at 663.2 game seconds with four blocks clear, seven waiting bales, 754 cubes and 41 Parts. The first delivery paid 35.22 cubes. The script detected the sale 8.4 game seconds after the Bay interaction. Lumi bought Scoop Size I and Chest Size II. The next stretch included 15 home deliveries. At block ten the only recorded next step was the Workshop. The run finished at 17.2 game minutes, with 96 of 96 answered prompts hitting Perfect and zero guide faults. The walker took alternate paths around obstacles. The two runs used different loot and routes, so the time difference does not measure the impact of the fix.

Repeat the [two-sale route](../archive/PACING_2026-12-13.md#a-choice-after-two-sales) with Bale Pressure and add `--walk-opening-crew --walk-opening-assist --walk-opening-early-haul --walk-opening-haul-tools`. This uses 4× game time and scripted movement. It does not measure how long a player takes to understand the Bay or notice a first sale.

In a December 13 replay, Juno spoke just five game seconds after the
second Scoopie rolled out. Both workers were moving and neither had logged
a stall. The [assisted walk](../../tools/walk_opening_crew.gd) now records
the offer immediately and keeps scooping if either side is still travelling.
It still requires both Lumi and a cleaner to pick up trash. After 30 seconds
of work, the next offer check fails if either has yet to collect anything.

A new 4× run with a 320 ms scripted response hired the two Scoopies at
6.0 and 10.1 game minutes. At four blocks, the driver cost 400 cubes and
40 Parts. Its first sale paid 31.57 cubes. During the final stretch to ten
blocks the crew sold 17 loads. The controller reached the Workshop objective
at 17.2 minutes without a second driver prompt or a guide fault. Of the 107
bales, 101 were Perfect and six were overfull. A person still needs to time
this route.

## Saving for the next hire

Check the [compact card and Goals](../archive/VISUAL_AUDIT.md#december-13--saving-for-a-second-scoopie) with one Scoopie working. Sell a bale. Only the missing whole units should change. When cubes are covered, look for a direction to earn Parts and a single gold gear price. Once both balances are sufficient, check for the Bot Bay invitation. Keep clearing the original three hexes if desired. Buying early should count once. The Haul Bug can likewise start working before ten clears.

A fresh 4× controller walk on December 13 used the rhythm option with a 320 ms response, crew assistance and the early Haul Bug choice. It hired Scoopies at 7.0 and 9.5 game minutes and paid for the driver at 12.4 with five cleared blocks. The first automatic sale paid 28.77 cubes. The Workshop objective appeared at 17.4. All 91 answered cues earned Perfect and four bales were lumpy. The guide recorded no faults or stuck stretches. The walk preceded the last change to folding the selling tip. A replay of the earned save and the HUD tests cover that change. The script already knows where to go and how to time presses. Compare a new player's first hire with the 25-minute design target before changing prices.

## What the third sale changes

On Verdance, making at least one Perfect bale by the third sale earns the existing 40-cube Perfect goal when power comes on. Missing the timing leaves the goal available for later. The tower still costs 50 cubes and repairing Juno still needs 80 cubes and 25 Parts.

These 1× walks ran **before** the change. The last column adds 40 to the recorded wallet after the tower, then finds the first point with both currencies for Juno. It holds the original trips and finds fixed up to that point. The later balance, time and route can change once Juno is repaired.

| Walk | First purchase | Dumps | Perfect at power | Sold for Juno | Juno minute | First Scoopie minute | Pressed / sold at hire | Sales with earlier payment |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| Landing, keyboard | Scoop Speed | 21 | 1 | 9 | 5.1 | 6.5 | 19 / 9 | 9 |
| Controller 17 | Scoop Speed | 21 | 1 | 10 | 5.4 | 6.5 | 18 / 10 | 9 |
| Controller 18 | Chest Size | 9 | 2 | 14 | 4.8 | 5.9 | 21 / 14 | 9 |
| Controller 19 | Chest Size | 9 | 1 | 14 | 4.8 | 6.0 | 23 / 14 | 10 |
| Controller 20, timed | Chest Size | 9 | 3 | 16 | 5.3 | 6.5 | 25 / 16 | 9 |
| Keyboard 21k, timed | Chest Size | 9 | 3 | 16 | 5.1 | 6.4 | 24 / 16 | 8 |

Controller 19 first reached 41 cubes and 73 Parts after ten sales. Controller 20 had 39 cubes after eight and 45 cubes plus 39 Parts after nine. It answered 21 visible prompts and made 24 Perfect bales out of 25. Nine bales were still on the street at the first hire. Counting all 25 as income would erase a meaningful constraint.

Keyboard 21k answered all 18 visible prompts. It made 21 Perfect bales and three overfull ones.

Buying Chest Size immediately got the Baler at 1.6 minutes in runs 19 and 20. Buying Scoop Speed before Chest Size took until minute 3.0 in run 17. The extra bin trips also advanced salvage and XP. The runs differ in trash mix, finds and aim, so the sales counts alone cannot measure the effect of pressing skill.

## Live check after the change

[Controller 22](../archive/PACING_2026-12-13.md#reading-the-press-cue) repeated the timed Chest Size route with a fresh save on 12 December 2026. Three Perfect bales brought the wallet to 104 cubes at power, including exactly one 40-cube receipt. The tower left 54 cubes. Five further sales paid for Juno and left one cube and 37 Parts.

Juno came on at 3.4 minutes, one sale earlier than the estimate for Controller 20. The first marked block was 41% clear compared with 59% before. Finishing it took 1.3 minutes instead of 1.0. By the first hire at 5.0 minutes Lumi had pressed 21 bales and sold eight, leaving 13 unpaid. The earlier receipt is the only change priced into the historical comparison above. The fresh run also had more Parts and a slightly different junk mix.

## Finite starter field

The [GUT helper](../../tests/support/opening_pace.gd) uses Verdance seed 4471. It records grades when the bale comes out, including presses left in place. Only a scale sale earns a receipt. The two-street routes alternate loads between adjacent blocks until Juno, finish the first one without returning to the scale, then sell more loads only if still short for the Bot Bay. This approximates how work spreads across the yard. There are no buried finds or streak bonuses. The one-block cases spend the same prices while selling each bale.

| Route | Dumps | Sales at Juno | Pressed / sold at hire | Work seconds | Spendable cubes / Parts after hire |
|---|---:|---:|---:|---:|---:|
| One block, no perk | 8 | 8 | 27 / 27 | 218 | 111 / 10 |
| One block, Bale Pressure after two sales | 8 | 9 | 27 / 27 | 218 | 117 / 10 |
| One block, Carry Stack after two sales | 8 | 9 | 27 / 27 | 218 | 103 / 10 |
| One block, Scoop Speed first, held | 19 | 6 | 19 / 19 | 170 | 0 / 16 |
| Generator before Scoopie | 8 | 8 | 41 / 41 | 309 | 35 / 23 |
| Chest Size first, timed | 8 | 9 | 27 / 11 | 218 | 23 / 10 |
| Scoop Speed first, timed | 20 | 5 | 19 / 6 | 166 | 0 / 14 |
| Chest Size first, held | 8 | 14 | 32 / 20 | 267 | 3 / 27 |
| Scoop Speed first, held | 20 | 10 | 27 / 18 | 218 | 148 / 36 |

The timed Chest route needed two more sales for Parts after clearing the first block. On two streets, holding Scoop after buying Speed finished a second block while earning the Bay, explaining the higher balance. All three held cases missed Perfect on the first three bales, and the Bay still funded the hire.

With Chest Size first, two timed sales earned 11 spendable cubes, enough for Carry Stack at 8 or Bale Pressure at 10. Two held sales left only 8 spendable cubes. Pressure came into reach after sale three. In the earlier one-block test the first Perfect went unrecorded, and both the no-perk and Pressure routes took 15 sales to repair Juno. They still need 35 loads to hire because they finish the block and sell every bale.

## Effect on 15% and a paid Mk V

The regular estimate allows seven minutes for learning and shopping, 12 seconds of handling per load and a 62 m round trip per deposit with 40% boost. It charges the work and handling for a field bale without adding a sale or return trip. The Carry Stack estimate pairs returns after power and starts a fresh batch after Juno. Each route starts with its own post-hire wallet and lifetime earnings, including any early receipt. None adds another 40 cubes. The default land count of 8,864 needs 1,330 qualifying clears.

| Estimated minutes | First Scoopie | Haul Bug | Both banks | Stack Works awake | 15% | Drive paid |
|---|---:|---:|---:|---:|---:|---:|
| Regular, Bale Pressure | 23.1 | 39.1 | 77.7 | 197.8 | 219.6 | 220.1 |
| Carry Stack | 21.2 | 37.2 | 75.8 | 195.9 | 217.7 | 218.2 |
| Chest Size, timed | 20.6 | 37.6 | 75.6 | 195.8 | 217.6 | 218.1 |
| Scoop Speed, timed | 21.7 | 37.2 | 75.9 | 196.1 | 217.9 | 218.4 |
| Chest Size, held | 23.9 | 36.9 | 77.1 | 208.3 | 221.8 | 226.6 |
| Scoop Speed, held | 26.0 | 36.0 | 76.5 | 207.5 | 221.2 | 225.7 |
| Generator detour | 29.7 | 43.9 | 82.2 | 202.6 | 224.1 | 224.6 |

The regular projection still falls inside the 210–300 minute goal. The longest gap between listed purchases or completions is 16.5 minutes between the Haul Bug and the Workshop. The in-engine [departure test](../../tests/test_verdance_departure.gd) checks real prices, all six staffed bases and sale accounting on a separate 8,680-block globe. After the opening crew check, the active branch paid Mk V at +162.4 simulated minutes with 1,303 clean. Leaving the final push to the crew paid it at +168.5 with 1,396 clean. Their longest final gaps were 12.5 and 15.0 minutes.

### Where the model misses the walk

The short scenarios use 20 m trips, 80% boost, two seconds of handling per load, one minute for setup, 90% active work, early local haulers and affordable fleet tips. The short Chest projection puts the first hire at 6.4 minutes, 1.4 minutes slower than Controller 22. It needs 35 loads and 19 deposits where the actual walk needed 30 and 17.

On the [full normal-speed route](../archive/PACING_2026-12-13.md#normal-speed-input-walk--december-1112-central) the final count was 8,726 eligible blocks. Using that total and the short Speed scenario gives both banks at 47.3 minutes and Garden Row at 57.7, close to 48.4 and 58.8 observed. It puts the Haul Bug at 13.3 minutes, 7.2 minutes too early, and the drive at 152.2, 17.8 minutes late. The walk dug up Parts, did extra manual cleanup and eventually upgraded Scoopies to Mk IV. The projection stops at Mk II. The normal-speed route was earned over several builds before the early Perfect reward.

## From the Haul Bug to the Workshop

The [Workshop](../../data/hub.json) costs 1,500 cubes and 80 Parts. Both earned walks covered the cube price when the Haul Bug started. On the normal-speed route Lumi had 2,700 cubes and 156 Parts and could buy the Workshop immediately. On the accelerated route Lumi had 2,482 cubes and five Parts. After Continue the second walk dug up nine finds worth 84 Parts and covered the bill in 78 game seconds. The [walker](../../tools/walk_opening.gd) searches 150 m for a possible dig. Lumi's [starting detector](../../data/patch.json) reaches 16 m, so that time is optimistic.

While the Workshop still needs Parts, tap **F** or the **left trigger** to scan a block. Juno uses the current binding in the spoken tip. Diamonds mark metal Lumi can lift. Amber still means too heavy. A nearby buried find or bale pickup takes priority. Ordinary automatic scans keep their original markers. Check these cases with [the manual scan test](../../tests/test_guide_clarity.gd).

Lumi earns Parts on pickup, so the crew can handle sales. Ten units of metal yield three Parts, compared with 1.5 from glass and 1.2 from plastic. The normal-speed landing save recorded 62.84 Parts salvaged from 629.78 units of mixed junk, about one Part per ten units. Fractions carry over until a full Part enters the wallet. The scan spends nothing and awards nothing.

An isolated run of the [starter-field model](../../tests/support/opening_pace.gd) compared collection orders without digging. Each branch earned and spent its own money through the first Haul Bug, Lift Strength, Scoop Speed and Carry Stack. The Workshop stretch began with 377–379 cubes and four Parts. Each branch allowed ten seconds per load and six per visited block, then resumed ordinary collection once the Parts were covered.

| Pickup order | Presses to 80 Parts | Presses to afford both costs |
|---|---:|---:|
| Mixed scrap in field order | 33 | 48 |
| Metal first, then finish each block | 25 | 45 |
| Alternate metal and one other piece | 24 | 42 |
| Take only metal and move on | 14 | 27 |

The last row assumes perfect selection and visits six blocks to earn the Parts, twice as many as the first row. Walking between diamonds and leaving scattered cleanup for the crew can reduce that advantage.

### Seeing the first delivery while working

On the normal-speed walk the Haul Bug delivered six bales after 16.3 seconds, earning 12.42 cubes. The save recorded 46 bales pressed by the two Scoopies and a visible crew receipt at the scale. After Continue, the crew made another 11 sales in 277.6 game seconds while Lumi worked west of the bridge. By then the west bank had gone from ten clean blocks to 16.

With `--walk-opening-early-haul`, the first delivery paid 19.31 cubes after 20.7 seconds, with only five clean blocks. The route reached the Workshop objective 417.2 seconds later. Two subsequent save snapshots showed 46 bales hauled and 97.01 cubes earned, but neither recorded a visible crew receipt.

The [sale feedback tests](../../tests/test_sale_feedback.gd) turn the camera away for this case. The first local delivery that moves the whole counter briefly replaces its rate with the haulers' gain. An existing 0.86 plus 19.31 shows **Haulers +20**. A visible receipt at the scale takes priority, another yard reports on return, and no extra sale or XP is awarded.

**Which payment was that?** In a fresh Verdance save, leave a Scoopie to press its first bale. The one-time **Bale bonus** identifies the field notes in the wallet. The bale stays put. A driver taking it to the scale starts the rate beside the blue cube. Only sales by workers enter this rate and the upgrade wait estimate. The rate uses the last minute of active local time, with a ten-second minimum for the first sample. Manual sales, the starter kit, refunds and an away summary cannot start it. Scaled Requests still use the usual production history.

Turn away before a direct sale and repeat with a conveyor. Expect one **Haulers** introduction at the wallet or the scale. If Lumi takes a carried load over, she gets credit for the sale. Save with a load in hand and repeat on Continue. Travel away and return to check that the rate belongs to this planet. A save without the new history starts with no rate until the first paid delivery.

The three- and ten-block bars fill the next segment as Lumi works on the outlined block or a closer-to-finished neighbour. The count advances only when a block clears. Follow a Scoopie down a straight lane nearby. Look for a narrow clean strip and loose litter pulling in between actual pickups. Walking away, a sharp turn or reaching around a wall should break the strip. Cosmetic litter never pays twice.

### Using the scan on a late Request

On the normal-speed route, 5% to 15% took 38.5 game minutes and 392 presses. From the Stack Works save through the orbital return, only nine of 405 bales were mostly metal. A late [Request](../../data/events.json) can ask for 20. While that job is active, tap Scan with an empty chest, face a metal diamond up close and press a bale. The Request Board sorts one material per press. The bale counts at ejection and still needs delivery for a sale.

The [globe tests](../../tests/test_pickup_resume.gd) cover aiming at either material, scanner timing, all 20 ejections and the switch back to normal targeting. The [board tests](../../tests/test_requests_board.gd) check keyboard, Xbox and PlayStation controls.

A separate targeting probe used seed 4471, the starter model's globe, cell 900 and its six neighbours. It aimed at each of 274 pieces of metal from four directions with Lift II, 2.9 m reach and 2 m width. At 0.35 m the ordinary scoop selected metal 646 times in 1,096 attempts. The same first lock with a visible diamond selected metal 805 times. At 1.5 m the counts were 294 and 487. At 2.5 m they were 246 and 364. All 1,009 exact hits on a sample of other materials remained exact, although a miss in a crowded pile can now select a different nearby piece. These are targeting checks with fixed origins, independent of walking and camera control.

## Reproduce

Run the opening and departure tests and keep the whole log. The projection checks all opening measurements against the log and checks the regular first hire and departure windows on the default map.

```sh
godot --headless --path . -s addons/gut/gut_cmdln.gd \
  -gtest=res://tests/test_opening_pace.gd,res://tests/test_verdance_departure.gd \
  -gexit -glog=1 > /tmp/verdance-gut.log 2>&1
python3 tools/verdance_pace.py --verify-opening /tmp/verdance-gut.log --trace
python3 tools/verdance_pace.py --cells 8726
```

For archived walks recorded **before** early payment, pass the complete logs to `python3 tools/verdance_pace.py --pre-reward path/to/old-walk.log`. This reads the wallet while earning for Juno after buying the tower. The earlier 80-cube Baler trips are separate.

## Continue with thirteen unpaid bales

The Controller 22 save at 283.9 game seconds had one clean block, twelve
Perfect bales and one overfull bale. The 13 loose bales were worth 243.36 cubes
before the local sale multiplier. The restored wallet held 262.81 cubes and
78 Parts. The block was clean but waiting for its first level sample. Previously
Continue dropped that sample and the 25 cubes it paid. The next normal sample
now pays it once. Buying the Bot Bay and Scoopie leaves 107.81 cubes and
53 Parts, matching uninterrupted play.

The first Scoopie cleans. Lumi can pick up resting bales and carry them to the
scale while saving for another hire. Juno explains the current pickup button
once if a pile is in reach and the next hire still needs sales. A Haul Bug takes
over loose bales after they settle. It can collect the last partial load by
itself. In the [physical crew test](../../tests/test_crew_handoff.gd) its first
three trips collected six, six and one. Only Lumi's own deliveries count
toward manual sale goals.

Replaying the save with the real crew, wallet, hires and pickup rules
gave the following simulation times after Continue. The fixture placed Lumi
at each interaction. Times exclude menus, walking and searching for targets.
Lumi made no extra bales after the checkpoint.

| Purchases and player actions | Hired Haul Bug | First automatic sale |
| --- | ---: | ---: |
| One Scoopie, left all 13 for the Haul Bug | 984 s | 1,007 s |
| Second Scoopie, sold all 13 by hand, no digging | 1,858 s | 1,877 s |
| Same two cleaners and 13 sales, dug two finds | 841.6 s | 864.1 s |

With a single cleaner, all thirteen bales were sold within 70.5 seconds of
hiring the Haul Bug. With two, Lumi sold the first two loose bales to afford
the second Scoopie at 255 seconds. By 839 seconds the other eleven had sold.
The wallet held 433 cubes and 27 Parts against a 400-cube, 40-Part price.
The delay came from the 13 missing Parts. Two digs for five and twelve
Parts covered the shortfall. Each dig took 1.3 seconds. The first usable
dig spot was 24.9 m from the starting spot and the next was 11.9 m farther
on. This save's detector reached 17.28 m, up from the 16 m base range.
The weaker signal at the starting spot came from a different find.

Saving again after adoption preserved 211.306 units of material, the original
sale values and each bale's grade. Previously Continue rebuilt an adopted
bale with a random material and a capped fill. In a controlled recycling
test an 18-unit Perfect metal bale paid 24.1 Parts after Continue. It now
pays the same 36.6 as a loose one. The [conveyor test](../../tests/test_haul_scale.gd)
also reloads a loaded fork before it puts the bale back on the belt. Old
adopted bales retain their stored volume where present. Old fork records
only carried prices, so missing grades and materials cannot be recovered.

### Choosing the second robot after the plans arrive

The same save reached a choice at 984 seconds after Continue. One Scoopie
had helped clear eight blocks. There were 33 reachable crew bales and
13 loose player bales. The 425 cubes and 60 Parts covered either another
Scoopie (203 and 36) or a Haul Bug (400 and 40). Buying both needed 603
cubes and 76 Parts.

The table measures game seconds after the second hire. Each branch bought
the other robot as soon as the wallet covered it. The dig trials used the
same two buried finds above and included their hold times. They loaded the
nearby field for digging and excluded search, walking and menu time.
Compare the hire orders within each pair.

| Next hire | Lumi’s work | First automatic sale | Ten clean blocks | Workshop objective |
| --- | --- | ---: | ---: | ---: |
| Scoopie | None | 1,192 | 147 | 1,169.5 |
| Haul Bug | None | 23 | 292 | 292.5 |
| Scoopie | Two digs | 169.6 | 146.6 | 147.1 |
| Haul Bug | Two digs | 23.1 | 290.6 | 291.1 |

Both orders paid 30.22 cubes on the first trip. The second cleaner gets
to ten blocks sooner. The driver starts selling sooner and avoids a long
wait for Parts if Lumi leaves the crew working alone. With both digs,
the player could afford all three robots within 147 seconds either way.

The [second hire tests](../../tests/test_crew_handoff.gd) cover the
recommendation, price and selected row. The usual choice stays a Scoopie
unless the Haul Bug plans have arrived, an unclaimed local pile is
reachable and the wallet covers a driver but not both jobs. Either hire
completes this step. Only a real second Scoopie counts for the later
“Run 2 Scoopies” goal.

### Finding the Parts for the first Haul Bug

At four to nine clears the optional driver can be one Part short. In a staged test at **400 cubes and 39 Parts**, the card gives the remaining cost and keeps the cleanup count. Juno can show the metal scan when there is a useful target. Once funded, approach the Bot Bay with a loose bale on the pad. Check that the button opens the Bay under the offer, even with the beam still on the next street. Step to the rim to take the bale instead.

A second comparison branches from the same 433-cube, 27-Part balance at
839 seconds. Both runs delivered the 0.765 units of electronics still flying
toward Lumi at Continue. The chest then held 8.146 of 17 units. Neither run
dug up Parts. The old manual pulse marked all 200 scraps in the next block
the same way. Now 40 liftable metal pieces show as diamonds. Together they
hold 43.76 units of metal worth 13.13 Parts. The first sample with an
actionable tip came 4.4 m along the line to that block. The tip stayed off in
the cleared starting block because the first scanner could not reach that far.

| Order in the same block | Scoop pulses | Bales pressed | Parts after scooping | First automatic sale after hire |
| --- | ---: | ---: | ---: | ---: |
| Ordinary markers | 99 | 7 | 40 | 22 s |
| Metal diamonds first | 42 | 3 | 40 | 22 s |

The control used an automatic pulse, which gave the same markers as the
old manual pulse. Both runs followed the recorded marker order, with the
second skipping ordinary scraps. The fixture placed Lumi to aim, checked
each target for a real scoop lock, took bites and pressed at 90% fill.
These counts compare material choices in one block. They exclude travel,
aiming, pickup flight time, waiting for a new pulse and menus.
The previous scoops had already earned 0.992 toward another whole Part.
The control gained 12.315 from materials and the guided run gained 12.282.
Scans and rescans paid nothing, and the diamonds disappeared once the
balance covered the bill. Both runs spent 400 cubes and 40 Parts on the Haul Bug and
logged the same first crew credit of 10.14 cubes. The remaining balance
was 43.4989 cubes and zero Parts in both runs, before display rounding.

The [guidance tests](../../tests/test_guide_clarity.gd) cover the Bot Bay,
first Haul Bug and Workshop, including a remapped mouse button and controller
trigger. A full chest, incoming pickups filling it, a strong dig signal and
a block with only unliftable metal all suppress the diamond tip.

## Moving on from a press

On 12 December 2026 a 120 Hz input check on an unobstructed 1,840 m globe
started the press at zero and held forward. Both Shift and the left stick
button gave the same results. Times below are seconds from that press.

| Event | Before | After |
| --- | ---: | ---: |
| Bale ejected | 1.158 | 1.158 |
| First movement | 1.167 | 1.167 |
| Boost begins | 1.717 | 1.167 |
| Distance after 2.2 s with boost held | 4.82 m | 7.62 m |
| Same test carrying one bale | 4.71 m | 7.50 m |

Previously a 0.4 s boost just after ejection expired while the hatch was
closing. It now reaches 6.25 m/s and the scoop ring can return at ejection.
The distance check uses the starting streak allowance from the press.
Real players also spend some of that time aiming and reacting.

The motor comparison used tread levels 0, 2, 10 and 20. Each run started
at rest, moving straight, turning 90° or reversing. Boost lasted 0.1, 0.2,
0.4, 0.6, 1.2 or 3 s. Compare forward distance with walking alone at each
of those times and at 1 s. Previously 72 of 96 runs fell behind by more
than 5 mm in at least one sample. None did on the repeat. With stock
treads, a 0.4 s boost from rest covered 4.29 m in the first second, up
from 3.62 m, against 3.86 m walking. Sustained speed still reaches 18.4 m/s
at the start and 55.2 m/s with fully upgraded treads.

The [handoff tests](../../tests/test_bale_handoff.gd) exercise both devices.
The [movement tests](../../tests/test_sphere_move.gd) compare taps and
sustained speed, including a change of direction.

## Juno's first sweep

Pilot 29a ran the 1× controller route from a fresh save at 30 fps,
1440 × 810, in the normal follow camera. At frame 132 of the first
glowing block, the player saw 43% clean in block 99759. Juno's cyan arrow
landed within 1.5 m of four liftable pieces, the nearest 0.32 m away.
At the block center one piece was within 1.5 m, 1.27 m away.

The world target stayed put over frames 115, 120, 132, 142, 155 and 186.
The gesture was visible at the first three samples. It paused as the
player turned away and started scooping. The amber travel beacon still
leads to the mission area. The [guide tests](../../tests/test_guide_clarity.gd)
check the final piece, walls, heavy scrap and pieces pulled across an outline.

## Spending the first hire's money

Two headless 1× controller runs loaded private copies of Pilot 29a at
337.2 game seconds. The Bay was built, the starter kit was already claimed
and no robot had been hired. The wallet held 258 cubes and 68 Parts.
There were 14 unpaid bales on the ground worth 77.632 cubes in total.
The wallet retains fractions and displays spendable whole cubes.

| Optional purchase | Cost | Cubes left | Effect |
| --- | ---: | ---: | --- |
| Carry Stack I | 8 | 250 | Two bales fit on the trip to the scale. |
| Bale Pressure I | 10 | 240 | The value multiplier for new bales rises from 1 to 1.12. |
| Lift Strength I | 50 | 190 | Within 45 m of the bench, 23 more pieces were light enough to collect. |
| Scoop Speed I | 45 | 145 | The advertised pickup rate rises from 3 to 4.2 per second. |

Only the last purchase crossed the 150-cube price of the first Scoopie.
Originally the card told the player to press the interact button at the Bay
while that button would put both bales down. The marker was 12.59 m from
the scale. The 1280 × 720 repeat showed the five-cube shortfall before
buying Scoop Speed. The card and marker led to the scale with either one
or two bales in hand. The two together paid 9.372 cubes after 19.5 game
seconds. The marker returned to the Bay and the controller hired Scoopie
by 28.2 seconds, the same time as following the known route unassisted.
These are scripted input timings. No time or resources were granted.

Buying Detector Coil alone for 160 would leave a 52-cube shortfall.
The eight most valuable bales together would pay only 49.537 cubes.
Lumi would need at least nine trips without Carry Stack. This is an
estimate from the save.

A separate 1× run bought Carry Stack I, Carry Stack II and Bale Pressure I
for 8, 228 and 10 cubes. The second level's preview showed a shortfall of
128 cubes before buying Bale Pressure. Starting from 12.179 cubes, Lumi
returned to the previous pickup point and sold the old bales in loads of
three, three, three, three and two. All 14 were reachable. The last load
landed 63.2 game seconds after Continue. At 89.811 cubes the original bales
had paid exactly their pre-upgrade total.

It took 11 more Perfect bales to cover the remaining 60.189 cubes.
The driver answered all nine visible timing cues and sold each new
bale separately. A player stacking fresh bales could save trips here.
At 207.1 game seconds after Continue, Scoopie was hired, the card moved
on to three clean blocks and the wallet held 5 cubes and 57 Parts.

The cheaper detour finished with 134 cubes. It had also bought Lift I,
which let [Goals.absorb](../../story/goals.gd) pay three existing goals
at the hire. Lift I, the first clean block and five upgrades paid 30,
40 and 60 cubes. Those awards wait behind Lift I on the heavier detour.
Neither branch received the ten-sale award at the hire.

An isolated 1280 × 720 check used the real Workbench list for Carry
Stack, Bale Pressure, Lift Strength, Scoop Speed and Detector Coil. Each
purchase was affordable on its own and would make the displayed job
unaffordable. All 70 combinations of five rows, two jobs and seven
languages fit the detail area with an enabled purchase button.

The [workbench tests](../../tests/test_bench_tiers.gd) cover both prices,
safe purchases and the option to spend anyway. The [guide tests](../../tests/test_guide_clarity.gd)
check a dropped stack, a paid delivery and a shortage of Parts alone.

## Selling by hand at Gantry Works

On the earned `03_GantrySteer` route, the player cleared the station
block (61138) and spent 450 cubes and 26 Parts on the repair. After
the crane woke, a controller replay walked back out, scooped scrap,
pressed a paper bale and picked it up. The mission card and Juno sent
Lumi back to the central scale even with a working scale 8.96 m away.

We saved with that bale in hand, walked to the yard, then continued
from a separate copy and followed the new marker to the outpost.
Both branches used the same town, gear, crews and bale. Distances are
straight lines to the pad centres. Times cover the automated controller
walk from the first movement with the bale to the sale, using the 1×
game clock at 30 fixed frames per second. Human timings will vary.

| Destination | Distance | Carry time | Personal receipts | Amount credited |
| --- | ---: | ---: | ---: | ---: |
| Gantry yard | 150.71 m | 40.80 s | 1 | 147.4297 |
| Weigh Station | 8.96 m | 1.70 s | 1 | 147.4297 |

The driver also delivered one bale worth 21.4582 at the yard during the
longer walk. Counting the personal receipt at each chute separated this
from the player's sale. The outpost counter advanced only on the short
route. After the sale, guidance returned to boosting the signal tower.

The [guide checks](../../tests/test_guide_clarity.gd) cover Landing
and Gantry. The nearer scale must be working in the current town on
Lumi's bank. Loose trash still needs a bin. A walk to the next town
keeps its own guidance.

### What the station upgrades buy

A separate test loaded the same carried bale, hub, trade routes and
wallet. Each branch paid the listed prices through the outpost's
upgrade function and fed the bale into the scale. The wallet started
with 24,854 whole cubes and 1,725 Parts.

| Station | Cost of this step | Bale payment | Configured feed interval |
| --- | ---: | ---: | ---: |
| Weigh Station | Already repaired | 147.4297 | 0.16 s |
| Big Skip | 1,600 cubes and 60 Parts | 169.5441 | 0.12 s |
| Recharge Pad | 4,200 cubes and 155 Parts | 176.9156 | 0.12 s |

The 15% and 20% increases each use the basic station in the same town
as the reference. [Mixed load tests](../../tests/test_haul_scale.gd)
verify the rate at delivery, including an upgrade during the drive and
a reload with cargo aboard. [Away work](../../tests/test_remote_progress.gd)
estimates and pays for newly cleaned ground. A physical station bonus
applies only when a bale reaches that station.

At 1280 × 720 the [upgrade prompt](../../tests/test_outposts.gd) fit
on one line in all seven languages with a keyboard or a controller,
for both upgrades with and without enough funds. The widest of the
56 prompts used 874 of 1,232 available pixels.

## First workbench choices while clearing blocks

**At 55 cubes, Scoop Size I saved the most time. Chest Size II cut
the number of stops.** The earned Landing Yard route had 71 cubes left
after hiring the first Scoopie, 432 at three clean blocks and 2,700 at
ten. Each trial spent the listed amount from a fresh copy of the earned
ten-block save. Lumi started with the Baler, Chest Size I and Scoop
Speed I. The table shows final levels and additional costs.

| Purchase | Cubes | First block (s) | Three blocks (s) | Presses | Time pressing (s) | Time seeking scrap (s) |
|---|---:|---:|---:|---:|---:|---:|
| Starting gear | 0 | 117.9 | 369.0 | 73 | 85.2 | 23.2 |
| Chest Size II | 55 | 111.2 | 347.1 | 57 | 66.5 | 20.6 |
| Scoop Size I | 55 | 86.0 | 265.6 | 73 | 85.2 | 30.7 |
| Scoop Speed II | 72 | 103.2 | 324.1 | 73 | 85.2 | 29.5 |
| Chest Size II and Scoop Size I | 110 | 79.0 | 242.9 | 57 | 66.5 | 28.2 |
| Chest Size III | 140 | 109.2 | 341.8 | 46 | 53.7 | 29.0 |
| Scoop Size II | 187 | 75.6 | 229.9 | 73 | 85.2 | 30.7 |
| Scoop Speed III | 188 | 94.5 | 293.4 | 73 | 85.2 | 31.7 |
| Chest Size III, Scoop Size II and Scoop Speed II | 399 | 57.6 | 181.4 | 46 | 53.7 | 37.6 |
| Scoop Size III | 504 | 69.7 | 214.7 | 73 | 85.2 | 30.8 |

Scoop Size I needed 596 successful pulses, down from 1,062. Of the
472 extra grabs on those pulses, 273 took another bite from the same
piece and 199 reached a different one. The [workbench](../../ui/bench_lists.gd)
shows how many grabs a scoop can make. Once the Baler replaces the bin,
Chest Size explains the benefit of pressing less often.

Both descriptions fit at 1280 × 720 with either the Bot Bay or first
hire shortfall visible. The 28 combinations across seven languages
used at most three lines. The tallest detail needed 330 of 334 pixels.

**Reach and steering.** A separate check sampled 36 positions per leg
along a fixed line through the block centres. It counted each distinct
piece within the beam once, ignoring pickup rate and capacity. Of 600
pieces, 155 were in reach with the starting gear, 157 with Scoop Width I,
170 with Width III and 159 with Reach I. In the steer-to-clear runs,
those three upgrades took 371.7, 376.4 and 364.3 seconds respectively.
Tread Speed I increased the route from 226 to 284 m and took 383.1 s.
Steering decisions change which pieces Lumi passes, so these times
depend on the route. Lift I made no difference on these small-only
blocks. It becomes useful on heavier scrap beyond the starter area.

**Method and limits.** A headless test used Verdance seed 4471 on a
scaled level-4 sphere with 10 m hexes. From cell 100, it generated
starter scrap in cells 1470, 378 and 1474, totalling 1,221 volume.
Lumi started 45% of the way from cell 100 to 1470 and held Scoop
while moving, checking aim every 0.2 s and turning
toward the nearest remaining piece when the beam was empty. The game’s
motor, pickup, reservation, press and cleanup rules ran at 60 Hz. A
simulated clock delivered pickups after their normal 0.4 or 0.52 s
flight. The player pressed 320 ms after entering the Perfect band.
Every press in the table was Perfect. The test stopped at the third
clean block, leaving the last partial load in the chest.

Press time counts only the interval when the ram prevents movement.
Seeking counts time when the scoop was ready with room in the chest
but found nothing. In the 399-cube trial the longest such stretch was
3.0 seconds. No crews, scenery collisions, digging, deliveries, sales
or shopping time were simulated. These are comparisons of active tools
on a controlled street. Human timing and income need separate checks.

## First Haul Bug while Lumi visits Garden Row, 2026-12-12

A copy of the pilot 32 save on Verdance seed 4471 had one Scoopie,
three crew bales and 36 loose player bales at 474.5 game seconds.
Thirty pressings were Perfect and six were overfull. Advancing the
Scoopie with the normal crew rules for another 256 seconds unlocked
the plans. Lumi had 478 cubes and 70 Parts, enough to buy the Haul Bug
for 400 cubes and 40 Parts. All 36 pressings and 12 crew bales were
reachable when the driver joined.

The headless replay used the saved terrain, the yard's 1,992 obstacle
circles and a 30 Hz crew tick. It moved the focus to Garden Row (site 9)
and back to the Bay 120 seconds after hiring. This isolates crew travel
and streaming. It skips Lumi’s journey and the cost of opening the next
base. No currency or clears were added by the test.

| Where Lumi went | First sale | Bales sold by 120 s | Last player bale sold |
| --- | ---: | ---: | ---: |
| Stayed home | 9.6 s | 51 | 78.8 s |
| Left immediately, old route | 24.8 s | 24 | 199.0 s |
| Left immediately, shorter route | 15.5 s | 38 | 148.0 s |
| Left with two aboard, old route | 17.1 s | 30 | 176.4 s |
| Left with two aboard, shorter route | 12.0 s | 38 | 188.0 s |

The distant driver used to visit the block centre between pickups in
the same pile. It can now skip a single turn on a dry, clear stretch
of up to 25 m. Earlier pickups can change the order of later trips.
Leaving with two aboard moved eight more bales in two minutes but
delayed the final player bale by 11.6 seconds.

All trials sold 56 bales in four minutes. The 36 original pressings
matched the saved values individually and paid 204.645 cubes in total.
The first 12 crew bales paid 20.372. Eight new Scoopie bales varied
slightly in size and paid another 13.51–13.56. In the immediate
departure trial, serializing and restoring the crew with 45 waiting
and three on the forks, including a player bale, kept the same final
total of 238.582 cubes.

The [access tests](../../tests/test_bale_access.gd) cover both pickup
orders on return and a street with 60 physical bales. A driver assignment
alone no longer hides a nearby bale from Lumi. The
[route tests](../../tests/test_haul_bridge_load.gd) check travel before
payment, both bridge ramps, walls, shorelines, older layouts and missing
obstacle data.

## The first local driver

At Garden Row, press bales while clearing the first block. Hire a
Scoopie with the Bellford Haul Bug still at home. Before the Scoopie
presses its own bale, reopen the Bay. The waiting line includes the
reachable bales Lumi left on the block. The crew ledger changes only
when a driver can actually fetch them.

The [handoff test](../../tests/test_crew_handoff.gd) parks nine loose
bales outside Bellford’s reach plus one reserved bale. Expect nine with
no driver at Garden Row and zero waiting at home. Hiring the driver
dismisses the warning. The nine should appear once in the crew ledger
after the handoff. The reserved bale stays put.

After the fourth block, try the [Windpump check](../../tests/test_hub_plan.gd)
with 550 cubes, 30 Parts and a recent warning about heavy scrap. Lift II
is affordable. Carry a bale to the local scale and sell it. When the
wallet reaches 600 cubes Juno should point back to the Windpump.

In the keyboard replay from the last west-bank block, the Garden Row
driver first sold one small Scoopie bale for 1.6875 cubes. Its next
four sales delivered 19 more bales for a total of 247.907 more cubes.
The saved crew earnings matched the payments. The first sale is a
single handoff and makes a poor estimate of income per trip.

The next earned keyboard replay continued from the working Windpump
at 52.6 game minutes. It paid for the rocket, attempted orbit and
regained control beside the wreck at Gantry Works at 53.3. On the first
driver purchase the open Bay showed **11 bales · no Haul Bug**. All
11 were loose at that point. The ledger had zero. After hiring the
driver, the first local delivery came in 33 game seconds. The run
recorded 16 local sales and six at home by the time the crane fitted
the hull plates at 60.1 minutes. The following objective was to improve
the signal tower. This headless 4× replay clicked Fly, scored 43 Perfect
presses and logged zero guide faults. Check the camera and flight
animation on a desktop.

On the flight list, try both a trackpad click and the [focused confirmation
key](../../tests/test_rocket_picker_input.gd). The prompt beside Close
should switch to the controller when using a pad, and should disappear
if every destination is blocked and there is no other active button.

## Follow the named flight

After upgrading Landing Yard from Gantry Works, compare the objective
and the focused Fly button. The previous keyboard replay showed 2 / 3
immediately after the Depot purchase and clicked the destination by
name. That skipped the picker’s initial selection. The objective now
names Signal Heights and the list should put focus on its Fly button.
Up should still reach Landing Yard. Confirm with Return or the bottom
face button. Repeat with Fairground and Stack Works.

The [flight tests](../../tests/test_rocket_picker_input.gd) cover a
locked destination, Home without a route, and a survey that already
names a different destination. The [objective tests](../../tests/test_hub_plan.gd)
check the short and expanded cards and retirement on arrival. The
keyboard walker now confirms a named flight from the initial selection.

The Signal Heights save recorded a working Fabricator with one finished
worker and a Haul Bug in assembly. Continuing the keyboard route restored
92.4% progress on the paid order of 400 cubes and 40 Parts. The next
delivery placed Fuse-11 at Landing Yard in slot 11 without another debit.

While Lumi saved for the Solar Yard, the worker kept hauling. At 69.1
game minutes the card showed Fairground. The keyboard walker pressed
Return without moving focus or clicking a row. Control returned at
Fairground at 69.5 minutes. The new crew made 11 sales before the Big
Wheel woke at 74.2 minutes. Fuse-11 had hauled 18 bales back at Landing
Yard. The line had built five workers in total and the next Scoopie
was 70% complete. This was an accelerated headless replay.
