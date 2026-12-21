# source/harbour: the harbour set (S5, S6, S8, S9, loading art)

Everything here runs with `python3 script.py` (bpy 5.3 as a module, Cycles CPU, 1 thread). No .blend files.
Scratch goes to `/tmp/gf/harbour` (`HARBOUR_SCRATCH`).

| Script | What it does |
|---|---|
| `harbour_sky.py` | The skies, painted in numpy (dusk, dusk_gold, dawn, night). `python3 harbour_sky.py dusk_gold 2048 out.exr preview.jpg` |
| `harbour_scene.py` | The whole set and its camera presets. `python3 harbour_scene.py PRESET out.png --res 1920x1080 --samples 96 --sky 8192` writes `out.png` and `out_depth.png`. Presets: `first_steps`, `first_look`, `quay_dusk`, `pod_night`, `horizon`, `s5_aerial`, `s6_touchdown`. `--set key=value` overrides a preset key. `--anim NAME` renders previz frames (12 fps) into a folder. |
| `harbour_post.py` | The finish: distance haze from the depth pass in the colour of the low sky, small bloom, cool shade, vignette, optional quiet band for the loading bar; prints mean / crushed / clipped. |
| `harbour_textures.py` | The tileable ground maps (numpy only). |
| `harbour_loop.py` | The loading loop: only the sea moves (found from the depth pass), seamless. |
| `harbour_previz.sh` | Frames -> haze -> MP4 + GIF for a previz clip. |
| `lumi_common.py` | Copy of the lumi helper's lookdev code (aurora.glb pose and materials), so this folder stands alone. |

Layout (Blender, Z up, metres): Lumi's landing spot is the origin; west (-X) runs down the quay; the sea is south (-Y);
the quay edge is an arc of a 220 m circle (`BAY_C`, `BAY_R`) that ends at `LAND_T1`, where the breakwater starts, so the
bay is open to the ocean and there is no lake. The sun sits at azimuth 197 deg (west-south-west), 6.5 deg up, just above
the far roofs and the two cranes. Note on the sky: Blender's equirect lookup is half a turn from `make_sky`'s own axis;
`harbour_scene.py` paints the sky with the sun half a turn round so it lands on the sun lamp.

Rebuild a still, e.g. the hero:

    python3 harbour_scene.py first_steps /tmp/gf/harbour/final/first_steps.png --res 1920x1080 --samples 96 --sky 8192
    python3 harbour_post.py /tmp/gf/harbour/final/first_steps.png ../../harbour/key_first_steps.jpg
