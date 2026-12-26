# What crosses the line from the pad camera to Lumi?

At `bb76cdf7844a`, 54 bases outside Tidewell give **864 chest lines**, eight bearings on each of the two usual sides. The source sweep found **16 distinct lines** with a contact in the sampled scenery. Nine touch a Verdance sign in at least one dressing. Seven touch a thin Rime lantern wire. Every contact is on the north camera bearing. The screen result is **UNTESTED**.

**First places to check in play**

1. Lake Light, stepping off on the left, camera north. The broken sign at level 1 cuts the line at 5.79 m. Its solid box should shorten the arm. At level 2 the upright sign here and at the eight other far towns cuts the matching side at 5.62 m. The existing sign panel should bring the camera in at 5.43 m.
2. The Pour, usual side, camera east. The closest sampled crane leg misses by 0.24 m. Check it while turning and walking across the deck. A small change of heading can matter.
3. The last seven Rime bases, left step, camera north. The lantern wire cuts 14 mm of the ray at 6.90 m. Check its appearance before assigning a repair. That small intersection alone gives little evidence of a hidden pilot.

## Reading the tables

Each side column summarises eight finite segments. **Hit** gives metres from Lumi's chest to the first sampled surface. **Gap** gives the shortest distance in metres between any of those segments and the named sample. The bearing identifies the camera's position in pad space. N is −Z and E is +X. The camera moves clockwise at 45° intervals. A row without a hit had no contact in the sampled set at any bearing. The game can add other geometry.

The estimates use 2,154 boxes and rounded segments derived from site builders, plus direct triangle checks of the ship and the Rime wire. The gaps measure those simplified shapes, rounded to the nearest centimetre for comparison. They do not certify a clear screen. The engine test below checks the built meshes and reports all eight bearings individually.

## Verdance

The pad is at (0, 0, −6.5). X gives the sign's seeded centre before damage. The sample includes the broken and upright board poses, posts and later hologram supports. The home sign stands at Z −12.4. Far signs stand at −8.95 and their faces sit 0.10 m forward. The two levels at Lake Light share a single bearing and count once.

| Site | Base | X (m) | Usual step (+X) | Other step (−X) |
|---:|---|---:|---|---|
| 0 | Landing Yard | 0.0 | N holo cap gap 2.49 | N holo cap gap 2.49 |
| 1 | Crane Court | 4.2 | N L2 sign **hit 5.62** | NE L1 sign gap 0.92 |
| 2 | Fairground | -4.2 | NW holo cap gap 1.11 | N L2 sign **hit 5.62** |
| 3 | Tank Hill | 3.4 | N L2 sign **hit 5.62** | NE L1 sign gap 0.39 |
| 4 | Stack Works | 3.4 | N L2 sign **hit 5.62** | NE L1 sign gap 0.39 |
| 5 | Bus Depot | -4.2 | NW holo cap gap 1.11 | N L2 sign **hit 5.62** |
| 6 | Lake Light | -3.4 | NW holo cap gap 0.42 | N L1 sign **hit 5.79**, L2 **hit 5.62** |
| 7 | Gantry Works | 4.2 | N L2 sign **hit 5.62** | NE L1 sign gap 0.92 |
| 8 | Signal Heights | -4.2 | NW holo cap gap 1.11 | N L2 sign **hit 5.62** |
| 9 | Garden Row | -4.2 | NW holo cap gap 1.11 | N L2 sign **hit 5.62** |

The sign position comes from `StreetDressing._pick_style` and the three shapes from `_build_name_sign` and `_build_holo_sign`. With the normal seed, use `(4471 + site × 7919) × 31 + 4242` for the style generator. Its thirtieth PCG32 word picks X from [−4.2, −3.4, 3.4, 4.2]. The broken 4.8 × 1.3 × 0.08 m face rotates −0.62 rad around +Z then 0.12 rad about +Y around its top-left fixing. The upright face has a camera panel with 0.18 m of padding in `SphereCam._shelter_limit`. The projections above precede that correction.

## Ochre

All eight use the standard (0, 0, −7.8) anchor before any accessibility adjustment. The model checks the depot gates, barrels, crate stacks, barriers, lights, selected tower and tank envelopes, the excavator cordon, the truck-stop island, and the terrace walls and glass racks where present.

| Site | Base | Usual step (+X) | Other step (−X) |
|---:|---|---|---|
| 0 | Old Haul Depot | N gate pier gap 2.13 | N gate pier gap 2.13 |
| 1 | The Fallen Wheel | E crate stack gap 2.88 | E crate stack gap 10.89 |
| 2 | Spring Terraces | N terrace gap 3.39 | N terrace gap 3.39 |
| 3 | Bench Cut | S crate stack gap 6.02 | NW barrel gap 2.47 |
| 4 | Mirror Field | S crate stack gap 6.02 | NW barrel gap 2.47 |
| 5 | Truck Stop OH-7 | NE lane bollard gap 2.65 | NE lane bollard gap 6.95 |
| 6 | Slag Dunes | NE smelter gap 5.11 | NW barrel gap 2.47 |
| 7 | Sun-Glass Flats | N terrace gap 3.39 | N terrace gap 3.39 |

