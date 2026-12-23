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

ui/pictures/ending_before.jpg is our own picture of the game, taken with tools/ending_shots.gd (--ending-still). Take it again whenever the landing yard's look changes, or the wipe in the ending film will not match. assets/litter/ (27 models, one shared texture set) and everything in assets/junk/ made by the art workspace (car, cart, washer, fridge, dumpster, tangle, crt, tower) are original work made for Greenfall by the art workspace; no outside sources. assets/junk/hatch, assets/junk/vision, assets/critters/beetle and assets/helpers (Scoopie and Haul Bug, one shared texture set) are original models made for Greenfall by Codex in Blender, 22 Dec 2026, no outside files (details in docs/ART_LOG.md). assets/helpers/worker_junk.glb and its middle version are the old-garbage parts of a Mk I robot, made for Greenfall by Claude in Blender on those same models with art/models/robots/build_robot_junk.py, 23 Dec 2026, no outside files.

## December 22 · Recorded sound effects

The files in [audio/sfx](../audio/sfx/) are mixes made for Greenfall by [tools/build_sounds.py](../tools/build_sounds.py), which names the recordings in each one. Every recording is [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/): free to sell, change and share, also as a raw file, with no credit owed. The licence was read on each page on 22 December 2026. The Freesound files are the site's high-quality previews (the originals need an account); the packs are the full files.

