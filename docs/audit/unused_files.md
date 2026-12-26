# Unused files in Greenfall

At `2a0d81b875eb394be230c1a2bcce85ac739311c4`, six files have no apparent game reader, together **5,086,927 bytes**. The three models are still Blender build outputs. Five UID sidecars have no matching source file. This report leaves all assets and scripts in place.

Sizes below are bytes in the tracked Git blobs, excluding sidecars unless listed. Import, compression and export change these numbers. A missing reader is evidence for a review, never proof of space recoverable from a build.

## Files to review first

| Path | Bytes | Evidence |
| --- | ---: | --- |
| `ui/compartment_meter.gd` | 1,634 | No reference to the class, resource path or UID. `ui/hotbar.gd:105,829–835` stores the hopper values and draws the meter itself. |
| `art/shaders/lumi_eyes.gdshader` | 4,230 | The `lumi_eyes` key in `systems/lumi_style.gd:642,734,788` holds a colour on the model. It never loads the shader. |
| `art/shaders/ship_paint.gdshader` | 3,091 | Only a comment in `art/shaders/shuttle_hull.gdshader:7` mentions it. `automation/ship_model.gd:23` preloads the shuttle shader. |
| `art/models/cradle/cradle.glb` | 1,974,616 | `art/models/cradle/build_cradle.py:16` writes this file. `story/cradle_ship.gd:251,318,428` builds the ark in code. |
| `art/models/ship/ark.glb` | 1,208,456 | `art/models/ship/build_ark.py:24` writes another ark. The same procedural builder supplies the ship in play. |
| `art/models/ship/ship.glb` | 1,894,900 | `art/models/ship/build_ship.py:24` writes this hull. The comment in `automation/ship_tiers.gd:53` still names it. `automation/ship_model.gd:20` loads `art/models/shuttle/shuttle.glb`. |

The script and two shaders account for **8,955 bytes**. The three models account for **5,077,972 bytes**. Check the source art workflow before retiring any model. The builders also write `art/models/ship/ark_points.json` (2,745 bytes) and `ship_points.json` (2,662 bytes). The presets include that JSON folder explicitly. The active ship uses `art/models/shuttle/shuttle_points.json` at `automation/ship_model.gd:21`.

One incidental font finding outside those totals is `ui/fonts/AnonymousPro-Regular.ttf` (112,072 bytes). I found only the bold face in `ui/holo_frame.gd:29`, `planet/planets/rime/jobs/memos_props.gd:16` and `art/models/shuttle/build_shuttle.py:926`. Keep the licence and check external art tools.

### Sidecars with missing owners

| Sidecar | Bytes | Stored UID |
| --- | ---: | --- |
| `addons/gut/menu_manager.gd.uid` | 20 | `uid://b3k81q304cji1` |
| `art/shaders/ground.gdshader.uid` | 19 | `uid://teamteogtop3` |
| `art/shaders/junk.gdshader.uid` | 20 | `uid://bo7kg1qpmu1si` |
| `planet/sphere/_t2.gd.uid` | 20 | `uid://d1flqx1ljnuhs` |
| `tools/_onb_probe.gd.uid` | 20 | `uid://bsnk5wa5ps5he` |

Removing the last suffix and looking up each path left these five out of 3,185 `.uid` files (99 bytes total). Every tracked `.gd`, `.gdshader` and `.gdshaderinc` has its sidecar. All 2,095 `.import` files have a source. None of the five UIDs appeared as a resource request. Leave the GUT file to a plugin update.

## Sounds listed but apparently never requested

All 455 files under `audio/sfx/` have a manifest entry. Eleven of the 175 area IDs have no gameplay request I could trace, covering **17 recordings and 710,280 bytes**. These files have real references. `tests/test_area_sounds.gd:14–34` opens every listed take and checks the paths. An isolated deletion breaks that contract.

The first column names the file under `data/sounds/` and the line containing the ID. Each corresponding path is `audio/sfx/<area>/<id>_<n>.ogg`, with `n` starting at 1.

