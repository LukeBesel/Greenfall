# A0 review 2 (8 Dec, about 02:45 UTC): the tracks' first pushes

Judged from each branch's OWN boards (paths below are in that branch), against `docs/ART_DIRECTION.md`. My tour on the new main line
(357f8d9) is rendering; branch-by-branch tours follow in review 3. Software GL, Low. Worst first inside each track.
Shas: lumi e3c2bf2, town 648faec, bases 4e9e6a1, light a01f1a9, fx 190631f, fauna ae194f3, screens 897102d, film 41f3798, guide 74228c2,
environment 23a044b, robot-life 6e2975d, junk 42a8fe8, landmarks 740e16f, launch 0844559.

## Across tracks (for the main session to settle)
X1. **Clean ground is lighter than dirty ground.** Town now makes dirty ground dark and damp (right); regrowth level 1 is pale sand with
    grey blotches (`art/light docs/art/regrowth_board.jpg`, row 1). After a sweep the ground must be dark damp earth, then moss. A2 and A4
    must share one ground ramp: dirty asphalt -> swept dark earth -> moss -> grass. Today the reward reads as a desert.
X2. **The murals are still everywhere and one track is adding to them**: `art/landmarks docs/art/landmarks_in_game.jpg` shows the flower
    billboards at full saturation in 4 of 6 frames, one with "REBUILD. REPLANT. REJOICE". Town dulled its copy (`town_stage1_streets.jpg`)
    but they are still the loudest thing. Decision needed: remove them all (my call), or one faded, peeling ghost sign per town at S < 0.3.
X3. **The cyan fence / floor glow** is still in bases, workers, launch, landmarks and film frames (`bases/stage1_far.jpg` row 1, `workers_a1_stage1.jpg`,
    `launch/takeoff_board.jpg`, film sheet frame 118). fx replaced the hex curtain with a thin amber line (`fx_scene_before_after.jpg`):
    good; the same must happen to the yard outline and the teal sheet by far rockets, whoever owns them.
X4. **Violet arrows and the white beam** are still in every track's frames. game/guide owns it now; nothing to review yet in colour.

## G7 Screens (`docs/qa/screens/style_b.jpg`): approved direction, three fixes
1. Style B (painted plates, amber action) is right. Keep going. The world behind an open screen is still at full brightness: dim it 50%
   and blur, or the plate edges fight the junk.
2. Cream is doing three jobs (title tag, selected tab, selected row). Selected row: graphite with an amber left bar; cream only for text.
3. The item picture is a 40 px icon in a circle. Give the detail pane's empty middle to a lit picture of the part on Lumi or the machine.
4. Price chips: two styles (amber number when affordable, white when not) are not explained; "LOCKED" chips are louder than the names.
5. HUD: the goal card's icon ring is amber now (good); the hotbar's empty slots still read as broken tiles: hide what is locked.

## A3 Bases (`docs/art/bases/stage1_far.jpg`, `stage1_yard.jpg`): the best push of the round
1. One pad language, service-white Locker and Bot Bay with a warm lit interior: this is the bible. Keep.
2. The teal glowing sheet beside the rocket is unchanged (row 1). Remove.
3. The corrugated container wall of the Bot Bay is a flat stripe texture with two orange squares: give it ribs with depth and a door you can read.
4. Locker leans in the Bot Bay view (row 4, left): looks dropped, not installed. Feet on the slab.
5. Arrival text stack over the scene is unchanged (screens/guide own the text; bases own the sign: make the name sign carry it).

## A1 Lumi and workers (`docs/art/lumi_a1_stage1.jpg`, `workers_a1_stage1.jpg`)
1. Back view with orange band and LM-1 plate, ground glow: done as asked, approved. The band is a flat untextured strip: chip its edges.
2. Workers read as honest machines in the line-up (bucket, forks, wheels): approved. In play they are 30 px and lost in the junk: give each
   one amber beacon on a mast (the only light), and a darker graphite chassis so the white body separates from white litter.
3. Workers' "eyes" are four white dots per robot: reads as a toy face. Two amber work lamps, off when parked.
4. The six Locker designs: fine as Lumi-only colour, but Pixel (red) and Sprout (green) at S > 0.7 break section 2. Mute all six shells to S <= 0.45.
5. Shell still evenly speckled: wear belongs at edges and low down.

## A2 Town (`docs/art/town_stage1_streets.jpg`, `town_stage1_clean.jpg`)
1. Darker damp ground with puddles in the street view: right direction, approved. It stops at the street: the shore lot and yard edge are still sand.
2. Litter is thinner but still pale squares; art/junk's drift work (`junk/litter_board.jpg` after) is the answer: merge it early.
3. Murals and bunting: see X2.
4. Brick at the yard (row 3): a pebble-dash noise at a huge scale. One brick scale, 21 cm.
5. Ivy is dark angular blotches (`light_board` town edge, `landmarks_in_game` frame 6): cards need leaf shapes and light.

