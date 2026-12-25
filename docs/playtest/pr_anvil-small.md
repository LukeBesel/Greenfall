Requested by Lucas

# Anvil: small things for the quiet stretches, first half (A16)

Not READY yet: it needs a review, and somebody has to look at it in the drawn game.

## What is new for a player

- **The works clock.** A punch clock at Cinder Gate. Lumi clocks in and gets a works card, with a stamp for each of
  the 20 bases. Five small surprises come in the first ten minutes: the shift whistle, a post tube, an announcement, a
  locker and the canteen board. From half clean on, the clock prints overtime slips with the real numbers of the save.
- **The wake show.** Each of the 19 landmarks wakes in its own way.
- **Something to play with at each of them.** A lever, a bell, a chain or a crank that can be used as often as you like.
- **The tally sheets.** The counting robot leaves 20 sheets with real numbers from the save. He is never seen.
- **Robot of the shift.** A board with a real robot and a true reason, a paper hat, and a medal to pin on.

None of it is a step of the route, nothing has a clock running, nothing can be failed. The first use of each stand gives
3 Parts and the locker 5, about 62 Parts on the whole planet.

## What changed

- The parked branch `team/anvil-fun` (PR 386) is merged in. It had eleven parts; five are on (`clock`, `machines_a`,
  `machines_b`, `counter`, `awards`), and six are off (`finds`, `gardens`, `life`, `bowling`, `events`, `spotless`).
  The six load only with the developer switch `--fun-play=NAME`. They are job A17.
- `planet/planets/anvil/hooks.gd`: **one line** in `outskirts()`, `AnvilFun.attach(host)`. That file belongs to another
  job at the moment.
- `fun/anvil_fun.gd`: speaks through the game's own small talk (`Banter.hands_free()`, `Banter.aside()`) and no longer
  by a rule of its own.
- `fun/awards.gd`: the medal's prompt sits on the hat, so taking it away can't take another prompt off the robot.
- `fun/clock_card.gd`: the works card has a Close button and closes with a right click, for playing with the mouse only.
- Texts: the company closed three hundred years ago, as in the story, and not forty.
- `tools/words/new/playtest-anvil-small.json`: all texts of the five parts in six languages. Nothing in `locale/` is
  changed. `tools/extract_strings.py` doesn't read `data/planets/anvil/fun/` yet; job A19 changes that tool.
- `tests/test_anvil_fun_run.gd`: new. `docs/planets/ANVIL_FUN.md`: brought up to date.

## How it was tested

The tests are waiting in the queue and have not finished yet. Checked by a small script only: every player text of the five parts has all six languages (320 new texts, 13 were there already), the same placeholders and line breaks as the English, and every Japanese and Chinese character is in the fonts of the game.

## UNTESTED

- The drawn game: how the stands, signs, wake shows, hat and board look, and frame time on arriving at a base.
- Sound. Most sounds of these parts are existing ones, used until their own are recorded.
- The other 17 bases in one game: only Cinder Gate, Coilworks and Roundhouse End were played in one run.
- The translations in the game: they were written and checked for missing texts and placeholders, not read by a native
  speaker and not seen on the signs.
- An old save from before this change, and a controller.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
