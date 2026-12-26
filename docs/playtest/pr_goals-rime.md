Requested by Lucas

# Rime: goals worth following (B14)

State: written, tests asked for, no result yet. Not READY.

**What is new**

Rime had three goals after its story: eight Frost Plows, 30% and 50%. It has 26 now, and between the percent steps there is something to find, build, see or grow:

- Find: lean on a block of clear ice, straighten the Snowbot's scarf, fetch six things the crew found, find six things people left behind.
- See: photograph three kinds of animals, meet five kinds, see the low northern lights.
- Build and play: wake one more base, wake every base, run eight Frost Plows, upgrade the Frost Plow to Mk II, play a song on the base radio, put five things in a garden.
- Grow and study: 3,000 lush hexes, Cold-Hardy Plants, Heat Pumps.
- Clean: 15, 20, 30, 40, 50, 60, 70, 80, 90 and 100%. The first one past 80% says that Rime needs the Heat Core from Anvil.

Every goal has its own reason on the card. None repeats a step of the story, the old crew's drawings or the ride.

**What changed** (files)

Outside this job's own files:
- `story/planet_steps.gd`: `finds_here` also counts the crew's finds and the things people left behind on the planet Lumi is on. Two lines. Nothing else uses these two names.
- `tests/test_goals.gd`: Rime has 15 late goals with a ceiling on their pay, the other planets still 7.

The job's own:
- `data/planets/rime/route.json`: only the `goals` list and its note. The three old ids are kept, so an older save keeps what it has done.
- `tests/test_rime_goals.gd`: new.
- `tools/words/new/playtest-goals-rime.json`: 70 new texts in six languages.

**Pace**

Every goal that pays Ice carries `pay_least`, so none pays more than a tenth of what was earned on Rime, or its small floor (the rule from b54dbc967). Goals that only ask to look at something pay 60 to 100 Parts.

**How it was tested**

- `tests/test_rime_goals.gd` goes through all 26 in order. Each one is done by the code that does it in the game (a find is kept, a base is woken, a thing is put in the garden), must not count one short of the target, and must count at it. It also checks a landing with a full bag from the other planets, an older save, a save and a load, the targets against what Rime has, the pay, the length of the texts and the six languages.
- Asked for with it: the tests of Rime's data, pace and wish, the goals, the guidance and the languages. No result yet.

**UNTESTED**

- Nobody has played these goals in the running game.
- The translations were not read by a native speaker.
- Five goals (the ice, the scarf, the photos, the animals, the northern lights) carry `"trail": "look"`: there is no marker for them, their reason says where to look. The test player has no job for them and would wait there, so a long automatic run on Rime needs a way past them.
- How long the northern lights keep a player waiting: they come at night only.

**Seen elsewhere, not changed**

- `planet/planets/rime/fun/fun.gd` names `docs/planets/RIME_FUN.md`, which does not exist.
- Only one of Rime's 16 songs has a sound file, so only one CD is hidden there. That is why no goal asks for CDs.
- `story/treasures.gd` still says that the crew's finds "count for no set and no step". A goal counts them now.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
