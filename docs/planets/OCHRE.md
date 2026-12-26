# Ochre

## Pace

Measured 23 December 2026 on build `76c06353`, headless, the autoplay bot (`tools/autoplay.gd`), game
minutes at `--time-scale=8`. One run per row unless it says otherwise. Rerun with
`tools/ochre_pace.sh` (below).

> Newer: Lucas's hours mean the time until the next planet opens (23 December). The thread for all planets sets
> Ochre's pace now. The last full play before that: 15% at minute 77, all bases awake at 90, the lamp line done at
> 177, the story over at about 197, 100% at about 229.

### What was asked

A 45 minute `--autoplay` run on Ochre was reported at 27 tiles and 17,300 Glass, against 901 on
Rime and 1,951 on Anvil, and the cause was thought to be junk density. Ochre needs about 830 tiles
for the 15% that opened the next planet then (829 counted in the run that got there).

### What the runs showed

The slow number came from how the test lands on Ochre, not from Ochre's junk.

| Run (45 game minutes unless noted) | Tiles | Glass earned | First tile | Base 2 awake | Base 3 awake |
|---|---:|---:|---:|---:|---:|
| Verdance from a cold start, same bot (reference) | 45 | about 27,000 | 6.0 min | not in 135 min | no |
| Ochre, test landing as it was (no ship, bare tools), density 1.25 | 55 | 38,300 | 2.0 min | never | never |
| Ochre, with the ship (`--rocket`), bare tools, density 1.25 | 82 | 37,300 | 2.0 min | 37.9 min | no |
| Ochre, with the ship, bare tools, density 0.8 | 82 | 39,300 | 2.0 min | 37.9 min | no |
| Ochre, with the ship and Lumi's tools from Verdance, density 1.25 | 234 | 91,400 in hand (earned not logged at 45) | 0.7 min | 16.4 min | 24.9 min |

The last row carried on until Ochre was 15% clean: **93.9 game minutes, 829 tiles, 1,042,000 Glass
earned, 5 bases awake, 27 robots, no robot stuck.** Tiles along the way: 6 at 5 min, 16 at 10,
49 at 20, 113 at 30, 234 at 45, 354 at 60, 746 at 90. The bot never gets lost and never stops to
look around, so a person is slower: about 2.5 hours is a fair reading of this run.

Three things made the first measurement slow:

1. **No ship.** `--planet-start=ochre` gives the arrival kit but not the rocket Lumi arrived in
   (`OrbitSites.rocket_unlocked()` is false, a real arrival sets `GameState.orbit.rocket_owned`).
   The card says "Fly to the next base" from minute 5 and the bot can never do it, so only the home
   base's three Scoopies and Lumi clean for the whole run. On Ochre almost all cleaning past the
   first half hour comes from woken bases (each cleans its own region while Lumi is away,
   `planet/sites/base_keepers.gd`) and from the bigger crews that higher base levels allow.
2. **Bare tools.** Lumi's own upgrades travel between planets (`data/upgrades.json` `travels`,
   `CradleMode.restore_locker`), but the test landing starts with none: a 12-unit chest and the
   slowest scoop. Bare-handed, the six tiles a far base asks for take Lumi about 22 minutes; with
   tools from Verdance they take 5 to 7.
3. **Junk density does nothing to the pace.** `planet/orbit/sphere_field.gd` lays
   `DRAW_PIECES x density` pieces on a tile, then scales their volumes so every tile holds the same
   407 units (`FLAT_HEX_VOL`). More pieces are each lighter. Robots work in units, woken bases in
   whole tiles. Changing density from 1.25 to 0.8 changed nothing that the run-to-run noise does
   not also change (82 tiles both times, Glass within 5%).

Two data facts found on the way (both in shared files, neither changes the pace):

- The density the game uses is **1.25** (`data/planets.json` `ochre.look.junk.density`). The 1.6 in
  `data/planet_looks.json` is overridden by it, and `ochre.pieces_mult` 1.6 is not read on the globe.
- The same `look.junk` block sets `biome` to `dust_dunes`, so the globe draws the shared Dust Dunes
  junk set. `planet/planets/ochre/junk_biome.json` (drill bits, ore sacks, crates, tailings) is not
  used on the globe today. The log line says so: `[planet-looks] ochre junk: set dust_dunes`.

### With all eight bases in the story (23 December, later)

The table above is from the older map: five bases in the story, no finds, no jobs of their own. The numbers
that count now, with solid trash, the hopping test player, the ship and carried tools, a Bot Bay and robot at
every later base, crews 1.0, and the lamp line after the last base:

| | Test-player minutes |
|---|---:|
| 15% clean (the next planet opens) | 78 |
| The last base wakes, the lamp line begins | 108 to 111 |
| The switch is thrown, the story ends | about 167 |
| Longest time on one ask | 12.1 (waking base 3); on the lamp line 9.1 (the road to Bench Cut) |

The minutes on the lamp line: Glass Flats road 3.5, Spring Terraces 5.1, eight Sifters 3.4, Slag Dunes 6.6,
Fallen Wheel 5.4, Bench Cut 9.1, OH-7 6.0 and 4.7 (two halves), Mirror Field 3.8 and 3.7 (two halves), the last
road 3.9, the switch under 1.

These come from one play in two pieces: the test player stood stuck behind the baler for half an hour at the
OH-7 road, so that part was timed again from a save after `tools/autoplay.gd` was fixed. The half hour is taken
out. The planet was already 100% clean in that second piece (the robots went on during the stall), which left
fewer lamps under trash, so the last five walks may be a minute or two longer in a real play. The planet is
76% clean at the Bench Cut road, 84% at the OH-7 road.

A person takes about 1.5 times as long (an estimate until a real playthrough is timed), so about 4 hours to
the end of the story. The target is 5 (200 test-player minutes).

Two traps when reading an older log: trash was not solid in plays before 23 December 11:00, and the test
player stood still on the way to outposts (a trash pile in the way) for up to 25 minutes a time.

### Rerun

```
tools/ochre_pace.sh                      # 45 game minutes, prints the table
tools/ochre_pace.sh 200 long --quit-at-pct=15   # until Ochre is 15% clean
OCHRE_PACE_CARRY="" tools/ochre_pace.sh 45 bare  # Lumi lands with bare tools
tools/ochre_pace.sh --read some.log      # the numbers of an older log
```

The script adds `--rocket` and `--carry-upgrades=...`. The second flag is not in the game: it is a five-line
dev hook for `systems/cradle_mode.gd` (shared file), in `boot()` just before `prepare_new_world_state(carry)`:
split the flag's `id:level,id:level` and set it as `profile["travel_upgrades"]`. Without it the flag is
ignored and the run is the bare-tools row. The carried levels are an assumption
(Compartment 10, Scoop Speed 8, Scoop Width 8, Treads 8, Compactor 6, Baler, Lift II), set at the
top of the script: the bot bought almost nothing in its own Verdance run, so there was no measured
kit to copy. About one wall minute per five game minutes on a free machine.

Limits of these numbers: one run each, a bot and not a person, and the carried kit is a guess. The
Verdance reference bot stalled at "Repair the Wend Bridge" from minute 49, so its later minutes are
not a fair comparison.

### How thinner junk looks

`/mnt/project-files/ochre/pace_before.jpg` (density 1.25, as shipped) and `pace_after.jpg`
(density 0.8, tried locally only): the home base at landing, Low quality, 960x540. The landing
camera looks across the clean pad, so the junk is in the middle distance; the heaps and the litter
line on the horizon read the same in both. Since density does not change the pace, 1.25 stays.

## Bases and landmarks

