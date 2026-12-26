# VISUAL AUDIT

## December 13 · Parked cars after street repair

| Quay hatchback | Cargo van |
|---|---|
| ![Hatchback with shaded seats and unlit headlamps](../progress/verdance_quay_glass.png) | ![Recessed panels and paired doors on a delivery van](../progress/verdance_cargo_doors.png) |

The glass now reflects a curved horizon. Seat shadows move behind the
window trim as the camera passes. The lamp lenses, seals and seats fade
to simpler shading at a distance. The van has two inset rear doors,
hinges, a latch and solid sides. The changes reuse existing draw batches
and parking spaces.

These are staged views in a fresh Landing Yard. The check applied the
repaired state to 84 vehicles in Godot 4.7.2, Low, software OpenGL at
1280 × 720. The inspection camera hides loose litter and the HUD.
All 29 town tests passed under OpenGL, including checks on the depth of
both doors, their centre seam and the van sides. Check the glass in
motion on Mac hardware before judging reflections at normal play speed.

## December 13 · Wreck wheel alignment

The old flat tyre effect scaled the entire rim and shifted the hub down
6 cm. It could also affect a car resting on its roof. The street generator
now keeps all four wheels on their axles and consumes the same random
draws so the next street stays in place. Missing wheels still return
when the block clears.

The [wheel regression](../../tests/test_town_life.gd) checks a seeded upright
car and an overturned one. Godot 4.7.2 with software OpenGL read back all
eight wheel transforms from the MultiMesh. Every wheel had unit scale and
a hub centre 33 cm above the chassis baseline. The pictures below predate
the change.

## December 13 · Stripped cars on blocks

Inspect the teal hatchback below. The brake discs sit in front of the wheel
arches and the sills clear the asphalt. Repairing its block replaces the
supports and hubs with four tyres. The red car stays in its parking space.

| Before the block clears | After the vehicle repair |
|---|---|
| ![Teal hatchback on blocks](../progress/verdance_stripped.png) | ![Hatchback on its wheels](../progress/verdance_refitted.png) |

These staged vehicle checks used Godot 4.7.2 on software OpenGL at 1280 × 720.
The full-distance capture exceeded the test machine's memory. The inspection
camera used a 58 m far plane, with loose litter and custom junk models
disabled. This cuts off the distant skyline in both pictures. Keep the
normal game camera for the next driving and walking checks.

## December 13 · Paint and tyre contact

In Landing Yard the teal and red pair now have plain enamel, with no rust texture on the paint, glass or wheels. The second view stages the block repair. It puts the missing wheels back on the teal car and rights the saloon behind the crossing. Both are 1280 × 720 captures from the Low preset in software OpenGL with the HUD hidden.

| Before repair | After repair |
|---|---|
| ![Teal and red cars beside the shops](../progress/verdance_paint.png) | ![The same pair after repairs](../progress/verdance_paint_restored.png) |

Outside town, check all four tyre bottoms against the triangles used for ground collisions. On dry terrain with seed 4471, four regions of radius 320 m held 371 visible field and driveway cars in 5,194 cells. Before fitting each chassis to the slope, 65 cars had a tyre more than 10 cm above or below the ground. The largest difference after fitting was about 1.2 cm. This sample excludes shore transitions and distant terrain.

## December 13 · Kerbs and crossings

A fresh Landing Yard rendered in Godot at 1280 × 720 on Low using software OpenGL. Three inspection cameras sampled pairs along the kerb with the HUD hidden. The second frame uses the same spot with just vehicle repairs staged, so the road and buildings stay in their original condition. The green van starts with no wheels and recovers all four. The red vending machine moved out of the traffic lane. Walk these gaps again with a full load during regular play.

| Abandoned | Vehicles repaired |
|---|---|
| ![Vans beside the crossing](../progress/verdance_parked_vans.png) | ![The pair after refitting the wheels](../progress/verdance_refitted_vans.png) |

[Hatchbacks by the lot](../progress/verdance_kerb.png) show space between the bumpers, a clear road stripe beside the drain cover and a rolled van in the lot. The three body lengths are 3.45, 3.90 and 4.25 metres. A new parking space needs 1.3 metres clear of other vehicle footprints after rotation. The separate field wrecks now use the same saloon and wheel geometry. These close views still show angular tyres and simple window reflections.

## December 13 · Station controls

The [controller audit](../../tools/audit_fabricator.gd) opened the Bot Bay and the Workbench in seven languages at 100%, 125% and 150% interface scale at 1280 × 720. The Bot Bay passed 6,415 checks including a pending Haul Bug behind a paid build. The second run with `--stations` passed 463 checks. The D-pad reached all 168 active station controls across the 21 layouts. The screenshot uses staged funds and the fourth bale going to the recycler. It shows the workbench in isolation.

![Workbench with the next bale headed for the recycler](../progress/verdance_stations.png)

