# Shuttle flight line

Seven installed versions of the same working shuttle. The art is original Greenfall work. Reused geometry, atlas and runtime palette are from the project's own shuttle at `9f2018279b820a44adbdbfe22d712485d0aeb12e`. All new fittings, the studio renderer and the small proof lettering are authored in this directory. No external images, fonts, Blender scene, licensed kit or new material dependency.

- [Before and after](lineup.png) shows each installed combination framed to fit. Compare the cockpit and tips in the first four rows, then the lengthened fuselage, wing links, fold collars and protected seed vault.
- [Approach](field.png) takes the actual wide and near offsets, pitch and camera arm lengths from `tools/shuttle_shots.gd` with a 70° field and the seven scales from `ShipTiers`. Flat deck, stationary 1.1 m focus, no collision avoidance. Cropping in the near views reflects the increasing span.
- [Hardware](details.png) shows the mesh in close-up. These are software-rendered GLB inspections. Opaque studio glazing, approximate material response and fixed daylight. Godot adds animated lights, overlays, thrusters, flight controls and the scene. No engine frames are claimed.

## Authoring

The active rocket inherits ShipModel, which selects pieces of `art/models/shuttle/shuttle.glb`. The old ship library and the cinematic ark have no part in this substitution. Names, pivots, material slots, decal UVs, rotor positions and the points sidecar all stay in place.

1. Edit the profiles in `fittings.mjs`. Use millimetres in the parked airframe. The cockpit is in its short-hull position and follows its original pivot. Each loft is a sealed, oriented stack of polygonal sections. Attach a row to the component that carries it. Reuse one of that component's existing slots. On steel the last field is heat, so keep cold metal at 68 or below.
2. From repository root, run `node docs/bakeoff/codex/flight/fittings.mjs` to update `art/models/shuttle/flight_fittings.json`. This small intermediate is committed so that a normal Blender rebuild does not need Node.
3. The normal build remains `blender -b --python art/models/shuttle/build_shuttle.py`. The additional hardware is appended after the base mesh finishing stage to preserve the old surfaces. It is also included in optional Cycles previews. Review any changes from differing Blender versions.
4. For exact replay without Blender, keep the original base commit available in git. Run `node docs/bakeoff/codex/flight/verify.mjs --out /tmp/shuttle.glb`. To check the committed version omit both arguments. This uses the original exported surface bytes and independently emits the new hardware. The check compares the whole direct replay, all original streams, 22 pivots, nozzles, pads, topology, static attachments, moving clearances and the bent wing. Blender may order the JSON differently.
5. Run `node docs/bakeoff/codex/flight/plates.mjs` to draw the sheets from the GLB. Optional last argument selects `lineup`, `field` or `details`. Use Node 22.2 or newer for the local tools. No packages required.

## Mesh counts

| Installed | Original | Current |
| --- | ---: | ---: |
| I | 19,118 | 20,286 |
| II | 19,266 | 20,842 |
| III | 19,198 | 20,604 |
| IV | 19,310 | 21,860 |
| V | 24,656 | 28,350 |
| VI | 28,648 | 32,814 |
| VII | 32,036 | 37,018 |

Counts include both rotors and each fitted piston and gimbal, excluding the game's procedural additions. The whole library has 45,096 triangles, 38 nodes, 17 materials and 135 surfaces. Godot's generated LOD import setting is retained. No new runtime loader is required.

## Review in engine

Replay the shot tool with a fresh slot in both renderers and both quality settings. Check gear, plate seats, section break at V, chart kit, canopy motion, landing, repaint, wake, boarding and the wreck wing. Check for z-fighting on the shoulder ducts, a bright cockpit handle under thrust, and the carrier beneath the wing against the scorch decal. Save and reload, then leave the planet and return. No changes to the first ascent, handling, prices, names, unlocks or saves.
