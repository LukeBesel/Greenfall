# Meeting the first Scoopie

![Lumi, Juno and Ratchet-14 at the Bot Bay](../progress/first_scoopie.png)

The first paid Scoopie rolls out beside Lumi. A named greeting replaces the
instruction to hire. The price has already come out of the wallet, which
shows 115 cubes and 14 Parts. The next card asks for three clean hexes
and counts the one Lumi finished before building the Bay.

## Capture conditions

The 12 December 2026 check used a private copy of the earned Verdance
checkpoint from the keyboard opening, 301.3 game seconds into play. Loading
the slot directly skipped the title menu. The workbench was level I, the
crew was empty and the wallet showed 295 cubes and 39 Parts. The
[opening walk](../../tools/walk_opening.gd) used its usual movement,
interaction and button inputs for `_bench2` and `_robot`. Construction and
the starter kit left 265 cubes and 44 Parts. The hire cost 150 cubes and
30 Parts. The replay used no grants or position changes.

The image is the active game viewport 2.1 game seconds after confirmation,
at 1280 × 720, High quality, OpenGL compatibility, 30 fixed frames per
second and 1× simulation speed. A software renderer drew the sampled
frame. These times measure the simulation. They exclude the time required
to render the screenshot.

The follow camera kept the player's view throughout the purchase and
greeting. At confirmation, in metres relative to the Bay, the camera was
at `(2.133, 2.793, 8.770)`, looking toward `(0.187, 1.099, 2.994)`.
Lumi stood at `(0.182, 0, 2.997)`. The camera arm measured 6.326 m.
At the wave Scoopie reached `(1.266, 0, 2.176)`. Its head projected
about 100 pixels to the right of Lumi's centre. The player retained
movement and interaction throughout.

| Game seconds after hiring | Observed from the restored view |
| --- | --- |
| 0.1 | Scoopie starts on the physical pad. The greeting already names Ratchet-14. |
| 2.1 | The robot waves. The Bay prompt, passive part signal and purchase deduction are out of the way. |
| 3.6 | Scoopie heads for its first job. The nearby Bay prompt returns. |
| 6.3 | Scoopie is cleaning at the right edge of the view. |
| 7.5 | Its head has passed the edge while it works. |

The old spawn used the nearest hex centre, 8.47 m from the pad in this
save. Its projected head was outside all 14 sampled frames on the original
headless replay. In a separate check **after** the live run, the probe
projected the measured wave position from 72 headings, every 5°. It
mirrored the position for the side selected at each angle. All 72 head
centres were in view. An approximate silhouette check placed 60 clear of
Lumi and 12 with partial overlap. This is a geometry check of one standing
position. Exact camera framing varies with the approach.

## Regression checks

The [crew tests](../../tests/test_crew_v6.gd) cover both sides of the pad,
a tight camera angle, the first frame after closing the Bay, an actual
purchase, an available dig, the next Parts gain and crew reload. The
[Juno tests](../../tests/test_glim_guide.gd) also check that the hire
retires only the completed instruction and leaves WREN's dialogue in order.
