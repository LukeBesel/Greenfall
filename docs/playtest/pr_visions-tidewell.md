Requested by Lucas

# Tidewell: two more visions on its old TVs

**Needs a review.** Job B7. Nothing of this has been seen or heard yet, see UNTESTED.

## What is new

- **The small turtles** (The Ore Barge, base 3). Life that was not human: one night the sandbar comes alive and 62 small turtles walk down to the sea. A cloud covers the moon and the last one goes the wrong way, up the beach. The moon comes out again, it turns round, and a wave fetches it. Each of them lights up softly in the water. Far out an old turtle has come to look.
- **The bell in the fog** (Bell Moorings, base 5). A small boat in white fog, an adult at the oar and a child. They stop, listen, and the child points: there. The bell buoy grows out of the fog, the fog turns to gold, and other boats come from all sides to the same sound, with the houses behind it.

Tidewell has five visions now, as Verdance has. In the Codex they are listed by age: the reef awake, the small turtles, the bell in the fog, the evening ferry, the gardeners. The ferry and the gardeners moved down in that list; their names, places and saved finds are the same.

## What changed

- `story/visions/tidewell_turtles.gd`, `story/visions/tidewell_bell.gd`, and their shaders `art/shaders/visions/tidewell_turtles_*` and `tidewell_bell_*`. All shapes and sounds are made in code, there are no new outside files. The bell uses the building parts of `tidewell_ferry.gd`. `story/vision_kit.gd` is unchanged.
- `data/planets/tidewell/visions.json`: two TVs (bases 3 and 5) and two visions.
- `tests/test_tidewell_visions.gd` is new. `tests/test_visions.gd`, one line: all visions together are now "at least 17", because four branches add to that number.
- `docs/STORY_ARC.md`: two rows. `tools/words/new/playtest-visions-tidewell.json`: the new texts in six languages.

## How it was tested

Asked for, no result yet: `test_tidewell_visions`, `test_visions`, `test_vision_sets`, `test_vision_rewatch`, `test_vision_takeover`.

`test_tidewell_visions` plays both to the end, leaves both early, counts them in the Codex, takes them through a save, and measures that no light changes faster than three times a second.

## UNTESTED

- How both look: they were written without a picture. Tests without a window do not compile shaders, so the shaders too were only read.
- How they sound.
- The two TVs in the real game: that bases 3 and 5 have a dry place for a set.
- The other languages on the screen.

To look at them:

`godot --path . --rendering-driver opengl3 --resolution 640x360 res://tools/vision_preview.tscn -- --scenes=tidewell_turtles,tidewell_bell --at=2,7,12,18 --out=/abs/prefix`

(`--calm` for reduced motion.) The TVs on the planet:

`-- --fresh --orbit --no-intro --planet-start=tidewell --orbit-planet=tidewell --walk-visions --save-dir=walk_visions`

🤖 Generated with [Claude Code](https://claude.com/claude-code)
