Requested by Lucas: TVs "give you visions or flashbacks from history of what the planet use to be, not neccessarily human life either".

NOT READY: nobody has looked at the pictures yet, and the tests have been asked for but have no result. Reviewed by a second helper, by reading every line of the scripts and shaders and the code they call.

## What is new

Two more old TVs on Ochre, so it has five.

- **The first roads** (Slag Dunes, not human): the river has dried up. Great snails cross its cracked bed in the cool of the morning and leave wet trails, and flowers come up along them. When the sun is high they draw in and wait like round stones. The smallest hurries along the big one's trail and sleeps in its shade.
- **Tea by sunlight** (Mirror Field): the field of mirrors turns to face the morning. B shift borrows one ray and hands it from hand mirror to hand mirror to the tea boiler. The first cup goes to the one who holds the last mirror. It is the sun line from the side job "Light Sam's old sun line", when it still worked. Nobody is named.

A save with Ochre's three old visions keeps them and shows 3 of 5. The two new TVs appear the next time Lumi comes to those bases.

## What the review found

- Changed: the small snail in "The first roads" starts 1 m further back. By calculation its head was up to 0.9 m inside the big one's tail from second 13 to 15. Now it is about 0.3 m at most, while the big one draws in. It still ends in the shade.
- Read and found in order: leaving with Esc, quitting in the middle, saving during a film, watching again, light and camera afterwards, the six languages.
- A wind storm that begins during a film pushes nobody. Its "Strong winds" sign can run out unseen under the film; Juno's line comes afterwards.

## Files

- New: `story/visions/ochre_snails.gd`, `story/visions/ochre_tea.gd`, five shaders `art/shaders/visions/ochre_snails_*.gdshader` and `ochre_tea_*.gdshader`, `tests/test_ochre_new_visions.gd`, `tools/words/new/playtest-visions-ochre.json`.
- Changed: `data/planets/ochre/visions.json`, two rows in `docs/STORY_ARC.md`.
- Outside the job: one line in `tests/test_visions.gd`. It wanted exactly 17 visions and now wants at least 17. The branches for Tidewell and Anvil make the same change with the same words.
- `story/vision_kit.gd` is unchanged. No outside pictures, models or sounds were added; the sounds are made in code.

## How to look at them

- `godot --path . res://tools/vision_preview.tscn -- --scenes=ochre_snails,ochre_tea --at=2,6,10,14,18 --out=DIR/ochre`
- In the game: the old TV 30 to 78 m from the pad at Slag Dunes and at Mirror Field, afterwards from the Codex.

## Tests

Asked for once, no result yet: `test_ochre_new_visions`, `test_vision_sets`, `test_visions`, `test_vision_rewatch`, `test_vision_takeover`, `test_museum_hall`, `test_planet_files`.

The new test plays both to the end, leaves both with Esc, counts them in the Codex and the Museum (also after saving, and with an older save), and checks that who the story is about is in the picture, that nobody walks through the sunbeam, and that no light flickers.

## UNTESTED

- How both look and sound. Where everybody stands in the picture was only calculated.
- Finding the two TVs at their bases in the drawn game, and how long the first picture takes to come.
- The six translations were checked by eye only: the checking script needs python, which this laptop does not have.
- The small snail's head at the big one's tail, seconds 12 to 15: look at it closely.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
