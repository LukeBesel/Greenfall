# Landing yard · Bot Bay

Source geometry for the submitted model. All coordinates in metres, +Y up, +Z faces outward. Pivot at (0,0,0) for all four payloads. Use them in place and give the existing BotBay transform full ownership of placement. These source meshes have no rig or script dependencies. The GLB adds the three optional collision boxes described below. Geometry is original for Greenfall. The sign recreates the existing MachineArt two-sided bot pictogram on its existing mounting.

## Meshes

| Source | Tris | Draw |
|---|---:|---|
| BayShell.npz | 11,886 | Near. One static shell includes frame, hoist, service arm, console, tools, sign, lamp housings and foundations. |
| BayPad.npz | 720 | Near. Steel pressure plate and dim recesses, always present. |
| BayRing.npz | 216 | Near. Only the 18 amber pad indicators switch on. Default hidden. |
| BayFar.npz | 860 | Far, instead of all three. One opaque tintable surface. |
| Active near | 12,822 | Shell + pad + ring combined |

Mount using the existing shell and pad MeshInstances. Preserve their current power callback and audio hooks, especially the pad's four-second pulse. If replacing meshes directly, remove the kit_state metadata so YardArt._finish cannot reassign kit surfaces over the PBR materials. Keep the actual Light3D nodes under their respective meshes with yard_light metadata. BayRing is a good candidate for a plain MeshInstance3D under BayPad with yard_shaft=true so the existing recursive YardArt.set_powered drives visibility independently of all other geometry. Do not hide BayPad while the build light is off. On Low, existing lamp budget rules still apply. The shell always has power once built. Keep the existing one-time purchase from BenchTiers.tier() >= 2 at home or BotBay.built(key) elsewhere. There are no separately modelled upgrade tiers, no animated arms and no operational shutters in this scene. Its fitted work arm, hanging hoist and powered reel are stowed clear of the rollout. Robot jobs and upgrades remain in the solo screen.

## Mount points from systems/camp/{yard_art,bot_bay}.gd

- Footprint x [-1.6,1.6], z [-1.4,1.2] (near rear reaches -1.356) (the current apron is centred at −0.1 along Z). Ground remains y=0, +Z out of the mouth.
- Preserve BayBack (3.0,2.6,.5) at (0,1.3,-.95) and the two BaySide (.4,2.6,1.9) at (±1.3,1.3,-.2). All of them can stay where they are. No solid geometry should be generated from the GLB. The open centre is intentional.
- Build point (0,.25,.5), E anchor (0,0,2), reach 2.6, first robot fanning sides (±.6,0,.8), and visual pressure pad centred at (0,0,0). Keep all these sockets exactly where they are.
- Keep shell light pools at (0,2.1,-.3), (0,1.9,.9) and the independent build-only light at (0,1.4,.1), as in the current bay.
- Sign centre (0,3.01,.5) with radius .25, facing both ±Z. no additional sign required. Keep its position when moving the Assembly timer clear.
- Only the visible side plate faces are paint:d9d2c4@bayid, six vertices per side before remapping. Each plate is .620 wide × .150 tall, centres (±1.470,1.156,-.250). Outward normal ±X. Readable texture with top (+Y) and right (−Z on +X plate, +Z on −X plate). UV U = .5 − sign(x)·(z+.25)/.620, V_down = .5 − (y−1.156)/.150. Keep most of the ink graphite on the cream white. The game uses shell white, graphite, one orange leading shutter band, faded boot marks in safety ochre, warm white work lights and amber indicators. Use light service wear only, no large rust sheets. Wet or gritty deposits are strongest at the concrete sill and access plates.

## Rollout

The turntable now sits above the existing raised quay. Its base reaches 87 mm. The wheel tracks and collets reach 105.2 mm. The first design sat below the paving. The powered indicators now show above it. Keep the three existing light sockets. The kit selects a subset on Low.

The order timer at its old height intersects the badge in the live view. The tested local position (0, 3.5, 0.5) resolves the overlap. The sign is part of the mesh. See [the art log](../../../../ART_LOG.md) for unmodified and proposed camera checks, including the wheel centres.

## Clearance

I tested the new fittings with a combined envelope of 2,568 land robot poses and 15 Skimmer tilt samples per finish. The swept side clearance above the running surface is at least 37 mm over 128 angular intervals from −36.87° to +36.87°. The hulls on the two flanks and across the rear of the exported parts library are optional proxies. Keep the live site’s three colliders for gameplay. The early compare.jpg shows the previous deck height. The game-camera views in the art log show the finished fit.

## Low study

See the [editable Low study](low/README.md) for geometry, placement and comparison renders. These sources are separate from the approved game model.
