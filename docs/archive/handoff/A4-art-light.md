# Hand-off: track A4 art-light (light, sky, water, atmosphere, regrowth look), paused 9 Dec 2026

For a model that has never seen this session. Read `docs/archive/HELPERS.md` (rules, tracks), `docs/ART_DIRECTION.md` on
`origin/art/direction` (the style bible and its "Rulings log"), then `docs/art/LIGHT.md` (this track's state, numbers, boards).

## Where it stands
- Branch `art/light`, head `9f379470` plus this file's commit. Draft PR #93 into `claude/kind-wright-rhxixd` (do not merge
  from there; the integrator session merges track branches). PR #31 (the first stage) is merged.
- The integrator has merged `art/light` 9f379470 into `origin/wt/batch5` (0d1b9160). Nothing of mine is unmerged or half done.
  The working tree was clean at the pause. The tree compiles (related unit tests ran on this head).
- Everything was rendered on software GL (Compatibility renderer, Low, 960x540; Medium for film shots). None of it is evidence
  about the Mac (Metal, Forward+, High, 60 fps).

## Done and tested
Light (planet/sky_director.gd, planet/orbit/orbit_sky.gdshader):
- Dawn and dusk fill: the sky fill rises by 1.6 at the lowest sun and warms; shade no longer falls to navy. Yard at dusk:
  ground band 25 -> 41-45, crushed 0.73% -> 0.10%.
- Night: moon key 1.25, fill 1.28 (it was fill 1.57 against a moon of 0.8: flat). Yard at night: mean 54 -> 63, ground 46 -> 56,
  p5 19 -> 26, crushed 0. `docs/art/night_moon_board.jpg`. The integrator ruled: keep the yard there, not darker.
- Day exposure 0.92; grade: night keeps less colour and contrast.
- Noon zenith 90,131,182 (ruling: about 88,128,186).
- Clean planet at low sun: a peach horizon band away from the sun and a warmer horizon fog band in clean air
  (`docs/art/clean_sky_low_sun.jpg`: horizon 176,169,177 -> 199,170,158 at hour 0.728; noon unchanged).
