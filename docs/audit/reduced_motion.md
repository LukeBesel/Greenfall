# Reduced motion on the five planets

Source review of `2a0d81b87`. All line numbers below refer to that revision. Renderer and controller checks are pending.

The largest gaps were a shutter flash, a moving grain pattern, and camera moves in the bath, relay, railway and constellation interactions. A second problem showed up when turning Reduced motion on mid-shake. The camera rejected new shake requests but kept playing the old one.

## What the two settings cover

- `ui/settings_panel.gd:1092–1093` promises a steadier camera and fewer flashes. `Settings.reduced_motion` covers automatic movement. The separate shake slider controls amplitude.
- `Settings.calm_light()` covers **either** Reduced motion or Less flashing. `autoload/Settings.gd:313–334` sends the same flag to shaders. Less flashing alone should still let the player see a moving shot.
- For a view that shows an object, keep the object in view and cut to it. For a light pulse, leave the normal lighting in place. Keep the sounds, controls, prizes, timing and final poses. A tween can also operate a door, move a game piece, play a sound or return control. Stopping every tween would strand some interactions.

## Changes and how to check them

| Where to try it | What happened at the base revision | What should now happen |
| --- | --- | --- |
| All five worlds, enable Reduced motion while the camera is shaking or turning behind Lumi. `planet/sphere/sphere_cam.gd:231–233, 640–643, 870–877` | A full shake could take another 0.625 s to decay. The follow turn also coasted. | The next update clears trauma and the automatic turn rate. Offsets and roll use zero shake. Turning motion back on cannot revive it. |
| Use Blink to save a shot. `ui/photo_mode.gd:353–357, 873–894`, `ui/photo_panel.gd:351–355` | A white layer at 18% opacity covered the screen. The button brightened too. | Either setting suppresses both. The click, PNG, saved message and capture signal take the same path. |
| Keep a grainy filter open. `art/shaders/photo_grade.gdshader:63–65` | Grain changed 24 times per second, even on a still image. Natural starts at 0.03 and the grain slider reaches 1.0. | Either option holds the first pattern. Pixel coordinates, hash, weight and selected grain are unchanged. At zero grain this cannot affect a pixel. With both options off every frame still uses the previous formula. With grain on, a calm capture can differ from an old capture at another random phase. |
| On Anvil, enter the Engine Nine yard and reverse. `planet/planets/anvil/engine_nine.gd:1393–1428` | The lens moved over 1.2 s and the focus crossed the train over 1.25 s. | Cut to the leading end, retaining the cap on distance and the pitch for the current stage. A change of setting can also finish a running zoom. Train steering and the seat’s normal hand-back stay live. |
| On Rime, take a tap, finish the last pool, then let go. `planet/planets/rime/jobs/baths.gd:297–330, 425–439, 464–467` | The view swung behind the taps over 0.9 s, crossed to the duck in 1.8 s and pitched back over 0.7 s. | Cut to the same tap frame and the same duck. Keep the 4.5 s look, restore the original target, pitch, distance and movement permissions. |
| On Rime, complete the relay. `planet/planets/rime/jobs/memos.gd:453–483, 647–663` | The camera climbed and pulled back while the dish turned. | Frame the same dish at 11 m immediately. The dish rotates on its own clock, the lamp lights, the chime sounds and Lumi gets the controls back after the original pause. |
| On Rime, knock the kettle or use the horn. `planet/planets/rime/marks/kettle_mark.gd:130–134` | Each knock could reverse a tilt of up to 9° every 90 ms. | The object rests upright. A second knock after a setting change stops the first oscillation. The sound and the mark’s own record remain. |
| Use the constellation screen twice. `story/eggs.gd:1085–1086, 1231–1247` | Two forced pans took the lens up and down. | Cut to pitch 0.5, hold the subject for the original 5.7 s slot, restore the original lens mode and pitch once. Another press cannot steal that return pose. |
| Trigger the camera LED, glowing screens and loose signs. `story/eggs.gd:1050–1056, 1294–1343` | Two blinks at 150 ms per edge, a rapid rise to as much as 4× emission, or four alternating 60 ms turns. | Both light options leave the LED on and the screen at its own emission. Reduced motion settles the sign. A repeat finishes the preceding effect before applying the new choice. The same helpers also serve `story/egg_props_late.gd:83–110`. |

The cuts also settle the follow camera where its target changes. `SphereCam.snap()` updates the arm and focus on the same tick. Merely assigning the new distance would still leave the smoothing in `sphere_cam.gd:655–668, 767–818` to play out.

## What remains visible

