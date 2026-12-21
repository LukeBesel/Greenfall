# textures: the quay ground (harbour helper)

Painted in numpy by `source/harbour/harbour_textures.py` (periodic FFT noise, no photos). 1024x1024, one tile is about 3 m.

| Set | Files | What it is |
|---|---|---|
| wet (dirty) | `ground_wet_asphalt_albedo.png`, `_roughness.png`, `_normal.png` | Dark asphalt (#3b3634 binder, #55453d to #7a6d66 stones) under a pale film of grime, with small hollows that hold water (roughness 0.06, flat normal). Mean albedo about #49403a. |
| clean | `ground_clean_asphalt_albedo.png`, `_roughness.png`, `_normal.png` | The same asphalt after Lumi: darker (mean about #262221), evenly wet (roughness 0.12 to 0.24), no grime, the stones crisp. |

Albedo is sRGB, roughness is linear grey, normals are OpenGL (+Y up). `check/*_tiled3x3.jpg` show each map tiled 3x3: no
seams. The puddles and grime are kept small so the repeat does not read; for big puddles blend with a world-space mask.
The key art does not use these maps (it uses Poly Haven asphalt with procedural masks); they are for the game ground.