Source in `planet/planets/ochre/sites.gd` and `hubs.gd`. The gate piers stand at (±5.6, −15.6) in XZ. The first terrace has radius 15 m. Its 40 sectors retain the path and missing-stone openings. Each wall section uses a 0.70 m deep envelope. Ground-mounted props use the flat yard height. The thin variations of the sand, fallen debris and palm fronds need the generated meshes. The shared depot clutter explains the repeats.

## Rime

Drill Camp uses (0, 0, −6.5). The remaining pads use (0, 0, −5). Lamp posts, strings and bulbs repeat on the same yard pattern, even when the structures around the yard differ. The sample also covers the board, available crate positions and named cabin or shed boxes where specified.

| Site | Base | Usual step (+X) | Other step (−X) |
|---:|---|---|---|
| 0 | Drill Camp | E lamp head gap 0.26 | W lantern wire gap 0.87 |
| 1 | Thaw Springs | N lantern wire gap 0.09 | SW bulb gap 0.03 |
| 2 | Derrick Nine | N lantern wire gap 0.09 | SW bulb gap 0.03 |
| 3 | Lantern Lake | N lantern wire gap 0.09 | SW bulb gap 0.03 |
| 4 | Melt Works | N lantern wire gap 0.09 | SW bulb gap 0.03 |
| 5 | The Borehole | N lantern wire gap 0.09 | SW bulb gap 0.03 |
| 6 | Glasshouse Ridge | N lantern wire gap 0.09 | SW bulb gap 0.03 |
| 7 | Snowcat Depot | N lantern wire gap 0.09 | SW bulb gap 0.03 |
| 8 | Relay Ridge | N lantern wire gap 0.09 | SW bulb gap 0.03 |
| 9 | Cold Store | N lantern wire gap 0.18 | N wire **hit 6.90** |
| 10 | Mess Hall | N lantern wire gap 0.18 | N wire **hit 6.90** |
| 11 | Ice Road Halt | N lantern wire gap 0.18 | N wire **hit 6.90** |
| 12 | North Shaft | N lantern wire gap 0.18 | N wire **hit 6.90** |
| 13 | Ferry Cut | N lantern wire gap 0.18 | N wire **hit 6.90** |
| 14 | Weather Hut | N lantern wire gap 0.18 | N wire **hit 6.90** |
| 15 | Pipe Bend | N lantern wire gap 0.18 | N wire **hit 6.90** |

`RimeBases._yard` moves the four lamp posts by 0.12 rad on variant 1. On the northern string between posts 2 and 3, `_string` piece 2 runs from (−5.504, 3.393, −8.498) to (−4.217, 3.200, −8.343) in site metres. Reconstructing the four-sided rod in `KitMesh.Builder.rod` with `look_y` gives entry at 6.896 m, exit at 6.910 m at the left step. The first point is (−4.500, 3.245, −8.368). The 0.03 m bulb gaps concern the restored lights. Camera surface tilt or the exact standing height can change those small margins.

## Anvil

Yard yaw rotates the scenery about the clear centre. It does not rotate a default rocket anchor. The standard anchor is (0, 0, −7.8). The Pour uses (−6.5, 0, 7.0). Tallstack uses (17, 0, −2) with the pad turned 90°. Bearings remain pad-local in both rows.

| Site | Base | Yard yaw (°) | Usual step (+X) | Other step (−X) |
|---:|---|---:|---|---|
| 0 | Cinder Gate | 0.00 | E crate stack gap 3.15 | NW crate gap 5.30 |
| 1 | Coilworks | 345.35 | E lamp shaft gap 5.00 | SW lamp shaft gap 6.30 |
| 2 | Furnace Row | 217.15 | N lamp shaft gap 3.44 | NE lamp shaft gap 7.30 |
| 3 | Tipple Junction | 305.52 | E signal strut gap 3.42 | W lamp shaft gap 3.61 |
| 4 | Slagback Quarry | 242.63 | NW lamp shaft gap 5.04 | N lamp shaft gap 2.47 |
| 5 | Stillwater Towers | 219.23 | N lamp shaft gap 1.74 | NE lamp shaft gap 4.53 |
| 6 | Barge Cut | 313.86 | NW lamp shaft gap 5.66 | N lamp shaft gap 4.20 |
| 7 | The Pour | 0.00 | E crane leg gap 0.24 | N lamp shaft gap 0.86 |
| 8 | Old Smelt | 0.00 | N hall column gap 1.78 | N hall column gap 1.77 |
| 9 | Tallstack | 0.00 | NE buttress gap 0.87 | NW lamp shaft gap 3.57 |
| 10 | Switchback Yard | 181.45 | NE lamp shaft gap 3.37 | N crate gap 11.27 |
| 11 | Raincatch | 162.18 | E lamp shaft gap 1.43 | SW lamp shaft gap 5.97 |
| 12 | Kiln Street | 267.82 | SE lamp shaft gap 4.72 | W crate stack gap 8.95 |
| 13 | Bucket Bend | 204.47 | SE drums gap 5.73 | W lamp shaft gap 2.41 |
| 14 | Twin Flues | 72.41 | E lamp shaft gap 5.17 | N crate stack gap 4.92 |
| 15 | Ribbon Mill | 145.89 | E crate stack gap 5.59 | N lamp shaft gap 4.01 |
| 16 | Blackglass Cut | 333.24 | E lamp shaft gap 3.60 | N lamp shaft gap 3.20 |
| 17 | Roundhouse End | 318.20 | NW lamp shaft gap 5.91 | N lamp shaft gap 4.27 |
| 18 | Pipe Orchard | 113.97 | N lamp shaft gap 2.91 | NE lamp shaft gap 5.15 |
| 19 | Lantern Court | 334.68 | NE bench gap 3.89 | W bench gap 5.36 |