Each of Ochre's eight bases is built from one of three prefabs (`data/planets.json` `ochre.hubs[]`,
`prefab` + `variant`), but each has its own landmark, ground and buildings so no two look alike from
the play camera or from the air. Code: `planet/planets/ochre/` (`sites.gd` builds a site,
`hubs.gd` the variants, `landmarks.gd` the big landmarks, `excavator.gd` the digger and its wheel,
`motion.gd` what moves).

| # | Base | Landmark (height) | Ground | Ruined (stage 1) | Woken (stage 2+) |
|---|---|---|---|---|---|
| 1 | Old Haul Depot (home) | Ore silo with conveyor gallery (19 m); the gate and name board north of the pad; rail spur with two ore carts under a loading conveyor; shed frame north-east of the yard | plated yard on sand | rust, gallery fallen, cap missing, name board hanging by one end, conveyor head down on the track, one cart off the rails with its ore spilled, shed bare ribs | patched and lit, gallery up, board straight and lit, carts in line under the chute, half the shed sheeted with a lamp under it |
| 2 | The Fallen Wheel | Bucket wheel, 20 m across | pale sand | wheel on its rim, a third under sand, leaning, buckets missing | wheel in a cradle of two A-frames, turning (about a minute a turn) |
| 3 | Spring Terraces | Glass spring dome (13 m) | salt pan, then crops | bare ribs, sand banked on the dome, dry pan | glass, pool, stone flume with running water from dome to pool (stage 3+) |
| 4 | Bench Cut | Wind pump on the top bench (top 33 m above the yard) | red pit gravel, three 4 m benches in banded rock with a haul road cut through them (`OchreHubs.bench_cut`), so the land behind is a straight walk | wheel missing blades, tail hanging, tower leaning, dry tank | wheel turns, tank full, rail on the top bench, crops along the benches |
| 5 | Mirror Field | Receiver tower (27 m) and about 50 sun mirrors, 4.6 x 3.2 m each | pale salt floor | sanded panes, drooped or off their posts, dark receiver | bright panes that turn with the brighter sun, warm receiver |
| 6 | Truck Stop OH-7 | Haul truck OH-7 (12 m), the fuel island under its two-bay canopy, the tin diner, a stack of haul tyres (6 m across each), the stop's sign (13 m) where the lane comes in | oil-darkened sand, a concrete apron with oil stains, ruts in and out | truck low on flat tyres in drifts, far canopy bay down, a pump over, tyres thrown about and half buried, awning hanging, sign by a corner | dug out, rig yellow, canopy straight and lit, hoses on the pumps, tyres stacked, lamp over the diner's door, lit sign |
| 7 | Slag Dunes | Brick smelter stack (36 m) | dark clinker, slag tips up to 7 m | top third fallen and lying at the foot, loose bands | whole, a calm column of heat over the mouth (no smoke), slow red lamps |
| 8 | Sun-Glass Flats | Guyed survey mast (37 m); the pan, one 22 m sheet of deep green fused glass; five glass-cutters' racks | salt crust and dull glass, then pale swept ground with dark glass sheets | mast folded over at two thirds, guys slack, pan sanded over, racks down, sheets in pieces | mast straight, cups turning, top lamp swelling and fading every 5 s, pan clean and catching the suns, cut sheets standing in the racks, low desert plants only |

Rules the builders keep:

- `OchreSites.build` sets meta `landmark` `{pos, top}` on the site node: `pos` is the wake console
  on walkable ground, `top` is where the beacon glows. `HubPurpose.landmark()` reads it.
- Hub 0 keeps |x|, |z| < 11 m clear for the start yard. Landmarks stand 20 m or more from the centre.
- Every base starts empty of machines. The kit buildings (office, shed, tanks) appear from stage 2
  and differ per base: see the `match variant` at the end of `OchreSites._hub_base`.
- Truck Stop OH-7 is laid out in `OchreHubs.truck_stop`: the yard's own spots are inside 15 m of
  the centre, the stop stands round its north side (truck north-west, tank north, island and
  diner north-east, tyres west, sign east). The lizard Load 42 is never shown: under OH-7's front
  bumper there is a worn hollow, a flat rock in the sun, a thin trail between them and a
  driver's tin tag with the name (`_load_42`).
- Old Haul Depot's scenery is `OchreHubs.depot_works` (hub 0 only). The name on the gate is the
  base's own name from the data, translated, in capitals.
- Sun-Glass Flats' glass is one mesh and one material (`OchreHubs.glass_works`, `sunglass_mat`):
  roughness 0.10 to 0.19, no emission, so the suns give a soft highlight and nothing blooms.
- Flat things on the sand (ruts, oil, slab joints, aprons, rail bed) are laid with
  `OchreSites.ground_y`, the exact height of the site's ground patch, and never collide. Rails
  and sleepers do not collide either (too low to be a wall).
- The woken Bucket Wheel turns, so its meshes have no collider; `OchreExcavator._wheel_block` is
  a still, undrawn slab the wheel's size (square below the axle, a block over the cradle's feet).
- Stage 2-3 ("repaired") kit surfaces get a cleaner twin of their material
  (`OchreSites._clean_repaired`): the art kit's repaired wear is half rust.
- A site's kit builder has its own dice. Scrap in a yard is laid with them, and the far yard's
  build spots are laid round that scrap: scenery added before the scrap must put the dice back
  (see the oasis, `okb.rng.state`).
- Per-base ground is set in `OchreSites.ground_look` (uniforms of `ochre_terrain.gdshader`:
  `ground_tint`, `salt_floor`, `slag_amt`, `glass_amt`, `crop_amt`).
- Motion is one `OchreMotion` node per moving part (spinner, blinker, tracker) and is slow by
  design. Turning parts carry `no_collide`; their supports collide. Guy wires do not collide.
- The mirrors are one MultiMesh; the tracker re-aims them five times a second toward the
  brightest DirectionalLight3D in the scene, and lays them flat when no sun is up.
- The stack's heat is one camera-facing card (`ochre_heat.gdshader`, reads the screen texture),
  hidden past 260 m.

Looking at them without the game (about 5 s a still, through the render lock):

```
flock /tmp/gf-render.lock xvfb-run -a -s "-screen 0 960x540x24" godot --path . --rendering-driver opengl3 \
  --resolution 960x540 res://planet/planets/ochre/site_stage.tscn -- --no-intro --quality=0 \
  --ochre-board=/abs/out --ochre-hubs=0,1,2,3,4,5,6,7 --ochre-stages=1,5 "--ochre-cams=air:72,16,35;play:34,5,0"
```