| Manifest | Sound ID | Takes | Bytes |
| --- | --- | ---: | ---: |
| `an_light.json:7` | `an_light_crane_stop` | 1 | 16,558 |
| `an_light.json:23` | `an_light_ladle_tip` | 2 | 33,950 |
| `an_light.json:70` | `an_light_answer_anvil` | 1 | 38,233 |
| `an_light.json:79` | `an_light_ladle_glow` | 1 | 151,182 |
| `an_train.json:4` | `an_train_cab_door` | 1 | 9,906 |
| `weather.json:43` | `weather_fireflies` | 1 | 189,674 |
| `weather.json:4` | `weather_gust` | 4 | 208,270 |
| `ui.json:53` | `ui_buy` | 2 | 22,963 |
| `ui.json:57` | `ui_equip` | 2 | 14,326 |
| `ui.json:61` | `ui_map_open` | 1 | 13,750 |
| `ui.json:64` | `ui_map_close` | 1 | 11,468 |

- The Anvil IDs occur in the source recipes and generated tables. The home light assembles `an_light_ring_1` through `_5` at `planet/planets/anvil/light_scene.gd:60–62`. Those five recordings have a caller.
- `audio/weather_sounds.gd:20–28,72–83` applies aliases to the 27 spell rows on five planets, adds rain and snow, then prepends `weather_`. This reaches 23 of 25 recorded IDs. `data/weather/verdance.json:2` explains that the fauna and plant systems draw the fireflies. The wind mix in `audio/weather_sounds.gd:113–122` fades existing voices without requesting a gust. `tests/test_weather_sounds.gd:33,80–87` expects both.
- The four UI keys have bus and level settings in `data/sound.json`. I found no production caller among `ui/ui_sounds.gd`, the panels or other scripts. `tests/test_ui_sounds.gd:5–6,97–100` lists them and plays a purchase in a fixture.

For comparison, `autoload/Audio.gd:779–797` loads all 178 base takes for 94 IDs, including cues named by the opening and ending shot tables. `audio/area_sounds.gd:21–27,44–56` enumerates nine JSON files and loads 277 area takes on demand. I followed `tw_lost_` through `planet/planets/tidewell/lost_sounds.gd:5–19`, including the bound bell callback and the wood/sand branch in `lost_run.gd:500,782`. The dive calls for the underwater recording directly in `lost_dive.gd:367`. All 15 `tv_bed_` stems match vision scene names used at `story/vision_player.gd:432–435`.

The 56 `audio/planets/` files resolve to 34 direct names and 22 additional takes. `audio/ambience.gd:145–156` tries suffixes `_2` through `_8` only until the first gap. `systems/tunes.gd:63–91` scans the song directory and its immediate subdirectories, strips import and remap suffixes and normalizes names. All 18 song files match IDs in `data/songs.json`. The four separate `audio/made/*.res` banks match `audio/made_sounds.gd:9–20`. The sound check used names, metadata and code only.

## Vendor folders already excluded from export

The six presets have the same eight Poly Haven exclusions under `art/vendor/polyhaven/`. I found no matching gameplay model or texture ID outside the fetch catalogue. These **49 source files and 38,418,025 bytes** stay in the repository even though the presets omit them. `tools/fetch_assets.py:62–65` reads their names from `data/assets.json`. Fetching that manifest again would bring the files back.

| Folder | Files | Bytes |
| --- | ---: | ---: |
| `models/modular_airduct_rectangular_01` | 8 | 2,766,753 |
| `models/modular_chainlink_fence` | 8 | 7,292,015 |
| `models/modular_electric_cables` | 8 | 6,018,719 |
| `models/modular_electricity_poles` | 8 | 12,423,631 |
| `models/modular_metal_gutter` | 5 | 2,213,355 |
| `models/rollershutter_door` | 6 | 2,342,983 |
| `textures/polystyrene` | 3 | 2,622,247 |
| `textures/raked_dirt` | 3 | 2,738,322 |

