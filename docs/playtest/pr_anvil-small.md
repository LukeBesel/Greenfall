Requested by Lucas

**READY.** 93 tests passed, none failed, on `team/update-one` 6f32fbec2, together with other branches, on the Windows laptop (headless), 25 December. Nobody has looked at it in the drawn game yet.

# Anvil: small things for the quiet stretches, first half (A16)

Reviewed by a second helper (see below).

## What is new for a player

- **The works clock.** A punch clock at Cinder Gate. Lumi clocks in and gets a works card, with a stamp for each of
  the 20 bases. Five small surprises come in the first ten minutes: the shift whistle, a post tube, an announcement, a
  locker and the canteen board. From half clean on, the clock prints overtime slips with the real numbers of the save.
- **The wake show.** Each of the 19 landmarks wakes in its own way.
- **Something to play with at each of them.** A lever, a bell, a chain or a crank that can be used as often as you like.
- **The tally sheets.** The counting robot leaves 20 sheets with real numbers from the save. He is never seen.
- **Robot of the shift.** A board with a real robot and a true reason, a paper hat, and a medal to pin on.

None of it is a step of the route, nothing has a clock running, nothing can be failed. The first use of each stand gives
3 Parts and the locker 5, about 62 Parts on the whole planet. A base that still sleeps has none of it.

## What changed

- The parked branch `team/anvil-fun` (PR 386) is merged in. It had eleven parts; five are on (`clock`, `machines_a`,
  `machines_b`, `counter`, `awards`), and six are off (`finds`, `gardens`, `life`, `bowling`, `events`, `spotless`).
  The six load only with the developer switch `--fun-play=NAME`. They are job A17.
- `planet/planets/anvil/hooks.gd`: **one line** in `outskirts()`, `AnvilFun.attach(host)`.
- `planet/planets/anvil/anvil_sites.gd`: **one line** in `ground_patch()`, the ground keeps its heights.
- `fun/anvil_fun.gd`: speaks through the game's own small talk (`Banter.hands_free()`, `Banter.aside()`) and no longer
  by a rule of its own.
- `fun/awards.gd`: the medal's prompt sits on the hat, so taking it away can't take another prompt off the robot.
- `fun/clock_card.gd`: the works card has a Close button and closes with a right click, for playing with the mouse only.
- Texts: the company closed three hundred years ago, as in the story, and not forty.
- `tools/words/new/playtest-anvil-small.json`: all texts of the five parts in six languages. Nothing in `locale/` is
  changed. `tools/extract_strings.py` doesn't read `data/planets/anvil/fun/` yet; job A19 changes that tool.
- `tests/test_anvil_fun_run.gd`: new. `docs/planets/ANVIL_FUN.md`: brought up to date.

## What the review changed

- The small clocks, and the counting robot's broom, pots and chair, stood at bases that still slept. Now the clock comes
  when the base has been woken, and his things are there when Lumi next comes back.
- Nine of the wake shows could play behind a film or an open screen, and they play only once. Now they wait, as the
  other ten did.
- While a tally sheet's place was looked for, the ground's mesh was read back from the graphics card up to 120 times,
  and the whole base was searched each time. Now the ground's kept heights are asked.
- A base that grew a level in the middle of a show freed pieces that the show still used, which is a script error.
- The works card with the last stamp could open over a map or menu. The hall's lamps went on after Lumi had flown on.
- New spots keep off the old TV, and at Furnace Row off the ball run and its lost ball.
- `AnvilFun` is in the group `surprise`, for the list of surprises in `team/playtest-clean-marks`. Without that branch
  it does nothing.

## How it was tested

The tests are asked for and have no result yet. Checked by a small script only: every player text of the five parts has
all six languages (320 new texts, 13 were there already), the same placeholders and line breaks as the English, and
every Japanese and Chinese character is in the fonts of the game. The review added no text.

## UNTESTED

- The drawn game: how the stands, signs, wake shows, hat and board look, and frame time on arriving at a base.
  Roundhouse End first: there the turntable is cut out of the building's mesh in one frame.
- Sound. Most sounds of these parts are existing ones, used until their own are recorded.
- The other 17 bases in one game: the test of the whole plays only Cinder Gate, Coilworks and Roundhouse End.
- A base that grows a level in the middle of a wake show.
- The translations in the game: they were written and checked for missing texts and placeholders, not read by a native
  speaker and not seen on the signs.
- An old save from before this change, and a controller.

## For the merge

- `team/playtest-base-wake` and job A9 give woken bases a wake show too. Anvil's 19 landmarks have theirs here, so A9
  should leave Anvil out, or give it a sentence only. Otherwise two shows play at once.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