| Scope | Findings and recommended checks |
| --- | --- |
| Verdance | The seat garden checks both its reveal and tag lift in `planet/planets/verdance/marks/seat_garden.gd:102–117, 151–158`. Garden markers can still bob 8 cm and a ring can gently pulse in `plants/garden_marks.gd:52,84`. These are local wayfinding cues. The older greenhouse pan and sprout light in `story/first_seed.gd:257–267,301–311` need attention if manual planting returns. `data/plants.json` has `player_planting` off, so `scenes/slice_orbit.gd:928–936` bypasses that scene. |
| Ochre | `planet/planets/ochre/ochre_lamp_switch.gd:106–115` already holds its wide shot. The apparent horn shake in `fun/ochre_fun_finds_acts.gd:98–108` is gated upstream. `story/odd_finds.gd:700–713,798–809` uses the finished model instead of calling its act. The find still rises out of Lumi’s hands. The palm house keeps local wingbeats and the river keeps flowing. |
| Anvil | `marks/gate_mark.gd:89–92` bypasses the steel tree’s arrival shake. `marks/steel_leaves.gd:74–79` plays the rustle on use. The apparent 17 rad/s vertex shake in `fun/machines_b_grow.gdshader` is multiplied by a zero default. `fun/machines_b_props.gd:373–374` sets glow, and the scan found no runtime assignment to that uniform. Steam, ember drift, the furnace surface and the lid recoil in `fun/events_ring.gd:37` remain local. |
| Rime | `fun/iced_bot.gd:243,311` zeroes the 62 rad/s shiver in `ice_shell.gdshader`. The snow mound still rises and clears in `marks/kettle_mark.gd:111–126`. The hall’s blocked ice piece moves 5 cm and returns in `tales/hall.gd:547–554`. Keep that direction cue unless playtesting finds it uncomfortable. |
| Tidewell | `harbour_answer.gd:97–102` holds its camera. `lost_dive.gd:151` and `wind_watch.gd:435` pass a still flag into their shaders. The bottle in `fun_chess.gd:300–306` rolls ±0.07 radians and changes its sheen over 2.8 s each way. The view remains separate from the moving bottle. Local sea, rope, sail and flame motion continues. |
| Shared | The flight hand-off checks its caller in `planet/sites/hub_hop.gd:1698,1749–1767`. Telescope “zoom” is a lens fade with a required remote-view callback at `ui/telescope_view.gd:539–551`. `ui/inst.gd:237–249` and `ui/codex_screen.gd:207–212` still ease panels by 1.5% and 3% respectively. Curiosity hops and squashes at `story/eggs.gd:1304–1318` and slower prop motions continue. These are candidates for a later pass if close-up viewing is uncomfortable. |

### Follow-ups for the owning screens and scenes

- **Wildlife photo.** The separate visit camera in `systems/events.gd:1260–1275` calls `ui/event_hud.gd:294–299`. Reduced motion already blocks its 85% white flash. Less flashing alone still permits it. Use `Settings.calm_light()` in that guard and verify that the Collection entry and reward are unchanged.
- **Workbench.** `ui/research_node_card.gd:70–94` can flash, scale to 118% and reverse a 6 px shake every 40 ms. The reference is from the older `ui/research_panel.gd`. Verify reachability in the current bench before changing it. `ui/list_detail.gd:818–828` still brightens the selected row and name for 0.45 s. Keep the refusal text and selected row if suppressing those treatments.
- **Launch and opening.** `automation/launch_pad.gd:49,343–365` steadies the beacon but the alarm still rotates the head at 5 rad/s and moves two strips at 1.6 and 1.2 cycles/s. Hold the strip phase and head angle if this is distracting. `story/intro.gd:1198,1417,1600,2982` already lowers movement and brightness. Check the complete sequence on a display. The race guide sets beam flow to zero at `planet/races/race_guide.gd:69`. Race and minigame logic, the opening, lift-off, workbench and terrain assets were left alone.
- **Recorded images.** `story/vision_player.gd:128–129` sets a local calm flag. `art/shaders/vision_crt.gdshader:47,55` still advances softened noise at 6 Hz, with the tear reduced. Check the full-screen effect on a large display. At the reviewed revision the five external shaders reading the global directly were `holo_sign`, `neon`, `rocket_plume`, `street_glass` and `tractor_beam`. Other effects can be controlled by their material’s caller. A `TIME` reference alone does not imply a flash.

## Verification

An independent numerical check compared 564,300 grain samples across nine strengths, five luminances, fifteen times and both values of the shader flag. The still pattern stayed fixed, the ordinary pattern matched the old expression and zero grain contributed zero throughout. A second model reached the same capped lens distance and train end in 192 combinations of direction, zoom, limit and frame rates from 15 to 144 Hz. These checks model the formulas. The renderer still needs a visual check.

`tests/test_calm_tweens.gd` exercises both paths, light-only mode, the original lens mode, a second press, camera hand-back, the lamp cue and the shader contract. Run it alongside the camera options, calm light, calm films, photo mode, eggs, Engine Nine, Rime bath, memo and mark suites. On a display, compare the same save and input under both settings, Less flashing alone and neither. Repeat a shot with grain at zero and at full strength. Verify static framing, the unchanged completion records, and that steering, tapping, leaving and skipping still work. These are runtime checks to run. Source review does not verify rendered luminance or comfort.

## Source index

The review covered 1,409 game scripts outside tools, tests, docs and add-ons, 441 shader files, 32 shader includes and 44 game scene and resource text files. Each script was checked for tween creation and operations, including helpers receiving a tween from elsewhere. There were 638 creation sites in 256 scripts. The shader pass found 285 lines using `TIME` in 142 external files and 35 more lines across 18 inline shader blocks in 11 scripts. Two signs with “TIME” in their lettering and the end screen’s play-time constant and reference were excluded. No embedded shader clock was found in the scene or resource files. This covers authored tween and shader paths, with targeted checks of their callers. It cannot measure every physics, particle, skeletal or manually updated animation.

The index gives source locations for reproducing this pass. Each row is relative to the repository root. The left column of numbers marks `create_tween` calls. The right column marks lines reading shader `TIME`, including inline shaders. The index includes effects that are already guarded.

### Verdance

| File | Tween | Shader clock |
| --- | --- | --- |
| `planet/planets/verdance/marks/seat_garden.gd` | 114, 156 | — |

### Ochre

