# Light, sky, water and regrowth (track A4): state, 8 Dec 2026

Everything here was rendered on software GL (Compatibility, Low, 960x540) and looked at. Nothing is evidence about
the Mac (Metal, Forward+, High, 60 fps). Boards: `light_board.jpg`, `regrowth_board.jpg` (before = `wt/art-main`).

## How to look
- `tools/light_tour.sh OUT` renders seven play views (yard, town edge, lake, cleaned land, Lumi close, map open,
  workbench open) at dawn, noon, dusk and night from one load, and prints `tools/frame_stats.py` for them (15 min).
  The four hours are found from the sun at that place (dawn and dusk: the primary 6 degrees up).
- A far base: `tools/light_tour.sh OUT --orbit-hop=1 --hop-skip --light-tour-views=here`.
- The five regrowth levels: `LIFE=6,1,162,-162 tools/light_tour.sh OUT --light-tour-views=stages,land_low --light-tour-times=noon,dusk`.

## What changed
- Fill light: by day the unshadowed companion sun fills the shadows; with the suns low it grazes the ground and
  shade fell to navy (the pad at dusk: 25 of 255). The sky fill now doubles and warms at dawn and dusk, and is a
  cool grey-blue (not pure blue) at night. Night keeps less colour and contrast than day.
- Sky: with the sun low the dome is deeper and greyer over a warm band all round; dusty air is greyer overhead with
  the tan haze standing higher; clouds have broken edges; the day moon is a pale ghost (it was a dotted grey ball).
- Water: far water mirrors the warm low band; dirty day water is grey-green, mirrors more sky and has a shore line.
- Regrowth: what stands on a cell follows its hex level (`CellVerdure.stage_of`): 1 bare soil, moss, thin young
  grass; 2 a short lawn in drifts; 3 a few small flowers, longer grass, first bushes; 4 tall grass, ferns, saplings,
  young trees; 5 grown trees. Greens are the art direction's olive ramp; petals do not glow under the moon.

## Numbers (frame_stats; before -> after)
| View | mean | crushed % | saturation | ground band |
|---|---|---|---|---|
| Yard, dusk | 63 -> 76 | 0.73 -> 0.10 | 0.53 -> 0.27 | 25 -> 41 |
| Yard, night | 49 -> 57 | 1.38 -> 0.00 | 0.60 -> 0.41 | 42 -> 48 |
| Town edge, night | 47 -> 57 | 5.49 -> 0.00 | 0.48 -> 0.30 | 56 -> 63 |
| Town edge, noon | 96 -> 94 | 1.20 -> 0.99 | 0.34 -> 0.35 | 124 -> 121 |
| Lumi close, dusk | 74 -> 85 | 1.17 -> 0.13 | 0.56 -> 0.30 | 36 -> 48 |
| Lake, night | 56 -> 64 | 0.71 -> 0.00 | 0.61 -> 0.45 | 56 -> 62 |

## 9 Dec: after the art director's second review
- Regrowth stands in drifts with soil between (`CellVerdure.drift`, the same noise thins the sward in the ground shader), as
  compact olive tufts (the kit's soft tussock); woods are birch, oak and pine only; flowers and bush blossom are faded.
- The ground haze thins to 30% as the camera rises from 18 to 90 m (the sea and the town from the air were a tan blur).
- Dusk fill up again (1.6 at the lowest sun) and a lighter sward: the cleaned field at dusk is 33-46 on the ground band (was 21-34).
- On the goals track's base (planting removed) the garden marks every clean hex planted within minutes; regrowth counted
  only plain clean cells, so green and plants vanished and the hex drew as dry yellow turf. Clean land in any green stage
  (states 1-4) now keeps its regrowth (`CellVerdure.target_of`, tests/test_cell_verdure.gd fails without it).
- Perf budget (docs/PERFORMANCE.md): the kit draws 12 surfaces (was 34) and 3 shadow casters (was 19, near trees only).
  Measured in the rendered stages run on open land, Low, Lumi in the middle of 127 grown hexes: 5.9k triangles at level 1,
  15.7k at 2, 62.6k at 3, 87.4k at 4, 90.7k at 5 (budget 250k). Not measured at Medium to Ultra or on the Mac.
- On the town track's dark swept earth (art/town merged in a side worktree, not on this branch yet) the sward read yellow-lime:
  its colours and dry tips are quieter. Frames of the five levels on that ground: `regrowth_on_town_ground.jpg`. The cleaned
  field at dusk is 25-27 on the ground band there (the earth is dark): under the art direction's 40.
- Night was readable but flat (fill 1.57 against a moon of 0.8): the moon key is 1.25 and the fill 1.28 on the early nights, so
  the pad shows cast shadows and its edge. `night_moon_board.jpg`: yard 54 -> 63 mean, ground 46 -> 56, p5 19 -> 26, no crushed pixels.
  Warm pools at lamps and lit windows are the town and bases tracks' (one lamp pool shows at the bench).
- The art direction's rulings (docs/ART_DIRECTION.md "Rulings log"): dirty water is a cold grey-green (#4a5350 lit at noon), never
  brown-olive: the MURKY body colours in the lake and far-water shaders are that hue; scum is a thin matt grey film (#7a7868) at
  35% at most, near the bank, about 15% of dirty water and none on clean. The noon zenith rendered at 82,131,190 on this base and
  is 90,131,182 now (asked: about 88,128,186). `water_ruling_board.jpg` (lake at noon and dusk, `--lake-view` at noon).
- Cleaned soil at dusk (ruling: 30 or more on soil and plants, without more fill): settled, no change. `field_dusk_dawn.jpg`:
  the level-4 field at the fixed spot (162,-162) is 28.6 on the ground band at dusk because the brick block to its west shades
  the whole view, and 32.8 at dawn from the same camera, where the low key reaches the ground. A building's shadow at dusk is
  meant to be darker than open ground (integrator, 9 Dec). The town track's wet-earth roughness (0.3) will lift the shade a little.
- The far shell's dirty sea (planet/sphere/sphere_shell.gdshader) takes the same ruling: cold grey-green, paler in the shallows,
  no yellow silt. `film_sea_board.jpg`: the film's sky shot before and after; the yellow blotches are gone, the sea is still
  warm there because the film's dust grade lies over the whole frame. The map (M) and the planet seen from orbit take their
  water colour from ui/ files (UITheme / GlobeView colours, ui/planet_globe.gd), not from these shaders.
- Not done: `sphere_water.gd`'s dead F_NEAR scan; the black-MultiMesh check for meadow.gd and the ivy cards; the film's sky shot.

## Open
- Cleaned land at dusk sits under the art direction's ground number (27-39, wanted 40+) where a building shades the field.
- Town edge and Lumi close at noon: 0.7-1.0% crushed (dark window glass and tyres), over the 0.5% bar.
- Noon ground band on the pad is 121 (wanted 55-100): the slab material is pale (track A2/A3), exposure is already down.
- Night has no warm pools: lamps and lit windows belong to the town and bases tracks.
- `--look-fx` (light shafts, reflections) needs Forward+: still never seen. Its numbers follow the Mac code review's arithmetic only.
- Wind and light through leaves are in the flora shader but could not be judged in stills here; needs a clip or the Mac.
- Trees can still stand between the camera and Lumi.
