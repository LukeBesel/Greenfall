Requested by Lucas

Reviewed by a second helper. Not READY yet: the tests of the newest commit are asked for, no result so far.

# Anvil: lamps that reach the ground, molten slag that lights its yard, and slag that cools, cracks and greens

**What was too dark** (found by reading the code)
- Restored land between the bases: every lamp there got the same reach (7 m) and energy (1.1). Right for a lamp over a door, but the light of a road lamp hangs almost 5 m up, and the ground under it got about an eighth of what a lamp post at a base gives. The same fault was repaired for the bases earlier.
- The three bases with molten slag (The Pour, Slagback Quarry, Blackglass Cut) in ruins: no lamp is on there yet, and the slag glowed over dark ground because it threw no light at all. Low has no screen glow either, so nothing else helped.

**What is new**
- Lamps on restored land get reach and energy by how high they hang, at most those of a base's lamp post. They follow the sun now: before, they burned as bright at noon.
- Molten slag lights its banks. In ruins: two lights a base, three on the higher settings at The Pour and Blackglass Cut. After the first repair: one. From the third stage on: none, the base has its own lamps by then (8 to 11 that reach the ground, as before). The Light renderer draws at most eight lamps on one mesh, so the slag only gets a light while the site has fewer than six; the player's machines and Lumi come on top. The slag's lights have no shadows, end at 48 m, are dimmed by day together with the yard's lamps, and fade as the slag cools.
- Embers rise from the slag (14 on Low), and The Pour, whose furnace is the last one still running, smokes from its chimney (not on Low). Both go with the heat.
- Slag now looks as if it cools: it flows slower and stops, closes to grey basalt, and a net of fine cracks glows in fewer and fewer places. Before, it still slid along as a black crust when it was cold. The plates in the pools are round now; they were stretched four times.
- Grass and small flowers come back along the banks of cooled slag. No meadow grows in the slag any more.
- The lava ridges round every base have fine cracks that still glow low down, less on mended land and not at all once it is restored.

**What changed**
- New: `planet/planets/anvil/anvil_heat.gd`, `tests/test_anvil_heat.gd`.
- Looks: `anvil_lava.gdshader`, `anvil_land.gdshader`, `finish_ember.gdshader` (three new settings; the film at 100% uses their defaults).
- In the film at 100% the meadow leaves the pour free too, so its plants stand in other spots than before.
- `anvil_outskirts.gd`: reach of the lamps, one more material. `anvil_outskirts_field.gd`: the lamps follow the sun. `anvil_landmarks.gd`: the ridge uses the new material.
- `anvil_sites.gd`: a few lines that call the new file.
- `data/planets/anvil/preload.json`: the ember shader moved from the film's list to the first load's.
- No new shader files, no new words, no change to saves: everything follows from a base's stage and restoration.

**How it was tested**
- Reviewed twice by other helpers, by reading only. Repaired after the first time: lamps that burned at noon, one light where the text said two, a test that measured on the slag and not on the bank, no room left for the player's own lamps, grass through The Pour's paving, streaks on the tap hole.
- Changed by the second review: the newest `team/update-one` is merged in (both had changed the shader list in `preload.json`, so the branch no longer merged), and the graphics card skips the cracks of ridges more than 60 m away, where they had faded to nothing but were still worked out. Nothing else was found that had to be repaired.
- Tests on commit d52bd4e6c, merged onto `team/update-one` b1e8dd474 together with eleven other branches: import without a fault, then 129 tests, 0 failed. test_anvil_heat 9, test_anvil_outskirts 22, test_anvil_look 6, test_anvil_hubs 10, test_anvil_finish 27, test_planet_anvil 14, test_hub_sites 19 (one shows only this laptop's known texture warnings), test_shader_preheat 12, test_live_layers 2, test_planet_files 8.

**UNTESTED**
- How any of it looks. Nobody has seen it drawn: no lamp, no slag, no smoke, no crack. The shaders have not been compiled by a graphics card yet.
- Everything after d52bd4e6c: one line of `anvil_lava.gdshader` (how the cracks lie on the upright tap hole), one line of `anvil_land.gdshader` (no cracks from 60 m on), and the merge of the newest `team/update-one`. Tests asked for: test_anvil_heat, test_anvil_outskirts, test_anvil_finish, test_finish_ahead, test_shader_preheat, test_planet_files, test_planet_anvil, test_anvil_look.
- That the new lamp tests in test_anvil_outskirts fail without the repair: that run is still waiting.
- Speed on a laptop with built-in graphics.

**Where to look**
- The Pour in ruins, at night, on Low: the bank of the slag by the tap.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
