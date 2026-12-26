Requested by Lucas

# Anvil: the two lanes, first part of the second half (A17)

Not READY yet: the tests have no result, needs a review, and somebody has to look at it in the drawn game.
It stands on `team/playtest-anvil-small` (the first half), which must be merged first or with it.

## What is new for a player

- **Two lanes.** At Switchback Yard ten empty oil drums stand at the end of a long wooden lane, with a rack of round slag
  beside it. At Blackglass Cut it is a strip of black glass with painted rings, and slag pucks to slide. Lumi takes
  a ball, sets it on the rail, walks round the rail to aim and back to pull the spring, and lets go. A round is
  three throws, as often as he likes. The scores of the old Blue and Red shift stand on the board. A lane opens
  once its base is awake and 30% clean.

The ball run at Furnace Row is something else: there the player turns chutes and the ball runs by itself; here it is
aim, strength and a score.

None of it is a step of the route, nothing has a clock running, nothing can be failed. A lane pays 34 Parts in all, once
each: the first strike 6, the three old scores 5, 8 and 15.

Still switched off, as before: `gardens`, `life`, `spotless`, `finds`, `events`. What each needs before it can go in
stands in `docs/planets/ANVIL_FUN.md`.

## What changed

- `fun/anvil_fun.gd`: `bowling` is on. A race counts as "play is not free", and no new spot lies on a race's course.
- `fun/bowling.gd`: waits until a woken base stands before it looks for ground; Lumi flying off while the lane goes
  up no longer keeps it from ever going up again; the robots drive round the lane; `showing()`.
- `fun/bowling_lane.gd`: with a bale in his arms Lumi can't take a ball (it went back at once).
- Texts name the signal box and the glass face themselves, so that every language gets its grammar right.
- `tests/fixtures/anvil_fun_world.gd`: what the two tests of the whole share. `tests/test_anvil_fun_base.gd`: new.
- `tools/words/new/playtest-anvil-small-two.json`: six languages. Nothing in `locale/` is changed.

## How it was tested

The tests are asked for and have no result yet. Checked by a small script only: every player text has all six
languages, the same placeholders as the English, and every Japanese and Chinese character is in the fonts.

## UNTESTED

- The drawn game: how the lanes look, their prompts on a controller, frame time beside them.
- Sound: existing sounds are used until their own are recorded.
- The translations in the game, and an old save from before this change.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
