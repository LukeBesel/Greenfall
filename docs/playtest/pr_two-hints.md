Requested by Lucas

## What was wrong

With a full chest and nothing near that fits, two lines floated over Lumi at the same place and could not be read:

- "Your chest is full. Press [..] to make a bale." (`story/objectives.gd`, `_float_full`)
- "Nothing here fits. Press [..] to make a bale." (`core/pace.gd`, `press_hint`)

`_float_full` already keeps the two "chest is full" callers apart. The scoop's hint did not know about it.

## What was changed

- `core/pace.gd` remembers when each of the two lines last came up. `press_hint` says nothing while "Your chest is full" is on the screen (`Vfx.LINE_S`, 2.4 seconds).
- `story/objectives.gd`: `_float_full` says nothing while the scoop's hint is on the screen.

No new words for the player. The scoop's hint comes back the next time the scoop finds nothing, once the line is gone and its own 4 second gap allows it. The reminder before the first bale comes back after its usual 9 seconds. The single line at the moment the chest fills is skipped if the scoop's hint is up just then: that hint names the same key, and the card can still say it.

Not changed: "The bin only takes bales now." (`bin_refused_hint`) could meet "Your chest is full" in the same way. It was not reported.

## How it was tested

- Tested on 9852426c5; the branch starts at f71a4071d, where these files are the same.
- New test in `tests/test_guide_clarity.gd`: `test_full_chest_text_and_the_scoop_hint_take_turns`. Both conditions in the same frame give one line, the hint comes later, and the same the other way round. It takes about 5 seconds, because it waits for real time.
- On Windows, from source, without a window: the new test fails without the repair and passes with it. All tests of `test_guide_clarity`, `test_press_rule`, `test_pace`, `test_v3clear` and `test_hub_plan` pass.

## UNTESTED

- UNTESTED: the rest of the test suite and the opening walk.
- UNTESTED: by hand in the game.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