| File | Tween | Shader clock |
| --- | --- | --- |
| `planet/late/ochre/long_slide_light.gdshader` | — | 16 |
| `planet/late/ochre/palm_house_flutter.gdshader` | — | 9, 13 |
| `planet/late/ochre/palm_house_leaf.gdshader` | — | 20, 21, 22 |
| `planet/late/ochre/palm_house_water.gdshader` | — | 17 |
| `planet/planets/ochre/env.gd` | 1306 | — |
| `planet/planets/ochre/evenings.gd` | 188, 191, 281, 366 | — |
| `planet/planets/ochre/fun/ochre_fun_finds_acts.gd` | 20 | — |
| `planet/planets/ochre/marks/big_bench.gd` | 60 | — |
| `planet/planets/ochre/marks/cutters_window.gd` | 54 | — |
| `planet/planets/ochre/marks/duck_whistle.gd` | 43, 67 | — |
| `planet/planets/ochre/marks/last_pour.gd` | 60 | — |
| `planet/planets/ochre/marks/little_digger.gd` | 40 | — |
| `planet/planets/ochre/marks/lost_ball.gd` | 57, 82 | — |
| `planet/planets/ochre/marks/lunch_lift.gd` | 54 | — |
| `planet/planets/ochre/marks/lunch_shelf.gd` | 44 | — |
| `planet/planets/ochre/marks/marks_early_cloth.gdshader` | — | 13, 14 |
| `planet/planets/ochre/marks/marks_early_pour.gdshader` | — | 16 |
| `planet/planets/ochre/marks/marks_early_props.gd` | 91 | — |
| `planet/planets/ochre/marks/new_starter.gd` | 37 | — |
| `planet/planets/ochre/marks/raked_slag.gd` | 46 | — |
| `planet/planets/ochre/marks/sams_board.gd` | 48, 84 | — |
| `planet/planets/ochre/marks/suggestion_box.gd` | 86, 93 | — |
| `planet/planets/ochre/marks/two_lunches.gd` | 48 | — |
| `planet/planets/ochre/marks/washing_line.gd` | 49, 53 | — |
| `planet/planets/ochre/marks/wheel_seats.gd` | 111 | — |
| `planet/planets/ochre/moments/ochre_moment_bells.gd` | 605, 685, 777, 786 | — |
| `planet/planets/ochre/moments/ochre_moment_bells_fire.gdshader` | — | 10 |
| `planet/planets/ochre/moments/ochre_moment_camps.gd` | 486 | — |
| `planet/planets/ochre/moments/ochre_moment_camps_flag.gdshader` | — | 14 |
| `planet/planets/ochre/moments/ochre_moment_gates_water.gdshader` | — | 27, 28, 29, 30 |
| `planet/planets/ochre/moments/ochre_moment_mirrors.gd` | 299 | — |
| `planet/planets/ochre/moments/ochre_moment_organ_cloth.gdshader` | — | 13, 14, 19 |
| `planet/planets/ochre/moments/ochre_moment_photos.gd` | 241, 373 | — |
| `planet/planets/ochre/moments/ochre_moment_photos_view.gd` | 82, 104 | — |
| `planet/planets/ochre/ochre_flow.gdshader` | — | 18, 19 |
| `planet/planets/ochre/ochre_haul_road.gdshader` | — | 112, 117 |
| `planet/planets/ochre/ochre_heat.gdshader` | — | 27, 29 |
| `planet/planets/ochre/ochre_lamp_switch.gd` | 115, 230 | — |
| `planet/planets/ochre/ochre_land_plain.gdshader` | — | 46 |
| `planet/planets/ochre/ochre_last_haul.gd` | 461, 515, 561, 653 | — |
| `planet/planets/ochre/ochre_signs.gd` | 413, 534 | — |
| `planet/planets/ochre/ochre_water.gdshader` | — | 29 |

### Anvil