## art/junk (`docs/art/junk/litter_board.jpg`): approved
1. Drifts with bare ground between, named objects on a mound: this is the target's junk. Ship it.
2. Ground under it is still orange sand `#b87a55`: needs town's dark ground (X1).
3. Shadows of flying litter are large dark discs on the ground with nothing above them in view: tie or remove.

## A4 Light and regrowth (`docs/art/light_board.jpg`, `regrowth_board.jpg`)
1. Regrowth after: grass a little less lime, still even spikes on a flat green floor; trees are pink-blossom lollipops at S > 0.6. The reward
   still looks like a different, cartoon game. Wanted: clumps and drifts, olive, bare soil, 3 tree species in muted natural colour, light through leaves.
2. The holo sign with a glowing white sun in the cleaned field (levels 4-5): not a material, the brightest thing in frame. Remove or make it a small painted stake.
3. Level 1: see X1.
4. Dusk and night yard: lifted a little, crush better; still no warm lamp pools and the night town wall is flat blue. Lamps on, windows on.
5. Town edge noon: flat, no long shadows, sand at 200+ value. Move the default hour to mid-morning (bible 5).

## art/environment (`docs/art/local_air_board.jpg`, `rain_board.jpg`): not opened this round; review 3.

## A5 Effects (`docs/art/fx_scene_before_after.jpg`, `fx_pickup`, `fx_hex`)
1. Hex curtain -> thin amber line: approved.
2. The white beam with a white floor flare is still the brightest thing in frame and reads as a lens fault across the HUD. With game/guide: amber, thin, soft.
3. "STREAK x1 +3%" floating text over Lumi: arcade language in a calm game. Drop it or fold it into the cube count.
4. Still no swept trail. This is the one effect the game needs most (bible 8).

## A6 Fauna (`docs/art/fauna_stage1.jpg`, `fauna_stage1_play.jpg`)
1. Flat-shaded, saturated toy animals: the cat and fox are one orange `S > 0.8`, the fish are black blobs, the frog is glossy plastic. Muted
   natural coats with a darker back and lighter belly, matt.
2. The rubber duck and the mallard decoy float beside real fish: pick one world. Ducks as junk are fine; then they are junk, not fauna.
3. The rabbit seen from behind is a brown ball with a white dot. Ears and haunches must read at play distance.
4. At play distance animals are 10-15 px: fine, keep them few and still. One animal in view is an event; five is a zoo.
5. The cleaned yard in the play frames has mown lawn stripes: not fauna's, but tell A4 (flat striped green floor).

## art/robot-life: board not opened this round; review 3.

## art/landmarks (`docs/art/landmarks_in_game.jpg`)
1. See X2: the board's hero frames are the murals.
2. The mast / rocket tower is clean white with no dirt and no base detail; it is the tallest thing in town and should be the most worn.
3. Big Wheel: good silhouette, right kind of history. The gondolas are identical grey-brown blobs: two or three faded paints, one missing.
4. Paving at the wheel: grey pillows with lime grass spikes in every gap, evenly. Weeds in clumps at edges.
5. Night frames: readable. Keep.

## art/launch (`docs/art/launch/takeoff_board.jpg`): approved with two fixes
1. Warm plume with a run-up and low camera: bible 8, approved.
2. Pad dust is a white disc with a hard edge; make it warm grey and let it roll outward.
3. From the air the sea is a khaki noise sheet (A4's water) and the litter field is confetti (junk): the launch shows both at their worst.

## G8 Film (`docs/art/g8_film_sheet.jpg`)
1. The dome room (frames 8-34, 44-48) is unchanged: flat cream plastic, toy sprouts. It is 25% of the film. Give it the game's materials: graphite
   frames, shell-white lockers with wear, real soil trays, one warm lamp, the planet's bounce light.
2. Space shots: a planet limb is in (good); the ark is still evenly lit white with no shadow side.
3. WREN's line breaks into symbols at "I will find you" (frames 62-64). The bar's scramble is gone in play; in the film use the line cutting
   out ("I will find y-") and the sound, not symbols.
4. Frame 118 (hand-off to play): cyan rings round the pad, a beam, the goal card and prompt all arrive at once. One thing.
5. Pod interior frames 50-54: a pink ball robot and a cream cone: no livery, no detail. If it stays on screen 4 s it needs the pod's materials.

## game/guide (`docs/qa/guide/steps_night_after1.jpg`): not opened this round; review 3 with a rendered walk.
