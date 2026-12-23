# Performance and Steam Deck

Targets, presets, how to measure, and what the draw-call pass changed.

## First starts and freezes (23 Dec 2026)

| Computer | What | Measured |
|---|---|---|
| M5, app 8f02ad6e, true first start | loader ready | 70 s, longest frame 0.9 s, 45 s of it waiting for shaders |
| M5, Light setting, from source | loader ready | 21 s, then 11 s |
| Intel MacBook, 6b86aa3c, true first start | loader ready | 357 s, about 7 minutes in all, one frame of 96 s |
| Intel MacBook, later starts | loader ready | about 40 s |

- **Shaders are nearly all of it.** Built one at a time on the M5, the 120 entries take 103 s. Almost every lit shader costs 1 to 1.5 s, so only fewer different shaders make a first start much shorter (PR 269).
- **Light can freeze for good** when Godot's worker threads all wait for each other while shaders are built. 24 worker threads avoid it (PR 263). On a 4-core machine they make the longest frame worse (about 10 s against 4 s). The cure is Godot's own fix, #123312.
- **Freezes in play, fixed by PR 246** and checked on a second MacBook: the scene at 25% clean, 2,000 ms to 265 ms; finding a hat, 600 ms to nothing.
- **Still there:** building a skimmer costs 35 to 50 ms and a recycler 45 ms. The interface is the largest group of draw calls early on Low.
- **Open:** the graphics chip of an Intel MacBook can hang. No cause found yet.
- When you count long frames, leave out the ones that save a picture: each costs about 350 ms.

## Triangles on Low (22 Dec 2026)

M5, 1920x1080, Low, 3D at 67%, `--fresh --orbit --no-intro --quality=0 --tri-split=DIR`.

`tools/tri_split.gd` (`--tri-split`) hides one group of the scene at a time and reads what the
renderer drew without it, the picture and the shadow pass apart, after culling and automatic LODs,
from the play camera at the start ("yard") and from a street. Headless it lists every batch as
copies x triangles. The numbers are single counts (a 432-copy batch of 60 triangles reads 25,920).

Where the 3.41M of the start yard were (picture + shadows, thousands):

| Group | Before | After |
|---|---|---|
| Junk, far band (11,000 pieces, 60 to 80 triangles each) | 666 + 1 | same |
| Junk, near band (1,400 pieces to 26 m) | 306 + 62 | same |
| Trash heaps (4,000 far padding pieces, the cores) | 341 + 12 | same |
| Parked vehicles (84 in the town) | 222 + 149 | 105 + 0 |
| Street furniture | 324 + 0 | 161 + 0 |
| Town buildings and props | 216 + 100 | same |
| Lots, outskirts, the rest of the town | 260 + 77 | same |
| Litter 110, terrain 108, hinterland 93, crash site 78 + 24, weeds 78, Lumi 26 + 49 | | same |
| **All passes, yard** | **3.41M, 1126 draws** | **2.98M, 1148 draws** |
| **All passes, street** | **3.54M, 1159 draws** | **3.13M, 1188 draws** |

23 Dec 2026: junk past 26 m draws from lighter shapes on Low (`JunkLod.lighter`, `FAR_OFF_M`): 680,000
triangles became about 490,000 in the start yard (counted headless, copies x triangles). No more draw calls.

What changed, on Low only:
- **Parked vehicles** (`planet/street_vehicles.gd`): a batch has no culling of its own, so all 84
  cars were drawn and cast shadows wherever Lumi stood. A car past 42 m is now drawn from a lighter
  model (the same shell, glass, pillars, lamps and bumpers; no trim under 6 cm thick or 25 cm long;
  wheels of 72 triangles for 234) in a second set of batches that casts no shadow: the sun's
  shadows on Low end at 35 m. It returns to the full model at 37 m.
- **Street furniture** (`planet/street_furniture.gd`): batched in 48 m squares in place of 144 m.
  The yard stands where four large squares met, so the whole town's furniture was drawn whichever
  way Lumi looked.

What it did not reach, and why. Junk and heaps are 1.39M of the 3.41M and were left alone (the pile
and junk code was being changed elsewhere). The far band is the place to cut: one batch a model
round the whole ring, so every far piece is drawn whether in view or not. Tried here and taken out
again: a far heap's padding from 32-triangle meshes (262k to about 130k). A mesh LOD threshold of 3
or 4 saves under 10k: the heavy groups are made in code and have no LODs. Merged weeds in 48 m
squares saved 4k in the yard for 20 more draws, so that was taken out too.

## First launch and High on a Mac (22 Dec 2026)

M5, 1920x1080, High, Metal, `--fresh --orbit --no-intro --autoplay --perf --load-report`.

**First launch.** Nearly all of it is Metal compiling shaders. macOS keeps the result per app, so
only the first launch pays. Godot builds every variant of a shader group that is switched on, and
two things switch on the "advanced" group, about three times the size of the base one:
- motion vectors: TAA, FSR 2 or MetalFX's temporal kind on any view;
- SDFGI on any environment (the title had it, and that alone held its first picture back by 67 s).
Subsurface scattering, lightmaps, VoxelGI would too. FSR 1, MetalFX spatial, SMAA, FXAA, SSR, SSIL
and SSAO do not. Once on, the group stays on for that run. No preset uses either now
(`tests/test_no_motion_vectors.gd`, `tests/test_shader_preheat.gd`).

`systems/shader_preheat.gd` compiles what is left behind a moving loading picture: `title()` before
the title builds, `run()` before the world does. It puts the materials in `data/shader_preheat.json`
on meshes out of sight in a hidden view, four at a time. Not while the title shows: that gave it
frames of 110 to 170 ms, or one of 19 s with several shaders waiting.
**After adding a shader or a new kind of material, run (rendered) `--orbit --record-shaders`, then
`--menu=title --record-shaders`.** A missing entry stops the game where it is first seen.
`tools/pack_shader_cache.sh` puts Godot's half of the work (27 MB) into the Mac export.

`GODOT_MTL_SHADER_LOAD_STRATEGY=lazy` is faster and must not be used: it drew single materials pure
black, the same ones every time. The engine's shader baker crashed the exported app at start.

**Measuring a first launch.** Deleting `shader_cache` is not enough, and `--orbit` skips the title.
Export, give the app a new bundle id, start it with an empty save folder and
`--menu=round-new`, and check pictures of the first half minute for black.

**Frame rate.** The main thread needs under 2 ms on High here: the GPU sets the frame rate. The
74 fps and 5M primitives in older notes are Medium; High draws about twice the triangles (four sun
shadow splits, heavier junk) and adds SSIL.
- `systems/quality_upscale.gd`: High and Ultra on Metal draw 3D at 77% / 85%, MetalFX (spatial)
  sharpens it to full size and SMAA smooths the edges (0.45 ms; FXAA 0.2 ms).
- `JunkLod.NEAR_RADIUS`: full junk meshes, and with them their shadows, to 32 m on High (was 40).

**`--perf-split`** (`systems/perf_split.gd`) shows where a frame goes: one effect off or one group of
the scene hidden at a time, vsync off, median frame of each. `--perf-split=DIR` saves a picture of
every case from the same camera. It also names the lights when a frame draws far more shadow
triangles than usual.

| | Before | After |
|---|---|---|
| First launch, longest frame (Godot cache empty, macOS cache warm) | 11.3 s | 0.7 s |
| First launch, ready in (same) | 27 s | 34 s |
| Speed test (`--bench --bench-scale=0.6`), average | 43 fps | 53 fps |
| ... 1% low | 10 fps | 20 fps |
| ... longest frame | 662 ms | 149 ms |
| Late game (`--bench-late`), average | 66 fps | 79 fps |
| ... longest frame | 1.2 s to 1.8 s | 0.7 s |

`Performance.TIME_PROCESS` is the longest frame of the last second, not an average: right after
loading it still shows the loader's last long frame.

## Flat landing pads

On a fully flat pad, `SphereTerrain.height` can use the tangent plane without sampling either noise layer or looking up a grid triangle. In the transition ring retain the original interpolation and site order. `test_flat_pad_skips_natural_height_but_keeps_the_blend_ring` checks both the result and the number of natural height samples at the boundaries.

An isolated Godot 4.7.2 headless comparison against 920c4064 used a level 5 grid at 10 m, default seed, cell elevations `sin(i * 0.8)` scaled by 8 m and a site at cell 100 with an 82 m pad and 40 m blend. For each version collect `ground` in a PackedVector3Array over a 249 × 249 grid centred on the site, half-metre spacing along the local tangent axes. Run four pairs, alternating the first version. All 62,001 positions matched exactly each time.

| Sampling time in ms | Run 1 | Run 2 | Run 3 | Run 4 | Median |
| --- | ---: | ---: | ---: | ---: | ---: |
| Previous | 728.0 | 668.9 | 683.8 | 711.6 | 697.7 |
| Deferred terrain sampling | 136.5 | 113.2 | 147.2 | 142.5 | 139.5 |

The measurements exclude physics, streaming and scene creation. Recheck actual arrival latency from the same save with `--walk-opening-drive=rime-fly --walk-yard-order=7 --load-report` at normal speed. Separate the elapsed milliseconds on the scale-ready line from simulated game time. The earlier accelerated flight took 428 frames for the reach check, including yields, and reported 41.2 game seconds from landing to scale availability.

## Waiting crews · December 12

After an unrestricted search of a yard finds no work, the next retry checks the same cells for new debris. A possible job still starts a fresh nearest-first search. The two banks at Bellford retain their own routing. A completed painted order remains saved and can reopen.

The [crew scale fixture](../tests/test_crew_scale.gd) counts calls to the grid distance function. With an eight-ring yard, the first empty search takes over 100 distance checks. The next retry from a different cell in the same empty area uses fewer than three. The fixture restores debris without a cell signal and checks that the nearer job wins for both cleaners and skimmers. These are search counts. A hardware frame-time comparison is still open.

## Live survey · December 12

The story, HUD and flight checks share a clean-land count. A block crossing the cleanup threshold, changing to water or becoming hub ground invalidates that count immediately. Growing grass, ordinary bites and camera movement leave it intact. The save writer can still ask for a full independent count.

In a headless Godot 4.7.2 sample with 8,726 land blocks, the test started with 873 clear, simulated 120 half-second ticks with partial bites and 24 new clears, and requested four surveys per tick. In four alternating trials, 480 direct scans took 1,317–1,403 ms in total. The shared path performed 24 scans after warmup in 48–80 ms total. Every read matched the current numerator and denominator. These are elapsed times inside a synthetic loop. Actual frame rate depends on hardware and other work. [Regression tests](../tests/test_perf_scans.gd) cover streaming, a partial final bite, area changes and loading a different save with the same revision number.

## Targets

| Hardware | Resolution | Preset | Target |
|---|---|---|---|
| Steam Deck (LCD/OLED) | 1280x800 | Low (auto) or Medium | 30-40 fps, steady (40 Hz mode friendly) |
| Integrated GPU PC (Intel Iris Xe / UHD 7xx, Radeon 680M class) | 1920x1080 | Low (auto) | 30+ fps |
| Apple Silicon base chips (M1/M2/M3) | native, 3D at 75% above 1440p | Medium (auto) | 30+ fps |
| Intel Mac (Iris / UHD) | 1080p-class | Low (auto) | 30 fps |
| Mid discrete GPU (GTX 1060 / RX 580) | 1080p | Medium (auto) | 60 fps |
| RTX 20xx+ / RX 6000+ | 1080p-1440p | High (auto) | 60 fps |

Late game (a fully restored "future" district, base level 5) is the worst case; plan for it.

## Presets (autoload/Settings.gd `apply_render_quality`, `apply_sun_quality`)

