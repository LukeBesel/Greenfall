Requested by Lucas

# Bloom Core films: Lumi stands still when they begin

**What was wrong**
A film takes Lumi's controls away, and without them he only brakes. From the boost he ran on past the camera, and the first shot of the 25% film showed empty ground. Found by reading the code.

**What changed**
- `story/story_scene.gd`, `stand_still`: Lumi's speed over the ground is set to nothing.
- `story/core_charge.gd` calls it at the start of both kinds of film, `story/bloom_finale.gd` before it chooses its picture.
- No new words. Saves need no migration.

**How it was tested** (Windows, Godot 4.7.2, without a window, a user folder of its own for each run; on team/update-one f7eff10b7 together with five other small repairs, `team/playtest-hunt-*`)
- New test in `tests/test_cine_keys.gd`. Without the repair it failed: Lumi ended 8.46 m from where the film looks. With it he stays within half a meter.
- With the repair: `test_cine_keys` 6 of 6, `test_core_beat_overlay` 5 of 5, `test_core_charge` 15 of 15; `test_bloom`, `test_bloom_closed_release`, `test_homeward`, `test_one_planet_ending`, `test_verdance_ending` and `test_story_scene` in one run, 90 of 90.

**UNTESTED**
- The finale (`bloom_finale.gd`) and the later Core films: the same call, the test uses the 25% film.
- A film that begins while Lumi rides the sled.
- How the first shot looks: the test measures where Lumi stands, nobody has watched the film.
- The exported game with this repair.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