| File | Tween | Shader clock |
| --- | --- | --- |
| `planet/late/anvil/great_orrery_iron.gdshader` | — | 57 |
| `planet/late/anvil/great_orrery_sun.gdshader` | — | 47, 48 |
| `planet/late/anvil/hanging_gardens_leaf.gdshader` | — | 26, 27 |
| `planet/late/anvil/hanging_gardens_water.gdshader` | — | 16 |
| `planet/late/anvil/long_wire_ember.gdshader` | — | 9 |
| `planet/late/anvil/long_wire_glow.gdshader` | — | 15 |
| `planet/late/anvil/long_wire_lamp.gdshader` | — | 17 |
| `planet/late/anvil/long_wire_slag.gdshader` | — | 39, 50 |
| `planet/planets/anvil/anvil_grass.gdshader` | — | 20 |
| `planet/planets/anvil/anvil_lava.gdshader` | — | 61, 73 |
| `planet/planets/anvil/cast_flame.gdshader` | — | 20 |
| `planet/planets/anvil/cast_melt.gdshader` | — | 25, 35, 45, 46 |
| `planet/planets/anvil/engine_nine.gd` | 538, 1103, 1164, 1204, 1426, 1713, 1725 | — |
| `planet/planets/anvil/env.gd` | 226 | — |
| `planet/planets/anvil/finish_ember.gdshader` | — | 18 |
| `planet/planets/anvil/fun/bowling_lane.gd` | 351, 638, 803 | — |
| `planet/planets/anvil/fun/clock.gd` | 344, 450, 454, 468, 579, 613, 624, 677, 699 | — |
| `planet/planets/anvil/fun/clock_card.gd` | 125 | — |
| `planet/planets/anvil/fun/counter.gd` | 414, 636 | — |
| `planet/planets/anvil/fun/events_cart.gd` | 81 | — |
| `planet/planets/anvil/fun/events_crates.gd` | 124 | — |
| `planet/planets/anvil/fun/events_drums.gd` | 104, 108 | — |
| `planet/planets/anvil/fun/events_magnet.gd` | 111, 133 | — |
| `planet/planets/anvil/fun/events_ring.gd` | 24, 41, 100 | — |
| `planet/planets/anvil/fun/events_ring.gdshader` | — | 25 |
| `planet/planets/anvil/fun/events_slag.gd` | 75 | — |
| `planet/planets/anvil/fun/events_trolley.gd` | 82 | — |
| `planet/planets/anvil/fun/events_valve.gd` | 55 | — |
| `planet/planets/anvil/fun/events_vending.gd` | 41, 59, 68 | — |
| `planet/planets/anvil/fun/finds.gd` | 243, 378 | — |
| `planet/planets/anvil/fun/finds_glint.gdshader` | — | 17 |
| `planet/planets/anvil/fun/gardens.gd` | 372, 477, 517, 575 | — |
| `planet/planets/anvil/fun/gardens_petals.gdshader` | — | 12, 16, 17 |
| `planet/planets/anvil/fun/gardens_wisp.gdshader` | — | 8, 17 |
| `planet/planets/anvil/fun/life_scenes.gd` | 78, 127, 159, 204, 243, 430, 752, 811, 890, 1126, 1248 | — |
| `planet/planets/anvil/fun/machines_a.gd` | 162, 176 | — |
| `planet/planets/anvil/fun/machines_b_grow.gdshader` | — | 13 |
| `planet/planets/anvil/fun/machines_b_ribbon.gdshader` | — | 15, 16 |
| `planet/planets/anvil/fun/machines_b_rig.gd` | 54, 63, 94, 113, 163, 209, 479, 495, 502, 504, 530, 578, 609, 620, 671, 687, 719, 777, 806, 859, 861, 894, 935, 958, 968, 1037, 1050, 1061 | — |
| `planet/planets/anvil/fun/spotless.gd` | 244, 298, 339, 346, 355 | — |
| `planet/planets/anvil/home_light.gd` | 464, 482, 513, 700 | — |
| `planet/planets/anvil/light_scene.gd` | 69 | — |
| `planet/planets/anvil/marks/apple_pay.gd` | 89, 96, 121 | — |
| `planet/planets/anvil/marks/apple_tree.gd` | 66, 90 | — |
| `planet/planets/anvil/marks/cinder_path.gd` | 66, 87 | — |
| `planet/planets/anvil/marks/first_job.gd` | 48 | — |
| `planet/planets/anvil/marks/first_wing.gd` | 56, 63, 92 | — |
| `planet/planets/anvil/marks/garden_seat.gd` | 62, 89 | — |
| `planet/planets/anvil/marks/gateposts.gd` | 56 | — |
| `planet/planets/anvil/marks/glass_eye.gd` | 50 | — |
| `planet/planets/anvil/marks/hearth.gd` | 79, 100, 115 | — |
| `planet/planets/anvil/marks/signpost.gd` | 67, 72, 77, 100 | — |
| `planet/planets/anvil/marks/six_bars.gd` | 82, 108, 125 | — |
| `planet/planets/anvil/marks/small_anvil.gd` | 52, 81 | — |
| `planet/planets/anvil/marks/steel_leaves.gd` | 56, 85 | — |
| `planet/planets/anvil/marks/tile_picture.gd` | 76 | — |
| `planet/planets/anvil/marks/wind_vane.gd` | 68 | — |
| `planet/planets/anvil/night_shift.gd` | 1440, 1477 | — |
| `planet/planets/anvil/rail_land.gd` | 795 | — |

### Rime