| Recording | Author | Source |
|---|---|---|
| rock lands on metal.aiff | SoundCollectah | https://freesound.org/people/SoundCollectah/sounds/109358/ |
| Crushed Can.wav | husky70 | https://freesound.org/people/husky70/sounds/157300/ |
| Explosion | qubodup | https://freesound.org/people/qubodup/sounds/182429/ |
| Rocket Launch.flac | qubodup | https://freesound.org/people/qubodup/sounds/182794/ |
| Shovel.wav | abstraktgeneriert | https://freesound.org/people/abstraktgeneriert/sounds/213005/ |
| Steam/hiss | wubitog | https://freesound.org/people/wubitog/sounds/234782/ |
| Explosion_01.wav | tommccann | https://freesound.org/people/tommccann/sounds/235968/ |
| Car Crash | squareal | https://freesound.org/people/squareal/sounds/237375/ |
| Large Rocket Engine | Zovex | https://freesound.org/people/Zovex/sounds/237974/ |
| BOOMING PUNCHY EXPLOSION - close, big SCHOEPS MK41.wav | misosound | https://freesound.org/people/misosound/sounds/251759/ |
| Cinematic_Boom_Rhapsodize.wav | rhapsodize | https://freesound.org/people/rhapsodize/sounds/255111/ |
| Space ship taking off | jmayoff | https://freesound.org/people/jmayoff/sounds/256268/ |
| meteor flyby | humanoide9000 | https://freesound.org/people/humanoide9000/sounds/329029/ |
| Hood Impact | LPA134 | https://freesound.org/people/LPA134/sounds/329516/ |
| Kalimba (C-note) | foochie_foochie | https://freesound.org/people/foochie_foochie/sounds/331047/ |
| Telephone Ring (old German W48) | meisterleise | https://freesound.org/people/meisterleise/sounds/332073/ |
| thrusters_loop.wav | DJT4NN3R | https://freesound.org/people/DJT4NN3R/sounds/347576/ |
| Glass Break 1.wav | mccormick_iain | https://freesound.org/people/mccormick_iain/sounds/371094/ |
| Glockenspiel - F#5 (glock_medium_G5.wav) | sgossner | https://freesound.org/people/sgossner/sounds/373368/ |
| Marimba - F#5 (Marimba_hit_Outrigger_G4_loud_01.wav) | sgossner | https://freesound.org/people/sgossner/sounds/373586/ |
| door, open, space hatch, hydraulic.wav | pointparkcinema | https://freesound.org/people/pointparkcinema/sounds/402500/ |
| Taser/High Voltage discharge | The_Chemical_Workshop | https://freesound.org/people/The_Chemical_Workshop/sounds/403252/ |
| door metal big heavy close kinda slam thud echo offmic.wav | kyles | https://freesound.org/people/kyles/sounds/406197/ |
| Air release | davidlay1 | https://freesound.org/people/davidlay1/sounds/416080/ |
| neon tube smash explode shatter glass debris.flac | kyles | https://freesound.org/people/kyles/sounds/453499/ |
| Rocket_Ship_Engine_Heavy.wav | russscott1 | https://freesound.org/people/russscott1/sounds/455042/ |
| Spaceship Emergency Alarm | onderwish | https://freesound.org/people/onderwish/sounds/465890/ |
| Impact: Metal 1 | Sheyvan | https://freesound.org/people/Sheyvan/sounds/475221/ |
| BODY FALL - V HVY - DIRT | leonelmail | https://freesound.org/people/leonelmail/sounds/504626/ |
| Radio Static | JovianSounds | https://freesound.org/people/JovianSounds/sounds/524204/ |
| Radio Sign Off / Squelch | JovianSounds | https://freesound.org/people/JovianSounds/sounds/524205/ |
| AirRaid.ogg | egomassive | https://freesound.org/people/egomassive/sounds/536727/ |
| Glass.ogg | egomassive | https://freesound.org/people/egomassive/sounds/536763/ |
| Deep Whoosh #5 | Kinoton | https://freesound.org/people/Kinoton/sounds/558827/ |
| Pressure Hiss | magnuswaker | https://freesound.org/people/magnuswaker/sounds/581083/ |
| Whoosh_Passby_Jet_Long_Stereo.wav | Nox_Sound | https://freesound.org/people/Nox_Sound/sounds/623015/ |
| Heavy Metal Thud on Ground | 7of9Designs | https://freesound.org/people/7of9Designs/sounds/640204/ |
| Big Structure Collision Heard from Inside | Osvoldon | https://freesound.org/people/Osvoldon/sounds/653294/ |
| Rubber Duck | Slothfully_So | https://freesound.org/people/Slothfully_So/sounds/685067/ |
| Big falling debris (crash) | xkeril | https://freesound.org/people/xkeril/sounds/703247/ |
| Fall debris (crash) | xkeril | https://freesound.org/people/xkeril/sounds/703248/ |
| Metallic Scrape 2 (sharp, slight clipping) | magnuswaker | https://freesound.org/people/magnuswaker/sounds/641048/ |
| S023_Metal_Rail_Scrape_Mono.wav | Pól | https://freesound.org/people/P%C3%B3l/sounds/385939/ |
| Steel_Disk_Scraping_Concrete_2.wav | mickyman5000 | https://freesound.org/people/mickyman5000/sounds/340608/ |
| BACKFIRE.ogg | CeebFrack | https://freesound.org/people/CeebFrack/sounds/105351/ |
| S012_Engine_Backfire_Mono.wav | Pól | https://freesound.org/people/P%C3%B3l/sounds/385935/ |
| LargeGlassHobSplashSheildSmashedByHammer01 | butt.chiara17 | https://freesound.org/people/butt.chiara17/sounds/721363/ |
| Deep Whoosh Speed Ramp | oMzig | https://freesound.org/people/oMzig/sounds/789075/ |
| Lab Door Open and Close Industrial Sci-Fi Games | kentspublicdomain | https://freesound.org/people/kentspublicdomain/sounds/799198/ |
| MOTRSrvo_Robotic Servo Short Arm Movement | harrisonlace | https://freesound.org/people/harrisonlace/sounds/875419/ |
| Long Metal creaking | AyaDrevis | https://freesound.org/people/AyaDrevis/sounds/878048/ |
| 100 CC0 SFX (pack) | rubberduck | https://opengameart.org/content/100-cc0-sfx |
| 51 UI sound effects (pack) | Kenney | https://opengameart.org/content/51-ui-sound-effects-buttons-switches-and-clicks |

## Currency icons

`assets/currency/cube.png` and `assets/currency/parts.png` are original Greenfall artwork, made with AI image generation (ChatGPT) and chosen by Lucas. No outside pack and no extra licence. Details in [assets/currency/README.md](../assets/currency/README.md).
