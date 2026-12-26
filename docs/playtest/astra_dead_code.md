# G57 · Unused code and data in Greenfall

**Review target** — `team/update-one` at `31e8c85eba885afc89f5d33061f3f51e80c7223d`, 26 December 2026. All line numbers refer to that commit.

I found **one unused UI script, ten private functions and three settings** suitable for a small follow-up review. Two Codex pictures never reach the screen but can still load. Keep those pictures until the loader and generator agree about them. This report changes no runtime files.

## What I checked

I indexed 1,360 game scripts, 853 test scripts, 296 tools, 234 JSON files and 137 scene, resource and project files from the full Git tree. I also checked supporting scripts, word files and documentation. I compared additions in 27 open pull requests against this base, including #516, and checked the file list of the pending binary art patch. The lead's unpublished integration build was unavailable.

The first pass counted identifiers, including strings, so calls through `call`, `Callable`, signals and test code can keep a method live. Of 27,657 top-level function declarations, 226 names appeared just once in that pass. That count includes engine callbacks, generated calls and public APIs. I followed each candidate below through its owner, its callers, any runtime name construction and the replacement path. For data I checked which fields the consumer actually reads, including formatted keys. For files I checked global class names, paths, UIDs, generated paths and directory loaders.

These are static findings. I did not run Godot, delete assets or measure export sizes. Recheck the candidates against the integration branch before any removal. A missing reference cannot rule out an external tool or unpublished work.

## File and private functions

Each private name below occurs only at its declaration in the reviewed sources. The last column gives the additional evidence for each recommendation.

| Candidate | Responsibility | How I checked |
| --- | --- | --- |
| `ui/compartment_meter.gd:1–48` and its `.gd.uid` | Old hopper gauge | No scene, script or project reference to the path, `CompartmentMeter`, its UID or `set_values`. The global class lookups request Tunes, Glim or SolarSystem. `ui/hotbar.gd:105,829–835` takes the fill and draws its own gauge with the current Perfect band. Keep `UITheme.meter_colors`, which the hotbar uses. |
| `story/tutorial.gd:259–270` · `_nearest_loose_cube` | Search loose bales | `target()` at 198–217 sends scoop and empty-bin cases to `_pickup_target`, dump to `Objectives.bin_point`, and repair and upgrade to the bench. No step uses the loose-cube scan. |
| `planet/orbit/sphere_field.gd:1161–1164` · `_materialize_floating` | Synchronous water-cell wrapper | Both public paths at 243–272 enter `_mz_begin` and `_mz_run`. Their water branches at 286 and 318 already invoke `_float_begin` and `_float_run`. Keep those two workers. |
| `robots/sphere/sphere_crew.gd:3664–3674` · `_nearest_piece` | Pick by straight-line distance | The active cleaner calls `_sweep_of` and `_next_piece` at 3414–3415. The latter traverses the live pieces at 3629. Neither #501 nor the G53 changes at `66eddc9b` call the old picker. |
| `ui/builder_panel.gd:454–460` · `_mods_text` | Parenthesized bonus string | The preview uses `_show_stats` at 479–504. It compares `concrete_mods` for the two builds and renders the role statistics as rows. The private string formatter has no UI binding. |
| `planet/planets/ochre/env.gd:303–309` · `_path_dir` | Approximate sun path | `_grade` at 312–318 calls the two helpers at 289–299. They read the actual primary light and `SolarSystem.suns_for`. Neither uses the time-of-day approximation. |
| `planet/planets/tidewell/env.gd:1166–1167` · `_ls` | Local scale | The builders use `_lxf` at 1161–1162, which multiplies by `Basis.from_scale` itself. See the box at 1170–1173. |
| `planet/planets/tidewell/outer_props.gd:62–76` · `_spike` | Cone primitive | No prop builder or dispatch table calls the helper. The adjacent tern builders at 82–104 use the chick mesh and the adult flock mesh. Keep the other shared primitives. |
| `planet/planets/anvil/anvil_hubs.gd:478–480` · `_cyl_x` | Horizontal cylinder transform | The helper ignores both dimensions. Working placements at 563, 585 and 646 construct the rotated bases directly. The generated `_p_` calls belong to the separate outskirts script. |
| `planet/planets/rime/rime_bases.gd:361` · `_vtank` | Old vertical tank | Thaw Springs and the glasshouse call `_water_tank` at 693 and 1215. The extra-base builder dispatches to `build` at 175. No site calls the older helper. |
| `planet/sites/verdance_site.gd:632–658` · `_ruin_layout` | Former town reshuffle | Site setup at 279–281 calls `_town_layout` at 391. The constants `RUIN_SHARE` and `START_RUIN_SHARE` at 50–51 are read only by the old function at 635. Review those with it. Preserve the current generator and seed sequence. |

## Settings with no effect

