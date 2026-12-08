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
