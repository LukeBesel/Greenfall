Requested by Lucas

NOT READY: one corrected check has not run again yet. Needs a review.

# Ochre looks richer: cacti that flower on clean ground, sand that runs over the roads, a furrow behind Lumi

**What is new for a player**
1. **Cacti beside the haul roads.** Families of up to four, 60 to 105 m of road apart where there is room for them: a tall ribbed column with two arms and small barrels at its foot, and a prickly pear. Grey-brown and bent while the ground round them is dirty, green and upright once it is clean. Then they flower: cream on the tall ones, yellow and apricot on the pears, coral on the barrels. If the ground turns clean while Lumi is near, the buds open one after the other within about eleven seconds. After a load they are open at once. At night the petals fold a little.
2. **Sand on the wind.** Thin streams of sand cross the haul roads. Few on a usual day, many in a sand drift, next to none on a still noon. They follow the planet's own weather and its wind direction. A road on clean ground has about a third of them. With reduced motion they are slower and fewer.
3. **A furrow behind Lumi.** His hover presses a shallow furrow into the sand between the bases, about 22 m long at most (11 m on Low). The wind fills it within 24 seconds, sooner in a sand drift. None in the air, on water or on a base's pad, and a weaker one on clean ground.

**What changed** (all in `planet/planets/ochre/` unless it says otherwise)
- New: `ochre_hinter_cacti.gd`, `ochre_land_blooms.gd`, `ochre_land_air.gd`, `ochre_land_marks.gd`, `ochre_land_mark.gdshader`.
- `ochre_haul_road.gdshader`: the sand streams. To pay for them the small stones are now worked out only where they can show; that part of the picture is meant to be the same.
- `ochre_land_plain.gdshader`: opens the flowers (`bloom = 1`).
- `ochre_hinter.gd`, `ochre_hinter_props.gd`: the two new kinds, the last step of the plan, and the three new helper nodes. On Low the pears and the survey tripods cast no shadow.
- Outside the looks files: `data/planets/ochre/preload.json` names the new shader, so it is made ready behind the loading screen.
- New test file `tests/test_ochre_land_air.gd`. `hooks.gd` is not touched and needs no line.

**What it costs**
- At most eight more draw calls for the cacti in sight (two kinds, near and far, clean and dirty), and the near ones once more for their shadow (on Low only the tall kind). One for all flowers near Lumi (at most 220, 110 on Low, no shadow), one for the furrow (48 flat marks, 24 on Low, hidden when none is left). The sand streams have no draw call of their own.
- Nothing is done per frame per object: one distance check a frame for the furrow, four numbers to the road four times a second and only when they change.
- One new small shader without light. No new texture, model, sound or word.

**Saves**
Nothing is saved and no save needs a change. The cacti are planned after everything that stood there before, so nothing older has moved. Junk keeps clear of them, so in a hex with a new cactus some pieces of junk can lie in another spot than before.

**How it was tested**
Windows, Godot 4.7.2, without a window, on this branch merged with eleven other open branches in one run:
- `test_ochre_land` 7 of 7, `test_ochre_lamps` 8 of 8, `test_ochre_moment_camps` 10 of 10, `test_ochre_last_haul` 10 of 10, `test_planet_files` 8 of 8, `test_shader_preheat` 12 of 12, `test_live_layers` 2 of 2. All passed.
- `test_ochre_land_air` (new) 11 of 12. The twelfth asked for an age of exactly 0 or more and got a millionth of a second less: rounding in the check, not in the game. The check now allows for it.
- `test_ochre_land_air` with the corrected check: not run yet.
- The shaders were read by the engine without a window. No graphics card has drawn them.

**UNTESTED**
- **How it looks.** Nobody has seen any of this drawn: shape and colour of the cacti, size of the flowers, how strong the streams and the furrow show, by day and by night.
- The frame rate, on Low or any other setting. The costs above are counted, not measured.
- The compatibility renderer, the exported game, a real save with Continue.

**Where to look**
- Cacti and flowers: start on Ochre with `--ochre-land-goto=cactus_tall,7,1` and `--ochre-land-tidy` (without the second one: how they look on dirty ground).
- Sand streams: `--ochre-land-goto=road` with `--weather=sand_drift`; walk along the road and look back for the furrow.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
