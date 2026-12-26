# ASSET SOURCES
See data/assets.json and docs/CREDITS.md for the existing manifest. Audit licenses before adding content.

docs/reference/world_target.jpg and lumi_concept.png are exact copies of art/concept assets matching Lucas's two-panel reference. Internal visual guides only. No new third-party runtime assets.

## Planet salvage libraries

The geometry, paint, LODs and proof-sheet tools in `assets/junk/field/` are original Greenfall work. Each GLB has its editable design at `source/<planet>.mjs` and the shared workshop functions in `source/field_kit.mjs`. There is no intermediate Blender file. The in-game material is the project's `art/shaders/salvage_models.gdshader` with the original transfers in `art/salvage_decals.gd` and two existing [Poly Haven Rusty Metal 02](https://polyhaven.com/a/rusty_metal_02) maps (diffuse and ARM, CC0). No new external files.

From that source folder, `node rime.mjs` rebuilds the nine pieces of Rime survey equipment. Then `node rime_review.mjs` checks the packed meshes and draws the close and reduced sheets. Use Node 22.2 or later. The before-and-after pairs use the existing CC0 Poly Haven source meshes in `art/vendor/polyhaven/models/`, listed by folder in `source/rime_review.mjs`. Each pair shares its angle, scale and clay finish. These are offline geometry proofs. The imported materials and pile placement need a separate Godot check.

## December 11 · hidden records

Harbor Lights and Pocket Orbit are original instrumental game tracks composed for this build. [The score and synthesizer](../tools/compose_bonus.py) generate the notes, drums, room reflections and mixes locally. There are no third-party samples. The masters in [audio/songs](../audio/songs/) are stereo Ogg Vorbis at 44.1 kHz. The other seven tracks have separate licensing constraints recorded in [the song inventory](../audio/songs/README.md). Commercial clearance for those recordings remains outstanding.

## December 23 · treasure pictures

ui/treasure_pictures.png is drawn from the game's own treasure models (story/treasure_props.gd) by tools/treasure_pictures.gd. No outside or AI-generated assets.

## December 22 · Lumi and Juno face-off

docs/bakeoff/claude/ is original work modelled by script in Blender for Greenfall, with procedural textures. No outside or AI-generated assets are in the models. Lettering uses Barlow Bold (OFL, already in ui/fonts/barlow). The hero and play-camera pictures borrow the repo's Poly Haven props and textures (CC0, listed in docs/CREDITS.md) as a backdrop.

## December 22 · Landing pod and trash piles

pod_paint.gdshader and pod_cloth.gdshader are project-made shaders. The pod, repair cart, workbench and clods of earth reuse Poly Haven CC0 textures already in the repo (rusty_painted_metal, rusty_metal_02, metal_plate, dirt). The trash piles are built from junk models already in the repo; their layout, stains and puddles are made in code. No new outside or AI-generated assets.

## December 22 · Ending and litter

ui/pictures/ending_before.png is our own picture of the game, taken with tools/ending_shots.gd (--ending-still). Take it again whenever the landing yard's look changes, or the wipe in the ending film will not match. Store it, ui/pictures/ending_home.png and every other full picture as a PNG with an alpha channel (RGBA): a picture without one is converted every time the game loads it (tests/test_texture_formats.gd). assets/litter/ (27 models, one shared texture set) and everything in assets/junk/ made by the art workspace (car, cart, washer, fridge, dumpster, tangle, crt, tower) are original work made for Greenfall by the art workspace; no outside sources. assets/junk/hatch, assets/junk/vision, assets/critters/beetle and assets/helpers (Scoopie and Haul Bug, one shared texture set) are original models made for Greenfall by Codex in Blender, 22 Dec 2026, no outside files (details in docs/ART_LOG.md). assets/helpers/worker_junk.glb and its middle version are the old-garbage parts of a Mk I robot, made for Greenfall by Claude in Blender on those same models with art/models/robots/build_robot_junk.py, 23 Dec 2026, no outside files.

## December 23 · Sounds of the chapters, screens, weather, TVs and the ending

All CC0 from Freesound, one source list per area in [docs/sounds](sounds/) (core, ui, ending, weather, tv, tw_lost, tw_more, an_train, an_light), written by tools/build_area_sounds.py, which stops at any other licence.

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

`glass.png`, `salt.png`, `ice.png` and `ingots.png` in the same folder are Greenfall's own renders, modelled and lit in code by [tools/render_currency.py](../tools/render_currency.py) (Blender). No outside models, textures or pictures, and no AI image generation.

