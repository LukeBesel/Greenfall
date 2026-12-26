# Clean marks at planet milestones

A clean mark adds something to the world at a chosen share of planet cleanup.
All five planets have them. Each row currently has a matching script in the planet's
`marks/` directory and an entry in its `preload.json`.

| Planet | Marks | First threshold |
|---|---:|---:|
| Verdance | 22 | 10% |
| Ochre | 21 | 1% |
| Tidewell | 15 | 2% |
| Rime | 17 | 1% |
| Anvil | 16 | 1% |

`systems/marks/clean_marks.gd` directs the marks, `clean_mark.gd` defines their hooks
and `surprises.gd` checks for other small events. A new mark uses the planet's own
files. The shared director and scenes already load them.

## Add one

### 1. Add one row to `data/planets/<id>/marks.json`

This example comes from `tests/fixtures/marks/marks.json`.

```json
{"marks": [
  {"id": "example", "pct": 0.1, "site": 0,
   "juno": "Someone left a light on for us.",
   "call": "There is a light at the home base."}
]}
```

| Field | Meaning |
|---|---|
| `id` | Unique filename stem and save key. Never rename or reuse it. |
| `pct` | A clean fraction. The data test accepts 0.001 through 1.0. Use 0.1 for 10%. To coincide with a goal, match its target. The director reads this fraction independently of the route. |
| `site` | Base number, normally 0 if omitted. With −1 the default `stand_point()` has no fixed location and counts as nearby. |
| `wren`, `juno` or `lumi` | Supply exactly one. A WREN mark waits until he is awake. If a companion chat cannot play, Juno's line can use the message bar. |
| `call` | Optional one-time notice while the mark is pending and outside its viewing range. |
| `see` | Viewing distance in metres, default 90. Measured from `stand_point()`. |

### 2. Put the script in `planet/planets/<id>/marks/<mark id>.gd`

Extend `CleanMark` without a global class name and include the `.uid`. List the script in
`data/planets/<id>/preload.json` under `scripts`, for example `"marks/sams_board.gd"` on
Ochre. If the script is absent, the director keeps a line-only mark, with site −1 when
the row omitted the site. Here is a shortened version of the test lamp.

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

`tend(lumi)` receives Lumi's world position while the mark stands. The normal tick
is 0.33 s. See `clean_mark.gd` for `solid`, `state`, `tell`, `say`, `chat` and `drop_use`.
The working example, including the post and collision shape, is in `tests/fixtures/marks/example.gd`.

### 3. Preview a real mark

```sh
godot --headless --path . -- --fresh --save-dir=mark_x --planet-start=ochre \
  --orbit-planet=ochre --orbit --no-intro --rocket --mark=sams_board
```

Use `--mark=example --mark-dir=res://tests/fixtures/marks` instead of `--mark=sams_board`
for the test lamp. On Verdance omit both planet flags and use a Verdance ID.

`tools/mark_preview.gd` raises the clean share, places Lumi, waits for the moment
and takes the preview views. If present, `demo(p: Node)` can use `p.go`, `p.press`,
`p.prompt`, `p.wait`, `p.check` and `p.picture`. For site marks the tool moves Lumi
away and back, then reports `[mark] PASS` or `[mark] FAIL`. With `--mark-stay` it
stops **before** the demo and return check and leaves the game running.
For pictures use a drawn run without `--headless` and give `--mark-shots=DIR`
an existing absolute directory. `--mark-dusk` sets evening light.

### 4. Translate and check

Keep a single `marks.json` per planet. `tools/extract_strings.py` reads the speaker
lines and `call` from that file. Put all six translations in `tools/words/new/`.
`tests/test_clean_marks.gd` checks the lists and director. `tests/test_clean_marks_saves.gd`
takes the example through save, quit and Continue on Ochre and Rime.

## What the director does

- The director takes the highest clean share observed on this planet using
  `Goals.earned_departure`. It keeps `planet`, `top`, `seen`, `wait`, `called` and each
  mark's `own` data under `GameState.flags["clean_marks"]`.
- A saved high mark or an old save can restore a finished scene without a performance.
  New thresholds crossed together share one performance at the highest threshold.
  This also groups new crossings during the first 25 s of free play after loading.
- A reached mark can stand within 250 m. A point within 200 m of its base needs that
  base built. The background pass builds one per frame when several are ready, including
  during loading. Past 380 m it releases the node. Inside `see`, a waiting mark that
  has yet to stand holds back until its performance begins.
- The clock counts free play. Screens, building, launch, flight, film and loading hold
  it. Moments and calls first become eligible at 25 s. Leave 90 s from the end of a
  moment to the next start and 240 s between distant calls. The clocks are separate.
- A moment needs quiet, grounded play with no sled, gauge, screen, film, dialogue,
  waiting WREN line or competing surprise. Fog thickness above 1.45 can hold an
  otherwise ready moment for up to 260 s of eligible checks.
- The director marks a moment seen **before** starting `play()`. It tries the line
  after 1.2 s, waiting up to 20 s more for the bar or the mark's own chat. A long
  performance releases its hold on other surprises after 60 s even if it keeps running.

## One surprise at a time

`Surprises.on(world)` (`systems/marks/surprises.gd`) says which small surprise is on now, "" for none. A mark waits for all of these:

| It says | What is on |
|---|---|
| `surprise` | anything that joined the group (marks themselves too) |
| `race` | a race or a yard game in progress (`Races.running`) |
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

Small talk, odd finds, the street, world events, parcels, evening announcements and
Rime's passing pieces check for active surprises. An animal, a duck parade, a beetle
or a base title can still arrive. A player can also join a waiting party.

A new surprise must check `Surprises.on(world) == ""` before starting. Join the group
in setup and report activity only while the moment runs.

```gdscript
func _ready() -> void:
	add_to_group(Surprises.GROUP)

func surprise_on() -> bool:
	return _playing
```

For a line during the moment, use `line_of(self, beat_data)` on the world's
`Banter` instance. A mark's `chat()` supplies its director as the speaker's owner.

## Traps

- Finish `play()` in the state that `stand()` restores. In a close encounter they may
  start in the same frame. Begin the animation small, dim or below ground.
- Save important state before a wait. The mark can be freed while Lumi is away.
  A new node has fresh member variables. Read counters from `state()` with `int()`
  when needed because JSON can restore numbers as floats.
- `plan()` runs during setup and before each build. `keep_free()` reserves space only
  during initial planning. It cannot move a planet's existing rocks, roads or houses.
- On water, keep each half-extent at 4 m or less. Floating trash can move within
  its hex. If the whole hex is reserved, trash must stay available to collect.
- For a large mark choose a useful `stand_point()` and adjust `see` if necessary.
- Register prompts through `use_at()` to keep priority beside a bale. A string begins
  with `%s` and three spaces, as in `tr("%s   ring the post")`. The HUD shows the
  player's binding. A callable must supply its own registry prompt.
- Leave Lumi in control. Avoid fees and timed challenges.
