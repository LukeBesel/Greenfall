# orbit: key art for S2, S3, S4

Original Cycles renders (see `../source/orbit/README.md` for the scripts and the exact commands). 1920x1080 JPG, q 92.
They are targets for the look of the space shots in `docs/ext/opening_storyboard.md`, not game assets.

| File | Shot | What it shows |
|---|---|---|
| `key_limb.jpg` | S2 LIMB, 135 mm | Verdance's limb at sunrise: thin amber-brown haze band with a cool dusty edge, a small hard sun, dark grey-green sea, ochre and grey-brown land under brown-grey cloud; the ark small and dark with three warm running lights low in the right third; the upper 60 % is left empty for the title. |
| `key_limb_3840.jpg` | S2 | The same frame rendered at 3840x2160 (64 samples, q 90). |
| `key_keel.jpg` | S3 KEEL, 28 mm | Under the ark's keel, nose down over a coast: five pods in the rack, one just released, the belly lit warm by the planet. |
| `key_descent.jpg` | S4 DESCENT, 24 mm | Beside the pod above the broken cloud deck: warm glow on the shield's leading edge, the deck open on a coast with a pale town scar along it. The grey smoke trail is there (upper left) but very faint. |

Checked: no pixel at 0, under 0.1 % at 255 in all three (numbers printed by `orbit_post.py`).

For the game: the limb picture is the reference for the planet shader in the film's space set (rim colour, how thin
the band is, how dark the night side stays) and for where the ark and the title sit. Nothing here is loaded at run time.

Weakest of the three: `key_descent.jpg`. The clouds are flat procedural layers, not volumes, so the pod flies over the
deck more than into it, and the coast has no readable harbour or streets. `key_keel.jpg`: the land low in the frame is
soft (the map runs out of texels at 300 km) and the hull plating is a generic procedural pattern, not the ark's own
panel lines.


---

# Opening: orbit and space shots (concept renders)

Key art for the space shots of the "Landfall" opening (`docs/ext/opening_storyboard.md` on `ext/opening`, shots S2 to S4)
and the star skybox. These are **concept pictures** made in Blender (Cycles, CPU). Nothing here is loaded by the game:
`art/ext/.gdignore` on `ext/opening` keeps the folder out of Godot's import, and this branch adds the same file so the
folder is safe on its own.

| File | Shot | What it shows |
|---|---|---|
| `key_limb.jpg` | S2 LIMB | Verdance from high orbit just after sunrise. A thin amber-brown haze, grey-brown land, streaks of cloud. The ark is small against the lit edge, in the right third. The upper half is left empty for the title. |
| `key_keel.jpg` | S3 KEEL | Under the ark's keel, looking aft along the pod rack. One cradle has opened and pod 02 falls away toward the planet. The hull is lit warm from below. |
| `key_descent.jpg` | S4 DESCENT | Beside the pod above the cloud deck. A soft heat glow under the shield, and a gap in the cloud that shows the coast far below: the bay, the harbour moles and the pale town on the shore. |
| `skybox/space_stars_preview.jpg` | S1, S2 | Preview of the star panorama (2048x1024). |
| `skybox/space_stars.exr` | S1, S2 | The star panorama, 4096x2048 equirect, half float. For a `PanoramaSkyMaterial`. |
| `textures/verdance_albedo.jpg`, `verdance_clouds.png`, `verdance_height.png` | all | Verdance's maps, 4096x2048 (height 2048x1024, sea = 0). Seamless at the wrap. |
| `sheet_ark.jpg` | reference | The ark model for these pictures, from both sides and from under the keel. |

## The designs

- **The ark Cradle** keeps what the game's ship has (`story/cradle_ship.gd`): the long whale-backed hull with the same
  outline, the garden dome on its back, the engine block with one main bell and four nacelles, and the keel with six
  drop pods. It follows `docs/ART_DIRECTION.md`: shell white `#d9d2c4`, graphite `#2b2d30`, **one** service-orange band,
  a stencilled name and number, warm windows (about four in ten still lit). **It has no ring.** There is no cyan on it:
  cyan is Lumi's. Two plain radiator panels give it an outline that reads when it is small.
- **The drop pod** is the outline of `story/escape_pod.gd` (heat shield down, squat body, flat shoulder, three folded
  legs) in the same livery, with a stencilled number. Each cradle on the keel is a yoke, two clamp arms and a work lamp,
  so you can see how a pod is held and let go.
- **Verdance** from orbit is grey-brown and ochre with a dark grey-green sea, under a thin dirty amber-brown haze, not a
  blue one. The night side is dark but not black.
- **Stars** are a real-looking distribution (few bright, many faint, a faint band of the galaxy). No nebulae, no colour.

## Honest notes

- In `key_limb.jpg` the lamp that lights the crescent stands about 18 degrees higher than the sun disc drawn at the
  limb. With both at the limb the lit edge would be a hairline and no land would show.
- Scale is cheated the way films cheat it: the planet is a 6 km ball close to the ship, so the ark can share a frame
  with it.
- The ark here is a new model for pictures, not the game's `ark.glb`. If the owner likes it, building it into the game
  is separate work for the track that owns the ship.
- `key_descent.jpg` has no smoke trail: from this camera it did not read as one, so it was left out rather than faked.
  The coast in the gap is a painted map with its haze baked in, and it carries a little light of its own so it reads
  under the cloud.
- Nothing was animated. The storyboard's previz clips, the title card and the 3840 px versions were not made.

## Rebuild

`pip install bpy` (Blender 5.3 as a Python module), plus numpy and Pillow. From `source/`:

```
python3 orbit_textures.py 4096 /tmp/orb/tex        # planet maps (about 2 minutes)
python3 orbit_stars.py /tmp/orb/out                # star panorama
python3 s2_limb.py    ../key_limb.jpg    1920 160
python3 s3_keel.py    ../key_keel.jpg    1920 192
python3 s4_descent.py ../key_descent.jpg 1920 64
python3 sheet_ark.py  ../sheet_ark.jpg
```

`ORBIT_TEX` and `ORBIT_SCRATCH` set where the maps are read from and where scratch files go (defaults `/tmp/orb/tex`,
`/tmp/orb/out`). Limb and Keel take 5 to 10 minutes on 4 cores, Descent (volumetric cloud) about 20. `orbit_common.py` holds the planet, the ark, the pod and
the star layer. `orbit_textures.py` and `orbit_stars.py` are the earlier helper's scripts from
`art/ext/opening/wip/orbit/` on `ext/opening`, unchanged.