| | Low | Medium | High | Ultra |
|---|---|---|---|---|
| SSIL (SDFGI is never used) | off | off | on | on |
| SSR | off | off | off | on |
| SSAO | off | on | on | on |
| Volumetric fog | off (plain fog) | on | on | on |
| Glow | off | on | on | on |
| Far DOF (camera) | off | off | on | on |
| AA | FXAA | FXAA | SMAA | SMAA |
| Sun shadows | 1 cascade, 35 m, 2k atlas, soft very low | 2 splits, 55 m, 4k | 4 splits, 80 m, 4k | 4 splits, 120 m, 8k |
| Mesh LOD threshold | 4.0 | 2.0 | 1.0 | 0.5 |
| Particles (bursts, rain) | 50% | 75% | 100% | 100% |
| Ground litter (150k instances) | lighter meshes, items to 45 m, paper to 80 m | items to 75 m | items to 75 m | items to 75 m |
| Junk pieces | 320-tri LODs | 500 | 700 | 700 |

Render scale (Graphics tab) renders 3D below native; below 100% it upscales with FSR 1 on
Forward+/Mobile. Litter and junk detail are chosen when a district loads (change the preset,
then travel or reload to see them).

Renderer: Forward+ everywhere (Metal on macOS, MoltenVK fallback, OpenGL 3 if no RD driver
works). Graphics > Renderer > "Light (Mobile)" writes `user://renderer_override.cfg` (wired
through `application/config/project_settings_override`) and uses Godot's Mobile renderer after
a restart; it always uses the Low look. The same file gives Light at least 24 worker threads, because
Godot 4.7 can otherwise stand still for good on a first launch (`LIGHT_WORKERS` in `autoload/Settings.gd`).

## Auto-detection (systems/quality_detect.gd, systems/quality_probe.gd)

On first launch (no saved quality in `user://settings.cfg`) `QualityDetect.pick()` reads the
adapter name and type (`RenderingServer.get_video_adapter_name/type`), OS and CPU
architecture, screen size and DPI, RAM, and the Steam Deck (`SteamDeck=1` env, "Custom GPU
0405/0932" APU names, or a 1280x800 Linux screen on an integrated GPU):

- software / virtual GPU or a non-Forward+ renderer: Low (75% render scale for software);
- Steam Deck: Low, interface scale 110%;
- macOS Apple Silicon: base chips Medium (Low + 75% scale above 2304x1440), Pro Medium, Max/Ultra High;
- macOS Intel: Low (integrated) or Medium (Radeon Pro);
- integrated GPU: Low (render scale 75% above 1920x1200, 67% above 1600p);
- discrete GPU: RTX / RX 6000+ / Arc A7 High, GTX / RX 400-500 / Vega Medium, unknown Medium;
- under 6 GB RAM: one step lower. Ultra is never picked automatically.

Small dense screens (Deck, or <= 900 px tall at >= 160 dpi) get interface scale 110%.

The first time the game scene runs with an auto-detected preset, `QualityProbe` waits 6 s for
shaders to settle, averages the frame rate over 6 s and steps the preset down one level while
it is under 45 fps (judged against 85% of the refresh rate on 30/40 Hz screens), with a toast;
then it never runs again. Settings > Graphics shows "Detected: Low for Steam Deck" (or the
hardware note once the player picks a preset). Any manual preset choice turns detection and
the probe off for good. Tool runs (any DevHooks flag) skip the probe unless `--probe`.

## How to measure

Frame rates in the cloud container (software Vulkan) mean nothing; draw calls, objects and
primitives do, and are what the tables below use. On real hardware use the same hooks.

- `--perf`: prints `[perf] t= frames= game_fps= draw_calls= objects= prims=` every 3 s
  (Godot `RenderingServer.get_rendering_info`, the in-frame totals across all passes).
- `--scene-stats[=S]` (headless works): `tools/scene_stats.gd` census per top-level node:
  visible geometry nodes, MultiMesh instances, surfaces, shadow casters, an estimated draw
  count and triangles. `STATS_SPLIT=City` breaks one group down by node name.
- `--tex-census[=S]` (rendered for real VRAM numbers): `tools/tex_census.gd` lists every texture
  the scene draws (and, as `held:`, those only the model caches keep loaded) with size, format,
  mipmaps and GPU bytes, then the renderer's texture / buffer / video memory, static memory and
  RSS. `TEX_CENSUS_ALL=1` lists all, `TEX_CENSUS_MESH=1` adds mesh and collision-shape bytes.
  Every 3D texture should show a block format (DXT1 / RGTC / DXT5) with mips: a vendor texture
  imported as `compress/mode=0` is 4 MB of uncompressed RGBA per 1K map on the GPU, with no mips.
- Late game: `--future=5 --hub-level=5` (every hex Thriving, base level 5).
- Presets: `--quality=0..3`; Deck screen: `--resolution 1280x800`, `--ui-scale=1.1`.
- Controller / layout audit: `--pad-audit` (headless) opens every screen, checks focus
  reachability, that B closes and A presses, and that no panel is clipped by the screen
  (run with `--resolution 1280x800 --ui-scale=1.1` for the Deck); `--menu --pad-audit` does the title screen;
  add `--audit-shots=DIR` on a rendered run for a screenshot tour.
- Monitors in game on real hardware: Godot's debugger Monitors tab (Raster > Draw calls,
  Objects, Primitives; Time > FPS / Process) or `Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)`.

Example (rendered, 1280x800, Low):

    xvfb-run -a -s "-screen 0 1280x800x24" godot --path . --rendering-driver vulkan --resolution 1280x800 \
      -- --fresh --quality=0 --perf --future=5 --hub-level=5 --quit-after=60

On a Deck: run from desktop mode with `-- --perf` (or set the launch options in Steam to
`%command% -- --perf`) and read the console, or use the Steam performance overlay.

## Draw-call pass (Nov 2026)

`art/mesh_batch.gd` (MeshBatch) batches static props without changing how they look:
`instance()` groups identical mesh + material + shadow setting into one MultiMesh (exact: same
object-space data per instance), `merge()` bakes parts sharing a material into one mesh with
normals, tangents, UVs and colours kept (exact for world-space and UV-mapped materials), both
split into ground cells so culling and visibility ranges still work.

- City (`planet/city_view.gd`): the 90 skyline towers (~700 nodes) are merged per material /
  instanced per prop; sidewalk tops, curbs and fences merge per 72 m cell; building bodies
  merge per 72 m cell (world-space shader); facade kit pieces are one MultiMesh per piece for
  the detail ring instead of per block; fire escapes and street props are instanced.
- Garden (`plants/garden.gd`): plants batch per 72 m cell and species instead of per hex and
  species (about 2 plants per draw before, each plant mesh having ~6 surfaces).
- Wildlife: all butterfly wings are one coloured MultiMesh (was 2 nodes and a material each).
- Field junk: MultiMeshes whose pieces are all scooped are hidden (late game they were empty
  draws). Litter: one shared material for every chunk; tiny items end at 75 m.

Low also drops triangles: ground litter and junk use lighter meshes, and tiny litter items stop
drawing at 45 m (Low) / 75 m (others).

### Results (1280x800, default spawn view, settled frames, Forward+ on lavapipe)

Numbers are `RenderingServer` in-frame totals (all passes: depth prepass, colour, shadow
cascades). Before = commit 3c86504, after = this branch. "Future" = `--future=5 --hub-level=5`.

| View | Preset | Draw calls before | after | change | Primitives before | after | change |
|---|---|---|---|---|---|---|---|
| Start (Old Town) | High | 3,245 | 2,939 | -9% | 29.8 M | 30.5 M | +2% |
| Start (Old Town) | Low | 1,742 | 1,586 | -9% | 23.4 M | 16.2 M | -31% |
| Late-game future city | High | 8,614 | 4,220 | -51% | 31.8 M | 25.6 M | -20% |
| Late-game future city | Low | 4,235 | 2,187 | -48% | 24.5 M | 13.9 M | -43% |

Headless census (`--scene-stats`, the whole scene, not frustum-culled): geometry nodes
2,351 -> 962 at the start and 3,058 -> 974 late game; estimated draws 7,389 -> 3,696 and
13,926 -> 4,257. The biggest late-game wins: garden plants (308 MultiMeshes -> 48), the city
(1,783 nodes -> ~460) and butterflies (332 nodes -> 1).

The start view at High is already dominated by unique shadow-casting geometry near the player
(the hub yard, shack, Lumi, junk heaps); the next candidates are outposts (~120 meshes) and
easter-egg props (~70). Frame rates in the container are meaningless (software Vulkan); check
the targets above on a Deck and an integrated-GPU laptop.

## Junk distance LOD (Nov 2026, [vqa2])

Frontier junk was the biggest frontier cost: 15-18k bulky pieces drawn with one mesh at every
distance, and a few models never got lighter at all (the 18k-triangle plastic crate's importer
LODs stall at 10,270 triangles, so the "lighter junk on Low/Medium" setting did nothing for it,
and it is ~10% of the pieces).

`planet/junk_lod.gd` (JunkLod) now owns FieldView's junk buffers. Each junk group (chunk x model)
has two MultiMeshes:

- NEAR: the mesh the game always drew (`model_mesh_lite` at 320/500/700 triangles by preset):
  the close-up look is unchanged.
- FAR: `JunkLod.far_mesh`: vertices welded by position (UV/normal seams no longer block the
  simplifier), then the importer's LOD generator, then vertex clustering if that still stalls:
  80/120/180/240 triangles by preset (the crate: 18,320 -> 124). Materials and the frontier
  weathering overlay are kept.
- A hex's pieces sit in NEAR while its centre is within 26/32/40/52 m of the camera (Low..Ultra,
  6 m hysteresis), else in FAR. Models whose near mesh stays heavy (> 3,000 triangles: the crate,
  the generator) switch closer, at 14/16/20/26 m, to a far mesh with 4x the budget.
- Instances are packed at the front of each buffer and drawn with `visible_instance_count`, so
  far, scooped or carried pieces cost nothing in the other buffer (a zero-scale instance is
  still vertex-shaded and counted). Transforms are kept on the CPU (no MultiMesh read-back).
- One distance per hex every 0.2 s; only hexes that cross a radius move their pieces. Overhead
  views go all-FAR on their own (the camera is far from every hex).

A/B and debugging: `--no-junk-lod` keeps everything on the near mesh (the old cost),
`--lod-debug` prints the flips, `--scene-stats` prints the near/far split. Tests:
`tests/test_junk_lod.gd`.

### Results

Rendered, 960x540 Medium, default spawn view, settled frames (`[perf]`, all passes), same build
with `--no-junk-lod` as "before":

| View | Primitives before | after | change | Draw calls before | after |
|---|---|---|---|---|---|
| Sunken City start | 97.6 M | 18.9 M | -81% | 2,028 | 2,217 |
| Frozen Port start | 131.1 M | 25.4 M | -81% | 1,674 | 2,149 |

Software-rendered frames per second in the container went from 0.12 to 0.75 in the Sunken City; on
real hardware use the targets above.

Headless census of junk triangles (`--scene-stats`, whole district, not frustum-culled):

| District | Preset | before | after |
|---|---|---|---|
| Sunken City | High | 23.4 M | 6.2 M (-73%) |
| Sunken City | Medium | 20.7 M | 3.6 M (-82%) |
| Frozen Port | High | 27.3 M | 6.8 M (-75%) |
| Frozen Port | Medium | 25.0 M | 4.1 M (-84%) |
| Old Town start | Low | 5.3 M | 1.2 M (-77%) |

