# loading: three paintings for the loading screen, and one loop

All 1920x1080, rendered from `source/harbour/harbour_scene.py` and finished by `harbour_post.py`, which also calms the
band where the bar sits (softer, lower contrast, a little darker; nothing is blanked). Lumi is in each one, small, and is
the only cyan.

| File | Picture | Bar centre (x, y in 0..1 of the screen) | Preset |
|---|---|---|---|
| `loading_quay_dusk.jpg` | The quay at dusk: sun behind the two cranes, the town in haze on the right, heaps, Lumi looking down the quay. | 0.5, 0.86 | `quay_dusk` |
| `loading_pod_night.jpg` | The landed pod at night, hatch open and warm, Lumi in front of it, a few lit windows. | 0.5, 0.86 | `pod_night` |
| `loading_horizon.jpg` | The sea at first light from the quay: old pilings, a buoy, Lumi at the kerb watching the sun come up. | 0.5, 0.80 | `horizon` |

These are the values `ext/opening/loading_concept.gd` already has in `BAR_AT`. The cream hairline and text read on all
three (the band's mean luminance is under 40% in each).

`loading_quay_dusk_loop.mp4` / `.ogv` (1280x720, 24 fps, 6.0 s) and `.gif` (480 wide, 12 fps): the quay painting with only
the sea moving, seamless (whole wave cycles per loop). Made by `harbour_loop.py` from the still and its depth pass. The sea
is a small part of this frame, so the motion is quiet. The .ogv is for Godot's VideoStreamPlayer.

To use: copy the three JPGs over `ext/opening/media/loading_{quay_dusk,pod_night,horizon}.jpg`.

Note on `loading_pod_night.jpg`: the frame is the 44-sample render with the hatch region (x 0.40-0.57, y 0.26-0.57 from the
bottom) re-rendered after the cabin was changed from a flat light to a lit wall with a lamp under the lintel
(`--border 0.40,0.26,0.57,0.57`) and laid in with a feathered edge. A fresh full render from the script gives the same
picture with a slightly smaller pool of warm light on the ground.
