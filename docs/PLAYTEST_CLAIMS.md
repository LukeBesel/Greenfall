# Who does which job (Windows laptop, team/playtest)

Written before a job starts, so nothing is done twice. Branch of each job: `team/playtest-<name>`, from the newest `team/update-one`, pushed when it is ready.
States: running, ready (pushed, tests pass, reviewed), needs work, dropped. Last changed 24 December, 17:10 (Central), first wave, base `5b6278d4a`.

| Name | Job | Files it owns | State |
|---|---|---|---|
| hand-ce28 | 30 minutes by hand on `ce28a6d89`, verdict | none | running |
| hand-update | Windows build of the newest update-one, saving, 30 minutes by hand, verdict | none | next |
| fun-verdance | A new thing to do in Bellford's streets | new files in story/, its line in planet/planets/verdance/hooks.gd | running |
| fun-ochre | A new thing to do on Ochre | new files in planet/planets/ochre/, its hooks.gd | running |
| fun-tidewell | A new thing to do on Tidewell | new files in planet/planets/tidewell/, its hooks.gd | running |
| fun-rime | A new thing to do on Rime | new files in planet/planets/rime/, its hooks.gd | running |
| fun-anvil | A new thing to do on Anvil | new files in planet/planets/anvil/, its hooks.gd | running |
| tale-verdance | Story and texts of Verdance, read as a player | data/ story files of Verdance | running |
| tale-ochre | Story and texts of Ochre | data/planets/ochre/ | running |
| tale-tidewell | Story and texts of Tidewell | data/planets/tidewell/ | running |
| tale-rime | Story and texts of Rime | data/planets/rime/ | running |
| tale-anvil | Story and texts of Anvil | data/planets/anvil/ | running |
| look-verdance | Bellford's streets look richer | art/kit/ for streets, its shaders | running |
| look-ochre | Ochre looks richer | the looks files of planet/planets/ochre/ | running |
| look-tidewell | Tidewell looks richer | the looks files of planet/planets/tidewell/ | running |
| look-rime | Rime looks richer | the looks files of planet/planets/rime/ | running |
| look-anvil | Anvil looks richer | the looks files of planet/planets/anvil/ | running |
| bugs-robots | Bug hunt: robots, crews, machines | robots/, systems/camp/ | running |
| bugs-fauna | Bug hunt: animals and plants | fauna/, plants/ | running |
| bugs-screens | Bug hunt: menus and screens | ui/ (not the loading screen) | running |
| bugs-story | Bug hunt: story steps, films, goals | story/ (existing files) | running |
| bugs-systems | Bug hunt: shop, research, contracts, events, collection | systems/ (existing files) | running |
| bugs-travel | Bug hunt: map, rockets, sled, changing planets | planet/ (not planet/planets/), player/ | running |
| words-de, -es, -fr, -ja, -pt, -zh | Each language read as a native player | its own locale/ file | running |
| tests-gaps | Tests for parts that have none | new files in tests/ | running |
| docs-tidy | Documents that no longer match the game | docs/ (not the report, tasks, claims) | running |
| wip-rest | What is still missing from the `team/wip-*` branches | decided per branch, one small branch each | running |
| frame-costs | What costs time in every frame, read and repaired | named in its text | running |

The laptop's other session keeps its own branches `team/playtest-hunt-*` (locker-tabs, launch-pad, film-under-map, core-film-still, radio-look, nine-climb-down).
