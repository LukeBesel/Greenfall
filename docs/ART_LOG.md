# Art log

**Next step** — Inspect the soaked sheets in slot 17 on the street shader, especially the lower folds. Then check the open carton in slot 18.

## Production art

The lead approved slots 1–10 in `1f6c7e50f`. The shared material fix below follows that review. The geometry and LODs of those ten pieces are unchanged.

[Blender material study](bakeoff/codex/production/litter_studio.png) · [In game by day](bakeoff/codex/production/verdance_day.png) · [At night](bakeoff/codex/production/verdance_night.png) · [Closer view](bakeoff/codex/production/verdance_near.png)

**Handoff** — Use the **Mesh** links for Godot 4.7.2 MultiMesh. These are ArrayMeshes with six reduced levels, matching shadow meshes and one [shared material](../assets/litter/litter.tres). The GLBs are the source meshes for interchange. All listed litter GLBs passed Khronos validation with zero errors or warnings. Use one version of each piece. If loading a GLB directly, assign the shared material.

**Atlas** — Keep [color](../assets/litter/litter_color.png), [normal](../assets/litter/litter_normal.png) and [ORM](../assets/litter/litter_orm.png) beside the GLBs. The three 2048² maps share four columns and eight rows, filled left to right from the top. Each 512 × 256 slot has six pixels of edge padding on every side. ORM packs occlusion in red, roughness in green and metalness in blue. All litter pieces use one mesh, one surface, metres, Y up and a ground pivot. These are scoopable visuals. They have no static colliders.

**Material check** — The field's `JunkLooks.piece_material` reads the individual texture slots of StandardMaterial3D. The shared material points all three slots at the same ORM texture. A direct ORMMaterial3D lost all three channels when the game wrapped it. With the revised material, the normal, color and packed maps passed through on both distance bands at all four quality settings.

| Asset | Path | Triangles | Textures | Render | Known issues | Status |
|---|---|---:|---|---|---|---|
| Crushed can · citrus | [can_01.glb](../assets/litter/can_01.glb) · [Mesh](../assets/litter/can_01.res) | 796 | 2K · slot 1 | [Game](bakeoff/codex/production/can_01_game.png) · [Detail](bakeoff/codex/production/can_01_detail.png) | Small at distance | APPROVED |
| Crushed can · compressed green | [can_02.glb](../assets/litter/can_02.glb) · [Mesh](../assets/litter/can_02.res) | 796 | 2K · slot 2 | [Game](bakeoff/codex/production/can_02_game.png) · [Detail](bakeoff/codex/production/can_02_detail.png) | Small at distance | APPROVED |
| Crushed can · fallen blue | [can_03.glb](../assets/litter/can_03.glb) · [Mesh](../assets/litter/can_03.res) | 796 | 2K · slot 3 | [Game](bakeoff/codex/production/can_03_game.png) · [Detail](bakeoff/codex/production/can_03_detail.png) | Small at distance | APPROVED |
| Plastic bottle · blue cap | [bottle_01.glb](../assets/litter/bottle_01.glb) · [Mesh](../assets/litter/bottle_01.res) | 796 | 2K · slot 4 | [Game](bakeoff/codex/production/bottle_01_game.png) · [Detail](bakeoff/codex/production/bottle_01_detail.png) | See side pose below | APPROVED |
| Plastic bottle · folded neck | [bottle_02.glb](../assets/litter/bottle_02.glb) · [Mesh](../assets/litter/bottle_02.res) | 796 | 2K · slot 5 | [Game](bakeoff/codex/production/bottle_02_game.png) · [Detail](bakeoff/codex/production/bottle_02_detail.png) · [Scale](bakeoff/codex/production/scale_5.png) | See side pose below | APPROVED |
| Plastic bottle · amber cap | [bottle_03.glb](../assets/litter/bottle_03.glb) · [Mesh](../assets/litter/bottle_03.res) | 796 | 2K · slot 6 | [Game](bakeoff/codex/production/bottle_03_game.png) · [Detail](bakeoff/codex/production/bottle_03_detail.png) | Small at distance | APPROVED |
| Torn bag · can | [bag_01.glb](../assets/litter/bag_01.glb) · [Mesh](../assets/litter/bag_01.res) | 783 | 2K · slot 7 | [Game](bakeoff/codex/production/bag_01_game.png) · [Detail](bakeoff/codex/production/bag_01_detail.png) | Check tear from behind | APPROVED |
| Torn bag · bottle | [bag_02.glb](../assets/litter/bag_02.glb) · [Mesh](../assets/litter/bag_02.res) | 773 | 2K · slot 8 | [Game](bakeoff/codex/production/bag_02_game.png) · [Detail](bakeoff/codex/production/bag_02_detail.png) | Check tear from behind | APPROVED |
| Torn bag · cup | [bag_03.glb](../assets/litter/bag_03.glb) · [Mesh](../assets/litter/bag_03.res) | 783 | 2K · slot 9 | [Game](bakeoff/codex/production/bag_03_game.png) · [Detail](bakeoff/codex/production/bag_03_detail.png) | Check tear from behind | APPROVED |
| Cracked tyre · split sidewall | [tyre_01.glb](../assets/litter/tyre_01.glb) · [Mesh](../assets/litter/tyre_01.res) | 788 | 2K · slot 10 | [Game](bakeoff/codex/production/tyre_01_game.png) · [Detail](bakeoff/codex/production/tyre_01_detail.png) · [Scale](bakeoff/codex/production/scale_10.png) | Check tilt on steep slopes | APPROVED |

