# source/orbit: how the orbit art is made

Original work for the Greenfall opening (shots S1-S4 and the title). Python only: numpy + PIL for the maps, the
stars and the title; Blender 5.3 as a module (`import bpy`, Cycles on the CPU) for the three shots. No .blend files.
Run everything from this folder. `OUT=..` is `art/ext/opening`, `SCR` is any scratch folder.

| Script | Makes |
|---|---|
| `orbit_textures.py W OUTDIR` | Verdance's maps from 3D noise on the sphere (no seam, no pole pinch): `verdance_albedo.jpg`, `verdance_clouds.png`, `verdance_height.png`, `verdance_night.png`. `W` 4096 = shipped, 8192 = render master (also writes `verdance_height_full.png`). |
| `orbit_stars.py OUTDIR` | `space_stars.exr` (4096x2048, half float, DWAA) and `space_stars_preview.jpg`. Also the star catalogue and band used behind the stills. |
| `orbit_scene.py SHOT OUT.png [--w --spp --t --tex --seg]` | One frame of `limb`, `keel` or `descent` (or `globe`, a check view) as a transparent 16 bit PNG plus `OUT.json` (the camera). `--t` 0..1 is the time inside the shot. |
| `orbit_post.py IN.png OUT.jpg [--stars --glow --hot --glowcol --plate --fade --white]` | Puts the star field behind a frame at the picture's own resolution, adds the small halation round the sun / the heat shield, dithers, prints mean / crushed / clipped. |
| `orbit_previz.py SHOT OUTDIR SCRATCH [--tex DIR]` | `s2_limb`, `s3_keel`, `s4_descent` as .mp4 and .gif. |
| `title_wordmark.py OUTDIR` | The wordmark PNGs. |
| `title_card.py KEY_LIMB.jpg WORDMARK.png OUTDIR` | `title_card.jpg` and the 5 s fade (.mp4, .gif). |

## Rebuild everything

```
python3 orbit_textures.py 4096 $OUT/textures          # about 3 min on 3 cores (ORBIT_PROCS=3)
python3 orbit_textures.py 8192 $SCR/t8k               # render master for the stills, about 11 min
python3 orbit_stars.py $OUT/skybox                    # 40 s
python3 orbit_scene.py limb $SCR/key_limb.png --w 1920 --spp 128 --tex $SCR/t8k
python3 orbit_post.py  $SCR/key_limb.png $OUT/orbit/key_limb.jpg --glow 1.5
python3 orbit_scene.py limb $SCR/key_limb_3840.png --w 3840 --spp 64 --tex $SCR/t8k
python3 orbit_post.py  $SCR/key_limb_3840.png $OUT/orbit/key_limb_3840.jpg --glow 1.5 --q 90
python3 orbit_scene.py keel $SCR/key_keel.png --w 1920 --spp 48 --t 0.62 --tex $SCR/t8k
python3 orbit_post.py  $SCR/key_keel.png $OUT/orbit/key_keel.jpg --stars 0.3
python3 orbit_scene.py descent $SCR/key_descent.png --w 1920 --spp 24 --t 0.6 --tex $SCR/t8k
python3 orbit_post.py  $SCR/key_descent.png $OUT/orbit/key_descent.jpg --stars 0.15 --glowcol 1.0,0.46,0.14 --glow 3.2 --hot 0.86
python3 title_wordmark.py $OUT/title
python3 title_card.py $OUT/orbit/key_limb.jpg $OUT/title/greenfall_wordmark.png $OUT/title
for s in s2_limb s3_keel s4_descent; do python3 orbit_previz.py $s $OUT/previz $SCR/pv; done
```

`key_limb.jpg` was rendered just before the sunrise timing was added to the script; a new render at `--t 0.5` (the
default) differs by 0.005 degrees in the sun's height and is otherwise the same frame (`key_limb_3840.jpg` is from the
final script). The stills were rendered with one CPU thread (`--threads 1`, the default) beside other renders: limb 1920 about 6 min,
keel about 20 min, descent about 20 min.

## How the pictures are built

- **Planet**: a UV sphere of 6000 km (units are km; the camera sits at the origin so the ark keeps float precision).
  Diffuse ground from the albedo map (a Fresnel layer turned the whole sea pale at a grazing view, so there is none),
  bump from the height map, a cloud shell that shades and throws shadows.
- **Atmosphere**: no volumes. One shell 95 km up with a view-angle ramp: clear looking down, a thin amber-brown band at
  the limb (`#cda287`), a cool dusty edge (`#7f8ea6`), brighter toward the sun. Clean, fast and art-directed. The same
  idea is what the storyboard asks the game to do with a Fresnel rim.
- **Sun**: a lamp for the light and a small far ball for the disc (0.21 degrees). In the limb shot the lamp stands
  33 degrees round the limb while the disc sits on it: a cheat that widens the lit crescent so land and sea can be read.
- **Ark**: `art/models/ship/ark.glb`, with the art bible's livery put on by material name (warm white, graphite, one
  orange accent; every emitter muted, so nothing on it is cyan). Far off (limb) it is one dark tone with three warm
  running lights.
- **Pod**: built here (`build_pod`): a blunt capsule 2.6 m across, warm white shell, graphite shield and legs, one
  orange band, dark hatch window. `ship.glb` has no pod of this kind.
- **Low passes** (keel 300 km, descent 46-20 km): the 8k map runs out of texels, so the keel adds fine 3D noise to the
  ground and uses procedural broken cloud; the descent takes only the land/sea line from the height map and makes
  coast, land colour, town scars, three cloud layers and the haze toward the horizon procedurally.
- **Heat and smoke** (descent): an emissive cap on the shield's leading face, whose glow is the halation in
  `orbit_post.py` (`--hot 0.86`); a thin grey cone of smoke behind the pod.
- **Stars behind the stills**: drawn by `orbit_post.py` from the catalogue at full resolution (the 4k skybox would be
  9 pixels a texel through a 135 mm lens).