It writes `h<hub>_s<stage>_<cam>.png` and prints draw calls, triangles and a census per base.
Draw calls measured this way, air camera, stage 5, before -> after this pass: depot 228 -> 228,
wheel 151 -> 156, terraces 130 -> 131, bench 229 -> 165, mirrors 204 -> 161, truck stop 121 -> 128,
slag 224 -> 229, glass flats 155 -> 142.
Round 2 (same camera; this run's "before" counts): depot 228 -> 245 (ruined 89 -> 102), truck
stop 129 -> 101 (ruined 85 -> 97), glass flats 140 -> 123 (ruined 85 -> 84).

Still weak after round 2: the truck stop's ruts are pale bands, not worn-in ruts, and its oil
stains are hard to see outside the canopy's shade; from the air the ruined depot differs little
from before (the new things are low among the junk); the diner and the shed are plain boxes and
frames close up; the terrain's own mint glass patches at the flats are paler than the new glass.

## Land between bases

Tag: `[ochre-land]`. Code: `planet/planets/ochre/ochre_hinter.gd` (class `OchreHinter`),
`ochre_hinter_props.gd` (the prop meshes), `ochre_haul_road.gdshader` (the road surface).

What is there, between the eight bases:

- **Haul roads.** Graded tracks link neighbouring bases (a spanning tree plus a few short
  cuts; about 22 km in all). Two tyre ruts, a ragged edge, a reflector post every 40 m, a
  culvert in the dips, a sign where a road meets a base's pad. Roads go round the lakes and
  avoid steep ground. No junk heap is laid on a road hex.
- **Camps.** Every few hundred metres along a road: two to four tin shacks, a shed, a water
  tank on a stand, an outhouse, a length of fence, a stack of stores.
- **Machines.** Half-buried dozer blades, ore carts on a scrap of rail, pipe stacks, giant
  tyres, drill rigs with their mast, and conveyor runs (several lengths in a line, some on
  trestles).
- **Power line.** Pylons march from Mirror Field and from Bench Cut to the home depot. About
  one in eight has fallen; its wires hang to the ground.
- **Survey marks.** Cairns, stakes with a ribbon, tripods, spread thinly everywhere.
- **Curiosities (rare).** A hard hat on a post, plastic flamingos, a row of boots, a bathtub.

Ruined and tidy: each thing has two looks. Ruined it leans, is sunk in a sand drift and is
rusty. Once its own hex is clean and at most one neighbour is still dirty, it stands straight,
the drift is gone and the paint is whole; a fallen pylon stands again and its wires are
strung. Roads lose their sand tongues the same way.

How it works:

- Everything is decided from the planet's seed, nothing is saved. The plan (roads by A* over
  the hex grid, then power line, stops along roads, scatter) is worked out on a thread at
  start (about 0.6 s of work) and never blocks a frame.
- Drawing streams near Lumi (820 m) inside a frame budget; each kind has its own view range,
  so the far land costs little from the air. Colliders exist only within 70 m.