`art/asset_lib.gd:7–8,93,518–549` repeats the ID in `models/<id>/<id>_1k.gltf` and `textures/<id>/<id>_<map>_1k.jpg`. I matched the original case and checked the `diff`, `nor_gl` and `arm` names. Of 99 model sets, 72 have a literal game path, 21 more have a matching ID and six are excluded above. Of 36 texture sets, 34 have a matching ID. An ID in a preload list or prop table is a reason to keep the set. It does not establish that every material uses all three maps.

## Models and pictures worth keeping

| Files | Bytes | How the game or builder finds them |
| --- | ---: | --- |
| `assets/litter/*.glb` (27) | 1,056,888 | Source models. `planet/junk_looks.gd:25–31,201–202` expressly chooses the reduced `.res` meshes, including `drum_01` → `barrel_01` and the other two barrel aliases. |
| `assets/junk/*/*.glb` (10) | 10,265,280 | Source models with matching `.res` files. Nine large items use the same loader. `story/vision_tvs.gd:15` names the remaining TV mesh. Both the TV GLB and mesh refer to its tube maps. |
| Ten unsuffixed animal GLBs in `art/models/fauna/` | 13,878,940 | `fauna/fauna_rig.gd:81–90` prefers `<id>_skin.glb`, then tries `<id>.glb`. All ten have a skin today. They remain fallback paths. |
| `art/kit/decals/*.png` except `atlas.png` (19) | 100,953 | `tools/kit_decals.py:113–133` enumerates these inputs and writes the atlas and coordinates. `art/kit/kit_materials.gd:404,501` loads a named decal or defaults to the atlas. |
| `ui/pictures/codex/homeward_verdance_first_orbit.webp` | 16,668 | The unlocked log shows the orbit mark. |
| `ui/pictures/codex/homeward_verdance_lights.webp` | 33,892 | The unlocked log shows the restored mark. |

The last two images illustrate why an invisible picture can still have a reader. In `ui/codex_screen.gd:816–820` the unlocked entries bypass the picture. For a locked entry, `art_view` at lines 587–589 can resolve the texture in a default argument before checking `got`. The generator at `tools/codex_pictures/pages.gd:1036–1037` still owns both. This confirms the earlier observation in [the dead code review](../playtest/astra_dead_code.md).

I checked **324 PNGs, 494 JPEGs and 289 WebPs** in the game folders. I found no image without a path, model, generated name or build input. That includes the vendor sets already excluded above.

- `systems/codex_art.gd:13–37` changes the colon in a key to an underscore and redirects museum exhibits to the relevant treasure, egg or relic. I combined the Codex categories, planet fauna, all treasure and find lists, Homeward logs and exhibit references. All 289 existing WebP stems matched. Some valid entries intentionally use icons.
- `tools/item_pictures.gd:93–110` supplies 15 base IDs and 11 robot types with four looks each. `ui/item_picture.gd:16–18,40–59` omits the salvage suffix and handles row prefixes. Those 59 names plus `ending_before.png` and `ending_home.png` account for the 61 top-level pictures.
- `fauna/fauna_models.gd:30–40,174–175,232–242` and `fauna/fauna_rig.gd:161–162` account for the base and five planet bakes, 83 skins with matching colour and normal maps, and 45 parts files. For parts, trim `_fly` before appending `_parts.glb`. `planet/sites/outpost_pad.gd:46–53` joins `quay_` or `pad_` to albedo, normal and ORM names.
- The Rime side activities use 23 mesh resources. `planet/planets/rime/fun/iced_bot.gd:14–16,131–149` maps modern to restored for three robot shells in three looks. `snow_bots.gd:15–20,211` supplies 14 shapes.

## Scripts kept by tests, previews or developer switches

