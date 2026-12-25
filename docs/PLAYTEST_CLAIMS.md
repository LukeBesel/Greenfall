# Who does which job (Windows laptop, team/playtest)

Written before a job starts, so nothing is done twice. Only the foreman of the laptop writes here. Branch of each job: `team/playtest-<name>`, from the newest `team/update-one`, pushed when it is ready.
States: running, ready (pushed, tests pass, reviewed), needs work, dropped. "tested" = its own tests passed here in a shared run with ten other branches. "No." is the number in docs/PLAYTEST_TASKS.md on `team/lead`. Last changed 25 December, 02:15 (Central).

| No. | Name | Job | State |
|---|---|---|---|
| 0 | hand-ce28 | 30 minutes by hand on `ce28a6d89` | done: PASS |
| Second | hand-update | Windows build of the newest `team/update-one` (`b1e8dd474`), saving, Gantry, frame rate, flight, 30 minutes by hand | `b1e8dd474`: PASS by hand (25 December). `406a3e753`: the build is first in the queue, then all scripted tests, then by hand |
| A1 | clean-marks | Something new at each "Clean N%" step, the shared part | tested (129), in review |
| A4 | ochre-finds | Ochre: 24 odd finds in the trash | in review, waits for its tests |
| A5 | base-wake | Waking a base, the shared part | in review, waits for its tests |
| A10 | tidewell-chess | Tidewell: chess by bottle post, the switch for surprises | in review, waits for its tests |
| A14 | robot-character | Robots with a character | 125 of 126 pass, the last one (a time limit) is repaired and waits for its test |
| A16 | anvil-small | Anvil: ten small systems, first half | in review, waits for its tests |
| A18 | anvil-animals | Anvil: goats, jackdaws, kestrels, hares, bats, toads, moths | in review, waits for its tests |
| A19 | collector | The text collector learns the new data files | merged by the lead |
| A20 | sled-again | The hover-sled and Sled Post repairs | sled: 284 of 286 pass, the last fault is repaired and waits for its test; Sled Post: tested (243, one failure from a German word of another branch); both reviewed, wait for their tests |
| A21 | open-branches | The laptop's other open branches | done: all three merged by the lead |
| B23 | fun-verdance | A new thing to do on Verdance | pushed, waits for its tests |
| own | fun-ochre, fun-tidewell, fun-rime, fun-anvil | One new small thing to do on each planet, none of those in part A or B | Ochre: reviewed, waits for its second run. Anvil: tested, in review. Rime: does not load at 83516a8c9, repaired in 78e5297f6, waits for its test. Tidewell: waits for its tests |
| own | look-verdance, look-ochre, look-tidewell, look-rime, look-anvil | Richer looks, new files, nothing in the lead's Planet 1 files | Anvil: tested, in review. Ochre: in review. Rime: reviewed and repaired, waits for its test. Verdance: its test is repaired and waits for its run. Tidewell: waits for its tests |
| C1 to C6 | words-de, words-es, words-fr, words-ja, words-pt, words-zh | Each language read from beginning to end (the German, French and Japanese branches are called words-de-es, words-fr-pt, words-ja-zh) | in the hands of "Put together the first update"; nothing more from here |
| C7 to C10 | tale-ochre, tale-tidewell, tale-rime, tale-anvil | Each planet's story in English | Rime: tested (297), reviewed, two runs still to come. Ochre, Tidewell, Anvil: repaired after their tests, wait for the second run |
| C11, own | tale-verdance | Verdance's story, small sentences that are wrong | in review, waits for its tests |
| D8 | bugs-travel | Flying, map, sled, walking on the globe | tested (139 and 57), one repair more waits for its test, in review |
| D9 | bugs-robots | Robots, machines, outposts | in review, waits for its tests |
| D10, D11 | bugs-systems | Prices, research, requests, collection, achievements | in review, waits for its tests |
| D12 | bugs-fauna | Animals and plants | tested (119), in review |
| D14 | bugs-screens | Controller and keys on every screen, menus | in review, waits for its tests |
| D15 | bugs-story | Films, endings, credits, story steps | pushed, waits for its tests |
| E1, E2 | tests-rime | Tests for Rime's bases, tales and job props | running |
| E3, E4 | tests-tidewell | Tests for Tidewell's lost ship and big wind | running |
| E5 | tests-anvil | Tests for Anvil's rail yard and casting hall | running |
| E6, E7 | tests-late | Tests for the late works on planets 2 to 5 | running |
| E8, E9 | tests-visions | Tests for visions, trinkets, Lumi's bodies, ship pieces | running |
| own | tests-gaps | Tests where a fault would hurt a player most | 28 of 29 pass, the last test is left out until the fault it shows is repaired |
| F1, F2 | old-code | Old studies among the live code, digging | running |
| F3 | docs-tidy | Papers that tell the truth | pushed, waits for its tests |
| 24 (old) | wip-rest | What is still missing from the `team/wip-*` branches | tested (50), the last repairs are in review and wait for their test |
| W4 | frame-costs | What costs time in every frame, read and repaired | pushed, waits for its tests |
| B4 | ochre-treasures | Ochre: eight more treasures | running |
| B5 | tidewell-treasures | Tidewell: eight more treasures | running |
| B6 to B9 | visions-ochre, visions-tidewell, visions-rime, visions-anvil | Two more visions on old TVs for each planet | running |
| B10 | evenings-ochre | Ochre: an evening at the robots' own party, with the shared code for B11 to B13 | running |
| B14 | goals-rime | Rime: goals worth following | running |
| B15 | goals-tidewell | Tidewell: goals worth following | running |
| B16 to B18 | base-lines | What Juno says at each base on Ochre, Tidewell and Anvil | running |
| B19 | road-folk | Friends on the road, on the other planets | running |
| B20 | achievements | Achievements for planets 2 to 5 | running |
| B21 | yard-decor | More to build in the yard | running |
| B22 | ship-paints | More paints and trims for the ship | running |
| D1 | bugs-ochre | Ochre's chapters and jobs, read | running |
| D2, D3 | bugs-tidewell-one, bugs-tidewell-two | Tidewell's chapters, a to l and m to z, read | running |
| D4, D5 | bugs-rime-jobs, bugs-rime-rest | Rime's jobs; Rime's tales and the rest, read | running |
| D6 | bugs-anvil | Anvil's chapters and machines, read | running |
| D7 | bugs-late | The big late works on planets 2 to 5, read | running |
| D13, D16 | hunt-* | Sound and music that never stops; five old notes: still true? (the laptop's other session) | running |
| A15 | night-shift | Anvil: Night shift, a finished chapter that needs its words | running |
| F4 | asset-sources | Where every picture, model and sound comes from | running |
| F5 | planet-six | A guide for whoever builds planet six | running |
| G7, G8 | next-step | The small base card: easier to read, and one clear next step (pictures come with the drawn queue) | running |

The laptop's other session finished six repairs, each with a test that failed before and passes after: `team/playtest-hunt-locker-tabs`, `-hunt-launch-pad`, `-hunt-film-under-map`, `-hunt-core-film-still`, `-hunt-radio-look`, `-hunt-nine-climb-down`. They start from `f7eff10b7` and are untested by hand and in an exported game.
Next: A2, A3 and B1 to B3 (after A1), A6 to A9 (after A5), A12, A13 (after A10), A17, A22, B11 to B13 (after B10), G6, G9, G10, then the other G and W jobs through the one drawn queue. A11 and every race belong to `team/races`.
