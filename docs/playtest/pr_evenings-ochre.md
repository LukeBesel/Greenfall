Requested by Lucas

**Not ready yet: the shared code only. Ochre's four evenings follow on this branch. Needs a review.**

# Evenings on every planet

On Verdance a finished town celebrates with its crew (`data/town_evenings.json`). Now any planet can have such evenings for some of
its bases: it needs one file of its own, and a script when its evenings look different. How: `docs/EVENINGS.md`.

## What changed

Outside this job's own files:

- `story/town_evenings.gd`: reads the planet's own file, asks the planet's script, and finds level free ground also on bases with
  ground of their own (dunes, drifts, decks).
- `planet/sites/hub_purpose.gd`: three lines that asked for Verdance by name now ask whether the planet has evenings.
- `scenes/slice_orbit.gd`: the evenings are hosted on every planet that has some.
- `core/planet_files.gd` (a comment), `tools/extract_strings.py` and `tests/test_extract_strings.py`: the new file and its texts.
- `docs/ADJUSTING.md`, `docs/README.md`: links.

New: `story/evening_act.gd` (how one evening looks; as it stands, Verdance's), `docs/EVENINGS.md`, `tests/test_planet_evenings.gd`.

Verdance keeps its places, numbers, words and looks. One thing is new there too: the crew does not call and E does not start the
party while a race or its result is on screen.

No party in a storm (the new wind storms, Ochre only so far): from the first word of it until it has blown over, robots and table go
in, nobody calls and E does nothing. A dance that has begun is danced to its end.

## How tested

Nothing has run yet. `tests/test_planet_evenings.gd` and `tests/test_fun_parties.gd` are asked for together with Ochre's evenings.

## UNTESTED

Everything above, in the drawn game too.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