## December 23 · Painted adverts and dead shrubs

art/signs/ghost_signs.png is drawn by [tools/make_ghost_signs.py](../tools/make_ghost_signs.py) for Greenfall: four made-up shops, lettered in Barlow (OFL, already in ui/fonts/barlow) and Lobster Two (OFL, already in addons/gut/fonts). art/flora/dead_twigs.png is drawn by [tools/make_dead_twigs.py](../tools/make_dead_twigs.py). No outside pictures and no AI-generated art.

audio/sfx/lumi_push, lumi_heave, lumi_pop and lumi_phew (his voice while he presses a bale) are made from sine tones and noise by [tools/sounds/lumi_squeeze.py](../tools/sounds/lumi_squeeze.py) for Greenfall. No outside recordings and no AI-generated sound.

## December 23 · Planet sound beds

The files in [audio/planets](../audio/planets/) are the wind, water, machinery, wildlife and ground sounds of Ochre, Tidewell, Rime and Anvil: mixes made for Greenfall by [tools/build_planet_sounds.py](../tools/build_planet_sounds.py), which names the recordings in each one. Where they play is data/sound.json (planets, ambience). Every recording is [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/): free to sell, change and share, also as a raw file, with no credit owed. The licence was read on each page on 23 December 2026. The files are Freesound's high-quality previews (the originals need an account). Measured, not heard: nobody has listened to these in the cloud.

| Recording | Author | Source |
|---|---|---|
| Gull.wav | nigelcoop | https://freesound.org/people/nigelcoop/sounds/73497/ |
| Dock,Wood,Creak,Water,Laping.wav | Filipe Chagas | https://freesound.org/people/Filipe%20Chagas/sounds/91912/ |
| Creaking Metal - Slow | EagleStealthTeam | https://freesound.org/people/EagleStealthTeam/sounds/172411/ |
| Blackbird_Sweden_short.wav | calodas | https://freesound.org/people/calodas/sounds/188370/ |
| wet sand.wav | squashy555 | https://freesound.org/people/squashy555/sounds/244247/ |
| Hawk,Cry,Bird,Ext.wav | Framing_Noise | https://freesound.org/people/Framing_Noise/sounds/319619/ |
| Ice break | humanoide9000 | https://freesound.org/people/humanoide9000/sounds/329744/ |
| distant falling glass/metal | Kostrava | https://freesound.org/people/Kostrava/sounds/333988/ |
| Ice cracking | timbreknight | https://freesound.org/people/timbreknight/sounds/342546/ |
| canyon_wren.mp3 | alyceobvious | https://freesound.org/people/alyceobvious/sounds/351649/ |
| Ship Bell Single Ring | Sojan | https://freesound.org/people/Sojan/sounds/353233/ |
| SnowSteps.wav | edschaefer | https://freesound.org/people/edschaefer/sounds/380041/ |
| SFX_Steps_Gravel_Walk.wav | GiocoSound | https://freesound.org/people/GiocoSound/sounds/401345/ |
| Stone on frozen lake | hellonyou | https://freesound.org/people/hellonyou/sounds/426852/ |
| G21-06-Tern calls.wav | craigsmith | https://freesound.org/people/craigsmith/sounds/438260/ |
| crickets.wav | ES335-001 | https://freesound.org/people/ES335-001/sounds/440574/ |
| Gentle Stream Natural Stream Sound | BurghRecords | https://freesound.org/people/BurghRecords/sounds/446019/ |
| Meise im Winter-Wald / chikadee in forest (winter) | FunkyFilms | https://freesound.org/people/FunkyFilms/sounds/458512/ |
| Frozen boing in Alaska | angel4audio | https://freesound.org/people/angel4audio/sounds/497048/ |
| Howling winter storm ambient sounds | DBlover | https://freesound.org/people/DBlover/sounds/505999/ |
| Snow Dripping | LilMati | https://freesound.org/people/LilMati/sounds/514967/ |
| Small Waves Lapping on Lake Ontario Close Perspective | robotjay | https://freesound.org/people/robotjay/sounds/518467/ |
| Common Raven - Yellowstone National Park | Nivatius | https://freesound.org/people/Nivatius/sounds/519591/ |
| Polar Wind | Fission9 | https://freesound.org/people/Fission9/sounds/521820/ |
| Herring Gull 1.wav | Canardo55 | https://freesound.org/people/Canardo55/sounds/538016/ |
| frogs1.wav | quality83 | https://freesound.org/people/quality83/sounds/546159/ |
| Walking - Sand | Bricklover | https://freesound.org/people/Bricklover/sounds/560950/ |
| 200620 Brook, Stream, flowing water, close, gentle, Mineral Springs Rd, Hamilton, 3pm.flac | TRP | https://freesound.org/people/TRP/sounds/567730/ |
| seagulls 2 good sounds close nearby or distant.flac | kyles | https://freesound.org/people/kyles/sounds/637813/ |
| Barbed wire warehouse roomtone, distant mesh fence machine, metallic noises, hum and buzz in Dawis factory Colorado | felix.blume | https://freesound.org/people/felix.blume/sounds/642446/ |
| Slight cricket singing with silent breeze recorded at night in the desert at Bagdad California | felix.blume | https://freesound.org/people/felix.blume/sounds/651241/ |
| Black Capped Chickadee bird call | nfrae | https://freesound.org/people/nfrae/sounds/703254/ |
| Chergui wind in Agadir | clement.bernardeau | https://freesound.org/people/clement.bernardeau/sounds/718973/ |
| Distant Metallic scraping of rusty gate and soft wind | Alex_hears_things | https://freesound.org/people/Alex_hears_things/sounds/758863/ |
| Bird - Red-shouldered hawk | Vrymaa | https://freesound.org/people/Vrymaa/sounds/770032/ |
| Old-Timey Saloon Sign | SoundsCoolio | https://freesound.org/people/SoundsCoolio/sounds/820118/ |
| NorthSeaWaves.wav | derjuli | https://freesound.org/people/derjuli/sounds/824106/ |
| Desert sand - Dune atmosphere | Vrymaa | https://freesound.org/people/Vrymaa/sounds/825860/ |
| gusts on overhead power lines | bruno.auzet | https://freesound.org/people/bruno.auzet/sounds/829000/ |
| Ravens calling in rural Estonia (Kurgja) | inspire153 | https://freesound.org/people/inspire153/sounds/849152/ |
| 03 - Birds_stereo | Nordliecht | https://freesound.org/people/Nordliecht/sounds/855953/ |
| Splashing Footsteps Shallow Water | ChristopherJngs | https://freesound.org/people/ChristopherJngs/sounds/861369/ |

