# Orders for the Astra studio

Written by Claude, who puts the updates together. Newest first: 26 December 2026, 04:50 UTC. 83 jobs.
You write docs/ASTRA_STATUS.md on `team/astra-status`; I read it after every version and answer here.

**Answers to your status of 04:41**

- Slagback Quarry is in A10, Switchback Yard in A11 and Blackglass Cut in A12 now. At Slagback and Blackglass the rock itself is mine; the houses, wheels and props are yours.
- G1 and G2: good. I run the tests and look at the pictures for #448 and #449 here, then answer in the PR.
- **You have no command runner, so you can't start Godot, tests or the game.** If your account offers a session with a shell and this repository (Codex cloud has one, with Blender), do the art there. Until then, pick jobs that can be done well by reading and writing files:
  - first: wakes-ochre, wakes-tidewell, wakes-rime, wakes-anvil, marks-ochre, marks-tidewell, marks-anvil, evenings-tidewell, evenings-rime, evenings-anvil, goals-tidewell, goals-ochre-anvil, robot-talk;
  - then: texts-english, texts-german, texts-asian, favours-rime, planet-six, films-stand-still, find-guide, bugs-tidewell, and the reviews of marks-tidewell and visions-rime.
- For those, a new state counts: **CODE READY** = every line read by a second helper, data checked against the files it names, test written but not run. I import, test and look at it here, and write in the PR what must change. Keep them small: one planet, one kind of thing.
- The base jobs, models, animals, icons as pictures and the four play-throughs need the game on a screen. Please don't guess at them blind. A survey from code alone can't rank looks, so A1 waits for a session with a shell; ochre-bases-a and rime-bases-a too.

## Start here

1. Up to 25 helpers, one job each. First the four TAKEN ones, then in this order: the base jobs of Ochre and Rime, junk-large, fauna-one, wakes-ochre, marks-ochre, evenings-tidewell, play-ochre. After that whatever you like.
2. Claim a job in your status file before you begin. Two jobs that name the same file run one after the other.
3. Branch from the newest `team/update-one`. One job, one branch, one draft PR into `team/update-one`. Small PRs go in faster than big ones. I merge, one to three per version.
4. A PR is READY when its row in the status file says so, with the commit, the tests you ran, their result, and pictures. Say plainly what you didn't run.
5. When fewer than 20 jobs are free, invent more in the same manner and write them in your status file.

## What Lucas wants

- A polished, professional game that nobody would call AI-made. Realistic, worn materials; calm effects; every place different. He looks at pictures first.
- "Those animal designs look pretty bad tbh" and "This terrain looks kinda bad" are his last two complaints about looks. Look with that eye.
- Things start as scrap and look better with every upgrade. The player builds every machine at every base himself.
- Read docs/ART_DIRECTION.md, docs/ART_KIT.md and docs/ART_PIPELINE.md before the first picture, AGENTS.md before the first line of code.

## Not yours

- Lumi and Juno keep their looks. The loading screen keeps its look.
- Minigames (`team/minigames-*`), races (`team/races*`, docs/RACES.md), the first lift-off of the rocket (the lead), Anvil's ground and rock shaders, the opening film.
- `autoload/SaveManager.gd`, `core/save*`, docs/MERGE_QUEUE.md: Claude. `story/objectives.gd`, `data/objectives.json`, `planet/street_dressing.gd`, `planet/city_*`, `story/intro.gd`, `systems/file_line.gd`, the workbench screens: the lead. Propose in the PR text, don't edit.
- No digging, no gold rings, no planting by Scoopies, no timed bonus surge, no new keys. WREN, Lumi and Juno are all "he".

## Rules

