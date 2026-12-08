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
| 5 | Murals, billboard, bunting, laundry, awnings: rainbow, the loudest things in every view (9.1) | Stage 1: same shapes, faded paint and cloth on the palette. Open: the mural design itself (a flower and a sun) should become plain painted signs with words |
| 6 | Junk: singletons sprinkled evenly, rows of upright bottles, round "boulders", bright ducks; no heaps | Open (next): heaps and clusters with clear ground between; tone of kit plastics |
| 7 | Ivy cards drew as black blotches | Stage 1: on by default (`--no-ivy-cards`); the leaves were too dark and had no sheen. Open: the mass is an amoeba; should climb in strands from the ground and hang from the cornice |
| 8 | Skyline: stacked plain boxes in one tan | Open |
| 9 | Far shore: flat grey silhouettes | Open |
| 10 | Regrowth's first moss drew closed scribble loops on cleaned ground | Stage 1: short runs along cracks (one line in sphere_ground.gdshader; the regrowth look is A4's) |

Seen, not this track's: the yard pad's speckled slabs with thick black joints (A3), the cyan glow line
along the lake edge and the holo fence (A4 / ART_DIRECTION 4), violet guide arrows (G-tracks), the flat
noon light (A4).

## Tools
- `tools/town/look_preview.tscn`: a 10 s rig for these materials without the globe:
  `xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 960x540 res://tools/town/look_preview.tscn -- --out=/abs/x.png [--what=litter,ivy,road] [--globe=1]`.
- A `--life-tour` stop needs 15 s or more before its frame when litter matters: after a teleport the
  carpet's cells are laid again over several seconds (this is why the litter art "did not show" before).
