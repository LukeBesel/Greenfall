# Greenfall · current work

**December 15 handoff from Claude:** [CLAUDE_HANDOFF_2026-12-15.md](CLAUDE_HANDOFF_2026-12-15.md) lists what each Claude PR did, Lucas's December 15 decisions (15% gate, smoky glass + cyan, incinerate not sell, WREN silent until the tower, keep 13 artists) and what is still open.

## Current plan

**Verdance only, December 13.** Hold new planets, character designs and weather. Keep the existing flight available. Use the return trip to verify that Verdance retains the work the player did here. Compare the moving player view with Lucas’s warm waterfront references. The ground, street clutter, clean strip, regrowth, direction and next interaction should read in a single glance. Every improvement needs to change what happens when the player next picks up, delivers, builds or visits.

Use [the full plan and 189 checks](LUCAS_PLAN.md) first. **Verdance opens at 15% after about 3½–5 hours of active play.** Keep six meaningful bases and the failed climb. Give players a useful choice after two bales, a first Scoopie around 25 minutes, a clear next job, visible results from each sale and stronger crews as the worlds grow. Keep a record of which choices, rewards and directions helped first-time players so future worlds can build on them. The latest directions replace older target numbers.

**The first round trip.** Check the [measured departure and immediate return](PACING.md#through-stack-works-and-back) at normal speed. Can the player tell a paid assembly from a waiting request, read the upgrade cost, predict which worker arrives next and find the same crew after landing? Time the survey separately from buying the drive.

**From Garden Row to Fairground.** Repeat the [first climb and Fabricator trip](PACING.md#from-the-lift-coil-to-the-big-wheel) with a new player. Watch which destination they choose, whether they hear the warning and whether the first partial block reads as progress. Approach the Gantry outpost carrying a bale. Check the cube and gear quote before the sign takes focus. After Continue, have the player find the new worker and explain what savings are protected. Compare the [Garden Row windows](VISUAL_AUDIT.md#december-13--garden-row-windows) on the return flight.

**Crew savings.** Watch a new player go from the [compact hire price](qa/verdance_opening.md#saving-for-the-next-hire) to the first automatic sale. Ask how much is missing and where it comes from. At the Fabricator, check that they distinguish the cost of a robot from the amount protected for the drive. On the road back to Garden Row, check the route after returning home for supplies while the Windpump or first launch pad is still pending.

**Town edges.** On [Garden Row](VISUAL_AUDIT.md#december-13--garden-row-on-the-slope), approach the red brick houses from uphill and downhill with a full stack. Look for bare ground floors, concrete showing through doors and inaccessible junk, then repeat after the local crew clears the block. Revisit the [new park at Stack Works](VISUAL_AUDIT.md#december-13--restoring-the-corner-at-stack-works) after the crew finishes the bend. Follow both paths with a loaded stack and look for wildlife. Watch the far road at sunrise as well as the crosswalk close to Lumi.

**The first crossing.** Compare the [two Workshop loadouts](PACING.md#paying-for-a-bigger-scoop-before-the-bridge) with a first-time player. Watch the first east bank block and count presses. Check that the player can see how many bales a driver is carrying and what another fork upgrade would change. While saving for the Workshop, open Goals at 15 and 16 west bank blocks. Check whether the repair preview helps players decide where to clear next and whether the Workshop price remains clear. Reload a half-cleared block and look for the same [remaining glass](VISUAL_AUDIT.md#december-13--net-float-at-stack-works) in place.

**First paid crew.** Follow the [opening checks](qa/verdance_opening.md#seeing-the-first-delivery-while-working) from the first Scoopie to the Workshop. Check that players can tell a bale bonus from a sale, find the last Part for the driver and see which strip their cleaner swept. Time the same trip with a person using the controller. On Garden Row, compare the price on the card with the worker initially selected when the crew has already grown at home.

**One extra robot.** Open [Build next](qa/verdance_reach.md#one-robot-ahead-of-the-mix) in the Verdance Bot Bay after building the Fabricator. Compare the [predicted yard](qa/verdance_reach.md#checking-the-destination-before-payment) with the delivered worker after the crew takes a waiting bale. Check whether a player who needs a driver can send one to the front of the line without changing the automatic mix. Ask how much will come out of savings, when payment happens and which yard got the worker. Check whether the player finds the [live delivery report](qa/verdance_reach.md#tracking-a-delivery) and can tell a working driver from one waiting for a bale. The [Stack Works run](qa/verdance_reach.md#following-one-paid-order-from-stack-works) paid for a driver from earnings. Continue completed the paid order without a second charge. The controls and spending rules still need a first-time playthrough.

**The last survey before launch.** Watch Lumi mid-block while a remote crew earns 10% or 13%. The [survey tests](../tests/test_last_verdance.gd) keep the unfinished outline through the payout, release it for a delivery, an upgrade or a finished block and hand over to the drive at 15%. Check how easily a player finds the next piece while Juno speaks. A matching paid survey keeps the blue cube and gear on the green DONE card, with a normal message if the card is hidden. The [replay](PACING.md#checking-survey-handoffs-and-the-return) verifies the flight and immediate return. Check the payment in a first-time session when a driver sells at the same time. The [return test](../tests/test_story_arc.gd) covers an earlier 90% credit with the last tool newly earned. One block left reads 99%. A complete off-world survey asks for a return to Landing Yard. The letter still waits for the live survey.

**After the tenth yard.** [Crew shuttle](qa/verdance_reach.md#crew-shuttle-at-the-fabricator) is an optional alternative to hiring. The first transfer, saved timer and two further assignments passed in a 4× controller replay. Check that the player understands when new orders will spend again. The [matched 1× routes](PACING.md#matched-progress-after-the-sixth-repair) reached 15% at 104.2 and 125.4 scripted minutes and returned with all six bases. First-time pacing is still open.

**Gantry automation and earnings.** The [first matched 1× runs](PACING.md#first-comparison-at-normal-speed) reached the mast at 64.9 and 65.0 game minutes. The builder delivered one extra cleaner. The [Fairground continuation](PACING.md#continue-from-the-mast-to-fairground) reached the Big Wheel with 14 more blocks clear on the builder save. At [Stack Works](PACING.md#fairground-to-stack-works-at-normal-speed) the 1× builder run finished 36 game seconds later with 74 more blocks cleared. The [1× round trip](PACING.md#first-normal-speed-flight-with-both-builder-upgrades) preserved all 24 automatic workers. The builder waited for protected funds once, for 122.7 game seconds. Use the [paid builder route](PACING.md#optional-bot-fabricator-at-gantry-works). Check whether the crew funds its next hire, the reserve is easy to understand, and the blue cubes and gold Parts can be read at 720p while collecting, selling and shopping. Check whether players notice where a worker went. [Late deliveries](qa/crew_scaling.md#what-the-check-covers) now favor yards with reachable work for that robot.

The December 12 [Fabricator and wallet pass](VISUAL_AUDIT.md) cleared 2,119 tests in 196 suites. The [controller audit](../tools/audit_fabricator.gd) covers the full roster in all seven languages at three interface scales. The 4× earned run through Stack Works had ten automatic hires. [The following runs](PACING.md#optional-builder-upgrades-and-the-first-town-back) covered the builder upgrades and the first optional town after returning to Verdance. [The four side towns](PACING.md#finish-the-four-side-towns) are now verified on a linked series of accelerated controller saves. The final wake leaves Verdance 33.63% clean with ten active towns. Check those decisions with a first-time player. Time the stretch from funding the drive to 15%, then watch whether the player finds the optional crew and the next rocket destination unaided.

1. Check the first trip from the inland landing to the river and both banks, the built rocket at Garden Row, its diversion and WREN's recovery plan. Preserve earlier saves.
2. Connect the updated threshold to milestone rewards, map, story, drive and old profiles. Check that launch suggestions leave enough money and Parts for Mk V.
3. Give the earned first flight and the later 100% restoration separate celebrations. Test normal, skipped and interrupted trips, immediate return and crew activity during the trip.
4. Test feedback and pacing at normal speed as well as in simulations. Watch for a stall after buying upgrades or building another crew.
5. [Claude queue #98](https://github.com/LukeBesel/Greenfall/issues/98) follows [#97](https://github.com/LukeBesel/Greenfall/issues/97). Check the independent branches before integration. The queue has hourly reviews until December 13 at 2 PM Central.

Juno is the name Lucas chose for Lumi’s companion. Follow the [latest Juno, music and salvage directions](LUCAS_PLAN.md#juno-and-the-waterfront--latest-direction). Preserve existing save IDs.

## December 15 story pass (branches game/todo-story, merged as PR 130, and game/story-port, PR 143)

Done: GF-031–035, 041, 044 and 152 (signed off in LUCAS_PLAN's verification log). Lucas's calls on 15 Dec: the trash is incinerated for cubes, never sold; WREN is silent on every planet until that planet's own signal tower and then says what he held back. PR 143 also brings the held story PRs 47, 48, 63, 64 and 67 (296 rewrites, WREN's line per base in story/place_lines.gd, ten Settler notes); all 4,773 strings are translated in six languages.

Not done:
- GF-040: Space / pad A pauses the opening, the Verdance ending, the ark finale, the TV broadcast and the Bloom Core films, but only the opening can be rewatched. The Bloom Core films are the cheapest to add next (one Codex button).
- Garden Row's wake shows three toasts and two cards in 6 s (docs/qa/STORY_PLAY_ORDER.md).
- Watch the held arrival lines in a real Verdance-to-Ochre flight (`--walk-planets`).
- Older pt_BR and ja lines still treat WREN as female.
- The incinerator itself (issue #125): the scale and bin still look like before; only the words changed.

## December 15 sound pass (branch game/todo-sound)

Signed off GF-036, 037, 107-112, 115, 123, 125 and 127 in LUCAS_PLAN.md with their evidence. Changes: a WREN line pool said in full stays quiet (no restart), Juno's upgrade button and four refusals used sound names that do not exist and were silent (`tests/test_sound_names.gd` now guards every `Audio.play` name), sprout pops by Lumi are at most one per 8 s (35 to 7 a minute on green ground), and every CD message carries the artist's first bio sentence. Measured, not heard.

Still open: GF-114 (13 artists, the brief says about 6-8; trimming the cast is Lucas's call), GF-140 (bird flapping glitch is visual and needs a rendered look). `--walk-treasures` fails on the base commit too: the treasure pickup line now points at the Codex instead of Pause > Keepsakes, and the CD-kept reload check loses the outlined hex.

Second pass (PR 142, branch game/todo-sound-2), from the PR 80 sound brief: interface and reward sounds count their repeat gap in real seconds, so pause-menu clicks, focus ticks and refusal buzzes after the first are no longer dropped while the game is paused; WREN and Juno get one radio chirp per exchange (a line within 12 s of their last gets none); held-key focus ticks are at least 0.12 s apart. `--walk-treasures` passes on this base (the walk expects the Codex line). The rest of the PR 80 brief (surface contacts, planet beds, crew tool sounds) needs new recordings.

## December 13 checks

Godot 4.7.2 passed 361 tests with 8,223 assertions in 15 focused suites. The headless runs used fresh data directories. The visual checks used separate copies of earned saves.

- Follow one requested [driver](qa/verdance_reach.md#following-one-paid-order-from-stack-works) from Stack Works. The 1× controller walk reached 15% at 104.4 game minutes and came straight back with all six bases and 39 robots. Check whether a new player can find that driver in Robot Command after the last three deliveries have changed.
- At 4.76% on the sixth repair, the card now shows four completed points, most of the fifth and a 10% target. Check whether people notice the other crews advancing that bar. The [Bot Bay hint](../story/launch_jobs.gd) reports the number of workers on the planet that a model purchase improves. Compare its before and after values with the Bay.
- Check [Signal Tower prices and level grants](VISUAL_AUDIT.md#december-13--signal-tower-and-level-rewards) on the bright approach. Look for readable prices with remapped controls. After speech, look for a single reward strip with the net Parts payment.
- Cross a restored street and compare the light on the [paint and curbs](qa/block_repairs.md#visual-checks) with the neighboring worn block. Inspect the corner stones and check that neither the robot nor a pickup catches on them.

## December 12 checks

The [research queue](PACING.md#checking-a-research-refund) now previews exact blue cube refunds and dependent cancellations. The three affected names fit before scrolling at 720p in all seven shipped languages at 100%, 125% and 150% scale. [Continue after clearing all streets](qa/verdance_reach.md#replaying-the-final-street) showed the idle shuttle, intact reserves, continued earnings and the Deep Drill destination. All 206 tests in nine related suites passed. The refund check staged a paid queue. The final survey came from the automated ten-town route. Human pacing remains open.

- [Two-bank priority](qa/verdance_reach.md#a-live-ten-town-survey-from-the-hill-tank). Check the first automatic assignment after all ten Verdance towns wake. The bridge fixture covers an explicit order, a paid delivery and the return to an uncounted outer street. Compare the live result from 5,856 of 8,584 with the earlier crew at 6,319 blocks. That profile had 795 counted blocks left at home.

- [Builder demand](../tests/test_crew_employment.gd). Leave only a reachable bale. The default mix should order a Haul Bug. Claim that bale and check the line holds the next payment. Change yards or reopen work and check the line resumes with the original mix. The [720p audit](../tools/audit_fabricator.gd) passed 3,706 layout and controller checks across seven languages and three scales, including the switch from saving to waiting for work.
- Look back at Verdance through both telescope views after the Deep Drill gate. Check land cleared, restoration earned and which tool to get next. The [focused tests](../tests/test_remote_progress.gd) use 80% and 68% for the two readings.
- Open a paid order, pause the line and hire the last worker manually. The wallet should give both currencies back immediately, once, without raising lifetime earnings. Reload and verify no second payment. The eight focused suites passed 228 tests including paused and legacy orders, the telescope roster and ten-yard progress.

- Open Build speed as the 98th robot arrives. The Bay should retire the price and show the full line. A local hire in an open slot should still work. The [720p audit](../tools/audit_fabricator.gd) passed 3,622 checks across 21 layouts including the full line. The [purchase tests](../tests/test_bot_fabricator.gd) also cover a stale button at 98 and 99 workers.
- [Ten awake towns](qa/verdance_reach.md#a-live-ten-town-survey-from-the-hill-tank). The 35% save has 54 workers. Check the first rocket pickup after Fairground clears. The closest useful pickup should stay near Home without displacing the next mission or changing the destination order Juno uses.

- Watch a Haul Bug pay directly at the depot. One visible receipt should send blue cubes to the wallet. While [saving for the drive](PACING.md#paying-for-faster-arms), check that the Bay identifies why it is waiting and automatically resumes as sales come in. Try reduced motion too.
- At 120 seconds away, check the return payment across a save and the final ascent. At a completed yard, follow Juno to the next rocket stop. With only uncounted islands left off Bellford, take an idle cleaner along to a working yard.

- At the first Bot Bay, check that the **180 cubes and 35 Parts** price reads separately from the **+150 cubes and +40 Parts** starter kit. Upgrade Juno’s Lantern and compare both wallet balances and the next two coloured tokens at 720p with large type.
- At Fairground, leave a staffed yard selling a queue of bales. Check the Bot Bay’s motor or fork recommendation while saving. A selected mission, a claimed pile or the final tenth of a bill should keep the focus on the current task.
- At 13% with Mk V funded, look for a local keepsake under a counted block. Check Juno’s clue, the pickup prompt and the option to ignore it. Pick an unrelated block instead and verify that the survey still advances. A skipped find may return on Continue.
- [Signal Heights receipt](progress/signal_heights_order.png). The automatic order shares the Parts row. If the Bay is open, the receipt waits until the wallet returns. Check that simultaneous Parts gains follow the receipt and that no flight banner competes with the base upgrade. The focused Godot run passed 570 tests in 23 suites. The 720p guide test covers the press cue during radio with music, waypoint avoidance, and priority for stations and digging.

- [Bus Depot after the first flight](progress/bus_depot_return.png). Check a new yard after clearing one block. The percentage in the corner should match the local rocket list and map. The dock shows the hex under Lumi. After the paid survey the invitation and map should agree on an available town. After all ten bases wake, follow the next five percentage points up to the current tool limit. Confirm the pilot can leave at any time and still earn the personal sales reward. At 90% with only the Drill and Pump, the route should go through Rime before asking for Anvil’s Heat Core.

- December 12 morning. Keep Planet 1 first. The [bench and Bay checks](QA_VERDANCE.md) now include a real E press beside 18 stations on three bases. In the new `--walk-opening-full --walk-opening-crew --walk-opening-assist` controller run, Lumi took 357 pieces while the first Scoopie pressed three bales. The next hire cost 203 cubes and 36 Parts and succeeded at 7.8 game minutes. Confirm the Haul Bug, independent delivery and later flight in that same route. Scripted play does not settle the human duration.
- [The first press](qa/press_choice.md#radio-handoff) now has a staged 720p check during Juno’s call. The interaction line stays with the station or Dig until free. The Perfect key then gets its visible second. The third-sale bonus survives Continue. Check that a new player recognizes the key during a moving scoop.
- A new [Mk V landing check](qa/first_orbit.md) covers changing movement or zoom as the pod touches down. Check the travel screen separately from the in-world ship, which carries the fittings. For road texture, compare a partly clean crossing under the same sun with one and two overlapping asphalt strips. Treat the geometry as a hypothesis until a rendered comparison confirms it.
- A [normal-speed run](PACING.md#normal-speed-input-walk--december-1112-central) with fast scripted controls, resumed from earned checkpoints, reached 1,309 of 8,726 clean blocks in 134.0 game minutes. It paid 1,200,000 cubes and 300 Parts, flew to Ochre and returned at 1,318 clean blocks. Human pace and satisfaction in the final hour still need a playtest.
- In a separate fresh walk, buying Chest Size with the first 35 cubes cut the number of loose unloads before the Baler from 21 to nine. The [press checks](qa/press_choice.md) recorded 16/16 answered cues on controller, 16/17 on windowed mouse and 21/21 on headless mouse. The missed offer had just 167 ms remaining. After the lead-time correction the windowed mouse replay answered 19/19. Check the 400 ms lead with a first-time player.
- At a tool limit, count fully cleaned ground and restored land separately. In the first returning profile, all 8,726 blocks could be clear while restoration stayed at 68%. The [restoration checks](qa/verdance_renewal.md) cover the next tool on both maps and the Codex. A staged return with the tools and last block verified that the title, leaf and WREN line survive a quit and Continue without replaying the rewards.
- The [boost walk](PACING.md) used the normal controls on the 1.85 km trip to Garden Row. Holding boost on the open road cut 352 seconds to 108.4 seconds. Follow Juno from the last block to the start of that road on both banks.
- [Crew orders](qa/crew_orders.md) followed one paid worker to the selected block, saved and resumed. A local rocket can also take one available worker from a cleared yard. Check the normal flight, skip, Continue and a new job in the receiving yard.
- Snapshot `3dde28f8` passed 1,895 tests in 187 suites with 115,577 assertions. Its [first sweep](qa/verdance_opening.md#junos-first-sweep) exposed another press timing edge, a controller conflict on the way to the Bay and a collision problem during a drop. Repeat those in the live player view after the new focused tests.
- Check short hitches on mature saves both at the first growth update and while playing. A paid simulation can leave thousands of blocks awaiting their first growth tick. Time the same world after a normal save with the growth records caught up.

## Earlier evidence · December 11 evening

The priority is a beautiful, working first campaign through the first return trip. Weather and optional work on later planets can wait. The playtest commands below use a dedicated fresh slot. For example, run `godot --headless --path . -- --orbit --no-intro --fresh --save-dir=qa_return --walk-planets`. Use a separate name for each walk.

- **River and bases.** The v5 `--walk-bellford` route crossed the Wend and returned after the repair. The v5 `--walk-journey` route reached Garden Row by walking, handled leaving its working area and returning, built the rocket, continued the save and flew back. `--walk-stations=9,7 --station-diversion --time-scale=4` checked the two real Bot Bays and six workers. The walks stage land, machine prices or site progress when testing later steps.
- **Departure and return.** `--walk-planets` staged the station rewards, drive price, crew and cleaned land. It used the actual planet counter with no Verdance HUD override. The rocket held at 14%. It opened at 1,330/8,864. The map sold the Mk V and launched to Ochre. The moment Lumi could move on Ochre, Verdance was available with zero local work. After playing there, one report paid 40 cubes. On return and Continue the bridge, six stations, three robots and 1,331 clean cells persisted. The same pad could launch to Ochre again.
- **Still to prove.** The walkthroughs exercise input, navigation, travel and storage. Only a player-length run can settle how long the route takes and whether the late work is satisfying. Check the price of heavy lifting and the last interval before launch against active play.

### Paid playthrough and recent checks

- [The six-yard route](PACING.md#earned-departure-checks) reached 1,311 of 8,726 eligible blocks after 147.6 Verdance minutes. At 148.1 it spent 1,200,000 cubes and 300 Parts for the Mk V. Both flight sequences ran to completion. The first available launch back from Ochre returned to the six working bases and all 16 workers. These are automated controls across earned checkpoints. A human timing study is still outstanding.
- In the 1× run the first east crossing hit a railing. After the route correction the walker used the repair console at 26.3 minutes, cleared the east bank at 38.4, the west bank at 48.4 and collected the first automated Garden Row sale at 56.6. The bigger scoop and chest in a 4× comparison saved about 90 game seconds across the approach and east bank. Target order also changed, so this does not isolate speed.
- The optional early hauler sold within 20.7 game seconds of being hired, before the ten-block assignment ended. The board test from an earned Stack Works save installed the 8,000-cube, 150-Part board, completed a seven-block job and saved one payout with the full flight budget left. The radio temporarily took the space of the request line. The next job reappeared when the radio cleared.
- Aggregate run 10 passed 1,308 tests in 140 suites with 99,156 assertions. Focused checks after that covered unobstructed routes, costs, the river meter, survey pinning, an early load on the far side of the Wend, the later-world bench and the first delivery. Rerun the aggregate after integrating the latest changes.

### Earlier evening checks

The merged local pass ran 121 GUT suites in `tools/check_planet_one.sh` with 1,122/1,122 tests and 38,398 assertions. The invalid-editor case deliberately logged a warning. Five focused suites for scene overlays, designs, placement, planetary salvage and curiosities passed 38 tests. The [starter audit](qa/claude/q15.md) repeated both 50 m and 65 m after the placement change. The full earned walk to the Windpump is in [Pacing](PACING.md).

- Reproduce the first crew with `godot --headless --path . -- --fresh --orbit --no-intro --time-scale=4 --save-dir=qa_first_crew --walk-opening --walk-opening-full --walk-opening-crew`. Continue with the same flags, replacing `--walk-opening-crew` with `--walk-opening-garden` and omitting `--fresh`. Keep the slot isolated.
- Check Juno's six matching skins in Skins, snapback color, direction and initial in Hats, lighting in Glow, and singles and one-play finds in Collection and Scratched. The city clock keeps moving. Closing returns control to Lumi. On gamepad every locked upgrade must give its reason, even when the last line is scrolled out of view.
- See [the mid-sale quit check](qa/depot_resume.md) and [round trips](qa/round_trip.md). Start with `godot --headless --path . --import`, then run `bash tools/check_planet_one.sh` and the separate `tests/test_overlay_keys.gd` live-scene suite.
- Current artwork uses [staged close-ups and live play](VISUAL_AUDIT.md). The crew turns red and green with the Pixel and Sprout presets. Keep first-planet travel ahead of the later weather work in [the checklist](LUCAS_PLAN.md).

## Additional validation on target hardware

1. Run a normal-speed first hour or send the brief in docs/HELPER_TASKS.md to an independent playtester. Supply the checkpoint times and unclear steps to tune waits against real play.
2. For desktop signoff, capture the yard at 1080p on High on the target GPU and send the F9 report. This verifies reflections, shadow quality and frame budget beyond software GL.
3. Supply a test device for the Mobile renderer and check two-thumb play through a base purchase. No device was attached here.

## Overnight development · December 11–12

The current working branch is `codex/planet-one`. Keep existing player profiles, collect evidence with fresh test directories and integrate individual passes only after tests. GitHub issue 97 reserves the port crane and pump animations for Opus.

- Merged c11b84d9 at 2772f736. New Verdance shore v4 surveys the full set of bases before deciding which side of town gets the Wend. Earlier river cuts rebuild from the saved water mask. 43 targeted GUT tests and 1,747 assertions passed on the clean rerun.
- Garden Row walking on v4 — The original walk stalled 250 metres from the pad. With the service road, the input walk covered 1,694 m to the town boundary in 393 game seconds with zero snags. The staged wake, purchase, Continue and flight back passed. Repeat after the inland landing and crossing change.
- In progress — daylight across the harbour, aged electronics, street litter, Lumi’s cargo light, worker tools, capsule framing and flight skips. Validate with actual GL renders and the latest tests.
- In progress — crew pairings, one-time starter kit, growth radio, early earning and overspending, then remote base checks.
- Deferred design work — keep the level-two Locker reachable. Give Juno a rotating preview and play-earned designs. Add two secret records with composed music and a playable library. Check the first CD, hidden discoveries, wear and playback after travel. Do not count unavailable MP3s as prizes.
- Follow through on the remaining ranked work below, then other planets. Capture milestones, update this page as checks finish and leave the latest bundle and source in the shared folder.

## Current build

Base int/merge-all includes c11b84d9. The remote main branch is README only. The December 11 conversation supersedes the initial manual-gardening brief. Crews clean, land recovers naturally, and the stranded robot returns to WREN after restoring the five worlds. See DECISIONS.md. No release certification yet.

Done in this pass — preserved reference panels, reframed arrival, wet materials, HUD contrast, tutorial completion fix, pickup glow, pace unlock, new station plans, crew and vegetation fixes, campaign guidance, globe ending, save checkpoint and six translation drafts. See VISUAL_AUDIT.md and PACING.md.

The Old Town update keeps legacy shorelines, adds collectable salvage at the pad, separates radio traffic from tool status and ties the first orbit failure to the hull plates at Gantry Works. The station walk stages funding and a Garden Row wake. It checks work, sales, travel and control handoff. It does not measure the time a new player spends earning those purchases.

## Reproduction

Use Godot 4.7.2 from the repository root. Import first. The integrated suite covers the campaign, lighting, HUD, shuttles and unattended crews. Each walk creates test state. Give each a new save directory. Check for script errors even when a walk prints PASS.

```sh
godot --headless --import --path .
tools/check_planet_one.sh
godot --headless --path . -- --fresh --orbit --no-intro --save-dir=basewalk02 --station-diversion --walk-stations=9,7 --time-scale=4
godot --headless --path . -- --fresh --orbit --no-intro --save-dir=endwalk01 --hop-skip --walk-homecoming
godot --headless --path . -- --fresh --orbit --no-intro --save-dir=endfilm01 --walk-homecoming --watch-homecoming
```

## Next by impact

| Priority | Workstream | Next check or implementation |
|---|---|---|
| 1 | QA | Run tools/run_tests.sh on an idle host. Run --walk-planets-all with a fresh test save. Check all 66 sites, including Anvil 10–19, for reachable machines and unobstructed paths. |
| 2 | Economy | Fill in docs/PACING.md with human timings. Test the Mk V and VI costs after overspending. Check the Haul Bug handoff with a fast crew and old saves. |
| 3 | Tutorial | Check skipping, gamepad prompts and the last checklist animation during real input, then watch a new player find Garden Row. |
| 4 | Visuals | Compare High against docs/reference/world_target.jpg over the water. Check highlights near the road and the new pad shadow. |
| 5 | Environment | Check the new salvage clusters and dry route to the river during a moving approach, including with nearby bales. |
| 6 | Trash | Inspect repeated salvage silhouettes and distant shimmer at full resolution. Compare litter density before and after a sweep. |
| 7 | Characters | Check rear glow strength and reduced motion on hardware. Review surface wear and expressions against the six-design sheet. |
| 8 | UI | Verify system map wrapping at 720p in all locales. Check tech caps and away estimates against confirmed records after visiting. |
| 9 | Core | Validate automation transfer rules across all worlds. Keep the Workbench focused on upgrades and builds. |
| 10 | Saves | Test Continue at five-world recovery and after credits. Check game-closed progression separately from active off-planet crews. |
| 11 | Performance | Profile Low Mobile, High Forward+ and late-game crews. Compare memory across repeated globe loads. |
| 12 | Story/audio | Check localized subtitles with the intro film. Match remaining older Settler/ark text to the reunion. Review WREN pacing at consecutive milestones. |
| 13 | Locker | Verify real unlocks, saved paint and rotating previews after travel. Check collection completion with new sites. |
| 14 | Architecture | Keep PlanetCfg and GlobeSpec as authoritative data. Check the source of the project title and remaining literal labels before renaming. |

## Guide checks handoff · December 15 (Claude, PR 131 into game/chatgpt-fold)

Done: the bot repairs the Wend Bridge, leaves every planet and plays Verdance to Anvil; the clarity log has `cadence:`/QUIET (GF-168) and `locked` (GF-182) checks; card after 25% is "Fly to <next>" / next drive; far-base build spot beam; Dredger and cat fixes for the bot; a stray cat wanders in while "Pet a stray cat" is up. Bot time to 25% (8x, game min from arrival): Verdance exit 104 (15%), Ochre 103, Tidewell 40, Rime 40, Anvil 40.

Open, for whoever picks it up:
- GF-168: single goals that hold 15+ min: Ochre 10% (~23 min stretch, ~43 min to 10%), Rime 10% (19 min), Anvil 50% and "Finish cleaning Anvil". Pacing call for Lucas.
- GF-179/180: beam audit has 13 left, all "0 beams showing" at build spots and the rocket (arrival title hides the badge); thread "Fix HUD indicators and top bar" owns that.
- GF-035: WREN no longer repeats the signal line once she is talking; narrating the plan home is not verified.
- GF-003: needs a first-time player.
- At a far base the card title swaps with each speech line (brief mode, by design); busy on arrival.

## Limits

Full first-hour and entire-campaign pacing, Steam exports, mobile and Forward+ are unverified. The final walk stages clean planets to exercise the ending directly. The opening basin is visible on fresh saves. The long-distance water, shadows and debris variety still need work. No new Ledger, Haggle trading system, game-closed simulator or full art replacement was implemented. Translation drafts need native review and older catalog gaps remain.

## Old Town verification on December 11

- The integrated run in `tools/check_planet_one.sh` passed 537 tests across 54 scripts and 15,653 assertions. It covers the normal and early Baler routes, first-sale credit, crew roles, landing retries, generated routes, old saves, title recovery, offscreen growth, flight steps and HUD layout. The entire project suite is larger.
- `python3 tools/check_opening_economy.py` passed for the configured salvage classes. Garden Row's wake covers the Mk I and leaves 1,000 cubes if spent immediately. It leaves no spare Parts.
- The staged station walk funds two Scoopies and a Haul Bug at each remote yard. In the first unskipped pass both bases worked two hexes during their 150 game seconds of observation, earning 10 and 14 cubes from bales. A lone Scoopie can satisfy the crew requirement but needs a player or a hauler to sell bales locally.
- The new [yard](progress/old_town.png) and [Gantry approach](progress/approach.png) are real GL captures. See [the audit](VISUAL_AUDIT.md) for remaining shutdown errors and differences from the visual target. Retest the updated capture cleanup with `--verbose`.
- All six non-English catalogs have 4,246 of 4,401 strings translated with no placeholder errors. The remaining 155 older entries per language and native review remain open.
- Work on an isolated branch with [the independent playtest prompts](HELPER_TASKS.md). Preserve player saves and use separate save folders for each test.

## Earlier December 11 baseline

- The targeted 25-script GUT run passed 237 tests, 7,545 assertions. No warning or orphan messages in that run.
- In the final two-base walk, Garden Row and Gantry Works each worked two hexes in their 150-second watch. Their own bale sales paid 10 and 14 cubes respectively. No script errors. The earlier zero was a report-reset measurement bug.
- The walk with the full orbital film passed before removing the final materials bill. The final zero-balance walk passed including the real Build button, both seed bed actions, launch, checkpoint, credit skip and movement. It skipped the film. Neither simulates earning the five world completions from scratch.
- The 1280×720 Low GL render has a VSync warning and eight ObjectDB instances at timed exit. Rerun with --verbose after normal title return to isolate ongoing effects. The headless walks exited without these warnings.
- The localization validator reported 0 placeholder problems in each language and 4,212 of 4,367 messages translated. Review remaining 155 per locale.

## Final repeat and parallel work

- With the final flight UI changes the headless two-base walk passed again. Each base worked two hexes and earned 14 cubes. The lowest measured clearance on the second flight was 9.2 m. The full staged homecoming walk passed with the orbital film enabled, including the saved checkpoint and control after credits.
- The 537-test run reported one robot awaiting deferred deletion in the purchase test. The test now waits one frame before leaving. The 21-test crew rerun passed with no orphan report.
- The public [base repair handoff](https://github.com/LukeBesel/Greenfall/issues/97) targets the integration branch. The local game branch stays separate. See [the handoff notes](HELPER_TASKS.md) before combining.
