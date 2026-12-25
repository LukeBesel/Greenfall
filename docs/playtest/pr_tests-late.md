Requested by Lucas

# Tests for the late works' models on Ochre, Tidewell, Rime and Anvil

**Not ready yet: the tests are asked for, no result so far. Needs a review.**

**What is new**
Until now no test built any of the twelve late works; `test_late_works.gd` checks only their prices and rules. Four new test files build each work straight from its script, without a planet: the first stage, the last stage, and the last stage as Low builds it. No game code is changed.

For each work they check:
- its footings go at least 0.9 m into the ground, none hangs far below, and its weight is between its feet;
- every corner, place and marker is a finite number, every face has a material; an engine error while building fails the test;
- at most 120,000 triangles and 6 lamps without shadows (2 on Low), and Low draws no more triangles than the other presets (docs/LATE_WORKS.md);
- lamps brighter at night than by day (the first stage of the Long Slide has none), pictures for the purchase film, something solid, and room for Lumi at the desk for the next stage;
- after it is freed, every node of it is gone, its collider and ride too; built and freed twice, no nodes, meshes or materials stay behind.

The four rides (Long Slide, Kite Flight, Ice Run, Long Wire) are followed from the lift to the end of the line. Moving parts are checked too: the Night Sun's lift, the Palm House's lamplight, the glider on the landing deck, the Winter Wheel, the Orrery's planets, the Hanging Gardens' fan.

**Files** (all new)
- `tests/test_late_ochre.gd`, `tests/test_late_tidewell.gd`, `tests/test_late_rime.gd`, `tests/test_late_anvil.gd`
- `tests/support/late_model.gd`: what the four share

**How it was tested**
- Not run yet. Asked for: `test_late_ochre test_late_tidewell test_late_rime test_late_anvil`.

**UNTESTED**
- Everything above until the run is done, also "twice in a row" and "under a minute together".
- Middle stages, looks, sound, frame rate. Without a window the places of copied parts (leaves, ribs, lanterns) cannot be read back, so only their triangles and materials are checked.
- The number of draw calls is not checked; the tests print the number of surfaces.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
