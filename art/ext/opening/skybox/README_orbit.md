# skybox: the space sky (`space_stars.*`)

| File | What |
|---|---|
| `space_stars.exr` | 4096x2048 equirectangular, half float, DWAA, linear. About 200 000 stars from a magnitude law (many faint, few bright, slightly steepened so the faint crowd stays quiet), nearly white with a small temperature tint, 45 % of them gathered toward one faint, desaturated milky band with soft dust lanes. No nebula colour, no flares. |
| `space_stars_preview.jpg` | 2048x1024 view of it (exposure x12, soft shoulder). |

Stars are drawn as Gaussians in true angle, so they stay round at the poles, and the wrap column was measured: no seam
(the jump across the wrap is no larger than between any two neighbouring columns; a polar view shows no pinch).

Rebuild: `python3 ../source/orbit/orbit_stars.py .` (40 s).

For the game (storyboard section 7, step 2): a `PanoramaSkyMaterial` on the space set's `WorldEnvironment`, energy
about 0.6, filter on. Bright stars reach about 4.6 in linear value, so with glow enabled keep the HDR threshold above
that or the brightest few will bloom. Through a long lens (the 135 mm limb shot) a 4k sky is soft: 9 screen pixels a
texel. The stills draw the stars at screen resolution instead (`orbit_post.py`); in the game either keep the limb shot
short of 100 mm or add a small point-star layer.
