# Planet specialists

[All five beside Scoopie](family.png) at a common scale, with their restored fittings. The two rows use the actual High and Low part libraries. In each individual sheet the front three-quarter view uses High, the rear uses Low and each machine is framed to show its tools.

| Worker | Mk I to IV | Equipment added after restoration |
| --- | --- | --- |
| Rime | [Frost Plow](frost_plow.png) | Insulated thaw tanks on the two sides of the hopper and a pair of heated runners at the last level |
| Ochre | [Sand Sifter](sand_sifter.png) | Conical dust filters on the steps, then four lift units under the frame |
| Tidewell | [Dredger](dredger.png) | Stern winches on the Mk III, replaced by ducted fans on the air cushion hull |
| Anvil | [Scrap Cutter](scrap_cutter.png) | Reinforced skip with locked side arms and a raised guard, then a suspended undercarriage |
| Outposts | [Keeper](keeper.png) | Two radios on the relay column and a recessed lift unit in place of the caster base |

## Source and rebuilding

These are original Greenfall parts. The editable sources are the six `planet_*.mjs` files and `forge.mjs` here. Their output lives in `assets/helpers/`. The coordinates in the drawings are millimetres relative to each existing joint. The GLBs are metres, Y up and forward along negative Z. Each node name ends in a finish and a grade. A finish is either the stock crew atlas or the game's own paint, glass or lamp. The stock files are [base colour](../../../../assets/helpers/crew_color.png), [normal](../../../../assets/helpers/crew_normal.png) and [packed occlusion, roughness and metalness](../../../../assets/helpers/crew_orm.png). All three remain beside the GLBs. The stock Mk I add-ons and Scoopie in the lineup come from the existing worker files in that folder. No new third-party assets, fonts or packages.

With Node 22.2 or later from this directory, run the generators needed and then the inspection tool. Each generator rewrites only the corresponding GLB.

```sh
node planet_helm.mjs
node planet_plow.mjs
node planet_sifter.mjs
node planet_dredger.mjs
node planet_cutter.mjs
node planet_keeper.mjs
node render.mjs
```

For just the crane and group use `node render.mjs dredger family`. The small stand in `light_table.mjs` decodes GLB streams and the crew colour texture. `poses.mjs` assembles the bodies at game pivots. `studies.mjs` frames each shot. The studio estimates the shader response, wear, expressions, lamps and working poses. It uses a wire stand-in for the sifter's masked drum. In-game effects, labels, mesh import and final framing need a Godot pass.

## Mesh audit

Counts below are for the mounted GLB surfaces in the inspection pose, **including repeated wheels, tracks and Mk I scrap**. They exclude live geometry such as the eyes, antenna, pistons and effects. Do not sum every surface of one GLB to measure a worker. Only one of its grades and one set of fittings is mounted for a given appearance.

| Worker | High I / II / III / IV | Low I / II / III / IV |
| --- | --- | --- |
| Frost Plow | 7194 / 5552 / 6304 / 5352 | 2169 / 1704 / 1880 / 1568 |
| Sand Sifter | 7010 / 5984 / 6764 / 5460 | 1957 / 1600 / 1820 / 1820 |
| Dredger | 6694 / 5278 / 5646 / 5490 | 2047 / 1452 / 1644 / 1816 |
| Scrap Cutter | 7228 / 5740 / 6300 / 5332 | 2169 / 1726 / 1930 / 1666 |
| Keeper | 6696 / 6528 / 6838 / 6050 | 1822 / 1738 / 1912 / 1662 |

`tests/test_planet_robot_meshes.gd` measures visible triangles including live details, checks a still preview on Low before the crew queue has progressed, then switches the same articulated body back to High. Run it with `test_planet_robots.gd`, `test_robot_levels.gd`, `test_specialist_detail.gd`, `test_near_crew.gd` and `test_mid_crew.gd` after importing.

## For the game pass

Use the existing `tools/planet_robot_lineup.tscn` with `--types=frost_plow,sand_sifter,dredger,scrap_cutter,keeper`, `--looks=restored`, `--group` and `--spacing=2.1` for a comparison. Check each worker on its own ground while working, then check the themed ear fitting, expressions, stationary Low preview and a distant crowd. Use an empty save folder, `--no-intro`, a quit and reload and a return trip.

On the Dredger the hoist remains on the original centreline. The crane reaches it from the port side. Check a stop and immediate restart near the top of the return swing. A simulated restart after about 60 ms let one jaw cross the turret on the old cable easing. Normal cycles and sampled stops cleared the new arm. The timing and work logic are unchanged.
