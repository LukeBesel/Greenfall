Requested by Lucas

**Needs a review. Tests are asked for, no result yet.**

# Evenings on every planet, and Ochre's four

On Verdance a finished town celebrates with its crew (`data/town_evenings.json`). Now any planet can have such evenings for some of
its bases: it needs one file of its own, and a script when its evenings look different. How: `docs/EVENINGS.md`.

Ochre is the first. Once half of a base's land is clean, its crew waits for Lumi:

- **Bench Cut**: the wind never stops there, so they made kites. Everybody has one on their head, and one is Lumi's.
- **Mirror Field**: a ball glued together from broken mirrors. Lumi turns a mirror to it, and spots of light go round while they dance.
- **Truck Stop OH-7**: a film on a bedsheet, about a truck and a lizard who wants a ride. Lumi starts it.
- **Slag Dunes**: eight bars of slag glass, a crew that plays with its heads, and Lumi conducts.

The kite rack, the ball, the screen and the glass stay, with a photo. Each comes once. It pays what a party on Verdance pays; no goal
or stat counts it, and nothing presses for time.

No party in a storm (the new wind storms): from the first word of it until it has blown over, robots and table go in, nobody calls and
E does nothing. A song that has begun is played to its end.

## What changed

Outside this job's own files:

- `story/town_evenings.gd`: reads the planet's own file, asks the planet's script, and finds level free ground also on bases with
  ground of their own (dunes, drifts, decks).
- `story/town_evening_props.gd`: the photo on its post, the table and the camera are functions of their own now; Verdance's look the same.
- `planet/sites/hub_purpose.gd`: three lines that asked for Verdance by name now ask whether the planet has evenings.
- `scenes/slice_orbit.gd`: the evenings are hosted on every planet that has some.
- `planet/planets/ochre/sites.gd`: the ground for an evening is level and nothing is strewn on it. No random number is drawn
  differently, so the rest of each base stays as it was.
- `core/planet_files.gd` (a comment), `tools/extract_strings.py` and `tests/test_extract_strings.py`, `tests/test_planet_files.gd`:
  the new file and its texts.
- `docs/ADJUSTING.md`, `docs/README.md`: a line each.

New: `story/evening_act.gd` (how one evening looks; as it stands, Verdance's), `data/planets/ochre/evenings.json`,
`planet/planets/ochre/evenings.gd`, `docs/EVENINGS.md`, `tests/test_planet_evenings.gd`, `tests/test_ochre_evenings.gd`, the words in
six languages.

Verdance keeps its places, numbers, words and looks. One thing is new there too: the crew does not call and E does not start the
party while a race or its result is on screen.

## How tested

Asked for, no result yet: `test_planet_evenings`, `test_ochre_evenings`, `test_fun_parties`, `test_planet_files`, `test_planet_words`,
`test_hub_plan`, `test_ochre_base_in_steps`, `test_planet_ochre`, `test_surprises`, `test_town_clock`.

Look at one: `-- --fresh --orbit --no-intro --orbit-planet=ochre --orbit-hop=3 --hop-skip --town-party --town-party-use=5`
(3 Bench Cut, 4 Mirror Field, 5 Truck Stop OH-7, 6 Slag Dunes).

## UNTESTED

Nothing has run yet: not the tests, not the drawn game, not the sound (the tune of the band, the hum), not the frame time on Low. The
other languages were not read by a native speaker.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
