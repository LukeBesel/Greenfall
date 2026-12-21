# A0 review 3 (9 Dec, about 05:00 UTC)

Two sources, kept apart: (A) my own tour on the main line `claude/kind-wright-rhxixd` @ 607940f (frames: `docs/art/review/r3/main_607940f_board.jpg`;
software GL, Low); (B) the tracks' newest boards on their branches (paths are in that branch). Shas: lumi d3b60ba, town 2e32885, light a2d6c91,
fx cba95b9, fauna 40203af, screens 012baeb, film 887799f, guide 50fd815, bases cd98336, launch 09ae9a1.

## A. The main line today: almost none of the approved work is on it
What a player of main sees at 607940f is still the 8 Dec game, except Lumi (band, LM-1 plate, wear: in and good) and the "LEVEL 5" label.
Still on main, each already fixed on a branch:
1. Flower murals, billboard and bunting in the yard, at dusk and at the far base (`play_yard_noon`, `play_yard_dusk`, `far_bot_bay`). Fixed: art/town.
2. Lime spike grass on a flat green floor, pink lollipop tree, white leaves at night (`play_green_day`). Fixed: art/light on art/town's ground.
3. Khaki-brown water (`play_street_b_day`, `lake_day`). Ruled 9 Dec (bible section 2); art/light applies.
4. Cyan fence along the yard and shore, teal sheet at the far pad, violet arrows, white beam and ring, yellow CD beam (`play_yard_dusk`, `far_rocket`).
5. Far base: noise-pillow paving on orange sand, teal box Locker and Bot Bay, giant round rusted signs (`far_bot_bay`). Fixed: art/bases (18 commits unmerged, 26 h old).
6. WREN's line still scrambles into symbols on main (`play_street_d_night`: "so we can t0\k %@"; film: "Still +o g+een down ther/@ +umi"). Reported as removed.
7. Old cyan-ring goal card and teal hotbar: the painted-plate screens are not on main.
8. Night and dusk: dusk yard is better (ground 49, crush 0.85%); night has no lamp pools.
**Ask to the integrator:** the look the owner will judge is whatever is on main. Merge order by visible effect: town (murals, ground) -> light (regrowth,
water, sky ruling) -> bases -> screens -> guide/fx (one amber guide) -> fauna. I will tour main again after each art merge.

New on main, to check: at tour stop `play_street_a_day` (Lumi placed 40 m east, 30 m north of the pad, yaw 60) the camera now sits inside a
wall: brick and a black void fill the frame (8 Dec: a pink facade in the open). A dev placement, but if a building moved onto walkable ground
there, G3's `--city-walk` should say so.

## B. Branch boards, worst first

### G8 Film (`docs/art/g8_film_sheet.jpg`): no visible change since review 2
1. The dome room is still flat cream plastic with toy sprouts (my render on main agrees: `film_window`). It is the first thing a new player sees
   after the title. This is now the weakest art in the game.
2. Symbols in WREN's lines in the film (two lines). Cut the line short instead.
3. Space shots: ark evenly lit, no shadow side. Hand-off frame 118: cyan rings.

### game/guide (`docs/qa/guide/steps_day_newart.jpg`)
1. One beam at a time: achieved, approved. It is still a white beam with a white ring, and the arrows are still violet. Amber (#ffb342), thin, soft.
2. The beam is drawn in front of the HUD-height skyline as a hard-edged column to the top of the frame: fade it out by 25 m up.
3. Frames still show the scrambled WREN line and murals: re-render the board on the merged base so it can be judged.

### A6 Fauna (`docs/art/fauna/batch5_close.jpg`, `batch5_play.jpg`): large step forward
1. **The heron is broken**: in both heron frames it is a flat white splat lying on the ground (wings and neck collapsed). A fault, not a look.
2. Coats are now muted and two-toned; calico cat, deer with a white rump, rat: approved.
3. Rabbit: still a toy (round, cream muzzle and feet, sitting like a plush). Lower, longer, agouti brown, ears back when still.
4. Fox: orange is still S > 0.7 with a hard white bib line; soften the edge and take the orange toward `#a8643a`.
5. The cleaned yard under the animals has mown stripes and grey rectangles on a flat bright green (cat and deer frames): reads as a sports pitch.
   Not fauna's: whoever owns the cleaned yard's ground (A2/A4) should bring it onto the one ground ramp.

### A2 Town (`docs/art/town_stage2.jpg`): approved, three follow-ups
1. Murals gone, dark damp earth on the cleaned lot, cleaned street readable at dusk: approved.
2. The empty billboard is now a large dark grey rectangle on the skyline: remove the board (keep the frame, bent) or give it one faded plain sign.
3. Ivy on the pink facade is still black angular blotches at noon (row 2 right).
4. Awnings: red-white and green-white candy stripes at full saturation are now the loudest thing in the cleaned-lot view. Fade to S < 0.35, sag, stain.

### A4 Light (`docs/art/regrowth_on_town_ground.jpg`, `day_water_tint.jpg`): regrowth approved
1. Levels 3-5 on the dark earth: olive, clumps, real trees. Best-looking part of the game. Approved.
2. Noon sky is cobalt (S 0.85): ruled, zenith about `#5880ba`.
3. Water: ruled (cold grey-green, scum as film).
4. Level 1-2: the green veining lines on the earth read as drawn squiggles; make them moss patches that start in the damp hollows.
5. Night lamp pools: still none anywhere. Third review asking.

### A1 Lumi (`docs/art/lumi_a1_stage2.jpg`): approved
1. Chipped band, wear low and at edges, designs capped at S 0.45, held items: approved.
2. In play the band is the most saturated thing on Lumi and a quarter of the head's height: narrow it by a third.
3. Workers' frames are on an old base (murals, white beam): re-render after the merges; the amber beacon and two work lamps are still to do.

### G7 Screens (`docs/qa/screens/batch5_1280x720_x1.jpg`): approved
1. Every screen on the graphite plate language: approved. Get it onto main.
2. The end card ("tbc": VERDANCE IS HOME AGAIN): pastel vector hills, a big flat sun and scan lines: another game's art, and it is the last thing
   the player sees. Use a real frame of the cleaned, green town at dusk with the title on a plate.
3. The system screen is 90% black with one small card at the right edge.

### A3 Bases, art/launch: no new boards since review 2; the approved work (18 and 8 commits) is not on main. Nothing new to judge.
