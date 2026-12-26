# Reduced motion in films and wake shows

G210 · Source review of `109226e005` and the changes here. No engine run or captured frames. The timings below are script clocks in seconds. They exclude loading, pause, skips, frame rounding and any extra subtitle reading time. Compare identical saves, languages and reading speeds.

**The largest reversal was the last rocket on an old TV.** Its downward tilt took 7.5 s normally and just 2 s with Reduced motion. It now gets 10 s in that mode. The picture still ends at 20 s. Five flashes on Lumi and four kinds of repeated light changes at wakes also bypassed the setting. The wagon body shook even when the camera stayed with Lumi.

**Three timing differences remain within the films and wakes.** The bell at the Marigold returns early, the street scenes in Bellford take a two-second shortcut, and some landmark shows release their view or crew sooner. The fixes here change only the picture. See the timing notes and the separate opening-film findings below.

## What changed

`autoload/Settings.gd:313–314` makes `calm_light()` true for either Reduced motion or Less flashing. Only Reduced motion changes a camera or a vehicle pose. The tests for movement and for light are independent.

| Source | Both options off | Reduced motion on | Shared clock and result |
| --- | --- | --- | --- |
| `story/vision_scenes.gd:1115–1119` | Tilt down at 7–14.5 | Tilt at 7–17, previously 9–11 | Same ascent, street and 48° → 50° lens. The reduced shot keeps its own original first and last poses. This is a recording, separate from the launch. |
| `story/core_charge.gd:304,362–364` | Ring flashes at 25% and 50%. At 50% the core peaks at 2.4 | No extra ring flash. The core brightens to 1.35 and holds | Both tween legs stay at 0.5 + 1.6. Same 2 s story wait, voice, chime or fanfare and lasting brightness |
| `story/bloom_finale.gd:218` | Ring flashes as Lumi waves | Wave and chirp without the flash | Same beam cue, parked ark and end flags |
| `story/homecoming.gd:590` | Flash as the tray lands | Place the tray and keep its soft glow | Same 7 s placement cue, chime and shelf sequence |
| `planet/planets/tidewell/wind_watch.gd:845` | Ring flashes on a rescue | Reaction and sound without the flash | Identical target order, boat signals and return |
| `planet/sites/wake/act_carousel.gd:147–153` | The bulbs chase at up to 1.15 cycles/s | The growing string uses its settled glow from the start | Last note + 1.5. The broken bulb stays dark |
| `act_lamps.gd:89–109` | One late lamp tries twice and overshoots | One smooth rise to full strength | 2.6 for that lamp. Keep both switch sounds, the final click, the halo fade and material restoration |
| `act_radio.gd:267–298` | Repeated 0.4–0.9 Hz light swell with the tune | One rise and fall over the tune | Same 3.4–7.4 music window in 8.6. The lamp energies are restored |
| `act_robots.gd:178–182,217–231` | The badge goes dark twice | Steady badge, eyes still blink | 1.3 blink. Same beep, heading, visible badge and release for that answer |
| `act_wagon.gd:99–116,221–235` | The body rocks at each cough, then idles with 19 and 23 rad/s oscillations | Body at rest. Keep the coughs, lights, wipers, horn, door and ducks | 8.9 after the act starts. The vehicle fades and each duck reaches its assigned spot |

`player/patch_model.gd:956–957,2059–2060` adds twice the flash value to the ring emission and drains it over half a second. The call only sets that value. The cue beside each call still runs. Sparkles, the beam, tray glow and mood animations are separate.

## Following the film clocks

`story/cine.gd:35–53,210–245` runs a normal camera tween or applies its final pose immediately. The bars slide or fade over 0.6. A hold still counts frames, waits for the current subtitle when requested and honours skip. A still camera alone does not finish a film. The following rows give the normal view, the reduced view and the common continuation. Times for dialogue-driven sequences are the authored holds or their formula.