`AnvilSites._vary` takes the resolved look ID, including the ten later layouts. Home and the three landmark layouts have fixed headings. For the other 16 use `hash(look_id) ^ ((88019 + 7919 × site) × 2654435761)`, discard one word and multiply `randf()` by 360°. For example Coilworks uses `rolling_mill` with seed 95938. The projection uses the inverse yaw to bring a pad ray into the builder's coordinates.

Samples include the lamps and clutter in `_clutter` and `_clutter_spots`, the individual lamp and bench lists, the mill sheds, signal struts, winch foot, cooling towers, crane legs, hall columns, Tallstack buttresses, canal coping, stacks and pipe rows. The Pour's crane is centred on channel sample 14 of 33 intervals. Its near support starts at approximately (5.7, 0.4, 10.0) with a 0.32 m rod radius. The canal checks cover both 44-segment copings. This set does not reproduce the moving jobs, story machinery, every slag heap or every piece of a merged building. Keep the wider Anvil walking checks separate.

## Method and limits

- The globe counts come from `GlobeSpec.of`. Match `HubPlan.entry` by site number, since campaign order can differ. Use `SiteBuilders.site_for_hub`, authored `anchors()`, then `SitePrefab.yard_for` and `default_pad`. These are the initial anchors. Terrain-dependent moves by `SiteReach`, player builds and temporary events require a live globe.
- The target is `HubHop.STEP_OFF` at (4.5, 0, 3) or its X mirror. Add 0.60 m for the chest. At angle a the nominal eye offset from the feet is (d cos p sin a, 1.10 − d sin p, −d cos p cos a). `SliceOrbit` takes Verdance's 7.25 m and −0.27 rad from `play_camera`, giving a 7.399 m line. The other worlds use `SphereCam` defaults 8.6 m and −0.34 rad, giving 8.779 m. No manual zoom, input lag, boost, collision correction or command mode enters the static table.
- Intersect oriented boxes in local space and measure the shortest segment-to-axis distance minus radius for poles and cables. For upright kit lights use a 0.14 m shaft and 0.6 m square foot. Crate clusters use up to a 3.6 m square footprint to allow for yaw. The model samples intact level-two props, with the Verdance sign alternatives shown above. Counts are 99, 298, 1,406 and 351 shapes in table order. Seed estimates use Godot 4.7's 32-bit string hash and PCG32 with the two-word floating-point draw. Existing saves and alternate seeds can differ.
- From `art/models/shuttle/shuttle.glb`, check the selected hull, wings, canopy, engines and gear triangles for Mk I through VII using `ShipTiers.parts_for`, the front shift and 0.035 m resting squat. None cuts the chest lines in either camera profile. A lower line to the feet at Verdance does meet the long Mk V–VII nose at 4.19 m from the usual step looking west toward the eye. The mirrored case is east. The comparison omits added fittings, shader effects and the damaged hull.

## Engine check

**UNTESTED in Godot.** From an imported checkout run

```sh
godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_camera_pads.gd -gexit -glog=1
```

`tests/test_camera_pads.gd` builds each authored prefab with a parked Mk VII as a long-hull check. It samples Verdance's level-one town and repeats it with level-two dressing. The other worlds use level two at 50% restoration. The 1,024 samples each print the first hit before and after `SphereCam.reset_frame` snaps the eye on a spherical test surface. Lines beginning `[pad sight]` show the side, bearing, node or instance, metres from the chest and pad-local hit point. A dash means no triangle in that segment.

The test checks the surveyed count and a known scaled box hit. A reported obstruction is a finding for a separate job. The trace considers visible near mesh and 3D multimesh geometry, skips exhaust and far replacements, and cannot infer final opacity or a shader's vertex motion. A screenshot remains the way to judge how much of Lumi is covered.
