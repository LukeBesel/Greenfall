Requested by Lucas. DRAFT, NOT READY: the tests are asked for and have not run yet. Needs a review.

# The old town clock: a small thing to do in Bellford after Verdance's ending (B23)

## What is new for a player

Once Verdance's ending is over (film, numbers and credits), the crew has put an old street clock back on
its feet on a pavement near the Landing Yard. It has stopped at ten past two, and the four figures of its
little stage are gone: a tin milk bottle, a brass sun, a red kettle and a silver moon.

- Juno says so once. The four figures lie in the streets. In a hex that is still dirty a figure lies under
  the trash and shows when the hex is clean.
- The rooster on top of the clock always points to the nearest one. The interact button at the clock says
  which one it is and about how far.
- The interact button picks a figure up, and at the clock it puts one back. Each plays its own few notes.
- With the fourth the clock runs for good: fresh paint, lit faces, flowers round its foot. It shows the
  planet's own time, and the four figures take turns through the day, each with a short chime.
- It pays 500 cubes, once. After that anyone can stop by and listen to it.

No timer, nothing to lose, no goal or list entry, and no step of the story waits for it. Before the ending
nothing of it exists. It is one thing, not the three that B23 names.

## Files

New: `story/town_clock.gd`, `story/town_clock_props.gd`, `data/town_clock.json`, `tests/test_town_clock.gd`,
`tools/words/new/playtest-fun-verdance.json` (26 texts, six languages). No new picture or sound file.

Changed: `planet/planets/verdance/hooks.gd` (the new hook `hub`).

Changed outside this job's own files:
- `scenes/slice_orbit.gd`: four lines in `_build_hub_frame()` that ask the planet for its `hub` hook.
- `core/planet_hooks.gd`: the hook's description, comments only.
- `docs/ADJUSTING.md`, `docs/TOOLS.md`: one part each about the clock.

The save gets one new entry, `flags.town_clock`. Old saves without it load as before.

## How it was tested

Not run yet. Asked for: test_town_clock, test_planet_hooks, test_every_test_loads, test_treasures,
test_fun_parties, test_hub_sites.

## UNTESTED

- Nobody has seen it: how the clock, the figures and the light in its faces look in the drawn game.
- How the notes sound.
- A real walk with keyboard or controller. It uses the same interact prompt as everything else.
- The translations were written without a native speaker.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