| File | Tween | Shader clock |
| --- | --- | --- |
| `planet/late/rime/bath_house_fall.gdshader` | — | 14 |
| `planet/late/rime/bath_house_steam.gdshader` | — | 27 |
| `planet/late/rime/bath_house_water.gdshader` | — | 22 |
| `planet/late/rime/ice_run_flag.gdshader` | — | 8, 14 |
| `planet/planets/rime/env.gd` | 1319 | — |
| `planet/planets/rime/fun/ice_shell.gdshader` | — | 49 |
| `planet/planets/rime/fun/snow_bots.gd` | 309, 348 | — |
| `planet/planets/rime/jobs/balloons.gd` | 474, 835, 930 | — |
| `planet/planets/rime/jobs/balloons_ribbon.gdshader` | — | 26, 27, 41 |
| `planet/planets/rime/jobs/balloons_skin.gdshader` | — | 31 |
| `planet/planets/rime/jobs/baths.gd` | 330, 388, 455, 467, 572 | — |
| `planet/planets/rime/jobs/baths_steam.gdshader` | — | 19, 26 |
| `planet/planets/rime/jobs/baths_stream.gdshader` | — | 8, 9 |
| `planet/planets/rime/jobs/baths_water.gdshader` | — | 50 |
| `planet/planets/rime/jobs/beds.gd` | 166, 187, 198 | — |
| `planet/planets/rime/jobs/beds_plant.gdshader` | — | 12 |
| `planet/planets/rime/jobs/bells.gd` | 585, 604, 647, 681, 686 | — |
| `planet/planets/rime/jobs/channel.gd` | 659, 666 | — |
| `planet/planets/rime/jobs/channel_ice.gdshader` | — | 41, 42 |
| `planet/planets/rime/jobs/channel_water.gdshader` | — | 29, 30 |
| `planet/planets/rime/jobs/fishing.gd` | 251, 314, 333, 348, 419, 426, 496 | — |
| `planet/planets/rime/jobs/fishing_water.gdshader` | — | 16 |
| `planet/planets/rime/jobs/memos.gd` | 655 | — |
| `planet/planets/rime/jobs/pulse.gd` | 644, 788, 852, 888, 959, 1153 | — |
| `planet/planets/rime/jobs/pulse_pipe.gdshader` | — | 50 |
| `planet/planets/rime/jobs/pulse_props.gd` | 235 | — |
| `planet/planets/rime/jobs/roadmen.gd` | 454, 529 | — |
| `planet/planets/rime/jobs/scales.gd` | 471, 581 | — |
| `planet/planets/rime/jobs/shaft.gd` | 518 | — |
| `planet/planets/rime/jobs/shaft_haze.gdshader` | — | 9 |
| `planet/planets/rime/jobs/snowcat.gd` | 403, 469, 769, 784 | — |
| `planet/planets/rime/jobs/snowcat_flag.gdshader` | — | 11 |
| `planet/planets/rime/jobs/snowcat_track.gd` | 222 | — |
| `planet/planets/rime/jobs/soup.gd` | 494, 690, 754, 800, 816, 833, 867, 879, 904, 1001, 1022, 1039, 1071, 1074, 1092, 1124, 1160 | — |
| `planet/planets/rime/jobs/soup_broth.gdshader` | — | 32, 53, 56 |
| `planet/planets/rime/jobs/soup_glow.gdshader` | — | 33 |
| `planet/planets/rime/marks/kettle_cup.gd` | 53 | — |
| `planet/planets/rime/marks/kettle_depth.gd` | 49 | — |
| `planet/planets/rime/marks/kettle_garden.gd` | 59 | — |
| `planet/planets/rime/marks/kettle_lane.gd` | 75, 89 | — |
| `planet/planets/rime/marks/kettle_last.gd` | 56, 87 | — |
| `planet/planets/rime/marks/kettle_mark.gd` | 120, 131 | — |
| `planet/planets/rime/marks/kettle_ramp.gd` | 66 | — |
| `planet/planets/rime/marks/kettle_soup.gd` | 62 | — |
| `planet/planets/rime/marks/kettle_sunk.gd` | 49 | — |
| `planet/planets/rime/marks/kettle_whistle.gd` | 63 | — |
| `planet/planets/rime/rime_breath.gdshader` | — | 16 |
| `planet/planets/rime/rime_pool.gdshader` | — | 81, 82, 83 |
| `planet/planets/rime/rime_settled.gd` | 142 | — |
| `planet/planets/rime/rime_sky.gdshader` | — | 192, 194 |
| `planet/planets/rime/tales/hall.gd` | 443, 552, 619, 694, 745, 808, 912 | — |
| `planet/planets/rime/tales/hall_mark.gdshader` | — | 81, 92 |
| `planet/planets/rime/tales/lake.gd` | 374 | — |
| `planet/planets/rime/tales/lake_channel.gdshader` | — | 68, 80, 89, 95 |
| `planet/planets/rime/tales/lake_cloth.gdshader` | — | 10 |
| `planet/planets/rime/tales/lake_glow.gdshader` | — | 33 |
| `planet/planets/rime/tales/lake_hole.gdshader` | — | 38, 49, 50 |
| `planet/planets/rime/tales/lake_line.gdshader` | — | 47, 82 |
| `planet/planets/rime/tales/lake_props.gd` | 200 | — |
| `planet/planets/rime/tales/long_night.gd` | 416 | — |
| `planet/planets/rime/tales/night_beam.gdshader` | — | 51, 61, 71, 72 |
| `planet/planets/rime/tales/night_glow.gdshader` | — | 26 |
| `planet/planets/rime/tales/night_leaf.gdshader` | — | 9 |
| `planet/planets/rime/tales/tracks.gd` | 322 | — |

### Tidewell

