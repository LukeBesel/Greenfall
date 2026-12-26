# A26 · Yard refits

Each of the 32 automation purchases and the two upper Workbench tiers now has its own visible hardware. The player can still see into the Baler chamber, follow the rollers across the turntable and watch both Recycler drums. All four files are **part libraries**. Pick one fixed shell at a time, leaving the existing moving nodes, signs, pivots and collision shapes in place.

## Hook for the lead

[MOUNT.patch](MOUNT.patch) contains the proposed calls against `41b30a80f`. This art branch leaves the three live scripts to the lead. Check the patch against the current landing branch before applying it. The order matters on a save with purchases.

- Queue the four libraries with the existing yard paths. Wait for installed kits in `YardArt.dress_board` before building their meshes. Finish fetching and combining the remaining meshes in `join_ahead`. Profile the extra startup cost on a cold Continue.
- Keep `Pad` and `Body` as the scene node names. Update their `yard_lod` source and original Far child together, once per matching upgrade event. Drop any old combined shadow on Low. Keep the lamp and pilot overrides tied to power.
- The repaired Workbench uses the same `Upper` node for the hinge. I and II keep the original bench. II already builds a separate Bot Bay. III adds the microscope. IV keeps it and clips up work slips. Leave worn geometry alone. The Far bench uses one combined mesh per appearance. Refresh all upright benches when buying a tier. Reading the legacy tier for display need not write to the save.
- The Fabricator already goes from one active arm to three. Its [reference sheet](fabricator.png) shows the stock arm poses at the same instant. The Incinerator, outposts and signal tower already have physical changes. No new upgrade IDs or animation tracks.

All names have matching `Low` and `Far` suffixes. Zero stays on the existing automation files. Full-machine maxima include the default two belt runs, both drums or the other three bench parts as appropriate.

| Upgrade | Library in assets/yard | Selected part | High | Low | Far |
| --- | --- | --- | ---: | ---: | ---: |
| [Belt speed](conveyor.png) | conveyor_levels.glb | PadL01–PadL10 | 8,994 | 3,150 | 680 |
| [Baler speed](baler.png) | baler_levels.glb | BodyL01–BodyL10 | 8,948 | 2,870 | 668 |
| [Recycler yield](recycler.png) | recycler_levels.glb | BodyL01–BodyL12 | 8,972 | 3,038 | 684 |
| [Workbench III](workbench.png) | bench_levels.glb | Desk | 8,634 | 2,610 | 672 |
| [Workbench IV](workbench.png) | bench_levels.glb | Requests | 8,962 | 2,766 | 696 |

All 102 new meshes stay in the original metre frames, Y up and +Z forward. The Workbench's shelf has the same powered surfaces and paint pots. Using the original Low castings for tools behind the new equipment, two posts and hidden display ribs saves 1,196 triangles on High.

## Source and inspection

The new shapes and inspection code are original Greenfall work. All base meshes, fittings, colours, lettering, atlas marks and lighting references are from this repository. The three shared maps are `assets/yard/yard_color.png`, `yard_normal.png` and `yard_orm.png`. The pre-kit workbench in that folder is an input. There are no external downloads, fonts, licenses or new Blender scenes.

Edit the four `*_levels.py` scripts under `tools/yard_build/machines/`. `_refits.py` identifies complete connected castings and refuses to remove a different face count. Each replacement bakes independently so other levels cannot cast onto it. `_shelf.py` reads the original bench's colour formats and keeps the shelf on its hinge. From the root, rebuild with the existing yard kit.

```sh
python3 tools/yard_build/build.py conveyor_levels baler_levels recycler_levels bench_levels
godot --headless --path . --import
```

The checked-in GLBs came from the companion inspection bake in [inspect.mjs](inspect.mjs). It reads the shipped stock geometry and implements the two kit primitives used here. [lineup.mjs](lineup.mjs) renders the actual GLBs with the shared colour, normal and ORM maps. Node 22.2 or newer supports the replay without packages.

```sh
node docs/bakeoff/codex/yard/inspect.mjs --exact
node docs/bakeoff/codex/yard/lineup.mjs
```

The inspection compares raw bytes against that bake, validates contacts, attributes, material names, live lens positions, distinct levels and whole-machine triangle budgets. Use the replay on this commit before a native rebuild. Python can reorder vertices, round UVs differently or change the generator field. Compare counts, shading and attachments after a native rebuild, then update the replay if the design changes.

The lineup sheets use the play view in `tools/machine_view.gd`, looking from a 4.6 m rise and 7.9 m offset at 62 degrees vertical FOV. Each row is a central crop with consistent scale per machine. The numbers in teal are visible triangles. The Belt Drive view isolates the upgraded pad and disc from the long runs. The [oblique sheet](details.png) compares the final models on High and Low. These are software studies of the meshes. Gameplay lights, markers, loose tools, separate signs, actual shadows and local scenery still need the game.

## Verification boundary

The inspection geometry, exact replay, proposed patch context and camera studies were checked in memory. Python, Node CLI, the Godot import, GUT, screenshots in both renderers, actual performance, save/load and travel were unavailable here. For the engine check, use a fresh disposable profile and `--no-intro`. Try purchased and stock Continue, multi-buy, power changes, the folded-bench repair, the working gate and platen, drum clearance, the disc and both belt exits. Change High to Low and back and cross the Far boundary on each tier. Quit, reload, leave and return to the planet. Check the existing machine, bench tier and yard tests on the integrated scripts.
