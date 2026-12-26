# Workbench detail study · 46

[Verdance chase camera](../../../production/bench46lo_game.jpg) · [Repair details](../../../production/bench46lo_parts.jpg)

Left is the approved model, right the Low study. The first row shows the damaged bench, the second the repaired one. The same 62° camera and 7.25 m chase arm frame both, enlarged 1.8×. The separate close views show the damaged and restored Low tool boards.

Use the existing yard maps and the part IDs in these files. The IDs are deliberately sparse, so keep them intact when baking the surface markings. The cupboard badge, work mat, pegboard and scope use the same atlas regions as the original. Both jaws, four open spanners, lamp joints, spoke wheel and reel retain their silhouettes.

| Mesh | Triangles |
|---|---:|
| BodyLow | 1,316 |
| UpperLow | 890 |
| DrawerLow | 110 |
| LanternLow | 134 |
| ScrapsLow | 192 |

Make a second worn material bake of the first four pieces using the same geometry. Insert Worn before Low in those names. ScrapsLow appears only while broken. Use **2,642** triangles in place of 9,778 broken and **2,450** in place of 9,134 repaired. Leave the original far geometry and collision alone.

Keep the existing moving nodes and lamp sockets. The private Godot test switched meshes during repair, including the lantern flicker. The drawer returned to (−0.65, 0.54, 0), the board to identity. The existing game state selector still needs to choose Low whenever it updates wear or power. The independent motion sweep found the oil tin touches its seat less than 1 mm early at the end of the repair, as on Near.
