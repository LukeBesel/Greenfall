# Art log

**Next step** — Check lead decisions on the ten pending pieces. Fix any requested changes first, then finish the updated tyre_01 import and renders. Hold new assets until a review slot opens.

## Production art

**Atlas layout** — Keep [color](../assets/litter/litter_color.png), [normal](../assets/litter/litter_normal.png) and [ORM](../assets/litter/litter_orm.png) beside all GLBs. One shared 2048² set with six-pixel edge padding per tile. Slots run left to right from the top in four columns and eight rows. ORM uses red for occlusion, green for roughness and blue for metal. External image URI notices in the validator are expected.

Original, unbranded meshes in metres with Y up and one surface each. Use the same [ORM material](../assets/litter/litter.tres) as material_override on each litter MultiMeshInstance3D. The two-sided material keeps torn edges visible. Godot 4.7.2 loaded all ten with that single resource in an isolated test. [Shared material at play distance](bakeoff/codex/production/shared_10.png) · [Close comparison](bakeoff/codex/production/shared_detail.png). All ten GLBs passed Khronos validation with zero errors or warnings. Game frames use the camera below on a neutral floor. Detail views use a narrower lens.

| Asset | Path | Triangles | Textures | Render | Known issues | Status |
|---|---|---:|---|---|---|---|
| Crushed can · citrus | [can_01.glb](../assets/litter/can_01.glb) | 796 | 2K · slot 1 | [Game](bakeoff/codex/production/can_01_game.png) · [Detail](bakeoff/codex/production/can_01_detail.png) | Small at distance | READY FOR REVIEW |
| Crushed can · compressed green | [can_02.glb](../assets/litter/can_02.glb) | 796 | 2K · slot 2 | [Game](bakeoff/codex/production/can_02_game.png) · [Detail](bakeoff/codex/production/can_02_detail.png) | Small at distance | READY FOR REVIEW |
| Crushed can · fallen blue | [can_03.glb](../assets/litter/can_03.glb) | 796 | 2K · slot 3 | [Game](bakeoff/codex/production/can_03_game.png) · [Detail](bakeoff/codex/production/can_03_detail.png) | Small at distance | READY FOR REVIEW |
| Plastic bottle · blue cap | [bottle_01.glb](../assets/litter/bottle_01.glb) | 796 | 2K · slot 4 | [Game](bakeoff/codex/production/bottle_01_game.png) · [Detail](bakeoff/codex/production/bottle_01_detail.png) | Use street height for prone pose | READY FOR REVIEW |
| Plastic bottle · folded neck | [bottle_02.glb](../assets/litter/bottle_02.glb) | 796 | 2K · slot 5 | [Game](bakeoff/codex/production/bottle_02_game.png) · [Detail](bakeoff/codex/production/bottle_02_detail.png) · [Scale](bakeoff/codex/production/scale_5.png) | Use street height for prone pose | READY FOR REVIEW |
| Plastic bottle · amber cap | [bottle_03.glb](../assets/litter/bottle_03.glb) | 796 | 2K · slot 6 | [Game](bakeoff/codex/production/bottle_03_game.png) · [Detail](bakeoff/codex/production/bottle_03_detail.png) | Small at distance | READY FOR REVIEW |
| Torn bag · can | [bag_01.glb](../assets/litter/bag_01.glb) | 783 | 2K · slot 7 | [Game](bakeoff/codex/production/bag_01_game.png) · [Detail](bakeoff/codex/production/bag_01_detail.png) | Thin film uses two-sided shading | READY FOR REVIEW |
| Torn bag · bottle | [bag_02.glb](../assets/litter/bag_02.glb) | 773 | 2K · slot 8 | [Game](bakeoff/codex/production/bag_02_game.png) · [Detail](bakeoff/codex/production/bag_02_detail.png) | Thin film uses two-sided shading | READY FOR REVIEW |
| Torn bag · cup | [bag_03.glb](../assets/litter/bag_03.glb) | 783 | 2K · slot 9 | [Game](bakeoff/codex/production/bag_03_game.png) · [Detail](bakeoff/codex/production/bag_03_detail.png) | Thin film uses two-sided shading | READY FOR REVIEW |
| Cracked tyre · split sidewall | [tyre_01.glb](../assets/litter/tyre_01.glb) | 768 | 2K · slot 10 | [Game](bakeoff/codex/production/tyre_01_game.png) · [Detail](bakeoff/codex/production/tyre_01_detail.png) · [Scale](bakeoff/codex/production/scale_10.png) | Check on terrain | READY FOR REVIEW |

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
