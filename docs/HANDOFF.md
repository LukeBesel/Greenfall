# Greenfall · Continue here · 15 December 2026

**Release requirement — more realistic graphics on all five planets.** Follow the [visual acceptance criteria](FINISH_GAME.md#release-requirement--cinematic-sci-fi-realism-and-better-graphics-on-every-planet). Compare actual gameplay in motion from Lumi and Juno, including night, restoration and low settings. A passing logic test alone cannot close an art issue.

**Tidewell art follow-up.** The Ore Barge cargo beds now have crowned soil rows under the grass, with baked shade along the channels. One cached primitive adds 3840 triangles across four beds within the existing dirt batch. Compared two 1280×720 low preset software OpenGL renders from tidewell_4_restarted, inspection camera at (26,15,-15) rotated 0.7 radians around the site, looking at (0,4,0). Change is subtle at this distance. The soil remains too evenly tan, the hazard stripes repeat and the distant terrain cut is still evident. This is an intermediate art pass. Both site suites passed 18 tests and 551 assertions.

**Coral Reach.** Godot 4.7.2, keyboard drive at 4× with 520 ms reactions. Order 5 completed five local clears in 323.8 game seconds with 45 bales pressed, longest interval 84.2 seconds. Juno named the Reef Beacon and showed its cost. tidewell_5_clean saved at 244/10239, 118280 salt, 10975 Parts and zero guide faults.

Order 5 wake stopped during concurrent testing. The isolated replay restored the task, charged 38000 salt and 82 Parts, awarded 300 Parts and saved tidewell_5_restarted at 255/10239, 90342 salt and 11193 Parts. Zero guide faults. The survey offered both local cleanup and Bell Moorings. Continue and tidewell-fly --walk-yard-order=6 passed with zero guide faults. Boarding reported a blocked approach but the prompt worked. Landing saved tidewell_6_arrival and the scale was ready after 23.4 game seconds. Next run tidewell-clean and tidewell-wake at order 6 for the Bell Buoy. Run memory-heavy checks separately.

**Tidewell, Ore Barge to Coral Reach.** The restarted barge now grows instanced salt grass in its cargo beds. Raft planters and window boxes share the same mesh. Local water restoration fades into murky water. Matched low preset software OpenGL inspection used the fourth base save and a staged full local recovery. The distant terrain beyond the water and flat planter soil still need work. Target hardware, night and Juno comparisons remain open.

Godot 4.7.2, 4× keyboard drive, 520 ms reaction. Order 4 cleared five local hexes, paid 9600 salt and 59 Parts for the Barge Stack and received 20000 salt and 200 Parts. At 159/10239 the 10% survey offered Coral Reach while keeping nearby cleanup available. First flight attempt stalled 4.9 m from the rocket. Replay from the same save with wider access and two extra ramps landed at tidewell_5_arrival, 173/10239, with zero guide faults. The two site suites passed 17 tests and 547 assertions. Hub plan and guide passed 127 tests and 1810 assertions.

Continue with tidewell-clean and tidewell-wake, both --walk-yard-order=5. Check the local repair, reward and return to survey guidance before flying onward.

**Tidewell fourth flight and Ore Barge exterior.** Godot 4.7.2 at 4× with 520 ms keyboard reactions. From tidewell_crew10 use tidewell-fly --walk-yard-order=4. Tier 3 suggested The Ore Barge, landed, saved the new pad and frame and showed five local clears. Scale ready after 20.4 game seconds, zero guide faults. Checkpoint tidewell_4_arrival at 98/10239 with 43112 salt and 9907 Parts. Next run tidewell-clean and tidewell-wake at order 4. Verify delivery of the 20K salt and 200 Parts gift, then test guidance for 10% Tidewell.

Matched low-quality OpenGL captures from the earned save showed a see-through hull on the near side and planting beds covered by ore and steel after restoration. Reversed the inward sides and transom on the shared hull, seated ribs on lids, moved loose deck cargo and hatch covers into the ruin group, brought the panes out of the wheelhouse and replaced the future solid cover with fascia. Verified from berth height and above. Restored stills use TideSite.set_state(1, 1.0) for inspection only. The blocky placeholder foliage, abrupt local water edge and final future stage still need visual work. No GPU timing inference from software rendering. GUT test_p_seas_sites and test_planet_tidewell passed 16 tests, 468 assertions, including a new outside-facing geometry check.

**Tidewell through ten robots.** Run --walk-opening-drive=tidewell-crew --walk-yard-order=3 from tidewell_3_restarted with the keyboard settings below. The previous card stayed at “More hands, and floats” through all four orders. The new card guides construction on the local plot, counts down the paid order and guides release at the same Bay. Godot 4.7.2 headless replay built Corran's Bay for 450 salt and 20 Parts, hired three Scoopies and one Haul Bug, observed an independent sale in 36 game seconds and advanced from 6/10 to hub_fly_4. Saved tidewell_crew10 at 92/10239, 38868 salt and 9907 Parts after 5.4 game minutes. Zero guide faults. The 123 logged card changes include ticking seconds. Check visually for flicker. The final between-yard marker guard was unit tested after this run. test_away_objectives passed 9 tests, 84 assertions. Next use tidewell-fly at order 4 for The Ore Barge. Check localized copy before release.

**Tidewell, Corran Rig.** Godot 4.7.2 headless keyboard walkthrough at 4× with 520 ms reactions. From Saltpan level 3 use tidewell-fly, tidewell-clean and tidewell-wake with --walk-yard-order=3. Earned arrival at 49/10239. Five local clears took 5.6 game minutes. Bucket Crane card showed 2.4K salt and 42 Parts. Saved 77/10239 including ongoing crew work, 20497 salt, 9917 Parts. No guide faults or idle gaps in the cleanup segment.

Continue can finish a prefab's anchor audit before the yard listens. Allow one delayed handoff with collision checks. Reject moved bodies, edited shapes and separate colliders. GUT test_site_reach_reload and test_far_yard passed 53 tests, 1376 assertions. The North Quay base replay passed with the grid reused, but its probe finished after loading. Do not infer a startup time saving from that run. Profile --load-report on an early probe and compare the same save. No native GPU or artwork validation in these headless runs.

Continue and Bucket Crane restart passed with zero guide faults, 300 Parts reward less 42 cost, saved at tidewell_3_restarted with 20194 salt and 10175 Parts. Next test tw_crew10 from 6/10. Current copy “More hands, and floats” gives no Bot Bay instructions. Verify where to build and release four robots, then flight to yard 4.

**North Quay through Saltpan level 3.** Godot 4.7.2 earned keyboard route, 4x with 520 ms reactions. After tidewell-fly order 2, use tidewell-clean then tidewell-wake and tidewell-base. The fresh pad route took 297.7 game seconds for five clears vs 553.0 when the walker treated water as impassable and diverted to loose trash. This is a driver change. The original longer run produced the earned save used for the pump replay. Pump cost 600 Salt and 30 Parts with a 200 Part gift. The initial replay faulted when a second card sent Lumi to Corran Rig too soon. Replay passed with a single goal. Base upgrades cost 1,500 Salt and 80 Parts then 9,000 Salt and 350 Parts. Verified both purchases from North Quay's field bench and Corran Rig as the next destination. Saved at 45/10,239.

The first approaches to the workshop stuck on the raft. Corrected the detached, reversed side ramp and added access behind the ship and beside the workshop. The successful replay follows the west aisle using explicit walk targets. Check how easy it is to discover in a rendered playthrough. Continue took 58 game seconds to show the field bench target on this run. Investigate yard placement timing and remaining loading stalls. Hub plan and Tidewell suites passed 63 tests with 1,312 assertions. Next use tidewell-fly with --walk-yard-order=3, then check Corran Rig and the ten-robot objective. The latest driver has no automated crew step for Tidewell yet.

**North Quay landing verified.** Continue the released Dredger save with --walk-opening-drive=tidewell-fly --walk-yard-order=2. The front ramp alone stranded the keyboard walk against the side for 150 game seconds. Added a second ramp facing the Bay after the comparison image below. Same save now boards, confirms North Quay, completes flight and saves the arrival at 10/10,239. Scale ready after 3.8 game seconds, no guidance faults or stuck stretches. Both suites passed 17 tests, 349 assertions including three lanes of side approach. Check side ramp visuals in motion and from Juno.

**Tidewell berth.** [Saltpan Landing on Continue](progress/tidewell_berth.jpg), original above and repaired below. Same profile and camera, 1280×720 GL Compatibility Low, llvmpipe. Stilt yards now get the existing sloped pontoon design and a designated ship anchor. No longer parking with submerged gear. Loader reported 20.75 s before and 21.20 s after, longest build frame 2.18 s and 3.13 s respectively. Single software runs, no causal inference. Profile build stalls on native hardware. Review the dense repeating barrels and debris reaching the horizon, the signal tower at the waterline, and the second stilt yard at Pim’s Hill.

**Tidewell through Dredger release.** From the earned Tidewell landing, Continue with --walk-opening-drive=tidewell-pad and then tidewell-dredger. Godot 4.7.2 headless keyboard, 4x, 520 ms. Three sales raised Salt from 5,000 to 7,641. Build tab selected Bot Bay, Bay selected Dredger, 60 seconds of assembly continued with the menu closed, and manual release added exactly one. Both runs recorded zero guide faults. The saved job now directs Lumi to North Quay at 10/10,239. The pad and sale copy now specifies three hexes and the scale beside the bin. Both walkthrough legs passed on the new layout including the Salt increase check. The robot completion toast no longer repeats a count that may already be stale when it appears. Away objectives and Tidewell suites including the new stilt berth passed 17 tests, 286 assertions. No native platform verification here.

**Ochre to Tidewell verified.** The objective used to vanish after WREN opened Tidewell. Keep the unlocked, unvisited destination on the card, point to the rocket, focus Other planets and preselect the named world until the player chooses. From the earned Slag Dunes save run --walk-opening-drive=ochre-exit (788 to 826 of 5,499), then Continue with --walk-opening-drive=ochre-tidewell --walk-opening-confirm-flight. Headless Godot 4.7.2 keyboard at 4x and 520 ms passed both with no guide faults. The complete approach returned control, saved pilot and ship and opened Clean around the landing pad (0 of 10,239). The original checkpoint timer subtracted Ochre time from Tidewell time. Reset its baseline on arrival after this run. Story and rocket suites passed 77 tests with 3,109 assertions. Next verify tw_pad and tw_salt from Continue, then the harbour. Visual and native platform review remain open.

**Ochre field models.** [Fixed yard camera](progress/ochre_debris.jpg) and [isolated Godot inspection](progress/ochre_cases.jpg), before above, after below. Low GL Compatibility. Open and shut cases now have steel edges, inset handles, a lid attached to the rear and an actual cavity. Raw mesh counts fell from 1,464 and 1,292 triangles to 300 each, one surface each. The ore sack has a gathered collar and painted band following the folds, 292 to 284 triangles. Godot 4.7.2 passed all 12 tests in test_planet_ochre and test_ochre_haul (216 assertions). Check the bright ground, repeated cases and partly buried items at other slopes, distances and presets. Capture quick quit still reported resource and Jolt cleanup errors.

**Smelter Stack verified.** Earned order 7 ochre-wake passed at 4x with 520 ms reactions. From the clean save the walkthrough bought the workbench, then took 936.5 game seconds to afford the stack with 23 perfect presses, 24 local sales and 7 home sales. Paid 610,000 glass and 160 Parts. The next card asks for 15% of base areas, checkpoint 788/5499. No guidance faults. The driver logged 17 path replans for scrap and 14 for the scale, up to 41 seconds with nothing actionable. Recheck manually, especially carrying bales past the yard. The price is unchanged. A first-time player may take longer.

**Testing the late-yard bill.** The ochre-wake keyboard driver now checks affordability before walking to the restart console. When short it keeps cleaning, picks up bales on prompt and walks to this yard’s scale. It checks the local sale counter because other bases can add income during the walk. In the six-block order 7 retry the bench paid 150 and the first local sale passed (wallet 160093 to 172537 including other income). Check the complete run before calling the restart verified. Record any repeated detours, time to 610K and the next card. No prices or player resources were changed.

**Slag Dunes terrain and earnings.** [Before and after](progress/slag_slopes.jpg), same earned arrival save and 1.8 m fixed inspection camera in GL Compatibility Low. Nine slopes share one surface. 7,452 triangles total, previously 1,260. Both frequently repeated ore clumps now have 294 triangles each, previously 392, with closed seams. The comparison precedes removal of the zero-area pole triangles. Check the still-bright sand, repeated crates, sacks and ground contact in motion on native hardware. As in the prior capture, quick quit reported resource and Jolt leaks. Godot 4.7.2 passed 11 Ochre tests (203 assertions) and 72 Juno guide tests (832 assertions). Selling advice now names local money with or without a local Haul Bug.

**Route check.** Earned Slag Dunes arrival through --walk-opening-drive=ochre-clean --walk-yard-order=7 passed. Six blocks, 377.9 game seconds, 61 perfect presses, no guidance faults. Continue offered the bench for 150 glass and paid it correctly. First ochre-wake attempt could not pay for the Smelter Stack at about 159K of 610K glass, with enough Parts. Verify active selling at this yard and the wait for enough income before tuning the price. Keep the earned six-block checkpoint for comparison.

**Ochre arrival and graphics.** [Matched Slag Dunes Continue views](progress/slag_arrival.jpg), before above and corrected below, same earned save, Low GL Compatibility. Moved trucks clear of the shared pad and rolled the wreck onto its side. The picker and flight now suppress the idle trash hint. Godot 4.7.2 passed 62 tests across test_hub_plan, test_planet_ochre and test_ochre_haul including camera rays at stages 1, 2 and 5. Earned Truck Stop to Slag Dunes keyboard flight (--walk-opening-drive=ochre-fly --walk-yard-order=7) passed, 39 game seconds to scale, zero guidance faults. Capture-only quick quit logged resource and Jolt cleanup errors. Recheck with normal native exits. Next play ochre-clean then ochre-wake at order 7. The realism release criteria lead FINISH_GAME.md.

**Ochre continuation.** Headless keyboard walkthrough from earned six-block Truck Stop save passed --walk-opening-drive=ochre-wake --walk-yard-order=6. Paid 150 glass for bench, 200,000 glass and 60 Parts for OH-7. Several automatic detours near truck, zero guide faults and up to 7 simulated seconds without an actionable prompt. Check this approach by hand. Next card names Slag Dunes. Checkpoint ochre_6_restarted at 405/5499, 49,839 glass, 7,157 Parts. Next run --walk-opening-drive=ochre-fly --walk-yard-order=7 from fuel750.

**Parked vehicles.** [Garden Row comparison](progress/garden_car_wear.jpg) at 1.65 m, GL Compatibility Low. From top to bottom, prior stripped hatchback, revised stripped hatchback and staged refit via show_repairs for the same 48-car batch. Only vehicle restoration was staged, so the street remains dirty. One shared rust texture, no new material batches, 84 added triangles per body. test_town_life and test_street_shading passed 56 tests. Check night, rain, distant shimmer, van panels and native GPU cost before release. Wheel wells still look flat on stripped cars.

**Walking-height garden pass.** [Before and after](progress/garden_row_walk.jpg), top to bottom. Garden Row seed store, same earned Verdance save and fixed 1.65 m camera, GL Compatibility Low, 1280×720 software render. Added leaf sprays that follow the repair state in Garden Row and Tank Hill. Rebuilt the seed store doors, window and canopy. Garden Row character meshes went from 162,202 to 163,034 triangles (+832, 0.51%). Six green base tests passed including placement seed and geometry checks. Verify wind in motion, hedge repetition and shadows at night. Review the flat parked vehicle materials in planet/street_vehicles.gd and art/shaders/parked_vehicles.gdshader next. Still need native frame timings.

**Garden Row visual check.** Staged on an earned Verdance save, cell 40253. Used collect_piece with the crew flag on all pieces and observed one light at age 0.48. Replayed the notification separately in Juno. GL Compatibility Low on llvmpipe, 1280×720. The light now crosses the interior before fading. Ground and map captured in the playable scene. Still verify normal robot timing, water and device performance. Garden Row character geometry rose from 146,410 to 162,202 triangles. Check leaf silhouettes, lawn seams and roof aliasing at player height before signing off. Focused suites passed 10 command and 5 green base tests.

**Landing performance.** Reuse the same verified walk grid across prefab yard setup. For generated yards with a separate physics body, skip the empty Content flood and retain the full placement audit. test_site_reach_reload passed 10 tests and 81 assertions across Rime, Tidewell, Ochre and Anvil. Tidewell site 2 skipped 61,699 repeated queries. The automated Mirror Field to Truck Stop flight reached a usable scale after 4.8 simulated seconds on this run. Repeat on hardware before estimating real loading time.

**Live hex finish and optimization.** Lumi and robot clears trace the cell in mint for 1.45 seconds. Follow view uses one terrain-sampled mesh per nearby clear (115 m camera limit), Juno draws only live in-signal tiles while open. Both cap at 12 simultaneous effects. Reduced motion uses a steady outline that fades. Verified real Godot compatibility rendering in a bare sphere fixture and 144 focused checks. Still check busy terrain, water, zoom extremes and frame times on hardware. The performance checklist is in FINISH_GAME.md.

**Ochre • Truck Stop OH-7.** Mirror Field took 383.1 simulated seconds and 61 perfect presses. At --walk-opening-drive=ochre-wake --walk-yard-order=5 the Sun Mirrors charged 38,000 Glass and 82 Parts. Using ochre-fly and order 6 landed at Truck Stop with 309/5,499 and zero guidance faults. Next run ochre-clean then ochre-wake with order 6. During speech the multi-hex action now keeps the town name (verified by the Truck Stop card log). All early strings translated, 88 remaining per language and native review pending.

**Ochre • Mirror Field.** --walk-opening-drive=mirrors from the crew save verified the persistent named card, default Enter flight, 0/6 arrival and save with zero guide faults. The log briefly dropped the title while keeping the local instruction at 47.0 simulated minutes, as on Bench Cut arrival. Verify visually before changing. Scale ready 78 simulated seconds after landing. Continue with panels for the six-block sweep. Still need the mirrors restart and later towns.

**Ochre • Wind Pump and local crew.** From Bench Cut use --walk-opening-drive=pump, wind, crew on successive copies. Six blocks took 481.6 simulated seconds with 73 perfect presses, including 172.4 seconds before the first clear. Check pacing with real players. The local bench cost 150 Glass and the Wind Pump cost 9,600 Glass plus 59 Parts with a 200 Parts reward. The optional Bot Bay, Scoopie and Haul Bug were paid for here. Each waited for manual release after a minute. Saw a local sale and local production within 37 simulated seconds of the second hire. Saved at 193/5,499, under the 10% survey threshold. The survey now keeps the next available town on the card alongside the local option. Tests passed (151). The regenerated catalog is current but 138 messages per language still need translation.

**Ochre • Bench Cut.** Use --walk-opening-drive=cut from the awakened Spring Dome during the 10% survey. Juno and the rocket now use one availability check. Tier III Enter flight to Bench Cut passed with the 200 Parts invitation, local 0/6 Wind Pump job, saved count matching the map and zero guide faults. Tier I locked case covered by GUT. Check scale delay at normal speed on hardware (68.8 simulated seconds under accelerated headless load). Follow the arrival save with pump, wind and crew as described above.

**Ochre • Spring Terraces.** Continue from Fallen Wheel with --walk-opening-drive=spring, then terraces, then dome on successive saves. The first sweep circled the walls for 308 simulated seconds. Aligned the gates and allowed the driver to plan longer walks. Six local hexes took 430.4 simulated seconds. After final western lane and ground adjustments, tested all four crossings in physics and resumed the six-hex save. Paid 150 Glass for the bench and 2,400 Glass plus 42 Parts for the dome. Reached 98/5,499 with zero guide faults at the 10% objective. Still need a fresh full sweep on final geometry and human timing.

**Game-wide rule for every contributor.** Treat each [playthrough example](ROADMAP.md#mac-playthrough-notes--december-13) as a test case for a wider problem. Find every place the same behavior occurs, fix the shared cause where possible and verify the example plus a different case. Apply this to every feature, screen, input method, base and planet where relevant. Start on Verdance. Record coverage, exceptions and remaining checks in the [handoff](HANDOFF.md#how-to-verify-a-shared-fix).

**Cradle and rescue pod.** Cradle crosses the camera while the turbine pitch drops through closest approach. The engine fades before the glasshouse cut. Review --intro-at=14.4, then the storm at 40.3 and release at 60.1. Keep the rescue orange and graphite stripes aligned with the plating across the hull and thermal sails. UV2.x follows the panel width and UV2.y selects enamel. The hull, canopy and exhaust also appear outside the intro. Check the return docking shot, the wider pod with its open ramp in the yard, and power loss at the strike. The drop, fracture, clamps, hull flex and landing have separate synthesized cues. Listen with Wren and music on a laptop and headphones. The 214 checks in the film, guide, ship, pod, homecoming and sound suites passed on Linux. Native Mac and Windows review remains open.

**Full-game finish and realism.** See [the release plan](FINISH_GAME.md). The earned headless sequence continued from the Garden Row save through the Gantry Crane, Signal Mast, Big Wheel and Tall Stack using --walk-opening-full --walk-opening-keys --walk-opening-rhythm --walk-opening-reaction-ms=520 and 4x simulation. Use --walk-opening-gantry then --walk-opening-route=4, 5, 6 on separate copies of each resulting save. Each leg passed its guide audit. Stack Works had six bases, 14 robots, 412 of 8727 cleanable blocks and 92.1 simulated minutes. This is not a native pacing result. The follow-up --walk-opening-drive at 659d3015 passed. Verdance reached 1,311 of 8,727 at 133.7 simulated minutes. The player bought Mk V, landed on Ochre and returned with all 16 crew records intact, 1,325 clean cells, six bases and zero guidance audit faults. This was an accelerated run with perfect presses. Compare a new human run against 3.5–5 active hours before balancing. The --walk-opening-drive=ochre follow-up flew back, pressed and sold one bale for 20 Glass on the scale and saved at 0 of 5,499 with zero guidance faults. The Fabricator-enabled return still needs verification. Keep the original earned profile intact.

**Ochre keyboard route.** From the earned Ochre sale checkpoint use the same walk flags with --walk-opening-drive=depot, then wheel, bucket and restart, each on a copy of the previous save. Three depot clears revealed The Fallen Wheel. Confirm flew to the marked row and restored control. The scale appeared 75.8 simulated seconds after landing on the accelerated runner. Exiting mid-probe logged outstanding SiteReach resources. Check actual arrival time and early quit on hardware. Later planets now use their own plan to name and focus flights and return trips. 309 targeted Linux tests passed across ten suites.

The Wheel trapped Lumi at world (-790.4, -839.7, 1067.5) between opposite SiteBody contacts even after reloading. Sustained movement with no progress now runs the same enclosure check as landing a jump. The saved walker recovered 3 m onto open ground once and completed all six local clears in 624.3 simulated seconds with 96 presses. Check the underlying mesh and this workload at normal speed. The clean checkpoint had 29 of 5,499 planet hexes with zero guidance faults and asked for the 150 Glass Workbench. After reloading, Lumi paid exactly 150 Glass and then 600 Glass plus 30 Parts to wake the Bucket Wheel. The next card named Spring Terraces. Continue from wheel_restarted (30 of 5,499, 16.3 simulated minutes). Check a brief incorrect Back to The Fallen Wheel hint on reload before the local site registers.

**Opening review.** See [the garden promise](STORY_VERDANCE.md#what-the-opening-must-earn). The run above predates the film revisions. Check window → ark → tray, then the rescue, signal loss, first grass, tower and exit with a first-time player. Look for clipping at full motion, aliasing around plants, shadows in the pod, contrast on different renderers, and translation fallbacks. Repeat on a clean profile with Skip and in Codex replay. The opening is not approved for release yet.

**Visual review.** Compare the six cat coats and Ember with hats at rest, in motion and in the physical Locker. They use the existing skinned fauna assets. The other species still need an anatomy and material pass. Check compact tabs, category wrapping, reduced motion and focus on small screens. For Rime compare --orbit-planet=rime --orbit-time=0.40 --orbit-cam=6,-0.27 at the camp, then walk its edge and test restored moss and night lighting. Recheck on native hardware.
**Locker and markers.** Check the compact Juno swatches and padlocks, including a purchasable color, before and after unlocking. Use the arrows to preview a locked design, return to the equipped design, then try a backward cap and a monogram. Confirm only Wear changes Juno. Pet hat arrows change the selected companion immediately. Check rotation with reduced motion on and off. Check waypoint contrast in snow and over night streets.


**Local crossing and flags.** At the landing city, place a Juno flag on the opposite bank. With the bridge down, the compass should point to the repair panel. Once repaired it should line up on the near ramp, guide along the deck and resume the bearing to the flag. Try returning home from the east. The label keeps the final distance. Replacing a CD flag with a player flag at exactly the same spot must cancel automatic tracking. The 323 targeted tests passed. The headless earned-save walk from Gantry Works through the Signal Mast passed at eea5bcef before this change. Still check actual camera turns and desk input on Mac.

**Companion fittings and menus.** From Landing Yard, follow the Garden Row road. Bandit (156 m) and Waffles (354 m) each accept one treat. Lumi fits a night lens or spring paw during that encounter. Existing friends show their gear automatically through the same rig on walks and in Locker → Pets. No new save fields or additional stat bonuses. Check the first meeting, reload, hats and walking. Reduced Motion stops the Locker sweep. Test toggles with keyboard and mouse in pause and title Settings. Check readability over bright terrain on Mac and Windows.

**Test log caveat.** One 231-test pass logged Godot object.h:912 slot >= slot_max during the first test_glim_designs case. The strict log check rejected it. An unchanged rerun passed 231/231 and the log check. Recheck for intermittent object-lifetime issues before release.

**Garden Row and Juno pins · December 16.** On a copy of the bridge418 save, run with --walk-opening --walk-opening-full --walk-opening-keys --walk-opening-rhythm --walk-opening-reaction-ms=520 --walk-opening-garden --clarity-strict --time-scale=4 --clarity-log. The lane-centre run had one 3 s snag near FurnitureBody and Character/Solids at 1830 m remaining. It still woke the Windpump, recorded local sales and saved with zero guide faults. Add --walk-journey-compass to sample Waypoint.walk_heading instead of targeting the road centre. From 1835 m this reached the Garden Row arrival radius in 310 game seconds with zero snags, both WREN lines and the home bearing. This uses keyboard steering and local avoidance. It does not prove a new player reads the HUD or sees the correct on-screen angle on Mac.

**Tracker.** On Verdance, open a locked pet in Locker → Pets and choose Track on compass. Check the cyan flag, name, metres and the Juno map edge. Feeding that pet clears only its own pin. Replacing it with a personal pin protects the new one. Mark the same cell beyond signal on a controller to clear it. Uncovered new destinations still refuse. Test a second animal, a USB drive, other worlds and a small window. Native controller and Mac checks remain open.
**Locker and companions.** On a new Verdance save follow the Garden Row road from Landing Yard. Look for Biscuit at about 42 m and Sunny at 78 m. Interact to give a free treat. At Locker → Pets, cycle silhouettes, choose a friend, fit a Juno hat and travel. Browsing must leave your actual companion alone. Check that a changed bot theme updates distant and local drives without interrupting a sweep. Looks only disables the suit, pet and crew perks. Check names, arrows and locked previews at small window sizes on both platforms. The current currency art is Flux pending a player choice.

**Lumi and the crew.** Start a fresh Verdance save and check that the Magnetizer, Auto Bale and Auto Collect are locked. Land on Ochre, fit the first two tools (Auto Bale still requires research and Chest Size 6), then buy Auto Collect for 10,000 cubes. Check both toggles individually and return to Verdance. Older installed tools still work. Watch pieces lift, bank and trail into the hopper, then try reduced motion. Compare the new Locker kitten and its hat in the field. Wild cats are separate.

**Command check.** A stranded cleaner needs help and cannot answer a call. Send one free cleaner to a single open hex and check its actual destination. At Stack Works Grommet-50 selected 116389 before the fix and 116388 after (requested 116388). The headless run reported shutdown resource leaks. 379 targeted GUT tests passed. Check native Mac and Windows performance, especially continuous pickup and field hats.

**Shore rescues, cats and robot deadlines.** After ten minutes with Juno repaired, check for two cleaners at one hub and a working cleaner 25–55 m from Lumi on the first two land rings by water. Sand and mud are inferred from shoreline proximity. Click the coral Help marker in Juno to pin the cell. Walk within 4 m to earn A Helping Hand. One stop at a time, releases its job, rejects direct dispatch, resumes unattended after four minutes or beyond 180 m, waits twenty more minutes before another. This is a local encounter, cleared on reload or travel. Check the marker in a crowded live shoreline and on Mac. Cat heads have wider cheeks, eye highlights and an idle tilt. Previewed Mochi and Domino in the Locker on Linux GL. Verify the other hats on device. Reproduced F239 floating-point deadlines and tested manual Bay and automatic Fabricator completion at five tick rates. 264 GUT tests passed across nine suites (4,084 assertions).

**System check on ecf9d59d.** Solo --walk-planets --walk-planets-all --walk-planets-survey --clarity-log --load-report passed all five worlds using staged progress and actual flight controls. Final-cell accounting reached exactly 100% per world in detached surveys. Anvil refused Homeward with earlier worlds incomplete. This does not verify a full earned campaign, pacing, native performance or a child’s ability to navigate unassisted.

**Fairground to Stack Works, radio and Locker.** Replayed the earned route from the saved Fairground crew with --walk-opening-route=6 --walk-opening-fabricator --clarity-strict at 4x. The first failure was a false alarm. Another site can grow the world count while a paid robot waits. Check the same order and local crew before release and exactly one local addition after. Both jobs passed with automation, the Tall Stack was paid, two local WREN lines played and no guidance faults were recorded. Fairground copy was then clarified. Gantry through Stack Works each have one optional nearby cleanup reflection. Two early story cards keep their WREN lines after Juno wakes. Replayed 223 GUT tests across 11 suites, no failures. Rendered Locker Cats at 960×540 on Linux GL and corrected clipped pedestal, harsh lighting and deferred focus after switching tabs. Check field movement and the other hats on device.

**Loading.** The --walk-planets-all harness was timing out on simulated time during worker joins. Use a real-time deadline. Windows and Linux now cap the requested loading work slice at 60 ms. Mac keeps 24–48 ms. A single long operation can still exceed those limits. F238 measures allocator use for detached grids and fake events only. A concurrent two-game run here ran out of host memory loading Anvil. Run the full journey alone and measure process memory. No user save required.

**Private cat update ce9382b3.** Greenfall-Mac-eac1c823-to-ce9382b3.zip (3,872,885 bytes, SHA-256 b4c17e459edbf6ae44f307157107a95b22bcdbbd44280b9398c1bd0d8725fcf2) applies to the original eac1c823 only. Checked shell syntax, executable mode, wrong-base rejection, reconstructed pack digest and Linux release headless startup through frame 600. Native Mac and Windows play still need verification. Earlier earned crew route passed legs 4 and 5, then failed the Haul Bug ready assertion at Stack Works even though the toast, manual release and local hire succeeded. Check order identity and local vs global counts with concurrent fabrication before changing the test.

**Locker → Cats.** Six optional walking companions use the feline rig and a short trail of Lumi’s ground positions. Wild adoption stays independent. Share found Juno hats by family, with per-cat outfits and an explicit Walk alone option carried through the Locker archive. Added 11 in-game achievements including 1 km together. Register the new uppercase IDs in Steamworks before publication. 88/88 focused GUT tests (trail cat, achievements, both Locker suites, Juno and hat finds, fauna, UI2). Still review hat fit in motion, tight turns and bridge surfaces in a rendered playtest. The separate staged all-world walk passed Ochre then timed out building Tidewell. Do not claim full campaign signoff.

**Private Mac update 0ca707df, from eac1c823 only.** Greenfall-Mac-eac1c823-to-0ca707df.zip (3,860,835 bytes, SHA-256 f274a79d8c9d5ca6fe0d7d89097b6b3ee18525bc9fc1c27d1afb49fb28aa95f9). Extract the entire update, use Update.command with the original app, open the new copy. Linux 4.7.2 release engine loaded the reconstructed pack for 600 headless frames. Verified ZIP, script mode and syntax, wrong-pack refusal and reconstructed SHA-256 e2e2331d4599c03db81a520156c722cd5488623761265f395d01888dbf473b27. File picker, ad hoc signing, audio mix and Mac frame times still need hardware. Follow [manual CI](https://github.com/LukeBesel/Greenfall/actions/runs/49715880886) for full tests and native smoke. No release published. Recheck the paid builder path from Gantry with --walk-opening-fabricator on route 4, Continue on 5 then 6, then --walk-opening-drive=first --walk-opening-confirm-flight --walk-opening-priority before the optional yard.

**Lumi’s seed song and travel.** The window question follows Lumi from the vault to the first wild grass and the return home. The missing third note after the crash resolves in play. See story/intro.gd, player/patch_model.gd and data/story_arc.json. On each later world, check touchdown, departure and the one-time 50% personal radio reply to the recovered Codex record. The document can wait until the player opens it. New translations in six languages are drafts. Check by ear, with motion reduction, subtitles off, Skip, Continue and a real controller. No new mandatory dialogue stops.

Linux headless, 252/252 focused checks across 14 suites including both prior CI failures (15% boundary on Ochre and Scoopie lane fixture). Seven replay checks passed before the final tilt polish. Rendered the window shot using tools/intro_preview.tscn and fixed the standalone captions clipping behind the bars. The earlier b9c07e65 --walk-opening-drive=first strict accelerated simulation earned 1311/8727 at 129.7 game minutes, bought Mk V, landed on Ochre, returned to Verdance at 130.3 with no guide faults. This is faster than the natural-play target. Check economy and pacing with a human, especially multi-million crew payouts. This does not verify 100% completion or later planets.

**World vs travel progress and paid survey hires.** Juno shows land left worldwide (including wilderness) and under Lumi at the current base, both with percent remaining. Gold goals, launch gates, return titles and globe use base areas, the separate campaign survey. Run --walk-opening-drive=hire on the earned Stack Works save with the flags below. At 4.65% the 60s Scoopie order kept a cleanable target, returned the beam at ready, cleared on release and added one cleaner. Zero guide faults. Linux headless Godot 4.7.2, 569/569 in 23 focused suites after the label changes. New translations are drafts. Prior Mac package below predates these changes.

**Stack Works and Mac content update b9c07e65.** Continue --walk-opening-route=6 from the preceding Fairground run. Earned Mk III and base level 5, hired both workers, first local delivery after 15 game seconds, woke Tall Stack with 200,000 cubes and 60 Parts, earned thrusters and saved. Strict guidance passed with zero faults. Loaded checkpoint recorded 88.7 game minutes, 406/8727 eligible regional hexes. Next card pct_17 means 10%, then work toward 15% and the drive. This 4× scripted run with 60/60 perfect presses does not measure player pacing. Continue on a copy with --walk-opening-drive=first --walk-opening-confirm-flight instead of --walk-opening-route=6.

Greenfall-Mac-eac1c823-to-b9c07e65.zip (private, SHA-256 ea534d8072233c9c61ee1f92bd5898057fb12991f3863773b43c0fd38e3d6236) rolls the Bay, Juno and funding changes into an update from the original eac1c823 app. ZIP integrity, executable bit, shell syntax, wrong input rejection, resulting pack hash and 600-frame Linux release smoke passed. Native Mac picker, signing, startup and performance unverified. GitHub run 49704674682 covers an earlier revision only.

**Fairground after a1f169eb.** Linux 4× keyboard replay --walk-opening-route=5 from the Signal Heights replay save, other settings below. Earned 60k for level 4 after pressing 24 bales over 136.5 game seconds, landed at Fairground, built two robots, got an autonomous sale in 22 seconds, cleared four local hexes, woke Big Wheel for 38k cubes and 82 Parts and earned Fuel Cell. Next card rocket_tier_3. Strict audit passed with zero faults or stuck stretches. Juno had called 24 bales “a few”. Now the shared funding lesson explains pressing bales for a local driver or selling at the scale without one. 376 focused tests passed including remote vs local Haul Bugs. This was an automated continuation, not a native playtime measurement.

**Signal Heights after 23f0e468.** Continue the Gantry save with --walk-opening --walk-opening-full --walk-opening-keys --walk-opening-rhythm --walk-opening-route=4 --clarity-strict --clarity-log. Fixed 30 fps, 4× time, 520 ms reaction. The first replay bought the Research Desk, finished Scoop Beam, flew to Heights, repaired guidance, reached base_4 and passed, but a Haul Bug offer played AFTER its 1,329 cubes and 83 Parts were spent. The strict audit measures volume and timing and missed that contradiction. Juno now checks outstanding orders at that Bay for optional offers and retires matching instructions on payment, without counting a hire until release. Same-save replay confirmed a street cleanup cue then a ready notice, no stale offer, no 3/3 town count on arrival, and no town fraction under Release Scoopie. 375 tests passed across 15 suites. Next continue the earned signal save with --walk-opening-route=5 then =6 on the next save. Native timing, played first-to-last continuity and full cleanup still need verification.

**Bay release after b43326dd.** Final Gantry run from a Windpump save on b43326dd passed with zero guidance faults and zero stuck stretches. Both WREN landing lines and the local cleanup cue came before the Wild Mint Codex lesson. The replay also exposed “Release Scoopie [1 / 2]” inheriting the town count and “Building for 1 min” with a second left. Shared order cards now stop counting once ready, the Bay and HUD keep a single live timer each, and the Bay no longer asks you to return when already inside. 374 GUT tests passed across 15 suites, 8,399 assertions. The b43326dd private Mac update predates these Bay copy and counter changes. Its reconstructed pack passed the Linux release launch check and wrong-pack rejection. Native launch and signing remain unverified.

**Garden Row through Gantry · Juno and radio.** In a Linux Godot 4.7.2 keyboard replay at fixed 30 fps and 4× speed from a copied legacy save (~44 min), the route after the banks took 307 game seconds on foot. Built bench, Bay, Scoopie and Haul Bug, released both, got local delivery, cleared four local hexes and woke Windpump (600 cubes, 30 Parts). Rocket became next. Five optional finds interrupted the trip. Now one cue per destination explains gold vs optional finds, a paid robot under construction suppresses the duplicate build hint, and Juno scopes gold work to the active yard on any planet. World and current base percentages are remaining, gold fraction is completed toward this task.

Separate post-Windpump save replay reached Gantry, repaired the crane and frame, advanced to the signal tower. Launch initially failed strict clarity (four messages in 30s). Deferring the first Codex lesson until landing passed the replay with zero guidance faults. Added a further guard across the gap between WREN lines and a separate Juno goal fraction. 297 focused GUT tests passed (7,368 assertions, 13 suites). Next verify at normal speed on native Mac and Windows from an uninterrupted save, including the short snag near launch furniture, optional hints on the walk and stable HUD at large text. These Linux checks do not establish native performance or a full campaign pass.

**Garden Row handoff and private Mac update d0998701.** Follow-up with objectives processing, tutorial complete, repaired bridge and both banks staged. From East Bank cell 9610, following the active waypoint reached built site 9 within 4.18 m, hub_fly_2 advanced to hub_wake_2 and the marker moved off the pad to the local job. Queuing scene deletion and waiting 20 frames before quitting cleared the previous harness exit errors. This does not verify the full opening or coil recovery. Continue through local cleanup, the Windpump, lift coil and rocket from a real save. Keep the initial tutorial complete in staged profiles or it overrides the walk with its own marker.

Greenfall-Mac-eac1c823-to-d0998701.zip (private, SHA-256 4151f896e0cac06fe2903369340c3e166946d3dde0e8025050677c444dd7aba6) requires the original eac1c823 app. Validated archive, shell, permissions, rejection of wrong pack and exact patch reconstruction (SHA-256 f123989734280e9409001429594411c4a90a19f9f0bc8f22679201299b18cf2a). Linux Godot 4.7.2 release smoke with the reconstructed content loaded fresh Verdance and exited cleanly after 600 frames. Native macOS install, signing, controls and speed remain unverified. CI run 49704674682 covers older 8679c470 only.

**Garden Row shoulder clearance after c8866046.** Juno checks the width of Lumi’s body against solids on every projected stride. The old ray passed street furniture at cell 25164 while Lumi stuck 1,781 m from Garden Row. Reproduce on fresh Verdance with the bridge fixed and banks complete, hub_fly_2 pinned. From East Bank cell 9610 or Landing Yard steer along Waypoint.walk_heading every 24 movement ticks at 30 Hz. Wait for hub 9 to build before the last 380 m. Both staged Linux headless walks reached the loaded site within 4.2 m and 4.5 m respectively. Objectives were held fixed for steering, so separately verify the transition to the Windpump and manual steering on Mac. The temporary harness logged resource leaks on forced exit. GUT command survey, Glim projection, waypoint trail, Bellford crew, crew v6 and Bellford passed cleanly (123 tests, 4,613 assertions). Both offset-wall cases failed before the fix.

**Named Juno routes after 8679c470.** In a staged Verdance run set bellford_bridge_fixed and bellford_banks_clean, select hub_fly_2 and inspect Juno at 1280×720. The real pad and command target agreed, Garden Row · 1.9 km moved above the gold pin beside the waypoint shortcut. The previous layout lost the name there. On the follow HUD a second regression hid the entire 1.4 km bearing when the compact compass fit but the route strip did not. Covered in test_waypoint_trail. Still walk from both banks on Mac with obstacles and a competing personal pin. GitHub run 49695741969 failed one stale West Bank Parts hint assertion on f7a6df27, already corrected in the newer 8679c470 run 49704674682. That run predates these navigation changes.

**Juno and remote islands after 887ac376.** Juno now shows the active regional percentage goal in yellow using the same calculation as the goal card. Dirty land outside its scope stays cyan. The Bellford bank objective takes priority. For the Verdance island check, flood nonwater neighbors from all bases and exclude wilderness within 1,211.4 m of any site. On fresh Verdance with Hover Jets granted, place Lumi on the nearest connected ground for each remaining isolated target, steer FeelInput in world space toward its center at 30 Hz with Patch._move for up to 80 seconds. All 35 targets crossed water, landed and cleared using field.remove_piece. This bypassed long-distance travel, streaming along the intervening route, scoop and inventory. Recheck ordinary play before claiming 100% completion.

**Wilderness restoration after 77e63afd.** Hex-ring regions left 1,275 wilderness cells inside the assumed 311.4 m starting circle on fresh Verdance. Growth now checks the real region mask, finishes the last 4 m to the cap, rechecks saved growth in batches and clears streamed junk without pickup rewards. No save format change. A headless fresh-map probe gave all ten regions full growth on a copy of the grid and restored all 93,910 eligible cells in 201 calls. Of the 21,182 beyond reach, every 211th cell sampled (100 total) generated pieces and cleared via SphereField.remove_piece. This bypasses movement and carry limits. Flooding land neighbors from all ten bases found 201 disconnected dirty cells, none in campaign regions, 35 outside growth. Verify those 35 with Hover Jets in real play before claiming complete world coverage. The seven site, ledger, map, Bellford, shore and crew suites passed 87 tests. Campaign completion still uses the regional figure.

**Juno world survey and dispatch after 63c66c98.** On fresh Verdance the globe has 163,842 cells, 39,853 water and 33 base cells, leaving 123,956 cleanup hexes. Only 8,864 count toward the base-region campaign. Keep travel and world totals separate. Juno reads SphereCells.world_counts incrementally and follows Lumi for the named region. Bulk cell writes must still call refresh_all(). Test the count at the 95% per-cell cutoff and across reloads. Click a crew row to send nearest workers to selections within the count limit, drag a row to choose one by drop location or drag a dot to pick a specific worker. Check both Mac and Windows with large selections and many crew rows. Planet-wide completion through normal play still needs verification.

**Juno controls after 126979a0.** The short HUD shows Juno after wake-up. A one-time guide cue offers the device’s current command key during early cleanup once a robot is built. The map explains selection, pan and exit. Cleared land accepts planting but no invisible cleanup orders or hover outlines. See PLAYTEST for controls. Linux Godot 4.7.2 headless passed 191 tests across guide, onboarding, crew, v8bot, survey, haul and overlay keys. Inspected the staged 1280×720 West Bank view in a real Verdance scene with simulated cleared cells and a forced survey goal. Verify task discovery with a new player and physical trackpad. Two Linux software GL captures with rendering suspended during part of the run recorded a ~3200 ms longest build frame. Profile this separately from native Mac startup. Workflow 49699518952 targets 121ac8a2 and predates this and the trail changes.

**Garden Row trail after 121ac8a2.** Night Ferry’s Fog Radio now multiplies Lumi’s electronics and metal Part drop chances by 1.2 using the existing Codex receipt. The last trail find is a physical Ferry blue paint can 650 m from Landing Yard. The Locker and Codex give clues. It remains through a hex clear and requires a nearby interaction. Eight Godot 4.7.2 Linux headless suites passed 64 tests, including a real terrain sample at 650.29 m, a registered interaction after a clean signal, duplicate rejection, serialized ownership and Locker access. Check visible placement after town streaming and native controls. Workflow 49699518952 covers 121ac8a2 and predates these trail rewards.

**Parts ownership and travel after 3de2c3e0.** Lumi's whole and partial pickups explicitly identify personal clears. Crew keep cube receipts, progress, hats and visible effects but cannot roll paint or salvage Parts. A single Finder is available per planet across its Bays and excluded from first-worker recommendations. Each woken local far base adds two Parts per find, up to 12. Earlier fixed yield left six yards below the drive price after two hours from broke. With a Finder the reduced-world Verdance and Tidewell tests paid the drive after ~26 simulated minutes of earnings plus ~3 minutes after an optional yard purchase. This is late-game tuning, not a fresh-start estimate.

The first four departures and Mk VI survey now require 15%. Tool rewards remain at 25%. Kept the saved Tidewell step ID tw_pct25. A new test follows compact cards including return flights for missed tools from early departures through full restoration. Linux headless Godot 4.7.2 GUT results across overlapping runs: 311 opening/crew/departure, 174 campaign/map, 153 story/launch/guide/away and 86 launch/crew/model tests passed. Fresh Verdance paid Mk V at 226.7 and 234.3 simulated minutes. Native checks, translations, real travel, player comprehension and the pause between late milestones (up to 15 simulated minutes) need review. See ROADMAP for the next Mac run. Earlier desktop workflow 49695741969 targets f7a6df27 only.

**Verdance Parts Finder after 75bc3604.** Build at a Bot Bay once Haul Rig opens. One per Verdance crew across all Bays, including orders in progress. The Fabricator mix excludes it. Initial tuning is 450 cubes and 15 Parts, one minute of assembly, 2 Parts per newly searched dirty land hex after 15 seconds plus travel. Search speed is upgradeable. The violet worker uses ordinary ground routing and leaves trash and cleaner claims alone. Completed searches are saved with the crew. Check two Bays, Continue, dragging the violet dot to another dirty block, and whether early income feels fair on a real save. Linux Godot 4.7.2 headless passed 207 tests across crew, Fabricator, achievements, bots, models, UI, command and waypoint suites. Native builds and human pacing checks are pending. Check other automated sources of Parts separately.

**Parts transition after c9e54d6f.** Normal play stops polling the buried detector. Keep old save data and the explicit developer probe. Detector Coil and Signal Finder can no longer be bought. Old rare-signal events retire quietly on Continue. The two collectibles now come from Curio Capsules. Aurora's 8% bonus now multiplies the chance of finding a part in scooped electronics or metal. One found piece adds one to parts_found regardless of rarity, so requests and Magpie remain possible. Linux headless passed 152 tests across events, saves, pacing, bench, Bellford, HUD, Parts, requests, pickup, designs, QA and onboarding. Next implement the single Parts-only finder, audit remaining hex and automated salvage rewards with the first-hire budget, and check old profiles and localization in real play. The pending f7a6df27 desktop run predates this transition.

**After the f7a6df27 build cut.** F210 and F233 reproduced against live code. Personal pins still win immediately. Within 0.5 m of a distance tie, Home and the current goal retain their priority until a target changes. The two-spin test with a three-frame pin went from 57/117/237 label switches at 30/60/120 Hz to two each. Manual Bay assembly now waits through loading and launch. Injecting a 120 s frame in either phase keeps the full 60 s order, then 27 s of play leaves 33 s. Godot Linux headless passed 149 navigation and 97 crew/fabricator tests. These are simulated timing checks. Verify real suspend and compass motion on hardware. [Desktop run](https://github.com/LukeBesel/Greenfall/actions/runs/49695741969) predates these two changes.

**Desktop test isolation after 526c4feb.** Reproduced the end-card test leaving close-planets enabled before the guide and mission tests. Preserve the original switches before entering one-planet mode. The focus probe now waits on the monotonic clock used by InputGuard. Explicitly seed the unlocked workbench tier and fresh campaign profiles for early Locker, launch and survey checks. Linux headless passed 202 tests in nine suites together, then 47 including a temporary late-profile seed (drive 5 and 68% restoration) that previously broke three checks. No player profile format changes. Check the manually dispatched Build game run for full-suite and native results before shipping.

**Garden Row and Bot Bay checkpoint after 645b4a8c.** On the generated opening, the old Garden Row route could miss the west repair controls by over 1.5 km. From East Bank cell 9610 the guide now follows dry turns to within 3 m, then continues to the service lane after repair. Stepping off the lane midway still leads back to the road. Reproduced F192 through a timed purchase and JSON reload. A competing hire previously caused a refund of 150 cubes and 30 Parts. A paid receipt now permits one extra worker at that Bay, with normal admission and repeated releases blocked. Godot 4.7.2 Linux headless passed 180 tests across bellford_crew, glim_guide, waypoint_trail and guide_clarity plus 97 across crew_v6 and bot_fabricator. Still check the walk with camera and collision, simultaneous remote Bay orders, and native Mac and Windows builds. These changes and the Juno survey update are newer than the earlier Mac package.

**Steam targets.** Every feature must work on Windows x64 and macOS (Apple silicon and Intel). See the [desktop release checks](steam/README.md#5-builds-and-depots). The standalone Mac playtest is one testing route.

Current source is on [codex/planet-one](https://github.com/LukeBesel/Greenfall/tree/codex/planet-one).
The previous private Mac patch [ef1284ed](https://github.com/LukeBesel/Greenfall/commit/ef1284edb698a2ea41602ad22b055f711b8bd672) includes named late-game flights, smaller return targets, compass collision priority, quieter rare signals, protected name entry and cloud reads, scenery persistence, curved-world signal fixes, separate bank labels, translated exploration clues, player flags, counted contacts, Night Ferry finds, USB clues, scrap beetles, the scrolling compass, saved area cues, final pickup accounting, cargo settlement, named walking directions, earned departure protection, unique landing counts, Garden Row turn guidance, staggered loading, yard recovery, split cleaner dispatch, Juno edge bearings, yard detours, solid machines during construction, bank counts, stranded crew recovery, Juno signal and drag orders, and timed Bot Bay releases.
Apply it to the **original eac1c823** app. Keep the resulting copy separate and back up saves before testing. The [Dec 9 notes](HANDOFF_2026-12-09.md)
are historical. Their branch, update script and integration instructions are obsolete here.

## Juno Command and currency checkpoint

Use a fresh or resumed Verdance yard. Drag to pan, Shift-click to toggle work, Shift-drag to extend the starting action, or drag a visible worker dot or an eligible role row onto a block. The row picks one available local worker. Haulers follow bales. Esc exits. Keyboard and pad bindings remain. Opening sends a short cyan sweep and a quiet pitched UI tone. Reduced motion suppresses the sweep and pickup sparks.

In signal, cyan fill means dirty and no fill means clean. White is hover. Gold rims identify remaining West or East Bank work. The world line uses SphereCells.world_counts for all cleanable land. The local count follows Lumi. Base area milestones use a separate survey total. Gold station badges stay on the bench or Bot Bay while the approach still targets accessible ground. Cyan pins replace violet flags. Purple remains reserved for Parts guidance pending retirement of the old detector.

Godot 4.7.2 Linux. 93 tests passed across command_survey, juno_pin, crew_v6, waypoint_trail, v8bot, money and usb_clues. Another 85 passed across sale_feedback, hud and v10ui. Rendered both West Bank and no area goal at 1280×720 with staged cleared cells and a personal pin. No rendering errors in the final log. This does not verify the unlock sequence, cleanup visuals, native controls, audible mix or new translations. Desktop workflow 49672938650 failed prior to export on the earlier build. Keep the Mac walkthrough open.

## Start here · Garden Row

**Lucas paused the Mac walkthrough because he could not find Garden Row.** The
[walkthrough checklist](ROADMAP.md#mac-playthrough-notes--december-13) contains 75 open items.
Read the full list. Items 65, 66, 68 and 69 describe the first problem to reproduce.
Items 70–75 set the standard for teaching the game. The first navigation changes are in source. Keep these items open pending play verification.

**Progress on the shared navigation path.** The follow camera previously projected distant
goals through the curved planet. Beyond 80 m the guide now uses the local surface bearing.
The leading diamond shows ground distance for on-screen destinations from 10 m away,
except for the workbench tool marker. The normal guide deferred to Command view,
which drew no mission target. The overlay now reads the settled objective, shows a
distance and an edge cue for distant goals, and marks Lumi with a cyan crosshair.
This applies to shared waypoint targets, including other towns and local objectives.
Beyond 80 m the top strip now points toward the active target with distance. Home has a separate cyan cue beyond 65 m. Still open are a full landmark compass and obstacle-aware routes. Check the trip back to base as well as the outward journey.

**Automated evidence.** Godot 4.7.2 headless GUT passed 238 tests across
`waypoint_trail`, `glim_guide`, `guide_clarity`, `overlay_keys`, `hub_plan`,
`glim_projection` and `crew_v6`. Added checks for distant bearings on both sides,
target removal and distance text switching between travel and a nearby tool.

**Next verification.** Compare a long walk and a short delivery. Check for overlap with
the crew card, radio and Rare Part Signal, especially near the screen edges and in
translated UI. Verify heading after panning away from Lumi, on both sides of the globe,
and after resuming a save. No native Mac build or visual confirmation for this pass yet.

1. **Reproduce the lost player’s view.** Use an isolated
   Verdance profile at “Walk to Garden Row” after WREN mentions the Windpump’s spare
   lift coil. The player saw 1.5–2 km remaining. A roadside sign repeated the distance.
   A nearby Rare Part Signal had a useful diamond and distance, but the main route
   was hard to follow. Capture normal and Juno views before editing.
2. **Trace the existing guidance.** Start with `story/waypoint.gd`,
   `story/waypoint_badge.gd`, `systems/glim/glim_guide.gd`, `systems/glim/glim_route.gd`
   and `robots/sphere/sphere_command.gd`. Keep one clear destination across views.
   Check turns around buildings, leaving signal range, a competing part signal,
   returning from a menu and continuing a save. Test until a new player can reach
   the Windpump, identify the next action and find home without coaching.
3. **Teach through play across the game.** Start a fresh save. Track each unlock,
   its purpose, first action, feedback, way back and repeatable help. Check movement,
   camera, cleanup, baling, sales, cubes and gears, scanning, upgrades, every bot role,
   assignments, automation, Juno, music, Codex, Keepsakes, sections, repairs, travel
   and return. Apply the same check to every optional screen and future unlock.
   Start the companion and collection review in `ui/glim_panel.gd`, `ui/glim_studio.gd`,
   `ui/codex_screen.gd` and `ui/extras_panel.gd`. Use the player's actual bindings.
   Check whether a beginner can say what to do, why, where to go and which button
   to use without reading a guide. Record any point that needs outside help.
4. **Continue the full checklist.** Recheck the Mac issues and pacing below. Mark an
   item complete only with evidence and keep outstanding human checks visible.

**Movement, camera and cargo.** Both gauge fills now use capacity as the right edge. Overfill still changes the count and color. Camera tilt accelerates gradually at workbenches and walls. Focus loss releases all four movement actions. Godot headless passed 79 tests across input glyphs, dock clearance, sphere lens, camera bot and bale handoff. Check 16/17, full and overfill on Mac. Try a fast turn near a shelf and a wall, then release W while switching apps. The original stuck movement cause is unconfirmed.

**Parts wallet.** The idle Parts row returns after a pickup receipt and stays visible during automatic orders. The balance itself no longer fades. Godot headless passed 94 tests across HUD, sale feedback, dock clearance and crew v6. Verify the wallet alongside the order receipt at small resolutions on Mac.

**Settings and guidance.** All six tabs have reset confirmation. Gameplay saves Show control hints, enabled by default. The normal strip still yields to radio, menus and hidden HUD mode. Bale prompts show both desktop bindings and adapt to touch and gamepad. The first CD card checks live playback. Godot headless passed 274 tests across 15 suites including onboarding, resets, input glyphs, CDs, goals and HUD. Six draft locales passed placeholder validation. Check long translations and controller focus visually. The full Juno, CD and discovery lessons remain open.

**Loading, Lens and landing.** Show percentages during ordinary loads and planet flights. Meter work on cached and uncached assets and prepare wildlife calls alongside world setup. Lens view hides the shell until exit. The falling capsule lines up with the parked model and the intro uses separate engine, glass and ground impacts. Headless suites passed 62 tests for sound, intro and loading plus 130 covering worker progress, lens, camera, bots and far yards. The runs overlap. Check actual Metal load stalls, motion and audio on Mac. A displayed percentage cannot refresh during a main-thread stall.

**Base guidance and crew portraits.** Both ground outlines clip against the nearest yard on the globe. Ground probes use the world layer so street props such as parked cars no longer lift the ribbon. The weigh plate has a green rim independent of bloom. Check parking rows, the quay and a second yard in motion on Mac. Command view uses its own geometry. Godot passed 79 tests across onboard, far yard and checklist focus. The three shader variants passed an isolated OpenGL compile check. All six shop portraits were rendered from the game models and checked together for front visibility. Regenerate with tools/item_pictures.gd when models change.

**First CD and old saves.** Sunbaked starts as before. Morning Shift now joins it and Greenfall in the early shuffle, including on Continue. This bonus track does not consume a second pickup or unlock the Music upgrade. The shared music director now treats deleted listeners and decks as absent after a scene change. A combined test run caught a stale listener from a different suite. All 73 tests then passed across music rules, Tunes, picker, scratched CDs, secrets and profile rewards. Verify the three tracks on a real early save and check audio between yards. Still teach the difference between permanent CDs, one-play discs and Juno’s portable player in the game.

**Mac update 44d7c690.** The ZIP passed integrity and shell checks. The pack step rejected a mismatched input and rebuilt SHA-256 `fcc0898019c1956d729d2a63c4adf51e856a4ad42a3005a0a76257fc86e8e21a` from the original. The same pack ran in Godot 4.7.2 Linux release headless with cached geometry, fresh Verdance and intro skipped. Loader ready in 14.18 s, longest reported frame 424 ms during build. Six gameplay performance samples followed and exit was clean. Profile the build stage on native Mac with a cold cache. Finder selection, codesign, Metal rendering, live sound and Continue from the actual Garden Row save remain unverified.

**After the Mac package · home bearing.** Follow and Command show a cyan house, heading and ground distance beyond 65 m from the first yard. Suppress near home or when the objective points there. Removed the repeated 250 m physical boards from the game. Godot passed 137 tests across waypoint, journey, clarity, onboarding, overlay keys and crew commands. A fresh headless --walk-journey --walk-journey-only=walk --walk-journey-boost reached Garden Row from 1,870 m, saw the home cue and passed the full-chest and straying checks. This scripted driver knows its destination. Check a real player turning back at Wend Bridge and compare Juno after panning, especially near events and narrow HUD layouts. These edits postdate 44d7c690.

### Locker and local work

Juno's receiver previews outfits. Use the Locker for purchases, Match Lumi, hats and initials. Sky, round eyes and Chalk now arrive at levels 5, 8 and 12. Saved style_earned receipts still count. The sled costs 10,000 cubes. A general multi-hex job stops pointing away when Lumi can work nearby. The first lesson, surveyed areas and return trips keep guidance.

271 headless tests passed across 13 scripts, including the 8/10 cleanup case and radio previews. Check this visually on Mac and verify older profiles before marking playtest entries complete.

### Integration status and next checks

Read [Claude review and coordination](CLAUDE_REVIEW.md) before combining any branches. Site placement and Mac loading changes passed 27 reach and hub tests and 36 loader, outpost and threading tests. Native Metal frame timing and first-use shader stalls still need measurement.

### Persistent goal text

Keep the active direction beyond eight seconds, including radio, toasts, language changes and sales. A more specific action temporarily replaces the general line. The clarity log omits hidden price suffixes. 392 tests in 13 scripts passed with 8,116 assertions. Check HUD crowding on a small Mac during a transmission, an arrival and an objective change.

The automated Verdance departure run repaired the bridge after 22 tiles and finished the active route in about 162 simulated minutes. These are fast scripted actions, not a human playtime estimate. Revisit the bridge gate and local crew upgrades before tuning the departure threshold.

### Wend pacing trial for fresh landings

Only a fresh Verdance landing sets wend_local_route. Continue retains the original promise including existing repairs. The seed 4471 route now asks for 100 home-bank blocks with 10-block progress segments, then nine east blocks in groups of three. Smaller banks scale down. The bridge prompt, task, repair check and crew priorities all read west_needed(). The normal west quota is already covered on crossing, avoiding another trip.

113 headless tests passed across Bellford, crews, outposts, guidance and departure. The scripted run bought Lift II after 30, repaired at 100 and paid for Mk V after 226.4 or 234.1 simulated minutes from the opening fixture clock. Both used the same 15% minimum. The second run used crew-only income on the final stretch. These are simulated minutes, not wall time. Test whether the new lead-up is engaging, whether more optional upgrades are needed and whether terrain limits reach on other seeds. The previous Mac patch 060869b5 includes persistent guidance but predates this gate.

**After 3a9f190f · Juno and CDs.** On the first disc, teach its origin and the replay and track controls. Pause shows Radio until Juno joins, then Juno. Repair and world finds use the queued introduction with the live shortcut. Damaged pickups warn before playback and keep the safe default. The Locker owns cosmetics. Eight GUT scripts passed 159 tests and 4,949 assertions. Check small Mac screens, remapping during discovery and a real controller before signing off.

**Keepsakes after a0fcede8.** Use the initial site transform for consistent planet shots. Detect uniform old frames without rewriting player files. Compare only two usable captures. Show the surviving shot, Photo mode path and empty state if needed. Rapid panel changes no longer focus detached controls. GUT extras and photo_mode passed 18 tests and 369 assertions without engine errors. Still check actual Metal readback after a new landing, travel and save reload. Missing historical frames cannot be recreated from already cleared land.

**Earlier patch test.** Greenfall-Mac-eac1c823-to-2b6674bc.zip SHA-256 decc618cd7bde5edd30a2abdf9179f3ccfbe69590458a3bf7e9d38da67addfc5. Fresh release pack with --no-intro ran 2,400 frames, loaded in 12.131 s with a 419 ms longest loading frame on Linux headless. Profile outposts and first rendered frames on native Mac before claiming a smooth start.

**Codex onboarding after 2b6674bc.** One new non-landmark find from live scans teaches the book with keyboard or Pause > Codex. Leave catch-up quiet. Preserve the pending entry across reload and explicit tab opens. Focus the named entry on a normal visit. GUT achievements, subtitles and overlay_keys passed 33 tests and 902 assertions including a headless Verdance glass discovery, open and close actions, assignment continuity and movement re-enable. Six localization checks passed. The separate one_planet suite still has two retired story checks pending. Check native pad focus and the timing of first cleanup against spoken guidance.

**Movement and camera after 8355bcdc.** Clear pending mouse and controller turns, yaw prediction and duplicate gesture state at control handoff. Window and app focus loss or suspension release held actions even when paused. Return settles captured motion. GUT input_feel, input_glyphs, camera_bot, sphere_lens and overlay_keys passed 53 tests and 1,024 assertions. Native Mac check remains open. Hold W while orbiting the bench, switch apps with a menu open, release W outside, then return and close the menu. Verify no drift, stored turn or lost next click with smoothing both on and off. Check quick turns during uninterrupted play separately.

**a8d16185 Mac playtest.** ZIP SHA-256 b808a790b08d9d162c13af99caaeed90f7aa7ffba62fdfc92ec7f67b893eb1b1. Checked archive integrity and installer shell, rejected wrong base, verified reconstructed pack. Linux release headless Verdance boot with --no-intro ran 2,400 frames, 12.901 s to ready and 418 ms longest loading frame. Headless loads meshes on the main thread. Do not infer Metal timing from it. Next check is a native cold start with the intro and the window handoff steps above.

**Shore rows after a8d16185.** Two boats share 1.85 m slots along the local bank, with overflow rows and reuse of collected slots. Require dry cells on the scale network and skip both Bellford ramp cells. Preserve the old connected anchor if every candidate is obstructed or full. GUT crew_handoff, sphere_crew and bellford_crew passed 120 tests and 1,364 assertions including twelve loads on a curved shore with collection and sixteen at the two actual bridge ends. Still check visible alignment with beach art, heavy overflow and native play.

**Audit integration after 41bc00c7.** Reviewed and adapted e7cd524c (yard obstacles) and e3bcbf17 (fauna). Added the replacement Telescope outside the prefab and a connected minimum of seven clean land cells, excluding yards and water. Species thresholds still apply. This is a local habitat rule, not a named district completion check. Six GUT scripts passed 70 tests and 1,529 assertions. The qa/codex-audit probe with the actual telescope spawned on a fresh Verdance run found both Fabricator and telescope solids inside steering obstacles without reload. Neither blocked the whole hex. Check actual route clearance, wildlife timing and performance on Mac.

**Walk121 · Juno orders** Adapted Claude 3206ddc9. Plant and water orders release at their own stage. Each connected clean patch clears independently, announces once for actual work and sends its cleaner to adjacent work before normal dispatch. Six suites passed 175 tests with 2,336 assertions including stale replays and two disconnected patches. All six locale checks passed. Check the audible and visible cue on Mac, especially during other dialogue.

**Walk122 · recovered ground** Adopted Claude 8436a0d1. Junk landmarks clear through manual and crew paths. Selected scenery remains. Restored distant yards omit crates and barrels. Seven suites passed 34 tests including stove removal and scenery retention. Revisit the green shoreline at night on Mac to confirm the rendered result.

**Walk123 and 124b · command and routing** Adapted Claude ad7b16e5 and the panel reservation from 5401a7e5. Keep the cyan return bearing during outward trips, suppress it inside 65 m and for overlapping home goals. Juno explains count limits and immediately clears a refusal on a successful change. Haul Bug bonus capacity capped at 2× fork size. 129 crew and progression tests passed, simulated readiness 226.2 and 233.1 min. Another 40 route tests passed. All six translations checked. Still measure early Haul Bug balance, the first hire wait and real playtime on Mac.

**Mac update 9031a385 and Walk126.** SHA-256 611ae4f887354ec105c7225d4b920ce79ee53a3b9105e6bf934829cabaef031f. Verified ZIP, shell syntax, executable mode, wrong-base rejection and rebuilt pack digest. Headless Linux release ran 2400 frames on fresh Verdance without intro, loader 13.1 s with a 448 ms build frame. Mac launch, graphics, audio and actual walkthrough remain open. 44 tests passed. Controlled two-minute backlog of 30 local bales with no manual trips or new production yielded 0 vs 6 bales/min and 0 vs 18.75 cubes/min with one starting driver, leaving 18 bales. Does not establish player balance with live production.

**Fable 5 only** See [FABLE_QUEUE.md](FABLE_QUEUE.md) for 100 advanced assignments and ownership boundaries. Keep work on independent branches. Codex owns visual changes, onboarding, the Locker for Lumi, Juno and field robots, and integration. No hourly automation.

**Walk127–128 · after 9031a385** Gold bearing with distance for lead goals beyond 80 m, cyan home pointer alongside, precise pin on approach. Landing Yard HUD, globe location and Command card use measured bank names. Juno outlines eligible bank work and restored blocks. 150 tests plus 49 after adding a camera handoff check, overlapping suites. Verify native layouts, physical navigation, section boundaries outside named tasks, zoom, signal and specific-worker controls separately. These remain open.

**Walk129–132 · Core Incinerator** Five tiers keep the existing mouth, collision dimensions, scale and payouts. A local delivery charges the emissive rim without consuming energy or changing saves. The animated energy boost respects reduced motion. 66 tests passed including repeated deliveries and locality. Inspected Godot Vulkan renders for tiers 1, 2 and 5, corrected tint and emission. Check in-yard throw timing, outpost variants and native Mac lighting separately.

**Walk133–135 · pilot and Locker** New profiles can choose a name before launch. Verdance main bases include the labeled Locker free, including on existing saves. Five starter paints plus three local cleanup discoveries, skipping owned colors and avoiding hat drops. Walk135 passed 136 tests in ten scripts. POT current at 4,736 strings. Check the intro transition and wardrobe visibility in a native Mac run.

**Walk136 · Mac patch 64a79ba7** ZIP SHA256 f2875ab4c0505663a3220f7b7e71c8bfa215af42346bf2a7cffdc4167cf0ffe0. Verified archive, shell, pack digest and rejection of a wrong base. Linux release headless fresh Verdance without intro ran 2,400 frames with no errors. Ready in 12.35 s, longest build frame 441 ms. Native Mac startup, intro, interactions and a real Garden Row walk remain unverified. Command currently pans with move keys or stick, left drag paints and right drag erases. Still needed are drag panning, expanded zoom with earned signal range, larger selection footprints and individual bot dragging. Review F051–F056 branches before implementing shared logic.

**Walk139 · Juno map gestures** Supersedes Walk136 controls. Click to mark one hex on release, drag to pan, Shift-drag to keep painting and right-drag to erase. Keys and pad remain available. Seven viewport pixels separate jitter from panning. A round trip or focus loss cannot commit a click. 89 tests passed across v8bot, crew_v6, sphere_crew and overlay_keys. Six catalogs validate. Confirm trackpad sensitivity and hint width on native Mac before signoff.

**Walk141–142 · F011 review** Reproduced Fable 863f0903 in isolation with the current opening and tier tests (32 passed). Juno’s first Lantern and Scanner together can spend the first hire’s 150 cubes. Extended the existing warning to all visible upgrade rows while keeping purchases optional. Verified exact deficits and removal at 0, 60 and 90 spare cubes. 82 tests passed in guide clarity, bench tiers and opening pacing. No changes to grants, purchases or saves. The simulations do not establish human timings.

**Walk143 · Mac update 96cf7d7d** ZIP SHA256 bd5334b1557d75d488ff8ba6f7450c33fd8e369eafb21bd4cebc024e91b2c1ee. Verified executable bits, shell syntax, rejection of wrong base, reconstructed pack digest, ZIP integrity and 2,400 Linux headless release frames with no errors. Fresh Verdance skipped the intro. Ready in 17.0 s with a 753 ms build frame during concurrent testing. This is not a native Mac performance measurement. On Mac try a short click, slow drag, drag back to origin, Shift-drag and tabbing away mid-gesture. Check with a trackpad and large text.

**Walk144 · Juno signal review** Tested 3eb44dbc separately, 11 tests and 19,907 assertions passed. Keep the zoom and visibility limits independent. Before integration, filter the real terrain, order, hover and overlay paths together. A visible worker record currently carries its job and hub IDs through the proposed query. Add a case with a visible worker and a hidden job before using that output for route previews. Keep the known Garden Row bearing available at the edge without disclosing hidden crews or loot.

**Walk145 · Cleaner review** Tested b5af27b7 in isolation with the current controls and crew tests, 87 passed. The two-ring local sweep fixes early departures. In the branch's staggered two-cleaner example the other painted order finishes in 1,948 seconds instead of 391. Check a split crew or bounded local sweep for a second explicit order, call-count changes, reloading and Wend crossings before adoption. Continue adjacent work when there are no other orders.

**Walk146–149 · Bot Bay and bale accounting** Physical Bay purchases charge once and wait 60 seconds on the active planet. The pad shows the timer. Return and release the order, or refund if another worker filled the slot. One order per Bay. Direct scripted spawns and the Fabricator retain their own rules. Tested the UI callbacks, saving flags at 27 s, rejecting release at 59 s, waiting beyond 60 s, duplicate release and the first objective. Walk148 passed 196 tests. Included F041 from af7cc963, retiring a stale bale before readoption. Its race tests and sphere crew passed 31 tests before moving the fixture under tests. Combined Walk149 passed 183 tests. Check actual Mac Continue and far-yard release, controller focus and onboarding pacing with the new delay.

**Walk150 · Mac patch c68d91c2** ZIP SHA256 72b26ec661d268df7180bb4baa9a43052c0cae51c99a36bfea8e2504d14d75ed. Verified shell syntax, mode, wrong-base rejection, archive integrity and reconstructed pack hash. Fresh Verdance ran 2,400 frames in the Linux headless release engine without errors, skipping intro. Ready in 13.61 s, longest build frame 458 ms. This does not measure Metal. F052 at 78d8eb4a is a newer isolated selection prototype since Walk144. Retest F051 and F052 together before wiring both to Command.

**Walk151–161 · Bay pickup and automatic hires.** The first mouse run missed the return beacon. The ready card now targets the issuing Bay's standing point. Keyboard harvesting passed through first release. Mouse rerun reached release but counted seven guide comparisons when a resource hint replaced a station marker. Added a separate card versus pickup trail comparison and kept the eight-check minimum. Linux headless, synthetic input, top-ups, no intro or reload. No pacing or native Mac claim. Six suites passed 219/219 including home and remote card checks.

Independently reproduced five F001 failures (9dd4fccd) and two F006 failures (5209783f). A delivery callback even made 400 robots instead of five in a stress case. Ported the nested-step and handover guards, with a shared staged receipt and wallet update instead of globally blocking events. Before callbacks, both balances and the queue now agree. Full Fable schedule replay plus related suites passed 113/113. Kept the two regression cases from F006 in routine CI to avoid a long replay per run. Final four suites passed 107/107. F051 signal reach still needs integration and play checks.

**Walk160 and Mac 88b12dc5.** Mouse rerun passed all nine route comparisons through release, including the pickup card, beam and trail. Private cumulative update ZIP SHA-256 91a63c4d9332a5c3a2aa4ca55f7ae8fd62ca2ebda34a554c586b88876dc8be9d. Verified shell syntax, executable bit, wrong pack rejection, archive integrity and reconstructed game pack digest. Linux release headless 2,400 frames on that pack, fresh Verdance without intro, zero errors, ready at 16.302 s with a 463 ms worst load frame. Native Metal, pacing, actual Mac installer and long travel remain open. Next review F051–F055 at 689c437c and F056 at 428da0dc together. Keep distant objective bearings visible while masking unearned worker information and blocking out-of-range orders. Check both near and distant restored bases.

**Walk162–164 · Juno Command.** Adapted F051 and F056 from 428da0dc. The 1,600 m camera ceiling is separate from Lumi's 60/110/190/320/520 m tower reach. Built sites relay by level. A cyan edge marks the union. Reject remote clicks, brush, erase and direct nearest orders, hide out-of-range marks, leave terrain and navigation visible. Crew assignment within existing zones remains automatic. No new save fields. New test exercises zoom, blocked remote brush, worker visibility, tower, relay and walking. Linux headless 121/121 across crew_v6, sphere_crew, guide_clarity and camera_bot. Visual boundary legibility, real controller and Mac input, distant Garden Row route, per-worker drag orders and full map discovery remain open.

**Walk165–166 · Mac 4fbf7f82.** Cumulative ZIP SHA-256 2089dbb572778235dcab2e03e58c957587d59d9c6848dbb4d7739f55731fb662. Shell, wrong base rejection, rebuilt pack digest, ZIP and Linux release headless fresh Verdance (2,400 frames, no intro) passed. Loader 14.665 s, worst frame 311 ms. No native Mac or rendered signal check. The patch adds systems/fable/f051/signal_mask.gd and systems/fable/f056/signal_network.gd as new source files. Exclude F001 test helpers from packaging. Next, F053 isolated suite from 689c437c passed 10/10 here, including reproductions of raw order dropping a worker's task or stealing a claim. Preserve local hub and haul checks and require both worker and target in signal before placing a drag order. Reject rather than losing the old task. No F053 gameplay change in this patch.

**Walk167–171 · Direct a worker.** Drag one dot to an in-signal work hex for that robot's job. Zoom in on groups, drag empty ground to pan. Haulers stay automatic. Focus loss cancels. Based on F053 repros, the common crew order now checks the exact route end and existing claims before dropping a job. No change to save data. First unreachable fixture actually had a route, so isolated the destination with water and asserted that the route cannot end there. Final run passed 140/140 across v8bot, crew_v6, sphere_crew, bellford_crew, unattended_base and g11_robots. Temporary Linux OpenGL fixture picked a real drawn single dot and released over a projected hex, 3/3 assertions, cyan drag line and radius visible. This isolated view did not include city scenery. Still check a busy downtown on Mac, overlapping pips and trackpad releases. No undo or group picker in this checkpoint.

**Walk172–173 · Mac abe30da7.** Cumulative ZIP SHA-256 09fb76516f23e669c9bc8da58c57043619ca074d595cdfe2cc12977c5a329e11. Shell, wrong base, rebuilt pack, archive and Linux headless release smoke passed, 2,400 frames, new Verdance, no intro. Ready in 17.018 s, 485 ms longest frame. Native Metal and busy city input remain open. Reviewed F057 from f6665aea separately, 9/9 passed with one warning about two unfreed test children. Verified 1,098 of 2,050 bank hexes sit outside home survey. Garden Row has 13 counted hexes beyond the crew disc and 50 in-disc land hexes outside the survey. Keep existing save denominators until reviewed. Next show the distinction between regional and planet progress, verify each objective counts what its highlights promise, and test the Garden Row route with normal resources. No F057 code in this build.

**Walk174–180 · Verdance bank progress and crew.** HUD and globe bank headings now use the crossing survey, Juno shows in-range section counts, and the globe planet tooltip names the separate base survey. No save or departure denominator changes. Reviewed F036 7c40fbd0 and reproduced short payment against control in the original crew after Continue. Integrated its cut_off predicate and wait rule for stranded home land workers. New test checks cargo preservation, two reachable pickups, and one payment on repair. Linux Godot 4.7.2 headless Walk180 314/314 including older saves, survey, crew, zones, Fabricator and Homeward, Walk178 75/75 including hauling and route goals. These overlap. F036 wider comparison in progress. Check actual card layout and hover in Metal.

**Walk181–182 · Mac 086eaaa9.** Cumulative ZIP SHA-256 aa81e61aa1be59de09e432031d0e5787d76f74e659490b7f82d821195cde32e3. Archive, shell, wrong-base rejection, rebuilt game pack and Linux 4.7.2 headless release run passed, 2,400 frames fresh Verdance skipping intro. Loader 19.55 s, longest frame 464 ms. Native Metal timing and card layout unverified. F036 independent comparison finished. Ran 7c40fbd0 harness using real SphereCrew instead of its test override. Before the guard 3/6 failed, after it 6/6 passed (687 assertions). Separately checked 2ff2016f F031 isolated routing and obstacles, 11/11 and 380 assertions. No F031 code shipped. Next verify real telescope and depot collision shapes during construction and use full-size physical footprints throughout the animation. Validate narrow yard routes with traffic and shore constraints, avoid synchronous replanning spikes. Keep planet counts stable.

**Walk183–184 · Machine collision during construction.** Reproduced F031 telescope obstacle loss on the real observatory and extended it to Depot and WaterNet tank. On a tilted site, the original crew scan at 2%, 5% and 24% rise saw zero obstacle circles on all three machines. Keep each static body at full scale as the model rises, instead of inferring missing height in every obstacle scan. Regression compares count, center and radius to the finished machine at five heights including overshoot. Before, 15 assertions failed. After, 109 tests and 2,602 assertions passed including sphere crews, far yards, depot resume and remote progress. This addresses disappearing colliders only. Tight corner cutting, traffic and path planning still need live checks.

**Walk185–186 · Mac 94988c89.** ZIP SHA-256 9421fcf66dd2453e2eb3339e0ebc625e7335e614553f4aac4f25bf9d29ffe06e. Archive, shell, wrong base rejection, rebuilt pack and Linux Godot 4.7.2 headless release smoke passed. Fresh Verdance, 2400 frames, skipped intro, ready 15.586 s with a 502 ms peak. Mac Metal not run. Replayed 2ff2016f yard_probe with --f031-pairs=12 on this source, using isolated geometry helpers and stock game crew. No missing visible machine footprints across fresh, yard builds, Fabricator and telescope. Probe bypasses gates and drives one bot at a time at 60 steps/s. Current routes arrived on 98/141, 42 clipped, 22 went through an obstacle. Experimental F031 arrived 141/141 without clipping but planning peaked at 107.13 ms. JSON complete, PASS printed and no script errors, launcher returned 1 so treat as diagnostic evidence only. Outstanding unmatched circles per stage 11/2/1/1. Next integrate only with frame budget, shore and bridge checks, invalidation on rebuild and traffic tests. No experimental route planner in 94988c89.

**Walk187–194 · Verdance yard detours.** Adapted F031 2ff2016f geometry with bounded weighted A*, one private worker snapshot at a time per visible crew, ordinary driving while waiting, full-size clearance, dry route validation and stale result checks. Short land trips only (54 m). Crossing, skimming, long drives, unsafe results and far work keep existing routing. Walk194 passed 270/270 tests, 6159 assertions. Adapted F031 probe across four real yard stages, 12 requested pairs per size and stage. Walk190 reached 133/141, rejected the 41.84 m Fabricator route at 1200 expansions. Walk193 with weighted search and cap 2400 reached 141/141 vs baseline 98/141, drive clips 0 vs 42. Main dispatch plus acceptance averaged 0.78 ms and peaked at 2.84 ms here. Report complete, PASS printed, no engine errors, wrapper still exited 1. Diagnostic only. The probe waited for each worker before steering one robot at a time and bypassed purchase gates. Still check in-flight movement with many robots around a busy depot, save during a detour and verify native Mac timing before closing the walkthrough item.

**Walk195 · Mac d7761946.** Cumulative ZIP SHA-256 41ab6b8d805b7ae599ffa65df499d3adf4bb53726d3b11baededf84a911f861e. Verified shell, executable bit, wrong base refusal, rebuilt pack, archive and 2,400 frames of Linux headless Godot 4.7.2 release with fresh Verdance and intro skipped. No engine errors, loader ready in 13.982 s, 276 ms longest frame. Native Metal, crowd behavior and manual walkthrough still open. Next stress the live Bot Bay to depot lane with simultaneous haulers and mid-trip changes, then resume navigation and restoration checks.

**Walk196–199 · Juno bearings and busy yards.** Two short chevrons from Lumi give the initial bearing to an active goal in Command. Exact pins require signal even at maximum zoom. An out-of-range target uses an edge arrow and ground distance. This is a bearing, not street pathfinding. Walk199 passed 187 headless tests with 3216 assertions including offset map origins and a tower upgrade. Walk198 passed 152 tests with 3827 assertions. Four haulers delivered all 12 differently valued loads around a synthetic circular machine after a mid-trip JSON crew reload at 60, 30 and 15 simulated FPS. Minimum clearance 0.573 m, no duplicate payouts. Verify on Mac from the first yard to Garden Row with a panned map, obstacle edges, and real traffic.

**Walk200 · Mac 7c41a7d5.** ZIP SHA-256 0a91f58d87883e568957d80f16a1896f2dfef3e75b1eced9b7b191535559281c. Verified archive integrity, mode, shell, wrong-base rejection and reconstructed pack digest. Linux Godot 4.7.2 release ran 2400 frames of fresh Verdance headless without intro, no engine errors. Loader ready in 15.241 s, longest frame 327 ms during build. Mac Metal and hands-on checks remain open. Next compare a split crew with a bounded sweep for F021 before integrating, so a second marked area never sits unattended for half an hour.

**Walk201–206 · F021 adapted from b5af27b7.** Keep a fixed two-ring sweep beside completed work. With more painted work pending, release up to half the group for normal dispatch. One cleaner alone takes a nearby job before returning to orders. New paint, direct orders and requested count changes override the sweep. In tools/fable/f021/measure.gd the original staggered pair finished the far job at 1948 s. A delayed split took 627 s. Releasing everyone after one local job left the original neighborhood unfinished at 9000 s. Immediate split finished the far job at 547 s and the local area at 3238 s. Four layouts gave 406–547 s for the distant job. The probe counts deliberate departures as stray trips. These are seeded simulations of off-camera cleaners. Walk206 passed 201 tests, 4555 assertions including crew counts across JSON reload, bridge routing, direct calls and yard traffic. Save format unchanged. The temporary sweep is rebuilt by play, only outstanding paint and counts persist. Verify rendered crews on the Mac before signing off.

**Walk207 · Mac 353e86ae.** ZIP SHA-256 daee807150f45ba00e26962c499d6124c76c330b66d0b7b17f377fcc922563e0. Verified shell, executable mode, wrong-base rejection, archive integrity and reconstructed pack hash. Linux headless release, fresh Verdance, skipped intro, 2400 frames, no engine errors. Loader ready in 16.148 s with 326 ms peak. Native Mac test outstanding. Mark two separated pairs of hexes, watch the nearby crew split, adjust the count, then save and continue. Confirm the pending order stays visible and any closed crossing remains respected. Resume Verdance restoration visuals and navigation checks.

**Walk208–210 · Pad recovery.** Bound the Base/Puddles material to each town's local repair texture on attach and reload. The central block drains its puddle meshes and reflected water. The three bolted plates on the starting deck lose rust and gain cyan strips. Six headless suites passed 85 tests and 3487 assertions, including landmark clearing. Rendered the actual pad and a sample pool at a fixed angle in Linux OpenGL compatibility with synthetic repair alpha 0 and 1. The first comparison exposed remaining rust around the steel, corrected in the second render. Inspect in live towns with street lighting, at other base levels, and on Mac before signing off. No changes to the cleanup threshold or saves.

**Walk211 · Mac b0c0e0ce.** ZIP SHA-256 c1acd48e134fe4c501beddff2afe9fcc607276f01dcf5d2efb24752318b6983d. Verified executable, shell, wrong-base rejection, ZIP integrity and reconstructed pack. Fresh Verdance ran 2400 frames without intro on Linux release headless, no errors. Loader ready at 15.163 s. Longest build frame 616 ms. Trace the slow build stage before declaring loading smooth. Mac Metal, intro, nearby streets and live cleanup still require testing.

**Walk212–217 · New Game timing.** Linux headless, fresh Verdance, 60 fps cap, no intro. Temporary timestamps caught outposts, Easter eggs and yard UI sharing one 713 ms frame. Fauna audio was waiting. Outposts now finish before the cached survey is used by the egg planner, the first ruin respects the build budget, and we yield between placement, treasure, HUD and layers. Only one work allowance per process frame, measured from the last yield. The same seed retained all three outpost locations, 12 eggs, 19 props, tin rocket at 100280, first CD at 99759 and 12643 pieces. Source timing samples 22.397 s peak 713 ms with baseline trace, 20.479 s peak 340 ms after staging, 18.722 s peak 266 ms final without trace. Not benchmark averages. Walk217 passed 83 tests including concurrent budget and mid-switch cancellation. Translation references regenerated. Test cold launch and Continue on Metal.

**Walk218 · Mac d7a93ef0.** ZIP SHA-256 cffe41c724efdc82e8c80353bdb436cfdb8670fb656cff637e5cdeeccbdb7481. Verified executable, shell syntax, wrong-base rejection, archive integrity, pack digest and 2400 frames of Linux release headless, no engine errors. Fresh Verdance, skipped intro. Ready in 14.096 s with 210 ms peak vs Walk211 at 15.163 s and 616 ms. Single samples, other peaks varied. Native Metal loading motion, title to intro, sound and Continue remain unverified. Follow up on the landmark compass and walking directions where the Garden Row bearing intersects buildings or water.

**Fable wave two.** F101–160 in docs/FABLE_QUEUE.md are available for isolated work. Prioritize painted order latency, manual release, safe travel, stale routes and Skimmer continuity. No assignments are claimed by this note.

**Walk219–220 · Garden Row.** The long walk HUD and Juno arrows sample Juno’s road approach, including the dry east-bank approach, repaired deck and first wall avoidance step. Exact pins and distance still use the pad. 195 guidance and crew tests passed followed by 68 overlapping tests including a real collision fixture and interrupted walk. Check turns at boost speed and on native Mac. Old saves without the road keep direct bearings. Reviewed F027 and F081 decisions, replaced F111–115 with Skimmer-only work. F066 repeated flight IDs and F068 launch threshold race merit targeted reproduction.

**Walk221 · Mac e263ed9a.** ZIP SHA-256 9895a3a2272b1ce667f4331027496d02926131db1f1ecfa1f7bb4bf3d9faf14e. Verified archive, executable mode, shell syntax, wrong-base rejection and reconstructed game pack. Linux release headless fresh Verdance 2400 frames with no engine errors. Ready in 16.364 s, longest frame 401 ms with a concurrent audit. Native Metal, controller feel, visual playtest and boost turns pending.

**Walk222–224 · Fable review, source ahead of Mac.** Surveyed diffs of 26 remote Fable heads. F066 2ffdc474 exposed mixed JSON floats and integer landing IDs. Canonicalize for both the actual rocket arrival and the district objective, preserving visit order. Walk224 passed 107 across hub plan, tiers, picker, planets gate and the isolated F068 probe from d5d69fba. The probe reproduced a remaining issue in a model using game gate logic. 1309/8726 opens then paving one clean cell drops to 1308/8725 before the 3 s poll. Next protect the earned threshold without skipping the exit beat or crediting a departing scene. Check the goal card and Continue. F066 also found early Gantry walks skip the failed flight. Keep that separate. Walk222 extended search still running at this checkpoint.

**Walk225–226 · F068 integration.** Watch the active survey revision and the start of a footprint batch. Record the first crossing through the normal director, preserving exit beats, the launch cutoff and the save format. Goals retain earned departure credit while the next cleanup goal and map count live ground. Tests cover an actual SiteManager cell exclusion both before and after the first process tick, JSON profile round trip, goal card, next milestone and a departing crew. 175 passed in homeward, planets_gate, missions, hub_plan, remote_progress and one_planet_ending. Still verify with a human playing a near-threshold save. The original F066 extended audit stopped during injected faults when the prior environment ended. Early Gantry entry still needs a story decision.

**Walk227 · Mac 7366fc47.** Cumulative patch from eac1c823. SHA-256 60338e75e9795d0d0932757e2c1fcd4ae6747656007dd06aa98342bf54655dd5. Verified executable mode, updater syntax, wrong pack rejection, ZIP and rebuilt pack digest. Fresh Verdance in Linux release headless with intro skipped, 2400 frames, no engine errors, ready in 14.086 s, longest frame 214 ms. Mac graphics and real play remain open. Next visual pass should identify the destination on the top bearing when space allows and keep its compact fallback around other HUD panels.

**Walk228–230 · Destination names.** Follow mode now names the active walk only on its actual destination. Long names or occupied screen space keep the compact strip. The route reserves the entire expanded rectangle for home, radio and other cues. 98 tests in waypoint trail, guide clarity, projection and overlay keys. 97 in overlapping projection, trail and guide tests including an interruption for delivery. Rendered actual badge code over an isolated Godot yard fixture, on Linux OpenGL with sample names and distances. Native Mac movement, language coverage and a full landmark compass remain open.

**Walk231 · Mac 687ffdaf.** Cumulative patch on eac1c823. SHA-256 0a4d103c4543cf1b49c7b596a077cf47d96714d90dc1a0c0560cbf10234c5034. ZIP, mode, updater syntax, incompatible app refusal and reconstructed pack verified. 2400 Linux release headless frames after a fresh start with intro skipped, no engine errors. Ready in 19.128 s with a concurrent Fable replay, longest frame 452 ms. No native timing claim.

**Walk232–233 · F113 integration.** Reproduced the Skimmer report on Fable 723289fe with all four original probes, then exercised the live fix with a local adaptation of that replay, sphere_crew and worker_load (44 tests). Two boats on five hexes, seed 4471, 44 demotions, 42 promotions. Cargo delivered to bale records improved from 77.38 to 91.41 units compared to 95.58 continuously visible. Keep the remaining 4.2% discrepancy open for the far-mode final crumbs rule. Land regression covers a Scoopie, manual pickups and repeated settlement. This change credits only a positive shortfall and checks capacity before the next pickup. No save or pricing changes. No claim about physical cube rendering or native Mac behavior.

**Walk234 · Mac 1f0f59f3.** SHA-256 fa1ca95d3ab9fbe1404e97ce39c7308119e7bac53ab8c5d552cff77c799409c3. Verified archive, executable, shell syntax, wrong app rejection and expected reconstructed pack. Linux headless release passed 2400 frames with no engine errors, fresh start and intro skipped. Ready in 14.197 s, longest frame 188 ms. Native Mac and the complete in-game route remain open. Follow the next walkthrough in ROADMAP.md.

**Walk235–236 · F113 final pickup.** The final physical piece can finish a distant job before its fractional work catches up. Subtract only uncollected swept scraps from the outstanding balance. The Fable replay and adjacent suites passed 44 tests. Five water hexes, two Skimmers, 99 units available. Always near 95.58, always distant 89.46 → 95.93, switching every three seconds 91.41 → 98.05. Pickup order and timing still differ. The latter produced eight loads instead of seven. Keep native shore handoff checks open. Five crew suites passed 152 tests including the new distant Scoopie fixture with a 10% manual pickup, 3% swept scraps and exactly 87% credited once. No save schema changes.

**Walk237 · Mac 3a3af71e.** SHA-256 c3f9997ef58c8ef9a27c4f4f0da85c7a11e37755478ad74e5c27d76025bd0e91. Archive, mode, syntax, wrong pack rejection and reconstructed game pack verified. 2400 Linux headless frames, fresh intro skipped, no engine errors. Ready in 12.822 s, longest frame 183 ms. Native Mac testing remains open.

**Walk238 · F153 review.** Fable e4062fa8 correctly identified the missed completion between Lumi's last pickup and the zone poll. Saving every pending mark as proposed would replay announcements when loading old dirty orders onto already clean ground. Store only finished pending cells in the optional finished_area list, restricted to restored clean orders. 101 zone, crew and handoff tests passed including a JSON round trip, two reloads before the poll, one after and legacy absence. Verify the actual HUD line in play. Source after Mac 3a3af71e.

**Walk239–242 · Navigator.** Top compass uses local SphereGrid north, 5° ticks, 15° or 30° labels, amber objective and cyan house outside the first yard (24 m). Share the house for matching homebound targets, keep distinct detour headings. Contacts reuse BotBadge colors within 55 m, capped at ten separated visible dots. Tight layouts yield to compact guidance. Rendered the actual control over a staged pad with example bearings, not a live trip. 83 waypoint, guidance and lens tests passed including heading wrap, role filtering and panel clearance. Verify off-scale arrows, bright skies and turns at Wend Bridge in Mac play.

**Walk243 · Mac d88f581e.** Rendered three staged compass layouts (open, both endpoints off scale, narrow coincident targets). SHA-256 04fdffc500a4c1346fb8bfa6718ab106f6fd57790aa50aa044a3bad271df6643. ZIP, updater syntax, executable mode, wrong pack refusal and reconstructed pack verified. Linux headless launch with intro skipped ran 2400 frames without engine errors. Ready in 13.701 s, longest frame 189 ms. Native Mac and live play route pending.

**Walk246–250 · F146 independent replay.** Reproduced the closed-bridge east-bank failure using Claude's ace0c7ae fixture. Only if the regular land route to the Garden Row lane fails before repair, search from the lane back toward Lumi and remember dry next steps. A 32,000-cell trial missed seven of nine sampled east starts. With the limit removed all 15 west and nine east samples reached the lane dry. 56 tests passed including Bellford, waypoints and the local F146 replay with the expectation changed to arrival. The permanent test walks from 9610 on seed 4471. This covers terrain, not streamed building collisions. A long first search can cost frame time on affected old saves. Native timing remains open.

**Walk251–253 · Explore Verdance.** Use --walk-journey=1 --walk-journey-compass on an isolated fresh --orbit --no-intro save for a half turn outside Landing Yard. Three forced GL frames kept Home, Garden Row and a violet pin visible and clear of the objective. Same-role compass dots count nearby crew. Juno3 full-scale headless input preserved orders through pin changes. Usb2 staged the first CD and repaired bridge, used the 74 m drive and confirmed Garden Row was marked for The Fall of LM-1. At the three Night Ferry spots the interaction registry worked and the Codex unlocked each find. Combined suite 159 passed, two retired one-planet story tests pending, 3,033 assertions. Still check unassisted discovery, final CD collection, beetle tosses, native Mac performance and readability.

**Walk254 · Mac candidate 6720c048.** Greenfall-Mac-eac1c823-to-6720c048.zip SHA-256 a7750cf197aed654de333e676ddd82e8909dbde6e0fd87cda9b90d74b94aa016. Checked archive, script syntax, incorrect pack rejection and full reconstruction from the original. Linux headless release pack ran 2,400 frames without logged errors on a fresh Verdance start with intro skipped. Loader reported 13.283 s, longest frame 245 ms in build. Native app signing, Mac frame pacing and a player-led route check are open.

**Walk255–256 · Source after Mac patch.** Addressed the early text coverage failure. 28 new messages per language, 4,774 of 4,774 present in all six catalogs. Steam mock, localization and formatting checks passed 29/29, 505 assertions. The private 6720c048 patch predates these translations and falls back to English for new strings.

**Walk257 · Desktop targets.** Manual Build game runs check packaged full and demo launches on both Windows and Mac. YAML and artifact pairs checked locally. Log parser accepted the Linux release pack log, rejected errors, incomplete loads and mismatched demo tags. Native job execution remains unverified. Real Steam IDs, GodotSteam binaries, Developer ID signing and notarization are still pending.

**Walk258–266 · Garden Row with a side signal.** The event card displaced the compass. It now sits below currency and clear of the compass even at 853 px. Fuzzy part selection, strength and badge height use the globe surface. Juno Command draws the public search diamond inside coverage. The HUD keeps the bank on its own line. Collect prompts and all six translations updated. Regenerated Steam CSV from the achievement catalog. Use --walk-journey=1 --walk-journey-compass --walk-journey-signal with --orbit --fresh --no-intro on an isolated profile. Three forced GL frames with a real signal and Garden Row 1.8 km away showed the goal, flag, home and compass through a half turn. Headless suites passed 178/178 and 362/362 with overlap. Seven failures in last_verdance were reproducible alone. The fixture rewound a 99% return visit to first departure while keeping its earned threshold. Reset that fixture's stored progress alongside the drive. Earned departure and Continue protections still pass. Manual native workflow 49666479451 started on the earlier commit before this test fix. Juno map signal rendering and actual player-led navigation still need review.

**Walk265–267** Mac delta 78e41336 against eac1c823, SHA-256 1ba899e048a716c25bba9e9bb1311296c975e060b61aa616c2a0d3552bf75fbc. Reconstructed pack matched, rejected wrong input, 2,400-frame Linux headless release smoke reached the yard. Focused GUT 362/362 then 42/42. Native Mac and Windows checks remain open.

**Fable wave three** F161–F240 are available in docs/FABLE_QUEUE.md. These are assignments, with no implied completion. Codex owns runtime changes and platform verification.

**Walk268–281** Map near 26 machine views, fresh and legacy Bellford with cargo, and a staged five-world tour passed. The tour uses real Verdance cell counts and simulated later percentages. Separate staged homecoming reached free movement and a saved credits checkpoint. Return cards now name the flight or next five points of cleanup. A state test finishes each planet last in turn. This does not measure human play or prove all terrain reachable. Rendered three Garden Row headings. Personal flag wins label conflicts, otherwise nearest wins. Rare invitations last five seconds with a 25 active minute cooldown. Juno keeps the marker. GUT reruns 203/203 and 132/132 with overlap. Partial cloud downloads defer autosave uploads until retry. Run python3 tools/steam/check_release.py before considering distribution. Currently blocked by soundtrack clearance, placeholder IDs and absent GodotSteam. Verify native and human play separately.

**Walk282–288** Run --walk-planets --walk-planets-all --walk-planets-survey --hop-skip with fresh isolated orbit save. All five landing surveys passed final-cell arithmetic on detached copies. No route or income proof from direct cell writes. The live Verdance goal check passed 92 goal and 92 visible achievement requirements plus sampled inputs. It checks the price message next to the button, avoiding unrelated toasts. Independently reproduced F211 missing scenery, applied selective recreation. Adapted F162 to check compressed save framing including exact 4096-byte multiples missed by the prototype. F167 uses Unicode grapheme matching on entry. Focused tests 80/80, 76174 assertions. No live Steam results.

**Mac ef1284ed** See [campaign release evidence](qa/desktop-campaign.md). Apply to original eac1c823 only. SHA-256 d7ca4ba13e45f3d732b5320c5bdc99a63e9cf0eb5a50e0ff0d77d979d78b6779. Installer syntax, executable bit, wrong-pack rejection, reconstructed pack and 2,400-frame Linux release launch passed. The pending Windows/Mac workflow 49672938650 supersedes the earlier queued candidate. Native, Steam and first-time player checks remain open.

## How to verify a shared fix

For each item, identify the affected family, trace the shared implementation and check for separate paths. Preserve intentional differences. Examples of coverage include

- Follow a town route, a return trip and a side objective in both views. Change targets, interrupt with a discovery and reload.
- Teach the first action for every feature, including optional ones. Check a later unlock, a remapped control and returning after a break.
- Check all worker roles around different obstacles and base layouts. Compare player and automated cleanup on streets, banks and beaches.
- Check repeated UI patterns across menus, HUD sizes and supported inputs. Verify localized prompts, empty states and settings persistence.
- Check the first purchase and later tiers across bases. Compare active play with unattended crew progress.

For each change, record the original case, other cases checked, results and untested paths. Keep partial work open. A single screenshot or passing unit test covers only what it demonstrates.

## Prompt for any AI

> Read the [Mac walkthrough checklist](ROADMAP.md#mac-playthrough-notes--december-13) first.
> Continue Greenfall on codex/planet-one. Read AGENTS.md, docs/TASKS.md,
> docs/HANDOFF.md and docs/LUCAS_PLAN.md. Check the live branch and local changes
> first. Preserve saves, downloads and other contributors' work. Focus on Verdance.
> Start with the Garden Row route above. Reproduce it in Godot 4.7.2
> with an isolated profile, make a focused fix and retest the actual player route.
> Record what you saw, distinguish scripted evidence from a human playtest, and
> commit verified work. Keep the first flight, immediate return and earning crews
> working. No merges, force pushes, public releases or contact with others without
> new authorization.

## Before touching the checkout

- Clean machine with room for game assets, imports and exports (allow several GB).
  Install standard Godot 4.7.2 and matching export templates. Use a private checkout.
  The GUT test addon is included. A folder name other than Greenfall is fine.
- Existing cloud workspace on Dec 13 had **under 15 MiB free**. Check `df -h . /dev/shm`.
  Keep all downloads and saves. Some ZIPs are links into shared memory. Copy them
  before losing this environment. Temporary imports for mobile were removed.
  Starting the editor or exporting here would regenerate hundreds of MB.
  Use a larger machine for a new desktop build.
- In this exact old checkout `origin/int/merge-all` is a stale upstream. Local
  history used separate GitHub snapshots to avoid exposing a private email.
  Local `2f39605b` and GitHub `44d7c690` have the same tree
  `dec15105849dba7df94add3b649d8c0a5416797b`. Compare trees, not commit IDs.
  Start new work from the live GitHub branch in a clean directory. Never reset
  someone else's checkout. Use a GitHub-approved author address for future pushes.
- Prior helper findings and assignments live on [issue 98](https://github.com/LukeBesel/Greenfall/issues/98).
  The last visible reply at this check was 12:32 UTC, based on older code.
  Check again for new work before delegating. No live helper is needed to resume.
  Treat old reports as leads and reproduce on the current branch.

```bash
git clone --single-branch --branch codex/planet-one https://github.com/LukeBesel/Greenfall.git
cd Greenfall
git status -sb
git ls-remote origin refs/heads/codex/planet-one
git rev-parse HEAD HEAD^{tree}
godot --version
godot --headless --path . --import
godot --path . -- --no-steam --save-dir=playtest13
```

## Fastest way to resume the campaign

In the private kit open **START HERE.md**. It has two launch commands
and seven scripted saves. `tower573` starts just before the Cradle timing
regression. `tank578` starts after the fix, with all ten towns awake,
74 workers and 2,940 of 8,586 eligible blocks (34.2%). The next survey
target is 35%. Use a copy in an isolated profile. Do not load these into
a player's normal save folder. A new checkout can also start from scratch.

## Do these next

**Start with Lucas’s [December 13 Mac playthrough](ROADMAP.md#mac-playthrough-notes--december-13).**
These open items capture player observations and proposed changes. Use them when earlier plans conflict.
After the Garden Row check, reproduce the startup stalls, stuck movement and camera jumps.
Then walk the first Scoopie through Juno training, gear hunting, Bot Bay expansion and the
West Bank before the bridge. Check that the East Bank leads forward without a repeat trip.

For Juno’s Command view, start in `robots/sphere/sphere_command.gd` and
`planet/sphere/sphere_cam.gd`. Test on a Mac trackpad. The player wants to see the
whole area in range at once, spot unfinished hexes and move bots without accidental orders.
Zoom controls framing, signal upgrades reveal more territory and selection upgrades
change how many hexes a click assigns. Check all three separately.

1. **Run on a Mac.** Lucas uses macOS. Follow [PLAYTEST](PLAYTEST.md). Check Finder launch,
   Metal, text at 1280 × 720 and Retina, trackpad look and click, Return, fullscreen,
   saving, reopening and Continue. Check both the original and the separate updated
   copy. If exporting, give Lucas one new universal app ZIP from the current branch.
   Run `python3 tools/check_mac_playtest.py FILE.zip` then test it on actual Mac
   hardware. Keep older downloads. The rolling updater can install older code.
2. **Measure a fresh player at 1×.** Follow [opening checks](qa/verdance_opening.md)
   and [pacing sheet](PACING.md). Record first paid bale, first hire, first crew sale,
   failed climb, first automatic order, longest wait for a useful purchase, six main
   repairs and Mk V. The desired 15% exit takes **3½–5 hours of active human play**.
   Perfect scripted timing reached it much faster. Get real evidence before changing
   the economy. Keep the manual press satisfying and the next affordable action clear.
3. **Make the repairs visible.** Recheck the 720p report on issue 98 about tall
   landmarks leaving the frame during the wake. Use the normal gameplay camera.
   Compare the approach, E prompt, lamps and moving parts over the next 2.6 s.
   Look in `planet/sites/hub_purpose.gd`, `planet/sites/hub_landmark_node.gd`
   and `planet/sphere/sphere_cam.gd`. Preserve player look input and reduced motion.
   Check [street recovery](qa/block_repairs.md) and [car views](VISUAL_AUDIT.md)
   during normal travel. Staged close-ups alone cannot prove a repair reads in play.
4. **Finish the return route.** Use the [survey notes](qa/verdance_reach.md)
   from the last side town through 35%, the tool limit, 80%, 95%, 99% and the final
   block. Verify the Deep Drill prompt, idle crew transfers, a visible celebration,
   restored streets, buildings, wildlife, save and reload. Check that the
   signal from home stays distinct from the eventual homecoming. Latest dispatch
   changes have not been tested through a fresh 100% run.

Keep the intended warm sunlit waterfront, legible waste piles and working bases.
One clear HUD instruction at a time. The guide is Juno (some internal IDs say
Glim), the player is Lumi, and WREN is the signal from home. No weekly challenge.
Hold new worlds, weather and bot design passes until Verdance plays well.
The remaining story, customization, music and visual references are in
[LUCAS_PLAN](LUCAS_PLAN.md). The plan checker measures links, not completion.

## Private downloads

These are shared separately from GitHub. The full game can always be built
from source with the matching templates. Use `export_presets.cfg` presets
`macOS`, `Windows Desktop` and `Linux`. Keep exports outside the source tree.

| File | Contents |
|---|---|
| Greenfall-Mac-eac1c823.zip | Standalone universal app for Apple silicon and Intel, ad hoc signed |
| Greenfall-Mac-eac1c823-to-44d7c690.zip | Latest cumulative walkthrough update. Choose the original app, even after installing earlier patches |
| Greenfall-Mac-eac1c823-to-87d63ab9.zip | Optional update for that exact original, includes the flight fix. Supersedes the 2de891e2 update |
| Greenfall-491b38d6.zip | Earlier Windows and Linux playtest with a shared PCK. Re-export for the latest gameplay |
| Greenfall-Continue-87d63ab9.zip | Optional private AI handoff with scripted profiles and evidence. Start with START HERE.md |

The original app stays in place. The update uses a local copy and macOS
codesign. Build from the original even if an earlier update is installed.
Do not replace the signed pack inside someone's installed app.

## What is in this checkpoint

- [Gameplay evidence](qa/verdance_reach.md#following-one-priority-order-to-the-survey).
  The earned keyboard chain built both Fabricator arm upgrades and protected the
  1,200,000 cubes and 300 Parts for Mk V. It reached 15% at 116.8 game minutes
  and returned at 117.3 with 43 workers, including 27 automatic hires.
  Test first hire, prepaid builds, pauses, protected funds and Build next in
  `robots/fabricator/bot_fabricator.gd`, `robots/sphere/sphere_crew.gd`,
  `ui/bench_bots.gd` and `ui/bench_lists.gd`.
- [Driver dispatch](qa/verdance_reach.md#when-a-driver-has-already-claimed-the-last-bale).
  A saved order can now wait one crew step for restored claims. A spare driver can
  take real work elsewhere when a quieter yard has all pickups covered. On a
  4× keyboard replay, Gizmo-52 carried 12 at Lake Light, retained them across
  Continue and delivered all 12 at Fairground. The ledger gained 323,437.57
  cubes. Crane Court made its first sale within 30 game seconds. At 134.9 minutes
  the Tower Crane cost 9.8M cubes and 320 Parts. The next card immediately offered
  Tank Hill. This also tests the fix in `story/objectives.gd` for briefly pointing
  to the tenth manual sale instead of the flight.
- **Tank Hill timing.** On the approach from Crane Court, crew progress crossed
  the Verdance Bloom threshold while the shuttle was airborne. The Cradle film
  took the camera. In `systems/bloom.gd`, the film now waits for landing and
  the arrival title. Wave payouts continue and the delayed notices combine.
  The same 4× replay confirmed the ground save, then the Cradle transmission,
  player control and the first block marker. The marker check runs only once
  the player can see it. See `tests/test_bloom.gd`, `tools/walk_opening_drive.gd`
  and `tools/walk_opening_garden.gd`. All 54 related tests passed.
  The run reached 140.8 game minutes. Tank Hill made its first sale in
  30 game seconds and 12 sales before the repair. The Hill Tank cost
  39,000,000 cubes and 440 Parts. All 34 presses on this leg were perfect.
  The guide audit had zero faults.
- [Vehicle work](VISUAL_AUDIT.md) in `planet/street_vehicles.gd` and
  `art/shaders/parked_vehicles.gdshader` removes the blotchy rust, restores
  round wheels, shades glass and seats, and gives vans fitted cargo doors.
- Latest targeted Godot runs passed **191** crew, Fabricator and launch tests,
  **97** story and hub tests and **29** town tests under software OpenGL.
  The preceding 2de891e2 game data passed a fresh scripted start to the first Scoopie
  (6.3 game minutes, 22 perfect presses) and a separate earned departure
  checkpoint through immediate return (38 workers, 1,338 of 8,727 eligible blocks).
  These were 4× runs on the Linux release engine. Neither is a native Mac test.
  Translation checks passed for 4,717 entries in each of six languages.
  The entire suite did not run again after the last fixes.

## Check the private downloads

Run `shasum -a 256 FILE.zip` on a Mac (or `sha256sum FILE.zip` on Linux).
These files are separate from the source checkout.

```text
1cdf88d155aa3582950007f6af33ea50107217542414cbb40d573120221a7438  Greenfall-Mac-eac1c823.zip
e51266f0132af34426a227bb273d719ac2099ea0ca8ac7dc95c7a82c80786d09  Greenfall-Mac-eac1c823-to-44d7c690.zip
ce015149aabf8ca883ced405cdb19550dddf9312fd7790fe95d010752c4b5131  Greenfall-Mac-eac1c823-to-87d63ab9.zip
290bf2f0c968568c79b79e62da55a4fc4c21e54c0b08ac46524e33ff57f7e776  Greenfall-491b38d6.zip
```

The earlier 87d63ab9 pack repeated the 4× round trip from the earned
flight335 checkpoint in the Linux release runtime. All 38 workers kept
their names, slots, models, jobs, tiers and homes. The map and save both
showed 1,338 of 8,727 eligible blocks. The guide audit found zero faults.
The Mac app itself still needs a native hardware test.

The update's shell routine rejected an invalid source pack and reconstructed
the expected SHA-256 from the original. The resulting Greenfall.pck digest
is `856be629d50be59c1fda3a867ce30ff6b6c4d6f13425f71c936cd281c391e84a`.

## Reproduce

Run these from the project root on an imported checkout. Use separate
profiles and one engine at a time on a small machine. On Linux set
`XDG_DATA_HOME` to a fresh temporary directory. Keep player saves separate.

```bash
export XDG_DATA_HOME="$(mktemp -d)"
python3 tools/check_lucas_plan.py
python3 tools/extract_strings.py --check
python3 tools/l10n_merge_draft.py --check de es fr ja pt_BR zh_CN
godot --headless --path . --fixed-fps 30 --audio-driver Dummy --resolution 1440x900 -- \
  --orbit --fresh --intro --no-steam --save-dir=opening13 --walk-opening \
  --walk-opening-full --walk-opening-keys --walk-opening-rhythm \
  --walk-opening-reaction-ms=520 --walk-opening-direct --time-scale=4 --clarity-log --clarity-strict
```

Check for `[walk-opening] PASS` and script errors. For broader coverage run
`bash tools/check_planet_one.sh` and consult [AGENTS](../AGENTS.md) for rendered
tests. The optional private file `Greenfall-Continue-87d63ab9.zip` contains
isolated scripted profiles and instructions. No real player save is needed.
For a source-only restart, reproduce the route using
[the pacing sheet](PACING.md) and [the route walkthrough](qa/verdance_reach.md).
Update [ROADMAP](ROADMAP.md) and this handoff after verifying the next milestone.