## December 13 · Buying the Workshop and the crossing

Staged English cards captured from Godot at 1280 × 720 on Low using software OpenGL. Each is 300 pixels wide. The original base level counter is gone from the funded Workshop. The second card shows the bridge icon and the cost at the west controls. Once the directions fold, the bill stays. Both prices yield to radio dialogue.

| Workshop | West controls | After the directions fold |
|---|---|---|
| ![Workshop purchase with blue cubes and gold gears](../progress/verdance_workshop_quote.png) | ![Wend repair at the west controls](../progress/verdance_wend_quote.png) | ![Compact repair quote](../progress/verdance_wend_folded.png) |

The [earned controller walk](PACING_2026-12-13.md#from-a-delayed-hire-to-a-second-crew) exposed the missing prices in the prior build. Repeat on the live street, including the last Part arriving during Juno’s call and a different purchase reducing the balance.

## December 13 · First crew progress

Two crops from the 1280 × 720 Low preset on software OpenGL in English. These are separate staged objective cards. Each current block is 65% of the way to its clearing threshold. The cyan segment can advance with each scoop. It turns amber and increments the number only when a block clears.

| Second Scoopie | First driver |
|---|---|
| ![Two blocks cleared and the third partly swept](../progress/verdance_early_sweep.png) | ![Six blocks cleared and the seventh partly swept](../progress/verdance_crew_sweep.png) |

Repeat with a Juno line and a temporary checklist instruction. During speech the meter and count should remain. The checklist should use its own progress until the instruction ends. Check that the player can tell the active block from a completed one without expanding Goals.

## December 13 · Build speed

[Bot Bay at 1280 × 720](../progress/verdance_arm_preview.png) shows the staged controller audit with three recent deliveries. Each action has a separate symbol. The cyan line compares the current order before and after an upgrade. The amber line gives the shortfall after spending. The [audit](../../tools/audit_fabricator.gd) passed 6,310 checks at 100%, 125% and 150% across seven languages. All 357 controller stops were reachable. The capture uses a test scene and staged balance.

## Current targets

Use [Old Town](../reference/world_target.jpg) for material, sun direction, mood and depth along the river. Keep the start inland. Compare the pod, dry street, river crossing, repaired workshop and restored district in morning, day and playable night. Check loose items up close, from the usual play camera and at the LOD change. Keep amber reflections, soft haze, long shadows and bright sky detail. Avoid clipped white ground, floating piles, isolated purple markers, stacked text and unrelated screen controls.

Use [the six designs](../reference/lumi_concept.png) with [the full checklist](../LUCAS_PLAN.md). Compare Aurora, Bolt, Sprout, Pixel, Nova and Patch on the hero, Juno and active worker jobs. Capture the visor front, worn shell rear, tool action, cargo clearance, LED color, idle expression and distance model. Keep the beacon red and the silhouette readable. Check the earned appearance on a new hire, after travel and after Continue. Keep every frame tied to its build, quality preset and camera.

## December 13 · Windpump mileposts

[Facing Garden Row](../progress/verdance_windpump_road.png) · [Facing Landing Yard](../progress/verdance_yard_road.png)

These are two isolated model checks with a flat test strip in Godot 4.7.2, Compatibility Low, 1024 × 576, 100% scale and a 44° lens. The same board reads 750 m toward the Windpump and 1.0 km toward home on the 1,750 m fixture. The blades respond to a passing pilot on boost and stay still with reduced motion. The accents use paint so the road needs no power. The [headless trip](PACING_2026-12-13.md#the-road-signs-and-the-first-hull) checks the actual terrain. Look at legibility in motion and on a downhill turn beside a loaded pilot in a rendered playthrough.

## December 13 · Assembly after landing

[Bot Fabricator](../progress/verdance_paid_assembly.png) · [Build next](../progress/verdance_priority_estimate.png)

A copy of the earned 39-worker return save shows the line at Mk III, its 24 completed robots, and a Scoopie in assembly. Both views give the same paid price of 150 cubes and 30 Parts and estimate Stack Works. The wallet protects another 12,500 cubes and 300 Parts. The price comes from the purchase saved with the worker. The yard can change until dispatch. Recent deliveries gives the actual yard and the worker’s current activity.

The test opened the landing yard’s Bot Bay from a script, then switched tabs as assembly advanced from 63% to 65%. Godot 4.7.2, 1280 × 720, software OpenGL on Low, fixed morning. Separately, the [layout audit](../../tools/audit_fabricator.gd) uses four unlocked models, seven languages and three UI scales. The default view fits all four without scrolling. At larger scales, controller focus scrolls to every action and delivery. The test also queues a second model and checks the paid clock stays with the first.

## December 13 · Finding Parts in the street

[Earlier signal](../progress/verdance_survey_cost.png) · [Updated signal](../progress/verdance_salvage_readout.png) · [Garden Row orchard](../progress/verdance_orchard.png)

The same earned 8% save at Stack Works puts a rusty Part 1.8 m from Lumi against a dark street and a bright route line. A small plate separates the name and range from the street. The gear and signal bars yield their space to long translations. During a dig the same clock runs the taps, progress line and find. After a streak cools, the +15% belongs to the current bale. Empty bars disappear and the reward stays on the hopper baseline.

In Garden Row compare the [earlier view](../progress/verdance_garden_solar.png) with the new orchard behind the rocket at 57% assembly. Gaps between leafy branches now let the sky through. Existing fruit positions and the tree layout survive Continue.

Captured at 1280 × 720, Godot 4.7.2, software OpenGL on Low at 1×, morning phase fixed at 0.295. The orchard frame predates the final HUD changes. Check legibility while moving on a player’s display and verify the dig is easy to find without coaching.

## December 13 · Survey prices at Stack Works

[Haul Bug Mk III in the street](../progress/verdance_survey_cost.png) · [Controller route](PACING_2026-12-13.md#through-stack-works-and-back)

A copy of the earned 8% save shows 2.17M cubes and 3.72K Parts in the wallet. The 300 × 157 card uses the same blue cube and gold gear for the 12,000 and 700 bill. It tells the player that 12 Haul Bugs will each carry 12 bales instead of seven. The active survey still points at cleanup. Open Goals for the bonus. During the drive savings step the bill and sale or digging hint get priority.

Godot 4.7.2, 1280 × 720, Low, software OpenGL, 1×, morning phase held at 0.295. The wallet and quote fit in their own corners. The small buried-Part reading runs over dark street clutter and needs another contrast check on the move.

## December 13 · Garden Row solar rack

[Old frame at 57%](../progress/verdance_launch_assembly.png) · [Repaired frame at 57%](../progress/verdance_garden_solar.png)

Above the red seed store, the billboard rails, lamps and remaining boards now meet the supports. Six tilted solar panels use the frame after the Windpump repair. The same two legs block movement. The [geometry checks](../../tests/test_street_dressing.gd) trace the pieces back to the ground before and after repair.

The new frame comes from the paid Garden Row save at 1280 × 720 on Godot 4.7.2 Low, software OpenGL with daylight held at 0.295. A render sharing memory with the regression run stopped during assembly. A solo replay reached the flight choice and exited cleanly. The orchard crowns still have sharp polygon edges and the distant junk needs a moving hardware check.

## December 13 · Launch pad prices

[At the pad](../progress/verdance_launch_prices.png) · [Assembly at 57%](../progress/verdance_launch_assembly.png) · [Trip and crew logs](PACING_2026-12-13.md#from-the-lift-coil-to-the-big-wheel)

Garden Row on 948d27de, Godot 4.7.2, 1280 × 720, Low, software OpenGL. A copy of the earned Windpump save used controller input, morning sun held at phase 0.295 and forced frames. The blue cube and gold gear sit beside 2,000 and 100 in the 300 × 90 card and at the interaction. Payment removed the price and the button prompt. The gold meter tracks actual assembly. Crew sales can change the balance during the build. Use the individual debit records for the cost.

The capture script stopped once the rocket stood on the pad. Godot reported two resources in use at that early exit. The two headless walks continued through the crane repair and exited cleanly. Check the dark horizontal pieces above the red barn and the distant boxy tree crowns during a normal approach. Test the ridge behind the Workbench with small groups of orchard trees, keeping the marker, street and collectible ground clear.

## December 13 · Garden Row windows

[Lower foundations](../progress/verdance_garden_foundations.png) · [Windows and stone courses](../progress/verdance_garden_windows.png)

Both walks approached the Workbench from the same earned save at 1280 × 720, quality 0, OpenGL. Look left of the marker. The brick house had a blank lower wall even with the hillside fix. Its windows now line up with the upper floor. The pale house and the far right brick house have their lower panes back too. The darker ledge separates each wall from the stone below. Check the downhill face again after cleanup. The open ridge behind the marker still needs a stronger silhouette.

## December 13 · Garden Row on the slope

[Before](../progress/verdance_garden_foundations_before.png) · [Lower foundations](../progress/verdance_garden_foundations.png) · [At the Bot Bay](../progress/verdance_garden_bay.png)

Compare the pale house with the dark roof and the brick house beside it. The concrete under both could add almost a storey on a shallow slope. One and two storey homes now sit closer to the bank and each wall sets its own window heights. The concrete is still visible on the downhill side, and the lower brick wall left of the marker looks bare. Revisit it after cleanup.

Both walks started from copies of the [52.2-minute save](PACING_2026-12-13.md#paying-for-a-bigger-scoop-before-the-bridge). We set the same morning sun at phase 0.295 for the first Workbench offer. The controller took slightly different paths across the block, so the cameras and balances differ. Godot 4.7.2 rendered the frames on Low at 1280 × 720, 100% scale, with software OpenGL.

After the 150-cube Workbench purchase, the Bot Bay price appears as 450 blue cubes and 20 gold gears at the site and under the objective. Both objective cards measured 300 × 82 before the location strip. The walk recorded the same deductions, then hired a local Scoopie and Haul Bug. They sold their first load within 50 game seconds. Garden Row had four sales and four local clears when the 600-cube, 30-Part Windpump repair advanced the objective to the shuttle. The capture script forced individual frames, so use these stills for placement and color only.

## December 13 · Saving for a second Scoopie

[While sweeping](../progress/verdance_scoopie_shortfall.png) · [Goals open](../progress/verdance_scoopie_goals.png)

The blue cube and gold gear show the remaining 84 cubes and one Part beside the 1/3 cleanup job. The 119 at the left is the current wallet. The tip about selling bales goes away after eight seconds. More earnings change the numbers without reopening the tip. Goals brings the explanation back. During radio or a live instruction, the optional price steps aside.

These are Godot 4.7.2 captures at 1280 × 720 on Low, using software OpenGL. We reloaded a copy of the earned controller save at 7.9 game minutes and set the sun to phase 0.295 for the comparison. The compact objective measured 300 × 90 and the expanded objective measured 300 × 132 above the location panel. The camera, wallet, crew and nearby bales came from play. The stills do not measure frame rate or motion clarity.

## December 13 · Restoring the corner at Stack Works

[Dirty crossing](../progress/verdance_glass_mix.png) · [Previously cleared](../progress/verdance_corner_before.png) · [New park](../progress/verdance_corner_park.png)

The old view showed bare ground between repaired factories and a crossing. The circular pad cut through block (−2, 2), so the building layout dropped it and neither the town nor its outskirts restored it. TownLife now surveys the space left at eligible corners. The crossing repaints as the last local cells clear. Two paths cut between four planted beds. The trees use the detailed foliage even on Low. Bright reflections remain toward the far end of the road, but several more centre markings are readable.

Both cleared shots used the same private save, camera, morning sun and Low preset as the [pickup](#december-13--net-float-at-stack-works). LifeDev staged 148 cells at level 5 in seven rings around Lumi. The camera stayed put for 335 frames after staging. The trees stood at (−77.25, 66.75) and (−66.75, 77.25) on 4.7 cm turf. Their positions came from the rendered MultiMesh. The test separately saves the cell data, loads a new survey and checks the same plot. The base remained level 2. The brighter tank slab and mown grass belong to base levels 4 and 5, checked separately in the works test.

This staged cleanup also triggered the flight objective. Use the earned departure replay for timing. Check the remaining patches of reflected sky at video speed and the sightlines around the trees on a handheld.

## December 13 · Net float at Stack Works

Compare [the old crossing](../progress/verdance_glass_before.png) with [the new mix](../progress/verdance_glass_mix.png). Both reload the private 14.03% checkpoint in Godot 4.7.2, Compatibility Low at 1280 × 720 with morning sun fixed at 0.295. Crew motion varies. The three nearby bottle carriers now read as separate finds. Look for the turquoise float in its rope net on the crossing, loose glass and the remaining upright carrier to the right.

[Mid-scoop](../progress/verdance_float_pickup.png) uses the same camera. The test faced Lumi toward the float at 2.05 m, pressed scoop and released after pickup. The field removed the float as its mesh flew toward Lumi. Four pieces added 4.33 volume to the chest, from 32.61 to 36.94 of 42, with nothing left in transit. This checks a single sweep. Watch for repetition on longer walks.

## December 13 · The crew finishes the survey

[The 15% receipt](../progress/verdance_survey_paid.png) was earned on a private copy of the [14% checkpoint](PACING_2026-12-13.md#checking-survey-handoffs-and-the-return). Lumi stood still. The crew took the live survey from 14.03% to 15.001% in 82.27 simulated seconds at 4×. The renderer used Low, Godot 4.7.2, OpenGL compatibility and a fixed sun angle at 1280 × 720. No reward or cleanup was granted by the capture script.

The wallet on the left accumulated 156 Parts from recent earnings. The completed card on the right attributed 100 Parts and 40K cubes to the survey. Only the chapter line appeared below. The next card said “Build the Mk V drive” and retired the survey receipt. [The tests](../../tests/test_route_goals.gd) also check a 7-Part gain during speech and a hidden card. Check the repeated bottle carriers and cartons in the lower half of this frame on the next litter pass.

## December 13 · Survey rewards and delivery estimates

[Stack Works at 13.04%](../progress/verdance_survey_rewards.png) shows the 15% target. The top left holds the balance and recent crew income. The top right shows the upcoming reward of 40K cubes and 100 Parts. When speech or a live instruction takes priority, the reward row yields. The [seven-language check](../../tests/test_route_goals.gd) also covers compact text fallback. At the crossing, a clamp and drop pipe now connect the traffic light to its arm. The lenses sit outside the housing.

[Build next at that crossing](../progress/verdance_build_routes.png) shows the current Scoopie, the protected drive budget and the expected yard beside each eligible model. Both captures use Godot 4.7.2, Low, OpenGL compatibility at 1280 × 720 with a fixed sun angle. They use a private copy of the 4× gameplay save. The [separate order replay](../qa/verdance_reach.md#checking-the-destination-before-payment) followed the driver into service.

## December 13 · Signal Tower and level rewards

[Stack Works at level 30](../progress/verdance_level_receipt.png) shows the in-game strip over a sunlit crossing. The isolated 13% save came from the 4× route. The capture set the lighting and granted the XP needed for the next five-level milestone to exercise the actual payout code. The gain on the left can include recent crew income. The strip over the dock shows only this grant, including the Tread Charm. The capture used Godot 4.7.2, OpenGL compatibility, Low, at 1280 × 720.

[Robot Command at the same yard](../progress/verdance_command_request.png) uses the saved driver request from that run. Dibs-26 was fetching a bale at Garden Row. At 150% scale, the panel kept the driver and prioritised Signal Heights with 22 waiting bales. With a Parts gain visible the wallet ended at y=102 and the card began at y=112 in interface coordinates. The wallet, card and instructions stayed apart in seven shipped languages. Switching language revealed a stale Parts label until the next payment. The [HUD test](../../tests/test_hud.gd) checks that the new label takes effect without resetting the timer or adding to the gain.

The [720p layout check](../progress/verdance_tower_rewards.png) uses the three Signal Tower prices and four staged Lumi grants on a plain background. The left column cycles through the prices in all seven shipped languages. On the right, the blue cube and gold gear share one line with any keepsake. The level numbers use English in this comparison. The last sample exercises a later level with an earlier keepsake still available. The game shows one receipt at a time and waits for speech to finish.

The [interaction test](../../tests/test_outposts.gd) also checks a controller and a keyboard rebound to F. With exact funds at each tier, the quoted pair takes the wallet to zero. The final upgrade retires the prompt and both prices. The [level tests](../../tests/test_qafix.gd) compare grants against balances, including the replacement Parts when no keepsakes remain.

## December 12 · Prices in the street

The [first street payment](../progress/verdance_first_payment.png) shows both currency marks during [a fresh controller walk](../qa/press_choice.md#radio-handoff). The same blue cube and gold gear now label what Lumi spends directly at an outpost, the Wend Bridge, a remote yard, a landmark or the first rocket pad. The price comes from the current interaction. Wrapping moves the whole amount with its mark. The rate change on an outpost upgrade stays in words.

The [seven-language layout sample](../progress/verdance_price_labels.png) is a Godot drawing check on a plain background with sample bills. It shows the dimmed key for a blocked action and the difference between a single cost and a pair. The automated check separately used the real outpost quotes across both upgrade levels, affordability states, keyboard and controller. The widest line measured 799 of 1,232 available pixels at 720p. Verify in world against sunlit paving.

## December 12 · Crew earnings at the Bot Bay

[The 1280×720 play view](../progress/verdance_haulers.png) uses a private copy of a ten-block controller save on Low, OpenGL Compatibility in Godot 4.7.2. For this still the sun was fixed, the first-haul cue was rearmed, and a 29.06-cube crew payment and five Parts were staged. The blue receipt occupies the rate slot for three seconds. The gold gear and Parts gain share the line underneath. The two lines clear the objective card and leave the street visible. The [input walks](PACING_2026-12-13.md#the-first-sale-and-the-next-six-blocks) measured the actual sales.

The previous building shader requested per-instance storage on every city mesh. The first render attempt logged 78 allocation failures and 50 repeat errors on this renderer. Outlying walls and trim now share one material per repair pattern, at most 16 for the four streets in a tile. The city shader no longer requests instance storage. Both fresh render checks of this save finished with zero shader errors. The [skyline tests](../../tests/test_wend_skyline.gd) cover all masks, neighbour boundaries, daylight and dusk updates, and returning on a saved survey. The screenshot script flags these failures even when the renderer writes an image.

## December 11–12 · Recorded in Godot 4.7.2

All of these are real mesh and shader renders on the Compatibility renderer using software OpenGL. A staged scene is useful for checking detail. Judge scale and clutter in the running town.

| Test | Evidence | What to look for |
| --- | --- | --- |
| First drive purchase | [Mk V price](../progress/verdance_drive_price.png) | The rendered map at 1280 × 720 with 15% and the exact budget staged. Check the blue cube and gold gear beside the price. Buying left both balances at zero. The panel fit both first-flight selections in seven languages at 100%, 125% and 150%. Separate keyboard and gamepad tests zoomed before paying and left Launch focused. |
| Next flight on Verdance | [Lake Light from Bus Depot](../progress/verdance_flights.png) | The live rocket menu on an earned return save, 1440 × 810 with daylight staged. Compare the six-base count and free-flight line with the highlighted next stop. The blue cube shows the unclaimed arrival gift. |
| Bus Depot on Continue | [Before](../progress/bus_depot_before.png) · [After](../progress/bus_depot_return.png) | Two copies of the same earned save at 1440 × 810, with the game clock and crew running. The yard reads 0.45% even on an untouched hex. The next flight fits on one line. Look for the blue cab windows, numbered routes and clear shelter behind Lumi. |
| Verdance wallet | [On the bridge](../progress/verdance_wallet_quiet.png) · [During payout](../progress/verdance_wallet.png) | At 1440 × 810 the blue cube stays visible during Juno’s line. A gold gear and its balance have a temporary dark backing against the bright sky. |
| Research refund | [English at 100%](../progress/research_refund.png) · [Spanish at 150%](../progress/research_refund_es.png) | Staged Workbench at 1280 × 720. The blue cube and exact refund sit above all three affected projects. The timer and queue position open the details. The separate cancel button stays below the scroll area. |
| Automatic purchase | [Signal Heights](../progress/signal_heights_parked.png) · [Earlier street](../progress/signal_heights_order.png) | Saved 1× controller visit, rendered at 1440 × 810 with daylight and the last portion of the Haul Bug timer staged. The next paid Scoopie costs 150 cubes and 30 Parts. Its receipt uses the temporary Parts row. Juno and the level 4 goal stay visible without a competing flight banner. |
| Lens view | [Signal Heights](../progress/signal_heights_lens.png) | 1280 × 720, software OpenGL on Low. A copy of the earned save used fixed daylight and five of the six nearby hexes marked clean in memory. The last hex is 13 m behind Lumi. The buried Part signal has its own lane below the reticle. Check the price at upper right, the readout below the blue wallet cube and Juno at lower left. |
| Street recovery | [Before](../progress/signal_heights_parked.png) · [Vehicles refitted](../progress/signal_heights_refit.png) | Same fixed daylight and camera. Only vehicle repairs are staged for the second frame. Check paint wear, glass, lights and tyres. See the [block tests](../qa/block_repairs.md#vehicles-benches-and-outlying-roofs) for actual cleanup triggers and save checks. |
| Bot Bay | [First visit](../progress/gantry_fabricator_start.png) · [Recent deliveries](../progress/gantry_fabricator_controls.png) · [Build speed](../progress/gantry_fabricator_upgrade.png) | Staged at 1280 × 720. Compare the blue cubes and gold gears in the wallet, protected savings and robot prices. The active Scoopie has 1:10 left at 42%. Confirm the four model controls and the arm upgrade are reachable without scrolling at default scale in all seven shipped languages. |
| Gantry Works | [Assembly and arm upgrades](../progress/gantry_assembly.png) | Staged Godot comparison of the working tables at 15%, 52% and 85% through an order. The middle table is paused. Its housing stays in the jig and the lights around the pad switch off. |
| Dawn over Bellford | [During speech](../progress/daybreak_transmission.png) · [After speech](../progress/daybreak_regular.png) | Two cloud layers at 136 and 520 m now catch the light at different angles. Compare the color along the skyline and on the damp pavement. The short line takes the place of the level and core. |
| Shell and hat selection in motion | [Aurora](../progress/daybreak_skins.png) · [Sprout](../progress/daybreak_sprout.png) · [Pixel](../progress/daybreak_cap.png) | The six designs share one strip. Check the green leaf relief, pearl service plate, individual seams, floating ring, snap strap and one initial. One outline shows the current choice. |
| Live start yard with an active song | [While WREN speaks](../progress/radio_hud.png) · [After the line](../progress/regular_hud.png) | The radio stays put. The subtitle and the short objective leave the middle clear. XP and Core return together. These use a 1,920×1,080 window with a 2,880×1,620 viewport, Low, a staged chapter and CD collection. |
| Juno over a running city | [Pearl plates](../progress/harbour_skins.png) · [Pixel with initial](../progress/harbour_cap.png) · [Records](../progress/harbour_music.png) | The hero is the actual model. The small follower hides in the receiver and returns by Lumi on exit. The clock, music and simulation run behind the glass. |
| Matched colors | [Lumi](../progress/lumi_family.png) · [Juno](../progress/juno_family.png) · [Scoopie](../progress/scoopie_family.png) · [Job silhouettes](../progress/crew_jobs.png) | Standalone rigs, supplied color families. Inspect orange service paint on Aurora, Sprout’s leaf, Pixel’s cheeks, Nova’s wink, Bolt’s smile and Patch’s rescue stripe. |
| Ball caps | [Direction and letters](../progress/juno_caps.png) | Standalone view of the same equipment. A backward cap shows its strap and puts the initial on the patch beside it. |
| Verdance recovery | [Before](../progress/bellford_avenue.png) · [After](../progress/bellford_bloom.png) | Same camera and lighting on four town blocks, forced recovery stages. The crowns broaden, flowers and verge plants appear and shop lights return. No litter or actors in this fixture. |
| Damp pavement | [Earlier](../progress/deck_filter_before.png) · [Filtered](../progress/deck_filter.png) | Same geometry, sun, view and light. The reflection on the left is wider and continuous at the wet boundary. The ramp plate, seams and worn paint retain their own texture. |
| Opening atmosphere | [Quay](../progress/bellford_quay.png) · [Salvage detail](../progress/bellford_salvage.png) | Earlier live environment checks. The river is across town from the inland landing. |

The wallet frames use a copy of a paid bridge save, a positioned follow camera and fixed morning light. The quay capture stages a 125-cube credit and six Parts to freeze the pickup in flight. The Bay frames use an isolated screen, staged balances and three paid orders in a test crew. The [earned route](PACING_2026-12-13.md#optional-bot-fabricator-at-gantry-works) tests spending separately.

The receiver captures used a fresh test profile with cosmetics, six collected tracks and two scratched copies staged for inspection. The city, light, music, camera and playback state are live. At 1920 × 1080 the logged backing texture was 2880 × 1620, with 3D scale 1 and MSAA 2×. Rapid tab changes now share one reflection sky across the thumbnail cameras. Three passes of the reproducer and a full city shutdown showed no leaked textures.

The dawn check loads the live globe using a dedicated profile and the Bot Bay step, holds the camera at spawn and takes two software draws per stored frame after the loader clears. The clock advanced from 0.3 to 1.8 seconds. The shoulder bot hid during preview, reappeared after closing and released its resources on exit. This run used the original nine-record library. The low preset still needs stronger contact detail on the larger boxes and softer transitions between the nearby prop models and their distant versions.

These renders give no target-machine frame rate. Verify the moving camera, long-distance mesh transitions and actual controller interaction on desktop and handheld before release.

## Integrated baseline 6742f510
Inventory spans 985 GDScripts, 109 shaders, 104 JSON files. This is a subsystem review, not a line-by-line certification. Both panels Lucas supplied match art/concept. The world image has a high horizon, a small central robot, an amber reflected sun path, faded road markings, dense individually legible scrap and a violet station radius.
1. SphereCam starts shallow at 18 degrees, with strong perspective. Compare yard, approach, walls and scoop visibility. Retain command map and accessible orbit.
2. SkyDirector and BinarySun already drive a moving sky. Inspect low sun color and wet ground in play. Puddle shader uses reversed smoothstep and a flat normal.
3. CityView, Bellford, JunkLooks and LitterView already supply modular ruins and instanced clutter. Check ground contact, repetition and pickup visibility.
4. PatchModel and designs.json already match the six designs on the right. Verify small-scale readability against litter.
5. GlobeView, ObjectiveCard, hotbar and bench exist. Check early HUD competition. WREN's first instructions currently stack three future tasks. The reason to return home comes late.
6. Manual gardening is disabled and Seeds retired. Save schema 7 converts older planting inventory. Travel supports five worlds. Victory, Ledger, offline sim and allocation need reconciliation with the requested rules.

## Arrival study
[Before](../progress/yard_before.png) and [after](../progress/yard_after.png) use the same north heading at 960×540 on Low GL. Distance 6.2 to 8.4 m and pitch −0.32 to −0.49 rad bring the bin into frame and make the robot about a tenth of frame height, close to the reference. Earlier light produces warm edges and cooler shadows. Broad slab remains too empty. The horizon is lost in the city and jagged distant litter competes with the signs. GL captures cannot validate SSR. Camera needs to face the repair station.

## New-game composition and HUD
[Arrival](../progress/arrival.png) puts the workbench and bin together in the upper third, with the pod to the left and the first repair inside the viewport. The purple ring, worn white shell, amber road and dark hover shadow now read together. [First steps](../progress/first_steps.png) checks stronger backing behind task and district text over a bright horizon. Both are real 960×540 Low captures. The pointer pulses, so its visibility varies with capture time. Distance aliasing, hard low-preset shadows, empty slab edges and lack of waterfront in this yard remain visible differences. Review at 1080p on a real GPU.

## Integrated check

[Final 1280×720 play view](../progress/verified.png), fresh Verdance, --orbit --no-intro --quality=0. Sun glints off the right pad, the robot faces the first repair, and the tool prompt clears the high-contrast skyline. Hard shadows, repeating debris and distant aliasing remain visible on Compatibility. A timed GL process exit reported eight retained ObjectDB instances and unsupported VSync. The prior state texture RID and resource errors did not recur. Headless station and homecoming walks exited cleanly.

## Old Town waterfront and first orbit attempt · 11 December 2026

Compare the [previous yard](../progress/verified.png), [current playable view](../progress/old_town.png) and [world target](../reference/world_target.jpg). Both yard captures are 1280×720 at Low on Mesa llvmpipe. The new capture starts a fresh Verdance shore, looks past the crashed pod to open water, and keeps the first repair in view. A single amber tool badge replaces the violet ring and trail. WREN has a separate left column. At this width the level and chest stay legible beside two lines of dialogue. The camera and wet reflections remain live.

The target still has richer broken light across the water, denser small surface detail, stronger distant architecture and fewer repeating silhouettes. Low shows hard shadow steps, aliasing on wires and a sharp boundary between the yard and the dense street litter. The color of the distant basin still differs from the near water. Recheck at High with the same heading before retuning the materials.

[Departure](../progress/launch.png), [approach](../progress/approach.png) and [touchdown](../progress/touchdown.png) are 960×540 engine frames from an unskipped Garden Row to Gantry Works diversion. The capture staged Garden Row, set local noon and recorded frames at fixed simulation times. The ship cleared buildings by at least 9.3 m on this run. The first pass exposed a stale arrival card, a level toast over the warning, poor skip contrast and wires across the cockpit. The subsequent changes dismiss the previous title, hold routine messages, back the skip hint and move the lights to the perimeter. The archived flight frames predate those adjustments. The 720p yard includes the later smoke, cable and water work.

Use an empty capture directory with the following additional game arguments for the flight pass. The frame prefix belongs inside that directory. Set Godot's engine flags `--fixed-fps 7 --rendering-driver opengl3 --resolution 960x540` before the argument separator.

```sh
-- --fresh --orbit --no-intro --quality=0 --rocket --shuttle-shots=/tmp/flight/gantry --shuttle-shots-start=0 --shuttle-shots-hops=0 --shuttle-shots-stills=0 --shuttle-shots-diversion --hop-marks=0.08,0.25,0.5,0.7,0.88,0.98
```

The GL driver rejects VSync. The timed yard shutdown reported six retained objects. After all flight frames were written the capture process reported retained objects, three resources and one Jolt shape. The capture tool now finishes pending writes and unloads the scene before quitting. A fresh verbose capture is needed to confirm cleanup. These software renders give no reliable performance estimate for the desktop or mobile presets.

## Turning back to Verdance · December 11 Central

[Continue on the home pad](../progress/return_before.png) loaded a copy of the first flight's return save at 15.17% in Godot 4.7.2, Low preset, OpenGL at 1600 × 900. [The same pad with the neighbouring blocks recovered](../progress/return_garden.png) uses the developer's local recovery tool on 122 cells. Compare the right bank of the street and the alleys through the shop windows. The second frame is staged. The next pass should improve the grit across the apron under Lumi and the sharp edges of nearby clutter. The software renderer took 252 seconds to load, rejected the VSync setting and reported eight retained objects after the capture quit in the middle of the 75% Core scene.

The return exposed a guidance problem. A target behind the camera put Juno's lamp across Lumi's body and directly above the interaction prompt. The projector now checks the first walkable step from the live camera, reserving the edge cue for destinations behind Lumi. Turning toward the route gives the player a full gesture. The pointer also switches off when its contact leaves the frame. The follow-up projection and onboarding tests passed all 40 checks. There is no change to the route itself.

[Original wash](../progress/outline_before.png), [narrower amber filament](../progress/outline_after.png) and [distant view](../progress/outline_far.png) use the real town, ground and light shaders in an isolated street without litter or the surrounding skyline. These 1280 × 720 OpenGL frames hold opacity at 85% and the camera fixed for the first pair. A slim core keeps an illuminated edge and the upright part of the beam fades near the player's feet. Check it in motion at the far edge of a dirty block as well.

### Active return trip

[Before](../progress/return_before.png) and [after](../progress/return_clarity.png) are 1600 × 900 OpenGL frames from the same returned playtest profile. The inventory, ship, crew and location come from the earned save. The scene continues running, so moving objects and lighting vary. In the second view, Juno explains that you can fly again while crews keep clearing. The card holds the next percentage. The amber floor projection waits when the path starts behind the camera. On the launch apron the black aggregate stays visible without a field of white points. Surrounding streets still carry salvage.

The automatic return test earns the departure and comes back as soon as it lands. The nearby regrowth and final celebration tests use staged additional progress. They check the presentation separately from completing all of Verdance.

### Verdance restored

[Live frame of the staged final block](../progress/verdance_award.png) at 1600 × 900, low quality. The pilot had earned six bases, left and could return freely. The test then triggered the last block with a simulated 100% survey and the travel equipment enabled. At 1.4 seconds the six lights lead to an unfolding sprout. The plate occupies 488 of 1,600 pixels across, leaving both rows of windows visible as the town lights up around the ship. The radio, navigation prompts and meters give the celebration the screen, then WREN gets the next line. This checks composition and timing. A full earned 100% clear is still outstanding.
