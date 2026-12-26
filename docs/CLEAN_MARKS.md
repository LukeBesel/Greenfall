# Clean marks: something new at each "Clean N%" step

The card says "Clean N%" many times on every planet. With a mark, that step also puts something in the world, for good, and Lumi sees it happen once. Shared by all five planets; code in `systems/marks/` (`clean_marks.gd` the director, `clean_mark.gd` the class to extend, `surprises.gd` one surprise at a time). A planet only adds a row and a script: **nothing in `systems/marks/` or `scenes/` changes for a new mark.** No planet has one yet.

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
| `wren`, `juno` or `lumi` | exactly one line, said about a second after it starts. WREN's waits for his tower |
| `call` | optional: said once in the message bar when the share is reached and Lumi is not there |
| `see` | optional: within how many metres of it he sees it happen (90) |

**2. The script**, `planet/planets/<id>/marks/<mark id>.gd`, with its `.uid` file. No class_name. Without a script a mark is only its line. Name the scripts in `data/planets/<id>/preload.json` under `scripts` too (`"marks/och_lamp.gd"`): they are then read one by one while the loading picture moves, not all in one go.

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
	use_at(_at, tr("%s   ring the post"), func() -> void: Audio.play_at("chime", _at.origin))

func play() -> void:            # once, the first time he is there; may await
	_lamp.scale = Vector3.ONE * 0.05
	create_tween().tween_property(_lamp, "scale", Vector3.ONE, 0.8)
```

`tend(lumi)` runs three times a second while it stands. The other tools (`solid`, `state`, `tell`, `say`, `chat`, `drop_use`) are in `clean_mark.gd`. A whole example: `tests/fixtures/marks/example.gd`.

**3. Look at it** without cleaning up to it (about 2 minutes, headless; "[mark] ok / FAIL" lines):

```
godot --headless --path . -- --fresh --save-dir=mark_x --planet-start=ochre --orbit-planet=ochre --orbit --no-intro --rocket --mark=och_lamp
```

It takes the share as reached, sets Lumi down beside it, waits for the moment, runs the mark's own `func demo(p: Node) -> void` if it has one (`p.go`, `p.press`, `p.prompt`, `p.wait`, `p.check`, `p.picture`), then leaves and comes back. For pictures run it with a screen (no `--headless`; on Linux `xvfb-run -a -s "-screen 0 960x540x24" godot --rendering-driver opengl3 --resolution 960x540 ...`) and add `--mark-shots=DIR`, a whole path to a folder that exists (`/abs/dir`, `C:/dir`). `--mark-dusk`: evening light. `--mark-stay`: it does not quit. For Verdance leave out both planet flags.

**4. The words.** Lines in marks.json are player text: plain English, translated like all the rest. `tools/extract_strings.py` takes `wren`, `juno`, `lumi` and `call` from every `data/planets/<id>/marks.json`. **One marks.json for each planet:** neither the game nor the collector reads a split file such as `marks_early.json`, so its marks would be missing and its texts would stay English. Ochre's parked marks come as two such files: join them.

**5. The tests**: `tests/test_clean_marks.gd` also checks every planet's own list. `tests/test_clean_marks_saves.gd` plays the example mark on Ochre and Rime through a save, a quit and a Continue.

## What the director does

- Share: the card's own number, the highest ever seen. It never goes back.
- Stands a mark within 250 m of Lumi once its base is built, frees it past 380 m, puts up one a frame. After Continue it stands before the loading picture goes.
- Moments only in a quiet time: on the ground, not on the sled, no screen, film, flight, talk or message, no heat or cold gauge on screen, no race and no other small surprise (below). 90 s apart, none in the first 25 s after a load.
- The mark's line waits until the message bar is free (the card says "Goal complete" at the same time), 20 s at most.
- Share reached far away: the mark waits there, new. Calls are 4 minutes apart.
- Several passed at once (robots while the player was away): the highest gets its moment, the others just stand. An old save, or a mark added to the game later: it just stands.

## One surprise at a time

`Surprises.on(world)` (`systems/marks/surprises.gd`) says which small surprise is on now, "" for none. A mark waits for all of these:

| It says | What is on |
|---|---|
| `surprise` | anything that joined the group (marks themselves too) |
| `race` | a race (`planet/races/races.gd`) |
| `event` | a world event: a visitor for a photo, a robot with the hiccups, rain (`systems/events.gd`) |
| `odd find` | an odd find in Lumi's hands (`story/odd_finds.gd`) |
| `street` | a scene of Bellford's waking street (`planet/bellford/street_wakes.gd`) |
| `parcel` | a parcel's scene (`story/world_parcels.gd`) |
| `party` | the evening dance in town (`story/town_evenings.gd`) |
| `ducks` | the duck parade (`story/duck_convoy.gd`) |
| `animal` | the first of its kind walks in within 60 m (`fauna/fauna_arrival.gd`) |
| `planet` | one of Rime's passing pieces (`planet/planets/rime/fun/fun.gd`) |
| `waking` | the title of a base that has just woken |
| `beetle` | a scrap beetle that has seen him |

The other way round, while a mark's moment is on, small talk, odd finds, the street, world events, parcels, evenings and Rime's passing pieces do not begin. Not held back: an animal walking in, the duck parade, the beetles and a base's title (they follow what the player does), so one of these can still begin during a mark's moment.

**A new kind of surprise joins with two lines.** From then on marks and everything that waits for a mark wait for it too:

```gdscript
add_to_group(Surprises.GROUP)
func surprise_on() -> bool:     # true from its first second to its last. It must end by itself, and soon
	return _playing
```

It does not wait for the others by itself: before it begins it asks `Surprises.on(world) == ""`. A line it says itself while it is on goes through `Banter.line_of(self, {"id": "my_thing", "beats": [{"juno": tr("...")}]})`: plain `Banter.play()` would be cut off, since small talk waits too. A mark's `chat()` does this already.

## Traps

- `play()` must end in what `stand()` builds. From the second time on there is only `stand()`.
- When Lumi leaves during an `await`, the whole mark is freed and the rest never runs. Write `state()` before the await if it matters.
- Reached with Lumi right there, a mark appears together with its moment: `stand()` and `play()` in one frame. Start `play()` from small, dark or below ground, or it pops.
- A new node stands each time: member variables start fresh. Keep things in `state()` (numbers come back as 3.0).
- `plan()` runs several times: work out places and `keep_free()` there, nothing else.
- `keep_free()` holds on land and, since 24 December, on water: floating trash comes down elsewhere in its hex. A hex (10 m) that is kept free as a whole still gets its floating trash, because a lake has no other place for it and must stay cleanable: keep `half` at 4 m or less in water. What floated there before the mark was planned stays (only a dev tool does that).
- `keep_free()` does not move the planet's own rocks, roads or houses. Look at the pictures.
- `stand_point()` more than 90 m from where he works means he misses it: raise `see` for something big.
- Prompts go through `use_at()`: it keeps E when a bale lies beside it. The text begins with `%s` and three spaces, `tr("%s   ring the post")`; the player's own key or button comes there. Never write a key's letter.
- Never a timer the player must beat, never a price, never a held player: `play()` leaves him in control.
