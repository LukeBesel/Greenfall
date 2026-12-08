# Effects and the feel of the job (track A5, branch art/fx)

Owner, 8 Dec: "Moon sweeper vibes but dont make it feel like ai. Like a professional sci-fi game to clean up this planet."
Moon Sweepers (DragDrop Games, Oct 2026), from its reviews: the pleasure is watching a dusty patch turn fully clean behind
the tool, at a steady pace, with a full store delivered for pay. We take that feeling: the trail, the pace, one clear payoff.

## How it was looked at
`--fx-burst` (tools/fx_burst.gd) plays the loop with real keys in an open junk hex and saves frames from the play camera;
`tools/fx_sheet.py` makes contact sheets. Software GL, Low, 960x540: nothing here is evidence about a real GPU or 60 fps.
Boards: `docs/art/fx_hex_before_after.jpg`, `docs/art/fx_pickup_before_after.jpg`, `docs/art/fx_trail.jpg`.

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

## Open (needs another track, sent through the main session)
- The start town's ground is paving (street dressing slabs): the trail and the wipe only show on open ground. A2: add the
  `trail_*` uniforms to the slab and litter shaders and call `CleanTrail.register(material)`.
- The scoop takes one piece per pulse out of a dense carpet of small litter, so one pass leaves most of it lying: a real
  "clean trail" needs the scoop to take the small litter in its swath as Lumi walks (G9 scoop rhythm, G1 pacing).
- At a finished hex other systems still add their own marks at the same moment (hex level label and ring, verdure ring,
  objective beam's white pillar and rings, streak ring): one event should own that moment.
- Lumi's hover glow and eyes are cyan (A1); the objective beam is a white pillar with repeating rings (G1).
