# Who does which job (Windows laptop, team/playtest)

Written before a job starts, so nothing is done twice. Only the foreman of the laptop writes here. Branch of each job: `team/playtest-<name>`, from the newest `team/update-one`, pushed when it is ready.
States: running, ready (pushed, tests pass, reviewed), needs work, dropped. "tested" = its own tests passed here in a shared run with ten other branches. "No." is the number in docs/PLAYTEST_TASKS.md on `team/lead`. Last changed 25 December, 22:18 (Central). **Everything on the laptop is stopped since 22:01 and saved. Rows that say "stopped" are free to take up again.**

| No. | Name | Job | State |
|---|---|---|---|
| 0 | hand-ce28 | 30 minutes by hand on `ce28a6d89` | done: PASS |
| Second | hand-update | Windows build of the newest `team/update-one` (`b1e8dd474`), saving, Gantry, frame rate, flight, 30 minutes by hand | `b1e8dd474`: PASS by hand. `40a4e7d58`: saving and loading pass by script, flight and frame rate still to run, by hand when the screen is unlocked. Next: `9ec6a87cb` |
| A1 | clean-marks | Something new at each "Clean N%" step, the shared part | merged by the lead |
| A2 | marks-ochre | Ochre: 21 clean marks | stopped, not finished, work saved on its branch |
| A3 | roads-ochre | Ochre: surprises along the lamp roads, machine reactions | stopped, not finished, work saved on its branch |
| B1 | marks-tidewell | Tidewell: something new at each "Clean N%" step | fifteen marks pushed (`e37dbc9d8`), in review, tests asked for |
| B2 | marks-rime | Rime: something new at each "Clean N%" step | merged by the lead, tests passed; the review goes on |
| B3 | marks-anvil | Anvil: something new at each "Clean N%" step | stopped, not finished, work saved on its branch |
| A4 | ochre-finds | Ochre: 24 odd finds in the trash | merged by the lead |
| A5 | base-wake | Waking a base, the shared part | shared part done (`9d09f69cb`), tests asked again |
| A10 | tidewell-chess | Tidewell: chess by bottle post, the switch for surprises | merged by the lead; two repairs on top (`a12e9c006`), tests asked again |
| A12 | favours-tidewell | Tidewell: eight favours after the story | stopped, not finished, work saved on its branch |
| A13 | drift-tidewell | Tidewell: things that drift past, and odd catches | stopped, not finished, work saved on its branch |
| A14 | robot-character | Robots with a character | merged by the lead |
| A16 | anvil-small | Anvil: ten small systems, first half | READY |
| A17 | anvil-small-two | Anvil: ten small systems, second half | stopped, not finished, work saved on its branch |
| A18 | anvil-animals | Anvil: goats, jackdaws, kestrels, hares, bats, toads, moths | merged by the lead; checked on the new bodies by reading, no fault (`1d431ecda`), tests asked for |
| A19 | collector | The text collector learns the new data files | merged by the lead |
| A20 | sled-again | The hover-sled and Sled Post repairs | merged by the lead |
| A21 | open-branches | The laptop's other open branches | done: all three merged by the lead |
| B23 | fun-verdance | A new thing to do on Verdance | merged by the lead, tests passed |
| own | fun-ochre, fun-tidewell, fun-rime, fun-anvil | One new small thing to do on each planet, none of those in part A or B | all four merged by the lead. More on top: fun-anvil and fun-tidewell READY |
| own | look-verdance, look-ochre, look-tidewell, look-rime, look-anvil | Richer looks, new files, nothing in the lead's Planet 1 files | all five merged by the lead |
| C1 to C6 | words-de, words-es, words-fr, words-ja, words-pt, words-zh | Each language read from beginning to end (the German, French and Japanese branches are called words-de-es, words-fr-pt, words-ja-zh) | merged by the lead |
| C7 to C10 | tale-ochre, tale-tidewell, tale-rime, tale-anvil | Each planet's story in English | all four merged by the lead |
| own | wren-heard | WREN's lines on every planet's route: are they heard? On Tidewell 60 of 71 seem never to play | stopped, not finished, work saved on its branch |
| C11, own | tale-verdance | Verdance's story, small sentences that are wrong | READY |
| D8 | bugs-travel | Flying, map, sled, walking on the globe | merged by the lead |
| D9 | bugs-robots | Robots, machines, outposts | merged by the lead |
| D10, D11 | bugs-systems | Prices, research, requests, collection, achievements | merged by the lead |
| D12 | bugs-fauna | Animals and plants | merged by the lead; G6 (room between sleeping animals, arctic fox, the beige patch on the ice) is pushed on top (`a441c8c08`), waits for review and tests |
| D14 | bugs-screens | Controller and keys on every screen, menus | merged by the lead |
| D15 | bugs-story | Films, endings, credits, story steps | merged by the lead |
| E1, E2 | tests-rime | Tests for Rime's bases, tales and job props | the test was wrong, not the game; repaired (`51b518e14`), in review |
| E3, E4 | tests-tidewell | Tests for Tidewell's lost ship and big wind | merged by the lead |
| E5 | tests-anvil | Tests for Anvil's rail yard and casting hall | merged by the lead; more tests on top (`fb1bee476`): one failure whose cause is still open |
| E6, E7 | tests-late | Tests for the late works on planets 2 to 5 | merged by the lead |
| E8, E9 | tests-visions | Tests for visions, trinkets, Lumi's bodies, ship pieces | merged by the lead |
| own | tests-gaps | Tests where a fault would hurt a player most | merged by the lead |
| F1, F2 | old-code | Old studies among the live code, digging | merged by the lead |
| F3 | docs-tidy | Papers that tell the truth | READY |
| 24 (old) | wip-rest | What is still missing from the `team/wip-*` branches | repaired (`ffa6635ed`), tests asked again |
| W4 | frame-costs | What costs time in every frame, read and repaired | merged by the lead |
| B4 | ochre-treasures | Ochre: eight more treasures | merged by the lead; the review goes on |
| B5 | tidewell-treasures | Tidewell: eight more treasures | merged by the lead; two small repairs on top (`f37888711`), tests asked for |
| B6 to B9 | visions-ochre, visions-tidewell, visions-rime, visions-anvil | Two more visions on old TVs for each planet | Ochre, Tidewell and Anvil: merged by the lead, the reviews go on; Rime: running |
| B10 | evenings-ochre | Ochre: an evening at the robots' own party, with the shared code for B11 to B13 | shared part and four evenings pushed (`cea2f947f`), in review, tests asked for |
| B14 | goals-rime | Rime: goals worth following | stopped, not finished, work saved on its branch |
| B15 | goals-tidewell | Tidewell: goals worth following | stopped, not finished, work saved on its branch |
| B16 to B18 | base-lines | What Juno says at each base on Ochre, Tidewell and Anvil | reviewed and repaired (`fbe733b11`), tests asked again |
| B19 | road-folk | Friends on the road, on the other planets | merged by the lead; repairs on top (`a660d6ab1`), tests asked again |
| B20 | achievements | Achievements for planets 2 to 5 | reviewed and repaired (`59166766b`), tests asked again |
| B21 | yard-decor | More to build in the yard | reviewed and repaired (`4b64385e2`), tests asked again |
| B22 | ship-paints | More paints and trims for the ship | merged by the lead; the review goes on |
| D1 | bugs-ochre | Ochre's chapters and jobs, read | merged by the lead, tests passed; three repairs on top (`3e9e0492d`), tests asked for |
| D2, D3 | bugs-tidewell-one, bugs-tidewell-two | Tidewell's chapters, a to l and m to z, read | both merged by the lead, tests passed; one repair for Tidewell and Rime on top (`22421465c`), tests asked for |
| D4, D5 | bugs-rime-jobs, bugs-rime-rest | Rime's jobs; Rime's tales and the rest, read | both merged by the lead, tests passed; one small repair on top (`d7515092e`), tests asked for |
| D6 | bugs-anvil | Anvil's chapters and machines, read | merged by the lead; one open question about an engine left far away |
| D7 | bugs-late | The big late works on planets 2 to 5, read | merged by the lead, tests passed |
| D13 | hunt-* | Sound and music that never stops; five old notes: still true? (the laptop's other session) | eleven merged by the lead; the session that had them stands still |
| A15 | night-shift | Anvil: Night shift, a finished chapter that needs its words | in review; 214 of 215 tests passed, the one failure is being looked at |
| F4 | asset-sources | Where every picture, model and sound comes from | pushed (`0371e9804`), in review |
| F5 | planet-six | A guide for whoever builds planet six | guide written (`d3d740ec3`), in review |
| G7, G8 | next-step | The small base card: easier to read, and one clear next step (pictures come with the drawn queue) | merged by the lead |
| A22 | faster-plays | Faster play-throughs, and Anvil's train (test tools) | stopped, not finished, work saved on its branch |
| D16 | old-notes | Five old notes: still true? (taken over from the session that stands still) | stopped, not finished, work saved on its branch |
| own | icons-missing | Pictures the game asks for by name but never draws ("heart", "scoop" show only a dot) | stopped, not finished, work saved on its branch |
| own | bugs-rime-end | Bug hunt in what is new since `40a4e7d58`: Rime's last chapter, the bobsled run, the hall's card, the first stage of the Ice Run | stopped, not finished, work saved on its branch |
| own | bugs-new-bodies | Bug hunt in what is new since `40a4e7d58`: sculpted animals, robots with a character, rocket paints, what is made ready before it is seen | stopped, not finished, work saved on its branch |
| own | finds-ground | Every find on every planet stands on the ground and can be reached: a test, and repairs | stopped, not finished, work saved on its branch |
| own | find-guide | The marker leads to the find that is asked for, not to any find of that base; WREN's lines at finds that start by walking up | stopped, not finished, work saved on its branch |
| own | films-stand-still | Lumi slides on from a boost or the sled while a film plays, on Verdance, Tidewell, Rime and Anvil (Ochre is repaired) | stopped, not finished, work saved on its branch |
| A6 | wakes-ochre | Ochre: every base wakes in its own way, with a sentence from Juno | stopped, not finished, work saved on its branch |
| A7 | wakes-tidewell | Tidewell: every base wakes in its own way, with a sentence from Juno | stopped, not finished, work saved on its branch |
| A8 | wakes-rime | Rime: every base wakes in its own way, with a sentence from Juno | stopped, not finished, work saved on its branch |
| A9 | wakes-anvil | Anvil: sentences only, because its 19 landmarks have shows of their own in `anvil-small` | stopped, not finished, work saved on its branch |
| B11 | evenings-tidewell | Tidewell: four of its bases have an evening of their own when they are half clean | stopped, not finished, work saved on its branch |
| B12 | evenings-rime | Rime: the same | stopped, not finished, work saved on its branch |
| B13 | evenings-anvil | Anvil: the same | stopped, not finished, work saved on its branch |

The laptop's other session finished six repairs, each with a test that failed before and passes after: `team/playtest-hunt-locker-tabs`, `-hunt-launch-pad`, `-hunt-film-under-map`, `-hunt-core-film-still`, `-hunt-radio-look`, `-hunt-nine-climb-down`. They start from `f7eff10b7`. All of them, and more of its hunts, are merged by the lead.
Next: G9, G10, then the other G and W jobs through the one drawn queue. A11 and every race belong to `team/races`.