| Film and source | Normal view | Reduced view | Timing and hand-back |
| --- | --- | --- | --- |
| Opening, `data/intro_shots.json`, `story/intro.gd:1198,1417,1474,1600,2688` | 21 directed shots including the impact | Shot path remains. Shake and seed lift drop out, impact light is capped. See opening caveats | 114.8 authored across the shots, then the same introduction to the yard |
| Quarter charge, `core_charge.gd:289–352` | First close-up, then 11 s garden move | Initial garden framing held | 4.6 + 0.7, garden setup and 10.5 of memory. Cine returns to the world |
| Half charge, `core_charge.gd:357–382` | Glow overshoot and celebration | Steady final glow | 2 s story wait. Same half-charge announcement and milestone |
| Three-quarter charge, `core_charge.gd:387–447` | Fixed view, star crossing | Same crossing | 0.9 + 14, same sky restoration |
| Bloom finale, `bloom_finale.gd:44,154,175–237` | Orbit as the ark descends | Hold the middle view, looking at the parking spot | Sum of translated slots, including a 16 s descent. Same `bloom_finale_seen`, `cradle_park` and first credits |
| Verdance ending, `verdance_ending.gd:83–96,528–551,661–667,724–738` | Five shots or the onward sequence | Midpoint per shot. The onward globe stops turning | 45 base for the five shots. Onward follows its own parts. Restore hour and camera and record the applicable ending |
| The ark answers, `cradle_answers.gd:108–154` | 14 s move, then 9 s pan after the fifth line | One wide frame for ark and worlds | Ark still arrives in 14. Transmission advances by line slots and current subtitle, then ends as usual |
| Homecoming, `homecoming.gd:117–135,195–210,294–313,401,443,573,648,705` | Climb and worlds on the full route, then dock, tray, shelf and window | Held views, no globe spin. `finish/homecoming_worlds.gd:58,86` uses the midpoint | Same per-route line timing. Shelf slot 8.2, final quiet 3. Land Lumi, restore controls, record completion and unlock. Replays owe no second credits |
| Telescope, `story/star_peek.gd:123–146` | Zoom 34° → 15° over 2.2 | 15° from the first revealed frame | Iris opens over 0.6 within the 7 s watch, then closes over 0.6. Early close still works |
| Title loop, `ui/title_cinematic.gd:58,125,143,186` | Moving camera and hopper flash | Close framing without bob or flash | Same looping title. Less flashing alone still reaches the ring flash |
| First seed, `story/first_seed.gd:206–215,236–311` | Camera turns 1.6 radians | Same turn and letterbox motion if forced | Same translated slots, seed unlock and planting hand-back. Dormant while `player_planting` is off, as recorded in [the earlier audit](reduced_motion.md) |

## Chapter films and returns

File names in this table are relative to `planet/planets/<world>/` except for the parcels. A final frame below means the end of each camera movement. Visible actions continue, including the lamps coming on, the water opening and the train arriving.