Of 1,409 scripts in game folders, 212 had no incoming game path or GDScript class match on the first pass. I could pair 194 with a generated path and an ID, including code behind developer switches. The remaining 18 are the hopper meter above and these 17 files. A test that loads the source still depends on the file.

| Script or input family | Bytes | Reader or purpose |
| --- | ---: | --- |
| `audio/music_offline_mixer.gd` | 2,110 | `tests/test_planet_audio.gd:6` and `tools/render_music.gd:7` preload it. |
| `planet/planets/anvil/fun/machines_a_look.gd` | 1,905 | `fun_preview.gd:37` takes `--fun-look=machines_a_look`. |
| `planet/sites/coast_mileposts.gd` | 6,179 | `tests/test_journey.gd:142` loads the roadside boards. |
| `planet/sphere/_t.gd` | 511 | Standalone `SceneTree` cache timing probe. No in-tree caller found. Check manual use. |
| `planet/sphere/sphere_place.gd` | 5,041 | `tests/test_sphere_move.gd:294` samples a spherical cap. |
| `planet/sphere/sphere_walker.gd` | 4,458 | `tests/test_g9_feel.gd:19` and `tests/test_sphere_move.gd:22` use it. |
| `robots/kinds/keeper_post.gd` | 1,648 | `tests/test_planet_robots.gd:221` places the Keeper. The production call described in the source comment was absent. |
| `scenes/robot_turn_model.gd` | 758 | Manual input to `tools/turnaround.sh` per lines 2–3 of the model. |
| `ui/lumi_screen.gd` | 1,371 | `tools/ui_audit_run.gd:360` uses the projected rectangle. |
| `ui/research_panel.gd` | 14,977 | `tests/test_v10ui.gd:244–245` reads the source text. |
| `ui/upgrades_panel.gd` | 4,839 | `tests/test_ui3.gd:32` instantiates the panel. |
| Six `player/designs/patch_*.gd` scripts | 242,146 | Candidate manual inputs to `scenes/turnaround.gd:67–69`. It takes an arbitrary `--model` path. I found no automatic selections of these six. |

The six design suffixes are `beetle_v2b_installed`, `drum`, `sweeper`, `v2a`, `v2b` and `walker`.

There are 23 scenes in the same folders with no incoming game path (4,245 bytes, plus 144,643 bytes in the attached scripts). Each has a script with the same stem. These are preview and recording entry points, for example `scenes/ship_preview.gd:2–7` gives the command to start its scene. I treated them separately from the seven scenes with incoming references, some of which are also developer options such as `--sphere-demo` in `scenes/boot.gd:7–8`.

| Folder | Preview or recording scenes (append `.tscn`) |
| --- | --- |
| `planet/planets/anvil/` | `anvil_preheat_record`, `finish_preview`, `outskirts_preview`, `site_preview` |
| `planet/planets/anvil/fun/` | `fun_preview` |
| `planet/planets/ochre/` | `site_stage` |
| `planet/planets/rime/` | `finish_preview`, `land_preview`, `outskirts_preview`, `site_sheet` |
| `planet/planets/rime/jobs/` | `jobs_stage` |
| `planet/planets/tidewell/` | `site_board` |
| `planet/sites/` | `site_preview` |
| `scenes/` | `design_lineup`, `hero_preview`, `robot_lineup`, `rocket_preview`, `ship_preview`, `story_preview`, `style_builder_shot`, `style_lineup`, `turnaround` |
| `story/finish/` | `verdance_finish_preview` |

### How I followed generated script and shader names

