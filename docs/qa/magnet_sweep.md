# Magnet Arm and the tenth sale

At Landing Yard, **Magnet Arm I cleared all 97 pieces in the centre of a dense street in one pass**. Without it, Lumi left 20 pieces, one partly lifted. The arm took almost ten more seconds to cross the street because Lumi kept stopping to work and press bales. Buy it to avoid walking back for missed pieces. Scoop Size takes more pieces at once, Chest Size reduces stops to press, and a second Haul Bug helps when bales pile up.

These checks used Godot 4.7.2 on Linux, headless, on 12 December 2026. Times are scripted game seconds. The driver knows where to aim and when to press. Player timings will vary.

## A crew bale at Landing Yard

The [normal-speed route](../archive/PACING_2026-12-13.md#normal-speed-input-walk--december-1112-central) used Verdance seed 4471. Personal sales stood at nine from the first hire through the first automatic delivery. Three controller input runs had 10, 14 and 14 personal sales by the first hire. A fourth run timing the presses made 24 of 25 bales Perfect and sold 16.

The [guide test](../../tests/test_glim_guide.gd) covers Juno's pickup cue before the first Haul Bug. Juno mentions the tenth sale only when Lumi can pick up a crew bale and needs exactly one sale for that unfinished goal. She uses the normal pickup line at other counts. Hiring a Haul Bug retires the cue.

A copy of the earned save at 20.8 game minutes already had two Scoopies and one Haul Bug. To check the sale itself, Lumi walked from the Bot Bay to a crew bale on block 109. Pressing E picked it up. The personal count stayed at nine. Walking onto the scale issued one receipt and raised the count to ten. The trip took about 11 game seconds. The internal receipt was 1.705792 from a bale valued at 5.458535 and a starting trade factor of 0.3125.

The 80-cube goal reward was still pending at the bridge repair prompt. Earlier goals have to complete first. The [goal test](../../tests/test_route_goals.gd) checks that the eventual payment happens once through Continue.

## Paying for the arm

From 2,733 cubes and 156 Parts, Lumi bought the Workshop for 1,500 cubes and 80 Parts. Nine tool purchases cost another 1,101 cubes. Lift Strength II and Scoop Width III unlocked Magnet Arm I. The rest of the loadout was Scoop Speed II, Chest Size III, Scoop Size I and the Baler. Sales and other income continued between clicks.

Only the west-bank earning stretch used 2× game speed. At 21.4 game minutes Lumi had 156 cubes left. Going from 10 to 16 clean blocks took 262.6 game seconds, 45 manual presses and 10 automatic sales. The longest gap between clears was 81.4 seconds. The crew finished one more block while Lumi walked back to the bench. No cash, levels or junk were added by the driver.

| Game minutes | Spendable cubes | Choice available |
|---:|---:|---|
| 21.4 | 156 | Scoop Size II for 132 or Chest Size IV for 131 |
| 22.6 | 565 | Second Haul Bug for 540 cubes and 48 Parts |
| 23.6 | 1,259 | Magnet Arm I for 750, plus both basic tools |
| 24.6 | 1,890 | Arm, both tools and second hauler for 1,553 cubes and 48 Parts |
| 26.0 | 2,770 | Back at the bench with 229 Parts, bridge closed, empty chest and hands |

The driver kept earning between these snapshots and bought nothing until returning to the bench. The 24.6-minute balance would have been 413 cubes short of the four purchases at the old first price of 1,500. It now leaves 337 cubes and enough Parts for the bridge. The final trial clicked the price button and paid exactly 750. Levels II to VI still cost 2,850, 5,415, 10,289, 19,549 and 37,142. Existing arm levels and balances stay intact.

## Street sweep

Each trial started from a separate copy of the 26-minute save. All used normal speed, 120 Hz physics and 30 frames per game second. All 226 nearby pieces matched by block, position, volume and burial depth. No crew member was assigned to the three sampled blocks.

1. Walk to yard coordinates (−55.7, 10.8) by blocks 99785–99787. Use the camera’s right direction (0.6762, −0.3114, 0.6677) in world coordinates.
2. Hold Move Right and Scoop for 18 m to about (−72.9, 16.4). Do not steer. At 90% reserved capacity, release both inputs and press the bale button once. Resume when the bale ejects.
3. Release both inputs at the finish. Wait 0.85 seconds for the final arrivals. Count the volume in emitted bales plus what has landed in the chest. Each bite counts as one arrival. Large pieces can take several bites.

The centre strip spans 1.60 m either side of the path, the widest reach of this scoop without the arm. Times include pressing and the final wait.

| Equipment | Centre pieces fully removed | Arrivals | Perfect bales | Volume landed | Seconds | Volume/s |
|---|---:|---:|---:|---:|---:|---:|
| No arm | 77/97 | 170 | 7 | 176.314 | 24.717 | 7.13 |
| Arm I before movement correction | 85/97 | 185 | 7 | 190.923 | 25.883 | 7.38 |
| Arm I now | 97/97 | 243 | 10 | 249.753 | 34.408 | 7.26 |

The first pickup landed after 0.400–0.417 seconds. At release, 2.29 units were still airborne in each trial. All reached the chest. The revised arm collected 41.7% more per pass and 1.8% more per second than the bare scoop.

**The first 22 seconds show the tradeoff.** Lumi had travelled 16.78 m without the arm and 12.14 m with it. Both runs had made six Perfect bales. If delivered by hand at the measured Workshop rate of 0.34375, those bales would bring about 62.47 and 63.95 cubes respectively. No personal sale occurred on the street. There is little evidence here that the arm funds the next purchase sooner.

## Effect on the 15% route

The [pacing model](../../tools/verdance_pace.py) includes learning, travel and time between loads. Its default route skips the arm. For the comparison, after buying Lift Strength II in Bellford, call `Run.upgrade` three times for `scoop_width`, then once for `magnet_arm`. Each call pays for the upgrade and includes time at the bench. For the old price comparison, omit the first-price override in memory. Keep manual throughput identical across runs.

| Projected active minutes | First Scoopie | First arm | Both banks | Six bases | 15% | Mk V paid |
|---|---:|---:|---:|---:|---:|---:|
| Skip the arm | 23.1 | — | 77.7 | 197.8 | 219.6 | 220.1 |
| First arm for 1,500 | 23.1 | 73.6 | 87.4 | 206.6 | 228.1 | 228.6 |
| First arm for 750 | 23.1 | 64.9 | 78.7 | 199.3 | 220.8 | 221.3 |

The new price kept departure within two minutes of skipping the arm on six modeled routes. The other five used early haulers, early haulers plus fleet tips, 55% of production sold, 35% less manual salvage, or more exploration and five Lockers. None extended the longest gap between milestones. These projections do not assume that a single dense street represents all 1,330 qualifying blocks.

The [in-engine departure test](../../tests/test_verdance_departure.gd) uses a smaller globe and charges ten seconds between loads. In a separate run of its active branch, the same four purchases were added after Lift II. The test takes bites directly, so the arm offered no collection benefit. Starting after the opening crew's 120-second work interval, the active route paid Mk V after 163 simulated minutes without these purchases and 171 with them. The latter had 1,306 of 8,680 blocks clean and all six bases awake. Its slower result shows the cost of earning the upgrades on this particular route.

## Loose pieces behind Lumi

A stationary scoop accepts a piece up to 0.30 m behind its mouth. The old arm stopped at about 0.50 m. The [sphere test](../../tests/test_magnet_sweep.gd) starts a loose piece 2 m away and checks 360 one-degree headings for two seconds. At both 60 and 120 Hz, 255 headings worked before, with the last at 0.917 seconds. Settling within 0.25 m brings all 360 into reach by 1.233 seconds. Four loose pieces behind the mouth now pass through the three slots. Previously none were reachable without moving.

The street exposed a separate problem. Three pieces from block 99787 followed Lumi 12.50–14.57 m without reaching the scoop. They still counted toward their original block. The first fix compensated for the speed at which Lumi moved away from each piece up to 2.2 m/s. The same three pieces were collected after moving 2.08–2.39 m. At the finish all remaining pieces were in their own blocks, within 0.824 m of their starting points. Releasing Scoop stopped the pull.

## Faster treads at Stack Works

At Tread Speed VI, Lumi rolls at 2.208 m/s even while taking bites. With the front row clear, Tread Speed II already reaches 3.036 m/s while holding Scoop. Both can outrun a 2.2 m/s pull.

A copy of the earned Stack Works save had Tread Speed II and 39,855 cubes. The test bought Magnet Arm I for 750 cubes, then bought each higher tread level through XI from the same wallet. On a controlled curved block, the player held full forward and Scoop for four seconds at 120 Hz. The test used the game’s movement, arm and scoop. It counted pieces removed from the block, with no sales. The street started 6.6 m from the edge, with 24 embedded pieces ahead and three loose pieces about 1 m behind the scoop.

| Tread Speed | Total spent including arm | Pickups before → after | Farthest loose piece moved before → after |
|---|---:|---:|---:|
| II | 750 | 27 → 27 | 2.43 → 2.06 m |
| IV | 1,088 | 24 → 27 | 8.79 → 2.29 m |
| V | 1,392 | 24 → 27 | 8.28 → 2.40 m |
| VI | 1,848 | 24 → 27 | 7.19 → 2.51 m |
| XI | 10,863 | 24 → 27 | 4.74 → 2.66 m |

Previously, IV and V dragged all three loose pieces over the border while the original block still required them. During an ordinary sweep the arm can now close the gap as Lumi moves away. Across II, III, IV, V, VI, VIII and XI, the scoop caught all three within 0.9 seconds and none crossed the border. Repeating with the front row empty improved pickup from zero to three at every tested level.

Boosting still caps the pull at 2.2 m/s. At II and VIII, boosting through the same street picked up 24 of 27 pieces before and after. The [sphere tests](../../tests/test_magnet_sweep.gd) also cover the border itself, including a piece already outside its original block coming back in.

## Steering into the next block

On close piles, the starting treads slow to 0.322 m/s with Scoop held. Carrying three bales brings that to 0.293 m/s. The old steering rule ignored movement below 0.3 m/s, so Lumi could slide sideways without turning the scoop. A partial stick tilt produced the same problem even when empty.

The comparison loaded the earned Landing Yard and Stack Works gear on two adjacent test blocks. The loaded case bought two Carry Stack levels for 236 cubes from Landing Yard’s 2,733 and simulated three bales aboard. Neither loadout used the arm. After taking the last piece, Lumi held Scoop and steered right into an L of eight nearby pieces and three farther to the right. The headless test drove the normal input actions at 120 Hz with a fixed camera direction. A 75% stick signal gave 68.75% after the dead zone.

| Held right after the clear | Time to turn 45° before → after | Speed at 0.5 s in both runs |
|---|---:|---:|
| Landing Yard, 75% stick | 2.050 → 0.100 s | 0.221 m/s |
| Landing Yard, right key and three bales | 2.042 → 0.100 s | 0.293 m/s |
| Stack Works, 75% stick | 0.417 → 0.100 s | 1.023 m/s |

**A short tap tests control of the scoop.** At Stack Works, releasing the 75% stick after 350 ms used to leave the scoop 60° off course. After three seconds it had taken eight pieces and missed the three on the right. With the change, the same tap ended within 3° of the requested direction. The first side piece went in at 0.225 s and all eleven came in within a second. The [movement tests](../../tests/test_g9_feel.gd) check the turn, speed and steady aim after release.

At Landing Yard, the narrower scoop still needs a second pass over the wide L. Holding right continuously collects seven and leaves four off to the side. A 350 ms right tap followed by a 350 ms forward tap at 2.1 seconds cleared all eleven within three seconds. The same two taps previously collected eight at 75% stick or with three bales aboard, missing the right-hand row entirely.
