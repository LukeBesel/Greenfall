Requested by Lucas

# Eight more things to find on Ochre

Needs a review.

## What is new

Every base of Ochre hides one more thing somebody left behind, under the trash of the corner it belongs to. Each has
an owner, a short note on paper, and one warm line when Lumi picks it up: a thought of his, or a word from Juno.

| Base | What | Why it lies there |
|---|---|---|
| Old Haul Depot | True Weight | the brass weight the truck scale was checked with every morning |
| The Fallen Wheel | Digger Driver's Cushion | from the driver's seat of the big wheel |
| Spring Terraces | Patched Watering Can | mended three times by the dome's gardener |
| Bench Cut | Shell from the Pit Wall | came out of the rock forty metres down |
| Mirror Field | Sundial for Two Suns | made by the mirror fitter, two shadows and two times |
| Truck Stop OH-7 | Lizard's First Dish | the lizard under the bumper drank from it when it was small |
| Slag Dunes | Marbles from the Pour | drops of slag that landed round, with one hole still empty |
| Sun-Glass Flats | Boat for a Glass Sea | built in case the flats turn out to be water |

They are kept, shown and counted like the five that were there: on the Treasures shelf, in the Codex and in the
Museum's case for Ochre (13 things in place of 5). No step, price or letter waits for them. An old save keeps what it
has, reads 5 of 13, and finds the new ones when Lumi comes back to a base.

## Shared files (the same job for Tidewell may need them too)

- `story/treasure_props.gd`: a planet may have a second file of models, `story/things/<planet>_more.gd`. The list
  names `ochre_more` and `tidewell_more` and skips a file that is not there.
- `story/treasures.gd`: a find may have `near` ([x, z] metres from the pad), the corner where its place is looked for
  first. It may have `lumi` or `juno`, one line of small talk after it is kept (`story/banter.gd`, so it waits for a
  quiet moment and is left out when the player has small talk switched off). A find that is new to a save keeps off
  the spots the save already has. Finds without these fields are laid as before.
- `tools/extract_strings.py`: reads `lumi` and `juno` in `treasures.json`.

## Own files

- `data/planets/ochre/treasures.json`: eight entries at the end.
- `story/things/ochre_more.gd`: the eight shapes, in code, each one welded into one mesh per surface and made once.
- `tools/words/new/playtest-ochre-treasures.json`: 32 texts in six languages. The hints use lines that exist already.
- `tests/test_ochre_treasures.gd`: on the real Ochre, with the signs' and side moments' ground taken.
- `docs/ADJUSTING.md`, `docs/planets/OCHRE.md`: the new fields, the list.

## How it was tested

Asked for, no result yet: `test_ochre_treasures`, `test_treasures`, `test_find_everything`, `test_museum_hall`, `test_museum_route`,
`test_crew_finds`, `test_ochre_signs`, `test_one_planet`, `test_planet_files`, `test_every_test_loads`.

## UNTESTED

- Nobody has seen the eight models, on the ground, on the shelf or in the Museum.
- The lines in the running game: when they come, and whether they get in the way of the message above.
- The words in German, Spanish, French, Japanese, Portuguese and Chinese were only read, not checked by the script
  (no Python here).
- Codex pictures (`ui/pictures/codex/treasure_<id>.webp`) are not made. The shelf shows the live model without them.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