| Film and source | Normal view | Reduced view | Timing and hand-back |
| --- | --- | --- | --- |
| Ochre lamps, `ochre_lamp_switch.gd:89–177` | Yard push and rising sweep over the mine | Hold the yard and high mine views | 0.8 + 0.6 + 1.6 + 3.2 + 15 + 5. Each base still lights as the wave arrives |
| Load 42, `ochre_last_haul.gd:604–654` | 20 s pullback | Midpoint held | 0.7 + 0.6 + 1.8 and 5 per line. Same garden count, delivery, restored visibility and reward |
| Old photos, `moments/ochre_moment_photos_view.gd:66–115,254` | Daylight move or night fade | Always change lens under the fade | The transition takes 1.85 in daylight and 1.5 at night in either mode. Capture old and new, show for 1.1 + 3 + 5.5 + 1.4 then 3.2 |
| Tidewell harbour, `harbour_answer.gd:96–189` | Push in over 16 | Static tower view | 0.8 + three 0.9 pulses + 0.45 per replying site + 2 + 4.2 per remaining line. Rings expand and fade, separate replies rise once and stay 12 |
| Wind watch, `wind_watch.gd:114–153,240–257,435,728–747,845` | Player turns the beam. Boat lantern blinks | Same control, steadier beam and signals, no ring flash | Player-paced. Save each return. Morning sets the full group count and ends the film even on skip |
| Marigold scope and dive, `lost_scope.gd:633,683`, `lost_dive.gd:151,333,555,588,636` | Iris, current and hook sway | Shade instead of iris motion, still glass and less sway | Player-paced. Easier alignment can change time to success. Same targets and recoveries |
| Marigold bell, `lost_bell.gd:52–73` | Glide out and back | Two cuts | **Different automatic ends**, about 7.4 and 5.8. Both give back the previous camera |
| Rime tracks, `tales/tracks.gd:573–621` | 9 and 15 s moves | Final frames | Opening holds 0.7 + 1.6 + 6.2 + 0.6 + 0.8, then 6.4 per later line and 0.7 under black. Record the shelter, place Lumi and open the note |
| Lake, `tales/lake.gd:1152–1225` | Move between ice views | Final frames | 6.1 lead, 3.4 + 2.6 per line, then 2 + 0.6. Record the lake voice and restore sky |
| Hall, `tales/hall.gd:893–944` | 13 and 21 s moves | Final frames | 0.7 + 0.5 + 2 + 7.5 + 0.8 + 3, then 7 per later line and 2.5 + 0.7. Feast recorded, hour restored, guest book opens |
| Long night, `tales/long_night.gd:552–589` | Look up over 19 | Final frame | 0.7 + 0.5 + 2.2 and 5.2 per line. Count dawn, restore sky and read the notebook |
| Anvil Engine Nine, `engine_nine.gd:1666–1710` | Move over the turntable and gardens | Final frame | 0.7 + 0.6 + 2.4 and four 5.4 holds. Same closing and return |
| Night Shift, `night_shift.gd:1396,1426–1501` | Moves between streets and a window that blinks twice | Held frames and steady window | 28.1 of holds including the opening 0.6 and two 0.4 + 0.65 pairs. Same lever and power |
| Home Light, `light_scene.gd:33–89,189` | Rise, close-up and pullback where clear | Held frames | 35.3 of holds including five rings at 2.3 each. Set full light and restore sky even on skip |
| Ochre trees, Tidewell lens, Rime moss, Anvil ice, `story/parcels/work.gd:156–225` | 17 s camera move | Final frame | Each has 0.6 + 1.4 + three 4.6 holds after waiting for quiet. Payment is already final |
| Pan Light fitting, `story/parcels/tidewell_lens.gd:341–349,379–398` | 5.2 s lens move | One view fits glass and rings | 5 + 4.6. The parts still spin into the raised lens over 2.6. Check close-up comfort during fitting |

### Restoration films

These are the 34 authored shots across the five 100% films. The shot clocks still drive the scenery when the camera stops.

| Source | Normal view | Reduced view | Clock and result |
| --- | --- | --- | --- |
| `story/finish/verdance_finish_set.gd:850–878`, `verdance_finish.json` | 5 moves including the rise and reflection | End position, aim and field of view | 42. One light to the whole city |
| `story/finish/ochre_finish.gd:356–387`, `data/planets/ochre/finish_shots.json` | 9 moves, glint | End frames, no glint | 49. Same water and sundown |
| `planet/planets/tidewell/finish_set.gd:742–756`, local `finish.json` | 6 views crossing the surface | Hold 85% of the reef move, 60% elsewhere | 46.5. Same restored coast and watch |
| `planet/planets/rime/rime_finish.gd:233–237,1335–1342,1375,1410–1426`, `data/planets/rime/finish.json` | 6 moves and optional pad rumble | End frames, no rumble | 48. Return under black to the open water |
| `planet/planets/anvil/finish_scene.gd:60–82,1414–1420` | 8 eased moves | End frames | 45. Same clear sky, closing line at 40.6 |
| Restoration summary, `story/finish/look_back.gd:306,366,582,638` | Turning globe, totals count up | Stationary globe, final totals at once | Same row reveals and input gate. Continue or replay remains player-paced |

### Old televisions

The sets below use `data/visions.json` and each later planet's `visions.json`. Every picture has the same 20 s clock, with at least 1.6 to tune in and 1.3 to switch off including the last 0.3. `story/vision_player.gd:129,183,207,271–295,317–325` sets the screen and scene options separately. `story/vision_tvs.gd:557–605` keeps the first discovery on opening and handles WREN's line after viewing. Replays retain the same record.

| Planet | Scene IDs without planet prefix |
| --- | --- |
| Verdance | sea, ferns, birds, town, leaving |
| Ochre | river, snails, lamps, tea, convoy |
| Tidewell | reef, turtles, bell, ferry, mangroves |
| Rime | heart, lake, snow |
| Anvil | bridge, meadow, lanterns, hands, office |