Cost: the far buffers add draw calls (about +12% estimated draws in Old Town at Low, +250 to
+650 measured in the frontiers) because every visible group now draws in two pieces. Next
candidates: merge the far meshes' surfaces (wine bottles have 16, the stove 20) into one
vertex-coloured surface, and drop far-group shadows on Low where the shadow distance (35 m)
barely reaches past the near ring.

## Round planet (--orbit, orbE, Nov 8 2026)

Target: 60 fps on the owner's Mac on Medium. These numbers come from the cloud container
(4 cores shared with other helpers, load average 11-17, so CPU times are roughly 3x what one
free core gives) and from headless runs. Counts (triangles, instances, chunks) and the thread
build times are the robust part. Real Mac fps still needs a run on the Mac:
`godot --path . -- --orbit --orbit-walk --orbit-scoop --perf --quality=1` and read `[perf]`
and `[orbit-perf]`.

### Per-preset budgets (planet/orbit_quality.gd, `OrbitQuality`)

| | Low | Medium (Mac target) | High | Ultra |
|---|---|---|---|---|
| LOD 0 chunks (full detail, junk, future layer) | 180 m | 240 m | 280 m | 320 m |
| LOD 1 chunks | 520 m | 650 m | 760 m | 860 m |
| Far shell beyond | 1.7 km x size | 2.0 km x size | 2.3 km x size | 2.6 km x size |
| Chunk meshes applied per frame | 1 | 2 | 2 | 3 |
| Future layer range | 220 m | 320 m | 380 m | 420 m |
| Moon shadows | off | on | on | on |

"x size" = globe radius / 1,840 m, clamped 0.85..1.4 (planets differ in size; `GlobeSize`).
Medium keeps phase A's radii. Junk density is a design value (~70 pieces per 10 m hex) and is
not cut per preset; the junk ring is the streamer's 70 m near ring on every preset.

### Measured (headless, scoop walk with the Future Layer on 148 cells, 110 s; phase A globe scene)

`godot --headless --path . -- --fresh --orbit --orbit-walk --orbit-scoop --orbit-future=10 [--orbit-hex=13.5 | --orbit-level=8] --quit-after=110`

| Globe | Hexes | R | Ready (load) | Process ms avg (max) | Junk pieces drawn | Chunk tris (LOD 0/1 count) | Shell tris | Chunk build (worker) max | Chunk apply (main) max | Memory |
|---|---|---|---|---|---|---|---|---|---|---|
| Verdance (level 7, 10 m) | 163,842 | 1,840 m | 10.3 s | 9-23 (17-55) | 1,800-2,450 | 73-80k (6-7 / 12-14) | 61k | 308 ms | 9 ms | 597 MB |
| Anvil radius at the old 1.35x (level 7, 13.5 m hexes) | 163,842 | 2,485 m | 9.4 s | 10-11 (22-37) | 1,260-1,610 | 55-58k (4-5 / 9-10) | 61k | 100 ms | 14 ms | 596 MB |
| Anvil now (2.0x = level 8, 10 m) | 655,362 | 3,681 m | 9.1 s (grid cached; 32.6 s first time, planet 15.5 s) | 19-29 (45-68) | 4,340-4,760 | 106-109k (7 / 15-17) | 61k | 180 ms | 26 ms | 709 MB |

Planet sizes changed after these runs (main c56151f): Anvil is now 2.0x Verdance's radius,
R 3,681 m, 655,362 hexes, which is exactly the level-8 row. Per-frame costs follow the hexes
near the camera (10 m hexes on every planet), so frames cost about the same as Verdance's. The
junk drawn is higher on that row (4.3-4.8k pieces) because its near ring covers more cells.
Load time and memory scale with the whole planet (below).

### Load time on the globe (--orbit, the real slice)

`godot --headless --path . -- --fresh --orbit --orbit-planet=anvil --load-report --quit-after=30`
prints `[orbit-load]` with the build breakdown (planet, grid, field, streamer setup, settle,
preload wait) and the streamer stats.

| Step (Anvil, 655k hexes) | Before | After | What changed |
|---|---|---|---|
| Streamer settle | 6-14 s | ~0.8-1.1 s | `settle(near_only)`: only LOD-0 and collision chunks block; LOD-1 streams in during the first seconds (the far shell covers it). Most of the old settle was the near ring's junk loading 40+ models one by one on the main thread (7.3 s in `near_changed`). Those models now load on loader threads from the start of the build (`OrbitPreload`). |
| SphereField setup | 1.2-3.4 s | 0.1 s | Per-cell pass inlined over packed arrays (8 method calls per cell before). |
| Far shell setup | 2.0-3.2 s | 0.9 s | Fine-to-coarse cell map cached in `user://sphere_shell_map_<n>_<nc>.bin`; aggregation over local packed arrays with a fixed vote array. |
| Planet survey (PlanetData.generate) | 2-4 s | unchanged | Not touched (the survey generator); the next thing to thread. |
| **Slice built** | 14.5-28 s here (21.9 s reported) | **8.5-9.2 s** | Container at load average ~10 on 4 cores. Verdance: 6.5 s. |

All numbers are wall clock on a container running 2-3x oversubscribed (other helpers' builds
and renders), so an idle machine is faster. Expect Anvil under 8 s on the Mac. The flag
`--orbit-settle-all` restores the full settle (screenshots that want every LOD-1 chunk at
frame one); `--orbit-no-preload` turns the model preload off for A/B timing.

Systems added in this pass, measured in the same runs:
- Sky (SkyDirector sphere mode): one uniform update per frame. It asked SphereCells for the
  clean fraction every frame (an O(n) loop over 164k cells); now every 4 s.
- Future Layer on chunks: 2,737 pieces on 7-9 chunks. Builds are budgeted at 2.5 ms a frame
  (measured max 2.7 ms), about 19 ms spread per chunk, and a swap of 0.8 ms. A chunk rebuilds
  only when one of its cells changes level. Before that fix, every junk or near-flag write
  rebuilt chunks (a 138 ms frame).
- Survey hologram and PlanetGlobe overlay: the far shell's 10,242 big hexes (61k triangles),
  built when opened or re-surveyed (and every 4 s while the system map is open), never per frame.

### Where the frame goes, and what to cut first if the Mac misses 60
1. Chunk apply on the main thread (mesh and collision upload): 9-26 ms worst case. It's a hitch
   when a new LOD-0 chunk lands, not a steady cost. Low applies one per frame; next step:
   build the collision shape on the worker (SphereChunkJob) (orbB).
2. Junk instances in the near ring (1.8-2.5k on Verdance, 4.7k at level 8): SphereJunkView
   rebuilds take 2-8 ms. JunkLOD (impostors past ~40 m) is orbB's B2 item and the biggest
   remaining win.
3. Shadows: the sun (and the moon at night) are the only shadowed lights; Low turns the moon's
   shadow off. Glim's lantern is unshadowed below Medium (systems/glim/glim_bot.gd).
4. Sky shader: 4-octave cloud noise per sky pixel. If it shows up on the Mac GPU profiler,
   drop to 3 octaves on Low (`fbm` in planet/orbit/orbit_sky.gdshader).

### Perf pass 2 (Nov 8, headless only: the owner asked for no renders)

All numbers come from the real `--orbit` slice, headless, on the shared 4-core container
(load average 6-10). Headless doesn't render, so the frame numbers are CPU only. The GPU side
is estimated from the scene census (`--scene-stats`, before frustum culling).

**Build across frames.** The globe now builds behind the loading screen the way the flat
district does:
- `slice.gd` is `building` (disabled and not rendered) while it builds.
- The survey and terrain elevation run on a worker thread (`BuildBudget.add_task`/`join`).
- The globe steps, the start yard's city/kit/dressing and the chunk settle yield between steps
  (`settle_async`).
- SphereCells writes its state texture in one buffer pass (before: three per-pixel passes over
  every cell).

| | Longest frame before | Longest frame after | Slice built | Loader ready |
|---|---|---|---|---|
| Verdance (164k hexes) | ~15 s (orbB) / 6.6 s here | **0.66 s** (StreetDressing pole lamps) | 9.9 s | 11.6 s |
| Anvil (655k hexes) | 21.9 s build (reported) | **1.15 s** (its site builder, `AnvilSites.build`, is synchronous) | **5.1 s** | **7.7 s** |

The Anvil site would need `await BuildBudget.check()` inside p_anvil's builder to go below 1 s.
The flat game is unchanged: without a budget everything stays synchronous.

**CPU frame on the slice** (walking and scooping, all systems on):
- Anvil: **130-145 fps headless** on Low and Medium alike (about 7 ms a frame; physics runs at
  120 Hz).
- Per-system cost per physics tick: Lumi 0.5 ms, HUD 0.3-0.4 ms, sky 0.1 ms, camera 0.1 ms,
  streamer 0.07 ms, everything else under 0.05 ms.
- Fixed: the HUD recomputed the planet % over every hub-region cell each frame (3.5 ms on
  Anvil); it now refreshes 4x a second.

**Draw calls with the kit hubs** (census, start yard in view, Medium; estimated draws = surfaces
+ shadow surfaces):

| Group | Draws (est.) | Triangles | Note |
|---|---|---|---|
| Kit building bodies (`Body`) | 303 | 400k | 101 surfaces on 12 buildings, all shadowed: merging each building's surfaces by material is the biggest win (kit helper) |
| Loose site props | 305 | 124k | 64 single meshes: candidates for MultiMesh batching (orbD/yard) |
| Lumi (PatchModel) | 191 | 96k | 64 surfaces on 27 meshes, 63 shadowed: the hero model's own budget |
| Kit ground plates | 153 → **102** | 581k | shadows off now (8 cm plates) |
| Junk (near + far impostors) | ~250 | ~190k | far impostors don't cast shadows |
| Grit / tufts MultiMeshes | 68 | 195k | |
| **Total** | **1,691 → 1,640** (Verdance), 1,410 (Anvil) | 2.3-2.5 M | before frustum and distance culling |

**Reading for the Mac (Medium, 60 fps):** the CPU side has room: about 7 ms a frame on this
loaded box, Anvil included. The GPU side is the risk. ~1,600 draws (~1,000 after culling is a
fair guess) and ~2.4 M triangles in the scene are fine for Apple Silicon on Metal at 1080p, but
not with margin. First cuts, in order:
1. Merge kit building surfaces (-200 draws).
2. Batch the yard props (-150).
3. Give Lumi's model fewer shadow casters (-60).
4. Plates triangle count (581k).

A real `[perf]` run on the Mac is the check:
`godot --path . -- --orbit --quality=1 --perf --orbit-walk --orbit-scoop`.

### Perf pass 3 (Nov 8, headless): load frames under 1 s, batching

Same box and method as pass 2 (shared 4 cores, scene census for draws). Every change has an A/B
switch: `--no-kit-batch`, `--no-prop-batch`.

**1. No loading frame over 1 s.**
- Anvil's foundry yard builds in steps behind the loader (`AnvilSites.build_async`;
  `build()` is unchanged for previews and tests).
- The site's deferred reach audit gets a frame of its own: SiteReach flood-fills a 249x249 grid
  of physics queries (~0.7 s), and it used to land in the same frame as the next build slice.

| | Longest loading frame | Loader ready |
|---|---|---|
| Verdance | 0.53-0.59 s | 8.4-8.5 s |
| Anvil | 0.62 s (was 1.15 s) | 6.6-7.0 s |

**2. Kit buildings merged per material** (`planet/kit_batch.gd`): all of a site's KitBuilding
bodies become one mesh with one surface per material. Materials are shared and paint is baked
per vertex, so it looks the same.
- Verdance's yard: 101 body surfaces → 9 (≈303 → ≈27 est. draws).
- The hidden originals keep their lights, ground patches and collision.
- It re-merges after a state change (VerdanceSite.set_level), and Anvil sites merge at build.

