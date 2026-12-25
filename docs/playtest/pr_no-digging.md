Requested by Lucas

Needs a review. Tests asked for, no result yet.

# The last sleeping digging code is out (job F2)

**What was wrong**
Digging was taken out of the game a while ago. Pieces of it stayed: empty lists for buried parts, a flag nobody reads, the weight of an event that is gone, start options that do nothing, and comments about a detector. Somebody new would take them for a working part of the game.

**What changed**
A player should notice nothing.

- `planet/hex_field.gd`: the four lists for buried parts are gone, with the three places in the save lines that wrote and read them. Nothing filled them any more, and the game saves the globe through `planet/orbit/sphere_field.gd`, which has its own save lines.
- `scenes/slice_orbit.gd`, `tools/orbit_roundtrip.gd`, `tests/test_sphere_field_parity.gd`: they counted those lists and always got 0. The start line in the log no longer says `parts=0`.
- `systems/cradle_mode.gd` (one line), `tools/shared_roundtrip.gd`, `tests/test_early_haul.gd`, `tests/test_glim_guide.gd`: the flag `signal_explained` was set and never read by the game.
- `data/cradle.json`: "Rich Salvage" no longer gives a weight to `rare_part_signal`, an event that does not exist any more.
- `systems/robot_builder.gd`, `data/robot_parts.json`: `dig_fragment_chance` is now `find_fragment_chance`, with a line that explains it. It is in use (a found part can bring a Settler Fragment); only the name was old. The numbers are the same.
- `tools/autoplay.gd`: two upgrades the player bot can no longer buy.
- Comments only: `autoload/DevHooks.gd` (`--near-part`, `--detector-on` and `rare_part_signal` did nothing), `systems/robot_parts.gd`, `tests/test_onboard.gd`, `tools/verdance_pace.py`.

**What stays, and why**

- `_found_keys` in `planet/orbit/sphere_field.gd`: keeps the dug-up parts of an old save and writes them back.
- The upgrades `detector_range` and `signal_finder` in `data/upgrades.json` (both `"retired": true`) with their base values in `data/patch.json`: old saves hold levels a player paid for. Nobody can buy them. `tests/test_bench_tiers.gd` guards that.
- The Request `dig_parts` in `data/events.json`: a live Request ("Find %d Parts in the trash") whose id sits in saves.
- `systems/events.gd` drops a saved `rare_part_signal` quietly; `tests/test_event_save.gd` guards that.
- The sounds `dig` and `detector`: used by garden beds, CDs, shards and small finds.
- `autoload/SaveManager.gd`, `core/save*`, `story/objectives.gd` and the workbench screens belong to others and were not touched.

**Other branches**
Looked at every unmerged commit since 22 December, on any branch known here. `slice_orbit.gd`, `cradle_mode.gd`, `DevHooks.gd`, `robot_builder.gd`, `shared_roundtrip.gd` and `autoplay.gd` are changed in others too, so the change here is one to three lines in each. One spot touches: `team/verdance-fun-events` adds three events to the same comment line 40 in `DevHooks.gd`. When both come together, keep its line and take out only `rare_part_signal`.

**How it was tested**
Asked for, no result yet: `test_every_test_loads`, `test_sphere_field_parity`, `test_field`, `test_save`, `test_cradle_mode`, `test_events`, `test_event_save`, `test_robot_builder`, `test_bench_tiers`, `test_early_haul`, `test_glim_guide`, `test_onboard`, and those that load old saves from `tests/fixtures/`: `test_old_saves`, `test_old_real_saves`, `test_newer_saves`, `test_flat_import`, `test_orbit_migrate`, `test_old_steps`, `test_bughunt_empty_base_saves`.
Checked by hand: both changed data files are still valid JSON, and a search over all scripts and data finds none of the removed names.

**UNTESTED**
- The tests above, until their results are in. That old saves still load is therefore not shown yet.
- Starting the game, and the tools `orbit_roundtrip`, `shared_roundtrip`, `autoplay` and `verdance_pace.py`.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