- Ground haze thins to 30% as the camera rises 18-90 m (the town and sea from the air; `docs/art/film_sky_shot.jpg`).
- The day moon is a pale ghost; clouds have broken edges.
Water (colour constants only; the waves and reflections are the water thread's code):
- Dirty water is the ruled cold grey-green (#4a5350 lit at noon), scum a thin grey film near the bank: lake surface
  (planet/sites/sphere_water.gdshader), far water (water lines of planet/sphere/sphere_ground.gdshader), far shell
  (planet/sphere/sphere_shell.gdshader). `docs/art/water_ruling_board.jpg`, `film_sea_board.jpg`.
- The oil sheen is a dull straw-to-steel-blue film, not a rainbow (violet banding at dusk and a fringe on the day horizon:
  4.5% violet water pixels -> 0). `docs/art/lake_dusk_sheen.jpg`, `sea_horizon_day.jpg`.
- Map water colour (ui/globe_view.gd COLORS[WATER], one line) and the orbit planet's sea
  (art/shaders/planet_verdance.gdshader). `docs/art/map_planet_water.jpg`, `orbit_sea_board.jpg`. `--walk-map` passed.
Regrowth (plants/cell_verdure.gd, plants/flora.gdshader, the `verd` lines of planet/sphere/sphere_ground.gdshader):
- What stands on a cell follows its hex level (`CellVerdure.stage_of`): 1 bare soil and moss, 2 low grass in drifts, 3 a few
  faded flowers and first bushes, 4 tall grass, ferns, young trees, 5 grown trees. Plants stand in drifts with soil between
  (`CellVerdure.drift`, the same noise in the ground shader). Olive greens; birch, oak, pine only.
- Blocker fixed: with planting removed the garden marks clean hexes planted (states 2-4); regrowth counted only state 1 and
  vanished. States 1-4 keep it (`CellVerdure.target_of`, `seed_all`); tests/test_cell_verdure.gd fails without it.
- Perf budget: 12 surfaces (was 34), 3 shadow casters (was 19); 90.7k triangles with 127 hexes at level 5 round Lumi
  (budget 250k; Low, rendered). tests/test_flora_kit.gd holds the surface count.
- On the town track's dark swept earth the five levels were approved by the art director ("the best-looking part of the
  game"): `docs/art/regrowth_on_town_ground.jpg`, `regrowth_board.jpg`.
- Meadow: white instance colours so flower heads get their colour on the Compatibility renderer (tests/test_green.gd).
Tools: `tools/light_tour.sh` / `tools/light_tour.gd` (views at four hours, `stages`, `here`, `--light-tour-clean-sky`),
`tools/planet_sea_preview.tscn`.
Last full run of `tools/run_tests.sh` on my branch: 2b1c6f3 (1685 of 1689 unit tests, 31 of 35 walks; the failures were the
shared base's and owned by other tracks). Since then only the related unit tests per commit (test_sky_sphere 8,
test_sky_clarity 5, test_local_air 6, test_world_look 19, test_sphere_water_look 4, test_cell_verdure 6, test_flora_kit 7,
test_green 6: all pass on 9f379470 or the commit that touched them). The integrator's batch run covers the rest.

## Half done
Nothing. No work in progress in any file.

## Not verified
- `--look-fx` (light shafts, screen-space reflections): needs Forward+; never seen. Its numbers in sky_director.gd follow a
  code review's arithmetic only.
- Wind and light through leaves: judged in stills only, never in motion.
- The meadow fix: tested, not rendered (the meadow stands on thriving garden land only).
- The ending film's own shot at hour 0.728 with the clean-sky change (the film track renders it).
- Dawn with the final clean-sky values (rendered with a first, weaker version only).
- Medium to Ultra presets and anything on the Mac.

## Rulings and open questions in force
- Soil and plants at dusk: ground band 30 or more (28 at night) WITHOUT raising the fill; a building's shadow at dusk may be
  darker (28.6 in shade, 32.8 where the key reaches: `docs/art/field_dusk_dawn.jpg`). Closed.
- Water colours as above; COLORS[WATER] stays 0.17,0.27,0.29.
- Night: lamp pools and lit windows are the town and bases tracks'. My numbers for them: colour #ffc98a, street lamp energy
  2.0-3.0 and range 8-10 m, bench or bin lamp 1.2-1.8 and 4-6 m, attenuation about 1.2. If their pools read weak, the lever
  here is the moon key (1.25 -> 1.0), not the fill.
- The ground ramp (dirty asphalt -> swept dark earth) is the town track's; mine are only the `verd` lines in
  sphere_ground.gdshader and the water colour constants there.
- Open with the art director, unless shown again on the current head: a lime tree at night, a shore ground band of 16 at
  dusk (neither reproduced: `docs/art/field_night_trees.jpg`, `lake_dusk_sheen.jpg`).
- Ivy cards drawing black: a merged static mesh in planet/city_view.gd, the town track's; not the MultiMesh colour fault.

## Next three steps
1. Take the art director's next review notes for this track (docs/art/review/FINDINGS_*.md on `origin/art/direction`).
2. Once the town and bases tracks have lamps on, render yard and town at night and tune the moon key against their pools.
3. Get `--look-fx`, wind and the High preset looked at on the Mac (docs/art/mac/ on `origin/claude/mac-lookfx-review`).

## Commands
- Merge the base first: `git fetch origin wt/batch5 && git merge FETCH_HEAD` (or the main line once the batch is on it).
- Views at four hours: `tools/light_tour.sh OUT` (15 min). One view: `--light-tour-views=yard --light-tour-times=dusk,night`.
- Regrowth levels: `LIFE=6,1,162,-162 tools/light_tour.sh OUT --light-tour-views=stages,land_low --light-tour-times=noon,dusk`.
- Clean sky: `tools/light_tour.sh OUT --light-tour-clean-sky --light-tour-views=yard --light-tour-times=dummy:0.5,late:0.728,noon`
  (the first frame of such a run is black: a story film starts).
- Lake: `DELAY=110 tools/shot.sh NAME --orbit --no-intro --no-hud --lake-view --orbit-time=0.735`.
- Map: `DELAY=125 tools/shot.sh NAME --orbit --no-intro --orbit-survey=2 --survey-zoom=6.0`.
- Orbit planet: `xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 res://tools/planet_sea_preview.tscn -- --out=/abs/file.png`.
- Numbers: `python3 tools/frame_stats.py IMG...`. Unit tests: `godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_sky_sphere.gd -gexit`.
- One render at a time, nothing beside it: this box restarted five times under long all-core load.
