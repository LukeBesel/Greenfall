Requested by Lucas

# Rime: snow that settles and melts, icicles, breath over the chimneys, marks in the snow

**New for the player**

- A ruined base on Rime has been left to the cold: a pillow of snow lies on every yard lamp and lamp post, on the site board, on tables, oil drums and timber lanterns, and a lip of ice with icicles hangs along both long eaves of the cabins. The ice is clear, so a low sun can shine through it.
- When the base is woken all of it melts within a few seconds, from the middle of the yard outwards. The cabins' chimneys then breathe soft puffs of steam.
- On the open snow Lumi leaves a shallow trough, the sled a broader one, and the nearest robots two ruts or a faint trough. The wind fills them in within about three minutes, sooner while it snows. No marks in a base's yard, on grown ground, on water, on a story chapter's ice or from the air.

**Repaired**

- The list asked whether the lake ice of a story chapter can be wrong on ground the chapter cleared. In the code: yes. The chapter sweeps the ground, swept ground counts as clean and greens over, and nothing told the wild plants that a sheet of ice lies there, so grass, bushes and pines could grow up through it. The ice now keeps plants off itself and its bank, also when a save is loaded beside it.

**Left out on purpose**

- Glitter on fresh snow: `docs/ART_DIRECTION.md` section 8 rules out sparkles.

**Changed files**

- New: `planet/planets/rime/rime_settled.gd` and `.gdshader`, `rime_breath.gdshader`, `rime_trails.gd` and `.gdshader`.
- `rime_site.gd`, `rime_bases.gd`, `rime_more_bases.gd`: the builders say where snow lies (one line beside the thing itself); the layout and its random numbers are as before. The picnic tables of one base had a lump of snow that vanished at once; they use the new one.
- `rime_finish_set.gd`: the base in Rime's film at 100% has the snow and the chimneys' breath too, and changes at the cut.
- `rime_outskirts.gd`: puts up the marks. `tales/ice.gd`: keeps plants and marks off. `data/planets/rime/preload.json`: the three shaders are made while loading.

**Cost**

- Snow and icicles of a base: one mesh, one draw, no shadows, not drawn from further than 90 m from the base's middle (62 m on Low) and not at all once melted. Low has half the icicles.
- Chimneys: one draw a base, 5 puffs a chimney (2 on Low), moved in the shader.
- Marks: one draw on the whole planet, 320 flat strips (140 on Low), looked at five times a second, for Lumi and the 5 nearest robots (2 on Low). Nothing drawn when all have filled in.

**Tests**

- `test_rime_ice_plants` (new) on the version before the repair: both tests fail, plants stand on the ice 10 to 12 m from its middle.
- Passed on 24 December, together with eleven other branches: 70 tests, 0 failed (`test_rime_ice_plants` 2, `test_rime_settled` 8, `test_rime_trails` 8, `test_rime_bases` 6, `test_rime_outskirts` 10, `test_rime_lead_grass` 2, `test_rime_fun_sky_ice` 10, `test_planet_files` 8, `test_rime_finish` 16). **That run had commit 0a44670b9, not the two later ones.**
- **Not run yet: the last two code commits** (fa820408d and the review's repairs). The same nine files and `test_every_test_loads` are asked for; no result yet.

**Reviewed by a second helper** (by reading). Repaired in the review:

- After Continue the home base's snow would have lain there again and melted a second time: that base goes up as a ruin on every load and gets its saved level a little later. Behind the loading screen it now changes at once (new test).
- A base that reached its next level seconds after the waking started its thaw again from a standstill (new test).
- `test_rime_settled` could not load since fa820408d: one call still had an argument too many.
- Before that, by the first review: snow at the edge of a base woken on dirty land would have stayed for good; the chimney puffs were lit from the wrong side; two wrong sentences.

**UNTESTED**

- How any of it looks, on any graphics setting: it was not drawn once. Place to look: Drill Camp, the two northern cabins and the lamp posts beside the yard, before and after the base is woken, and once more after Continue (no snow may be left to melt); then walk some twenty metres out of the yard in the evening sun and look back at the marks.
- Rime's film at 100% with the snow and the breath on its base.
- The frame rate on a laptop with built-in graphics.
- The plants under a story chapter's ice in the played game (only the rule is tested).

🤖 Generated with [Claude Code](https://claude.com/claude-code)
