# textures: Verdance from orbit (the `verdance_*` files)

Made by `../source/orbit/orbit_textures.py` (numpy only, original): layered 3D noise with domain warp, sampled on the
unit sphere, so the equirectangular maps wrap with no seam and do not pinch at the poles (measured: the jump across the
wrap equals the jump between any two neighbouring columns). North is up; u runs with longitude.

| File | Size | What |
|---|---|---|
| `verdance_albedo.jpg` | 4096x2048, sRGB | Ground colour, unlit. Grey-brown `#6a5f57` and ochre `#94785a` land with dark basalt patches and a little dead olive; pale town scars `#a39b90` on low coasts; dull dark grey-green sea `#1d2325`..`#434c46` with dirty shelves; small off-white caps. Land is 37 % of the area. |
| `verdance_clouds.png` | 4096x2048, 8 bit grey | Cloud COVERAGE (0 = clear, 255 = solid), not a colour: sparse streaky bands and a few weather systems, mean 7 %. |
| `verdance_height.png` | 2048x1024, 16 bit grey | Height, linear. The sea is exactly 0; land starts at 0.04 and rises to ridged mountain belts. |
| `verdance_night.png` | 4096x2048, 8 bit grey | Optional and not used in the stills: the few town cores still lit (0.03 % of the map). Tint it warm `#ffc98a` and keep it dim. |
| `verdance_preview.jpg` | 900x900 | A check render of the three maps on the globe (`orbit_scene.py globe`), to judge them at a glance. Not an asset. |

Rebuild: `python3 ../source/orbit/orbit_textures.py 4096 .` (about 3 min; `8192` gives the render master used for the
stills).

For the game (storyboard section 7, step 3): albedo on the planet sphere; clouds on a second sphere at 1.01x radius
with `ALBEDO = vec3(0.79, 0.75, 0.70)` (brown-grey, never white) and `ALPHA = texture(clouds, UV).r`, turning 0.2
degrees a second slower than the ground; height as a bump or normal source at low strength, and `height == 0` as the
sea mask (lower roughness there, kept small: a strong glint turns the sea pale at the limb). Import the albedo and the
clouds with mipmaps; the height as lossless.

Known limits: under about 1000 km altitude the 4k maps are soft (10 km a texel). The low shots add procedural detail
in the shader (`orbit_scene.py`: `detail`, `low_ground`, `cloud_deck`); a game shader would need the same trick. The
cloud map still has a few spiral systems that read a little Earth-like when seen whole.
