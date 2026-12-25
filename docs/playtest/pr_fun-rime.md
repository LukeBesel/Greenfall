Requested by Lucas

# Rime: the ice suns

**Needs a review. Nobody has looked at a picture of it yet, so this is not READY.**

**What is new**
On the snow outside Rime's home camp stands a frame with five empty hooks, a bench with three cake tins, and a lid with a recipe for a sun: water, a tin, something bright. The old crew wanted one sun each for the long nights, then the wind took the bright things.
- A ribbon on every hook streams toward where its own thing lies, 14 to 34 metres off: red berries, blue buttons, orange peel, a green twig, yellow wool. Where junk lies on one, Lumi cleans first.
- At the bench he chooses a tin for each: round, star or flower. The ice sets, and the sun goes up to its hook.
- By day the suns lay their colours on the snow in their own shapes. By night they glow. The first night he stands by all five, the low northern lights come, and the suns glow one after the other. After that they do so whenever the lights are there.
- At the frame he can set them swinging. Each sun has its note and each shape its rhythm, so the little tune depends on his choice.
- The suns stay for good. The reward is 300 Ice, once, the same as many curiosities (`data/eggs.json`).

Nothing is timed or lost, the card never asks for it, and everything is done with the one use key, so keyboard and controller are the same.

**What changed**
- New: `planet/planets/rime/ice_suns.gd` (the play), `ice_suns_props.gd` (the models, built in code; no picture, sound or model file).
- `planet/planets/rime/hooks.gd`: five lines that put it into the world.
- New tests: `tests/test_rime_ice_suns.gd` (reached, finished, saved, not twice) and `tests/test_rime_ice_suns_ground.gd` (the same place on Rime's real ground, bases and junk). Words in six languages: `tools/words/new/playtest-fun-rime.json`.
- Saves: one new flag, `rime_fun_ice_suns`, written only after he has met the frame. Older saves need no change. Once met, its place is saved and never moves.
- Its place is looked for near the home camp, away from yards, the trail, the late works' ground, the frozen moments and the ice from the sky. If there is no room it does not appear, and the log says so.
- To look at it: `--rime-suns` puts all of it before Lumi, `--rime-suns=5` with five suns hanging.

**How it was tested**
- First run (83516a8c9, together with eleven other branches): `test_rime_ice_suns` did not load and `test_rime_ice_suns_ground` failed 3 of 3. One cause: `ice_suns_props.gd` had a lambda that ended inside a `match`, which GDScript cannot read, so nothing of the ice suns loaded. `test_rime_fun` (3), `test_rime_finish` (16), `test_planet_hooks` (7) and `test_keys_in_text` (3) passed.
- Repaired since: the two lambdas now call functions of their own. Boulders are also kept off the bright things. **Not run again yet.**

**UNTESTED**
- How it looks, by day, by night, on Low, and whether the snow it stands on meets the ground well. No picture was made.
- How it sounds. The notes use the bell that the singing ice uses.
- The real game: where it stands on Rime's real ground with its bases and junk, whether a robot gets in its way, and playing it by hand with keyboard or controller.
- The page on the lid and the lines of Juno on the screen.
- The words in the other languages were not read by a native speaker, and `tools/words/check.py` could not run here (no Python). A small script compared the placeholders and looked up every Japanese and Chinese character in the older texts.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