**3. Static loose props batched** (`planet/prop_batch.gd`): the crash site's furrow clods and
shards and an Anvil site's loose pieces, about -21 to -24 surfaces each.
- Conservative: only auto-named, script-less, childless meshes merge. Anything found by name or
  animated stays separate.
- The escape pod (~90 meshes, ~300 draws) is not batched: its parts are looked up by metadata,
  animated and swapped per repair stage (story/escape_pod.gd). Batching it needs a pass by its
  owners: merge the static shell, keep the hatch, fins, lamps and condition layers apart.

**4. Lumi far away** (`planet/lumi_lod.gd`, globe only): past 30 m (Command view) the 27-mesh
rig, 62 surfaces almost all casting shadows (~190 draws), hands over to one merged proxy with 13
surfaces and no shadow (~26 draws). It uses the same materials, so glow and colours match, and
is rebuilt every 4 s while the camera is far.

| Estimated draws (census, start site, Medium) | Before | After |
|---|---|---|
| Verdance | 2,024 | **1,700** (-324) |
| Anvil | 1,997 | **1,856** (-141) |
| Lumi in Command view | ~190 | ~26 |

The census counts both Lumi's rig and its far proxy, so in either view the real number is ~26
or ~190 lower than the table. Still to do, by owner:
- The escape pod (above).
- The Anvil road barriers: 8 meshes, 487k triangles, a RetopoFlow export that needs a LOD.
- The far junk impostors (~100 draws).

### Perf pass 4 (Nov 8, headless): pod, landmarks, far impostors, site reach

Same method. A/B switches: `--no-pod-batch`, `--no-far-single` (plus the pass 3 ones).

**1. The escape pod batched** (`story/pod_batch.gd`): ~90 meshes become a few merged meshes.
- The static shell merges per material in the pod's own space, so it flies, leans and lands with
  the pod.
- Each repair-stage group that `EscapePod.set_condition` shows or hides as a unit (Patches,
  Planter, Bolts) merges inside itself.
- Untouched: anything looked up by name (Hatch and the door, Beacon, Scorch, HoverGlow/Light,
  PodLight, Spill, ReentryFire), anything held in the pod's metadata (canopy, porthole, damage
  kit), anything scripted or with an overlay.
- Shared materials keep the glitching seams, glyph and fin lamps animating.
- `tests/test_pod_batch.gd` checks every stage still swaps, the animation runs on each stage and
  unmerge restores. About -254 est. draws on both planets.

**2. Landmark LOD** (`SphereJunkView._build_landmark`): a landmark uses its own import LOD within
a triangle budget per preset (Low 3k, Medium 6k, High 12k, Ultra 24k).
- Anvil's concrete road barriers were a 61k-triangle RetopoFlow export each, 8 in view.
- Anvil scene: 3.19 M → 2.07 M triangles. Models under budget (the 4.5k covered car) are
  unchanged.

**3. Far junk impostors in one draw per model** (`planet/junk_far_single.gd`): the far band
kept every surface of a model (a crate of wine bottles: 16 draws). Its surfaces now merge into
one, each tinted with its material's average colour (albedo × texture average), under one shared
material. The near band is unchanged. -70 est. draws on Verdance.

**4. Site reach without long frames.** orbD's anchor fix (`SiteReach.fix_anchors`, which places
the yard's 16 machines on reachable ground since 61d8b61) took ~5 s in one frame on Anvil.
- `fix_anchors` and `audit` are now coroutines that yield behind the loading screen. They stay
  synchronous without a budget.
- The flood fill tests a rasterised disc mask instead of every disc per cell. Same result:
  `--site-reach` passes on all 5 planets, and the same anchors move.
- The loader waits for the start site's probe, so it never spills past the loading screen.

| | Longest loading frame | Loader ready |
|---|---|---|
| Verdance | **0.44 s** | 10.3 s |
| Anvil | **0.72 s** | 11.2 s |

Ready times went up a little: the yields add frames, and the box was loaded.

| Estimated draws (census, start site, Medium) | All batching off | All on |
|---|---|---|
| Verdance | 2,381 | **1,670** |
| Anvil | 2,262 | **1,734** |

Left over:
- A hub built later in play (no loading screen) still runs its reach audit in one go: the
  physics sweep is ~0.5-0.7 s, the flood fills are now cheap. Spreading it over frames in
  SiteManager's runtime builds is the next step (orbD).
- Lumi's rig near the camera (62 surfaces).

### Perf pass 5 (Nov 8, headless): no hitches in play

**A hub built in play** (SiteManager builds hubs as Lumi comes near, or on a rocket hop): its
reach audit and anchor fix now run on a gameplay frame budget (`SiteReach.play_budget`, ~4 ms of
work a frame; the loading screen keeps its own budget).
- Anvil hub 3 after a hop: spread over ~180 frames, a few seconds of the hub "constructing",
  instead of one 0.5-2 s frame.
- Same anchors, same result: `--site-reach` passes on all planets and `tests/test_hub_sites.gd`
  passes.

**Found while profiling (per-script timers over all 92 processing scripts, then removed):**
- The Album took a picture check every 3 s that walked every cell for the "thriving" share
  (~270 ms each time on Anvil: a hitch every 3 s). On the globe it now counts the tracked cells
  only (same result).
- Biggest steady script cost left: wildlife (`fauna/fauna.gd`), ~3.5 ms a frame headless (animal
  updates and MultiMesh writes). Worth a look by its owner: update far animals less often,
  write only the MultiMeshes that changed.
- `OrbitDev`'s `[orbit-perf] process_ms` reads 130-200 ms on the current slice while the real
  frame rate is 135-140 fps. Trust `--perf` (`game_fps`) instead.

**Final numbers (headless, shared 4-core box, load ~5):**

| | Verdance (164k hexes) | Anvil (655k hexes) |
|---|---|---|
| Frame rate, standing in the yard | 138-142 fps | 133-138 fps |
| Longest loading frame | 0.44 s | 0.72 s |
| Loader ready | ~10 s | ~11 s |
| Est. draws at the start site, Medium (batching on) | 1,670 | 1,734 |
| Scene triangles | 2.24 M | 2.07 M |
| Hub built in play | spread over frames | spread over frames (~180 frames) |

The Mac check: `godot --path . -- --orbit --quality=1 --perf` (and `--orbit-planet=anvil`), then
read `game_fps` and `draw_calls`.

### Perf pass 6 (Nov 10, v5load, headless): no long loading frames on Verdance

Measured again after the start town, hub towns, hinterland and waterfront went in. Same box
(4 shared cores, load average 5-9 from other helpers), so `--load-report` now also prints the main
thread's own CPU time (`/proc/thread-self/schedstat`): wall time on this box reads 2-3x long.

| Verdance, `--fresh --orbit --load-report` | Before (a86fb5b) | After |
|---|---|---|
| Longest loading frame (wall) | 1.2 s quiet box, 1.8-2.3 s busy box | 0.16-0.24 s busy box |
| Longest loading frame (main-thread CPU) | not measured | **115-127 ms** |
| Longest build slice (CPU) | 1,072 ms (orbit story) | 109-123 ms (town:flush) |
| Loader ready (same box, back to back) | 16.1-17.3 s | **13.1-14.0 s** |
| First live frame | 144 ms | 60-90 ms |

What changed:
- **Worker threads for pure data:** the grid cache read, the far shell (map, aggregate, mesh
  arrays; `SphereStreamer.build_shell_async`), the SphereField ledger and the cricket bed's
  synthesis join the survey on `BuildBudget.add_task`.
