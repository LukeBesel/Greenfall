# Art log

**Next step** — Check the lead’s decisions on the ten queued pieces. Fix any requested changes first. When a review slot opens, build cracked tyre 02 in atlas slot 11.

## Production art

**Atlas layout** — Keep [color](../assets/litter/litter_color.png), [normal](../assets/litter/litter_normal.png) and [ORM](../assets/litter/litter_orm.png) beside all GLBs. One shared 2048² set with six-pixel edge padding per tile. Slots run left to right from the top in four columns and eight rows. ORM uses red for occlusion, green for roughness and blue for metal. External image URI notices in the validator are expected.

Original, unbranded meshes in metres with Y up and one surface each. Load the linked **Mesh** resources for MultiMesh. Each is a Godot 4.7.2 ArrayMesh with the same [ORM material](../assets/litter/litter.tres) already assigned. If using a source GLB directly, assign that material as the MultiMeshInstance3D override. The two-sided material keeps torn edges visible. Godot 4.7.2 loaded all ten with that single resource in an isolated test. [Shared material at play distance](bakeoff/codex/production/shared_10.png) · [Close comparison](bakeoff/codex/production/shared_detail.png). All ten GLBs passed Khronos validation with zero errors or warnings. Game frames use the camera below on a neutral floor. Detail views use a narrower lens.

| Asset | Path | Triangles | Textures | Render | Known issues | Status |
|---|---|---:|---|---|---|---|
| Crushed can · citrus | [can_01.glb](../assets/litter/can_01.glb) · [Mesh](../assets/litter/can_01.res) | 796 | 2K · slot 1 | [Game](bakeoff/codex/production/can_01_game.png) · [Detail](bakeoff/codex/production/can_01_detail.png) | Small at distance | READY FOR REVIEW |
| Crushed can · compressed green | [can_02.glb](../assets/litter/can_02.glb) · [Mesh](../assets/litter/can_02.res) | 796 | 2K · slot 2 | [Game](bakeoff/codex/production/can_02_game.png) · [Detail](bakeoff/codex/production/can_02_detail.png) | Small at distance | READY FOR REVIEW |
| Crushed can · fallen blue | [can_03.glb](../assets/litter/can_03.glb) · [Mesh](../assets/litter/can_03.res) | 796 | 2K · slot 3 | [Game](bakeoff/codex/production/can_03_game.png) · [Detail](bakeoff/codex/production/can_03_detail.png) | Small at distance | READY FOR REVIEW |
| Plastic bottle · blue cap | [bottle_01.glb](../assets/litter/bottle_01.glb) · [Mesh](../assets/litter/bottle_01.res) | 796 | 2K · slot 4 | [Game](bakeoff/codex/production/bottle_01_game.png) · [Detail](bakeoff/codex/production/bottle_01_detail.png) | Use street height for prone pose | READY FOR REVIEW |
| Plastic bottle · folded neck | [bottle_02.glb](../assets/litter/bottle_02.glb) · [Mesh](../assets/litter/bottle_02.res) | 796 | 2K · slot 5 | [Game](bakeoff/codex/production/bottle_02_game.png) · [Detail](bakeoff/codex/production/bottle_02_detail.png) · [Scale](bakeoff/codex/production/scale_5.png) | Use street height for prone pose | READY FOR REVIEW |
| Plastic bottle · amber cap | [bottle_03.glb](../assets/litter/bottle_03.glb) · [Mesh](../assets/litter/bottle_03.res) | 796 | 2K · slot 6 | [Game](bakeoff/codex/production/bottle_03_game.png) · [Detail](bakeoff/codex/production/bottle_03_detail.png) | Small at distance | READY FOR REVIEW |
| Torn bag · can | [bag_01.glb](../assets/litter/bag_01.glb) · [Mesh](../assets/litter/bag_01.res) | 783 | 2K · slot 7 | [Game](bakeoff/codex/production/bag_01_game.png) · [Detail](bakeoff/codex/production/bag_01_detail.png) | Thin film uses two-sided shading | READY FOR REVIEW |
| Torn bag · bottle | [bag_02.glb](../assets/litter/bag_02.glb) · [Mesh](../assets/litter/bag_02.res) | 773 | 2K · slot 8 | [Game](bakeoff/codex/production/bag_02_game.png) · [Detail](bakeoff/codex/production/bag_02_detail.png) | Thin film uses two-sided shading | READY FOR REVIEW |
| Torn bag · cup | [bag_03.glb](../assets/litter/bag_03.glb) · [Mesh](../assets/litter/bag_03.res) | 783 | 2K · slot 9 | [Game](bakeoff/codex/production/bag_03_game.png) · [Detail](bakeoff/codex/production/bag_03_detail.png) | Thin film uses two-sided shading | READY FOR REVIEW |
| Cracked tyre · split sidewall | [tyre_01.glb](../assets/litter/tyre_01.glb) · [Mesh](../assets/litter/tyre_01.res) | 788 | 2K · slot 10 | [Game](bakeoff/codex/production/tyre_01_game.png) · [Detail](bakeoff/codex/production/tyre_01_detail.png) · [Scale](bakeoff/codex/production/scale_10.png) | Check tilt on steep slopes | READY FOR REVIEW |