- `story/vision_scenes.gd:124–127` reduces the camera glide from 0–100% to 35–65%. There is still a slow drift. Special views include `story/visions/anvil_bridge.gd:516`, `anvil_hands.gd:470`, `anvil_lanterns.gd:554`, `rime_heart.gd:277` and `tidewell_bell.gd:184,537`.
- In `leaving`, sampling camera pitch and field of view every 1/240 s for 20 s gives the peaks below. First and last reduced poses agree before and after. The rocket rises before the new descent starts.
- Still Broadcasting uses a different player, `story/tv_broadcast.gd:14,233–239,275`. Its six drawings advance normally or hold their middle poses, with six 3.6 s slots and extra reading time. Either way, the controls return at the end.

| Leaving | Peak absolute pitch rate | Peak field-of-view rate |
| --- | ---: | ---: |
| Ordinary | 2.41°/s | 0.40°/s |
| Earlier reduced | 9.15°/s | 1.50°/s |
| Revised reduced | 1.83°/s | 0.30°/s |

## Building films

`systems/late/late_works.gd:432–493,512–522` reads `film_cams()` from the twelve models under `planet/late/`. The normal arm sweeps from −0.1 to +0.1 radians and shortens from 103% to 97%. The reduced arm stays put. Each of the 36 stages still raises the new part from 2% to full height, restores the sky, hardens the structure, clears the player and calls `_after`. The last column adds 0.5 + 0.4 + 0.45 to each stage's shots in both modes.

| Planet | Work | Shot seconds by stage | Including holds |
| --- | --- | --- | --- |
| Ochre | The Night Sun | 7 / 8 / 8 / 12.5 | 8.35 / 9.35 / 9.35 / 13.85 |
| Ochre | The Palm House | 8.4 / 11.2 / 9.4 | 9.75 / 12.55 / 10.75 |
| Ochre | The Long Slide | 12.5 / 12 | 13.85 / 13.35 |
| Tidewell | The Rain Tree | 7 / 8 / 11.5 / 12.5 | 8.35 / 9.35 / 12.85 / 13.85 |
| Tidewell | The Reef Hall | 8.8 / 9 / 9.2 | 10.15 / 10.35 / 10.55 |
| Tidewell | The Kite Flight | 12.5 / 12.5 | 13.85 / 13.85 |
| Rime | The Winter Wheel | 7 / 8 / 8 / 12.5 | 8.35 / 9.35 / 9.35 / 13.85 |
| Rime | The Warm House | 8.6 / 8.6 / 9.2 | 9.95 / 9.95 / 10.55 |
| Rime | The Ice Run | 12.5 / 12 | 13.85 / 13.35 |
| Anvil | The Great Orrery | 7 / 7.5 / 8 / 12.5 | 8.35 / 8.85 / 9.35 / 13.85 |
| Anvil | The Hanging Gardens | 8.6 / 8.8 / 9.4 | 9.95 / 10.15 / 10.75 |
| Anvil | The Long Wire | 12.5 / 12.5 | 13.85 / 13.85 |

The later ride is interactive. `systems/late/late_ride.gd:590,616,631–644` removes the extra pullback, 6° speed zoom and camera roll. Tracking the bends and keeping the eye over a banked track still move the view. The landing hand-back is shared.

## Landmark wakes

`planet/sites/hub_purpose.gd:424–440` records the wake and sets the base level **before** the show. The 0.25 shake request still goes out. `planet/sphere/sphere_cam.gd:226–233,605` checks Reduced motion at the camera. `planet/sites/hub_landmark_node.gd:145–158` brings up the work lamps over 2.6 in both modes.

`planet/sites/wake/wake_moment.gd:93–111,169–219,229–264` overlays each entry in `data/wakes/<planet>.json` on its landmark kind. Three physics steps precede the acts. **Normal** completion waits for the last act, sting and view. **Reduced** completion waits for the last act and sting with the play camera untouched. The normal view below is 1.6 out + the authored hold + 1.3 home in `wake_view.gd:8–11,108–124`. It can be declined or interrupted by steering. Crate and wagon can extend a short hold. The listed holds already cover those extensions.

Times start after the three physics steps. Each @ marks an act start. The last column gives the end of each act, in the same order, in **both** modes except for crew as described below. A normal view that lasts longer can delay `over` and the first chat attempt 1.5 later. For example, Old Ferry Dock has 9.7 with a full view versus 8.9 without it. At Bench Cut the bell lasts until 8.1 either way.