## Litter · slots 11 onward

Each Game view uses the Verdance camera at 7.25 m, −0.27 rad and 62° vertical FOV, with the High near mesh and field material on a test plane. Detail views show the source mesh with the shared material. I also inspected the Low near mesh, the reverse side and a Low far view at 30 m. The staging floor uses the project’s existing Worn Asphalt from Poly Haven (CC0). It is absent from the models.

| Asset | Path | Triangles | Textures | Render | Known issues | Status |
|---|---|---:|---|---|---|---|
| Cracked tyre · peeled tread | [tyre_02.glb](../assets/litter/tyre_02.glb) · [Mesh](../assets/litter/tyre_02.res) | 796 | 2K · slot 11 | [Game](bakeoff/codex/production/tyre_02_game.jpg) · [Detail](bakeoff/codex/production/tyre_02_detail.jpg) | Wire ends are only on the full mesh | READY FOR REVIEW |
| Cracked tyre · ruptured casing | [tyre_03.glb](../assets/litter/tyre_03.glb) · [Mesh](../assets/litter/tyre_03.res) | 792 | 2K · slot 12 | [Game](bakeoff/codex/production/tyre_03_game.jpg) · [Detail](bakeoff/codex/production/tyre_03_detail.jpg) | Split reads best facing the player | READY FOR REVIEW |
| Rusted barrel · dented teal | [barrel_01.glb](../assets/litter/barrel_01.glb) · [Mesh](../assets/litter/barrel_01.res) | 796 | 2K · slot 13 | [Game](bakeoff/codex/production/barrel_01_game.jpg) · [Detail](bakeoff/codex/production/barrel_01_detail.jpg) | Lid hardware flattens in the far band | READY FOR REVIEW |
| Rusted barrel · ruptured red | [barrel_02.glb](../assets/litter/barrel_02.glb) · [Mesh](../assets/litter/barrel_02.res) | 800 | 2K · slot 14 | [Game](bakeoff/codex/production/barrel_02_game.jpg) · [Detail](bakeoff/codex/production/barrel_02_detail.jpg) | Model rests on its side. Avoid extra tilt | READY FOR REVIEW |
| Rusted barrel · oil-stained ochre | [barrel_03.glb](../assets/litter/barrel_03.glb) · [Mesh](../assets/litter/barrel_03.res) | 796 | 2K · slot 15 | [Game](bakeoff/codex/production/barrel_03_game.jpg) · [Detail](bakeoff/codex/production/barrel_03_detail.jpg) · [Scale](bakeoff/codex/production/scale_15.jpg) · [Group](bakeoff/codex/production/scale_15_detail.jpg) | Crushed to 0.62 m tall | READY FOR REVIEW |
| Wet cardboard · collapsed parcel | [cardboard_01.glb](../assets/litter/cardboard_01.glb) · [Mesh](../assets/litter/cardboard_01.res) | 736 | 2K · slot 16 | [Game](bakeoff/codex/production/cardboard_01_game.jpg) · [Detail](bakeoff/codex/production/cardboard_01_detail.jpg) | Loose tape is visible only up close | READY FOR REVIEW |

