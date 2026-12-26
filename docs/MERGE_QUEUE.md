# Merge queue: which pull request waits on what

Kept by the thread "Get finished work into the game". Last changed 24 Dec 2026, 17:40 UTC. GitHub is right where the two differ.

Only the lead pushes `team/lead` and builds the apps. Batches are put together and tested before that. Each batch holds the one before it.

| Batch | Branch | Holds | State |
|---|---|---|---|
| Up to twenty-three | `team/batch-twenty-three` | everything up to PR 318 | in `team/lead` (dc7e5d5a) and in the app |
| Twenty-four | `team/batch-twenty-four` | fifteen fixes from the bug hunt, the new opening rule for Tidewell and Rime | unit set and play-throughs passed. The lead tests it together with `team/looks-four` and pushes both |
| Twenty-five | `team/batch-twenty-five` | twenty-four, `team/looks-four`, PRs 322 (contains 319, 320, 321, 323), 329, 333, 335, 336, 337 | tested, its content is in twenty-six |
| **Twenty-six, the final one** | `team/batch-twenty-six` | everything below | CLOSED on 23 Dec, 23:00 UTC. 08de3fc22 passed the full test set and the save play-throughs, all 48 groups passed on 78f636347. c92ed877f (PR 388 and one number for Anvil's key strip) passed the full test set and 13 affected groups. Only fixes for real bugs still go in **Do not build 08de3fc22 to c92ed877f for Windows: no save reaches the disk there.** Repaired after that, with the other finds of the Windows laptop: the Codex page that could freeze, the skating round on Rime that never ended, the wagon stuck in front of Anvil's engine, three rare quits, the camera robot paid twice, films under Juno's pages |

## In the final batch

`team/lead` 4d873be9b, `team/looks-final`, twenty-five, and PRs 296, 298, 322, 326, 327, 330 to 333, 337, 339, 340, 342 to 350, 352 to 357, 359 to 361, 365, 367, 369, 372, 388, plus the single fixes from "Hunt bugs in the newest game". `docs/FINISHED.md` lists what must be true before the game counts as finished.

## The first update

Lucas, 24 Dec: "Continue making improvements for now." Branch `team/update-one`, draft PR 389, begun from the final version 8d898c5f0. `team/final-candidate` does not change with it.

| In it | What |
|---|---|
| 325 | options that make the game playable for more people |
| 364 | more fun moments on Planet 1 |
| 341 | parcels between the planets |
| 368 | fuller films at 100% |
| 378 to 382 | animals on Verdance, Ochre, Tidewell and Rime |
| 366, 376, `team/bug-hunt-room-in-room` | Rime's fourth chapter and two small faults |
| 362, 363, 351 | Tidewell's big wind, each planet's own weather and its sounds |
| 384 | the rest of the save work. Needs a check on Windows |
| 390 | the starting radio holds the main theme |
| 391 | the crash on Low while a save at Gantry Works loads. Also meant for the final version |
| 392 | the bin's sign goes with its lamp post, a readable yellow line over Lumi |
| 393 | bales sold before the first save no longer look like a damaged save. Lumi's own bales on a robot's back were a second cause, put right here |
| 394 | a round lamp over each robot |
| 395 | trees no longer hide Lumi, drainpipes look like old iron |
| 396 | two hints no longer overlap, a clearer goal at the Depot |
| (here) | the films at 100% make their shaders while the game is in view (`film_shaders` in a planet's preload.json, `ShaderPreheat.film`), build their set undrawn, and no station card lies over them |
| (here) | desert colours for Ochre's animals, a browner rabbit (`coat_gain` in fauna.json, `COAT_GAIN` in fauna_rig.gd) |
| (here) | the travel picture stays until the next planet is built, one title after a landing, a moving bar on the first flight, the resting robot's z clear of its job mark |
| `team/playtest-hunt-*`, `-close-first`, `-esc-under-hint`, `-two-hints` | eleven small repairs from the Dell's bug hunt, each with its own test |
| (here) | animals walk round parked cars, barriers and pipes (`add_long`, `long_thing` in fauna/fauna_space.gd) |
| (here) | the Parts Finder, Seedling and Drip work faster at each level like the other robots; a crew robot that crosses a Recharge Pad drives 40% faster for a while; Verdance's old ending no longer plays on other planets after the true one |
| (here) | Lumi's scoop finds a quarter of the Parts while 5,000 or more lie unspent (docs/PACING.md) |
| 399, 400, 401, 402 | posts, lamps, bare trees, sun hoods and awnings open up where they hide Lumi; the event card shrinks to one line; morning light in the garden deck film |
| 403 | no dead lamp string across the first view after landing at Tank Hill |
| 404 | a new game whose very first save was cut off starts again with CONTINUE; the half file and every older copy stay |
| 405 | on Windows a window taller than the screen is maximized, so its title bar is within reach (1366x768) |
| 406 | the camera treats the machines a player builds, the parked rocket and the crashed pod as walls, so they no longer hide Lumi |
| 407 | Locker: a cabinet paid for at a far base opens, and its tab keys do no harm (the Dell) |
| 408 | Workbench, Launch pad: the upgrade button follows the wallet (the Dell) |
| 409 | Bloom: the Cradle's answer waits until the map and the rocket's list are closed (the Dell) |
| 410 | Bloom Core films: Lumi stands still when they begin (the Dell) |
| 411 | Old radio: a second E during the look at the sky does not leave the lens view on (the Dell) |
| 412 | Engine Nine: E climbs down where the chain has to be hooked (the Dell) |
| 413 | the letters on the town signs have mipmaps (`UITheme.sign_face`), so a small line stays readable from the middle of the yard |
| none | a save skipped when the window loses the focus, because the last one was younger than 10 seconds, follows 2 seconds after that one. Godot gives no word when Windows shuts down, so this save is what the player keeps |
| none | the animals' search for standing room (`FaunaSpace.scan_step`) looks at the clock inside a node's instances and while it sorts out covered perches |
| none | a first save that was only half written: the title says before CONTINUE that the game starts from the beginning (`CradleMode.is_cut_landing`), and so does its card on the Profiles page |
| none | a damaged or lost save goes on from the newest whole copy, the backup or a dated one (`History.choose`). It was always the backup first |
| 414 | right up against a machine the camera stays low and near (Ochre's Fallen Wheel) |
| none | the Dell's read-through of the German, Spanish, French, Japanese and Chinese texts (`team/playtest-words-*`), Portuguese as well. WREN is "he" in every language (`tests/test_wren_is_he.gd`); `ui/telescope_view.gd` takes a share with a space before its sign |
| none | `team/playtest-collector`: the text collector reads the new data files (`tests/test_extract_strings.py` passes) |
| none | `team/playtest-menus-again`: headings over found papers and the pets' coats in the player's language |
| 415 | small discoveries and roadside figures in their true colours, a potato that looks like one |
| 416 | Juno's window opens again with an older save |
| (here) | Ochre after its last base: the dry gardens, the wind organ and the sun mirrors between the lamp roads, and a step to the late works' drawings. Goals on Ochre and Tidewell pay what fits the wallet of their hour |
| (here) | small hitches while walking: where a bird sits on 237 meshes comes with the game (`data/bird_seats.json`, `tools/bird_seats.py`), and the new city's lamps keep their places readable without the graphics card |
| (here) | Anvil's and Rime's films at 100%: their set is drawn unseen, a little at a time, from 95% clean on (`systems/finish_ahead.gd`) |
| (here) | the shadow filter is only told to the engine when it changes (`Settings._set_shadow_filters`): Godot throws away every finished pipeline of the whole game on each such call, also with the value it already has. Every film, flight and loading screen made its shaders again |
| (here) | the loading bar follows the real clock through frames of several seconds; no animal lies down on a street (`FaunaLife.bed_spot`); no "pet the cat" before the cat can be seen; WREN's first line in Chinese keeps his name on the line |
| (here) | Rime's and Anvil's late cleaning goals fit the wallet of their hour, at most a tenth of what was earned there (`pay_least` in route.json, `Goals.reward_of`) |
| 418 | Lumi stays in view at Old Haul Depot and ruined outposts; the haul truck is solid underneath. An older save under the truck or between the panels: Lumi walks out |
| (here) | the unseen set of a film: each view is drawn empty first, then one piece of every kind by itself. On an old Mac Rime's first picture had held the game for 6.7 s |
| 419 | twelve optional races (`docs/RACES.md`). Glass Dunes and Low Tide Lofi are prizes now: who has them keeps them; a scratched copy leaves the CD case, which it would have blocked |
| 420 | the tipped skip at ruined outposts is solid where it lies, and the camera no longer stops inside it |
| 421 | Esc closes only the speed test, not the test and the pause menu under it |
| 422 | an ordinary bale makes at least what the same load makes loose; crews and machines keep their numbers |
| 417 | Mac builds on Intel show the window at once on a first start (build scripts only: `tools/patch_engine_window.sh`; its one commit was taken over, the rest of that branch belongs to team/lead) |
| 423 | before the walk to Garden Row the beam leads to the workbench while the card asks for the Depot |
| 424 | Juno keeps 1.4 m from the play camera, so he no longer fills the edge of the picture in tight places |
| 425 | Lumi is in the picture right after Continue or a flight, also with a wall close behind him |
| Dell, `team/playtest-hunt-shuttle-tip`, 4a84ec29a | Juno mentions the free Crew shuttle once per planet when every robot's place is taken and some have nothing left to do. Taken before it was marked READY: read and tested on Linux by this thread |
| Dell, `team/playtest-hunt-reward-tunes`, cf9d83ce6 | rewards play their little tunes again when the chosen song is out of earshot. Taken before it was marked READY: read and tested on Linux by this thread |
| Dell, `team/playtest-hunt-waltz-slider`, a8eab2d77 | the waltz at town parties and the gramophone window follows the Music slider. Taken before it was marked READY: read and tested on Linux by this thread |
| Dell, `team/playtest-hunt-opening-song`, 377222b93 | the opening film watched again keeps its song while the first CD is on. Taken before it was marked READY: read and tested on Linux by this thread |
| Dell, `team/playtest-hunt-dive-water`, c00b95fc7 | the sea is heard under the water glass on Tidewell. Taken before it was marked READY: read and tested on Linux by this thread |
| Dell, `team/playtest-hunt-pause-sounds`, 6eb465545 | sounds of menus that stop the game are heard every time. Taken before it was marked READY: read and tested on Linux by this thread |
| Dell, `team/playtest-hunt-music-slider`, 10e23fb00 | Music on the first settings page moves the songs too. Taken before it was marked READY: read and tested on Linux by this thread |
| Dell, `team/playtest-hunt-boost-rush`, b7c019772 | the boost's rush of air ends when Lumi sits down at a machine. Taken before it was marked READY: read and tested on Linux by this thread |
| Dell, `team/playtest-hunt-sled-hum`, 3068bc966 | the sled's motor is silent on the still pages after a film. Taken before it was marked READY: read and tested on Linux by this thread |
| Dell, `team/playtest-hunt-loops-left`, 3b169438b | motors and other loops end when their world is left. Taken before it was marked READY: read and tested on Linux by this thread |
| Dell, `team/playtest-hunt-lake-lap`, 1a08e51af | a looping recording played as a single sound comes to an end. Taken before it was marked READY: read and tested on Linux by this thread |
| Dell, `team/playtest-sled-again`, 316533f38 | twenty repairs to getting off the hover-sled and where a called one lands; changed here: the Wend Bridge's deck is asked of the bridge itself (a sled called to its end still landed 2.4 m under it). Taken before it was marked READY: read and tested on Linux by this thread |
| Dell, `team/playtest-sled-post-again`, ddc09f35d | every far base can have a Sled Post of its own. Taken before it was marked READY: read and tested on Linux by this thread |
| Dell, `team/playtest-bugs-fauna`, 0b5d60d66 | animals: circling birds circle, scared flocks land on free ground, nobody runs through walls, the adopted cat lives at her base. Taken before it was marked READY: read and tested on Linux by this thread |
| Dell, `team/playtest-bugs-travel`, b134178b3 | Lumi is lifted out of a pocket on a raised base and never steps out of the rocket inside a statue, a skipped flight leaves the parked sled where it stands, a bale stays on his side of a wall. Taken before it was marked READY: read and tested on Linux by this thread |
| Dell, `team/playtest-bugs-systems`, 698ccdf47 | the Settler set and the Holo Halos work on the round world's robots, two goals ask for what they count, wildlife visits go on after a landing; its words in six languages. Taken before it was marked READY: read and tested on Linux by this thread |
| Dell, `team/playtest-bugs-screens`, cc461ba07 | settings: the look speed shows what you get, a stick button that walks the menus no longer shuts them, long texts scroll at one speed. Taken before it was marked READY: read and tested on Linux by this thread |
| Dell, `team/playtest-bugs-robots`, 8c1c3ef20 | the Parts Finder rides on when its base has nothing left to search, an idle Multibot carries bales, robots with the hiccups stay. Taken before it was marked READY: read and tested on Linux by this thread |
| Dell, `team/playtest-bugs-story`, 13c047143 | parcels: the last look waits for a free screen, the goal card says where to go away from home; films do not start over the map; the town dance ends when Lumi leaves. Taken before it was marked READY: read and tested on Linux by this thread |
| Dell, `team/playtest-key-names`, e7f557d2f | four goal texts name the player's own key instead of E. Taken before it was marked READY: read and tested on Linux by this thread |
| none | three workbench bugs the Dell's bugs-screens branch proved and left open: a double click bought two things, finished rows blamed the money, the map on the D-pad shut the workbench. Repaired in this version, the lead need not do them |
| 426, `team/test-player-bridge`, a60e77313 | the test player no longer gets stuck beside the Wend Bridge (only tools/walk_opening.gd) |
| 427 | Juno's lens glow keeps one mesh instead of making a new one in every frame |
| 428 | the camera keeps Lumi in view in the Bot Bay and at Tern Rocks |
| (here) | films at 100%: Rime's set is laid part by part (`unhurried`), and both films are drawn from start to end while they are prepared (`EVERY_S` in systems/finish_ahead.gd), because lamps that come on in the middle need shaders of their own |
| Dell, `team/playtest-frame-costs` 96f55c94b | less work a frame for robots, Lumi's step, the scales and the ground |
| Dell, `team/playtest-no-digging` 1ffecc1a1, `team/playtest-old-code` 680963f40 | leftovers of digging removed, old code in better places |
| Dell, `team/playtest-tests-gaps` 6c8d88399, `-tests-visions` ffc573187, `-tests-late` 1d128181c, `-tests-tidewell` 8dc6b7608, `-tests-anvil` f5fb4693e | new tests. Changed here: test_scale_look (its own two events fell on one tick), test_tidewell_lost_pieces (hung in GUT), and test_gap_crew_damage is back in, because its fault is repaired |
| (here) | an empty number in an older or damaged save no longer costs every robot and bale after it (`SaveNumbers.fill`) |
| (here) | Verdance's Snow Globe has its own model again: Rime's find had the same kind, now `rime_globe` |
| (here) | loose bales are offered to the haulers with half the work and no more all at once every 3 s (`SphereBales.adopt_loose`) |
| 429 | the races: no freeze at the first sea turtle, a finish line that faces who comes home, no pay for hexes the boat clears, story lines wait until the race is over |
| Dell, `team/playtest-tale-rime` d5a3fdca7 | Rime's story: ten lines put right, ten for Juno |
| (here) | 131 of WREN's story lines on Ochre, Tidewell and Rime are spoken (`"radio": true` in route.json; tests/test_story_lines_are_heard.gd: none before the tower, only the current step's, none in a race) |
| Dell, `team/playtest-fun-ochre` bfef57a92 | the miners' five signs and the tap. Played on foot from a real save with `--ochre-signs-play` |
| Dell, `team/playtest-look-ochre` 174633f7d, `team/playtest-look-anvil` 738265fbe | cacti that flower, sand over the roads, a furrow behind Lumi; lamps that reach the ground, slag that lights its yard and cools |
| #430 `team/calm-climb` 4a163f868, #431 `team/test-player-card` d35de9d37 | the camera climbs in smaller steps behind a tall box; the test player buys the Depot when the card asks |
| Dell, `team/playtest-fun-anvil` b288a56f1 | the ball run at Furnace Row; played on foot from an Anvil save with `--ball-run-play` |
| Dell, `team/playtest-look-rime` 7ea9b48a2 | snow and icicles on ruined bases that melt when they wake, steam from the chimneys, marks in the snow; drawn once in software |
| Dell, `team/playtest-tale-anvil` 31e44d691 | the counting robot's tale holds together, three short chapters up to 100% |
| Dell, `team/playtest-tale-ochre` c68b3c913 | Juno has lines on Ochre's own steps, OH-7 writes a new log up to 100%. Left out: Juno's lines for the steps WREN reads since then |
| Dell, `team/playtest-ochre-finds` 191f4f7d1 | 24 odd finds in Ochre's trash; one Chinese word changed that the game's font lacks |
| 432, 1165d22d2 | Ochre by eye: roads and drifts in their own colour on Low, softer sand sheets, the haul truck out of the office wall |
| (here) | Rime's snow streamers are softer under a low sun |
| Dell, `team/playtest-tale-tidewell` bbb0d5f90 | WREN tells Tidewell's story on up to 100%, with lights in the evening |
| Dell, `team/playtest-fun-tidewell` 04b29591d | the harbour band at North Quay |
| (here) | sand storms on Ochre: shorter, with calm between, a push while walking, a sign and Juno's warning; cleaning robots near Lumi cost less |
| 434, 26aaa1a1a | a light column over a race's next gate, arrows on the ground, a calm sandstorm in Sandstorm Run; put together with the storms: no storm of the planet's own during that race or right after it |
| (here) | late works: the drawings stand free of the haul truck (one was inside it since 432), say the price, are bigger and solid; the card leads to each |
| Dell, `team/playtest-bugs-late` d9a4bb742, `-bugs-tidewell-one` b55cde19f, `-bugs-rime-rest` fa8f816c0, `-bugs-rime-jobs` ccef5b512, `-bugs-travel` f259270b9 | repairs: Lumi is put before the desk when a late work grows round him, no invisible block at the Winter Wheel on Low, E at a job's spot beside the sled, a block in Rime's hall, the black screen at the Borehole after the map, laps with the snowcat, the way out of the rocket. Their new tests fail without them |
| 433, 15fc85106 | Ochre's odd finds keep their colours, white ones no longer glow |
| NOT taken: Dell, `team/playtest-small-screen-again` 6ee1c0c4e and `team/playtest-first-cut-again` 4b1e6ba47 | both repairs are in already (`FirstPicture.fit_screen`, which asks before the first picture; `CradleMode.is_cut_landing`, which the title and the Profiles page ask too). Nothing left to do on them |
| (here) | a heavy piece's buzz no longer holds back the line at the trash bin |
| (here) | storm story on Tidewell: no other find is settled while Lumi lifts one (the log book was found twice, Ruth's lantern never); such saves are set right |
| (here) | after 399 the kit's shader is an include: Tidewell's sea pieces take their light from it again, Low joins the kit's shadows again |
| (here) | animals search for a way less often (young ones without a way to their mother, sleeping birds, dry ground); in a chase the caught one gets a head start |
| (here) | `tests/test_every_test_loads.gd`: a test file that does not load fails the set (GUT only skips it) |
| Dell, `team/playtest-next-step` 583d1d360 | the small card of a base shows only its name while the goal card asks for something elsewhere; letters on it have stronger edges |
| Dell, `team/playtest-tidewell-chess` 4b7ebdf4f | chess by bottle post on Tidewell: twelve bottles, the board at Corran Rig |
| PR 436, `team/races-arrows` de6ad258b | race arrows lie on the ground and on the waves, using the depth picture |
| (here) | Tidewell from base 6 on: a trip at sea stands between every two bases (the mail in four parts, the whale, the mangroves, the lost ferry), each leg of the mail has its own things in the water (`finds` in mail_run.json), bases 9 to 12 cost about a third of the wallet (`far_hub` in homeward.json) |
| PR 435, `team/ochre-dry` 894ee3e16 | Ochre has its own wetness (0.05): dry red ground until its first rain |
| Dell, `team/playtest-fun-rime` 78e5297f6 | five suns of ice outside Rime's home camp; here also seen in the drawn game |
| Dell, `team/playtest-tale-ochre` 4d02c5d59 | the rest of the review: who asks Juno for the way hears the job |
| (here) | travel and arrival: a planet's scripts and land are read in small steps (`PlanetHooks.make_ready`, "scripts" in data/planets/<id>/preload.json), Tidewell's first base too; on a flight one mesh at a time gets its graphics |
| PR 437, `team/animal-looks` af2e21d1f | new bodies for the animals of Verdance, Ochre, Tidewell and Rime; they stand on slabs instead of in them |
| Dell, `team/playtest-robot-character` ae863a7b7 | robots with habits, one trait each and small found things; here a sandcastle instead of the sand heap |
| Dell, `team/playtest-ship-paints` 75090cf43 | six paints and three trims for the rocket, opened by cleaning the later planets |
| PR 438, `team/rime-view` 0373b1283 | places on Rime that hid Lumi from the camera, the view when a save opens beside the rocket, an error in the balloons job |
| Dell, `team/playtest-look-tidewell` 2b947fbb1, then d2fe5287c | white water round Tidewell's piers, wet timber, buoys that bob, lamps mirrored in the evening sea |
| Dell, `team/playtest-look-verdance` d58943ae4 | curtains, flower boxes and chalk drawings where Bellford is clean; here the boxes rest on the windows that are drawn, and the chalk keeps its colours in the sun |
| PR 439, `team/races-last-bend` 627d2004c | Grand Regatta starts and ends in open water |
| Dell, `team/playtest-fun-verdance` 14adebe61 | the old town clock of Bellford and its four lost figures, after the ending |
| PR 441, `team/soft-sea-edges` 143e5f686 | clean and dirty water blend instead of meeting at a straight edge |
| PR 442, `team/anvil-view` e1bf9c8c1 | guard rails on the ore wagons, a carried load that leaves the picture when the camera is inside it, turtles and ducks in the water |
| Dell, `team/playtest-bugs-late` 405043c6c | a hole in the Warm House's high terrace, the hoops of the Long Slide's glass |
| Dell, `team/playtest-bugs-anvil` c42531d77 | eight repairs in Engine Nine and the home light |
| Dell, `team/playtest-bugs-ochre` 7b58e24e4 | the last scene waits for Juno's page, lights before their beam, a tray over the empty pad |
| Dell, `team/playtest-bugs-rime-rest` 64bdaca6d | her note can be read again, ice blocks keep off the fields of The last tracks, the crack on the lake comes back |
| Dell, `team/playtest-bugs-tidewell-two` 28ac44037 | what Lumi lifts on the beach waits for the map to close |
| Dell, `team/playtest-next-step` 3350c1002 | the base card with a hidden HUD and in large letters |
| Dell, `team/playtest-ochre-finds` 9c260298b | a find in the crate is one mesh, two better jokes |
| (here) | later planets: small goals whose reward is nothing beside what came in stay off the card after the story (`Goals.SMALL_CHANGE`) |
| Dell, `team/playtest-ochre-treasures` 5a41b6b74 | eight more things to find on Ochre; here the card's marker for Sam's things leads past them |
| Dell, `team/playtest-visions-tidewell` e6e75935b | two more visions on Tidewell's old TVs, the small turtles and the bell in the fog; here the trodden sand is lighter |
| Dell, `team/playtest-tidewell-treasures` 059c47c94 | eight more things to find on Tidewell, by the shore or on the heights |
| Dell, `team/playtest-visions-ochre` 13680e28a | two more visions on Ochre's old TVs, the first roads and tea by sunlight |
| Dell, `team/playtest-visions-anvil` fc7520fc0 | two more visions on Anvil's old TVs, the first bridge and hands in the sand; here the second one's shader compiles |
| Dell, `team/playtest-road-folk` cb576a314 | two old things on each later planet want a lift to another base; here Ochre's boat and Anvil's bolts wait farther out, where the roads begin |
| Dell, `team/playtest-clean-marks` 62c07dfcb | the shared part for something new in the world at each "Clean N%" step |
| Dell, `team/playtest-marks-rime` 3bc367cba | Rime's 17, the Kettle Cup |
| The lead, `team/lift-dry` (PR 443) | Tidewell's anchor gets off on the Ore Barge's pier, not in the sea |
| Dell, `team/playtest-night-shift` f2deb8c12 | Anvil's third chapter, the Night shift |
| Dell, `team/playtest-achievements` 59166766b | achievements for planets 2 to 5 |
| Dell, `team/playtest-yard-decor` 4b64385e2 | more to build in the yard, made of scrap |
| Dell, `team/playtest-bugs-ochre` 3e9e0492d | the last scene waits for the loading screen, Lumi stands still in both films, the firewood boards with him |
| Dell, `team/playtest-bugs-rime-rest` d7515092e | a frozen moment that gets another place clears the trash there |
| Dell, `team/playtest-tidewell-chess` a12e9c006 | a bale beside the bottle no longer takes the use key |
| Dell, `team/playtest-tidewell-treasures` f37888711 | the painted pictures of the eight finds take less work |
| Dell, `team/playtest-tests-rime` 51b518e14 | tests only: Rime's bases, tales and job props |
| Dell, `team/playtest-tale-verdance` 127c4e338 | story lines on Verdance put right, two more chapter names, what the Settlers want to see first |
| Dell, `team/playtest-anvil-small` b9715af54 | Anvil: a punch clock, 19 landmarks that wake in their own way, the counting robot's sheets, robot of the shift |
| Dell, `team/playtest-anvil-small-two` 8953e8be2 | Anvil: slag bowling and glass curling; the rest of the second half is parked |
| Dell, `team/playtest-bugs-fauna` a441c8c08 | sleeping animals keep apart, the arctic fox is whiter, nothing floats or jumps in Rime's ice |
| Dell, `team/playtest-road-folk` a660d6ab1 | riders by the road stand off the race courses |
| Dell, `team/playtest-bugs-tidewell-two` 22421465c | letters and pages wait until the map or the pause menu is closed |
| Dell, `team/playtest-tests-rime` 37a7e46fd, `team/playtest-anvil-animals` 1d431ecda | tests only |
| Dell, `team/playtest-base-lines` fbe733b11 | Juno has words of his own at all 37 bases of Ochre, Tidewell and Anvil |
| Dell, `team/playtest-evenings-ochre` 2e0335140 | evenings on any planet; Ochre has four, once half of a base is clean |
| The lead, `team/garden` dc7088d8c (PR 444) | the bell over Rime's kettle garden is clear glass |
| The lead, 7b37ca40b (PR 445) | the hint box in the night shift leaves room for the line under it; steel and dark iron on the scrap builds (its version of the colours, not ours) |
| The lead, b967106db (PR 447) | the first lift-off no longer freezes: the rocket is prepared ahead |
| Dell, `team/playtest-base-wake` 9d09f69cb | what a landmark does when its base wakes, the shared part; no planet has data yet |
| Dell, `team/playtest-goals-rime` fd662e917 | 26 goals to follow on Rime after its story |
| Dell, `team/playtest-fun-tidewell` 367205863, `-fun-anvil` a8c6edfba, `-visions-ochre` 4e1b850fb, `-anvil-small-two` b95465ef3 | repairs of the harbour band, the ball run, a vision and Anvil's lanes |
| Dell, `team/playtest-docs-tidy` e0ece6bcd | the documents, tidied |
| PR 440, `team/animals-anvil-looks` 1a0a8bee5 | Anvil's animals with sculpted bodies, goats at Slagback Quarry; the Chinese font was built again for three new signs |
| PR 450, `team/lane-aim` | how to aim at Anvil's bowling and curling lanes is on the prompt |
| Astra, `team/astra-wren-heard` efdce65ff (PR 448) | WREN's and Juno's route lines are spoken on every planet; six translations |
| Astra, `team/astra-icons-missing` 544238899 (PR 449) | the heart, the scoop and other icons that showed a dot |
| Astra, `team/astra-finds-ground` 6a1714156 (PR 451) | tests only: every find stands on the ground |
| Astra, `team/astra-wakes-ochre` e5f27c78d, `-tidewell` ea44cd0e6, `-rime` da9f2d454, `-anvil` f134eff3a (PRs 453, 456, 454, 452) | each base wakes in its own way, with a sentence from Juno |
| Astra, `team/astra-marks-tidewell` f9aa67d89 (PR 457) | Tidewell: something new at each cleaning mark |
| PR 459, `team/lumi-squeeze` 51b3661ad | Lumi strains over a bale and is relieved when it is out |
| The lead, `team/juno-zoom` 9dea202ed, then d010b1b00 (PR 462) | the map zooms in to the ground and on to Lumi; his mark and those of the bases are much smaller |
| Astra, `team/astra-marks-ochre` a8c33ead7 (PR 455) | Ochre: something new at each cleaning mark. Five of the 21 stood in the way of the base or the Museum and were moved |
| Astra, `team/astra-marks-anvil` 2360a8cb3 (PR 458) | the same for Anvil |
| Astra, `team/astra-evenings-tidewell` 89e7fd863, `-rime` 96c5c1c0b, `-anvil` e548eb48c (PRs 460, 461, 463) | four bases on each planet have an evening of their own at half clean |
| Astra, `team/astra-bugs-new-bodies` 3094f7f90 (PR 466) | robots neither talk nor act during a film or a story line |
| Astra, `team/astra-robot-talk` 03fec74b5 (PR 465) | twelve small habits of robots on planets 2 to 5 |
| Astra, `team/astra-goals-tidewell` 72dcea3b9 (PR 464) | Tidewell: goals up to 100% |
| `team/minigames-toss` 6781c1145, `team/minigames-cans` 10c71713 (PRs 446, 468) | Trash Toss and Can Alley |
| `team/first-cd-dune` ec932d6bc (PR 477) | Dune Caravan is the first CD |
| ChatGPT's PRs 467 (f63fc0b1d^), 473, 474, 475, 478, 479, 481, 483, 484, 488 | goals on Ochre and Anvil, checks of goals and names, what a save does not hold, Juno's hints, no late messages after a flight, six favours on Rime, the story read in order, Anvil's home light film, the beam to the last dirty hexes |
| ChatGPT's PRs 485 (767f47a83), 490, 491, 495, 496 | small favours on Tidewell and Anvil, four small things kept over a restart, sixteen more chats, the conveyor looks for bales once a frame. Its directions from 478 stand in "ways" of story.json: Juno gives them only when asked |
| `team/tool-levels` c2ba38440 (PR 476) | higher tool upgrades open with Lumi's level |
| `team/lumi-dance` 51b78b265 (PR 486) | left alone with a song playing, Lumi dances to it |
| `team/astra-film-messages` f563bc929 (PR 489) | messages after a film leave eight seconds between them |
| `team/astra-garden-rests` 854ad6919 (PR 497) | finished gardens cost no work |
| `team/astra-films-stand-still` d19dd440e (PR 498) | robots stand still in every film |
| `team/astra-finds-texts` 75ece4b10 (PR 499) | better words for the finds |
| `team/astra-lines-twice` cd0ff72cd (PR 500) | no line twice |
| `team/astra-pause-safe` 67e022a78 (PR 501) | machines, weather and events wait while a film pauses the game |
| `team/astra-he-everywhere` b8343d99b (PR 502) | WREN, Lumi and Juno are "he" in all languages |
| `team/astra-museum-note-later` f4b6b7b57 (PR 503) | the museum note waits for a quiet minute |
| `team/astra-cd-card-waits` 94c1668a9 (PR 504) | the first CD's card and Lumi's bubble wait for each other |
| `team/astra-late-radio` 2240fb9b4 (PR 505) | WREN notices the last stretches of the cleanup, with the lines of PR 487 |
| `team/astra-quiet-count` faf3e2579 (PR 506) | report: who speaks how often |
| `team/astra-tests-slow` 35c2b5410 (PR 507) | two slow tests jump the clock |
| `team/astra-texts-english` 44535fb5f (PR 508) | plainer English |
| `team/astra-autoplay-bridge` e05970f6e (PR 509) | the test player crosses the Wend Bridge |
| `team/astra-parts-flow` 0b8dd2690 (PR 510) | report: where the Parts go |
| `team/astra-texts-asian` 3b5dca8a2 (PR 511) | clearer Japanese, Chinese and Portuguese |
| `team/astra-long-words` 69ed0131a (PR 512) | shorter labels at 1280x720 |
| `team/astra-bugs-tidewell` b9a1e8012 (PR 513) | the sled can be used beside a job spot with nothing to do |
| `team/astra-texts-german` c946ae559 (PR 514) | clearer German, Spanish and French |
| `team/astra-goal-hands` f67d6b284 (PR 515) | seven Anvil goals the player chooses himself |
| `team/astra-bugs-anvil` e2545b690 (PR 516) | Engine Nine comes back with its wagons |
| `team/astra-find-guide` ef4334b27 (PR 517) | the guide shows the find the card names |
| `team/astra-small-costs` 7aaf99fef (PR 518) | less copying in the crew's tick |
| `team/astra-only-by-colour` f5f6d31aa (PR 519) | map points, clocks and changed keys told apart by shape |
| `team/astra-docs-true` 8afb414d5 (PR 520) | a current start page |
| `team/astra-dead-code` 8ccccde8a (PR 521) | report: unused code |
| `team/astra-anvil-guide-test` d687b9a74 (PR 522) | test for both kinds of Juno's lines |
| `team/astra-quiet-anvil` 5a793587b (PR 523) | more room for WREN on Anvil |
| `team/astra-nothing-as-bool` 76989e737 (PR 525) | no crash while a world's state is missing |
| `team/astra-after-await` 64ac6458e (PR 526) | old work stops when Lumi leaves |
| `team/astra-ways-read` 80a96b610 (PR 527) | Juno's directions match the place |
| `team/astra-empty-answers` 888dd4163 (PR 528) | interrupted yards try again |
| `team/astra-money-lumps` 862dd2636 (PR 529) | report: Anvil's income bursts |
| `team/astra-parts-log` 177f6881d (PR 530) | `--parts-log`: Parts by the minute |
| `team/astra-long-stretches` b55299e15 (PR 531) | report: long percentage goals |
| `team/astra-locked-tools-say` bf6030f42 (PR 532) | what a locked tool needs |
| `team/astra-dots-explained` 31556e4af (PR 533) | the robots' signs in the Codex |
| `team/astra-dance-songs` b2bbb71a6 (PR 534) | every song has a dance |
| `team/astra-quiet-rime-tidewell` a0729f439 (PR 535) | two reminders only when asked |
| `team/astra-empty-screens` 688a51b48 (PR 536) | empty lists say what to do next |
| `team/astra-pad-only` d845b0f6a (PR 537) | report: controller only |
| `team/astra-old-notes` 2e0b99a80 (PR 538) | Rime's thawed water stays clear of plants |
| `team/astra-sound-pairs` 46f63ff17 (PR 539) | report: sounds that start together |
| `team/astra-wind-down` d26dd3ea0 (PR 540) | one quiet idea after a restoration and the credits |
| `team/astra-calm-setting` 480061500 (PR 541) | cameras hold still with reduced motion |
| `team/astra-planet-six` fe5e9e50b (PR 542) | docs/NEW_PLANET.md |
| `team/astra-bugs-rime-end` 6a4c10174 (PR 543) | Ice Run landing counts, the ice hall can be taken back |
| `team/astra-wallet-words` 84435ae9e (PR 544) | what travels with Lumi, said truly |
| `team/astra-radio-more` 4046eb5ef (PR 545) | six news lines a planet |
| `team/astra-juno-repeats-wren` 0170fe7bd (PR 546) | Juno leaves WREN's radio line to him |
| `team/astra-boat-step-off` 44a22fea3 (PR 547) | no stepping off in a boat race |
| `team/astra-news-reader` fa236fbf8 (PR 548) | reads the news in quiet play |
| `team/astra-asides-later` 8f8d0b5cd (PR 549) | the optional line on the four later planets |
| `team/astra-wren-news` 549f37818 (PR 550) | WREN on the crew's work while Lumi was away |
| `team/astra-subtitles-long` 597a9a943 (PR 551) | every line stays up for 15 characters a second |
| `team/astra-first-hour-words` 2f14ebc8d (PR 552) | clearer words in the first hour, and a page of all of them |
| `team/astra-chats-by-place` dabf85978 (PR 553) | ten chats that belong to one landmark |
| `team/astra-achievements-new` d7bec2aa5 (PR 554) | eight awards for games, throws and races |
| `team/astra-place-chat-reader` 6119c99d3 (PR 555) | place chats only at the standing landmark |
| `team/astra-favour-hosts` e1784d53f (PR 556) | the hooks for repairs on Verdance and Ochre |
| `team/astra-favours-verdance` c700b7134 (PR 557) | six small repairs at Verdance's later bases |
| `team/astra-codex-new` f9182b8ed (PR 558) | five codex pages for games, races, weather, evenings and small jobs. Nothing opens them yet |
| `team/astra-number-words` dbb9b6f2c (PR 559) | compact balances round down and prices round up, everywhere |
| `team/astra-repair-prompts` 325751d8e (PR 560) | the repairs on Verdance show the key or button in use |
| `team/astra-codex-discoveries` 83c1c6007 (PR 561) | the Around Town pages open at the first encounter |
| `team/astra-favours-ochre` 31abea8af (PR 562) | six small jobs at Ochre's later bases |
| `team/astra-timers-paused` 4a5c2c4ed (PR 563) | talk, asides and the storm sign wait while the window is away |
| `team/astra-evenings-verdance` 8b25a62e6 (PR 564) | four small closing-time scenes over the bunting. Juno's four old lines and the photo captions stay, they belong to what stands on the table |
| `team/astra-colour-blind` 183e4ecee (PR 565) | shapes beside colours on badges and the command map |
| `team/astra-favours-count` e1148dc83 (PR 566) | one read-only list of finished favours on all planets |
| `team/astra-favours-guide` 34cb5522b (PR 567) | the Goals page shows a favour that is half done, with its next step |
| `team/astra-tidewell-camera` 298c1fe67 (PR 568) | nothing hides Lumi at Saltpan Landing, North Quay and the Ore Barge |
| `team/astra-missing-tests` e477afff5 (PR 569) | ten tests for things a player would notice first |
| `team/astra-save-migration-tests` b1717146a (PR 570) | a small save of every older kind, loaded |
| `team/astra-camera-pads` 7202b63da (PR 571) | what stands between the camera and Lumi at 54 pads, as a test and a table |
| `team/astra-teardown-leaks` e36849eab (PR 572) | builds and model requests of a yard Lumi has left are let go. Changed here: no coroutine that still waits at the end of the game |
| `team/astra-random-same` d60144732 (PR 573) | a robot's wear, a bale's grain and the forecast stay the same after Continue |
| `team/astra-goal-order-late` d38cd3aeb (PR 574) | report on the goals after each planet's story |
| `team/astra-marks-verdance` c0cb8de7b (PR 575) | 22 small flower pots in old things on the benches, one per step of Verdance's cleaning |
| `team/astra-sign-hides-lumi` 2ff35a49c (PR 576) | the camera test covers the nine name signs |
| `team/astra-codex-tone` 9fc68d5e1 (PR 577) | fifteen Codex texts rewritten |
| `team/astra-test-speed` 2e6b0947b (PR 578) | five tests wait for the thing itself, not for seconds |
| `team/astra-focus-order` ec5cc8d18 (PR 579) | controller focus stays on the purchase, the playing disc and the confirmation |
| `team/astra-radio-hidden-words` 423730bec (PR 580) | a list of what the quiet radio strip leaves out (a document) |
| `team/astra-evenings-others` 4c21ae10f (PR 581) | trade signs at eight evening gatherings on Ochre and Rime |
| `team/astra-late-hands` cb920fd7d (PR 582) | a personal goal in three late cleaning stretches (Ochre, Tidewell, Rime) |
| `team/astra-aside-far-favour` fc374ffcd (PR 583) | a quiet goal card mentions a favour waiting at another base |
| `team/astra-one-hand` 84a78fe57 (PR 584) | rebound mouse buttons and Juno's modes by keyboard |
| `team/astra-throw-line-place` 712029422 (PR 585) | what each yard game really unlocks |
| `team/astra-place-chats-two` 3184f5d82 (PR 586) | ten small jokes beside the right landmark |
| `team/astra-missing-tests-two` ccd403ea4 (PR 587) | ten tests for town and wake details |
| `team/astra-favour-rewards-seen` d2edc46cc (PR 588) | what each of the 32 favours gives (a document) |
| `team/astra-chapter-openers` 969a3faec (PR 589) | ten chapter openings with a reason to make the trip |
| `team/astra-wake-camera` 9d1fd20fc (PR 590) | nine base wake cameras raised clear of the buildings, with a test |
| `team/astra-favours-photo` c941267a5 (PR 591) | finished favours are kept in the Codex, one line each |
| `team/astra-quiet-start` 32164f441 (PR 592) | the first five minutes after Continue, measured (a document) |
| `team/astra-songs-know` fe29fe9fd (PR 593) | which song plays where (a document) |
| `team/astra-usb-clue` 13214772b (PR 594) | a read USB clue stays on the locked disc in the CD list |
| `team/astra-race-prize-words` 9608b360a (PR 595) | results of races and yard games show the prize, and how a won move is done |
| `team/astra-favour-last-look` f036c6028 (PR 596) | Verdance's thank-you notes can be read again, last changes at Tank Hill and Lake Light |
| `team/way-back` 46e81b6ad (PR 597) | the lead: the goal card names the nearer way, four first texts, Anvil's home light film only once, Ochre's French sign |
| `team/astra-after-await-two` 8e3e08b16 (PR 598) | waiting steps stop when their screen, world or save is gone |
| `team/astra-long-names` 575a59587 (PR 599) | German and French names that fit their shelves |
| `team/astra-favour-paid-line` a8598fe52 (PR 600) | Tidewell's drawings keep what a favour paid |
| `team/astra-achievement-count` 6809e37e9 (PR 601) | 122 awards by planet and what may block them (a document) |
| `team/astra-yard-guide-words` ee9ca5f88 (PR 602) | six guides in docs/ match the shipped rules |
| `team/astra-upgrade-truth` dc3195d18 (PR 603) | 21 upgrade and research texts say what they do, with an audit |
| `team/astra-yard-game-words` 15c7cad74 (PR 604) | clearer yard game and race words in seven languages |
| `team/astra-building-asides` fca5d8871 (PR 605) | a quiet card points to the first home project that can be paid |
| `team/astra-race-lines` d682bc3c6 (PR 606) | a proposal of lines before and after the races (a document) |
| `team/astra-save-grows` 623752da8 (PR 607) | what a save grows by over a hundred hours (a document) |
| `team/astra-text-numbers` 7a6406498 (PR 608) | numbers in texts match the data, with a test |
| `team/astra-option-words` 9d3a0c2b4 (PR 609) | settings say what the player will notice |
| `team/astra-twice-connected` fb02b11b0 (PR 610) | listeners let go as soon as a visit ends |
| `team/astra-away-words` b93a13359 (PR 611) | the line on coming back names the pay and where to go on |
| `team/astra-own-bale-words` 06bd6656d (PR 612) | WREN says in his welcome that scrap pays less on Tidewell, Rime and Anvil, with the rate; Auto-Sort and two planet facts say what they really do |
| `team/astra-race-lines-in` 6f4b3c5a1 (PR 613) | a short remark from Juno or WREN before and after each race; nothing in the race waits for it |
| `team/astra-letter-over-line` 58db9d0ff (PR 614) | a letter that is still owed waits until the last spoken page is read |
| `team/astra-album-dpad` f2b1c4b7c (PR 615) | Album and Keepsakes can be reached whole with the d-pad; locked photos say how to get them |
| `team/astra-event-end-reason` 6546dfc2a (PR 616) | an event that runs out of time says where it was and why it ended |
| `team/astra-test-names` 2f6a14267 (PR 617) | twenty tests that could not fail now look at what the game does |
| `team/astra-film-words` 771f60879 (PR 618) | report: reading time of every film line in seven languages |
| `team/astra-parts-travel-g181` 9664bb20c (PR 619) | the star map says whether a planet has its own Parts, shares them or starts with none |
| `team/astra-goal-tests-loose` 909d19afe (PR 620) | tests of late goals read the route itself, so a new goal does not break them |
| `team/astra-weather-lines` 2cf4e8881 (PR 621) | one remark by Lumi or Juno for each kind of weather |
| `team/astra-help-calls` c76de6c77 (PR 622) | a robot that waits says why and what helps, also in the crew list |
| `team/astra-scale-receipt` 07c1eaebb (PR 623) | report and test: one bale from the press to the purse on five planets; the price in a list is now rounded up like everywhere else (repair by Claude) |
| `team/astra-weather-turn` a54b5ca8c (PR 624) | weather remarks come once per save, in a quiet moment, while that weather is in the sky |
| `team/astra-glued-words` 6fa336795 (PR 625) | whole sentences for counts of worlds, seeds and picks, and for the soup jars on Rime |
| `team/astra-first-minute-planets` 9171a2c9a (PR 626) | report: the first five minutes on each planet. From it, by Claude: a bin built when Lumi already has the Baler speaks of bales |
| `team/astra-unused-files` 40e9ae69d (PR 627) | report: files nobody uses, traced through ids, imports and names built in code |
| `team/astra-tv-reading-time` 72cf0eaa6 (PR 628) | the old TV holds each picture until its caption can be read |
| `team/astra-rime-between-bases` 3a9c938f5 (PR 629) | plan: what already stands between every two bases on Rime and what the card misses |
| `team/astra-one-word-one-thing` 4ea88a03f (PR 630) | one name for one thing on cards, map and equipment, with docs/GLOSSARY.md |
| `team/astra-calm-check` e5c49e7dc (PR 631) | reduced motion and calm light also hold still in four jobs, Photo Mode and the finds |
| `team/astra-bin-after-flight` 6d08be646 (PR 632) | The new bin says what to do next: empty the chest, press a bale, pick it up or carry it |
| `team/astra-late-favour-order` 356e0da5b (PR 633) | docs/audit/after_story_map.md: what each of the 66 bases still has after its story |
| `team/astra-camera-boards` 01b80c87f (PR 634) | docs/audit/camera_height.md: what hangs low over the walkways |
| `team/astra-tidewell-two-calls` f331d29b5 (PR 635) | Two minutes between an island's request and the call to the works at home |
| `team/astra-anvil-between-bases` 5d9835555 (PR 636) | docs/audit/anvil_between_bases.md |
| `team/astra-rime-leads-early` a760f6878 (PR 637) | Rime, bases 1 to 5: a quiet line on the card names the keepsake that lies there |
| `team/astra-ochre-tidewell-between` a4eba28a9 (PR 638) | docs/audit/ochre_between_bases.md and tidewell_between_bases.md |
| `team/kite-leaves` 84aa11ea2 (PR 639) | The lead: leaves on the kite tree, the reason on the card of an event that ran out |
| `team/astra-rime-leads-late` 9effedfdd (PR 640) | Rime, bases 6 to 11: the same quiet line on the card |
| `team/astra-first-buy-planets` c64164a7a (PR 641) | Planets 2 to 5: Juno says once what to build first, while Lumi stands still |
| `team/astra-return-finds-verdance` d302a5e5a (PR 642) | Three seed tickets on Verdance have a back to read after the first trip to Ochre |
| `team/astra-return-find-reader` cbefdbce8 (PR 643) | Finds that show up only after a planet's story; a finished Museum stays finished |
| `team/astra-return-finds-ochre-tidewell` 126f28154 (PR 644) | Spare Digger Bolt at the Fallen Wheel, Mouse's Lifeboat at Sunk Pier |
| `team/astra-return-finds-rime` da2c63fe7 (PR 645) | Four finds on Rime after its story |
| `team/astra-treasure-tab-count` 54aa79433 (PR 646) | The Keepsakes tab counts the robots' finds too |
| `team/astra-event-clock-sign` 9221a8954 (PR 647) | The event card keeps room for the warning beside its clock, long names wrap |
| `team/astra-extras-shown` 522a62b0e (PR 648) | After a story Juno names the sleeping bases whose crews could use a hand |
| `team/astra-anvil-leads` 79ce6abae (PR 649) | Anvil: a quiet line on the card names one thing at ten bases |
| `team/astra-data-doc` be791d712 (PR 655) | docs/DATA.md: what every data file is for, who reads it and what must not be renamed |
| `team/astra-arrival-lines` e7960629e (PR 657) | twelve landings on planets 2 to 5 name something Lumi can see from the pad |
| `team/astra-papers-read` b6b367dcb (PR 658) | ten letters and notes are shorter, each with one wish of its writer |
| `team/astra-rime-pipe-walk` 063b433c1 (PR 656) | Rime, Pipe Bend: after the wake a walk along the warm pipe to the toast rack, two to three minutes |
| `team/astra-junk-rime` bc42fe6c8 (PR 659) | nine pieces of ice-road salvage in Rime's piles. Drawn beside the old ones: more like Rime, about 20% fewer triangles in the same view |
| `team/astra-junk-ochre` e55c85366 (PR 660) | nine pieces of mining junk for Ochre. The globe named the shared dunes set, so they would never have been seen: `look.junk.pieces` now names Ochre's own |
| `team/astra-junk-tidewell` (PR 661) | nine pieces of harbour salvage for Tidewell's piles on land |
| `team/astra-junk-anvil` (PR 662) | nine pieces of foundry salvage for Anvil's piles |
| `team/astra-landmarks-rime` 2d083ddf3 (PR 663) | equipment of its own for each of Rime's sixteen landmarks. The two calls it asked for are in `rime_bases.gd` and `rime_site.gd`. Drawn at all sixteen bases, frozen and restored |
| `team/astra-landmarks-tidewell` f5f5c7466 (PR 664) | the same for Tidewell's twelve. Its three calls are in `tide_props.gd`. Drawn at all twelve bases, dirty and clean |
| 470, 471, 472 (`team/minigames-tower` 2a7646738 holds all three) | the last three yard games: Gull Drop on Tidewell, Snowball Fight on Rime, Bale Tower on Anvil, each with an unlock and a hat. Played by script with leaving, a flight, a save and a load |
| `team/astra-calm-films` 882d38064 (PR 650) | Flashes and flicker in ten films and wake shows heed the two calm settings |
| `team/astra-ochre-tidewell-leads` 393b5eae2 (PR 651) | The same quiet line on Ochre and Tidewell |
| `team/astra-place-names-grammar` 7305e6e7e (PR 652) | Base names in sentences, six languages; without nine short ones that read worse |
| `team/astra-base-walk` (653) e4fc7e363 | Index of the 66 bases for the walk at Lumi's height | in `team/update-next`; the pictures are still to be made |
| `team/astra-art-sources` (654) cfc6e470f | **Backup of ChatGPT's original art files** (516 files, 227 MB, index in SOURCES.tsv) | complete and safe on its own branch. NOT merged on purpose: every copy of the game would grow by 227 MB. Never delete this branch |
| `team/goal-aside` cef683680 (PR 524, lead) | an optional game or race under Verdance's long cleaning goals |
| `team/minigames-bop` 8dbf87343 (PR 469) | Beetle Bop; its prize lets Lumi glide: a second press in the air, held |
| `team/bot-square` f1d29c21f (PR 492) | the round glow under a robot is as strong as before in OpenGL too, and every kind has one |
| `team/bot-bodies` 869ddd644 (PR 493) | robots near Lumi have a body as wide as they look and go round him, each other and things |
| `team/bot-signs` aa3be8b8a (PR 494) | the new dots over the robots, Lucas's pick |
| `team/bot-square` 4282c654e (PR 480) | the light under a robot no longer shows its square in thick air or on a picture |
| `team/lumi-squeeze` 7d3d646af (PR 459, second part) | Lumi no longer jumps when the bale pops out; the face Lucas picked; four small sounds (Lucas has not heard them yet) |
| `team/currency-planets` 03f2d89df (PR 482) | new pictures for Glass, Salt, Ice and Ingots |
| (here) | every later planet starts from nothing: no money, Parts or robots. Planets landed on from now on have Parts of their own (`own_parts`); older saves keep the shared purse |
| (here) | Juno mentions the Parts Finder once, when it can first be built (`robots/sphere/finder_tip.gd`) |
| (here) | no patches that stand out in the ground: Anvil's heaps and sand (`KitMesh.own_dirt`), Ochre's paving, pools and Bench Cut's wall, Rime's snow heaps (`RimeHubSite.bank_snow`), Tidewell's ore holds, and a ragged edge between clean and dirty hexes |

Known problem of the final version (ce28a6d89), repaired only in this update: on flights to Tidewell, Rime and Anvil the travel picture leaves after a second or two and the screen stays black until the planet is built (26 to 66 s on a MacBook). The landing itself is normal.

Rule from 391: never write `node.layers = x` or `lamp.light_cull_mask = x` on something that already stands in the world. Use `LiveLayers` (`art/live_layers.gd`), or the engine crashes later.

## After the finish

Lucas, 23 Dec: finish the game soon. So these stayed out. What the first update took since is listed above.

| PR | Branch | Why it is out |
|---|---|---|
| none | `team/playtest-saves` (the game open twice on one profile saves over itself) | large, and only with two windows on one computer. Planned for the first update |
| none | the other finds in `docs/PLAYTEST_REPORT.md` of `team/playtest`: Parts of the last minute when the newest save of one planet is damaged, achievement counts for each planet | rare, or with a way out. Planned for the first update |
| 383 | the animals on Anvil | unfinished |
| 370, 371 | Tidewell's extras | unfinished |
| 373 to 375 | Ochre's extras | unfinished |
| 386 | Anvil's extras | draft, English only. Overlaps with the shared systems in the other extras (364, 370, 371, 373 to 375): choose one version of each shared system before any of them is merged |
| idea | Rime late: with the robot limit full, crews rest at finished bases until 90% clean | the player has to start the crew shuttle or send them by hand, else the last bases hardly move (0.01% a minute against 0.1%). Look at a hint, or let crews ride earlier. Pace only |
| idea | walk_travel at Garden Row: once in a while the prompt says "Build here: Workbench", but E picks up a cube lying there | seen three times on test computers, passes when repeated. Not traced; the test sets Lumi down and presses at once, and his prompt is kept for a moment, so it may be the test alone. A player presses E again |
| idea | in the packed app on the 2019 MacBook the first building of the rocket stopped the game once for 11.7 s, and the first start had a stop of 16.5 s | measured once by the second MacBook, 24 Dec. Nothing is lost, the game goes on. Look at what is made for the first time there |
| none | `team/anvil-fun`, `team/anvil-night` (Anvil's third chapter, finished, not translated), `team/base-wake`, `team/clean-marks`, `team/rime-long` | not handed in as finished |
| 328 | `team/faster-tests` | not tested as a whole set. Clash: `tools/check_exit.sh` |
| 338 | `team/old-saves-log` | `docs/QA_LOG.md` only |

## Left over from the Windows laptop (the Dell)

Compared branch by branch on 26 Dec. 103 of its 193 branches are in whole, most others through a newer version. **Its small repairs from 23 Dec (24 sets, `team/playtest-w-*`) were written for a much older state and overlooked until 26 Dec.** Each was compared with today's code first.

| Branch `team/playtest-` | What | State |
|---|---|---|
| w-hints-all, w-yard, w-hud, w-juno, w-move, w-pad-all, w-camp, w-map, w-lang, w-goals, w-nature, w-robots, w-bench-all, w-memory, w-windows-all, hitches | clues and prompts, yards, display, Juno, bales and window focus, controllers, telescope, map, language, counts over the whole journey, plants beside houses, robots' bodies, workbench, memory, Windows mouse and key names | in `team/update-next`. Where today's code already did the same, today's was kept |
| w-extras-all, w-settings-all, w-saves | | only what was missing: no Robot Nursery where no robot can retire; the title's fog after a change of quality; a kept damaged save is only erased after a yes |
| w-extras, menus, w-story-all, w-sound, w-landing | Codex and curiosity counts, screens, films, sounds, first lessons | read: repaired another way since, nothing taken |
| w-window | windows, minimizing | open: needs a check on Windows. Touches `ui/loading_screen.gd` |
| fps-*, w-gpu, load, map | speed on slow computers | open, measured on the old state only |
| visions-rime 76adf14a9 | two more old-TV films on Rime | in `team/update-next`, drawn and looked at |
| roads-ochre f96c7ef6e | surprises along Ochre's lamp roads, six small events, machines that answer | in `team/update-next`, played and looked at |
| drift-tidewell 7f6dfae9a | ten things that drift past Tidewell's islands, fourteen odd catches and their shelf | in `team/update-next`, finished, translated and played |
| anvil-small-two b95465ef3 | the rest of Anvil's second half | in whole since the update's earlier versions, checked commit by commit on 26 Dec |
| goals-tidewell b7f04841c | goals after Tidewell's story | its idea is in, written new for today's list: six more goals, two of them count the odd catches |
| faster-plays 9e72032d4, tests-anvil fb1bee476 | test tools, tests | open |

Windows tests still missing: 30 minutes by hand on anything after b1e8dd474, the flight to Tidewell, the frame rate with a good charger, a third load at Gantry Works, two windows on one save, a bale before the first save. No version after 40a4e7d58 has run on Windows.

## Not to be merged now

| PR | Branch | Waits for |
|---|---|---|
| 269, 274 | `team/fewer-pipelines`, `team/title-still` | the lead's timing of a first start on the Mac. They go in together, never 269 alone. Clash: `systems/shader_warmup.gd` |
| 273 | `team/patched-mac-engine` | not in this batch and not needed by it. In the Mac app since a246f1780 by the coordinator's decision; Lucas informed 24 Dec 03:08Z; undo by reverting PR 273 and building again |
| 324 | `team/trailer` | only trailer and store tools, no clash. Nothing in the game waits for it |
| 254, 180 | `team/gpu-stress-tools`, `team/gpu-light-renderer` | stay drafts (graphics hang on the Intel MacBooks) |
| 195, 187, 265 | `team/simple-keys`, `team/planet-sounds`, `team/cradle-answers` | nothing: their game changes are in `team/lead`, can be closed |
| up to 156 | `game/*`, `ext*/*`, `fable/*` | old, from before 22 Dec. Not looked at by this thread |

The loading screen must keep its look: Lucas likes it as it is. `ui/loading_screen.gd` differs from `team/lead` in three lines that only decide who gets the mouse.

## How a batch is merged

1. Branch from the newest `team/lead`, or from the batch before it. Merge one pull request at a time.
2. Clash in `locale/`: take either side, then run `python3 tools/extract_strings.py`. All six languages must be complete afterwards.
3. Clash in an English sentence: keep the batch's side, then run `python3 tools/polish_words.py`, which puts the better words back.
4. Clash in `tools/words/ready.json`: keep the entries of both sides.
5. Compare `data/planets/anvil/planet.json` with its own branch. Git can merge it into broken JSON without reporting a clash.
6. Run `godot --headless --import --path .` twice, then `tools/run_tests.sh`. Run each failure again alone before calling it a fault.
