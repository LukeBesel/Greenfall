# Screens: contact sheets (track G7)

One sheet per resolution and interface scale, every screen of the round game and the title:
`1280x720_x1.jpg`, `1280x720_x1.5.jpg`, `1440x900_x1.jpg`, `1440x900_x1.5.jpg`, `1920x1080_x1.jpg`,
`1920x1080_x1.5.jpg` (1.5 is the largest interface scale). `before_1280x720_x1.5.jpg` is the same
set on 8 Dec before the fixes and the new look. `style_a.jpg` / `style_b.jpg` are the two looks
proposed on 8 Dec; B was chosen for screens, A's glass chips for the in-play HUD.

`batch5_*.jpg` (9 Dec): the screens this track still owns (workbench, Locker, Codex, Glim, documents, photo
panel, system map card) plus the HUD, pause, settings and end card as the other tracks made them, on the
integrator's batch 5 with the art overhaul. The six sheets above are from 8 Dec, before that merge: their HUD,
title, pause and settings pictures show this track's earlier versions, which were dropped.

Rendered here with software GL at the Low preset: they show layout, text and colour, not what a
Mac GPU draws.

Make them again (about 40 minutes, one render at a time):

    S=/abs/scratch/dir
    xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-driver opengl3 --resolution 1280x720 -- \
      --fresh --orbit --no-intro --give=48 --robots=scoopie:3 --quality=0 --ui-audit --ui-audit-locales=en \
      --ui-audit-sizes=1280x720,1440x900,1920x1080 --ui-audit-scales=1,1.5 --ui-audit-shots=$S
    xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-driver opengl3 --resolution 1280x720 -- \
      --menu --sample-profiles=3 --quality=0 --ui-audit --ui-audit-locales=en \
      --ui-audit-sizes=1280x720,1440x900,1920x1080 --ui-audit-scales=1,1.5 --ui-audit-shots=$S
    python3 tools/screens_sheet.py $S docs/qa/screens --cols 6 --rows 8 --w 420

Not on the sheets yet: the Bot Bay's own screen, the goals list (G), the title's first-launch and
Profiles pages (`--menu --title-walk --title-walk-shots=DIR` renders those).