- **`data/orbit_preload.json`** (`OrbitPreload.warm`): every model, model part, texture and "lite"
  (simplified) mesh the build used to load or make on the main thread. Files load on the loader
  threads from the start of the build; one worker task meshes and simplifies them (mesh
  simplification is 50-150 ms a model and can't be split). The main thread first copies each
  model's surfaces (`AssetLib.snapshot`), because a worker thread reading a mesh back from the
  rendering server waits for the main thread's next flush (about one read a frame): without the
  copies the same task took 14 s longer in a rendered run than the old main-thread path. Refresh after changing what the build
  uses: `godot --headless --path . -- --fresh --orbit --record-preload --quit-after=30`. A stale
  list is safe: a missing model just loads where it is used.
- **The near ring's junk** fills in slices (`OrbitPlanet.refresh_junk_async`): cells materialize
  one per check, its near and far meshes are made on a worker, pieces seat 40 at a time, and the
  far meshes are all made before the first live frame (they used to build one per frame in play).
- **The settle loop** no longer spins on the main thread until its slice runs out; it yields
  whenever no chunk has landed.
- **Yields inside the long steps:** yard systems, hub frame hosts, easter eggs, extras, camp,
  yard models, nursery, the town's lots, detailed city blocks, street furniture and the street
  dressing's layer flushes. A `setup()` that a synchronous caller can't await counts itself in
  `BuildBudget.busy` and the build waits with `BuildBudget.idle()`.
- The deferred greenhouse build gets a frame of its own.

`BuildBudget.check` only yields once 45 ms of the slice are used, so a slice is 45 ms plus the
longest indivisible step. What is left on Verdance is all 60-110 ms: the waterfront piers, a kit
ground patch, one detailed building, the outposts plan. Anvil's own yard builder still has a
0.45 s slice (`anvil:yard`); Verdance was the brief.

Tools: `--load-report` prints `[budget] N ms (cpu M)` per long slice, `[lap]` lines for the
steps between yields, `[model]` for any blocking model or texture load, the models still loaded
on the main thread, and the longest frame by CPU time.

[v12load] Headless runs (the dummy renderer) no longer load files or make meshes on other threads:
in Godot 4.7 that renderer's mesh, material and texture owners are not thread-safe, and two
threads making meshes at once could share a slot (a dead mesh RID; the save round trip failed now
and then in the town build). `BuildBudget.threads_ok()` is false there, so `OrbitPreload.start`,
`BuildBudget.fetch` and the loader's scene file load on the main thread, and the two mesh tasks
("preload meshes", "junk meshes", `BuildBudget.run_mesh_task`) run inline. Pure-data tasks keep
their threads, and a player's renderer is unchanged. So headless `--load-report` frame times no
longer show the threaded loader: measure those in a rendered run, or headless with `--rid-threads`
(the old paths, which can hit the race; `tools/rid_race_stress.tscn` shows it).

**Software Vulkan**. On Mesa llvmpipe with LLVM 19, Godot 4.7.2 stopped advancing
the loading screen with 112 concurrent orbit file requests. This also happened
when the loader waited for the requests before copying any mesh surfaces.
On software Vulkan only, `OrbitPreload` now opens one file at a time between
frame budget checks and retains the results through assembly. The mesh worker
still runs. Hardware and OpenGL keep their existing load paths.

The isolated import and assembly check completed all 112 files with a live render
loop. A full Continue from the earned Garden Row save reached shader warmup.
The 8 GB software renderer test hit its memory guard there. This establishes that
the loader cleared the previous stall. It gives no frame rate or memory estimate
for a physical GPU.

One rendered check (software GL, 960x540 Low, same box): the build took 20.6 s before and 18.0 s
after, over 440 frames instead of 203, longest build slice 4.1 s before and 0.2 s after. What is
left there is the frame in which the 3D scene first draws (the warm-up stage: 6.9 s in software
GL, all shader compiles and uploads at once). It needs a look on real hardware; spreading it
means showing the scene's materials in batches before the world is drawn.

### Perf pass 7 (Nov 10, v5load, headless): hitches in play

`--hitch[=ms]` (systems/hitch.gd, default 30) prints every frame whose main-thread CPU time is over
the limit, with what ran in it (`Hitch.mark` in the streamer, the junk ring, the hinterland, the
site manager, litter, water, fauna, the autosave), a summary every 20 s, and every 10 s a check
that each live piece of the near ring is in a draw buffer. Walks: `--orbit-walk=boost` from
`--orbit-spawn=x,z` (town 0,0; outskirts 0,-260; hinterland and lake 400,300 and -300,500); a
rocket hop: `--orbit-hop=1`.

| 75 s boost walk, frames over 30 ms (CPU) | Before | After |
|---|---|---|
| Start town (0,0) | 6, worst 100-200 ms | 1, worst 33 ms |
| Outskirts (0,-260) | 5-6, worst 68-83 ms | 0-1, worst 27-30 ms |
| Hinterland and lake (400,300) | 3-4, worst 43 ms | 1, worst 33 ms |
| Rocket hop, after the veil lifts | 1.33 s (hub systems), then 40-150 ms spawns | 31 ms |

What was found and changed:
- **A fifth of the near ring's junk was never drawn.** Cells whose pieces are laid a little later
  (the deferred fill) were marked shown while still empty, so their pieces never reached a draw
  buffer: after a short walk 376 of 1,698 live pieces were scoopable and solid but invisible.
  `SphereJunkView._queue_ring` now leaves a cell out until its pieces exist.
- **Laying a cell's pieces** was 12-40 ms in one frame every few metres. `SphereField.
  materialize_step` lays a cell (land or lake) across frames under the fill's 3 ms budget;
  `materialize()` is the same work in one call.
- **The ring's heaps and wrecks** are made when their cell's turn comes in the junk pump (2.5 ms a
  frame), not all at once when the ring moves (30-50 ms).
- **Junk and landmark meshes** for every model are made at load. A model first met while walking
  cost a lite mesh in that frame and a far mesh in the next (30-150 ms each).
- **Wildlife:** the 2.5 s replan runs a part a frame (it was 35-45 ms, 100-200 ms on the first
  frame); the animals' procedural meshes are built at load; the prop scan that birds and spawns
  use walked every MultiMesh instance in the world each time Lumi moved 30 m (30-150 ms) and
  now runs 1.5 ms a frame while the last scan keeps serving.
- **Hub systems** (wildlife, outposts, eggs, the Ledger, decor) were all built in the frame Lumi
  came within 220 m of another hub: 1.3 s, in the last seconds of a rocket hop's landing. A hop
  now switches them behind its veil; a walk-in builds one system a frame.
- **Autosave:** the file is written on a worker thread (`SaveManager.save_game(true, true)`), so
  the frame only gathers the state (24-26 ms on a new game, was 55-75 ms). Every other save is
  synchronous as before and waits for a write in flight.

Left: one animal spawn can still take about 30 ms (finding a free spot); a hub town building as
Lumi walks to it (not hops) keeps frames at 25-45 ms for about 3 s with a few 90-140 ms steps
(the play budget is 6 ms plus the longest step in the town builders); a walk-in hub switch is
five frames of 100-400 ms instead of one of 1.3 s.

### Perf pass 8 (Nov 10, v5load): draw cost with the towns, litter and lakes

Census (`--scene-stats=22`, headless, start site, whole scene, one shadow split counted). The
census now leaves out instances past their `visibility_range_end` from the camera (it used to
count them; `STATS_NO_RANGE=1` gives the old numbers) and names unnamed meshes by their parents
when a group is split (`STATS_SPLIT=Globe`). A/B switches: `--no-shadow-trim`,
`--no-litter-range`, `--water-ripple-far=100000`.

| Start site | Est. draws before | after | Shadow-casting surfaces | Triangles before | after |
|---|---|---|---|---|---|
| Medium | 4,206 | **3,794** (-10%) | 688 -> 564 (-18%) | 7.03 M | 6.54 M (-7%) |
| Low | 4,206 | **3,322** (-21%) | 688 -> 564 | 4.48 M | 3.85 M (-14%) |

Where the scene's draws are now (Medium): ground litter 1,248 (428 MultiMeshes: one per cell and
item kind, 3.1 M triangles), the start town about 1,400, the hub's outposts and eggs 543, Lumi
217, the crash site 164, the hinterland 144.

What changed:
- **Shadows off where none showed.** Facade kit pieces that lie flat on the wall (under 30 cm
  deep: windows, doors, panels, trims; the building body behind them casts), street props under
  12 cm tall (manhole covers), and the outposts' and easter eggs' paint lines, shards, thin plates
  and bits under 12 cm. 124 fewer shadow surfaces, each a draw per shadow split (Medium has two).
- **Litter distance by preset.** Tiny items (5-15 cm, about a pixel at 50 m) stop at 50 m on
  Medium (60 m before) and 35 m on Low; the paper carpet keeps 90 m on Medium, 60 m on Low.
  High and Ultra are unchanged.
- **Lake shader.** The wave numbers and speeds are constants (a division and a square root per
  wave per pixel before); the scum noise is skipped on clean water; the three shortest waves
  (1.3 m and under) and the value-noise chop fade out by `ripple_far` (Low 60 m, Medium 250 m,
  High and Ultra 400 m) and are not computed past it. Per pixel: 7 waves and 5 noise lookups (40
  hashes) before; past the fade 4 waves and 1-2 lookups (8-16 hashes). Checked with a rendered
  pair at Medium from the start town's shore (ripple_far 250 against 100000): no visible
  difference; the far band differs by under 1/255 on average.

Not done, and why: the outposts' ruin pieces (90 meshes) only merge to 75 surfaces because every
piece has its own worn-paint material, and merging breaks the scatter when an outpost is repaired.
The litter is the next real win: 428 MultiMeshes for one ring. One MultiMesh per item kind for
the whole ring would be about 12 draws, but every ring move would re-upload the buffer; a mesh
merged per cell would lose the per-piece sweep.

### Perf pass 9 (Dec 8, headless): steady costs, late game, robots

Headless CPU on a shared 4-core box; nothing here is a GPU or a Mac number. Tools added to
`--hitch`: the last frame's process / physics split, a summary every 20 s with the mean CPU per
frame, node / object / orphan counts and static memory, the end-of-run cost per frame of every
marked step (`[hitch] marks`), and the watch ticks while the game is paused (it used to count a
whole pause as one frame). The local profiler works headless: `godot --headless --debug
--profiling --path . -- ...` prints a per-function frame profile about once a second.

| Run (same command before / after) | Before | After |
|---|---|---|
| Town boost walk, 75 s, frames over 15 ms | 226 | 50 |
| Late save (125 game min, 6 bases), 120 s at time-scale 1: mean CPU a frame | 13.3-15.5 ms | 9.4-11.1 ms |
| same: robot bodies / crew, ms a frame | 4.78 / 2.48 | 2.17 / 1.58 |
| same: one capped robot route search | 41-57 ms | 31-43 ms |

What changed: the HUD's planet % (4-8 ms four times a second -> 1-2 ms), the objective card's
hex pick (8-23 ms four times a second away from town), robot steering's building lookup
(bucketed), robot route A* (packed arrays), the HUD's hub list (cached). Same answers: each
pinned against the old code in `tests/test_perf_scans.gd`.

Left (biggest first):
- Late game, a Haul Bug going for a bale across a lake runs two capped route searches (6000
  cells each) in one frame and fails: 60-150 ms frames every few seconds near busy bases.
  Needs a coarse route graph or a search spread over frames (robot behaviour).
- Opening the Codex on its achievements tab: 100-170 ms (87 cards built at once); the Command
  view ~140 ms; the map ~50 ms.
- A rocket hop's landing: one ~350 ms frame (outposts plan when the hub switches; behind the
  veil or not was not checked) plus the streamer's settle.
- The objective card lays a cell itself when nothing near is laid: 3-7 ms on those refreshes.
- `--autoplay` runs its own management once a second (30-45 ms): marked `autoplay manage`.
- No growth found: nodes 4.3-6.1k, objects 13-17k, static memory flat over 420 s at time-scale 8
  on the late save and 300 s of early-game autoplay.

## Yard machines and hub landmarks (v6yard, Nov 11 2026)

Budgets (pinned by `tests/test_machine_art.gd`): a yard machine stays under 30k triangles, a hub
landmark under 50k triangles and 14 mesh surfaces (the big wheel 20, its gondolas included).
Measure with `godot --headless --path . res://tools/machine_stats.tscn`: one line per model with
triangles (LOD 0), mesh surfaces (draw calls before shadows), meshes, lights and build time.

| Model | Triangles | Surfaces | Before |
|---|---|---|---|
| Auto-baler | 26k | 15 on 6 meshes | 31 single meshes, one draw each, no bevels |
| Belt drive (pad, turntable, one belt run) | 20k | 23 on 9 meshes | 60+ single meshes (36 stripe boxes alone) |
| Hub landmark (each of six) | 22-30k (big wheel 45k with 12 gondolas) | 7-13 (wheel 16) | thin rods in the shared deco mesh |
| Recycler | 28k | 12 on 5 meshes | 40+ single meshes |
| Extra-hub landmarks (tower crane, bus, lighthouse) | 29k, 15k, 13k | 12-14, 9-10, 7-10 | thin rods |
| Picture sign | about 2k a face | none of its own (it is part of the machine's mesh) | new |

- A landmark is one body mesh with automatic LODs, plus one mesh for the turning part (fan, wheel,
  radar). The wheel's gondolas are two MultiMeshes of six. Lights: 2-4 shadowless OmniLights, only
  while the hub is awake, fading out between 70 and 90 m.
- Build cost: 30-60 ms of geometry plus 30-60 ms for the mesh and its LODs on the loaded cloud box.
  StreetDressing spreads the two halves over two frames (`HubLandmarks.warm`, then `data_for`), so a
  town build's longest frame does not grow. A hub's state change (the wake) builds the new state
  once: one frame of about 100 ms on this box, during the wake's own flash and shake.
- The pod was not rebuilt. Its draw calls were already merged by `PodBatch` (story/pod_batch.gd).
  The repair cart beside it is one mesh, 5 surfaces.

## Test time (8 Dec 2026, [perf])

`tools/run_tests.sh` took **76 minutes** (4566 s, main `5874e71`, this 4-core / 16 GB box, one
process after another). It now takes **20 minutes** (1195 s; 21 on the first run) with every check
still run, same arguments, same pass rules. Where the time was: 43 Godot processes, 35 of them a
globe build; each uses one core (CPU time = wall time) and 1.9-2.4 GB.

- **Side by side.** Each `check_exit` step is a `job_NAME` function; `CHECK_EXIT_JOBS` run at a
  time (default: one per core, no more than free memory / 3.5 GB). Steps that read an earlier
  step's save share a job (`walk_travel` + `walk_travel_end`, `walk_travel_save` + `_resume`).
  The long jobs start first. GUT runs beside them in one slot, with its own `user://`
  (`XDG_DATA_HOME`: its tests write `settings.cfg` and saves). `RUN_TESTS_SERIAL=1` or
  `CHECK_EXIT_JOBS=1` is the old order. `--only=a,b` / `CHECK_EXIT_ONLY`, `--list`.
- **A new step** is one function: `job_NAME() { run NAME -- ...; }`. Every `job_` function runs;
  a job that never reports is a FAIL. Times per job: `screenshots/check_exit_times.tsv`.
- **Shared files.** The grid, shell-map and geosphere caches in `user://` are written to a temp
  file and renamed: jobs starting together on a fresh machine read them whole or build their own.
- **Proof it still fails.** Three faults planted at once (the hop lifts 0.12 m; birds call every
  2-4 s; the map's wheel zooms the wrong way): `walk_jump`, `sound_repeat` and `walk_map` each
  FAIL and the run exits 1. A step killed by its timeout FAILs. A failing GUT run with passing
  steps makes `run_tests.sh` exit 1.

| Step (job) | Processes | Before: serial, s | After: in its own slot, s |
|---|---|---|---|
| GUT (1276 tests) | 1 | 250 | 245 |
| walk_travel | 2 | 719 | 735 |
| walk_opening | 1 | 581 | 599 |
| walk_home | 1 | 524 | 500 |
| hex_audit_hubs | 1 | 516 | 553 |
| walk_opening_spots | 1 | 343 | 344 |
| clock_save | 11 | 235 | 236 |
| walk_travel_save | 2 | 215 | 217 |
| old_ledger | 4 | 176 | 178 |
| sound_repeat | 1 | 156 | 157 |
| walk_travel_back | 1 | 129 | 135 |
| walk_jump | 1 | 87 | 87 |
| intro | 2 | 82 | 80 |
| walk_radio | 1 | 77 | 79 |
| walk_map | 1 | 62 | 64 |
| orbit_reload | 2 | 50 | 51 |
| rewatch | 1 | 46 | 49 |
| roundtrip | 1 | 44 | 46 |
| walk_radio_clean | 1 | 39 | 39 |
| hex_audit | 1 | 37 | 40 |
| walk_goals | 1 | 36 | 39 |
| seed_walk | 1 | 35 | 37 |
| quit_on_hop | 1 | 27 | 28 |
| free_mid_build | 1 | 25 | 26 |
| title_walk | 1 | 25 | 26 |
| quit_mid_build | 1 | 23 | 25 |
| import | 1 | 13 | 13 |

The steps themselves are no faster yet: the gain is the four cores. The floor is now the longest
job (`walk_travel`, 12 min) and the sum of CPU time (73 min / 4). Next, in order of gain:
`hex_audit_hubs` is 9 minutes of pure computing (nine hub towns built in one go) and can be
profiled and cut; walks are bound by game time (a headless frame is about 7 ms, 140 a second);
a globe build is 16-17 s of each process (5 s of it model files loaded on the main thread, as
headless must: `BuildBudget.threads_ok`). Not verified on GitHub's runner (the workflow only runs
on `main` and `claude/**`).

Found by the baseline run, on untouched main: `walk_travel` failed once in three runs. A cat walked
up to the rocket in the 1.5 s between the prompt check and the E press; E went to the cat ("E   pet
the cat"), the rocket's list never opened. A real fault (E by the rocket can pet a cat), not timing.

## What the art overhaul costs (8 Dec 2026, [perf])

Main `5874e71` against `origin/wt/art-main` `a62c3f8` (main + the art overhaul), same box, same hour.
**Software GL here** (Mesa llvmpipe, Compatibility, Low, 960x540) for the views; headless for the
census, the load and the walk. None of it is a real GPU: counts (draw calls, primitives, surfaces,
bytes) carry over to the Mac, milliseconds do not. Board: `docs/qa/art_cost_views.jpg`.

| What | main | art | |
|---|---|---|---|
| Draw calls, day: lumi / yard / town / street | 959 / 1055 / 660 / 987 | 1084 / 1189 / 696 / 1050 | +13% / +13% / +5% / +6% |
| Draw calls, dusk and night: lumi / yard / town | 713 / 792 / 653 | 790-812 / 873 / 692 | +11-14% / +10% / +6% |
| Objects in frame, day | 1016 / 1119 / 713 / 1061 | 1195 / 1306 / 805 / 1179 | +11-18% |
| Primitives, day | 3.06M / 3.47M / 2.49M / 3.61M | 2.71M / 3.11M / 2.24M / 3.17M | -10% to -12% |
| Texture memory (every view) | 1366 MB | 1393 MB | +27 MB |
| Video memory | 1678 MB | 1723 MB | +45 MB |
| Peak process memory, rendered run | 4.2-6.3 GB (2 runs) | 5.0 GB | no growth seen |
| Slice built, rendered (`[orbit] ... built=`) | 11.3 s, 11.5 s | 12.0 s | +0.5 s (junk fill 2.3 -> 2.6 s) |
| Loader "ready", rendered | 27-83 s | 44 s | not comparable: 60-85% of it is the shader warm-up frame on software GL (4-33 s on main alone, by the state of the driver's shader cache) |
| Load, headless (3 runs) | 16.1-17.0 s, longest frame 4.8-5.2 s | 16.3-17.1 s, 4.8-5.1 s | same |
| Hitches on the 75 s boost walk, headless (3 runs) | 7, 5, 1 (worst 38 ms) | 11, 4, 2 (worst 42 ms) | inside the noise |
| art/ on disk | 421 MB, 120 models, 514 textures | 455 MB, 125 models, 526 textures | +34 MB |

So the overhaul is not heavier in triangles (it is lighter) and costs nothing measurable in load or
hitches here. What it adds is **draw calls**: more surfaces and more shadow casters. Per group
(`--scene-stats=40`, headless, what stands round the pad on a new game; `STATS_SPLIT=Globe`):

| Group | Surfaces | Shadow-casting surfaces | Est. draws | Triangles |
|---|---|---|---|---|
| Lumi (`Patch`) | 77 -> 118 | 63 -> 95 | 217 -> 331 | 193k -> 192k |
| Regrowth (`CellVerdure`), nothing grown yet | 2 -> 34 | 0 -> 19 | 4 -> 87 | 234k -> 0 (grows with cleaning: not measured late) |
| New junk kinds (trash bag, compost bag, box, crate, gallon bottle, bleach, cleaner, gloves, rusted can) | 0 -> 21 | 0 -> 17 | 0 -> 59 | 0 -> 196k (trash bag 61k, rusted can 36k, gallon bottle 30k) |
| Old junk kinds remodelled (laptop, circuit board, sprays) | 11 -> 17 | | 28 -> 43 | 146k -> 76k |
| Workbench | 13 -> 16 | 13 -> 16 | 39 -> 48 | 8.8k -> 17.9k |
| Whole census | 1646 -> 1770 | 582 -> 652 | 3874 -> 4192 (+8%) | 6.76M -> 6.27M |

### The five most expensive additions, and a budget for each

1. **Lumi: +41 surfaces, +32 of them casting shadows** (+114 estimated draws, on screen all game
   long; the largest single addition). Budget: at most 85 surfaces and 64 shadow casters at the play
   camera (merge parts that share a material; no shadow from parts under about 8 cm: seams, latches,
   cables, glow strips); 150k triangles stays the cap (he is at 192k: over it before and after).
2. **Regrowth flora: 2 -> 34 surfaces and 0 -> 19 shadow casters before a single hex is green.**
   Budget: at most 12 surfaces (one atlas material per layer: ground cover, bush, tree), shadows
   only from trees and only inside about 40 m, and at most 250k triangles in view with the start
   area fully grown (main draws its 234k in 2 calls). The late-game cost must be measured
   (`--life-clean=6,5 --life-grown --scene-stats`) before this merges: it becomes the main reward.
3. **The new junk kit: 9 kinds, 21 surfaces, 17 casting shadows, 196k triangles round the pad.**
   Budget: one surface per kind (the kit has one atlas: 2-3 materials a kind doubles its draws),
   at most 20k triangles per kind in the near ring (trash bag 61k, rusted can 36k, gallon bottle
   30k are over), no shadows from kinds under 0.4 m.
4. **Textures: +27 MB live at the start, +34 MB on disk**: three 2048 px maps for the junk kit,
   three plus a detail map for the outpost pad, a 2048 px mask for Lumi. Budget for the whole
   overhaul: +40 MB of texture memory over main at the start views; prop sets at 1024 px unless
   the camera gets within 2 m (Lumi, the workbench).
5. **Heavier hero props: the workbench 8.8k -> 17.9k triangles and +3 shadow surfaces; the new
   `shuttle.glb` 38.5k and `workers.glb` 24.7k triangles** (the procedural ship was 14.9-32k by
   tier, a robot 2.3-7.3k). Not in the start views, so not in the table above. Budgets: workbench
   12k, a worker robot 8k at LOD 0 with a far mesh under 1.5k (six kinds, crews of 10+), the ship
   40k with LODs (it has `generate_lods`), at most 12 surfaces each.

Not measured here: anything on the Mac (Metal, Forward+, High), the regrowth at late game, a base
with 10+ of the new robots working, the far bases' new pads.

## Model textures: VRAM-compressed, with mipmaps (8 Dec 2026, [perf])

386 textures of the vendor models (`art/vendor/polyhaven/models/*/textures`: every junk kind and
street prop) were imported lossless and without mipmaps. An editor on a real GPU turns such
textures into VRAM-compressed ones the first time it draws them (`detect_3d/compress_to=1`); the
builds come from headless imports (CI, here), where that never happens. So the game shipped them
as RGBA8: 4 MB of video memory per 1k map, a PNG/WebP decode at every load, and no mipmaps (small
far junk aliases). They now have the settings the ground textures already had (CLAUDE.md "Assets"):
`compress/mode=2`, `mipmaps/generate=true`, `compress/normal_map=1` on the 125 normal maps.

| Measured here (software GL, Low, 960x540; headless for the file loads) | Before | After |
|---|---|---|
| Texture memory at the fixed views | 1366 MB | 381 MB |
| Video memory | 1678 MB | 693 MB |
| Peak process memory, rendered run | 4.2-6.3 GB | 3.2 GB |
| The 61 models the globe build loads (files, headless) | 3771 ms | 267 ms |
| Slice built, rendered (`built=`) | 11.3-11.5 s | 7.0 s |
| Draw calls / primitives at the views | 959 / 1055 / 660 / 987 | 960 / 1055 / 660 / 983 (same) |
| The ten view frames, mean difference from the lossless frames | 0.2-2.3 of 255 between two lossless runs | 0.2-2.4 (street 4.7) |
| Imported files of these textures | 737 MB | 714 MB S3TC + 714 MB ETC2 |

Board (yard and street, before over after, looked at: same picture, far junk a little calmer):
`docs/qa/tex_vram_views.jpg`.

Export size: Windows and Linux ship S3TC only (about the same as before). The macOS preset is
"universal" with both formats, so its build grows by about 700 MB before zipping. The owner's Mac
is Apple Silicon (ETC2/ASTC); an arm64-only macOS preset with `texture_format/s3tc_bptc=false`
would take that back and drops Intel Macs: a decision for the owner, not taken here.
Not verified: the Mac itself (Metal reads ETC2 natively on Apple Silicon; no frame here says so).

## Load frames, the guard's "lumi" view, a full crew (9 Dec 2026, [perf], main line 357f8d9+ with the art in)

**The 5 s load frame was headless only.** Headless runs may not make meshes on worker threads
(`BuildBudget.threads_ok`), so the preload's worker task (61 model files, their merged and "lite"
meshes) and the junk view's mesh warm-up ran on the main thread as one piece each: 4.8-5.2 s and
0.8-2.5 s frames in `--load-report`, by construction. Both now do one model at a time with a yield
when there is no thread (`planet/orbit_preload.gd` `warm`, `planet/orbit/sphere_junk_view.gd`).
`--load-report` also prints which yields the build's frames went to (`[budget] frames handed back,
by yield`).

| Load, new game | Before | After |
|---|---|---|
| Headless: `[loader] ready`, longest frame | 16-17 s, 4.8-5.2 s | 8.0 s, 181 ms (longest build slice 152 ms) |
| Rendered, software GL, warm caches: slice built / longest build slice | 11.3-11.5 s / 220 ms | 7.1-7.5 s / 216-222 ms |
| Rendered: `[loader] ready` / its longest frame | 27-83 s / 4-33 s | 21.3-21.7 s / 3.3-3.5 s; cold caches 80 s / 36 s |

(The headless and build gains are mostly the model textures above; the frame is the slicing.)
What the rendered numbers say about a real GPU: the build's own longest main-thread slice is about
0.2 s; every longer frame is the shader warm-up stage, which on software GL compiles and draws 480
materials on the CPU. How long that frame is on Metal is the one load number only the Mac can give.
The first run after a reboot built in 48 s here (cold disk and driver caches): not a game cost.

**For the art guard's perf check** (proposal, `tools/art_guard.py` is main's): compare the
headless `longest build slice` (now a real number: 152 ms) and, in the render pass, `built=` and
`longest build slice` from a `--load-report` on the views run. Do not compare `[loader] ready` or
`longest frame` from a rendered run: they are the software warm-up frame, 3 to 36 s by cache state.

**The guard's "lumi" view: 2139 draw calls was the loading screen.** `run_views` waited 20 s of
wall time after the build; on a cold box the loader's warm-up frame alone lasts longer, so the
first view was counted with the loader's 3D vignette and warm-up meshes still drawn. It now waits
for `Loader.busy()` to end first. Cold caches (warm-up frame 36 s): lumi 1046 draw calls, 1171
objects; warm: 1044. Main before the art: 959. The baseline in `docs/art_baseline.json` still
holds 2139 for that view: it needs re-recording (through the main session).

**A full crew** (`--robots=scoopie:8,haulbug:6,drip:4,seedling:4,multibot:4`, 26 robots at base 1):

| | No robots | 26 robots | Before the art, 26 robots |
|---|---|---|---|
| Draw calls / primitives at the play camera (rendered, software GL, Low) | 960 / 2.42M | 1445 / 2.48M | not rendered |
| Crew census, all within 30 m (headless): meshes / surfaces / shadow casters / triangles | | 780 / 1090 / 714 / 346k | 1658 / 1718 / 1628 / 83k |
| Main-thread CPU per frame, headless, this box | 3.8 ms | 8.3 ms | |

The new robots are 13k triangles each instead of 3k but half the meshes and less than half the
shadow casters, and each has a far mesh from 34 m (`robots/robot_visual.gd` `FAR_M`, 2 draws), so
a crew spread over the yard costs about 19 draw calls a robot at the play camera. Left to cut:
within 34 m a robot is 30 meshes and 27 shadow casters (suggested budget for the art track: 12 meshes, 6 shadow casters).
The script side is 0.17 ms a robot a frame here; 26 robots are over half the frame's CPU.

**Regrowth, start area fully grown** (`--life-clean=6,5 --life-grown`, headless census): the flora
(`CellVerdure`) is 34 MultiMeshes, 1461 instances, 33k triangles, 87 estimated draws: small. The
same view's town life is larger: `HubFrame` 302 surfaces and 547k triangles (201 and 169k on a new
game), and a `cine` group of 292 single meshes with 345 shadow casters (about 1070 draws): the
next thing to batch in a green town. Not rendered yet.

A merge that brings new models needs two import passes (`tools/run_tests.sh` now runs two): after
one, Lumi's `.glb` was still the old import and every start printed a SCRIPT ERROR.

Test time on the merged line (9 Dec): 32 jobs now (other tracks added seven). Full run 1784 s with
two new long jobs (`planet_music` 561 s, `walk_screens` 441 s) starting last; they are in `FIRST`
now. Sum of job time 5534 s plus GUT: about 25 minutes on four cores (not yet run in the new order). A long new step belongs in `FIRST`.

## Batch 5, "cine", the 46 s frame, where Low stands (9 Dec 2026, [perf], on wt/batch5 6131a38)

All software GL (Low, 960x540) or headless; no Mac number.

**Batch 5 at the guard's views** (main ed7c4f8 + perf before; wt/batch5 after):

| View | Draw calls | Objects | Primitives |
|---|---|---|---|
| lumi | 1044 -> 1039 | 1171 -> 1167 | 2.46M -> 2.47M |
| yard | 1128 -> 1111 | 1256 -> 1242 | 2.75M -> 2.76M |
| town | 715 -> 705 | 834 -> 827 | 2.15M -> 2.16M |
| street | 991 -> 976 | 1132 -> 1119 | 2.81M -> 2.81M |
| dusk / night: lumi, yard, town | 726, 808, 707 / 723, 807, 708 -> 726, 798, 701 / 723, 799, 698 | | 1.92-2.25M, same |

Texture memory 427 MB before and after. Slice built 7.1-7.5 s -> 8.0 s; longest build slice 216 ->
264 ms. Boost walk, headless: 0 frames over 30 ms in 75 s (mean 3.7-4.6 ms). So the batch costs
nothing that shows at these views. Its three effects:
- **Clean trail** (`art/clean_trail.gd`): no geometry; one 256 px single-channel map (64 KB) the
  ground shader reads, redrawn within 1.2 ms a frame. Sweeping under autoplay: mean 4.7 ms a
  frame; of 67 frames over 30 ms in 120 s, 63 are the autoplay bot's own planning (`autoplay
  manage`: the test tool, not the game), none is the trail's.
- **Regrowth**, start area fully grown: 34 MultiMeshes, 1461 instances, 33k triangles, 87 estimated
  draws (unchanged). The green town's `HubFrame` went from 302 surfaces / 547k triangles to 261 /
  394k in the batch.
- **Beam**: not in a standing census; not measured apart.

**"cine"** in the census is not town life. It is the story stage (`story/space_stage.gd`, opened
by `story/cine.gd` `open_stage`: the film track's): a SubViewport with its own world holding a
second Lumi and 262 single meshes. `--life-clean=6,5 --life-grown` finishes the area, a story beat
opens the stage, and the main view's 3D is off while it shows (`disable_3d`); `close_stage` frees
it. It is never drawn on top of the town, so there is nothing to batch for play.

**The 46 s frame in `walk_travel` at Stack Works is the walk's own check**, not the game:
`tools/walk_travel.gd` calls `HexAudit.far_hub` in one frame ("N finishable hexes within 100 m").
That is the same work as `hex_audit_hubs` (9 minutes for nine hubs): for each piece
`TargetReach.reach` floods outward over 1 m steps, about 460 ground tests a piece and 200 pieces a
hex, each test sampling the terrain height five times in script (measured over 6 hexes: 555k
tests; slope test 89% of the time, cell lookup 6%, building test 5%). No result-identical shortcut
was found: the flood's grid is laid in each piece's own frame, so nothing is shared between
pieces. A cut needs its owner's say (a reach cache per 1 m ground cell changes verdicts at cell
edges) or a height function in native code.

**Where Low stands.** Low differs from High in effects, shadow distance and triangles, not in
draw calls (headless census at the start, estimated):

| | Low | High |
|---|---|---|
| Estimated draws / surfaces / shadow-casting surfaces | 3159 / 1256 / 647 | 3308 / 1330 / 648 |
| Triangles at LOD 0 | 2.96M | 4.75M |
| Ground litter | 164 draws, 303k | 310 draws, 1.18M |
| Largest groups on Low (triangles) | street furniture 368k, town props 217k, Lumi 196k, hub frame 170k, wrecks 121k, road plates 113k | same |

So on a weak GPU Low saves fill and effects but draws the same 1000-odd calls a frame as High.
Proposal for a Low that stays playable (not built: each step changes the look and has to be
rendered and looked at; the CPU side cannot be judged on this box):
1. no shadows from props under about 0.5 m on Low (647 casters: Lumi 96, hub frame 141, town props
   78, crash site 44; buildings and Lumi's body keep theirs);
2. Lumi's far mesh sooner on Low (16 surfaces instead of 124);
3. street furniture and road plates on their lighter LOD from 40 m (481k triangles, no shadows);
4. the `apply` budget and ring radii are already trimmed (`planet/orbit_quality.gd`).

## The speed test: F9 (9 Dec 2026, [perf])

The Mac's numbers are the gap in everything above, so the game can now take them itself.
**F9 in play** (the pause menu shows "F9: speed test" in its corner) runs a fixed route at the
home base at the current quality, about 70 seconds, then shows a card (`docs/qa/bench_card.jpg`):
frames a second (average, the slowest 1%), the longest frame, draw calls, video and texture
memory, preset, window size, render scale, renderer, graphics card, this session's load time with
its build part and its longest shader warm-up frame, and frames a second per part of the route.
It writes `user://perf_report.json` (on a Mac: `~/Library/Application Support/Greenfall/`) and puts
a one-line summary on the clipboard. F9 or Esc stops the route early or closes the card.

- **Route** (`systems/perf_bench.gd` `ROUTE`, played with the game's own input actions): stand 8 s,
  walk a circle in the yard 14 s, boost down the main street 14 s, look over the lake 8 s, scoop
  10 s, open and close the map 8 s. Vsync and the frame cap are off for the route and put back.
- **Nothing is kept.** The whole game state is taken as a save in memory first; afterwards it is
  put back and the world rebuilt from it behind the loading screen. While the test holds the
  state `SaveManager.save_game()` saves nothing. The player gets the game a Continue at that
  moment would give (so what a save does not hold, such as a running world event, is not kept).
- **It needs** the game loaded, no screen open, no flight, and Lumi within 300 m of the home pad;
  otherwise one line says why.
- `--bench` runs it once the game is up, prints the summary and quits (for a CI job on a Mac, if
  there is one). `--bench-scale=F` shortens the route, `--bench-shot=PNG` (rendered) saves the card.
- **Check:** `tools/check_bench.sh` (job `bench` in `tools/check_exit.sh`): a new game goes
  through one plain load, a real F9 key event starts the test, and the save and Lumi's place
  afterwards must be those of the plain load (three clocks apart: play time, time of day, the
  planet's spin, within 2 s); the route must have moved Lumi, scooped junk and opened the map; the
  card, the hint and the report must be there. `tools/check_bench.sh --fault` keeps what the route
  did and fails ("Lumi (..) -> (..)"). Headless and software GL run it; their numbers are not
  judged and the card says they mean nothing. `tests/test_perf_bench.gd`: the arithmetic.
- **What to ask the owner for:** press F9 once at High and once at Low at the home base, and paste
  the two lines. The warm-up frame in the line is the load number this box cannot give.

## Census fix, Lumi's far stand-in, restarts during renders (9 Dec 2026, [perf])

- **`--scene-stats` counts what is drawn.** It left out instances past their visibility range but
  counted far stand-ins that only show beyond a distance (`visibility_range_begin`). So Lumi read
  100 (earlier 124) surfaces and 196k triangles: his rig plus his far stand-in. Now: 76 surfaces,
  38 shadow casters, 97,878 triangles at the play camera (the Lumi track's own count). Budgets
  above that quote "124 surfaces / 196k" for Lumi are that double count, and the crew's numbers
  (taken inside 34 m) included each robot's far mesh as well: to be measured again.
- **Lumi's far stand-in** (`planet/lumi_lod.gd`, beyond 30 m: Command view, where he is under a
  pixel; rendered and looked at) merged his full meshes: 97,878 triangles. It is now built from
  each mesh's coarsest imported level of detail: 7,416 triangles, same 24 surfaces, no shadows.
  It was also re-merged every 4 s while the camera was far (30 ms on this box each time, in the
  view where the player watches robots work): now it is built once and again only when his look
  changes (which meshes show, their materials; `tests/test_lumi_lod.gd`).
- **Boxes restarting during renders.** Looked for a leak across back-to-back renders on this box:
  no Xvfb or game process left behind, /tmp 322 MB and flat, disk 26%, no swap in use; a rendered
  run peaks at 3-5 GB of 16. This box restarted twice too, once in a render and once in a full
  test run, both with every core at 100% for minutes. Suspect, not proven: the box's own agent
  starved of CPU. `tools/shot.sh`, `tools/art_guard.sh`, `tools/check_exit.sh` and
  `tools/run_tests.sh` now run at low priority (`renice 10`), and the two render tools give Mesa
  one thread fewer than there are cores (`LP_NUM_THREADS`). Other render tools should do the same
  (`tools/light_tour.sh`, `tools/turnaround.sh`, `tools/art_shots.sh`: two lines each).
- **Street lamp lights** (asked by the town track): at most 12 unshadowed omnis lit near the
  camera, 7-9 m range, distance fade from 40 m; every lamp's ground glow as one MultiMesh of
  additive quads. The Compatibility renderer lights a mesh with at most 8 omnis and does not draw
  Decal nodes, so one light per lamp would pop on the town's large merged meshes. Engine limits,
  not a measurement.

## Outpost ruins batched (9 Dec 2026, [perf])

The three ruined outposts round a base were 90 single meshes (69 casting shadows, about 250
estimated draws), there from a new game and never moving until repaired. Each ruin now merges
into one mesh per material and shadow mode after its colliders are made (`PropBatch.merge` in
`automation/outpost.gd` `_build_ruin`; `_clear_ruin` takes it apart first so the pieces still fly
off one by one). Hub frame, new game, headless census: 185 -> 92 meshes, 201 -> 177 surfaces,
141 -> 120 shadow casters, 543 -> 474 estimated draws, triangles the same. The gain is capped by
the ruin's many one-off materials (a worn-paint material per piece): sharing them is the art
side's next step. Rendered by an outpost and looked at; `--target-reach` (hub 0) still passes.

## The speed test's late-game case, and what its check found (9 Dec 2026, [perf])

**Shift+F9** (or `--bench-late`) runs the same route in the heavy case: first, in memory only,
the 73 land hexes within six rings of the pad are cleaned and grown to level 5 and a crew of 26
(8 Scoopies, 6 Haul Bugs, 4 Drips, 4 Seedlings, 4 Multibots) is put to work; the route starts
once the game's own moments that so much cleaning sets off have given Lumi's controls back (21 s
headless). The card and the summary say "late game". Software GL here: 974 draw calls on average
and 1327 at most, against 878 / 996 for the plain test at the same base. Ask the owner for four
lines now: F9 and Shift+F9, each at High and at Low.

`tools/check_bench.sh --late` (second half of job `bench`) compares the save, the profile and the
world itself (dirty cells near home, hexes with a level, robots, junk pieces) with a plain load.
It found three ways the first version did not put the game back, all fixed:
- the profile (`CradleMode.profile`: the system's "restored" percentage, relics, worlds) is not in
  the save, and the late set-up raised it and wrote it to disk. It is now taken and put back like
  the save, and not written while the test runs;
- the achievements' once-a-second look runs even while the game is paused: it found the old
  world's plants and wrote them into the state that had just been put back. The old world is now
  freed (behind a black cover) before the state goes back;
- Steam: an unlock or a stats push during the route would have been for good
  (`steam/steam_service.gd` skips both while the test runs).

**The grown hub** was asked for as "394k triangles, 261 surfaces". At the batch head, with the
ruins batched and the batch's own changes, the grown start area's `HubFrame` is 139 nodes, 210
surfaces, 163 shadow casters, 164k triangles (583 estimated draws). What is left, largest first:
the three ruins' merged meshes (75 surfaces: one worn-paint material a piece; 87k triangles, most of
it the vendor junk models standing in them), four cats (44 meshes, 44 shadow casters, 45k
triangles: eyes, nose and ear linings each cast a shadow), two foxes (15k), the easter eggs (about
45 single meshes). Shared ruin materials (bases track) and no shadows from the animals' small
parts (fauna track) are the next cuts; neither is this track's file.

## What a frame costs on Low (23 Dec 2026)

`--pix-split[=DIR]` (tools/pix_split.gd) switches one thing at a time from a fixed camera, off, on,
off, on, vsync off, and prints the median frame of each state with the frame's triangles and draw
calls. `--pix-view=street` uses the street camera, `--pix-scale=F` sets the 3D scale first,
`--pix-cases=a,b` picks cases. Run it with the Mac alone, and on the Light renderer too
(`--rendering-method gl_compatibility --rendering-driver opengl3` before the `--`).

Apple M5, 1920x1080, Low, start yard, ms saved a frame. Standard is Metal at 100% (8.2 ms a frame),
Light is OpenGL at 67% (13 to 14 ms). Under about 0.2 ms is noise.

| Switched off or hidden | Kind of cost | Standard | Light |
|---|---|---|---|
| All 3D | everything | 5.6 | 9.5 |
| Game paused | scripts, physics | 0.5 to 0.8 | 3.9 to 4.0 |
| Globe/Sites hidden (1.0M triangles, 340 to 400 draws) | triangles, draws | 1.4 | 2.6 |
| Globe/Junk hidden (1.4M triangles, 250 draws) | triangles, draws | 1.6 | 2.5 |
| Junk far band alone (667k triangles, 76 draws) | triangles | 0.6 | 1.0 |
| 3D at a quarter of the pixels | pixels | 1.8 | 0.75 |
| 3D at 75% (with FSR 1) | pixels | 1.15 (0.7) | 0.3 |
| No lighting at all (unshaded) | pixels | 1.4 | 1.1 |
| Player's own step, 120 a second (player/patch.gd) | scripts | 0.2 | 1.0 |
| Lumi hidden (58 parts, 94 draws) | draws | 0.2 to 0.3 | 0.8 to 1.0 |
| Sun shadow | triangles, draws, pixels | 0.25 | 0.7 |
| building_city.gdshader drawn plain | pixels | 0.3 to 0.5 | 0.7 |
| junk_piece.gdshader drawn plain | pixels | 0.4 to 0.5 | 0.5 |
| CrashSite hidden (103k triangles, 99 draws) | draws | 0.2 | 0.5 |
| HubFrame hidden (47k triangles, 43 draws) | draws | 0.05 | 0.4 |
| kit_surface, sphere_ground, litter_carpet, town_road drawn plain | pixels | 0 to 0.3 each | 0.1 to 0.3 each |
| FXAA; MSAA 2x on Light | pixels | 0.1 to 0.25 | 0.25 |
| Fog, colour adjustment, 76 decals, particles, 34 lamps, shadow filter, shadow map 1024, sky light | pixels | noise | noise |
| Scripts of Globe/Sites, Globe/Junk, Litter, Hinterland | scripts | noise | noise |

A fit through the 21 "hide" cases: Standard 0.08 ms a 100k triangles and 0 to 0.15 ms a 100 draw
calls; Light 0.08 ms a 100k triangles and 0.54 ms a 100 draw calls.

What follows:

- **Low at 1080p draws at 100%.** The smaller 3D size comes from QualityDetect.pick, by the size of
  the screen: nothing up to 1920x1200, 75% up to 2560x1600, 67% above. `--bench-scale` is the length
  of the route, not a 3D scale, so the card's "scale 1.00" was right. Built-in PC graphics now get
  75% above 1600x900 on a new install (QualityDetect.BUILT_IN_SCALE); a saved choice stays.
- **No shader is worth a Low variant.** Drawn as plain grey, the dearest one gives back 0.5 ms of
  8.2. The light and shadow work every pixel pays is three times that, and only a smaller 3D size
  cuts it.
- **The Light renderer is held up by the processor, not the graphics chip.** A draw call costs four
  times what it does on Metal, a smaller 3D size gives nothing, and a pause gives back 28% of the
  frame where Metal gives 6 to 9%. Sites and Junk cost through draw calls and triangles; their
  scripts cost nothing. The player's step runs 120 times a second whatever the frame rate, so a
  machine at 30 FPS pays for four of them a frame.
- Parts with many draw calls and few triangles: Lumi (94), the landing pod (99), the hub frame (43),
  street power (26 for 240 triangles), town green (42 for 7k), cell plants (52 for 10k).

## What the triangles of a Low frame are (23 Dec 2026)

`--tri-split --tri-census` (tools/tri_split.gd) lists everything in view by group and distance, in
the simpler version the engine picks for it, picture and shadow apart. Count at 1920x1080: a smaller
window makes the engine pick simpler versions than a player gets.

About 40% of the start yard's 2.57 million triangles is trash, most of it 40 to 80 m away. Of the rest
the dearest part was detail nobody can see: every mesh the game builds in code (street furniture,
lots, ruins, the landmark, merged batches) was drawn in full at any distance, because only imported
files got simpler versions. `AutoLod.later(mesh, arrays)` (art/auto_lod.gd) now makes them on worker
threads and puts them into the same mesh. Call it after building any mesh over 600 triangles that is
not changed again and does not meet a neighbour edge to edge. `--no-auto-lod` leaves it out.

With it: shadow twins on Low may stray 3.5 cm (LowDetail.SHADOW_STRAY_M), weeds are merged in squares
of 24 m instead of one mesh a town, and pebbles on lots stop 35 m past the lot's edge.

| Low, 1920x1080, 3D at 67%, all passes | Before | After | Draw calls |
|---|---|---|---|
| Start yard | 2,567,000 | 2,209,000 (-14%) | 981, now 992 |
| Street with parked cars | 2,184,000 | 1,831,000 (-16%) | 770, now 769 |
| Open street in Bellford | 2,748,000 | 2,203,000 (-20%) | 996, now 1,005 |

By the fit above (0.08 ms a 100k triangles on an M5) this is 0.3 to 0.4 ms a frame there. It has not
been timed on the Intel laptops.

## What Low spares the graphics chip (23 Dec 2026, not timed yet)

On a laptop with built-in Intel graphics a Low frame takes 25 to 43 ms on the chip alone (1280x720).
`systems/low_saves.gd` holds savings for Low only, each under a name: `--no-low-NAME` puts the full
version back for a run. `--quality=0 --low-split[=DIR]` (tools/low_split.gd) times them on the chip,
one at a time, off, on, on, off, prints every pair and saves a picture without each. It does so where
Lumi stands; `--low-views=yard,street` adds a street with much wall in view, for facades and relief. The
case with nothing switched comes first and last: a saving smaller than its pairs differ is not proven.
The junk's ring is compared at 26, 23 and 20 m. The last column is a guess from the code until that has
run on such a laptop; a saving that shows nothing there should go.

| Name | What Low leaves out | What changes in the picture | Guess |
|---|---|---|---|
| aniso | textures seen at a slant are read 2 times at most, not 4 | ground and roads a little softer far ahead; Lumi's metal and rust too where they are seen at a slant | 0.5 to 2 ms; nothing on the Light renderer, which does not heed the setting |
| ground | texture sides worth under 2%, clean earth and grass under a full cover of dirt, paving where none shows: about 28 reads a pixel in a dirty yard become about 13 | nothing to be seen, by the sums | 0.5 to 2 ms |
| ring | junk is drawn in full to 23 m, not 26: about 600 of 2,700 pieces round a busy yard drop from about 220 triangles to 45 | hexes 23 to 26 m off are coarser (their nearest pieces are 14 m off), the big pieces there lose their shadow; with the camera farther than 23 m off heaps drop instead of rolling (it was 26) | 0.5 to 1.5 ms |
| sky | the finest of the cloud layers: 10 noise reads a sky pixel for 13, in the sky's light map 6; on Verdance, with clouds of its own, 18 texture reads for 24 | clouds a little softer; the light from the sky the same but for the wisps | 0.2 to 1 ms |
| facades | window panes are worked out where an opening is, ivy where it can grow; it was done for every pixel of a wall and thrown away | nothing: the parts left out came to exactly 0 | 0.2 to 1 ms in town |
| relief | relief maps of junk and house walls are not read where they have faded out; on walls they fade from 30 to 90 m, not 60 to 180 | walls past 30 m a little flatter, their panes less uneven | 0.2 to 0.8 ms |
