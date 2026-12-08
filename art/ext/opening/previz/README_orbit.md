# previz: S2, S3, S4 (the `s2_*`, `s3_*`, `s4_*` files)

Moving sketches of the three space shots in `docs/ext/opening_storyboard.md`: timing, framing and what moves. Not final
pixels. 640x360 H.264 at 24 fps, plus a GIF (480 wide, 12 fps, palette cut until it is under 4 MB).
Rendered with the shipped 4k maps (`../textures`), so the coast in S4 is coarser than in the key art.

| Clip | Length | What happens |
|---|---|---|
| `s2_limb` | 8 s | Up from black; a 3 % push toward the limb; the sun clears the limb about 2 s in; the ark drifts left; the title eases in at 2.0 s and out at 6.5 s (film time 6.0 and 10.5 s). |
| `s3_keel` | 6 s | Under the keel. The clamp lets go at 1.5 s; the pod drops, turning a few degrees; the camera tilts with it for 2 s and lets it go; the pod falls away ahead toward the planet. |
| `s4_descent` | 7 s | Beside the pod, falling from 46 to 20 km: the heat glow grows, the cloud deck opens on the coast from about 2 s (fully by 5.6 s; the storyboard's cue is 3.5 s), the camera drifts 6 degrees round the pod, a dip to warm off-white over the last 0.4 s. |

Honest limits: only one CPU thread was free, so the frames were rendered at 4 (S2), 6 (S3) and 5 (S4) pictures a
second with 6-8 samples and ffmpeg filled in the rest (S2 cross-blend, S3/S4 motion-compensated). Expect soft frames and
some smear round the pod in S3/S4. `FPS_RENDER=24 python3 ../source/orbit/orbit_previz.py SHOT . SCRATCH` renders every
frame on a faster machine. No hand-held sway is in the clips. S4's sense of speed is weak: the deck is far below and
moves slowly; in the game the near cloud wisps streaming past the lens must carry it.
