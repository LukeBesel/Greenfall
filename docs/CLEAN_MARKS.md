# Clean marks: something new at each "Clean N%" step

The card says "Clean N%" many times on every planet. With a mark, that step also puts something in the world, for good, and Lumi sees it happen once. Shared by all five planets; code in `systems/marks/` (`clean_marks.gd` the director, `clean_mark.gd` the class to extend). A planet only adds a row and a script.

## Add one

**1. The row**, in `data/planets/<id>/marks.json` (make the file, and for Verdance the folder, if there is none):

```json
{"marks": [
  {"id": "och_lamp", "pct": 0.05, "site": 0,
   "juno": "Someone left a light on for us.",
   "call": "There is a light at the depot."}
]}
```

| Field | |
|---|---|
| `id` | also the script's name and the save key: never rename or reuse one |
| `pct` | 0.05 is 5%. The step's own `target` in route.json, so the two come together |
| `site` | the base it stands at (0 when left out); -1: everywhere, round Lumi |
| `wren`, `juno` or `lumi` | one line, said about a second after it starts. WREN's waits for his tower |
| `call` | optional: said once in the message bar when the share is reached and Lumi is not there |
| `see` | optional: within how many metres of it he sees it happen (90) |

**2. The script**, `planet/planets/<id>/marks/<mark id>.gd`. No class_name. Without a script a mark is only its line.

```gdscript
extends CleanMark

var _at: Transform3D
var _lamp: MeshInstance3D

func plan() -> void:            # before any trash is laid, and again before each stand()
	_at = on_ground(16.0, 14.0)  # x, z in the base's frame
	keep_free("post", _at, Vector2(1.5, 1.5))

func stand_point() -> Variant:  # where it is; the base's middle when left out
	return _at.origin

func stand() -> void:           # finished, no sound, no words: this runs at every load and return
	_lamp = MeshInstance3D.new()
	_lamp.mesh = SphereMesh.new()
	put(_lamp, _at.translated_local(Vector3.UP * 3.0))
	use_at(_at, tr("E   Ring the post (%s)"), func() -> void: Audio.play_at("chime", _at.origin))

func play() -> void:            # once, the first time he is there; may await
	_lamp.scale = Vector3.ONE * 0.05
	create_tween().tween_property(_lamp, "scale", Vector3.ONE, 0.8)
```

`tend(lumi)` runs three times a second while it stands. The other tools (`solid`, `state`, `tell`, `say`, `chat`, `drop_use`) are in `clean_mark.gd`. A whole example: `tests/fixtures/marks/example.gd`.

**3. Look at it** without cleaning up to it (about 2 minutes, headless; "[mark] ok / FAIL" lines):

```
godot --headless --path . -- --fresh --save-dir=mark_x --planet-start=ochre --orbit-planet=ochre --orbit --no-intro --rocket --mark=och_lamp
```

It takes the share as reached, sets Lumi down beside it, waits for the moment, runs the mark's own `func demo(p: Node) -> void` if it has one (`p.go`, `p.press`, `p.prompt`, `p.wait`, `p.check`, `p.picture`), then leaves and comes back. For pictures run it with a screen (`xvfb-run -a -s "-screen 0 960x540x24" godot --rendering-driver opengl3 --resolution 960x540 ...`, no `--headless`) and add `--mark-shots=/abs/dir` (the folder must exist). `--mark-dusk`: evening light. `--mark-stay`: it does not quit. For Verdance leave out both planet flags.

**4. Then** `python3 tools/extract_strings.py` (it reads every marks.json) and `tests/test_clean_marks.gd`, which also checks every planet's list.

## What the director does

- Share: the card's own number, the highest ever seen. It never goes back.
- Stands a mark within 250 m of Lumi once its base is built, frees it past 380 m, puts up one a frame.
- Moments only in a quiet time (on the ground, no screen, film, flight, talk, message or event), 90 s apart, none in the first 25 s after a load.
- Share reached far away: the mark waits there, new. Calls are 4 minutes apart.
- Several passed at once (robots while the player was away): the highest gets its moment, the others just stand. An old save, or a mark added to the game later: it just stands.

## Traps

- `play()` must end in what `stand()` builds. From the second time on there is only `stand()`.
- When Lumi leaves during an `await`, the whole mark is freed and the rest never runs. Write `state()` before the await if it matters.
- Reached with Lumi right there, a mark appears together with its moment: `stand()` and `play()` in one frame. Start `play()` from small, dark or below ground, or it pops.
- A new node stands each time: member variables start fresh. Keep things in `state()` (numbers come back as 3.0).
- `plan()` runs several times: work out places and `keep_free()` there, nothing else.
- `keep_free()` does not hold on water cells (floating trash ignores it) and does not move the planet's own rocks, roads or houses. The preview says when a mark stands in water. Look at the pictures for the rest.
- `stand_point()` more than 90 m from where he works means he misses it: raise `see` for something big.
- Prompts go through `use_at()`: it keeps E when a bale lies beside it. Give the text with one `%s` for the key.
