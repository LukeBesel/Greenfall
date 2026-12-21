# Robots for the later planets (8 Dec 2026)

Lucas, 8 Dec: the game goes past Verdance. The next planet opens at about 25% clean, robots keep cleaning
the planets you leave, each planet has its own currency, and each planet greens as it is cleaned. This note
is the robot side of that. Progression, unlock thresholds, currencies and the away-work numbers belong to
the "Unlock next planet" work; this file owns the robot types, their looks and how they move.

## One robot per planet, made for that planet's mess

Verdance keeps its crew (Scoopie, Haul Bug, Skimmer, the rest). Every later planet adds one robot that
only its own workbench builds, because it is built for that ground. It does the planet's main cleaning
job; the Haul Bug still carries bales everywhere.

| Planet | Mess | Robot | Role | How it reads at a glance |
|---|---|---|---|---|
| Rime, ice moon | Trash frozen into the frost | **Frost Plow** | clean | Low and wide on two rubber tracks. A warm blade at the front lowers and glows dull orange while it works. It is slow and steady. |
| Ochre, desert pit | Trash buried in dunes | **Sand Sifter** | clean | Four soft balloon tyres and a long mesh drum at the back. The drum turns and sand falls through, so trash is left in the hopper. |
| Tidewell, ocean | Trash on the sea floor in the shallows | **Dredger** | skim | A flat float with a short crane and a clamshell grab. The grab drops, closes and comes back up. It bobs on the swell. |
| Anvil, rust foundry | Heavy scrap too big to bale | **Scrap Cutter** | clean | Heavy tracks and a jointed arm with a round saw. It cuts big scrap down to bale size, sending up a small spray of sparks. |
| Any planet you leave | Nobody left to run the base | **Keeper** | stays | Tall and narrow, with a lamp and a small dish on a mast. It stays at the base pad and sends the base's take home. |

All five follow Lucas's robot sheet of 8 Dec (`/mnt/project-files/style/vibe_robots.png`; the vibe, not the
designs): a chunky round head with a big dark visor and two glowing crescent eyes (`PlanetRobots.face`, one
face for the whole crew), the body painted mostly in the role colour with matching eye glow, weathered paint,
dark mechanics. Role colours: Frost Plow brick red / ember eyes, Sand Sifter slate blue / soft blue eyes,
Dredger sea green / mint eyes, Scrap Cutter amber / amber eyes, Keeper sage / lamp-gold eyes. Each type has four looks by tier, like the Verdance crew (Mk I salvage,
Mk II restored, Mk III modern, Mk IV hover). Bodies are procedural, one script each in `robots/kinds/`
(contract in `robots/kinds/planet_robots.gd`).

## Rules in code

- `data/robots.json` `"planet"` names the one planet whose workbench builds the type. Everywhere else the
  workbench, the Command panel, the Fabricator and the Locker leave it out, unless robots of it are
  already in the fleet. `Fleet.build_block_reason` says "Built on Rime".
- Movement profiles are in `robots/sphere/sphere_robot_kinds.gd`: the heavy tracked machines turn slowly
  and follow the ground, and the Dredger floats.
- Prices are in "cubes". Each planet is its own save, so cubes are already that planet's own money; the
  progression work only renames and restyles it per planet (Verdance Cubes, Ochre Glass, Tidewell Salt,
  Rime Ice, Anvil Ingots). No per-type currency field is needed.
- The Keeper is not a workbench type. Progression posts one at each woken base of a planet the player has
  left: `KeeperPost.place(parent, global_pos, planet_up, facing, look)` (robots/kinds/keeper_post.gd).
  It stands there, looks round the base and every 11 s turns its dish to the sky and sends. The away-work
  numbers stay progression's. When you come back you find it where you left it, lamp on, next to a
  cleaner base.

## Looks loop

```
xvfb-run -a -s "-screen 0 960x540x24" godot --path . --rendering-driver opengl3 --resolution 960x540 \
  res://tools/planet_robot_lineup.tscn -- --types=frost_plow --looks=salvage,restored,modern,hover \
  --out=/abs/prefix [--frames=60 --working --speed=1.2] [--warm] [--no-scale] [--group --spacing=2.1]
```
`--group` with all five types and `--looks=restored --warm` gives the crew side by side.

## Open
- The bodies have no single-mesh far view like the Blender workers (5-7k triangles each, all distances).
- Wear lives in vertex colours; primitive meshes need their own (the Keeper bakes it).
- RobotVisual's generic animate() swings `_arm` fast and pulses every `_glow` material, so bodies with slow
  arms or their own lights keep those out of `_arm` and use their own materials.

This takes about 20 s for stills on software GL. The output proves nothing about a real Mac GPU.
