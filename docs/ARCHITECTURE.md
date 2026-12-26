# Greenfall architecture

How the code is put together. Checked against the code on 25 Dec 2026 (Godot 4.7.2); counts are approximate.
Rules and commands are in [AGENTS.md](../AGENTS.md); [README.md](README.md) says which document covers what else.

## 1. Big picture

- Pure GDScript with static typing. Scenes are one root node with a script, and the script builds its children in code. Look in the `.gd`, not the `.tscn`.
- The game is one planet at a time, a walkable globe of 10 m hexes. Lumi cleans junk off it, robots help, and clean ground greens by itself. There is no digging, and planting by hand is switched off in `data/plants.json` (rules in `plants/auto_grow.gd`).
- The old flat world is gone ([archive/FLAT_REMOVAL.md](archive/FLAT_REMOVAL.md)), but its words remain: "slice" is the game scene, "orbit" is the round world, "hub" is a base or town, "district" is mostly historical. `Patch` is Lumi and `Glim` is Juno. Some comments still describe the flat game or the globe's build phases, so trust the code over them.
- Tags such as `[orbB]` or `[v5load]` in comments mark the work pass that wrote the line. They are only useful for searching history.

### Boot path

1. `scenes/boot.tscn` (`run/main_scene`) hands over to the `Loader` autoload. `--orbit` goes straight to the game; otherwise the title opens.
2. `scenes/main_menu.tscn` (`ui/main_menu.gd`): title, profiles, settings. Any dev flag skips it, except with `--menu`. Saving is off while it is up.
3. `scenes/slice.tscn` (`scenes/slice.gd`): the game. Section 3 covers how it builds.

Change scenes with `Loader.goto(path)`, not `change_scene_to_file`. The loader (`ui/loading_screen.gd`) loads on a thread, opens a `BuildBudget` so the world builds across frames, warms shaders, then fades out.

Flights between bases stay in one scene (`planet/sites/hub_hop.gd`). For another planet, `Homeward.travel_to_planet()` changes save slots and reloads the slice. All five are enabled in this build. Progress still gates travel. Setting `"open": false` closes a planet (see [ADJUSTING.md](ADJUSTING.md), "Which planets are open").

### Folder map

Script counts include subfolders.