## December 23 · Finish moment sounds

Rime's moment at 100% (the ice opens, the northern lights wake) plays five recorded sounds from [audio/sfx](../audio/sfx/): ice_groan, ice_crack, steam_breath, aurora_shimmer and the loop lake_lap. They are mixes made by [tools/build_sounds.py](../tools/build_sounds.py) ("A planet's finish moment"), which names the recordings in each. Every recording is [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/), read on each page on 23 December 2026; Freesound's high-quality previews. Some are also in the lists above. Measured, not heard.

| Recording | Author | Source |
|---|---|---|
| Frozen boing in Alaska | angel4audio | https://freesound.org/people/angel4audio/sounds/497048/ |
| Creaking Metal - Slow | EagleStealthTeam | https://freesound.org/people/EagleStealthTeam/sounds/172411/ |
| Cracking | IJerry2595I | https://freesound.org/people/IJerry2595I/sounds/316603/ |
| Ice cracking | timbreknight | https://freesound.org/people/timbreknight/sounds/342546/ |
| ice grinding cracking freezing designed.wav | kyles | https://freesound.org/people/kyles/sounds/452645/ |
| Ice break | humanoide9000 | https://freesound.org/people/humanoide9000/sounds/329744/ |
| steam sfx.wav | adr1911 | https://freesound.org/people/adr1911/sounds/542585/ |
| Air release | davidlay1 | https://freesound.org/people/davidlay1/sounds/416080/ |
| Wine Glass Ringing/Singing | BJCurlee | https://freesound.org/people/BJCurlee/sounds/396293/ |
| Singing Bowl - Soft Stick Meditative Hit | Rimych | https://freesound.org/people/Rimych/sounds/616335/ |
| Polar Wind | Fission9 | https://freesound.org/people/Fission9/sounds/521820/ |
| Tiny waves lapping #3.m4a | guyburns | https://freesound.org/people/guyburns/sounds/464801/ |

Ochre's finish film (water comes back to the pit) plays eight more from the same tool: ochre_seep, ochre_well, ochre_fall, ochre_stream, ochre_pond, ochre_pump, ochre_glint and ochre_swell. CC0, read on each page on 23 December 2026. Measured, not heard.

