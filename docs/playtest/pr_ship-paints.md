Requested by Lucas

**State: needs a review.** Job B22: more paints and trims for the ship.

## What is new

Six paints and three trims for the rocket, in the Locker under Rocket. Each opens once its planet is clean enough, stays open on every world, and has a colour that belongs to that planet.

| Look | Planet | Opens at | Colour |
|---|---|---|---|
| Sand in Everything (paint) | Ochre | 5% clean | dune sand |
| Overdue Oasis (trim) | Ochre | 15% | the teal of its spring |
| Wet Paint (paint) | Tidewell | 5% | sea blue |
| Kelp Wanted (paint) | Tidewell | 15% | dark kelp green |
| Brain Freeze (paint) | Rime | 3% | pale ice blue |
| Borrowed Aurora (trim) | Rime | 8% | the green of the northern lights |
| Rust, on Purpose (paint) | Anvil | 4% | rust |
| Still Hot (trim) | Anvil | 12% | ember red |
| Very Clean Soot (paint) | Anvil | 30% | warm black |

- They are free. No price, route or pace changes. Rime's marks are lower because its way onward opens at 10%.
- When one opens, the radio says it once: "New at the Locker for your rocket: Wet Paint." Nothing is said while no Locker stands.
- The line under the list tells how to get the next one. It said "A better rocket brings more looks." and still does while a rocket tier is missing. After that: "Clean 5% of Ochre for the next look.", or before the landing "Every planet has a color of its own for your rocket."

## What changed

- `data/ship_style.json`: the nine looks, at the end of their lists, with the new rule `unlock: {planet, clean}`.
- `systems/ship_style.gd`: the rule, the line for the radio, the line under the list. It reads the best clean share in the profile, which never goes down.
- `ui/locker_editors.gd`: takes the line under the list from there.
- `ui/locker_list.gd`: with twelve paints the list is longer than the page. It now opens at the worn look, and the line under the last row comes into view with that row, so a controller sees it too. This also holds for the Bots page.
- `systems/homeward_director.gd` (outside this job's files): three lines in `record_survey` for the radio.
- `scenes/ship_preview.gd`: the views `paints` and `trims` show the new looks side by side.
- `docs/ADJUSTING.md`: one row. `tools/words/new/playtest-ship-paints.json`: 12 texts in six languages. `locale/` is not in this branch.
- Tests: `tests/test_ship_paints.gd` is new; `tests/test_ui6.gd` counts 12 paints and 6 trims.

## Where the choice lives

- Stored in `flags.ship_style` of each save, and carried between planets by the Locker's part of the profile (`systems/locker_items.gd`). Nothing in the format changed.
- Drawn by `ShipModel` alone. The ship on its pad, short flights, the loading flight, the system map and the Locker's preview all build their materials from it.

## A start without this branch

Read in the code of `team/update-one`, not run in an old build: a save that wears one of the new looks loads. The ship shows its own first colours (pearl, tangerine), no row is marked as worn, and another look can be chosen. The name stays in the save, so a version with this branch shows the paint again. The old code keeps a look with the unknown rule `{planet, clean}` hidden.

## How it was tested

**Tests asked for, no result yet.** `test_ship_paints`, `test_ui6`, `test_locker_interface`, `test_locker_rewards`, `test_locker_fit`, `test_homeward`, `test_planet_hooks`.

The new tests: each look opens on its own planet and not just before; it is on the hull's surface on the pad, on boarding and in the loading flight; it stays after a save and load and on another planet; an unknown look falls back and is kept; the radio says it once; a controller reaches every row; the names fit their rows in all six languages at 1280x720 with the interface at 150%.

## To look at it in the drawn game

- All nine on the ship: `godot --path . res://scenes/ship_preview.tscn -- --ship-view=paints --out=paints`, then the same with `trims`.
- In the Locker: `-- --fresh --orbit --no-intro --open-planets --planet-start=tidewell --drive=5 --home-pct=ochre:0.5,tidewell:0.5,rime:0.5,anvil:0.5 --open-locker=rocket`.

## UNTESTED

- No picture was looked at yet, so the job's "shows on the ship in a picture" is open: the colours in the light of each planet, above all Very Clean Soot at night.
- The Locker with a real controller.
- The translations were written by an AI. No native speaker has read them.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
