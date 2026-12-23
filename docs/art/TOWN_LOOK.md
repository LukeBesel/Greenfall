# Town look (track A2): what looked cheap, worst first, and where it stands

Looked at on 8 Dec from the play camera at the start town: the yard's four views, three street
stops, the shore lot, the wide skyline, at noon, dusk and night (13 stops, one run, `--life-tour`).
Software GL, Low, 960x540: nothing here is evidence about a real GPU. Judged against
`art/concept/world_target.jpg` and `docs/ART_DIRECTION.md`. Boards: `docs/art/town_stage1_streets.jpg`
(uncleaned street, shore lot, yard west) and `docs/art/town_stage1_clean.jpg` (cleaned street).

| # | What looked cheap, generated or unlike the target | State |
|---|---|---|
| 1 | Litter: an even confetti of pale tinted squares to the horizon (ART_DIRECTION 9.2) | Stage 1: the painted carpet (paper, cardboard, film, leaves, grit) is the default, in drifts with ground between, soiled toward the torn edge. `--no-litter-art` for the old one. Open: the leaf and cardboard kinds repeat and lie flat like decals; no heaps yet |
| 2 | Ground: pale tan asphalt and sand under the noon sun (street ground band 156) | Stage 1: streets and pavements are a new surface (`art/shaders/town_road.gdshader`): dark warm asphalt, tar cracks, patches, gutters, shallow puddles; under junk a patchy dust film, cleared ground dark and crisp. Street ground band at noon 156 -> about 105 with litter, cleaned 98. Open: cleaned street in building shade at dusk is too dark (ground band 19, wanted 40: with A4's dusk fill) |
| 3 | Cleaned ground: pale concrete with white-blue puddle blotches and puddles that read as holes | Stage 1: darker stone, fewer and shallower puddles with soft edges, the dirt film drinks the sheen. Open: building forecourts beside the pavement are still pale with blue blotches |
| 4 | Facades: per-pixel sparkle on every brick front at any distance | Stage 1: cause was the vendor model textures imported without mipmaps (and uncompressed). Mipmaps and VRAM compression on for the town kits, street props and every junk scan (73 models, 296 textures). Open: 26 other vendor models still have none (plants, ship, tools): for G5 / their owners |
| 5 | Murals, billboard, bunting, laundry, awnings: rainbow, the loudest things in every view (9.1) | Stage 1: same shapes, faded paint and cloth on the palette. Done 23 Dec: the wall picture is one of four worn painted adverts with words, on brick (`tools/make_ghost_signs.py`, `StreetDressing.ghost_sign`) |
| 6 | Junk: singletons sprinkled evenly, rows of upright bottles, round "boulders", bright ducks; no heaps | Open (next): heaps and clusters with clear ground between; tone of kit plastics |
| 7 | Ivy cards drew as black blotches | Stage 1: on by default (`--no-ivy-cards`); the leaves were too dark and had no sheen. Open: the mass is an amoeba; should climb in strands from the ground and hang from the cornice |
| 8 | Skyline: stacked plain boxes in one tan | Open |
| 9 | Far shore: flat grey silhouettes | Open |
| 10 | Regrowth's first moss drew closed scribble loops on cleaned ground | Stage 1: short runs along cracks (one line in sphere_ground.gdshader; the regrowth look is A4's) |

Seen, not this track's: the yard pad's speckled slabs with thick black joints (A3), the cyan glow line
along the lake edge and the holo fence (A4 / ART_DIRECTION 4), violet guide arrows (G-tracks), the flat
noon light (A4).

## Stage 2 (9 Dec, after the art director's review 2; board `docs/art/town_stage2.jpg`)
- **One ground ramp (X1)**, in `planet/sphere/sphere_ground.gdshader`: dirty = dusty matt grime (lighter), swept = dark damp
  earth (darker, a soft sheen), then moss, then grass. `clean`, `dirt` and the wetness block are this track's; the `verd`
  block is the light track's. Streets and pavements (TownRoad) read the effects track's trail map the same way
  (`CleanTrail.register`), so a sweep leaves a dark path on them too. Seen with `--town-sweep=x0,z0,x1,z1[,width]`
  (tools/town/sweep_dev.gd takes the pieces along a line; the real scoop burst needs hours on software GL):
  `docs/art/town_stage2_sweep.jpg`, a street and the shore lot, noon and dusk. The lane is clear of litter and the asphalt
  under it is dark; where few pieces lay the dark comes as separate round patches (one disc a piece in the trail map).
- **Murals (X2)**: the flower murals and the billboard poster are gone. One ghost sign a town (bleached, peeled, saturation
  under 0.3) and an empty board on the billboard frame (its posts and colliders stay where they were).
- Dressing puddles are shallow water near the ground's tone (were dark discs / blue-white slabs); lot slabs are dark.
- Open: ivy still reads near black on sunlit pale walls at dusk and too bright close up at noon (needs leaf light, not just
  albedo); a cleaned lot in building shade at dusk is dark (ground band 24 before the last lift); the shore lot's sand is the
  water track's beach; brick scale; skyline; the lamp near the camera at 6,18; the Crane Court sign in the launch cone.

## Stage 3 (9 Dec, art director's reviews 3 and 4; board `docs/art/town_stage3.jpg`)
- **Working lamps light the ground.** Owner rule (planet/street_power.gd): lamps start dead and come on with progress, so the
  start town stays dark at night. A lamp that is on now throws a warm pool: one additive quad a lamp, a hex's lamps in one
  MultiMesh (`art/shaders/lamp_pool.gdshader`, fades out by day), and the 8 working lamps nearest the camera get a real
  unshadowed light, eased as it moves (12 on High, 2 on Low, fading out from 40 m). The perf track's budget, not measured
  on a Mac. Board, top row: the same street at night, uncleaned with its lamps dead, then cleaned to level 4 with
  its lamps on (17 of 42 lights); bottom row: the yard by day (bare billboard frame, no ivy on plaster).
- The billboard's board is gone: frame, rails and catwalk with a few planks; posts and colliders as they were.
- Awnings are sun-bleached canvas. The bus stop's sign is a small enamel plate (was a blue-rimmed white disc of rust blots).
- Ivy stands only on the brick fronts now: on the pale plaster fronts it read as black blotches at play distance.
- Open: ivy as real leaf shapes with leaf light; the lake hut's blot rust; brick scale; the pink facade's shutters; skyline; the lamp
  at 6,18; the Crane Court sign; litter past 40 m (the junk track's).

## Tools
- `tools/town/look_preview.tscn`: a 10 s rig for these materials without the globe:
  `xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 960x540 res://tools/town/look_preview.tscn -- --out=/abs/x.png [--what=litter,ivy,road] [--globe=1]`.
- A `--life-tour` stop needs 15 s or more before its frame when litter matters: after a teleport the
  carpet's cells are laid again over several seconds (this is why the litter art "did not show" before).