| Source of the name | Reader and cross-check |
| --- | --- |
| Planet hooks, fauna and road props | `core/planet_hooks.gd:36`, `fauna/fauna_models.gd:34–40` and `planet/sites/road_folk_lifts.gd:18,67` expand planet IDs. |
| Marks | `systems/marks/clean_marks.gd:83,133–140` joins the planet's marks directory, row ID and `.gd`. All 91 IDs across the five `marks.json` files had a matching script. Of these, 89 lacked a direct inbound match. |
| Base builders, wakes and games | `planet/sites/base_character.gd:76–82` uses `data/base_looks.json` builders. `planet/sites/wake/wake_moment.gd:34,304–307` maps `do` to `act_<do>.gd` unless a row supplies a script. `planet/games/yard_games.gd:298` takes `script` from `data/yard_games.json`. |
| Story | `story/treasure_props.gd:18–21` expands the list of things. `story/vision_scenes.gd:29–31` looks up a planet's vision scene by its kind. |
| Rime and Ochre | Under `planet/planets/`, `rime/jobs/rime_jobs.gd:35–47` loads the 15 job IDs from the hub chains in `data/planets/rime/planet.json`. `rime/fun/fun.gd:7,28–32` and `ochre/moments/ochre_moments.gd:15,36` expand their own lists. |
| Tidewell | `planet/planets/tidewell/fun.gd:64–88` discovers `fun_<id>.gd` and checks `IN_THE_GAME`. `fun_favours.gd:21,27,213` adds eight `fun_favours_<id>.gd` files. |
| Anvil | `planet/planets/anvil/fun/anvil_fun.gd:16–18,75–80` distinguishes active parts from five parked ones. Only `--fun-play` selects `finds`, `gardens`, `life`, `events` and `spotless` (113,508 bytes). `events.gd:14,107` adds ten `events_<id>.gd` parts (38,531 bytes). |
| Shaders | Of 49 shaders without a literal path, 39 match seven builders in `planet/late/` such as `anvil/hanging_gardens.gd:13,81–88`. Six match `planet/planets/anvil/fun/machines_b_props.gd:6,35`. The two shaft names are explicit arguments in `planet/planets/rime/jobs/shaft_set.gd:55,70,117`. The two remaining shaders are in the first table. |

## How to repeat the audit

1. List the tracked tree at the commit above, with blob sizes. The snapshot contains 12,915 files. Separate game folders from `tools/`, `tests/`, `addons/`, documentation, captures, website, studio, art concepts and the ignored Quaternius archive. Check `.gdignore` before assuming Godot can see a directory. The comparison covers all 2,707 GDScripts, 144 text scenes, 18 text resources, 441 shaders, 32 shader includes and 203 files under `data/` ending in `.json`. It also uses project settings, planet-specific tables, build scripts and presets.
2. Match `res://` and relative paths, unique basenames, includes and references to declared GDScript classes. Keep comments and output paths separate. Check direct UID syntax against the candidate sidecars and import UIDs. The explicit `uid://` lines in the scanned script, scene and resource text were in GUT. Start with `project.godot:12,18` for the main scene and autoloads. Keep tool and test entry points separate. `autoload/DevHooks.gd:176–179` expands tool names and `tools/run_tests.sh:21` discovers tests by directory.
3. Read the image and buffer URIs in 99 glTFs, the JSON chunks of 235 GLBs and all 334 model import files. The glTFs point to 99 binary buffers and 386 JPEGs. GLB references include 48 distinct external PNGs. The three shop imports bind `assets/buildings/quay.tres` and `quay_glass.tres` as external materials. A path search of the scripts alone would miss both.
4. For the 66 non-audio `.res` files, decompress the Zstandard blocks covering the Godot binary resource header, skip the string table and read the external dependencies. The 60 meshes and six fauna resources had 189 references to 163 distinct paths. All targets existed. They included the litter and junk materials. No dependency relied on a UID alone.
5. Compare the remaining stems with the lists and patterns above, including optional fallbacks and alternate file names. Check the six `all_resources` export presets separately. They can pack an imported asset even if the game never requests it. A file under `tools/` can still ship unless an exclusion applies.

This is a static reference audit. It does not establish that every path is reachable from a new game. It cannot see external tools, arbitrary command-line choices, an editor's local UID cache or strings assembled from untracked input. I did not inspect audio payloads, run Godot or build an export. Before removing anything, open the affected scene in a clean import, run its tests and compare the exported file list on each target.