| File | Tween | Shader clock |
| --- | --- | --- |
| `planet/late/tidewell/kite_flight_cloth.gdshader` | — | 17 |
| `planet/late/tidewell/rain_tree_fall.gdshader` | — | 35, 42 |
| `planet/late/tidewell/rain_tree_leaf.gdshader` | — | 47, 48 |
| `planet/late/tidewell/rain_tree_mist.gdshader` | — | 24 |
| `planet/late/tidewell/rain_tree_pool.gdshader` | — | 40 |
| `planet/late/tidewell/rain_tree_shell.gdshader` | — | 54 |
| `planet/late/tidewell/reef_hall_aqua.gdshader` | — | 34, 39 |
| `planet/late/tidewell/reef_hall_basin.gdshader` | — | 28 |
| `planet/late/tidewell/reef_hall_fish.gdshader` | — | 14, 21, 25 |
| `planet/late/tidewell/reef_hall_jelly.gdshader` | — | 12, 16, 20, 21 |
| `planet/late/tidewell/reef_hall_reef.gdshader` | — | 30, 31, 32, 67 |
| `planet/late/tidewell/reef_hall_solid.gdshader` | — | 112 |
| `planet/planets/tidewell/crane_play.gd` | 478, 501 | — |
| `planet/planets/tidewell/env.gd` | 464, 494 | — |
| `planet/planets/tidewell/finish_glint.gdshader` | — | 24 |
| `planet/planets/tidewell/fun_chess.gd` | 188, 303, 547, 579, 614, 684, 745 | — |
| `planet/planets/tidewell/fun_favours.gd` | 370 | — |
| `planet/planets/tidewell/fun_favours_bottles.gd` | 74 | — |
| `planet/planets/tidewell/fun_favours_lantern.gd` | 77 | — |
| `planet/planets/tidewell/fun_favours_phone.gd` | 124, 136 | — |
| `planet/planets/tidewell/fun_favours_pipe.gd` | 152, 165 | — |
| `planet/planets/tidewell/fun_favours_play.gd` | 180 | — |
| `planet/planets/tidewell/fun_favours_seamark.gd` | 149 | — |
| `planet/planets/tidewell/fun_favours_sign.gd` | 147, 159 | — |
| `planet/planets/tidewell/fun_regatta_wake.gdshader` | — | 39 |
| `planet/planets/tidewell/grove_run.gd` | 437, 455, 492 | — |
| `planet/planets/tidewell/harbour_answer.gd` | 103, 165, 186 | — |
| `planet/planets/tidewell/island_jobs.gd` | 561 | — |
| `planet/planets/tidewell/lost_chart.gd` | 190 | — |
| `planet/planets/tidewell/lost_dive.gd` | 536, 716 | — |
| `planet/planets/tidewell/lost_dive_glass.gdshader` | — | 30, 45, 76, 86 |
| `planet/planets/tidewell/lost_dive_glow.gdshader` | — | 26, 28, 47, 49, 53, 57 |
| `planet/planets/tidewell/lost_dive_life.gdshader` | — | 25, 31 |
| `planet/planets/tidewell/lost_dive_net.gdshader` | — | 29 |
| `planet/planets/tidewell/lost_dive_water.gdshaderinc` | — | 46, 47 |
| `planet/planets/tidewell/lost_run.gd` | 496, 767, 797 | — |
| `planet/planets/tidewell/mail_run.gd` | 530, 584, 599 | — |
| `planet/planets/tidewell/marks/boot_mark.gd` | 130, 142, 153, 164 | — |
| `planet/planets/tidewell/marks/tw_boot_chart.gd` | 63 | — |
| `planet/planets/tidewell/marks/tw_boot_home.gd` | 54, 59 | — |
| `planet/planets/tidewell/marks/tw_boot_mat.gd` | 52 | — |
| `planet/planets/tidewell/marks/tw_boot_nests.gd` | 64 | — |
| `planet/planets/tidewell/marks/tw_boot_post.gd` | 54 | — |
| `planet/planets/tidewell/marks/tw_boot_shelf.gd` | 51 | — |
| `planet/planets/tidewell/marks/tw_boot_slide.gd` | 55, 64 | — |
| `planet/planets/tidewell/marks/tw_boot_tree.gd` | 59 | — |
| `planet/planets/tidewell/marks/tw_boot_vane.gd` | 54, 63 | — |
| `planet/planets/tidewell/marks/tw_every_size.gd` | 53 | — |
| `planet/planets/tidewell/marks/tw_first_pair.gd` | 49, 64, 68 | — |
| `planet/planets/tidewell/marks/tw_rain_boot.gd` | 50, 58 | — |
| `planet/planets/tidewell/marks/tw_right_boots.gd` | 74 | — |
| `planet/planets/tidewell/net.gdshader` | — | 26 |
| `planet/planets/tidewell/ocean.gdshader` | — | 105, 192, 193, 197, 210, 212, 246, 252, 265, 293, 294 |
| `planet/planets/tidewell/outskirts_meshes.gd` | — | 133, 134, 139, 141, 142, 146 |
| `planet/planets/tidewell/sea_foam.gdshader` | — | 56, 57, 58 |
| `planet/planets/tidewell/sea_lamps.gdshader` | — | 38 |
| `planet/planets/tidewell/song_props.gd` | 217 | — |
| `planet/planets/tidewell/song_run.gd` | 833, 985, 1005 | — |
| `planet/planets/tidewell/tide_band.gd` | 778, 823 | — |
| `planet/planets/tidewell/valve_play.gd` | 100, 112 | — |
| `planet/planets/tidewell/whale_foam.gdshader` | — | 29 |
| `planet/planets/tidewell/whale_shadow.gdshader` | — | 18, 19 |
| `planet/planets/tidewell/wind_beam.gdshader` | — | 56 |
| `planet/planets/tidewell/wind_board.gd` | 163 | — |
| `planet/planets/tidewell/wind_chart.gd` | 347 | — |
| `planet/planets/tidewell/wind_drift.gdshader` | — | 21 |
| `planet/planets/tidewell/wind_flame.gd` | 332 | — |
| `planet/planets/tidewell/wind_flame_props.gd` | — | 55, 63, 83, 84 |
| `planet/planets/tidewell/wind_rope.gd` | 222, 242 | — |
| `planet/planets/tidewell/wind_rope_props.gd` | — | 118, 120, 122, 123 |
| `planet/planets/tidewell/wind_sea.gdshader` | — | 60, 67, 68, 69, 70, 74, 78 |
| `planet/planets/tidewell/wind_shore.gd` | 545, 560, 576, 726, 731, 778 | — |
| `planet/planets/tidewell/wind_watch.gd` | 229, 562, 807 | — |

### Shared and other paths

