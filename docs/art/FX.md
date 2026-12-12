# Effects and the feel of the job (track A5, branch art/fx)

Owner, 8 Dec: "Moon sweeper vibes but dont make it feel like ai. Like a professional sci-fi game to clean up this planet."
Moon Sweepers (DragDrop Games, Oct 2026), from its reviews: the pleasure is watching a dusty patch turn fully clean behind
the tool, at a steady pace, with a full store delivered for pay. We take that feeling: the trail, the pace, one clear payoff.

## How it was looked at
`--fx-burst` (tools/fx_burst.gd) plays the loop with real keys in an open junk hex and saves frames from the play camera;
`tools/fx_sheet.py` makes contact sheets. Software GL, Low, 960x540: nothing here is evidence about a real GPU or 60 fps.
Boards (before on top, after below, same hex, same frames): `docs/art/fx_scene_before_after.jpg` (the scene while scooping: the
outline), `docs/art/fx_hex_before_after.jpg` (a hex is finished), `docs/art/fx_pickup_before_after.jpg` (one piece, every 0.1 s).
Not seen in a render yet: the clean trail and the wipe on the ground (the start town is paved, see Open; checked by numbers with
`--fx-walk`), the sale at the scale (the burst's staging missed the scale; the walks play it), the robot's take.

## What the before frames showed
1. The objective hex's outline was the loudest thing on screen: a saturated laser green/cyan line, white core, a 1.5 m curtain
   and a wash over the ground.
2. A finished hex fired a gold ring disc, 48 gold sparkles, "HEX CLEAN!" in big gold caps, and (from other systems at the same
   moment) a green band, a white band, a level label, sparkles: a burst.
3. Every pickup was a light show: cyan lock-on reticle with brackets and ticks, a fan of rays, a scan band and crackle on the
   piece, a bead on a light stalk, coloured bits at the chest, five sounds.
4. No trail: a hex's dirt thinned out in noise blotches that had nothing to do with where Lumi worked.
5. The bale press was rubber (elastic squash and stretch); a sold bale flew a 2.2 m spinning arc and shrank to nothing.

## What changed (stage 1)
- Pickup: a physical take with weight; one soft work light; one thin aim ring (player/pickup_fx.gd).
- Clean trail: art/clean_trail.gd keeps a small map round Lumi (swept where a piece was taken; rebuilt from the field, nothing
  saved); planet/sphere/sphere_ground.gdshader reads it. A finished hex gives up its last dirt in one wipe outward from Lumi.
- Hex outline: one amber survey line, slow beat, low haze (story/objective_hex.gd).
- Hex finished: one chime, the wipe, a low line of dust, a small pale number (FeelFx.hex_done).
- Bale press: weight, not rubber (FeelFx.bale_press). Sale: a low lift and a drop into the chute (automation/depot.gd).
- Vfx.ring is a thin line for every caller; Vfx.sweep lies on the local ground.
- One palette: art/fx_palette.gd (WORK warm white, MARK amber, DUST, PAY, DANGER). The tool light is warm white unless the
  player chose a laser colour in the Locker.

## Against docs/ART_DIRECTION.md (track A0, read 8 Dec)
- Section 4: cyan is Lumi's alone and covers her scoop beam, so the tool light, the aim ring and the chest's pop are Lumi's
  cyan (or the worn Locker design's laser colour); thin and soft, one per piece. The hex outline is the amber of "your next
  step" (`#ffb342`). Too heavy is signal red. Pay numbers are the interface's cream. All in art/fx_palette.gd.
- Section 8, "No sparkles, stars, confetti": Vfx.burst draws every "sparkle", "big_sparkle" and "confetti" (about eighty callers
  across the game) as one small puff of warm dust. Rings are thin flat lines at 45% at most. The loose dump at the bin lost
  its gold sparkles and ring (core/pace.gd).
- Section 8, "The sweep leaves a trail ... the game's main feedback": the mask exists (CleanTrail) and drives the ground
  shader; what swept ground looks like (dark damp earth, then moss) is A2/A4's material. See Open for paving and litter.

## Open (needs another track, sent through the main session)
- The start town's ground is paving (street dressing slabs) under a carpet of litter: the trail and the wipe only show on open
  ground. A2 (slabs) and A8 (litter): add the `trail_*` uniforms of sphere_ground.gdshader to those shaders and call
  `CleanTrail.register(material)`; the map then feeds them too.
- The scoop takes one piece per pulse out of a dense carpet of small litter, so one pass leaves most of it lying (see the
  scene board: behind Lumi the ground looks as it did). A real clean trail needs the scoop to take the small litter in its
  swath as Lumi walks (G9 scoop rhythm, G1 pacing, A8 what the litter is).
- At a finished hex other systems still add their own marks at the same moment (hex level label and ring, verdure ring, streak
  ring): one event should own that moment. They are thin lines now (Vfx.ring), not bands.
- The objective beam is a tall white pillar with repeating white rings, the brightest thing in most frames (G12).
- Lumi's hover glow and eyes are cyan (A1); if cyan is Lumi's own colour in docs/ART_DIRECTION.md that is right, else retune.
- art/feel_fx.gd's node half (first robot rollout, upgrade show-off) is never created on the globe: dead since the flat world
  went. To wire calmly or delete (stage 2).