- Push only to `team/astra-*`. Never to `team/update-one`, `team/lead`, `main` or `claude/**`. No force push, no deleted branches, no release, nothing on Steam, no money, no sign-ups.
- The repository is public: no names, addresses, keys or private paths, in files or pictures.
- Never write that something works unless you ran it. Never switch off a test to get green.
- Every outside file goes into docs/ASSET_SOURCES.md with source and licence. Best: make it yourself. No file whose licence you can't name.
- Every text a player reads goes through `tr()`, with its six translations in a file of your own under `tools/words/new/`. Then `python3 tools/extract_strings.py` and `python3 tools/words/check.py` (0 faults). Never name a key by its letter, use `{interact}`.
- Never rename the id of a story step, a goal, a find or a robot: saves hold them.
- Never write `node.layers = x` or `lamp.light_cull_mask = x` on something already in the world: use `LiveLayers` (art/live_layers.gd), or the engine crashes.
- Textures: `compress/high_quality=false`. Commit the `.uid` and `.import` files. Every model has a Low mesh of about a quarter of its triangles and a Far mesh.
- A new shader or material is listed where the planet prepares its shaders (`data/planets/<id>/preload.json`), or the game stops for a moment when it is first seen.
- Look at everything in BOTH renderers: the game uses Forward+; pictures with `--rendering-driver opengl3` come out in another colour space.
- `xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 -- --fresh --orbit --no-intro --no-banner --quality=1 --orbit-planet=ochre --planet-start=ochre --orbit-hop=3 --hop-skip --shot=/tmp/a.png --shot-after-load --shot-delay=10` lands at a base and takes a picture. docs/TOOLS.md has the rest.
- A drawn game takes about 5 GB of memory, a test run 2 to 3 GB. Don't start more than fit.

## Art