| File | Tween | Shader clock |
| --- | --- | --- |
| `art/feel_fx.gd` | 121, 173, 190, 229 | — |
| `art/hex_finish.gd` | 70 | — |
| `art/shaders/ark_hull.gdshader` | — | 150 |
| `art/shaders/cine_fire.gdshader` | — | 35, 36 |
| `art/shaders/cine_trail.gdshader` | — | 34, 35 |
| `art/shaders/fabric.gdshader` | — | 25, 26, 27 |
| `art/shaders/fauna.gdshader` | — | 72, 107 |
| `art/shaders/fauna_sea.gdshader` | — | 48, 76 |
| `art/shaders/future_fx.gdshader` | — | 30, 35, 36, 37 |
| `art/shaders/holo_sign.gdshader` | — | 78, 79, 80, 99, 102 |
| `art/shaders/hologram.gdshader` | — | 26, 27 |
| `art/shaders/light_seam.gdshader` | — | 37, 40, 43, 63, 68, 70, 72 |
| `art/shaders/lumi_eyes.gdshader` | — | 93 |
| `art/shaders/meadow.gdshader` | — | 93, 94 |
| `art/shaders/neon.gdshader` | — | 32 |
| `art/shaders/photo_grade.gdshader` | — | 64 |
| `art/shaders/planet_anvil.gdshader` | — | 90 |
| `art/shaders/planet_clouds.gdshader` | — | 55 |
| `art/shaders/planet_motes.gdshader` | — | 29 |
| `art/shaders/planet_tidewell.gdshader` | — | 61 |
| `art/shaders/race_beam.gdshader` | — | 24 |
| `art/shaders/rain_puddle.gdshader` | — | 30 |
| `art/shaders/rocket_plume.gdshader` | — | 35, 47 |
| `art/shaders/smoke_plume.gdshader` | — | 55, 59, 61, 68, 69 |
| `art/shaders/space_planet.gdshader` | — | 170 |
| `art/shaders/street_glass.gdshader` | — | 37, 38 |
| `art/shaders/telescope_lens.gdshader` | — | 16 |
| `art/shaders/tractor_beam.gdshader` | — | 49, 56 |
| `art/shaders/vision_beast.gdshader` | — | 77, 79, 117 |
| `art/shaders/vision_crt.gdshader` | — | 47, 55 |
| `art/shaders/vision_frond.gdshader` | — | 20, 43 |
| `art/shaders/vision_ground.gdshader` | — | 38 |
| `art/shaders/vision_river.gdshader` | — | 18, 19, 20, 25 |
| `art/shaders/vision_shaft.gdshader` | — | 25, 34 |
| `art/shaders/vision_sky.gdshader` | — | 13 |
| `art/shaders/vision_surface.gdshader` | — | 17 |
| `art/shaders/visions/anvil_office_wet.gdshader` | — | 75 |
| `art/shaders/visions/ochre_river_water.gdshader` | — | 46 |
| `art/shaders/visions/ochre_tea_mirror.gdshader` | — | 24 |
| `art/shaders/visions/rime_heart_glow.gdshader` | — | 147, 150, 174 |
| `art/shaders/visions/tidewell_mangroves_water.gdshader` | — | 67 |
| `art/shaders/yard_slab.gdshader` | — | 138 |
| `art/vfx.gd` | 324, 456, 522, 551 | — |
| `autoload/Audio.gd` | 391, 420 | — |
| `automation/auto_baler.gd` | 81, 122, 261 | — |
| `automation/conveyor.gd` | 127, 130, 405 | — |
| `automation/depot.gd` | 165, 311, 374, 381, 445 | — |
| `automation/hub.gd` | 270, 301, 389 | — |
| `automation/junk_cube.gd` | 436 | — |
| `automation/launch_pad.gd` | — | 49 |
| `automation/outpost.gd` | 109, 158, 196, 729 | — |
| `automation/recycler.gd` | 84, 134, 269 | — |
| `automation/telescope.gd` | 295 | — |
| `fauna/fauna.gd` | 3093 | — |
| `fauna/pet_friends.gd` | 144 | — |
| `planet/bellford/bellford_bridge.gd` | 573, 592 | — |
| `planet/bellford/street_scene.gd` | 119, 227, 238, 286, 381, 440, 556, 658, 673, 734, 865 | — |
| `planet/cd_finds.gd` | 330, 458, 762 | — |
| `planet/future_layer.gd` | 798, 921 | — |
| `planet/power_fx.gd` | 83 | — |
| `planet/sites/far_yard.gd` | 891, 898 | — |
| `planet/sites/hub_hop.gd` | 792, 811, 836, 1542, 1721, 1765, 2012 | — |
| `planet/sites/hub_purpose.gd` | 987, 1245 | — |
| `planet/sites/river_surface.gdshaderinc` | — | 207, 219, 223, 224, 255, 257, 261, 270, 292, 294, 300, 304, 305, 341 |
| `planet/sites/road_folk.gd` | 334, 368, 474, 543 | — |
| `planet/sites/scrap_beetles.gd` | 632 | — |
| `planet/sites/wake/act_spray.gd` | 720 | — |
| `planet/sites/wake/hung_line.gdshader` | — | 46, 63 |
| `planet/sites/water_life.gd` | — | 529, 576, 577 |
| `planet/sphere/sphere_ground.gdshader` | — | 317, 371, 383 |
| `planet/sphere/sphere_shell.gdshader` | — | 144 |
| `planet/street_dressing.gd` | 355, 440 | — |
| `plants/flora.gdshader` | — | 80, 84, 85, 92 |
| `plants/flutter.gd` | 209 | 35, 41, 65, 68 |
| `plants/garden_marks.gd` | — | 52, 84 |
| `player/patch.gd` | 1905, 1969 | — |
| `player/photo_poser.gd` | — | 530 |
| `robots/robot.gd` | 513 | — |
| `robots/sphere/sphere_bales.gd` | 314 | — |
| `robots/water_net.gd` | 179, 224 | — |
| `scenes/slice_orbit.gd` | 1444, 1459 | — |
| `scenes/story_preview.gd` | 164 | — |
| `steam/demo_end_screen.gd` | 105 | — |
| `story/bloom_finale.gd` | 152, 277, 312, 334 | — |
| `story/cine.gd` | 40, 51, 53, 206 | — |
| `story/core_charge.gd` | 361 | — |
| `story/cradle_answers.gd` | 114 | — |
| `story/crash_site.gd` | 342, 360 | — |
| `story/egg_display.gd` | 92, 106, 114 | — |
| `story/egg_props_late.gd` | 105, 119 | — |
| `story/eggs.gd` | 847, 992, 1008, 1011, 1037, 1053, 1067, 1073, 1092, 1106, 1113, 1127, 1165, 1179, 1218, 1242, 1299, 1316, 1324 | — |
| `story/escape_pod.gd` | 1263, 1287 | — |
| `story/finish/homecoming_aurora.gdshader` | — | 20 |
| `story/finish/look_back.gd` | 271, 651 | — |
| `story/finish/look_back.gdshader` | — | 112, 113 |
| `story/finish/ochre_finish.gd` | 250, 440 | — |
| `story/first_seed.gd` | 248, 259, 273, 309 | — |
| `story/homecoming.gd` | 493 | — |
| `story/intro.gd` | 1311, 1321, 1963, 2590, 2606, 2995, 3206, 3245 | — |
| `story/machine_moods.gd` | 402, 443, 462, 493, 510, 575, 603, 620, 639, 646, 655 | — |
| `story/odd_bales.gd` | 125, 167 | — |
| `story/odd_finds.gd` | 502, 601, 745, 822 | — |
| `story/parcels/anvil_ice.gd` | 179, 188, 544, 612, 613 | — |
| `story/parcels/anvil_ice_props.gd` | — | 96, 97, 120 |
| `story/parcels/ochre_trees.gd` | 191 | — |
| `story/parcels/rime_moss.gd` | 410, 498, 511 | — |
| `story/parcels/rime_moss_props.gd` | — | 24, 25, 148, 151, 184, 185 |
| `story/parcels/tidewell_lens.gd` | 348, 383, 396, 397, 417 | — |
| `story/parcels/tidewell_lens_props.gd` | — | 61 |
| `story/space_stage.gd` | 1203, 1223, 1332, 1379, 1561 | — |
| `story/story_scene.gd` | 119 | — |
| `story/town_clock.gd` | 590, 628, 636, 680, 700 | — |
| `story/town_evenings.gd` | 260, 606, 615, 675, 691 | — |
| `story/treasures.gd` | 511 | — |
| `story/tutorial_marker.gd` | 53 | — |
| `story/verdance_ending.gd` | 426, 757, 761 | — |
| `systems/camp/bin_cell.gdshader` | — | 14 |
| `systems/camp/bin_fire.gd` | 99, 138 | — |
| `systems/camp/bin_fire.gdshader` | — | 42 |
| `systems/camp/bot_bay.gd` | 282 | — |
| `systems/camp/camera_bot.gd` | 72 | — |
| `systems/camp/camp.gd` | 276, 343, 350, 358 | — |
| `systems/camp/yard_art.gd` | 510, 544, 923, 1123 | — |
| `systems/decor.gd` | 312 | — |
| `systems/events.gd` | 799, 815, 840, 845, 891, 943, 1066, 1096, 1192, 1254 | — |
| `systems/extras/nursery.gd` | 152 | — |
| `systems/extras/radio.gd` | 313 | — |
| `systems/glim/glim_director.gd` | 172, 264, 289, 385 | — |
| `systems/homeward_director.gd` | 1037, 1316 | — |
| `systems/museum.gd` | 508 | — |
| `ui/ark_bridge.gd` | 54 | — |
| `ui/checklist_card.gd` | 161, 175, 203, 211 | — |
| `ui/codex_screen.gd` | 210, 225 | — |
| `ui/credits_roll.gd` | 255 | — |
| `ui/design_toast.gd` | 119 | — |
| `ui/ending_stats.gd` | 130, 259 | — |
| `ui/event_hud.gd` | 298, 303, 358, 379 | — |
| `ui/extras_panel.gd` | 149 | — |
| `ui/glim_panel.gd` | 130 | — |
| `ui/globe_view.gd` | 565, 743, 751, 1467 | — |
| `ui/goals_page.gd` | 276 | — |
| `ui/goals_panel.gd` | 234, 298 | — |
| `ui/inst.gd` | 241, 247 | — |
| `ui/list_detail.gd` | 803, 828 | — |
| `ui/locker_cats.gd` | 221 | — |
| `ui/lumi_preview.gd` | 141, 152 | — |
| `ui/main_menu.gd` | 840 | — |
| `ui/objective_card.gd` | 316, 337, 351, 415, 865, 912 | — |
| `ui/orbit_emblem.gd` | 25 | — |
| `ui/pause_menu.gd` | 322 | — |
| `ui/photo_mode.gd` | 430, 889 | — |
| `ui/photo_panel.gd` | 353 | — |
| `ui/profile_picker.gd` | 84 | — |
| `ui/prompt_label.gd` | 51, 61 | — |
| `ui/remote_district.gd` | 488 | — |
| `ui/research_node_card.gd` | 73, 83, 91 | — |
| `ui/rocket_picker.gd` | 118 | — |
| `ui/settings_panel.gd` | 268 | — |
| `ui/sound_captions.gd` | 213 | — |
| `ui/system_map.gd` | 149, 1116 | — |
| `ui/telescope_view.gd` | 75, 547, 774 | — |
| `ui/thought_bubble.gd` | 86 | — |
| `ui/to_be_continued.gd` | 120, 186 | — |
| `ui/treasure_shelf.gd` | 357 | — |
| `ui/tunes_picker.gd` | 381 | — |
| `ui/ui_theme.gd` | 303 | — |
| `ui/upgrade_card.gd` | 141 | — |
| `ui/world_banner.gd` | 94 | — |
| `ui/world_picker.gd` | 155 | — |
