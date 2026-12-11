# A0 review 1: the game as it is on `art/direction` (= wt/art-main), 8 Dec

Against `docs/ART_DIRECTION.md`. Frames: `docs/art/review/base/NAME.jpg` (software GL, Low, 960x540; nothing seen on a real GPU).
Five worst per track, worst first. "Bible N" = section of the bible.

Not seen in this tour (the dev flags did not get me there; each track should render its own): the workbench, Bot Bay and Locker
screens open; worker robots at work (`--robots=` drew nothing near the pad in `play_robots`); a flight in the air; animals;
the scoop and pick-up effects in motion. Three tour stops put Lumi on the lake (my coordinates, not a game fault).

## A1 Lumi and workers
1. From the play camera Lumi is a small pale blob: the back has no orange band, no stencil, no readable silhouette detail; the concept's
   helmet-and-body read is lost at play distance. `play_yard_noon`, `play_street_c_dusk`
2. Film close-ups: the shell is toy-clean and evenly speckled; the concept has chips to dark primer at edges and dirt from below. `film_impact_009714`, `film_ark_002590`
3. No glow from Lumi on the ground at dusk and night; she should be the brightest small thing in a dark frame (bible 5). `play_yard_night`, `play_field_dusk`
4. Lumi's contact with the ground: a hard cyan dot under her at day, nothing at night; no soft shadow blob in shade. `play_street_a_day`
5. Workers: nothing to judge. Render Scoopie and Haul Bug at work from the play camera, day and night, and check the livery (shell white,
   graphite, one orange band, amber lamps, no cyan: bible 4, 6).

## A2 Town, ground, junk
1. Rainbow flower murals, billboards and bunting: the loudest objects in every view, off the palette, and they read as generated. Remove or
   replace with plain painted signs. `play_yard_noon`, `far_locker`, `far_bot_bay`, `film_bench_mid`
2. Junk is an even carpet of pale paper squares on pale sand to the horizon; black bags are the only shapes. Wanted: named objects in heaps
   with clear dark ground between (bible 6, target picture). `play_street_b_day`, `lake_day`, `far_pad`
3. Ground: start pad slabs carry a tiling speckle noise; open ground is light sand `#c3a593` where the target is dark damp asphalt `#55453d`. `play_yard_noon`, `play_street_b_day`
4. Walls: brick and stucco textures stretched and at mixed scales; windows and shutters pasted on at angles on the pink building; ivy as
   dark blotches. `play_street_a_day`, `play_street_b_day`, `play_green_wide`
5. Skyline: bright orange-pink towers close behind the yard at dusk fight the sky; far towers should sit in haze at the horizon colour. `play_yard_dusk`, `play_field_dusk`

## A3 Bases, machines, shuttle
1. Far base paving: bulging grey pillows with a cloud-noise texture on orange sand: reads as a different game from the start pad. One pad
   language for all bases. `far_rocket`, `far_pad`, `far_bot_bay`
2. The round rusted sign posts: as large as Lumi, in the camera's line, rust drawn as brown blots on white. Make them small plain stencil
   plates on the machine itself. `far_rocket`, `flight`
3. Cyan holo fence / floor slab round the shuttle and across the far yard: not a material, and cyan is Lumi's. `play_yard_dusk`, `far_locker`, `far_rocket`
4. Locker and Bot Bay: flat teal boxes with pasted fronts; no thickness, hinges, feet, cables or wear; no service-white/orange livery link
   to the shuttle and pod. `far_locker`, `far_bot_bay`
5. Shuttle: clean white with no dirt from the ground up, thin stick gear, no scorch under it, and no shadow contact reading at the far base. `far_rocket`, `flight`

## A4 Light, sky, water, regrowth
1. Dusk and night crush: 44% of `play_field_dusk` is pure black; dusk streets are blue-black with no warm key or lamp pools; night ground
   passes only on the pad. Bible 5 numbers. `play_field_dusk`, `play_street_c_dusk`, `play_yard_night`
2. Regrowth is the game's reward and it is the weakest look: neon lime spikes in even rows on a flat dark-green blotch floor. Wanted: olive
   and moss, clumps and drifts, bare damp soil between, lit by the sun (bible 2, 6). `play_green_day`, `play_green_wide`
3. The white-blossom tree glows at night (unlit leaves) and blocks Lumi. `play_green_night`
4. Day water is khaki-brown and flat; no sky in it, no shore line, floating junk as specks to the horizon. Night water is the best frame in the
   tour: bring day and dusk to it. `lake_day`, `play_street_b_day` vs `lake_night`
