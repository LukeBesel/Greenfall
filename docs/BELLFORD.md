# Bellford and the Wend

Bellford is the starting city on Verdance. The Wend separates the Landing Yard from the east bank. Repairing its bridge lets Lumi and the crew collect rocket parts on both sides before the walk to Garden Row for the lift coil.

## The playable route

For inland Verdance worlds (`orbit.shore >= 5`), use the `starter` settings in `data/bellford.json`. The counts below come from the fresh seed 4471 survey. The objective rounds the required number of blocks up for each bank.

| Step | Requirement | Result |
|---|---|---|
| Clean the approach | 1% of 1,599 west blocks, or 16 clears | The guide points to the west bridge controls once Lumi can pay. |
| Repair the bridge | Press E at the controls with 25 Parts. | The deck opens for the player and robots. |
| Clean the east bank | 2% of 445 east blocks, or 9 clears | The guide returns to the west bank if more work remains. |
| Finish the west bank | 2% of 1,599 west blocks, or 32 cumulative clears | Both banks have supplied their parts. The next destination is Garden Row. |

The first 16 west clears count toward the final 32. On the bridge, the guide points 30 m past the exit. Once Lumi is 10 m clear of the ramp, it outlines a block far enough away to finish without switching back to the crossing arrow. Blocks that overlap the deck still count. The field places loose junk and buried Parts outside the deck on a fresh game and on Continue. A saved block retains its remaining junk volume.

When the first 16 blocks are clear, check the Parts balance. If Lumi is short, Goals suggests digging or salvaging. A manual Juno scan picks out liftable metal while the chest has room. The field prompt reports the shortage directly without queuing a second message. At 25 Parts, follow the beam back to the amber bridge diagram on the west shoulder. Pull the breaker to join the two halves. The new road rises between the piers, the lamps light up and the diagram turns mint. Continue and reduced motion show the finished deck immediately.

A funded Workshop shows its cost in cubes and Parts. The repair card keeps the 25-Part quote after the directions fold away. Both leave room for speech. When carrying a bale, follow Juno to the selected scale. Across the river, the beam leads to the ramp and across the deck before pointing at the scale. A closer working outpost on the same bank can take the bale directly.

A Haul Bug that loses its last pickup on the bridge rolls onto the west shoulder. Empty drivers take separate spaces after Continue and accept new jobs during the return. A driver with cargo still delivers the load.

Home Scoopies follow the current bank objective. They check nearby blocks for quick finishes and pick cross-river jobs by distance from the destination ramp. Player orders take priority. Haul Bugs assess pickup distances and loaded detours via the ramps. A trip from the Landing Yard to the east bank can take several minutes of game time. Lumi can buy Lift Strength II to work on heavy junk while the crew crosses.

## Layout and save compatibility

- `planet/bellford/bellford_river.gd` carves the Wend during the survey. It flows toward the nearest lake, bends beyond the straight crossing and stops short of other bases. The `river` settings control its shape and floating junk.
- `planet/bellford/bellford.gd` counts land hexes within `city_r_m` and the east town beyond that radius. It excludes water and hub ground. `TownOutskirts._east_town` builds the main street and surrounding houses.
- `planet/bellford/bellford_bridge.gd` builds the broken stubs or the restored bridge. `Patch._water_at` treats a repaired deck as land. `Bellford.bridge_fixed()` reads the saved `bellford_bridge_fixed` flag. The repair increments `bellford_bridge` once. Completing both cleanup goals sets `bellford_banks_clean`.
- A save keeps its original terrain. `orbit.bellford = 0` means no river. Earlier layouts retain the original thresholds and travel route. Use `--no-river` for a new world without the crossing.

## Breaker appearance

These [before](progress/wend_breaker_before.png) and [after](progress/wend_breaker_after.png) frames show the actual Godot bridge model on a test plane. Use them to check the gap in the diagram, lever angle and lamp color. The river, town and gameplay camera are outside this fixture.

## Verification

December 13. On a 3× input walk WREN could start while the loader still covered the city. The radio now keeps that reading time until the fade finishes. With the same accelerator, the first message followed the loader, the busiest 30 seconds held three messages, the guide recorded zero faults and the walk crossed both ways. The walk waits for the load and checks the actual field prompt before interacting. It stages the Workshop chapter, bank counts and Parts. The [earned route](archive/PACING_2026-12-13.md#from-the-second-scoopie-to-the-windpump) is a separate run.

- Run `tests/test_street_shading.gd` for the moving road, fixed approaches, lamps, controls, reduced motion and restored span.
- Run `tests/test_bellford.gd` for the river geometry and repeatable survey.
- Run `tests/test_bellford_crew.gd` for bot travel in both directions, midspan reload, the guide at both exits and junk placement before and after a save.
- Run `--fresh --orbit --no-intro --walk-bellford` for an input check of the broken crossing, early refusal, paid repair, return walk and save flags. This stages the clean counts and tests a failed payment at 24 Parts before a successful payment at exactly 25.
- For the earned route, follow the two full input runs in the [older pacing runs](archive/PACING_2026-12-13.md). The Garden Row continuation spends actual earnings and logs each bank's progress and longest gap between clears.
- `--bellford-report` prints survey counts. `--bellford-fix` opens the bridge. `--bellford-at=bridge|east|west` sets the starting point. `--bellford-view=side|high|deck|east` selects a fixed camera. `--bellford-clip` records the repair and crossing with `--write-movie`.