- Solid things register in a keep-out (the land's own, since Ochre has no start-yard one):
  no junk inside or against them, and a soft lane along shack fronts.
- Nothing is placed on a base's pad (146 m at home, 88 m elsewhere), in water or on a shore,
  on a steep slope, on a road, or within 2.5 m of another solid thing.

Hook: `planet/planets/ochre/hooks.gd` `outskirts` builds it. `--no-hinterland` turns it off.

Numbers live at the top of the two scripts (`VIEW_M`, `ROAD_W`, `KINDS` …).

Near and far (23 Dec, round 2):

- Every prop kind has a **far mesh** (`OchreHinterProps.mesh_far`, built by `ochre_hinter_far.gd`):
  the same build calls as the full mesh, but boxes are plain, thin sheets one quad, cylinders
  prisms, thin rods and decals dropped, mounds and boulders melted onto a coarse grid; one
  surface, one shared material, colour per vertex, at most `FAR_TRIS` (320) triangles. Full meshes
  are 320 to 12,300 triangles. A thing further from the camera than `OchreHinterProps.lod_m(kind)`
  (88 m for a marker to 190 m for a fallen pylon; `LOD_BASE_M`, `LOD_PER_M`, `LOD_MAX_M`) is drawn
  as its far mesh, still batched in one MultiMesh per kind and look, without a shadow. The land
  refills when Lumi or the camera has moved 40 m.
- Measured in a rendered run (Low, 960x540, software GL), triangles of the land's props handed to
  the renderer, full meshes only (`--ochre-land-no-far`) -> with far meshes:
  at a camp from the play camera 189,898 -> 51,559; the same camp from 90 m up 187,622 -> 48,678;
  a camp from 170 m away in the air 176,566 -> 12,730 (draw calls of the whole picture 126 -> 95).
  The whole picture at a camp from the play camera is about 2 million triangles, nearly all of it
  junk and ground, so the props were about a tenth of the picture and are now about a fortieth.
- The dozer blade (4.8 m wide, 1.7 m high) and the haul tyre (3.3 m across) were rebuilt:
  `_dozer_blade`, `_tyre` in `ochre_hinter_props.gd`.
- Big junk wrecks: the junk field keeps its wrecks (cars, tree trunks, barriers) off its
  `pile_clear` discs only, not off the junk keep-out, and one stood 0.2 m from a shack. The land
  now hands the field the footprints round a hex as discs just before that hex's wreck is rolled
  (`OchreHinter._wreck_clear`, from `ensure_decided`). The walk check counts wrecks within 0.4 m of
  a solid thing at twelve places (145 wrecks, none against anything).

More dev flags: `--ochre-land-no-far` (full meshes at any distance), and the tour prints
`props handed to the renderer: N full (T triangles), M far (...)` and the picture's triangles
and draw calls at every stop. `tools/ochre_land_preview.tscn` takes `--far` (back row: the far
mesh), `--lumi` (Lumi beside each prop), `--swap`, `--yaw=DEG`, `--dist=M`.

Skyline and verges (23 Dec, round 3; `ochre_hinter_wide.gd`, planned after everything above and only
on ground still free):

- Something tall every 90 to 140 m of road (spires, buttes, headframes, draglines, ore bins, spoil
  heaps, never the same twice running), five arches the road runs under, families of spires further
  out, and fallen stone, dead trees and dry scrub beside the road. The horizon is only about 70 m
  away at eye height, so only tall things fill it.
- Models: `ochre_hinter_rocks.gd` and `ochre_hinter_works.gd`, built with `ochre_hinter_kit.gd`
  (builder, materials, the rock beds' colours). Their shaders are `ochre_land_*.gdshader`. They mix
  colours in sRGB and convert at the end (`OUTPUT_IS_SRGB`), so both renderers should agree; only
  the compatibility renderer has been looked at.
- The road thins out into the sand at its edge and is drawn 7 m wide (`DRAW_W`).
- `tests/test_ochre_land.gd` checks the meshes, their far versions and the places.

Dev flags (after `--`):

| Flag | What it does |
|---|---|
| `--ochre-land-report[=s]` | prints counts and timings after s seconds |
| `--ochre-land-goto=WHAT[,back,side,nth]` | puts Lumi by a camp, road, machine, drill, conveyor, curio, pylon or any prop kind |
| `--ochre-land-tour="spec;spec" --ochre-land-tour-out=PREFIX [--ochre-land-tour-wait=S]` | visits each stop, saves `PREFIX_n.png`, quits; a fifth number is an air camera height |
| `--ochre-land-tidy` | shows everything in its tidy look |
| `--ochre-land-hide` | plans but draws nothing (for "before" pictures) |
| `--ochre-land-sync` | plans on the main thread (timing) |
| `--ochre-land-walk` | runs `tools/ochre_hinter_walk.gd`: checks the whole plan and flood-fills on foot round twelve places (junk on blocked ground, wrecks against things); prints `[ochre-walk] PASS` or `FAIL` |

`tools/ochre_land_preview.tscn` shows the props in a line without the planet.

Planet 2, the desert strip-mine world. Each worker's piece has its own section here.

## Finish moment

When Ochre reaches 100% clean, a film plays before the look back, the "Ochre is restored. System: N%." line and the letter: **the pit as it was, the spring breaking through, and the pit as an oasis at sundown with every lamp of Sam's line awake**. 49 seconds, no words, no new characters, calm. Space or A pauses it, Esc or B skips it.

What the player sees:

| # | Shot (`id`) | Seconds | What happens |
|---|---|---|---|
| 1 | `found` | 0 to 3.6 | Before. The whole pit from above the far rim, dry and pale under blowing dust, a puddle of sludge at the bottom, the mine's dead machines on the wide bench. |
| 2 | `still` | 3.6 to 6.2 | Before. The wide bench: the broken wind pump, fallen mirrors, a dead haul truck, the giant digger with its boom down. |
| 3 | `dome` | 6.2 to 10.4 | Spring Terraces. The dry pool bed darkens from the middle out and beads with water. Lumi and Juno watch. |
| 4 | `well` | 10.4 to 14.8 | Low over the pool: water wells up, fills it and leaves through the gap in the terrace walls. |
| 5 | `rim` | 14.8 to 19.2 | The water falls over the rim, a narrow tongue that thickens into a sheet. |
| 6 | `benches` | 19.2 to 24.2 | Down the benches fall by fall; on each one a pool fills to both sides, and green comes up behind it. |
| 7 | `pond` | 24.2 to 29 | The pit floor, low over the pond as it clears and fills, reeds, flowers and herons at its edge. |
| 8 | `green` | 29 to 36 | After, from the same place as shot 2: grass, flowers and palms follow the stream, the player's robots plant and water, the digger stands repaired, the pump turns, the mirrors catch the suns, cranes fly over. |
| 9 | `sundown` | 36 to 49 | Lumi and Juno on the rim as the suns go down. The lamp beside him wakes. The camera rises to the very view of shot 1: water on every bench, and the light runs round the rim, down the haul roads and out over the plain until all 332 lamps and all eight bases are lit. Fade to black. |

### Where it lives

| File | What it is |
|---|---|
| `data/planets/ochre/finish_shots.json` | Every number: shots, cameras, the hours (`light`), what happens when (`tracks`), sounds, what grows and stands on the set. The `_doc` fields explain each one. |
| `story/finish/ochre_finish.gd` | The film (`OchreFinish`). `OchreFinish.play(host, {"world": world}, done)` adds it under `host` and calls `done` when the game has the screen back. Built on `story/cine.gd` (black bars, pause, skip, hand-back of camera, HUD and controls). Every shot is drawn once behind the black before the first is shown. |
| `story/finish/ochre_finish_set.gd` | The set (`OchreFinishSet`): a pit of its own in its own 3D world, shown under the bars: ground, water, sky, Spring Terraces, wind pump, mirrors. The ground is worked out on worker threads, the rest built a piece a frame under black. |
| `story/finish/ochre_finish_life.gd` | Plants, rocks, machines, robots, birds, Lumi and Juno, the lamp line and the bases' lights (`OchreFinishLife`). |
| `story/finish/ochre_finish_*.gdshader` | `ground` (rock in beds, scree, gravel, damp, grass), `water` (pool, pond and the benches' pools, mirrors the film's own sky), `stream` (falls and level runs), `plant` (grows in the shader), `spray`, `wet` (the dark pool bed), `dust`, `glint`. `ochre_finish_lib.gdshaderinc`: the pools' outline, shared by ground and water. |
| `tools/ochre_finish_preview.tscn` | Plays the film without the globe. |
| `tools/ochre_finish_stills.sh`, `tools/ochre_finish_render.sh`, `tools/ochre_finish_check.sh` | Pictures of single moments, the whole film as a contact sheet, and the "same world" check. |
| `tests/test_ochre_finish.gd` | The shot table is whole, before and after share a view; played through, skipped, freed midway or while it is built, the film hands the screen back. |

The film is not in the game world. It writes nothing to the save and moves nothing in the world, so watching it, skipping it at any moment or closing the game in the middle leaves the same world. The film always shows all 332 lamps lit; it does not look at how many the player has woken in the world, and it wakes none there.

### Changing it

- **Timing, cameras, what happens when:** edit `data/planets/ochre/finish_shots.json`. A camera position is `[x, y, z]` in metres from a named place: x is to the right when looking down the stream, y is up, z is back up the slope. How far the water has come (`tracks.front`) is in metres along the stream or a place name (`crest`, `bench_top+40`). The film prints the real lengths when it starts: `[ochre-finish] set built: stream 434 m (crest 42, bench 239-389, pond 427)`.
- **Before and after:** `found` ends and `sundown` ends on the same camera, `still` and `green` share theirs. Change both or neither (the test looks).
- **The hour and the air:** `light`. `day` holds every number; `spring`, `found`, `gold` and `dusk` only what differs. At sundown the still water passes from the low gold sky to the high blue one (`mirror_*`), which is what makes it read as water from across the pit. A shot's `look` may be `[from, to]`.
- **Sound:** recorded takes from the planets' sound set (`ochre_seep`, `ochre_well`, `ochre_fall`, `ochre_stream`, `ochre_pond`, `ochre_pump`, `ochre_glint`, `ochre_swell`) over the planet's own warm wind; `beds` are loops, `sfx` are single sounds by name. Not yet judged by ear.
- **The falls:** the set finds every fall of the stream itself and prints where they land (`[ochre-finish] 11 falls: 65, 88, 110 ...`, metres along the stream); the `front` track uses those numbers to put the water at a lip when a shot opens.
- **Reduced motion:** the camera stands still where each shot would have ended.

### Seeing it

One picture at chosen seconds (about two minutes, through the render lock):

    tools/ochre_finish_stills.sh 2,5,9,13,17,22,27,33,39,47

The whole film as a contact sheet (one picture a second; 10 to 15 minutes on the shared box; `5` instead of `10` gives two a second on two sheets):

    tools/ochre_finish_render.sh screenshots/ochre_finish 10
    # writes screenshots/ochre_finish/frames/f_*.jpg and sheet_01.jpg

Headless, script errors only:

    godot --headless --path . --fixed-fps 10 res://tools/ochre_finish_preview.tscn -- --no-intro

In the real game:

    godot --path . -- --fresh --planet-start=ochre --orbit-planet=ochre --orbit --no-intro --all-tech --planet-restore=40

`--all-tech` is needed on a fresh Ochre: without the later planets' tools the planet stops at 75% and `--planet-restore` does nothing.

Dev flags: `--ochre-finish-at=S` starts S seconds in, `--ochre-finish-skip-at=S` presses Esc at S, `--ochre-finish-pause-at=S` presses Space at S and again 30 frames later, `--ochre-finish-state` prints what the film could have disturbed before and after (`same world: true`), `--no-finish-film` (read by the hook) goes straight to the report. `--intro-frames=DIR --intro-every=K` saves the film as pictures, as for the opening film.

The check that the world is the same however the film ends:

    tools/ochre_finish_check.sh          # watched, skipped at the start, the middle, the last fade, paused then skipped
    tools/ochre_finish_check.sh --quick  # watched and skipped in the middle

Each case is the real game, headless. The game keeps running under the film and writes a few notes of its own in that time (time of day, the sky's turn), so the check first runs the same stretch with no film (`--ochre-finish-control`) and a film case may only show notes that run shows too.

### The hook in the game

`planet/planets/ochre/hooks.gd` `finish(world, ctx)` returns `OchreFinish.play(world, {"world": world})`; the shared game calls it once at 100% and carries on with the report when the film emits `finished`.

Planet 2: a desert strip mine under two suns. Money is Glass. Each worker on Ochre adds a section
to this file for their piece.

## Side moments

Six small places to play at once the next planet is open, never needed for the story and without prices.
`planet/planets/ochre/moments/`: `ochre_moments.gd` (owner), `ochre_moment.gd` (base class and tools), one
`ochre_moment_<id>.gd` each, and `tests/test_ochre_moment_<id>.gd`. Places are in each base's own frame (x, z).

| Id | Where | What Lumi does | Parts |
|---|---|---|---|
| `mirrors` | Mirror Field, x 46 to 94, z -36 to 44 | turns hand mirrors until the sunbeam reaches a lantern, a boiler, a pump and a coloured window | 4 |
| `gates` | Spring Terraces, x -86 to -38, z -33 to 34 | shares the spring between eight gates until six dry gardens are full | 6 |
| `organ` | Bench Cut, round (-13, 21) | puts up three drill pipes and plays back the shift's song | 7 |
| `photos` | box at the truck stop (23.6, -25.3), cameras at six bases | finds where Sam stood and sees then and now | 6 |
| `camps` | five camps along the roads, by a rule from the plan | a kettle, a flag, a radio, a name board, a string of lamps | 5 |
| `bells` | Slag Dunes, x 15 to 55, z -58 to -26 | mixes coloured sand, blows glass bells and hangs them | 6 |

Play or show one: `--fresh --save-dir=mo --planet-start=ochre --orbit-planet=ochre --orbit --no-intro --rocket
--ochre-moment=<id>` (more flags at the top of `tools/ochre_moment_preview.gd`). Saved in
`GameState.flags.ochre_moments`, counted in `GameState.stats.ochre_m_<id>`. They open once all eight bases are awake.
All six are steps between the lamp roads (`ochre_camps_two`, `ochre_gates`, `ochre_bells`, `ochre_camps`, `ochre_organ`,
`ochre_photos`, `ochre_mirrors`), so never more than two stretches of road follow each other; the step pays the goal it stands for. The card asks for the rest, and for these on a save that was
past them, between the cleaning goals from 20% to 50% (`ochre_side_<id>`, `"trail": "moment"`). `ochre_drawings` leads
to the boards of the late works (docs/LATE_WORKS.md): looking is enough.

## Clean marks

One thing for good at each of the 21 "Clean N%" steps (docs/CLEAN_MARKS.md is the shared part). Rows in
`data/planets/ochre/marks.json`, one script each in `planet/planets/ochre/marks/`; props shared in `marks_early_props.gd`
and `marks_late_props.gd`, rides in `marks_late_ride.gd`. New scripts go into `preload.json` too.

- **1 to 45%: Sam's list** for the morning after the mine closed. The board at the depot (1%) shows the jobs (`title` in
  each row); a job is ticked when its step is reached. The little digger (2%, base 1), the duck whistle (3%, 0), the
  washing (4%, 2), the sundial (20%, 4), the lunch lift (25%, 3), the ball (30%, 5), the cutters' window (35%, 7), the
  last pour (40%, 6), the statue of the new starter (45%, 0).
- **50 to 100%: B shift's suggestion box** (50%, base 0). The robots carry out the slips from No. 10 up to No. 1: swing (55%, 5),
  dominoes (60%, 4), bench (65%, 3), raked slag (70%, 6), seats on the wheel (75%, 1), curling (80%, 7), sea (85%, 2), balloon
  (90%, 6), who ate the sandwich (95%, 0), one table (100%, 2). The sandwich question runs through them and is
  answered at 95%.

`tests/test_ochre_marks_land.gd` builds the real planet and measures each mark's ground against walls, roads, races, the
side moments, the yards, the Museum, the late works and the painted signs. If something takes new ground near a base,
run it.

## Guided play

All eight bases, the lamp line and The last order are on the way to 25% (`main_path` 8 in planet.json), with a build or a cleaning mark between
them. A base's fly and wake steps are never goals in route.json: the shared game makes them (the planet smoke
check fails on hub goals in a planet's own goal chain). Their reasons are in story.json under `steps`.

Ochre's card from the landing to 100%. The data is `data/planets/ochre/route.json` (the steps and goals),
`data/planets/ochre/chapters.json`, `story.json` and `hubs_text.json` (chapters, reasons, base
text; they reach the game through the shared files `data/chapters.json`,
`data/story_reasons.json` and `data/planets.json`). `tests/test_ochre_route.gd` checks all of it.
To change a line, edit it in those files; ids are save keys and must not be renamed.

The story in one breath: the miners dug Ochre first and left everything where it fell. Lumi
clears their depot, wakes the fallen Bucket Wheel to grind the slag, opens the spring under the
dome (the first green), takes power for the trip home from the wind pump and the sun mirrors and
fuel from the parked haul truck OH-7 (a lizard, "Load 42", lives under it). At 25% WREN gets a fix
on the call for help: it comes from the next world. From there the goals run to 100%, where the
spring breaks through and runs across the pit (the finish film is another piece).

### How the card works here

- **Story steps** (`objectives`) run one at a time, landing to 25%. Each has a title, a one-line
  why on the card (`desc`) and a line WREN says as it starts (`lines`). WREN is silent until the
  signal tower stands, so step 1's line is never heard; the card and Juno carry it.
- `{"hub": k}` in the file stands for base k's generated steps: a rocket upgrade when the rocket
  cannot keep k bases, "Fly to the next base" (the why is the base's `reason` in
  `data/planets.json`), "Wake base k of 8" (the why is `goal_reasons.by_planet.ochre` in
  `data/story_reasons.json`). At the base the card follows its local jobs: clean 6 hexes, build its
  workbench, wake the landmark. Every base also builds a
  Bot Bay and a first robot before its wake (`hub_defaults` in `planet.json`), so its crew keeps cleaning
  after Lumi has left Ochre. Later bases add to that (`chain` on the base): Bench Cut 1 outpost repair,
  Mirror Field a second robot, Truck Stop OH-7 2 outposts, Slag Dunes a second robot and 1 outpost,
  Sun-Glass Flats 2 outposts.
- The flight onward goes on the card once Ochre is 25% clean **and** the card has come to its last step
  (`leave` in `homeward.json`: `pct` and `story`). Back on Ochre, the **goals** take over,
  one at a time in file order, each with its own reason and a reward in Glass and Parts.
  A goal that already holds when its turn comes is paid quietly.
- Past 75% Ochre needs the Tide Pump and past 90% the Heat Core (`data/homeward.json`
  `needs_tech`); the 80% and 95% goals say so on the card.
- Order that other tests lean on: `ochre_depot` first, `tower` second, `ochre_sam_1` third, then base 2; `ochre_exit` last.
- The second act, Sam's lamp line (below), and The last order come before `ochre_exit`: Lucas's five hours count
  until the next planet opens.

### The story steps

| # | Chapter | Step id | On the card | Beam goes to | Why (card) | WREN says |
|---|---|---|---|---|---|---|
| 1 | 1. Two suns | `ochre_depot` | Clean 3 hexes on Ochre | the outlined hex | Clear the old depot so we can trace the miners' tracks. | A trail of slag leads from the depot to a wheel as tall as a house. |
| 2 | 1. Two suns | `tower` | Build the signal tower | workbench | Workbench, under Base. Then WREN can talk to you. | Build the tower, Lumi. Then I can stay with you. |
| 3 | 1. Two suns | `ochre_sam_1` | Find one of Sam's things | the find itself | His lunch tin is under the trash near the depot. | Someone left a lunch tin out here, Lumi. There's still a name on the lid. |
| 4 | 2. The Fallen Wheel | `hub_fly_2` | Fly to the next base (The Fallen Wheel) | the rocket | The big digger's wheel still turns. Clear it and it can grind the slag for us. | (the why) |
| 5 | 2. The Fallen Wheel | `hub_wake_2` | Wake base 2 of 8 | the base's own jobs, then its Bucket Wheel | Clear the Bucket Wheel and wake it. It grinds slag into sand a Sifter can clean. | (the why) |
| 6 | 2. The Fallen Wheel | `ochre_sam_2` | Find two of Sam's things | the find itself | His shift tally is under the trash at the Fallen Wheel. | Sam Okafor, B shift. He hung his tally by the wheel every morning. |
| 7 | 3. A depot of our own | `ochre_bay` | Build the Bot Bay | workbench | Workbench, under Base. The depot needs its own workshop. | The miners left their robot workshop in its crate. Let's unpack it. |
| 8 | 3. A depot of our own | `ochre_base2` | Rebuild the depot to level 2 | workbench, Upgrades tab | Workbench, Upgrades tab. Room for one more robot. | Put a roof on the old depot, Lumi. The crew will need the shade. |
| 9 | 3. A depot of our own | `ochre_sifter` | Build a Sand Sifter | the Bot Bay | At the Bot Bay. Its drum sifts trash out of the sand. | Ochre has a robot of its own. Soft tyres, so it never sinks in a dune. |
| 10 | 3. A depot of our own | `ochre_hex20` | Clean 20 hexes on Ochre | the outlined hex | Follow the marker. Your Sand Sifter's hexes count too. | The wheel has ground the slag fine. Let the Sifter take the sand and you take the rest. |
| 11 | 4. Water under glass | `hub_fly_3` | Fly to the next base (Spring Terraces) | the rocket | There is water under that dome. Water means green, even here. | (the why) |
| 12 | 4. Water under glass | `hub_wake_3` | Wake base 3 of 8 | the base's own jobs, then its Spring Dome | Open the Spring Dome. The first green on Ochre starts at the water. | (the why) |
| 13 | 4. Water under glass | `ochre_sam_3` | Find all three of Sam's things | the find itself | His dust goggles are under the trash at Spring Terraces. | Sam took his breaks up here, in the shade. I think he left his goggles. |
| 14 | 4. Water under glass | `ochre_green` | Clean 1% of Ochre | the outlined hex | Clean the marked hexes. Grass follows the water downhill. | Look at the terraces, Lumi. That is the first green Ochre has grown since the mine closed. |
| 15 | 4. Water under glass | `ochre_base3` | Rebuild the depot to level 3 | workbench, Upgrades tab | Workbench, Upgrades tab. The spring can water a real depot. | There is water on Ochre now. The depot can grow with it. |
| 16 | 5. Wind and mirrors | `rocket_tier_2` | Upgrade the rocket to Mk II | workbench, rocket row | Fit Mk II Glide at the workbench to reach Bench Cut, up on the pit's rim. | (the why) |
| 17 | 5. Wind and mirrors | `hub_fly_4` | Fly to the next base (Bench Cut) | the rocket | The wind never stops in the pit. Wake the wind pump and it makes power for home. | (the why) |
| 18 | 5. Wind and mirrors | `hub_wake_4` | Wake base 4 of 8 | the base's own jobs, then its Wind Pump | Wake the Wind Pump on the top bench. It is the first of our power for home. | (the why) |
| 19 | 5. Wind and mirrors | `ochre_seed` | Clean 2% of Ochre | the outlined hex | Clean marked hexes near any base. Your crews help too. | The wind used to carry dust across the whole pit. Today it carried a seed. |
| 20 | 5. Wind and mirrors | `hub_fly_5` | Fly to the next base (Mirror Field) | the rocket | Two suns and a field of mirrors. Clean them and they fill the rest of our power. | (the why) |
| 21 | 5. Wind and mirrors | `hub_wake_5` | Wake base 5 of 8 | the base's own jobs, then its Sun Mirrors | Turn the Sun Mirrors back to the suns. They fill the rest of our power. | (the why) |
| 22 | 5. Wind and mirrors | `ochre_sifters3` | Run 3 Sand Sifters | the Bot Bay | At the Bot Bay. Sifters clear the sand round the mirrors. | The mirrors stand knee deep in sand. Sifters can clear it without a scratch. |
| 23 | 5. Wind and mirrors | `ochre_power` | Clean 3% of Ochre | the outlined hex | Fly to new bases. Each one you wake cleans while you’re away. | Wind and two suns, Lumi. That is all of Ochre's power. Now we need a full tank. |
| 24 | 6. Load 42 | `rocket_tier_3` | Upgrade the rocket to Mk III | workbench, rocket row | Fit Mk III Halo at the workbench. Truck Stop OH-7 is a long way out. | (the why) |
| 25 | 6. Load 42 | `hub_fly_6` | Fly to the next base (Truck Stop OH-7) | the rocket | The truck's tank is still full. That fuel is for our last flight home. | (the why) |
| 26 | 6. Load 42 | `hub_wake_6` | Wake base 6 of 8 | the base's own jobs, then its Haul Truck OH-7 | Clear haul truck OH-7 and tap its tank. Mind the lizard under the bumper. | (the why) |
| 27 | 6. Load 42 | `ochre_base4` | Rebuild the depot to level 4 | workbench, Upgrades tab | Workbench, Upgrades tab. Sun panels for the depot's roof. | The mirrors have light to spare. Give the depot a roof that makes power. |
| 28 | 6. Load 42 | `ochre_charge` | Clean 4% of Ochre | the outlined hex | Clean marked hexes near any base. Every crew counts. | OH-7's fuel is aboard and the cells are charging. Now the dust, Lumi. |
| 29 | 7. Slag and glass | `hub_fly_7` | Fly to the next base (Slag Dunes) | the rocket | Slag Dunes, at the rocket. The old smelter there made every brick of Glass. | (the why) |
| 30 | 7. Slag and glass | `hub_wake_7` | Wake base 7 of 8 | the base's own jobs, then its Smelter Stack | Light the Smelter Stack. Its crew can clear the dunes of waste rock. | (the why) |
| 31 | 7. Slag and glass | `ochre_sifters5` | Run 5 Sand Sifters | the Bot Bay | At the Bot Bay. The dunes between the bases are theirs. | The stack is lit, and the dunes round it are loose. Five drums could keep up. |
| 32 | 7. Slag and glass | `hub_fly_8` | Fly to the next base (Sun-Glass Flats) | the rocket | Sun-Glass Flats, at the rocket. The suns melted the sand there to glass. | (the why) |
| 33 | 7. Slag and glass | `hub_wake_8` | Wake base 8 of 8 | the base's own jobs, then its Survey Mast | Raise the Survey Mast. From the flats it can see all eight bases. | (the why) |
| 34 | 8. The lamp line | `ochre_lamp_1` | Light the first lamp | the lamp | It stands where the haul road leaves the depot. | I found Sam's map, Lumi. A lamp every forty paces, so nobody got lost in the dust. |
| 35 | 8. The lamp line | `ochre_road_glass` | Light the road to Sun-Glass Flats | the next dark lamp, or the rocket | Lamps wake as you pass. A buried one needs its hex clean. | It still works! Walk the road and the rest will wake. The rocket will meet you at the far end. |
| 36 | 8. The lamp line | `ochre_road_spring` | Light the road to Spring Terraces | the next dark lamp, or the rocket | It starts at Sun-Glass Flats. Follow the marker. | Sam wrote inside the last lid. The Flats. Goggles on, even at night. |
| 37 | 8. The lamp line | `ochre_sifters8` | Run 8 Sand Sifters | the Bot Bay | At the Bot Bay. The next road runs through the dunes. | The spring. Fill every bottle, he wrote. Next is the dune road. Send more drums ahead. |
| 38 | 8. The lamp line | `ochre_road_slag` | Light the road to Slag Dunes | the next dark lamp, or the rocket | It starts at Spring Terraces. Follow the marker. | For the dune road he wrote: if the dust comes, stay by a lamp. One of us will come. |
| 39 | 8. The lamp line | `ochre_road_wheel` | Light the road to the Fallen Wheel | the next dark lamp, or the rocket | It starts at Slag Dunes. The rocket meets you there. | The smelter. Warm your hands, then keep walking. He knew every lamp by heart. |
| 40 | 8. The lamp line | `ochre_road_bench` | Light the road to Bench Cut | the next dark lamp, or the rocket | It starts at Slag Dunes and climbs to the pit's rim. | Sam brought all of B shift down this road in the big storm. He counted them twice. |
| 41 | 9. The road home | `ochre_base5` | Rebuild the depot to level 5 | workbench, Upgrades tab | Workbench, Upgrades tab. The long roads need its power. | That is the high side lit. The long roads need more power than the depot has now. |
| 42 | 9. The road home | `ochre_road_truck_half` | Light half the road to OH-7 | the next dark lamp, or the rocket | The longest road on Ochre. It starts at the depot. | The longest road of all, Lumi. Sam says to bring a song for this one. |
| 43 | 9. The road home | `ochre_road_truck` | Light the road to Truck Stop OH-7 | the next dark lamp, or the rocket | On from the halfway lamp. Follow the marker. | Halfway. Sam slept here once, against the wheel of a truck. Best night of the job, he wrote. |
| 44 | 9. The road home | `ochre_road_far_half` | Light half the road to Mirror Field | the next dark lamp, or the rocket | It starts at Sun-Glass Flats. Take the rocket there. | The truck stop. Say good night to the lizard, he wrote. So it was here all along. |
| 45 | 9. The road home | `ochre_road_far` | Light the road to Mirror Field | the next dark lamp, or the rocket | The second half runs down to the mirrors. Follow the marker. | He wrote about rain in this one. It rained here once. He drew a star next to it. |
| 46 | 9. The road home | `ochre_road_last` | Light the last road | the next dark lamp, or the rocket | From Mirror Field to the lit road by OH-7. | No note in the next one. The mine closed before Sam got this far. It is ours to finish. |
| 47 | 9. The road home | `ochre_switch` | Switch on Sam's lamp line | the signal tower | At the depot's signal tower, press E. | That was the last lamp. The switch for the line is at the depot's tower. Let's go home. |
| 48 | 10. The last order | `ochre_haul_call` | Answer the call from OH-7 | OH-7's cab, or the rocket | At Truck Stop OH-7, press E in front of the old truck. | Lumi, OH-7 has seen the lights. After all these years, the old truck is calling the depot. |
| 49 | 10. The last order | `ochre_load_glass` | Load six crates of Glass | the nearest crate or pot | At Slag Dunes, press E at each crate beside the little truck. | One order left: load 42. OH-7 can't roll any more, but his little brother OH-3 can. |
| 50 | 10. The last order | `ochre_haul_spring` | Bring OH-3 to Spring Terraces | the next stone or gate on his road | Go ahead and clear his road. He waits if you fall far behind. | Glass bricks, for a wall. The rest is at the spring. Walk ahead, Lumi, and he won't have to stop. |
| 51 | 10. The last order | `ochre_load_green` | Load six young plants | the nearest crate or pot | At Spring Terraces, press E at each pot beside the truck. | So that is load 42. A garden! The truck stop's cook ordered it, for the shade. |
| 52 | 10. The last order | `ochre_haul_flats` | Bring OH-3 to Sun-Glass Flats | the next stone or gate on his road | Roll the stones aside and open the gates. | Gently now, OH-3. The palms have never been on a truck before. |
| 53 | 10. The last order | `ochre_haul_mirror` | Bring OH-3 to Mirror Field | the next stone or gate on his road | The long way round. Go ahead and clear his road. | OH-7 keeps asking where his load is. I told him: under the lights, and on its way. |
| 54 | 10. The last order | `ochre_haul_home` | Bring OH-3 to OH-7 | the next stone or gate on his road | The last stretch. The truck stop is at the end of the lights. | Last stretch, Lumi. OH-7 has switched on his headlights. One of them still works. |
| 55 | 10. The last order | `ochre_garden` | Plant the garden at OH-7 | the nearest empty bed | Press E at each round bed in front of the old truck. | Right here, by his bumper. Leave the middle free. Somebody lives there. |
| 56 | 10. The last order | `ochre_exit` | Clean 25% of Ochre | the outlined hex | Help the crews clear the dust while WREN traces the signal. | There's a voice under the static. Let's see if we can get a fix on it. |

Planet-% steps show the engine's own title on the card ("Clean 5% of base areas").

### The lamp line (the second act)

After the last base the card asks for a different kind of work: walking. Sam Okafor kept a line of lamps
along the haul roads so that nobody got lost in the dust, and the mine closed before he had finished it. A lamp
stands every 40 m beside each of the eight roads (332 in all). A lamp wakes when Lumi comes within 13 m; every
sixteenth one is under the trash and waits until its hex is clean. Past the middle of a road the rocket goes on to
the base ahead. Each lit road stays lit, and shows from the air. When all eight are lit, the switch at the
depot's signal tower plays a 25 s film: the evening falls, the light runs out along the roads from the depot,
and every base answers with a light that stays.

- Code: `planet/planets/ochre/ochre_lamp_line.gd` (lamps, the save, where the card points),
  `ochre_lamp_switch.gd` (the film and the bases' lights), two shaders beside them. The lamp itself is
  `OchreHinterProps` kind `lamp`.
- A step with `"trail"` in route.json is done by this node (`PlanetSteps.trail`): `lamp`, `road` (its `key` is
  the road, `ochre_road_<base>_<base>`, counted in lamps) or `switch`. `from` is the base to fly to when Lumi is
  far from the road. `target` is the road's lamp count (the two
  longest roads are asked for in halves): if the globe's seed, the bases or `EVERY` change, run the
  check below, which prints both numbers.
- Saved: `GameState.flags.ochre_lamps` (a digit a lamp) and `ochre_line_lit`.
- Check and pictures: `godot --headless --path . -- --fresh --save-dir=lamps --planet-start=ochre
  --orbit-planet=ochre --orbit --no-intro --rocket --ochre-switch` (rendered, `--ochre-switch=/abs/dir` saves a
  picture a second). `--ochre-lamp-walk=8 --autoplay --time-scale=8` walks the roads. `tests/test_ochre_lamps.gd`.

### The last order (the chapter after the switch)

`planet/planets/ochre/ochre_last_haul.gd` (`OchreLastHaul`, owned by the lamp line, which hands it the steps with
`"trail": "haul"`). OH-7 has one order left, load 42, and can't roll. Lumi loads his little brother OH-3 at Slag
Dunes and Spring Terraces and leads him 7.8 km over four of the lit roads to the truck stop, where the load
becomes a garden before OH-7's bumper. The last scene shows it in the evening; WREN reads `story.json` "load_42".

- OH-3 drives by himself at 10 m/s, 13 when Lumi is well ahead, and waits when Lumi is more than 320 m away or
  stands before his wheels. Every 210 m there is a stone to roll aside, a gate to open, or a bump that throws a
  crate off behind him. All of them want one press of E; stones and gates can be cleared before he comes, so whoever
  walks ahead keeps him rolling. Nothing is timed and nothing can be lost.
- A drive counts in tenths of its way. It is done 14 m before his halt, so Lumi standing there can't hold it up.
- `GameState.flags["ochre_haul"]` keeps where he is, what is cleared, loaded and planted; `ochre_load_42` is set when
  the last scene ends. A save that was closed during that scene plays it again.
- On the ground of older saves these roads don't exist: loading and driving count as done, the garden stays.
- Run it: `--ochre-haul=60 --autoplay` (minutes), pictures: `--ochre-haul-shots=DIR`. Tests: `tests/test_ochre_last_haul.gd`.

### Chapters

| # | Title | Starts at | WREN as it starts | Said as it ends |
|---|---|---|---|---|
| 1 | Two suns | `ochre_depot` | Two suns up, Lumi. Start where the miners stopped. | The old depot is clear, and WREN is on the air. |
| 2 | The Fallen Wheel | `hub_fly_2` | The big wheel fell the day the mine closed. It can still turn. | The Bucket Wheel is turning again. |
| 3 | A depot of our own | `ochre_bay` | They left this depot as it fell. Let's make it ours. | The depot has a Bot Bay, a roof and a Sand Sifter. |
| 4 | Water under glass | `hub_fly_3` | There is water under Ochre. I can hear it in the old pipes. | The spring is open, and grass is following it. |
| 5 | Wind and mirrors | `rocket_tier_2` | Now the power, Lumi. Wind from the pit and light from two suns. | The wind pump and the mirrors are charging the rocket. |
| 6 | Load 42 | `rocket_tier_3` | One haul truck never left. Its tank is still full. | OH-7's fuel is aboard, and the depot runs on the suns. |
| 7 | Slag and glass | `hub_fly_7` | Two bases left, Lumi. The smelter, and the glass past it. | All eight bases are awake, and WREN has a fix on the call. |
| 8 | The lamp line | `ochre_lamp_1` | One job left on Sam's list, Lumi. The lamps along the haul roads. | The high roads are lit, from the depot to Bench Cut. |
| 9 | The road home | `ochre_base5` | Half the line is lit. The other half goes the long way round. | Every road on Ochre is lit. Nobody gets lost here again. |
| 10 | The last order | `ochre_haul_call` | Somebody saw the lights, Lumi. He is calling from the truck stop. | Load 42 is delivered. OH-7 has a garden, and no more orders. |
| 11 | The whole pit | `ochre_pct_20` | The crews can hold Ochre now. Every hex from here is a gift. | Ochre is clean. The spring runs across the pit. |

Chapter 11 starts at a goal.

### Goals, 25% to 100% (20% and 25% already hold and are paid quietly)

| # | Goal id | On the card | Done when | Why (card) | Reward |
|---|---|---|---|---|---|
| 1 | `ochre_pct_20` | Clean 20% of Ochre | 20% of base areas clean | One fifth of the pit. The crews keep cleaning while you are away. | 20 million Glass, 100 Parts |
| 2 | `ochre_side_mirrors` | Light Sam's old sun line | 4 of its parts done | At Mirror Field. Turn the hand mirrors and lead the sunbeam on. | 50 million Glass, 100 Parts |
| 3 | `ochre_pct_25` | Clean 25% of Ochre | 25% of base areas clean | At 25% the miners' Deep Drill is ours. Verdance needs it. | 30 million Glass, 150 Parts |
| 4 | `ochre_side_gates` | Water the six dry gardens | 6 of its parts done | At Spring Terraces. Raise and lower the gates to share the water. | 30 million Glass, 150 Parts |
| 5 | `ochre_pct_30` | Clean 30% of Ochre | 30% of base areas clean | The dust is thinner now. You can see the far rim of the pit. | 30 million Glass, 150 Parts |
| 6 | `ochre_side_organ` | Bring back the wind organ | 7 of its parts done | At Bench Cut. Put up the pipes, then play back what you hear. | 40 million Glass, 150 Parts |
| 7 | `ochre_pct_35` | Clean 35% of Ochre | 35% of base areas clean | Grass is holding on the pit's first step. It is the hardest one. | 30 million Glass, 150 Parts |
| 8 | `ochre_side_camps` | Wake B shift's five camps | 5 of its parts done | Along the haul roads. Each camp has one thing you can bring back. | 60 million Glass, 150 Parts |
| 9 | `ochre_pct_40` | Clean 40% of Ochre | 40% of base areas clean | Eight crews at work. Ochre has not been this busy since the mine. | 40 million Glass, 200 Parts |
| 10 | `ochre_side_bells` | Hang six glass bells | 6 of its parts done | At Slag Dunes. Scoop coloured sand, blow a bell and hang it. | 70 million Glass, 200 Parts |
| 11 | `ochre_pct_45` | Clean 45% of Ochre | 45% of base areas clean | The spring has reached the second terrace. Keep the hexes round it clean. | 40 million Glass, 200 Parts |
| 12 | `ochre_side_photos` | Find where Sam took his pictures | 6 of its parts done | His tin box is at Truck Stop OH-7, next to the diner. | 80 million Glass, 200 Parts |
| 13 | `ochre_cd_1` | Find a CD on Ochre | 1 CD found | The miners left their music too. CDs hide under trash near the bases. | 40,000,000 Glass |
| 14 | `ochre_pct_50` | Clean 50% of Ochre | 50% of base areas clean | Half the pit. WREN has kept a truck log to read you at the halfway mark. | 60 million Glass, 300 Parts |
| 15 | `ochre_pct_55` | Clean 55% of Ochre | 55% of base areas clean | More green than dust now. The lizards are out on the warm stones. | 50 million Glass, 200 Parts |
| 16 | `ochre_pct_60` | Clean 60% of Ochre | 60% of base areas clean | The mirrors run clean all day. The rocket's cells are nearly full. | 50 million Glass, 200 Parts |
| 17 | `ochre_pct_65` | Clean 65% of Ochre | 65% of base areas clean | The ramps are clear, top to bottom. You can walk the whole pit. | 50 million Glass, 200 Parts |
| 18 | `ochre_pct_70` | Clean 70% of Ochre | 70% of base areas clean | The wind carries seed now, not dust. Follow the marker. | 60 million Glass, 200 Parts |
| 19 | `ochre_pct_75` | Clean 75% of Ochre | 75% of base areas clean | Three quarters. The last of it lies deeper than these tools reach. | 80 million Glass, 300 Parts |
| 20 | `ochre_pct_80` | Clean 80% of Ochre | 80% of base areas clean | Past 75%, Ochre needs the Tide Pump. It is found on Tidewell. | 70 million Glass, 300 Parts |
| 21 | `ochre_pct_85` | Clean 85% of Ochre | 85% of base areas clean | The pump lifts the spring to the dry benches. Clean where it runs. | 70 million Glass, 300 Parts |
| 22 | `ochre_pct_90` | Clean 90% of Ochre | 90% of base areas clean | Nine tenths. Only the baked ground round the smelter is left. | 80 million Glass, 400 Parts |
| 23 | `ochre_pct_95` | Clean 95% of Ochre | 95% of base areas clean | Past 90%, Ochre needs the Heat Core. It is found on Anvil. | 80 million Glass, 400 Parts |
| 24 | `ochre_pct_100` | Clean all of Ochre | 100% of base areas clean | The last ground. Then the spring breaks through and runs across the pit. | 150 million Glass, 500 Parts |

Sam's three things are steps of the story, each asked for at the base where it lies: the lunch tin near
the depot before the first flight, the tally at the Fallen Wheel and the goggles at Spring Terraces right
after each wakes (`data/treasures.json`; `max_m` keeps them near the yard). A find step points at the find,
or at the rocket while Lumi is at another base. The CD stays a
goal: hidden CDs only show once Lumi owns Verdance's first one.

Thirteen more things lie at the bases, left by other people (`data/planets/ochre/treasures.json`); no step asks for
them. Five came first, at sites 3 to 7, then one more to every base, each looked for first in the corner it belongs to:

| Base | Thing | Whose |
|---|---|---|
| Old Haul Depot | True Weight | the weighbridge clerk's |
| The Fallen Wheel | Digger Driver's Cushion | the wheel's driver's |
| Spring Terraces | Patched Watering Can | the dome's gardener's |
| Bench Cut | Shell from the Pit Wall | a drill hand's |
| Mirror Field | Sundial for Two Suns | the mirror fitter's |
| Truck Stop OH-7 | Lizard's First Dish | a tanker driver's |
| Slag Dunes | Marbles from the Pour | a ladle hand's |
| Sun-Glass Flats | Boat for a Glass Sea | a glass cutter's |

`tests/test_ochre_treasures.gd` lays them on the real planet and walks to each. If a side moment, a sign or a camp takes
new ground near a base, run it.

### Not in the chain yet (needs shared code)

- **Load 42 the lizard** has no flag or stat, so no goal can ask the player to visit him.
- **Curiosities**: no goal, because nothing guarantees one is placed on Ochre, and a goal that
  cannot complete would hold every goal after it.
- The home depot's Locker and CD Player have no step: a `build` step works in the engine, but
  both need depot level 2 and the card has no way to say so.