5. Day sky: a bare blue gradient with one blurred cloud and a hard dotted moon disc; noon light is flat with no long shadows. The film's
   hazy tan sky is closer to the target than play is. `lake_dusk`, `play_yard_noon` vs `film_impact_008634`

## A5 Effects
1. Three guide signals at once and none amber: white beam with a white ring, a yellow beam with a yellow disc, violet arrows on the ground.
   One amber beam, ring and trail (bible 4). `play_yard_dusk`, `play_yard_night`
2. Violet chevrons on the ground: flat unlit shapes, clipped by the screen edge, reading as a debug marker. `play_yard_noon`, `far_pad`, `lake_day`
3. The beams are wide hard-edged cones visible across the whole town at all hours. Thin, soft, fading near Lumi (bible 8). `play_yard_night`
4. No visible swept trail anywhere in the tour; the cleaned area in `play_green_day` has no edge story from dirty to clean. Show the strip.
5. Pod entry flame in the film: a flat orange gradient cone with a fireball sprite. `film_ark_006910`

## A6 Fauna
Nothing rendered close enough to judge beyond small dark birds on the pad (`play_robots`, readable as specks, fine).
1-5. Render each animal at play distance by day and night and send frames; check against bible 2 (muted naturals), 3.8 and 8 (stillness,
weight). I will review on your first push.

## G7 Screens
1. Subtitle text scrambles into symbols ("so we can 1$/k a0%"): looks like a font fault in every frame it is caught. Whole words only. `play_yard_dusk`, `screen_map`
2. Far-base arrival: title, teal sub-title and a grey line stacked over the scene and over the prompt, low contrast, unreadable. `far_rocket`, `far_bot_bay`
3. Cyan in chrome: goal-card icon ring, hotbar selection, WREN tag, map panel and its button are teal/cyan; the accent is amber (bible 4, 7). `play_yard_noon`, `screen_map`
4. The map: a small holo globe floating over the unpaused world with a light cone, two panels and a subtitle; the planet should be the hero
   on a quiet dark ground. `screen_map`
5. The WREN line sits over the hotbar and bar ("5") and almost on Lumi; the hotbar's two empty slots and thin bar read as unfinished. `play_yard_noon`, `play_street_a_day`

## G8 Film
1. The ark's dome room: flat pastel plastic, toy plants, no materials or light: a different art style from the town it cuts to. `film_ark_002590`, `film_ark_004750`
2. Space shots: pure black with a hard-lit white ship; no key/fill, no planet glow on the hull, windows as black dashes. `film_ark_001510`
3. Verdance from orbit is a brown blotch-noise texture. `film_ark_006910`
4. Landing shots: the camera clips through the pod (half the frame is the pod's side) and Lumi is centre-cropped at the knees. `film_impact_009714`
5. The murals and bunting are in the film's hero shot of the bench; the battery read-out top left is red on tan and unreadable. `film_bench_mid`

## Addendum (travel walk frames, `travel_*.jpg`): screens and far bases, seen after the first send
G7 Screens (these now rank above the list above):
- S1. Workbench and Bot Bay: cyan holo corner brackets and scan lines on see-through glass over a busy, bright world; text is hard to read
  and the world fights it. Graphite panel, hairline, world dimmed and blurred behind (bible 7). `travel_3_bench_rocket`, `travel_botbay_open_9`
- S2. Three accents in one panel: orange selected row, green action button, cyan frame, plus green "You can buy this now!". One amber. `travel_botbay_open_9`
- S3. Three panel styles: workbench (cyan brackets), rocket picker (opaque green-tinted card, teal Fly buttons), Locker (a bar and a card,
  no frame). One panel language. `travel_picker_2`, `travel_locker_open_9`
- S4. Five messages at once: goal card, base task card, prompt, "HEX CLEAN" label and a toast, with the task card over the base's name
  sign. `travel_botbay_robot_9`, `travel_outpost_step_7` (and "Rocket piece: Se%d Stock": a format string on screen)
- S5. The workbench has no picture of the thing being bought; the list is words and a star icon. Show the rocket / robot, lit like the world.
A3 Bases:
- B1. A large glowing teal floor or water sheet beside the far pad at night: the brightest thing in the frame and no known material. `travel_2_station_card`
- B2. Bot Bay: a white box with heavy black outlines and a flat blue trim: reads cel-shaded beside the shuttle. `travel_botbay_robot_9`
- B3. Night at the far pads: paving goes to black blotches; no lamp pools at bench, bay or rocket. `travel_2_station_card`, `travel_locker_open_9`
Good, keep: the landmark yard at Signal Heights (dark wet ground, hazard paint, rusted mast, named junk in heaps) is the closest frame in the
game to the target picture. Use it as the in-game reference for ground and junk. `travel_landmark_8`