| Base | Action and start | Normal camera ends | Acts end |
| --- | --- | ---: | --- |
| Ochre · The Fallen Wheel | carousel @0.6 | 8.7 | 9.066 |
| Ochre · Spring Terraces | spray @0.5 | 8.4 | 8.1 |
| Ochre · Bench Cut | bell @0.7 | 7.4 | 8.1 |
| Ochre · Mirror Field | beam @0.55 | 8.6 | 6.55 + mount |
| Ochre · Truck Stop OH-7 | lamps @0 | 8.6 | 6 or 8.35 |
| Ochre · Slag Dunes | horn @0.9 | 8.4 | 8.09 |
| Ochre · Sun-Glass Flats | radio @0.6 | 8.8 | 9.2 |
| Tidewell · North Quay | spray @0.6 | 8.5 | 8.2 |
| Tidewell · Corran Rig | birds @1.2 | 9.5 | settled or 13.2 |
| Tidewell · The Ore Barge | horn @0.5 | 7.9 | 7.94 |
| Tidewell · Coral Reach | radio @0.6 | 8.1 | 9.2 |
| Tidewell · Bell Moorings | bell @0.9 | 8.7 | 9 |
| Tidewell · Pim's Hill | lamps @0, spray @2.1 | 9.7 | 3.8, 9.7 |
| Tidewell · Old Ferry Dock | crate @0.7 | 9.7 | 8.9 |
| Tidewell · Kelp Shallows | bunting @0.9 | 7.6 | 6.25 + rig |
| Tidewell · Tern Rocks | beam @0.7 | 8.5 | 7.1 + mount |
| Tidewell · Sunk Pier | lamps @0, horn @2.5 | 7.4 | 4.1, 8.43 |
| Tidewell · Far Rig | lamps @0, birds @3.1 | 10.1 | 4.9 or 7.25, settled or 15.1 |
| Rime · Thaw Springs | spray @0.6 | 8.3 | 8.8 |
| Rime · Derrick Nine | crate @0.4 | 8.7 | 8.6 |
| Rime · Lantern Lake | beam @0.4 | 8.4 | 6.8 + mount |
| Rime · Melt Works | horn @0.5 | 9 | 8.8 |
| Rime · The Borehole | lamps @0 | 8.4 | 5.2 or 7.55 |
| Rime · Glasshouse Ridge | sprout @0.5 | 8.1 | 6.9 and planted |
| Rime · Weather Hut | bunting @0.9 | 7.5 | 6.55 + rig |
| Rime · Ferry Cut | lamps @0, beam @2.2 | 9.5 | 4, 7.8 + mount |
| Rime · Pipe Bend | bunting @0.6, robots @3.3 | 8.5 | 5.95 + rig, crew |
| Rime · Relay Ridge | radio @0.5 | 8.8 | 9.1 |
| Rime · Snowcat Depot | wagon @0.35 | 9.7 | 9.25 |
| Rime · Cold Store | bell @0.5 | 7.5 | 7.9 |
| Rime · Mess Hall | birds @0.65 | 9.3 | settled or 12.65 |
| Rime · Ice Road Halt | lamps @0, wagon @1.8 | 11 | 3.7, 10.7 |
| Rime · North Shaft | lamps @0, robots @2.5 | 8.8 | 4.6, crew |

### What affects the wake timings

- `act_beam.gd:40–79,120–142` adds mounting time and 0.9 for a raised temporary head. The beam makes one full turn. Its haze thins near the camera. `act_bunting.gd:66–87,168–196` adds the rigging wait. The two-line estimates use a 0.35 stagger and 2.6 to settle. Fewer usable anchors shorten that.
- `act_lamps.gd:57–58,169–174,204` uses the longer time when a late lamp is available from the viewing angle. A normal lamp still blooms briefly as the wave passes at lines 80–81. The changed late lamp keeps the original switch timing. Truck Stop, Far Rig and The Borehole permit it. The remaining lamp shows explicitly disable it.
- `act_birds.gd:84–90,220–243` waits for the birds or its 12 s cap. `act_sprout.gd:45–54` finishes after 6.4 and planting. `act_spray.gd:84–85,105–110` adds 0.6 for an arm. The table assumes each named landmark and its intended props are present.
- `act_bell.gd:152–161,517–521` settles 3.2 after the last strike. `act_horn.gd:64–97` uses its toot and ring tail. The three bare horns and the Melt Works stack skip the separate pipe with a moving lid. Crate descent, spray, bell swings, flag raising, plants, ducks and birds carry the action in both modes.
- `act_robots.gd:13–17,72,110–119` substitutes a 0.9 nod for a 0.95 hop or 1.1 spin before calculating release. Thus an affected bot can resume 0.05 or 0.2 earlier. The 1.3 blink and its release are unchanged. For equal release times, save the original answer duration before choosing the pose. Test empty crews and the late responder separately.
- Snowcat Depot and Ice Road Halt use six and three ducks respectively. `act_wagon.gd:112–115` writes the row transforms independently of the rocking body. The 8.9 act length and duck order stay the same.