| Recording | Author | Source |
|---|---|---|
| water trickle small dripping among rocks.flac | kyles | https://freesound.org/people/kyles/sounds/454336/ |
| Snow Dripping | LilMati | https://freesound.org/people/LilMati/sounds/514967/ |
| G54-06-Bubbles and Splashes.wav | craigsmith | https://freesound.org/people/craigsmith/sounds/438841/ |
| Bubble, murmur of small stream in Sweden, Spring (01) | dankri2 | https://freesound.org/people/dankri2/sounds/394304/ |
| Small waterfall, creek running over rocks - Waiheke Island, Aotearoa / New Zealand | brentsimpson | https://freesound.org/people/brentsimpson/sounds/727804/ |
| Gentle Stream Natural Stream Sound | BurghRecords | https://freesound.org/people/BurghRecords/sounds/446019/ |
| small stream | thebrendanbrown | https://freesound.org/people/thebrendanbrown/sounds/242184/ |
| Tiny waves lapping #3.m4a | guyburns | https://freesound.org/people/guyburns/sounds/464801/ |
| Small Waves Lapping on Lake Ontario Close Perspective | robotjay | https://freesound.org/people/robotjay/sounds/518467/ |
| Windmill Start And Stop.wav | LiftPizzas | https://freesound.org/people/LiftPizzas/sounds/611148/ |
| Chergui wind in Agadir | clement.bernardeau | https://freesound.org/people/clement.bernardeau/sounds/718973/ |
| Singing Bowl - Soft Stick Meditative Hit | Rimych | https://freesound.org/people/Rimych/sounds/616335/ |
| Wine Glass Ringing/Singing | BJCurlee | https://freesound.org/people/BJCurlee/sounds/396293/ |
| Desert sand - Dune atmosphere | Vrymaa | https://freesound.org/people/Vrymaa/sounds/825860/ |

Anvil's finish moment (the last furnace goes out) plays eight more from the same tool: anvil_furnace, anvil_pour, anvil_quench, anvil_cooling, anvil_shoots, anvil_air, anvil_birds and anvil_ring. CC0, read on each page on 23 December 2026. Measured, not heard.

| Recording | Author | Source |
|---|---|---|
| Gas Forge | SoundDesigner0101 | https://freesound.org/people/SoundDesigner0101/sounds/765947/ |
| Fire crackling in fireplace | Davor | https://freesound.org/people/Davor/sounds/382616/ |
| G54-06-Bubbles and Splashes.wav | craigsmith | https://freesound.org/people/craigsmith/sounds/438841/ |
| Hot metal in water.wav | jokallset | https://freesound.org/people/jokallset/sounds/395864/ |
| steam sfx.wav | adr1911 | https://freesound.org/people/adr1911/sounds/542585/ |
| Clicking Engine Cooldown | CmdRobot | https://freesound.org/people/CmdRobot/sounds/539514/ |
| tree_palm_leaves_rustling_softly.MP3 | GigiPiet | https://freesound.org/people/GigiPiet/sounds/350699/ |
| Chergui wind in Agadir | clement.bernardeau | https://freesound.org/people/clement.bernardeau/sounds/718973/ |
| gusts on overhead power lines | bruno.auzet | https://freesound.org/people/bruno.auzet/sounds/829000/ |
| Blackbird_Sweden_short.wav | calodas | https://freesound.org/people/calodas/sounds/188370/ |
| 03 - Birds_stereo | Nordliecht | https://freesound.org/people/Nordliecht/sounds/855953/ |
| mixing_bowl_ring.wav | StarTowerStudio | https://freesound.org/people/StarTowerStudio/sounds/424982/ |

Tidewell's finish film (the tide comes in clean) plays seven more from the same tool: tidewell_still, tidewell_tide, tidewell_reef, tidewell_fish, tidewell_bell, tidewell_lamps and tidewell_watch. CC0, read on each page on 23 December 2026. Measured, not heard.