| Folder | Scripts | What lives there |
|---|---|---|
| `autoload/` | 9 | most of the singletons (section 2) |
| `scenes/` | 13 | `boot.gd`, `slice.gd` and `slice_orbit.gd` are the game; the rest are preview and lineup scenes |
| `core/` | 19 | rules and data with no nodes: `BigNum`, `Currencies`, `Pace`, `PlanetCfg`, `GeoSphere`, `OrbitSave`, `OrbitMigrate`, `SphereWork` |
| `planet/` | 558 | the world: `planet/sphere/` (grid, terrain, movement), `planet/orbit/` (the globe the game uses), `planet/sites/` (bases and towns), `planet/bellford/` (start city river and bridge), `planet/planets/` (each later planet's look, prefabs, jobs and story chapters); sky, junk looks and batching at the top level |
| `player/` | 21 | `Patch` (Lumi), `PatchModel`, input sources, `HoverSled`, idle and photo poses, designs |
| `robots/` | 46 | `robots/sphere/` (the crew that plays), `robots/kinds/` (planet robots), `robots/fabricator/`; robot models and the `Fleet` base class at the top level |
| `automation/` | 18 | `Hub` (base levels), `Depot`, `Stations`, `JunkCube` (bales), `Outposts`, `Telescope`, ship and landing pad |
| `plants/` | 17 | `AutoGrow`, `CellVerdure`, `HexLevels`, `Garden`, town greenery |
| `fauna/` | 27 | animals, their sounds and the rules for who lives where |
| `story/` | 98 | `Wren`, `Intro`, `Objectives`, `Goals`, `Interactables`, eggs, shards, treasures, endings |
| `systems/` | 132 | `Research`, `WorldEvents`, `Contracts`, `Homeward` (campaign), `CradleMode` (worlds and profile), loading and quality helpers; `systems/camp/` (start yard), `systems/glim/` (Juno), `systems/extras/` (radio, nursery, album) |
| `ui/` | 149 | HUD, workbench tabs, map, menus, loading screen, `UITheme` |
| `audio/` | 24 | music director, synths, ambience, crew sounds |
| `art/` | 26 | `AssetLib` (model loading), `Mats`, `ProcMesh`, `MeshBatch`, effects, the building kit in `art/kit/`; also models and shaders |
| `steam/` | 7 | Steam wrapper, cloud sync, demo limits |
| `tools/` | 288 | autoplay bot, scripted walks, audits, shots ([TOOLS.md](TOOLS.md)) |
| `tests/` | 788 | GUT unit tests, plus old saves in `tests/fixtures/` |

`assets/` holds newer art (see AGENTS.md for who edits it), `data/` the JSON, `locale/` the translations.

### Data and text

- Numbers and content live in `data/*.json`, in English. `Economy.read_json()` is the plain reader; many systems cache their own file. `PlanetCfg` answers "what does the current planet's data say" from `data/planets.json` and, for the later planets, `data/planets/<id>/`.
- Player text goes through `tr()`, or `TranslationServer.translate()` in static functions. The English text is the key. See [LOCALIZATION.md](LOCALIZATION.md).
- The later planets have their own `route.json` and `story.json` under `data/planets/<id>/`. `PlanetSteps.objectives()` expands the route. In `systems/glim/glim_guide.gd`, `task_cue()` reads `juno` for a step. When a player asks for help or gets lost, `task_again()` can use `ways` if the cue is empty or repeats the card. Keep step IDs stable. The extractor reads both maps.
- [ADJUSTING.md](ADJUSTING.md) lists what each data file changes. [NEW_PLANET.md](NEW_PLANET.md) is the recipe for a planet.

## 2. Autoloads (in load order)

| Autoload | Role | Notes |
|---|---|---|
| `FirstPicture` | shows the loading picture at once while the scripts compile (`autoload/FirstPicture.gd`) | first in the list; it must not name any other class of the game |
| `EventBus` | global signals (`hex_cleaned`, `toast`, `sim_tick`, ...) | gameplay emits; UI, audio and story listen |
| `Settings` | player settings, input map, key glyphs, quality presets | `bind_text()` keeps a label's key prompt current |
| `GameState` | all persistent state as plain data: currencies, `upgrades`, `flags`, `stats`, `world`, `orbit` | runs the 10 Hz `sim_tick`, which stands still behind the loader |
| `Economy` | loads the core data tables; `stat()`, `robot_stat()`, costs, bale values | `stat()` also applies research, designs, heirlooms and base boosts |
| `SaveManager` | save files, profiles, migrations, autosave | loads before `DevHooks`, so it reads the command line itself |
| `SteamService` | the only code that talks to Steam (`steam/steam_service.gd`) | a no-op when the extension is missing |
| `Audio` | sound effects, buses, music mood | see [AUDIO.md](AUDIO.md) |
| `Story` | the one-time story beat for the first clean ground | |
| `Vfx` | pooled particle bursts and floating numbers (`art/vfx.gd`) | |
| `DevHooks` | command-line flags | many flags are listed in its header; the rest are described where they are read |
| `PhysicsGuard` | skips a physics step while the engine's workers have a queue (`systems/physics_guard.gd`) | only bales are rigid bodies |
| `CradleBoot` | loads the profile and picks the world slot before any save is read (`systems/cradle_boot.gd`) | |
| `Loader` | the loading screen (`ui/loading_screen.gd`) | |
| `MixBarrier` | prevents an audio-thread crash (`audio/mix_barrier.gd`) | leave it on |

## 3. How the world is assembled

`scenes/slice.gd` is the root node and a thin facade. It creates `SliceOrbit` (`scenes/slice_orbit.gd`), and `SliceOrbit.build()` adds everything to the slice, in this order:

1. **Load**: use the state in memory after a planet flight (`GameState.reload_in_memory`), else `SaveManager.load_game()`, unless `--fresh`. `OrbitSave.migrate` updates the globe part. Shader preheat and threaded model loads start.
2. **Globe**: `OrbitPlanet.build()` makes the survey, grid, terrain, cells, streamer, junk field and base positions. An old flat save is moved onto the globe here (`OrbitMigrate`).
3. **Day and start base**: `OrbitDay`, `OrbitCrews`, then `OrbitPlanet.build_start_site()`, which creates `SiteManager` and the start yard.
4. **Player and base**: Lumi with `SphereCam`, `Depot`, `OrbitSites`, `Hub`, the workbench, the robot crew.
5. **Growth**: `Garden`, `HexLevels`, `CellVerdure` and the life around it, `LumiLevel`.
6. **UI**: `HUD`, `PauseMenu`, `UpgradesScreen`, then research, achievements and Codex.
7. **Story** (`_build_story`): music, `Wren` and subtitles, `Goals`, `Tutorial`, `Contracts`.
8. **Yard systems** (`_build_yard_systems`): `Interactables`, `WorldEvents`, Signal Tower, extras, `Telescope`, `Camp`, Juno, the intro or the crashed pod, `CoreCharge`, `Objectives`, `HubFrame`, shards, `Bloom`, `LateDirector`.
9. **Restore**: `restore_world()` puts back Lumi, bales, bases and crew. A save made at a far base builds that town now.
10. **Layers**: `OrbitLayers` adds the sky (`SkyDirector`), weather, the map (`GlobeView`), system map, lens view and photo mode.
11. **Settle**: nearby ground and junk fill in, quality is applied, the slice joins the `persist` group and `built` fires.

The order matters: later steps read what earlier ones set. Behind the loader the build is a coroutine that yields at `BuildBudget.check()`; with no budget open (tests, tools) it mostly runs in one go.

### The `world` facade

Systems hold a `world` reference to the slice and reach each other through it: `world.field`, `world.patch`, `world.get("fleet")`, and so on, more than a thousand times.

- Renaming a member of `slice.gd` breaks string lookups with no error. Search for the quoted name too.
- `SliceOrbit` fills members with `w.set("name", node)`. If `slice.gd` does not declare the variable, that does nothing, silently.
- Some members are flat-world leftovers that nothing sets, such as `layout`, `city`, `dressing`, `street_power` and `rocket`. Check for null.
- `world.orbit` is the `SliceOrbit`. From there: `globe`, `sites`, `crews`, `cam`, `layers`, `hub_frame`.

### Sphere systems

- **Cells.** A cell id is a `SphereGrid` index, the same in the survey, field, map and saves. `SphereCells` holds each cell's junk, state and level in packed arrays. After changing a cell's junk through the field, call `OrbitPlanet.write_cell()`.
- **Positions.** Up is radial. Use `SphereGrid.frame()`, `SphereSurface` or `WorldUp`, never `Vector3.UP`. Saves store a direction plus height (`OrbitPlanet.to_dirh`), never x and z.
- **Streaming.** `SphereStreamer` builds ground chunks on worker threads around the camera and moving bodies, with a coarse far shell beyond. `SphereField` makes real junk pieces only near Lumi or a working robot, and `SphereJunkView` draws them.
- **Movement.** `Patch` moves with `SphereMotor` after `enable_sphere()`. `InputSource` is the shared input interface: `SphereInput` for the player, `AutoplayBot` and `SphereAutoInput` for tests.
- **Bases.** `SiteManager` builds each base's `SitePrefab` as Lumi nears it and frees it when he is far away. Machines stand on the prefab's named anchors (`yard_slot()` in `slice_orbit.gd`). `HubPlan` and `HubPurpose` run what each base is for. `HubFrame` rebuilds animals, eggs, outposts, treasures and decor for the nearest base.
- **Robots.** `SphereCrew` runs every robot: `SphereBot` nodes near Lumi, plain records far away, with the same rules. `SphereFleet` lets the workbench treat it as `world.fleet`. `SphereCommand` is Command view.
- **Flat base classes still in use.** `SphereField` extends `HexField`, `SphereJunkView` extends `FieldView`, `SphereLitter` extends `LitterView`, `SphereFleet` extends `Fleet`. `CityLayout`, `CityView` and `StreetDressing` build Verdance's towns inside `planet/sites/verdance_site.gd`. Do not delete them as flat leftovers.

### Saves

**First landing and return trips.** On a new campaign slot after Verdance, `CradleMode.prepare_new_world_state()` starts a new world and restores the locker, including Lumi's portable upgrades. `Homeward.apply_arrival()` uses `data/planets/<id>/homeward.json`. The `arrival` entries grant research below tier 3 on Ochre and Tidewell, below tier 4 on Rime and below tier 5 on Anvil. Lumi lands without money, Parts or crew and builds the bin and workbench for free. A return trip loads the existing slot.

Those new slots set `own_parts`. `CampaignParts.restore()` leaves their Parts local. Older slots without this flag still use the profile balance. Do not infer a shared balance from a `campaign_parts` receipt alone. See `systems/cradle_mode.gd`, `systems/homeward.gd` and `systems/campaign_parts.gd`.

- Files are `user://saves_round/p1` to `p3` (three profiles), each with `slot_N.save` per world and `profile.save`. A save is compressed JSON, written to a temporary file, read back, then renamed; the previous one stays as `.bak`.
- Two games open on one save: there is no lock file. Each game remembers the md5 of the file it last read or wrote (`SaveManager.changed_outside()`). When the slot or its profile is a different file by now, nothing is written over it: this game's progress goes to `<name>.other-<date>-<time>-<process>` and the player is asked which one goes on; the one not chosen stays as such a copy. Either answer first writes this game's world and profile to their side copies and does nothing without them; `keep_this_game()` then renames all files or none. To bring a copy back by hand, close the game and rename `slot_N.save.other-...` to `slot_N.save`, and the `profile.save.other-...` of the same time to `profile.save`.
- A slot with only its `.bak` or a side copy left gets the newest of them back as the save at the start and on the title (`restore_missing()`), unless `erased.save` says that game was erased on purpose.
- `GameState.SAVE_VERSION` is 7. `SaveManager.migrate()` steps a save up one version at a time. The globe part, `GameState.orbit`, has its own `OrbitSave.SCHEMA` (2), with its layout in the header of `core/save_orbit.gd`. To change a format, raise the number, add a step and test it against `tests/fixtures/old_saves/`.
- Before a save, every node in the `persist` group gets `persist_save()` and writes its state into `GameState`. `SliceOrbit.persist_save()` rebuilds `GameState.orbit` from scratch: a new key must be added there, or to `ROCKET_KEYS`, or the next save drops it.
- `GameState.world` is the start base's own dictionary, stored in `orbit.hub_worlds`.
- Autosave runs every 60 s and writes on a worker thread. Losing focus and quitting save at once. Nothing is saved behind the loader or in a rocket flight.
- Nothing happens while the game is closed: never work out progress from the clock.
- `--fresh` starts over and `--nosave` allows loading. Both disable normal slot writes. A nonempty `--save-dir=NAME` enables saves in `user://saves_NAME_round` even with those flags (`DevHooks._ready()`, `SaveManager.root_dir()` and `save_game()`). Use a disposable name for tests.

### Performance and quality

- Presets are applied by `Settings.apply_quality_to_tree()`. Globe budgets are in `planet/orbit_quality.gd`, Mac upscaling in `systems/quality_upscale.gd`, and the first-run choice in `systems/quality_detect.gd` and `systems/quality_probe.gd`.
- Batch static props with `MeshBatch`, `PropBatch` or `KitBatch`. Spread long work with `BuildBudget`.
- On a live node, use `LiveLayers.put()` or `LiveLayers.shine_on()` from `art/live_layers.gd` to change rendering layers or a lamp mask safely.
- Register shared shaders and materials in `data/shader_preheat.json`. For assets unique to a later planet, use `data/planets/<id>/preload.json`. `systems/shader_preheat.gd` reads both to avoid a pause on first use.
- Measurements, targets and the recording steps are in [PERFORMANCE.md](PERFORMANCE.md).

## 4. The planned split of `slice.gd`

The November plan to split `slice.gd` into a `world/` folder was never carried out. The round world replaced the code it described: `slice.gd` is now a short facade and the assembly is in `slice_orbit.gd` (about 1,800 lines). There is no current plan to split that file.

## 5. Health rules

- **Wait for every `WorkerThreadPool` task before quit.** An unwaited task keeps its script alive past shutdown and the engine crashes (exit code 134). Use `BuildBudget.add_task()`, or wait in the node's `_exit_tree`. `Audio._exit_tree()` calls `StorySfx.finish_pending()` and `BuildBudget.finish_pending()` as the last catch.
- **Expect the scene to disappear during an `await`.** Check `is_instance_valid()` and `is_inside_tree()` after it. Quitting or freeing mid-build has its own checks in `tools/check_exit.sh`.
- **No reference cycles between lambdas and the arrays they capture.** They leak the lambda, its script and everything captured. `Settings.bind_text()` shows how to break one (`cbs.clear()`).
- **Do not create a node and then return before `add_child`.** It leaks. Check the condition first.
- **Keep the 150 ms delay in `Audio._exit_tree()`.** Stopped players hand their playbacks to the mixer thread, which needs that time to free them.
- `tools/check_exit.sh` (part of `tools/run_tests.sh`) fails on a non-zero exit, a hang or a SCRIPT ERROR, and lists leaks at exit.
- `tools/warnings_audit.sh` lists every GDScript warning; aim for none. Mark intended ones with `@warning_ignore(...)`. `static_called_on_instance` is off because autoload statics such as `Economy.read_json` are called through the instance.