| Field | What the game uses | Follow-up |
| --- | --- | --- |
| `data/camp.json:68` · `builds.sled_post.requires_level` | `systems/camp/yard_builds.gd:77–84,98–104` reads the flag and bench conditions, then asks `HubBuilds.base_level`. That reads `data/builds.json:14` through `systems/camp/hub_builds.gd:67–74`. | Delete only the redundant level field. Keep the live base level, sled ownership and bench requirements. |
| `data/rockets.json:4–7` · `tiers[].cargo_period_s` | The four values 60, 50, 40 and 30 have no reader. `automation/rocket_tiers.gd:32–42,89–107` reads coverage and recharge. `automation/rocket.gd:158–167` uses countdown, warp and flight. `ui/rockets_panel.gd:167–179` reports coverage. | Remove only this field from each tier if old flat-launch support is retired. The adjacent `cargo_mult` is asserted in `tests/test_rocket_tiers.gd:44`. |
| `planet/planets/tidewell/outskirts.json:25` · `routes.draw_m` | `planet/planets/tidewell/outskirts_plan.gd:222,284–291,372` reads route layout, spacing and clearance. `planet/planets/tidewell/outskirts_field.gd:76–83,356–359` in the same directory takes its visibility distances from the top level. No route reader asks for these 50 metres. | Retire the unused nested value. Keep the active distance settings and the clearance value. |

## Texture review

All 289 WebP names under `ui/pictures/codex/` matched authored identifiers after expanding the category and ID rules. The other 61 pictures matched 15 fixed item IDs, 11 robot kinds across four looks and two ending images. This checks names in the direction from file to identifier. It does not establish that every entry has a picture.

Two images have IDs but no visible Codex state.

| File under `ui/pictures/codex/` | Found state | Locked state |
| --- | --- | --- |
| `homeward_verdance_first_orbit.webp` | `Homeward.ORBIT_LOG` draws the orbit mark. | The entry keeps its lock icon. |
| `homeward_verdance_lights.webp` | `Homeward.GREEN_LOG` draws the restored mark. | The entry keeps its lock icon. |

The IDs come from `systems/homeward.gd:24–25` and `data/homeward.json:55–56`. In `ui/codex_screen.gd:781–792` the mark bypasses `art_view` for an unlocked log. For a locked log, the default argument at 586 can still call `art_for(key)` before line 587 discards the result. Neither filename nor import UID has another direct consumer. The generator in `tools/codex_pictures/pages.gd:24–26,1036–1037` still makes both. Before deleting anything, skip the lookup for locked entries and decide whether the exported art or the drawn mark should be authoritative. Check both entries before and after discovery.

I found no safe standalone texture deletion. The 166 fauna skin maps have matching model stems and are loaded through formatted paths in `fauna/fauna_models.gd:174–175` and `fauna/fauna_rig.gd:161–162`. All 19 loose decal images have atlas entries and are read by `tools/kit_decals.py:113–133`. The GLB image tables in `assets/junk/vision/vision.glb`, `assets/critters/beetle/beetle.glb` and `assets/helpers/finder.glb` directly reference their tube, beetle and crew textures. A script-only search misses them. The review focused on first-party assets. Vendor and compressed resources still need a full import graph.

## Keep these apparent matches

- `planet/sphere/_t.gd:1–13` is a standalone `SceneTree` cache benchmark. No scene calls it. It can run from the command line. Consider moving it to tools with its UID after checking external commands.
- `planet/planets/rime/shared_requests/more_bases_prefabs.json:2` is an outstanding data handoff. All seven proposed prefab IDs still differ from the planet file. `planet/planets/rime/rime_bases.gd:27–34,65–69` resolves those differences while retaining old variants.
- `automation/launch_pad.gd:255–257` and `automation/rocket_model.gd:8–10` explicitly preserve older callers. The private-looking `ui/key_hints.gd:30` supplies translation entries matched by `tools/extract_strings.py:129`.
- `story/intro.gd:831,1007,1020` assembles scene and cue names. `planet/planets/anvil/anvil_outskirts.gd:298` and `planet/planets/anvil/fun/machines_b_rig.gd:39–49` assemble prop and site handlers. `planet/planets/tidewell/fun_favours.gd:213` builds script paths from favour IDs. The wake acts and visions do likewise at `planet/sites/wake/wake_moment.gd:34` and `story/vision_scenes.gd:30`.
- `data/bellford.json:35` is read through `key + "_stage"` at `planet/bellford/bellford.gd:354`. Rime film timings use `line_%d_s` at `planet/planets/rime/rime_finish.gd:1412`. The star temperatures in `data/solar_system.json:3–4` may be descriptive metadata. The actual colours are read separately at `systems/solar_system.gd:94–105`.
- Draft #516 calls `line.train_length()` in Engine Nine. Keep the helper at `planet/planets/anvil/rail_line.gd:444`. The five older shack builders still serve `tests/test_outpost_art.gd:144,149`. Leave the yard art alone while the pending bases patch exists.

## Checks for a removal PR

Split UI, world generation and balance data into reviewable changes. Reimport from a clean checkout and run the relevant GUT suites, including `test_robot_builder`, `test_sphere_crew`, `test_tidewell_outskirts`, `test_tidewell_outer`, `test_anvil_hubs`, `test_rime_bases`, `test_hub_builds` and `test_rocket_tiers`. Compare active town layouts from the same seed, water-cell materialization in one step and on a budget, tutorial targeting with and without a full bin, and the hopper at the Perfect band. Check saved worlds as well as new ones. These checks are proposed for the subsequent change.