### Anvil

All 19 entries have a line and chat, with no camera takeover. The local machine can wait for its rebuilt base and a clear screen. These are the show times once started. Both settings run the same mechanism in world space with the normal play camera.

- A uses `planet/planets/anvil/fun/machines_a.gd:59–71,170–185,195–231,284–306`. The table takes the latest parallel step end in `data/planets/anvil/fun/machines_a.json`. The rig restores its previous state and clears busy.
- B uses `machines_b.gd:53–69` and each `_wake_N` in `machines_b_rig.gd`. Its declared interval clears busy at lines 52–57. A first pull is a separate action with a separate reward.

| Site | Rig | Seconds, both | Wake cue |
| --- | --- | ---: | --- |
| 1 · Coilworks | A | 10 | The crane at Coilworks lifts its first coil. |
| 2 · Furnace Row | A | 7.5 | The canteen sign lights up at Furnace Row. |
| 3 · Tipple Junction | A | 7.6 | The signals at Tipple Junction turn green one by one. |
| 4 · Slagback Quarry | A | 9.2 | The winch at Slagback Quarry hauls a load out of the pit. |
| 5 · Stillwater Towers | A | 8.2 | Water flows into the basin at Stillwater Towers again. |
| 6 · Barge Cut | A | 9.2 | The ore chute at Barge Cut opens again. |
| 13 · Bucket Bend | A | 9 | The big wheel at Bucket Bend dips into the canal. |
| 11 · Raincatch | A | 8.63 | Rain spills from cup to cup at Raincatch. |
| 12 · Kiln Street | A | 8.7 | All three kilns at Kiln Street are warm again. |
| 10 · Switchback Yard | A | 9.75 | An iron ball rolls down the tracks at Switchback Yard. |
| 17 · Roundhouse End | B | 9.6 | The turntable at Roundhouse End swings the engine round. |
| 16 · Blackglass Cut | B | 8.2 | A streak of light crosses the glass at Blackglass Cut. |
| 18 · Pipe Orchard | B | 9.6 | A fine mist falls from the pipes at Pipe Orchard. |
| 14 · Twin Flues | B | 8 | Lights run along the bridge at Twin Flues. |
| 15 · Ribbon Mill | B | 8.6 | A ribbon of steel unrolls at Ribbon Mill. |
| 9 · Tallstack | B | 9.8 | Light climbs the tower at Tallstack. |
| 19 · Lantern Court | B | 10 | Paper lanterns drift above the roofs of Lantern Court. |
| 7 · The Pour | B | 8.6 | Three stoves at The Pour let off steam. |
| 8 · Old Smelt | B | 9.6 | Vines climb the old steel frame at Old Smelt. |

The streak at Blackglass Cut travels for 6 and fades for 2.2. Twin Flues lights the bridge in order over 3.2. The Roundhouse turntable carries the engine through a full turn while the player camera stays put. Check those three in close view. The vine shake at `machines_b_rig.gd:1046–1052` belongs to a later use of the stand, outside the wake.

### Verdance street scenes

Verdance has no regional wake file. `planet/bellford/street_wakes.gd:373–394` stores the spot before playing, sets a 45 s default gap and schedules the line independently. `street_scene.gd:97–110` goes straight to the built scene for 2 s with Reduced motion. The normal duration and sound callbacks live in the individual routines.

| Scene | Normal seconds | Reduced seconds | Source |
| --- | ---: | ---: | --- |
| Pigeons | 9.05 | 2 | `street_scene.gd:219–236` |
| Hydrant | 9 | 2 | 374–396 |
| Traffic light | 9 | 2 | 438–463 |
| Gramophone | 10.4 | 2 | 539–574 |
| Washing | 8 | 2 | 654–678 |
| Cat | 9 | 2 | 730–761 |
| Shutter | 8 | 2 | 862–879 |

