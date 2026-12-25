# Who does which job (Windows laptop, team/playtest)

Written before a job starts, so nothing is done twice. Only the foreman of the laptop writes here. Branch of each job: `team/playtest-<name>`, from the newest `team/update-one`, pushed when it is ready.
States: running, ready (pushed, tests pass, reviewed), needs work, dropped. "tested" = its own tests passed here in a shared run with ten other branches. "No." is the number in docs/PLAYTEST_TASKS.md on `team/lead`. Last changed 25 December, 16:45 (Central).

| No. | Name | Job | State |
|---|---|---|---|
| 0 | hand-ce28 | 30 minutes by hand on `ce28a6d89` | done: PASS |
| Second | hand-update | Windows build of the newest `team/update-one` (`b1e8dd474`), saving, Gantry, frame rate, flight, 30 minutes by hand | `b1e8dd474`: PASS by hand. `2c7914e1d`: built, starts in 63 s, about three minutes played without a fault, then replaced. `40a4e7d58`: built and unpacked, its first start is running; scripted tests next, by hand as soon as the screen is unlocked |
| A1 | clean-marks | Something new at each "Clean N%" step, the shared part | reviewed and repaired, up to date (`62c07dfcb`), waits for its tests |
| A2 | marks-ochre | Ochre: 21 clean marks | running |
| A3 | roads-ochre | Ochre: surprises along the lamp roads, machine reactions | running |
| B1 | marks-tidewell | Tidewell: something new at each "Clean N%" step | running |
| B2 | marks-rime | Rime: something new at each "Clean N%" step | running |
| B3 | marks-anvil | Anvil: something new at each "Clean N%" step | running |
| A4 | ochre-finds | Ochre: 24 odd finds in the trash | merged by the lead |
| A5 | base-wake | Waking a base, the shared part | first tests failed at six bases; being repaired |
| A10 | tidewell-chess | Tidewell: chess by bottle post, the switch for surprises | merged by the lead |
| A12 | favours-tidewell | Tidewell: eight favours after the story | running |
| A13 | drift-tidewell | Tidewell: things that drift past, and odd catches | running |
| A14 | robot-character | Robots with a character | merged by the lead |
| A16 | anvil-small | Anvil: ten small systems, first half | reviewed and repaired, waits for its tests |
| A17 | anvil-small-two | Anvil: ten small systems, second half | running |
| A18 | anvil-animals | Anvil: goats, jackdaws, kestrels, hares, bats, toads, moths | reviewed and repaired; now fitted to the new animal bodies; tests asked for |
| A19 | collector | The text collector learns the new data files | merged by the lead |
| A20 | sled-again | The hover-sled and Sled Post repairs | merged by the lead |
| A21 | open-branches | The laptop's other open branches | done: all three merged by the lead |
| B23 | fun-verdance | A new thing to do on Verdance | reviewed and repaired (`14adebe61`), waits for its tests |
| own | fun-ochre, fun-tidewell, fun-rime, fun-anvil | One new small thing to do on each planet, none of those in part A or B | all four merged by the lead. More repairs on top wait for their tests: fun-anvil `8b6fb2bb8`, fun-tidewell `ca9373275` |
| own | look-verdance, look-ochre, look-tidewell, look-rime, look-anvil | Richer looks, new files, nothing in the lead's Planet 1 files | Ochre, Rime and Anvil: merged by the lead. Verdance: reviewed and repaired (`d58943ae4`), its test waits. Tidewell: reviewed and repaired (`d2fe5287c`), its tests wait |
| C1 to C6 | words-de, words-es, words-fr, words-ja, words-pt, words-zh | Each language read from beginning to end (the German, French and Japanese branches are called words-de-es, words-fr-pt, words-ja-zh) | merged by the lead |
| C7 to C10 | tale-ochre, tale-tidewell, tale-rime, tale-anvil | Each planet's story in English | all four merged by the lead |
| own | wren-heard | WREN's lines on every planet's route: are they heard? On Tidewell 60 of 71 seem never to play | running |
| C11, own | tale-verdance | Verdance's story, small sentences that are wrong | in review, waits for its tests |
| D8 | bugs-travel | Flying, map, sled, walking on the globe | merged by the lead |
| D9 | bugs-robots | Robots, machines, outposts | merged by the lead |
| D10, D11 | bugs-systems | Prices, research, requests, collection, achievements | merged by the lead |
| D12 | bugs-fauna | Animals and plants | merged by the lead; G6 (room between sleeping animals, arctic fox) comes on top: running |
| D14 | bugs-screens | Controller and keys on every screen, menus | merged by the lead |
| D15 | bugs-story | Films, endings, credits, story steps | merged by the lead |
| E1, E2 | tests-rime | Tests for Rime's bases, tales and job props | running |
| E3, E4 | tests-tidewell | Tests for Tidewell's lost ship and big wind | merged by the lead |
| E5 | tests-anvil | Tests for Anvil's rail yard and casting hall | merged by the lead; more tests on top of it are running |
| E6, E7 | tests-late | Tests for the late works on planets 2 to 5 | merged by the lead |
| E8, E9 | tests-visions | Tests for visions, trinkets, Lumi's bodies, ship pieces | merged by the lead |
| own | tests-gaps | Tests where a fault would hurt a player most | merged by the lead |
| F1, F2 | old-code | Old studies among the live code, digging | merged by the lead |
| F3 | docs-tidy | Papers that tell the truth | pushed, waits for its tests |
| 24 (old) | wip-rest | What is still missing from the `team/wip-*` branches | reviewed (`dc4e775e2`), still needed, tests asked for |
| W4 | frame-costs | What costs time in every frame, read and repaired | merged by the lead |
| B4 | ochre-treasures | Ochre: eight more treasures | eight finds, in review, tests asked for |
| B5 | tidewell-treasures | Tidewell: eight more treasures | running |
| B6 to B9 | visions-ochre, visions-tidewell, visions-rime, visions-anvil | Two more visions on old TVs for each planet | Ochre, Tidewell and Anvil: pushed, in review; Rime: running |
| B10 | evenings-ochre | Ochre: an evening at the robots' own party, with the shared code for B11 to B13 | running |
| B14 | goals-rime | Rime: goals worth following | running |
| B15 | goals-tidewell | Tidewell: goals worth following | running |
| B16 to B18 | base-lines | What Juno says at each base on Ochre, Tidewell and Anvil | 111 lines, in review, tests asked for |
| B19 | road-folk | Friends on the road, on the other planets | eight friends, in review, tests asked for |
| B20 | achievements | Achievements for planets 2 to 5 | pushed, in review, tests asked for |
| B21 | yard-decor | More to build in the yard | pushed, in review, tests asked for |
| B22 | ship-paints | More paints and trims for the ship | merged by the lead; the review goes on |
| D1 | bugs-ochre | Ochre's chapters and jobs, read | four repairs, in review, tests asked for |
| D2, D3 | bugs-tidewell-one, bugs-tidewell-two | Tidewell's chapters, a to l and m to z, read | a to l: merged by the lead; m to z: one repair, in review, tests asked for |
| D4, D5 | bugs-rime-jobs, bugs-rime-rest | Rime's jobs; Rime's tales and the rest, read | both merged by the lead |
| D6 | bugs-anvil | Anvil's chapters and machines, read | eight repairs, in review, tests asked for |
| D7 | bugs-late | The big late works on planets 2 to 5, read | two of four repairs merged by the lead; the other two are reviewed, being brought up to date |
| D13, D16 | hunt-* | Sound and music that never stops; five old notes: still true? (the laptop's other session) | running |
| A15 | night-shift | Anvil: Night shift, a finished chapter that needs its words | pushed, in review, tests asked for |
| F4 | asset-sources | Where every picture, model and sound comes from | pushed (`0371e9804`), in review |
| F5 | planet-six | A guide for whoever builds planet six | running |
| G7, G8 | next-step | The small base card: easier to read, and one clear next step (pictures come with the drawn queue) | merged by the lead |

The laptop's other session finished six repairs, each with a test that failed before and passes after: `team/playtest-hunt-locker-tabs`, `-hunt-launch-pad`, `-hunt-film-under-map`, `-hunt-core-film-still`, `-hunt-radio-look`, `-hunt-nine-climb-down`. They start from `f7eff10b7`. All of them, and more of its hunts, are merged by the lead.
Next: A6 to A9 (after A5), A12, A13 (after A10), A17, A22, B11 to B13 (after B10), G9, G10, then the other G and W jobs through the one drawn queue. A11 and every race belong to `team/races`.
