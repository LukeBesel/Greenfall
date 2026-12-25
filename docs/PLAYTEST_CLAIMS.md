# Who does which job (Windows laptop, team/playtest)

Written before a job starts, so nothing is done twice. Only the foreman of the laptop writes here. Branch of each job: `team/playtest-<name>`, from the newest `team/update-one`, pushed when it is ready.
States: running, ready (pushed, tests pass, reviewed), needs work, dropped. "No." is the number in docs/PLAYTEST_TASKS.md on `team/lead`. Last changed 24 December, 18:00 (Central).

| No. | Name | Job | State |
|---|---|---|---|
| 0 | hand-ce28 | 30 minutes by hand on `ce28a6d89` | done: PASS |
| Second | hand-update | Windows build of the newest `team/update-one` (`b1e8dd474`), saving, Gantry, frame rate, flight, 30 minutes by hand | build is next; by hand: waits for a click on the laptop |
| A1 | clean-marks | Something new at each "Clean N%" step, the shared part | written, waits for its tests |
| A4 | ochre-finds | Ochre: 24 odd finds in the trash | written, waits for its tests |
| A5 | base-wake | Waking a base, the shared part | written, waits for its tests |
| A10 | tidewell-chess | Tidewell: chess by bottle post, the switch for surprises | written, waits for its tests |
| A14 | robot-character | Robots with a character | written, waits for its tests |
| A16 | anvil-small | Anvil: ten small systems, first half | written, waits for its tests |
| A18 | anvil-animals | Anvil: goats, jackdaws, kestrels, hares, bats, toads, moths | written, waits for its tests |
| A19 | collector | The text collector learns the new data files | pushed, not READY: its Python could not be run on this laptop; in review |
| A20 | sled-again | The hover-sled and Sled Post repairs | pushed, waits for its tests |
| A21 | open-branches | The laptop's other open branches | two of three are merged (PR 404, 405), the third is being renewed |
| B23 | fun-verdance | A new thing to do on Verdance | pushed, waits for its tests |
| own | fun-ochre, fun-tidewell, fun-rime, fun-anvil | One new small thing to do on each planet, none of those in part A or B | pushed, waits for its tests |
| own | look-verdance, look-ochre, look-tidewell, look-rime, look-anvil | Richer looks, new files, nothing in the lead's Planet 1 files | pushed, waits for its tests |
| C1 to C6 | words-de, words-es, words-fr, words-ja, words-pt, words-zh | Each language read from beginning to end (the German, French and Japanese branches are called words-de-es, words-fr-pt, words-ja-zh) | pushed, waits for its tests |
| C7 to C10 | tale-ochre, tale-tidewell, tale-rime, tale-anvil | Each planet's story in English | pushed, waits for its tests |
| C11, own | tale-verdance | Verdance's story, small sentences that are wrong | pushed, waits for its tests |
| D8 | bugs-travel | Flying, map, sled, walking on the globe | pushed, waits for its tests |
| D9 | bugs-robots | Robots, machines, outposts | pushed, waits for its tests |
| D10, D11 | bugs-systems | Prices, research, requests, collection, achievements | pushed, waits for its tests |
| D12 | bugs-fauna | Animals and plants | pushed, waits for its tests |
| D14 | bugs-screens | Controller and keys on every screen, menus | pushed, waits for its tests |
| D15 | bugs-story | Films, endings, credits, story steps | pushed, waits for its tests |
| E1, E2 | tests-rime | Tests for Rime's bases, tales and job props | running |
| E3, E4 | tests-tidewell | Tests for Tidewell's lost ship and big wind | running |
| E5 | tests-anvil | Tests for Anvil's rail yard and casting hall | running |
| E6, E7 | tests-late | Tests for the late works on planets 2 to 5 | running |
| E8, E9 | tests-visions | Tests for visions, trinkets, Lumi's bodies, ship pieces | running |
| own | tests-gaps | Tests where a fault would hurt a player most | pushed, waits for its tests |
| F1, F2 | old-code | Old studies among the live code, digging | running |
| F3 | docs-tidy | Papers that tell the truth | pushed, waits for its tests |
| 24 (old) | wip-rest | What is still missing from the `team/wip-*` branches | pushed, waits for its tests |
| W4 | frame-costs | What costs time in every frame, read and repaired | pushed, waits for its tests |

The laptop's other session keeps its own branches `team/playtest-hunt-*` (locker-tabs, launch-pad, film-under-map, core-film-still, radio-look, nine-climb-down).
Next: A2, A3, A6 to A9, A11 to A13, A15, A17, A22, B1 to B22, D1 to D7, D13, D16, F4, F5, then G and W through the one drawn queue.
