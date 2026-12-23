# Harbour signal tower

WREN’s mast grows from one receiver into a relay. Level 1 has a sheltered pressure gauge, an external battery, terminal leads, a horn and a parabolic dish. Level 2 adds a second dish, a maintenance platform and a panel facing the quay. Level 3 gets a split antenna loop and three whips. At full signal, the beacon sits on a taller radome above two solar collectors. The feet, latches, ladder and exposed clamps show the most wear.

## Choose one mast

[Signal](../../../../../assets/yard/signal.glb) uses metres, +Y up and +Z toward the cabinet. The four levels have separate full, Low and far options. Mount exactly one at identity under the live tower. All share the yard’s 2,048 × 2,048 colour, normal and ORM textures. Keep vertex colours linear. The `Lamp` and `Pilot` surfaces are static warm lenses. Only the separate live beacon pulses.

| Signal | Full | Low | Far | Beacon centre in m |
|---|---|---|---|---|
| 25% | Signal1 · 5,962 | Signal1Low · 1,442 | Signal1Far · 352 | 3.565 |
| 50% | Signal2 · 8,118 | Signal2Low · 1,966 | Signal2Far · 532 | 4.765 |
| 75% | Signal3 · 8,958 | Signal3Low · 2,196 | Signal3Far · 530 | 5.965 |
| 100% | Signal4 · 10,146 | Signal4Low · 2,488 | Signal4Far · 570 | 7.365 |

Numbers count mast triangles. The optional signs add 268 or 28. The file stores 43,600 triangles including the 44-triangle collision proxy. The live tower already owns its collision. Keep its single cylinder centred at (0, 1.2, 0), radius 0.55 m and height 2.4 m. Omit the imported proxy there. The prompt range remains 2.2 m. At level 0, keep the tower hidden and collision disabled.

## Mounts and signs

Retain `SignalTower._model`, the `Mast` transform and the pulsing tip. Replace only the old mast geometry. Keep the beacon directly above the origin. The game uses a rounded lamp 0.14 m across through level 3 and 0.20 m at level 4. The optional quality-controlled local light sits 0.30 m below the head and 0.40 m forward.

The live round sign currently shares the procedural mast draw. For the original close treatment, call `MachineArt.put_sign` in a separate kit for `signal_tower` at (0, 1.39, 0.56), zero rotation, two sided. Give the kit 0.12 wear and the same switched-on state. Keep the sign visibility and size from the data. Never leave the original mast geometry underneath.

The live sign alone uses 1,888 triangles. For the stock 42 cm sign there are two lighter alternatives at its local pivot. `SignalMarkLow` has two faces, an enamel rim and a signal graphic cut into the face topology. `SignalMarkFar` is the distant plate silhouette. Use only one sign at a time. Omit all when hidden. If the sign design or size changes, use the live sign or rebuild both substitutes.

## Editable sources

Entries in [mounts.json](mounts.json) give each source stem, height and yaw in radians. Assemble near parts in the listed order, rotating around +Y before applying height. The Low and far files are already assembled. The sign sources are local to the sign centre. See the [array format](../README.md). All geometry and textures are original. The sign follows the game’s own signal mark.

I tested all four levels with the original socket clearances and the lighter signs against their actual brackets. Each lighter assembly forms one connected structure with a single contact at each sign and beacon mount. The largest far mesh omits the battery, wiring and extra cross rods. Switch to it only at distances where cabinet details no longer read.
