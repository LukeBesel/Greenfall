# Yard machine models: how they are made

From 23 December 2026 the yard machines are modelled in this repository, by script. Nothing here
needs Blender. The approved incinerator, workbench, Bot Bay, charger and signal tower (ChatGPT,
docs/ART_LOG.md slots 46 to 50) set the look; everything new uses their atlas and colours.

## Files

| What | Where |
|---|---|
| The kit: boxes, lathes, tubes, vents, lamps, the GLB writer | `tools/yard_build/kit.py` |
| One script per machine | `tools/yard_build/machines/NAME.py` |
| The models (never edit by hand, rebuild) | `assets/yard/NAME.glb` |
| The shared textures | `assets/yard/yard_color.png`, `yard_normal.png`, `yard_orm.png` |
| Mounting in the game | `systems/camp/yard_models.gd` (`YardModels.machine`) and `systems/camp/machines/` |
| Machines of one planet only | `assets/yard/haul_truck.glb`, `excavator.glb` (Ochre, mounted by `planet/planets/ochre/haul_truck.gd` and `excavator.gd`), `reclaimer.glb` (Anvil, `planet/planets/anvil/reclaimer.gd`). List them in `YardModels.PLANET_PATHS`, so only their planet loads them |
| Look at a place or a street car | `tools/site_tour.gd` (every base of a planet in the real game), `tools/car_view.tscn` (parked cars) |
| Tests | `tests/test_machine_models.gd`, `tests/test_machine_NAME.gd` |

## Build and look

```
python3 tools/yard_build/build.py locker        # writes assets/yard/locker.glb, prints triangles
godot --headless --path . --import              # a NEW file first needs the short .import below
xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --resolution 1280x720 \
  res://tools/machine_view.tscn -- --glb=res://assets/yard/locker.glb --out=screenshots/machines/locker
```

The viewer writes `_front`, `_back`, `_side`, `_game` (the play camera's angle) and `_lods` (near,
Low, Far side by side). `--parts=A,B` picks parts, `--at=Part:x,y,z` moves one, `--off` cuts the power,
`--size=4` fits a bigger machine. In the game's own lineup: `res://tools/yard_lineup.tscn -- --out=PREFIX --shots=lockerq`.

A new GLB needs this `NAME.glb.import` before the first import (Godot fills in the rest):

```
[remap]

importer="scene"
type="PackedScene"

[params]

meshes/generate_lods=false
```

## Rules for a machine

- Metres, +Y up, origin on the ground. **Same size, front side, origin and moving parts as the model
  it replaces**, so it drops in: read the old code first (`systems/camp/yard_art.gd`,
  `machine_art.gd`, `fabricator_model.gd`) and keep the game's colliders, lights, sockets and signs.
- One part per thing that moves or switches; the rest of a machine is ONE part (one draw).
- `build(k)` runs three times. Near: about 3,000 to 9,000 triangles for a whole machine. Low: about a
  quarter. Far: a few hundred, under 700. The kit drops small pieces and bevels by itself
  (`k.min_size`); use `keep=True` for a small piece the silhouette needs, `keep=1` to keep it on Low
  only, `keep=False` for near only, and `if k.far:` for a simpler stand-in.
- Materials are `"kind:rrggbb"`; kinds are the atlas tiles in `kit.TILES`. Use the colours at the top
  of kit.py: cream shells, teal or navy frames, graphite and steel structure, ONE orange accent,
  hazard stripes only where something moves or pinches. Lamps are warm or amber, never cyan or white.
- Realistic, never cartoonish: real proportions, plate thickness you can see, hinges, handles, feet,
  cables that go somewhere. No faces, no logos, nothing that looks like a known product.
- Things start as scrap: where a machine has levels, level 1 is patched together (`rust`, `rusty`,
  `chipped` tiles, mismatched panels, bare `steel`) and the last level is clean (`paint`, `panel`).
- Lamps and screens go on `lamp:` or `pilot:` materials. The game lights them with
  `YardArt.set_powered(node, on)`; they start dark.
- Look at every model in the viewer AND in the running game before calling it done.

## Why some things are the way they are

- The atlas tiles are near white; the vertex colour (linear) paints them. Godot 4.7.2 turns that on
  for a material only when an earlier primitive of the same mesh had colours, so every file carries
  a hidden one-triangle node `MatFlags`. Without it the model imports white.
- Contact shadows and the dirt near the ground are baked into the vertex colours by `Kit.bake`.
- Each Kit starts from the same random seed (`SEED` in the script), so a rebuild gives the same file.