## Verdance field check · first ten

The tyre is on the left of the open patch in front of Lumi. Three bags sit behind the cans and bottles. The green and blue-cap bottles lie on their sides. Everything beyond these pieces comes from the game.

I inspected all ten in Godot 4.7.2 in fresh single-hub Verdance sessions by day and night. The Low preset used a 90 m far plane. The game camera measured 7.25 m, −0.27 rad pitch and 62° vertical FOV. The closer view used 5.9 m and −0.55 rad. The tiny cans and the dark bags have less contrast at night. A temporary harness hid overlapping pieces and placed these with `SphereJunkView` and the existing field shader. Production spawning, actual pickup and frame time on target hardware still need integration testing.

**Placement** — Preserve the street height. This crossing stands about 26 mm above raw terrain. A flat can may disappear if placed on terrain alone. The field shader lowers the pieces another 12 mm, so the test started them 38 mm above terrain. Count that compensation once. The blue can and the tyre already lie flat.

Optional bottle poses below are local rotations in Godot quaternion order. Normalize each, then add heading around the surface normal. Offsets are measured from the visible surface along its normal, before any shader correction, at unit scale. I checked the contact height against all seven levels. The largest difference was 0.72 mm.

| Bottle | Local rotation (x, y, z, w) | Raise pivot |
|---|---|---:|
| Blue cap | (0.001473, -0.001473, 0.668504, 0.743706) | 26.10 mm |
| Folded neck | (0.083842, 0.083842, -0.678568, 0.724905) | 38.37 mm |
| Amber cap | (-0.111756, -0.111756, -0.737892, 0.656153) | 37.87 mm |

## Materials and scale

[Shared material at play distance](bakeoff/codex/production/shared_10.png) · [Close comparison](bakeoff/codex/production/shared_detail.png) · [First five](bakeoff/codex/production/scale_5.png) · [All ten](bakeoff/codex/production/scale_10.png)

I inspected the individual Game views and the scale sheets on a neutral floor at 8.6 m, −0.34 rad and 70° FOV. The Detail views use a narrower lens. The supplemental Blender 5.3.1 Cycles render shows the same ten GLBs without mesh smoothing modifiers. Its wet floor and lights are staging only.

The atlas uses mesh-baked occlusion, broken paint on the can folds, scuffed plastic with torn labels, dirt at bag contact points and worn tread. The PET is opaque to preserve batching. The shared material is two-sided for thin bag film and paper. The stock field shader uses its own culling. Original procedural geometry and PBR maps for Greenfall. No external source art or real product marks.

Color and ORM use high-quality GPU compression. The normal uses two-channel compression. Each has 11 mip levels beyond the base. Godot 4.7.2 Compatibility reported 16 MiB for the three imported maps on the desktop test renderer, down from 48 MiB.

## Distance checks · first ten

[Low at 7.25 m](bakeoff/codex/production/low_10.png) · [Low detail](bakeoff/codex/production/low_detail.png) · [Far at 30 m](bakeoff/codex/production/far_10.png) · [Far detail](bakeoff/codex/production/far_detail.png)

