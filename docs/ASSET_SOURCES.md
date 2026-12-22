# ASSET SOURCES
See data/assets.json and docs/CREDITS.md for the existing manifest. Audit licenses before adding content.

docs/reference/world_target.jpg and lumi_concept.png are exact copies of art/concept assets matching Lucas's two-panel reference. Internal visual guides only. No new third-party runtime assets.

## December 11 · hidden records

Harbor Lights and Pocket Orbit are original instrumental game tracks composed for this build. [The score and synthesizer](../tools/compose_bonus.py) generate the notes, drums, room reflections and mixes locally. There are no third-party samples. The masters in [audio/songs](../audio/songs/) are stereo Ogg Vorbis at 44.1 kHz. The other seven tracks have separate licensing constraints recorded in [the song inventory](../audio/songs/README.md). Commercial clearance for those recordings remains outstanding.

## December 22 · Lumi and Juno face-off

docs/bakeoff/claude/ is original work modelled by script in Blender for Greenfall, with procedural textures. No outside or AI-generated assets are in the models. Lettering uses Barlow Bold (OFL, already in ui/fonts/barlow). The hero and play-camera pictures borrow the repo's Poly Haven props and textures (CC0, listed in docs/CREDITS.md) as a backdrop.

## December 22 · Landing pod and trash piles

pod_paint.gdshader and pod_cloth.gdshader are project-made shaders. The pod, repair cart, workbench and clods of earth reuse Poly Haven CC0 textures already in the repo (rusty_painted_metal, rusty_metal_02, metal_plate, dirt). The trash piles are built from junk models already in the repo; their layout, stains and puddles are made in code. No new outside or AI-generated assets.

## December 22 · Ending and litter

ui/pictures/ending_before.jpg is our own picture of the game, taken with tools/ending_shots.gd (--ending-still). Take it again whenever the landing yard's look changes, or the wipe in the ending film will not match. assets/litter/ (27 models, one shared texture set) and everything in assets/junk/ made by the art workspace (car, cart, washer, fridge, dumpster, tangle, crt, tower) are original work made for Greenfall by the art workspace; no outside sources. assets/junk/hatch, assets/junk/vision, assets/critters/beetle and assets/helpers (Scoopie and Haul Bug, one shared texture set) are original models made for Greenfall by Codex in Blender, 22 Dec 2026, no outside files (details in docs/ART_LOG.md).
