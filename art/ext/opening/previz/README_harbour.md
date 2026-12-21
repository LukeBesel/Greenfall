# previz: the ground shots (harbour helper)

Rendered from the same set as the key art: `source/harbour/harbour_scene.py PRESET DIR --anim NAME` (480x270, 8-10 samples,
denoised), finished and encoded by `source/harbour/harbour_previz.sh` (haze from the depth pass, then MP4 640x360 24 fps
and GIF 480 wide 12 fps). These are timing and framing studies, not finished frames.

| Clip | Shot | What it shows | Rendered |
|---|---|---|---|
| `s9_first_steps.mp4/.gif` (6 s) | S9 | Lumi glides 2 m and stops (0 to 2 s); the cyan beam takes the can at 2.0 s and lifts it by 3.3 s; the clean patch shows under it; the camera tracks, settles and tilts down onto the patch for the last 2 s. | 12 fps, blended to 24 |
| `s8_first_look.mp4/.gif` (8 s) | S8 | Starts behind Lumi's shoulder, cranes up and back to the key-art frame by 4.5 s, then a slow drift. | 6 fps, blended to 24 |
| `s6_touchdown.mp4/.gif` (3 s) | S6 | The pod (hatch shut) comes down the last 2.6 m, compresses 0.1 m, a small rebound, still. Camera static, 0.6 m up, 40 mm. | 12 fps, blended to 24 |

Not in these clips: dust, steam and the gull in S6; the hatch opening in S8; the retro burn. `s5_harbour` was not made: from
the air the set is only three rows of houses deep and the ground plane ends in view (the `s5_aerial` preset and the drogue
chute are in the script for whoever extends the town).