Feed the full ArrayMesh to both `AssetLib.lite` and `JunkLod.far_mesh`. Its full surface matches the imported GLB including UVs, normals and tangents. Godot's automatic GLB reductions can drop the ties or collapse the tyre. The hand-built reductions preserve the open centre of the tyre and the knots. The two lowest levels omit the protruding rubbish. Cans are only a few pixels across at 30 m.

| Quality | Near triangles per piece | Far triangles per piece |
|---|---:|---:|
| Low | 300–320 | 70–80 |
| Medium | 468–500 | 110–120 |
| High | 468–500 | 160–180 |
| Ultra | 468–500 | 220–240 |

I inspected the distinct reductions on both Compatibility and Forward+ with software rendering. A separate synthetic test loaded 8,400 instances across 42 cells through the game's sphere field and MultiMesh buffers at each quality setting. It moved the camera through the distance bands, shrank 271 pieces, hid 1,200 and streamed the cells out and back. Each pass retained the expected 7,200 pieces. All 2,760 sampled transforms matched, with zero buffer or texture binding failures. This checks placement and counts. It does not measure frame rate.

## Closed character tests

Keep both existing in-game rigs unchanged per the updated brief. No action for integration. Isolated Godot material studies on the live classes are archived here only. The comparison GLBs below are also retired.

- Lumi — [Enamel preset](bakeoff/codex/production/enamel.tres) · [Six looks](bakeoff/codex/production/lumi_detail.png) · [Rear gameplay view](bakeoff/codex/production/lumi_game.png)
- Juno — [Scuff overlay](bakeoff/codex/production/scuffs.tres) · [Six designs and selected hats](bakeoff/codex/production/juno_detail.png) · [Game](bakeoff/codex/production/juno_game.png)

## Archived face-off

| Asset | Path | Triangles | Textures | Render | Known issues | Status |
|---|---|---:|---|---|---|---|
| Lumi · LM-1 Aurora | [GLB](bakeoff/codex/lumi.glb) | 32,240 | 1024² enamel color, normal and packed ORM | [Hero](bakeoff/codex/lumi_hero.png) · [Front](bakeoff/codex/lumi_front.png) · [Side](bakeoff/codex/lumi_side.png) · [Back](bakeoff/codex/lumi_back.png) · [Game](bakeoff/codex/lumi_game.png) | Check claw travel with tools and antenna clearance with hats during integration. | ARCHIVED |
| Juno · Pearl | [GLB](bakeoff/codex/juno.glb) | 18,084 | 1024² enamel color, normal and packed ORM | [Hero](bakeoff/codex/juno_hero.png) · [Front](bakeoff/codex/juno_front.png) · [Side](bakeoff/codex/juno_side.png) · [Back](bakeoff/codex/juno_back.png) · [Game](bakeoff/codex/juno_game.png) | The ring is subpixel in places at gameplay distance. Confirm visibility during motion and on Low. | ARCHIVED |

## Import and review

- Original procedural geometry and textures made for Greenfall using the project’s Aurora turnaround and pearl Juno references. No external models, fonts or texture packs. The enamel uses packed occlusion, roughness and metallic channels. Smaller components use material factors.
- Blender 4.3.2 models, Blender 5.3.1 Cycles studio views. Both GLBs passed Khronos glTF Validator with zero errors and warnings. Godot 4.7.2 loaded the named rigid parts. There are no animation clips. Use the shoulder, forearm and individual claw pivots for motion.
- Metres, Y up, facing −Z. Lumi’s root is on the ground. Top of antenna at 1.305 m. Juno’s origin is at the centre of the 0.339 m wide housing. Its light ring is a separate child under the lift projector.
- Game views are isolated 1920 × 1080 Godot Compatibility captures. The camera sits 8.6 m from Lumi’s centre at 0.34 rad downward pitch with a 70° vertical FOV. Juno turns toward the player at 1.6 m above ground, offset 0.73 m to the right. The lead owns in-world lighting, animation and integration.