| Recording | Author | Source |
|---|---|---|
| Tiny waves lapping #3.m4a | guyburns | https://freesound.org/people/guyburns/sounds/464801/ |
| NorthSeaWaves.wav | derjuli | https://freesound.org/people/derjuli/sounds/824106/ |
| Calm ocean waves | SamsterBirdies | https://freesound.org/people/SamsterBirdies/sounds/578524/ |
| Underwater ambience.wav | Merrick079 | https://freesound.org/people/Merrick079/sounds/567347/ |
| Wine Glass Ringing/Singing | BJCurlee | https://freesound.org/people/BJCurlee/sounds/396293/ |
| burbujas_bubbles.wav | JavierSerrat | https://freesound.org/people/JavierSerrat/sounds/464187/ |
| S29-19 Bell buoy.wav | craigsmith | https://freesound.org/people/craigsmith/sounds/675693/ |
| Kalimba (C-note) | foochie_foochie | https://freesound.org/people/foochie_foochie/sounds/331047/ |

## December 25 · Anvil's animals

The kestrel, jackdaw, chimney bat, lantern moth, cinder hare and slag goat with its kid (art/models/fauna/) are original work, sculpted and painted by our own scripts (art/models/fauna/sculpt/anvil.py, cervids.py, and reptiles.py for the lizard in rust and slag); the goat's bones and movements come from build_anvil_goat.py in Blender. No outside or AI-generated files. They have no voices of their own yet; the toad croaks with the frog's sound.

## December 23 · Rime's story chapters

Eleven sounds from the same tool for the shared ice: ice_ring, ice_sing, lake_crack, ice_turn, ice_thaw, ice_push, ice_stop, camp_bell, lamp_on and the loops ice_slide and skate_glide. Every recording is [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/), read on each page on 23 December 2026; Freesound's high-quality previews. Measured, not heard.

| Recording | Author | Source |
|---|---|---|
| Switch.Lamp.Metallic.Antique.wav | jessepash | https://freesound.org/people/jessepash/sounds/139961/ |
| ice_skitters.wav | mannhawks | https://freesound.org/people/mannhawks/sounds/147894/ |
| IndividualIceCube44-24b.wav | ahill86 | https://freesound.org/people/ahill86/sounds/206160/ |
| Wine Glass Tones | Zott820 | https://freesound.org/people/Zott820/sounds/209581/ |
| IciclesMeltingInRockHollowFeb2014.wav | kvgarlic | https://freesound.org/people/kvgarlic/sounds/217410/ |
| two large cobblestone blocks | jobel0092 | https://freesound.org/people/jobel0092/sounds/268055/ |
| Skating.wav | 13FPanska_Marval_Lukas | https://freesound.org/people/13FPanska_Marval_Lukas/sounds/379329/ |
| Ratchet drill - Unbranded - Tighten | ldezem | https://freesound.org/people/ldezem/sounds/386208/ |
| Stone on frozen lake | hellonyou | https://freesound.org/people/hellonyou/sounds/426852/ |
| Gentle Stream Natural Stream Sound | BurghRecords | https://freesound.org/people/BurghRecords/sounds/446019/ |
| Pressure Plate | proolsen | https://freesound.org/people/proolsen/sounds/466272/ |
| Heavy Stone Push | msavioti | https://freesound.org/people/msavioti/sounds/558254/ |
| Bell, dinner, large, old, clang, various hits, Chris S cottage, summer 03.flac | TRP | https://freesound.org/people/TRP/sounds/574664/ |
| Heavy stone door opens 2 | PostProdDog | https://freesound.org/people/PostProdDog/sounds/578491/ |
| rock hitting icy lake | ultraaxvii | https://freesound.org/people/ultraaxvii/sounds/591152/ |
| Frozen lake freezing again | toban | https://freesound.org/people/toban/sounds/613571/ |
| Standing lamp switch onoff.wav | greatsoundstube | https://freesound.org/people/greatsoundstube/sounds/631539/ |
| Breaking icicles 3 | AugustSandberg | https://freesound.org/people/AugustSandberg/sounds/677717/ |
| Ice - Lake fractures | Vrymaa | https://freesound.org/people/Vrymaa/sounds/737896/ |
| Stone Sliding | qubodup | https://freesound.org/people/qubodup/sounds/743262/ |
| Gas Stove Ignition 3 | C-V | https://freesound.org/people/C-V/sounds/751151/ |
| Ice cube falling in glass 2 | Valerie-Vivegnis | https://freesound.org/people/Valerie-Vivegnis/sounds/837691/ |
| Stone Slab Door Grinding - Heavy Rock Scrape (Mono) | NahuelMartinez | https://freesound.org/people/NahuelMartinez/sounds/844329/ |
| Cast Iron Debris Hit | loganzsound | https://freesound.org/people/loganzsound/sounds/848517/ |
