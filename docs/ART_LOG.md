# Art log

**Next step** — Inspect the six existing Juno designs with the shell scuff pass and submit the material for review.

## Production art

Use the existing in-game characters. The comparison GLBs below are archived and should never be wired into play. The captures use live character classes in an isolated Godot test with the camera settings below. The lead still needs to bind the resources and check the complete Locker and expression cycles in play.

| Asset | Path | Triangles | Textures | Render | Known issues | Status |
|---|---|---:|---|---|---|---|
| Lumi · six live looks | [Enamel](../assets/characters/lumi/enamel.tres) | unchanged | Existing paint shader | [Game](bakeoff/codex/production/lumi_game.png) · [Six looks](bakeoff/codex/production/lumi_detail.png) | Lead hookup pending | READY FOR REVIEW |

### Integration

- Lumi — In PatchModel, copy only the 11 shader_parameter entries authored in enamel.tres onto the existing _mats["paint"] at creation. Retain the live shader instance, wear amount, mask, custom paint, eye materials, hat sockets and all transforms. Game view shows Aurora from behind.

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