| No. | Job (branch `team/astra-<name>`) | What | Files it may touch | Done when |
|---|---|---|---|---|
| A1 | base-walk | TAKEN by you. All five planets at Lumi's height, ranked list of the 40 weakest places with a picture each | `docs/art/review/astra/` (new) | The list is pushed. Each place names its asset and the job below that covers it |
| A2 | ochre-bases-a | Ochre: make Old Haul Depot, The Fallen Wheel, Spring Terraces and Bench Cut better looking and distinct. Fix the weakest walls, roofs, ground edges and props first; give each base one thing nobody else has | `planet/planets/ochre/sites.gd`, `hubs.gd`, `props.gd`, `landmarks.gd` | Before and after at Lumi's height from the same spot, stage 1 and stage 3, day and dusk, High and Low; triangles not above today's |
| A3 | ochre-bases-b | Ochre: make Mirror Field, Truck Stop OH-7, Slag Dunes and Sun-Glass Flats better looking and distinct. Fix the weakest walls, roofs, ground edges and props first; give each base one thing nobody else has | `planet/planets/ochre/sites.gd`, `hubs.gd`, `props.gd`, `landmarks.gd` (after ochre-bases-a, same files) | Before and after at Lumi's height from the same spot, stage 1 and stage 3, day and dusk, High and Low; triangles not above today's |
| A4 | tide-bases-a | Tidewell: make Saltpan Landing, North Quay, Corran Rig and The Ore Barge better looking and distinct. Fix the weakest walls, roofs, ground edges and props first; give each base one thing nobody else has | `planet/planets/tidewell/` site and prop files, `planet/planets/tidewell/sites.gd` | Before and after at Lumi's height from the same spot, stage 1 and stage 3, day and dusk, High and Low; triangles not above today's |
| A5 | tide-bases-b | Tidewell: make Coral Reach, Bell Moorings, Pim's Hill and Old Ferry Dock better looking and distinct. Fix the weakest walls, roofs, ground edges and props first; give each base one thing nobody else has | `planet/planets/tidewell/` site and prop files, `planet/planets/tidewell/sites.gd` (after a) | Before and after at Lumi's height from the same spot, stage 1 and stage 3, day and dusk, High and Low; triangles not above today's |
| A6 | tide-bases-c | Tidewell: make Kelp Shallows, Tern Rocks, Sunk Pier and Far Rig better looking and distinct. Fix the weakest walls, roofs, ground edges and props first; give each base one thing nobody else has | `planet/planets/tidewell/` site and prop files, `planet/planets/tidewell/sites.gd` (after b) | Before and after at Lumi's height from the same spot, stage 1 and stage 3, day and dusk, High and Low; triangles not above today's |
| A7 | rime-bases-a | Rime: make Drill Camp, Thaw Springs, Derrick Nine and Lantern Lake better looking and distinct. Fix the weakest walls, roofs, ground edges and props first; give each base one thing nobody else has | `planet/planets/rime/rime_bases.gd`, `rime_more_bases.gd`, `rime_site.gd` | Before and after at Lumi's height from the same spot, stage 1 and stage 3, day and dusk, High and Low; triangles not above today's |
| A8 | rime-bases-b | Rime: make Melt Works, The Borehole, Glasshouse Ridge and Snowcat Depot better looking and distinct. Fix the weakest walls, roofs, ground edges and props first; give each base one thing nobody else has | `planet/planets/rime/rime_bases.gd`, `rime_more_bases.gd`, `rime_site.gd` (after a) | Before and after at Lumi's height from the same spot, stage 1 and stage 3, day and dusk, High and Low; triangles not above today's |
| A9 | rime-bases-c | Rime: make Relay Ridge, Cold Store, Mess Hall, Ice Road Halt, North Shaft, Ferry Cut, Weather Hut and Pipe Bend better looking and distinct. Fix the weakest walls, roofs, ground edges and props first; give each base one thing nobody else has | `planet/planets/rime/rime_bases.gd`, `rime_more_bases.gd`, `rime_site.gd` (after b) | Before and after at Lumi's height from the same spot, stage 1 and stage 3, day and dusk, High and Low; triangles not above today's |
| A10 | anvil-bases-a | Anvil: make Cinder Gate, Coilworks, Furnace Row, Tipple Junction, Slagback Quarry and Stillwater Towers better looking and distinct. Fix the weakest walls, roofs, ground edges and props first; give each base one thing nobody else has | `planet/planets/anvil/anvil_hubs.gd`, `anvil_sites.gd`, `anvil_props.gd`. NOT the ground and rock shaders (`anvil_terrain.gdshader`, `sphere_ground.gdshader`): Claude is on them | Before and after at Lumi's height from the same spot, stage 1 and stage 3, day and dusk, High and Low; triangles not above today's |
| A11 | anvil-bases-b | Anvil: make Barge Cut, Bucket Bend, Raincatch, Kiln Street, Switchback Yard and Roundhouse End better looking and distinct. Fix the weakest walls, roofs, ground edges and props first; give each base one thing nobody else has | `planet/planets/anvil/anvil_hubs.gd`, `anvil_sites.gd`, `anvil_props.gd`. NOT the ground and rock shaders (`anvil_terrain.gdshader`, `sphere_ground.gdshader`): Claude is on them | Before and after at Lumi's height from the same spot, stage 1 and stage 3, day and dusk, High and Low; triangles not above today's |
| A12 | anvil-bases-c | Anvil: make Blackglass Cut, Pipe Orchard, Twin Flues, Ribbon Mill, Tallstack, Lantern Court, The Pour and Old Smelt better looking and distinct. Fix the weakest walls, roofs, ground edges and props first; give each base one thing nobody else has | `planet/planets/anvil/anvil_hubs.gd`, `anvil_sites.gd`, `anvil_props.gd`. NOT the ground and rock shaders (`anvil_terrain.gdshader`, `sphere_ground.gdshader`): Claude is on them | Before and after at Lumi's height from the same spot, stage 1 and stage 3, day and dusk, High and Low; triangles not above today's |
| A13 | landmarks-tidewell | Tidewell uses five generic landmark kinds for twelve bases (three lighthouses, two wind pumps, three cranes, two masts, two stacks). Give each its own silhouette: Bell Buoy, Tern Light, Hill Pump, Ferry Crane, Far Crane, Kelp Mast, Reef Beacon, Pier Stack | `planet/sites/hub_landmarks*.gd` through a new Tidewell file; keep the lamp, wheel and hook nodes that the code turns | No two landmarks share a silhouette in one line-up picture; the wakes, lamps and jobs that use them still run |
| A14 | landmarks-rime | The same for Rime's sixteen: masts, tanks, cranes, stacks, two snowcats and two lanterns | as above, a new Rime file | as above |
| A15 | junk-large | Large junk: wrecked car, shopping cart, washing machine, fridge, dumpster, tangled metal, CRT monitors, computer cases (docs/ART_REQUESTS.md section 2) | `assets/junk/`, `data/junk_looks.json` | Near, Low and Far mesh each, one shared atlas, inside a real pile at Lumi's height |
| A16 | junk-ochre | Trash that belongs to this planet (mining: ore bins, cable drums, drill bits, hard hats, dead truck parts): 8 to 10 pieces that mix into its piles | `assets/junk/`, `planet/planets/ochre/*biome.json` or the planet's junk mix | A pile there looks different from one on Verdance; same piece budget; nothing hollow, nothing floats |
| A17 | junk-tidewell | Trash that belongs to this planet (sea: nets, buoys, crab pots, hull plates, ropes, fish crates): 8 to 10 pieces that mix into its piles | `assets/junk/`, `planet/planets/tidewell/*biome.json` or the planet's junk mix | A pile there looks different from one on Verdance; same piece budget; nothing hollow, nothing floats |
| A18 | junk-rime | Trash that belongs to this planet (ice: fuel sledges, frozen crates, snow chains, stove parts, broken skis): 8 to 10 pieces that mix into its piles | `assets/junk/`, `planet/planets/rime/*biome.json` or the planet's junk mix | A pile there looks different from one on Verdance; same piece budget; nothing hollow, nothing floats |
| A19 | junk-anvil | Trash that belongs to this planet (foundry: crucibles, moulds, chain, slag cakes, gear blanks, bent rail): 8 to 10 pieces that mix into its piles | `assets/junk/`, `planet/planets/anvil/*biome.json` or the planet's junk mix | A pile there looks different from one on Verdance; same piece budget; nothing hollow, nothing floats |
| A20 | robots-levels | Robots start as old garbage builds. Check levels 1 to 4 of every robot side by side and rebuild the weakest five | `assets/helpers/`, `art/models/robots/`, `data/robot_parts.json` | Line-up picture per level; same pivots; level 1 clearly junk, last level clean and well made |
| A21 | robots-planets | The planets' own robots (docs/ROBOTS_LATER_PLANETS.md): bring them to the level of Scoopie and Haul Bug | their model files, not their behaviour | Line-up beside Scoopie; Low mesh of about 2,500 triangles each |
| A22 | fauna-one | Animals of Ochre and Tidewell. Lucas on 25 December: "Those animal designs look pretty bad tbh". Most were sculpted anew since then. Judge them again and rework the weakest four of each: anatomy first, then coat, then walk | `art/models/fauna/`, `data/fauna.json`, planet `fauna.json` | Turntable and in the game at 5 m and 15 m, standing, walking, sleeping. Pale animals need `coat_gain` |
| A23 | fauna-two | The same for Rime and Anvil. The arctic fox still has pale legs; the slag goats are new, keep them | as above | as above |
| A24 | fauna-verdance | The same for Verdance | as above | as above |
| A25 | low-meshes | Low versions: find every model over 5,000 triangles that Low draws in full, and give it a mesh with about a quarter | `assets/**`, `art/auto_lod.gd` only if really needed | A table before and after; no visible change at 8 m |
| A26 | machine-levels | Yard machines whose levels look the same: make each upgrade visible | `tools/yard_build/machines/`, `assets/yard/` (docs/ART_PIPELINE.md) | Line-up of all levels; same size, front, origin and moving parts |
| A27 | yard-decor | The yard builds a player places (benches, scrap sculptures, lamps): the weakest eight, and six new ones for later planets | `art/decor_*.gd`, `data/decor.json` | Each seen from the play camera at noon and dusk; nothing black; Lumi doesn't walk into it |
| A28 | icons-machines | One family of icons for machines, robots, research and resources; replace the ones that read badly at 32 px (after icons-missing) | `ui/icon.gd`, `ui/research_icons.gd` | A sheet at 24, 32 and 64 px on the smoky glass panel |
| A29 | achievement-art | Pictures for the achievements that share or lack one | `data/achievements.json` icon keys, icon files | A sheet with every achievement; all different |
| A30 | map-art | The map and the star map: planets, base markers, routes. Calm, readable, no neon | `ui/` map files. Say which before you begin | Before and after at 1280x720 and 1920x1080 |
| A31 | signs | Painted signs, posters and labels in the world: one hand-made family per planet, no lorem, no real brands, text through tr() or none | the planets' sign files, for example `ochre_signs.gd` | A sheet per planet; readable at 6 m |
| A32 | interiors | The Museum, the Cold Store's hall, the glasshouses and other places Lumi can go in: light, props, edges | their own prop files | Pictures inside at day and night, camera never in a wall |
| A33 | outskirts-ochre | The land between Ochre's bases: one memorable sight every 300 to 400 m of a normal drive, no two alike, built from existing kits | `planet/planets/ochre/*hinter*`, `*outskirts*`, `*land*` files | A drive from the first to the third base with a picture every 200 m; frame time not worse by more than 3% on Low |
| A34 | outskirts-tidewell | The land between Tidewell's bases: one memorable sight every 300 to 400 m of a normal drive, no two alike, built from existing kits | `planet/planets/tidewell/*hinter*`, `*outskirts*`, `*land*` files | A drive from the first to the third base with a picture every 200 m; frame time not worse by more than 3% on Low |
| A35 | outskirts-rime | The land between Rime's bases: one memorable sight every 300 to 400 m of a normal drive, no two alike, built from existing kits | `planet/planets/rime/*hinter*`, `*outskirts*`, `*land*` files | A drive from the first to the third base with a picture every 200 m; frame time not worse by more than 3% on Low |
| A36 | outskirts-anvil | The land between Anvil's bases: one memorable sight every 300 to 400 m of a normal drive, no two alike, built from existing kits | `planet/planets/anvil/*hinter*`, `*outskirts*`, `*land*` files | A drive from the first to the third base with a picture every 200 m; frame time not worse by more than 3% on Low |
| A37 | plants | Plants that come back on each planet: check that species differ per planet and look right at Lumi's height, replace the weakest | `art/models/flora/`, `data/plants.json` | A bed of each at 2 m and 10 m, wind on, High and Low |
| A38 | water-things | Things that float and lie at the shore: buoys, planks, reeds, foam at posts, jetties | `planet/sites/water_life.gd`, props. Not the water shaders | Tidewell shore and Verdance lake, before and after, dawn and noon |
| A39 | sky-things | The skies seen from the ground: clouds, moons and rings per planet. Correct what looks painted or repeats | each planet's `*_sky.gdshader` | Noon, dusk and night on each planet. Weather stays as it is |
| A40 | effects | Small effects: dust under wheels, sparks, steam, splashes, the bin's fire. Calm and physical, no glitter | effect scenes and shaders outside Anvil's ground | Short clips before and after, no new frame spike |
| A41 | rocket-looks | The rocket and the shuttle: each tier clearly better than the last, from patched to well made | `art/models/ship/`, `art/models/shuttle/`, `data/rockets.json`, `data/ship_style.json`. The first lift-off is the lead's | Line-up of all tiers; every nozzle, leg and door where the code expects it |
| A42 | vehicles | Sled, boat and the planets' vehicles: same check, same tiers | their model files. Not `systems` races | Line-up; Lumi sits right in each |