## Verdance field check · first ten

[Default camera](bakeoff/codex/production/verdance_day.png) · [Night](bakeoff/codex/production/verdance_night.png) · [Closer view](bakeoff/codex/production/verdance_near.png)

The ten pieces in the open patch of asphalt in front of Lumi use the shared material. The tyre is on the left. The three bags sit behind the cans and bottles. Two bottles are on their sides. Distant litter and the surrounding city come from the game.

I inspected each model in Godot 4.7.2 and in fresh single-hub Verdance sessions by day and night on Low, with a 130 m far plane. The game camera measured 7.25 m, −0.27 rad pitch and 62° vertical FOV. On Low at night, contact shadows soften and the dark bags rely on the creases and tears for contrast. The closer view used 5.9 m and −0.55 rad. A temporary harness hid overlapping pieces and placed the new meshes as MultiMesh instances for these captures. Production spawning, collection and performance at full density still need integration testing.

- Keep the fitted street offset when spawning these pieces. This crossing sits about 3 cm above the terrain. Fitting to raw terrain alone can bury most of a flat can. Use the rotated mesh bounds for sideways bottles. The blue can and tyre already lie flat.
- Each tracked Godot import enables generated LODs and a shadow mesh. The inspected imports produced four to six simpler levels per can, seven per bottle, two per bag and three for the tyre. Bag film, torn edges and paper are thin, two-sided surfaces. Treat these scoopable pieces as visual meshes.
- Original procedural geometry and PBR maps for Greenfall. No external source art or real product marks in this set.

### Import check

The color and ORM maps use high-quality GPU compression. The normal map uses two-channel compression. All three retain 11 mip levels beyond the base. Godot 4.7.2 Compatibility reported 16 MiB for the set on the desktop test renderer, down from 48 MiB. The source PNGs are unchanged. The neutral-floor renders and the Verdance captures above use the revised import settings. The street views show the Low near meshes.

On the GLBs, the automatic reductions selected by `AssetLib.lite` and `JunkLod.far_mesh` can drop the bag ties, collapse the tyre or lift parts of a bag above the ground. The linked Mesh resources have hand-built reductions instead. The full-detail surface matches the imported GLB including UVs, normals and tangents. Each has six reduced index buffers, with corresponding shadow levels. Load one version of a piece. Keep the source GLB for interchange.

### Distance checks

[Low at 7.25 m](bakeoff/codex/production/low_10.png) · [Low detail](bakeoff/codex/production/low_detail.png) · [Far at 30 m](bakeoff/codex/production/far_10.png) · [Far detail](bakeoff/codex/production/far_detail.png)

I checked each piece at every distinct reduction in Godot. With the .res meshes supplied to the existing selectors in a temporary test, Low near uses 300–320 triangles per piece. Medium, High and Ultra near use 468–500. Far uses 70–80, 110–120, 160–180 and 220–240 respectively. The tyre keeps an open centre and each bag keeps its knot. At the lowest two levels, the bags omit the protruding rubbish. The cans are only a few pixels across at 30 m.

For integration, use the same full ArrayMesh as the input for both distance bands. The measured counts assume the current budgets in `AssetLib.lite` and `JunkLod.far_mesh`. An import of the source GLB alone generates different reductions. The field tests used temporary placement only.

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