These retain the location and chatter but shorten the playing flag and skip the action sounds. Less flashing alone still allows three amber blinks at lines 439–447. To preserve the story, separate sound and release times from the motion. In particular test the traffic light with and without a waiting Scoopie. The still path must never stop a bot without releasing it.

## Remaining timing and opening-film checks

**Marigold.** Let the bell view finish without pressing a key. At `planet/planets/tidewell/lost_bell.gd:59–66` both modes start the return after 1.6 + 4.2. A full step on the next reduced picture consumes the entire 1.6 return. Replaying the loop with fixed deltas gives the following predictions.

| Frames/s | Normal end | Reduced end |
| ---: | ---: | ---: |
| 15 | 7.467 | 5.867 |
| 30 | 7.400 | 5.833 |
| 60 | 7.417 | 5.817 |
| 120 | 7.392 | 5.800 |

A separate timing fix should reserve `_home` for a requested return, compute automatic return from elapsed time and advance `_way` by `delta / GLIDE_S` in both automatic paths. For reduced motion display the bell for positive progress and home at zero. Preserve an immediate reduced return on explicit press. Test pause and the full natural end as well as `tests/test_planet_film_motion.gd:314–332`, which forces a return on the second frame. Altering only the time threshold would leave the mixed manual and automatic state in place.

**Landing and the ship.** These are observations for the opening and flight owners. The recording fix does not change them.

- `story/intro.gd:479–493` extends each shot to fit the lines. `story/space_stage.gd:820,1315–1323,1630–1646` already quiets alarms and shake. At `intro.gd:2688–2689` the voice still triggers a ring flash. The shudder is suppressed inside `player/patch_model.gd:943,994–998`. Guard only the flash, leaving the voice and head movement.
- `story/cradle_ship.gd:732–751` is shared by the opening and later visits. Its navigation light still jumps from 1 to 6 for 0.12 every 1.6. Where alarm or thrust is active, pulse and engine terms still oscillate at 9, 23 and 31 rad/s. Hold the pulse at 0.5, nav at 1 and the extra sine terms at zero when `calm_light()` is true. Keep alarm colour, base thrust and power. Check the hull and ring materials on an actual display.
- `planet/sites/hub_hop.gd:335–342,1000–1062,1606,1698,1929–1953` already suppresses the failed-flight shake, boarding motion and the 0.66 impact slide on a diversion. Thus the flight can hand back sooner. Both paths still step off and emit the destination. This is separate from the timed films. Compare the normal route and a diversion, with the landing pad unobstructed.

## Verification

The source checks compared setting branches, end callbacks and wake tables. A numerical replay of Leaving used 4,801 samples per path. At the 11 sample times in `tests/test_vision_sets.gd:36–47,83–85`, eye travel is 3.36 m normally and 1.63 m with the revised reduced view. A second 240 Hz model covered all four combinations of the two settings. The old late lamp peaked at 1.2. The revised calm lamp never dimmed on its way to 1.0. Peak wagon roll and lift were 1.07° and 6 mm normally and zero with Reduced motion. The badge stayed lit and a tuned radio at 0.75 Hz held its middle level through the steady part of the tune under either light guard. These are calculations from the scripts. Godot, GUT and visual checks are still pending.

For a drawn pass, run the same sequence with both options off, Reduced motion only, Less flashing only and both on.

1. For each film above, capture the first and last picture, time the unskipped sequence, then pause and skip on repeat. Compare the line order, visible target, flags, return camera, input, sky and replay behavior. On Leaving, inspect the rocket at 1–6 s and the move down at 7–17.
2. At each wake, stay still first. Repeat while steering away, opening the map and reloading after activation. Compare the wake record and rewards once, props, released crew and the next spoken line. At the two wagon stops verify the duck rows. Listen for the switch attempts, radio tune and beep with steady lights.
3. Run the existing `test_calm_films`, `test_calm_light`, `test_planet_film_motion`, `test_vision_sets`, `test_core_charge`, `test_homecoming`, `test_wakes`, `test_wakes_bases`, `test_wake_camera` and `test_wake_details` suites. Add a full-duration bell check when separating its return clock. Run both Anvil machine suites for the wake and subsequent interaction.