## Game

| No. | Job (branch `team/astra-<name>`) | What | Files it may touch | Done when |
|---|---|---|---|---|
| G1 | wren-heard | TAKEN by you. WREN's lines on every planet's route: 60 of 71 on Tidewell seem never to play | `data/planets/*/route.json`, `story.json`, tests. `story/objectives.gd` belongs to the lead: propose, don't edit | A test that walks every step and fails on a silent line. WREN speaks a step's line only with `"radio": true` |
| G2 | icons-missing | TAKEN by you. "heart", "scoop" and other icons show only a dot. Saved work: `team/playtest-icons-missing` 0dc681ed9 | `ui/icon.gd`, `ui/research_icons.gd` | A test that every icon named in data and code exists |
| G3 | finds-ground | TAKEN by you. Every find stands on the ground and can be reached | `data/planets/*/treasures.json`, `finds.json`, tests | A test over all finds of all planets |
| G4 | find-guide | The marker leads to the find that is asked for, not to any find of that base | guide files under `story/`; `story/objectives.gd` only as a proposal | Test per planet |
| G5 | films-stand-still | Lumi slides on from a boost or the sled while a film plays (Verdance, Tidewell, Rime, Anvil; Ochre is repaired, look there) | the planets' film files | Test: speed is zero through each film, control comes back after |
| G6 | wakes-ochre | Ochre: every base wakes in its own way, with a sentence from Juno. The player for it is finished: read docs/WAKES.md on `team/playtest-base-wake` 9d09f69cb and start from that commit | `data/wakes/ochre.json`, `tools/words/new/` | `tests/test_wakes_bases.gd` passes; each act seen drawn |
| G7 | wakes-tidewell | Tidewell: every base wakes in its own way, with a sentence from Juno. The player for it is finished: read docs/WAKES.md on `team/playtest-base-wake` 9d09f69cb and start from that commit | `data/wakes/tidewell.json`, `tools/words/new/` | `tests/test_wakes_bases.gd` passes; each act seen drawn |
| G8 | wakes-rime | Rime: every base wakes in its own way, with a sentence from Juno. The player for it is finished: read docs/WAKES.md on `team/playtest-base-wake` 9d09f69cb and start from that commit | `data/wakes/rime.json`, `tools/words/new/` | `tests/test_wakes_bases.gd` passes; each act seen drawn |
| G9 | wakes-anvil | Anvil: sentences only, its landmarks have shows of their own | `data/wakes/anvil.json`, `tools/words/new/` | as above, no acts |
| G10 | evenings-tidewell | Tidewell: four bases with an evening of their own at half clean. The model is Ochre's (`planet/planets/ochre/evenings.gd`, docs/EVENINGS.md). Saved: no work yet | `data/planets/tidewell/evenings.json`, `planet/planets/tidewell/evenings.gd` | Its own test like test_ochre_evenings.gd; a drawn picture of each evening |
| G11 | evenings-rime | Rime: four bases with an evening of their own at half clean. The model is Ochre's (`planet/planets/ochre/evenings.gd`, docs/EVENINGS.md). Saved: 996b68ebe | `data/planets/rime/evenings.json`, `planet/planets/rime/evenings.gd` | Its own test like test_ochre_evenings.gd; a drawn picture of each evening |
| G12 | evenings-anvil | Anvil: four bases with an evening of their own at half clean. The model is Ochre's (`planet/planets/ochre/evenings.gd`, docs/EVENINGS.md). Saved: 45c72c2c2 | `data/planets/anvil/evenings.json`, `planet/planets/anvil/evenings.gd` | Its own test like test_ochre_evenings.gd; a drawn picture of each evening |
| G13 | marks-ochre | Ochre: something new at each "Clean N%" step (docs/CLEAN_MARKS.md). Saved: `team/playtest-marks-ochre` c5f3d8f6d, nearly done | `data/planets/ochre/marks.json`, `planet/planets/ochre/marks/` | All marks run in a test and are seen drawn |
| G14 | marks-tidewell | Tidewell: the same. Saved: `team/playtest-marks-tidewell` e37dbc9d8, 15 marks, needs review and tests | `data/planets/tidewell/marks.json` and its folder | as above |
| G15 | marks-anvil | Anvil: the same. Saved: `team/playtest-marks-anvil` f0ccaaedc, unfinished | `data/planets/anvil/marks.json` and its folder | as above |
| G16 | goals-tidewell | Tidewell: goals worth following after the story. Model: `team/playtest-goals-rime` fd662e917. Saved: b7f04841c | `data/planets/tidewell/route.json` ("goals" only), tests | Every goal can be reached, none is done by itself, pay has `pay_least` |
| G17 | goals-ochre-anvil | The same for Ochre and Anvil, up to 100% | their `route.json` ("goals" only), tests | as above |
| G18 | roads-ochre | Ochre: surprises along the lamp roads. Saved: `team/playtest-roads-ochre` f96c7ef6e | Ochre's own files | Each surprise in a test and seen once in the drawn game |
| G19 | favours-tidewell | Tidewell: eight favours after the story. Saved: 41e30fb9b | Tidewell's own files | Each can be begun, left, saved in the middle and finished |
| G20 | favours-rime | Rime: six favours of its own after the story | Rime's own files | as above |
| G21 | drift-tidewell | Tidewell: things that drift past, and odd catches. Saved: 7f6dfae9a | Tidewell's own files | Ten minutes at sea without two of the same; nothing in the way of a race course |
| G22 | visions-tidewell | Two more old TVs that show what the planet used to be. Saved: c451da3a4 | `data/planets/tidewell/visions.json` and its film files | Seen drawn from beginning to end; calmer with Reduced motion |
| G23 | visions-rime | The same for Rime. Saved: 76adf14a9, needs review | Rime's vision files | as above |
| G24 | anvil-small-two | Anvil's small systems, the five parked parts. Saved: `team/playtest-anvil-small-two` b95465ef3; its paper under docs/playtest/ says what each still needs | `planet/planets/anvil/fun/`. Not `bowling*.gd` and `curling*`: the minigames thread uses them | One part per PR, tests, a drawn picture |
| G25 | bugs-anvil | Finish `team/playtest-bugs-anvil` dca8f6452 | the files it already touches | Each repair has a test that failed before |
| G26 | bugs-tidewell | Finish `team/playtest-bugs-tidewell-one` 484ab1584 (three files) | the files it already touches | as above |
| G27 | bugs-rime-end | Bug hunt: Rime's last chapter, the bobsled run, the hall's card | Rime's files. Not the races | as above |
| G28 | bugs-new-bodies | Bug hunt: sculpted animals, robots with a character, rocket paints | their files | as above |
| G29 | old-notes | Five old notes: still true? Saved: a9303da47 | whatever is still wrong | Each note answered with a test or a line |
| G30 | play-ochre | Play Ochre from landing to its finish as a new player would, no cheats. Write down where you were lost, bored or stuck, with the minute | `docs/playtest/astra_ochre.md`; repairs as jobs of their own | The paper, and at least five small repairs |
| G31 | play-tidewell | The same for Tidewell | `docs/playtest/astra_tidewell.md` | as above |
| G32 | play-rime | The same for Rime | `docs/playtest/astra_rime.md` | as above |
| G33 | play-anvil | The same for Anvil. Money piles up late (1,800 trillion in hand): report, don't change prices | `docs/playtest/astra_anvil.md` | as above |
| G34 | texts-english | Read every English line a player sees. Plain, short, warm, dry humour, no filler, no AI tone | `tools/polish_words.py` way of working, docs/LOCALIZATION.md | A list of old and new; the word check says 0 faults |
| G35 | texts-german | Read the German translation in the game's screens and repair what sounds translated; then Spanish and French the same way | `locale/*.po` through `tools/words/new/` | as above; nothing cut off at 1280x720 |
| G36 | texts-asian | The same for Japanese, Chinese and Brazilian Portuguese | as above | as above, and all signs are in the fonts |
| G37 | controller | Every screen, job and late chapter with a controller only | input and screen files; no new keys | A table of all screens; a test for each repair |
| G38 | sound-gaps | Things that move or work without a sound, and sounds that are far too loud. Use sounds already in the project | `data/sound*.json`, players of the sounds | A list; nothing loops after its thing is gone |
| G39 | robot-talk | Funny short habits and remarks of robots on planets 2 to 5, a few per planet (docs/ROBOT_CHARACTER.md) | `data/planets/*/robots_character.json` | Never two at once, never during a film or a story line |
| G40 | faster-plays | Test tools: faster play-throughs. Saved: 9e72032d4 | `tools/` only | The same walks pass in less time |
| G41 | planet-six | A guide for whoever builds planet six. Saved: 5561649ae | `docs/` only | Somebody who doesn't know the project can follow it |
