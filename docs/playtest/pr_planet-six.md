Requested by Lucas. Job F5: a guide for whoever builds planet six.

READY apart from the test run: the tests are asked for, no result yet. Reviewed by a second helper (see "What the review changed").

## What was wrong in `docs/NEW_PLANET.md`

- It sent the reader into the shared data files. Since the split every planet has a folder, `data/planets/<id>/`, which it named only near the end and with 8 of its 19 kinds of files.
- Steps that no longer fit: a planet of models "can go without `hubs[]`" (every site needs its entry), lines per base in `goal_reasons.by_planet` (gone), the old way of translating, a render script and a lock that do not exist, "what still assumes Verdance" with line numbers from November.
- `core/planet_look.gd` sends the reader to "Step 4b", which was not there.
- Nothing about jobs, films, visions, treasures, finds, museum, races, late works, parcels, preload lists, or the scripts that list the planets.

## What is new

- `docs/NEW_PLANET.md`, written again in the order of the work: the smallest planet that runs, ten steps, every list that names the planets, what is easy to forget, what costs frame time, the tests a new planet must pass. Prices, hubs, music and the museum are not repeated: it points to ADJUSTING, BALANCE, PACING, RACES and the other papers.
- `tests/test_new_planet_guide.gd`: every file, class, function, key, switch, test and heading named in the guide must exist. It also fails when a new script or data file lists the planets, or a new kind of file appears in a planet's folder, and the guide does not name it. The smallest planet in the guide goes through `PlanetCfg.problems`. No game code is changed.

For other branches: whoever adds such a list or file adds one line to the guide. The failure says where.

## What the review changed

- Three gaps in the guide: junk of a planet's own is never read without `junk.biome`; the id must also be in `JSON_RULES` of `tools/extract_strings.py`, or the planet's words for Verdance's things are never translated; where the block of the smallest planet goes, and that a new copy of the project is imported first.
- The test's messages now hold the very line to copy into the guide, and say in which table.
- Still to come: some open branches bring a new kind of file, `evenings.json`, in a planet's folder. When one of them is merged the test asks for one line in the table of step 1.

## Tests

- Asked for on this branch: `test_new_planet_guide`, `test_planet_data`, `test_planet_files`, `test_every_test_loads`. No result yet.
- A stand-in script with the same rules read the guide against this branch: no wrong name left.

## UNTESTED

- The smallest planet was not started in the game. Its block follows Testworld's.
- The numbers on frame time come from `docs/PERFORMANCE.md`; nothing was measured again.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
