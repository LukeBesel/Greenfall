# Robot character

Robots don't chat. What makes one a someone is what it does in the pauses of its work: it looks up at
the suns, straightens a crooked piece, builds a small sandcastle and admires it. This page is how to add to that.

Three things, all data, no code:

| | Who has it | Where |
|---|---|---|
| **Habit of a model** | every robot of that model | `"models"` |
| **Trait** | one for each robot, for good | `"traits"` |
| **Found thing** (a spoon, a cap) | about one robot in three, for good | `"keepsakes"` |

A robot's trait and found thing come from its name and model alone (`BotCharacterBook`). Nothing is saved.
The same robot is the same one after a load, a trip or an upgrade. A trait added later only
moves the robots that take the new one; a changed `weight` moves a few. A renamed id is a new trait.

The crew never notices any of it: only the drawn body moves, so pace, jobs and sales stay as they were
(`tests/test_bot_character.gd` compares a crew with and without). Of a crew of hundreds only the robots that have
a body at all carry a character, 48 at most (`SphereCrew.max_near`); a waiting one looks round twice a second.

The player reads the trait's text in the bubble of a robot Lumi stands beside, under what it is doing.

## Where to write

- Everybody: `data/robot_character.json`.
- One planet: `data/planets/<id>/robots_character.json`, with the same keys. Only write what is new or different.
  (The shared file may also hold `"planets": {"<id>": {...}}`; the planet's own file is better, it has one owner.)

How the planet's file is laid over the shared one:

- `models` and `common`: habits are **added** to the list. `"replace": true` beside them drops the shared ones instead.
- Everything else merges key by key: `"traits": {"wary": {"text": "Doesn't trust the ice."}}` changes
  only that text. Lists are replaced whole.
- `"weight": 0` takes a trait or a found thing off that planet.

## A trait

```json
"traits": {
	"two_suns": {
		"weight": 3,
		"text": "Can't decide which sun to look at.",
		"habits": [
			{"act": "two_suns", "when": "idle", "every": [18, 40]},
			{"act": "two_suns", "when": "work", "every": [35, 75]}
		]
	}
}
```

| Field | |
|---|---|
| `weight` | how often, against the others (the shared ones are 1 to 3) |
| `text` | one short dry line for its bubble. No robot speech, no hype. It goes to the translators by itself |
| `habits` | see below |
| `models`, `not_models`, `planets`, `not_planets` | who may have it |
| `without` | acts of the model or of everybody that this robot does not do (`aloof` skips `meet`) |
| `reply` | the act it answers a crewmate's nod with (default `nod_back`) |

## A habit

`{"act": "heap", "when": "work", "every": [80, 170]}`: play this act, at such a moment, with this many
seconds between two times. The trait's habits are tried first, then the model's, then `common`.

| `when` | |
|---|---|
| `idle` | parked with nothing to do |
| `work` | cleaning, planting, digging |
| `road` | driving to its next hex |
| `pass` | Lumi comes nearer than `near` metres (default 5) |
| `mate` | a free crewmate of the same model within 4.5 m |
| `water` | at the edge of a water hex |
| `find` | it just picked up, planted or watered something |
| `finish` | its hex is done |

`"still": true` moves only the head and the tool. Leave a habit at least 15 s; models' own habits are
at 40 to 200 s, so that they stay a small surprise.

Nothing plays while a robot carries bales, delivers, refills, waits for rescue, has the hiccups, looks at the
northern lights or says hello at the Bay, while it is drawn as its light far mesh in a crowd (`robots/near_crew.gd`),
while the game is paused, while Lumi is more than 20 m away, or out of the picture. At most 1 / 2 / 3 / 3
robots play at once (Low to Ultra) and two starts are 2.5 s apart (`"tune"`). With reduced motion
only heads, eyes and tools move. Planters and waterers at work and robots on the Bay's deck also keep their bodies still.

## An act

```json
"acts": {
	"heap": {
		"s": 5.4, "look": "prop", "hold": [0.0, 3.9],
		"ch": {
			"turn": [[0, 0], [1.0, 0], [1.8, 118], [3.6, 118], [4.6, 0]],
			"look": [[0, 0], [1.2, 0], [1.8, 1], [3.6, 1], [4.1, 0]]
		},
		"cues": [[0.5, "prop", "sand_heap"], [3.0, "face", "happy", 1.4], [3.1, "nod", 1.0]]
	}
}
```

- `s`: seconds. Most are 2 to 5.
- `ch`: lists of `[second, value]`, eased from one to the next. Start and end at 0 (a whole `turn` may end at 360).

| Channel | Unit | |
|---|---|---|
| `turn` | degrees | the body turns on the spot, toward the robot's own side (half of them go left) |
| `tip`, `lean` | degrees | nose up (+) or down, and sideways |
| `hop` | m | off the ground |
| `step`, `side` | m | forward (+) or back, and sideways |
| `look` | 0 to 1 | how much the head turns to the act's `look` |
| `head_turn`, `head_nod`, `head_tilt` | degrees | on top of that; `head_nod` + is up |
| `tool` | 0 to 1 | the machine's own tool: scoop, drum, clamps, blade, saw or net |

- `look`: `lumi`, `mate`, `sky` (the brighter sun), `ground`, `prop` (what it just set down), `side`.
- `hold`: from second to second the robot is drawn standing while its work goes on, then it catches up (never more than 1.1 m behind).
- `cues`, in order of time: `[t, "nod", strength]`, `[t, "face", mood, seconds]`, `[t, "sound", name, pitch, dB]`
  (only within 12 m; keep it at -24 dB or lower), `[t, "prop", id]`, `[t, "reply"]` (the crewmate answers).
- `"follow": true`: walks behind Lumi for `s` seconds, 4.5 m from its post at most. Only parked robots, one at a time.

Models name their tool: `"models": {"sand_sifter": {"tool": "drum", "habits": [...]}}` (`none`, `drum`, `arm`,
`clamps`, `blade`, `saw`, `net`). A new model needs its entry here to have a found thing and habits of its own;
without one it still has a trait.

## A found thing

```json
"keepsakes": {
	"spoon": {
		"weight": 3, "mounts": ["temple"],
		"parts": [{"k": "cyl", "s": [0.011, 0.011, 0.15, 6], "at": [0, 0.06, 0], "c": "#c3c7c6"}]
	}
}
```

- `parts`, simple shapes in metres, +y away from the shell; keep it under about ten:
  `cyl` [top radius, bottom radius, height, sides], `sphere` [radius, sides, rings], `torus` [inner, outer, rings, sides],
  `box` [x, y, z]; `at`, `rot` (degrees), `scl`, `c` (colour). It is worn 1.65 times as large, times its own `size` (1).
- `mounts`: the place on the head, the first one counts: `crown`, `temple`, `brow`, `ear`, `nape`. They sit on the family head, so they
  fit every model at every level. If one sits badly on a model, give that model its own:
  `"models": {"haulbug": {"mounts": {"crown": {"at": [0, 0.42, 0], "rot": [0, 0, 0]}}}}` (`at` in head widths, -z forward).
- `models`, `not_models`, `planets`, `not_planets`, `weight` as for traits.
- A robot in a design from the Locker wears none: the design's own fin, sprout or ears are in those places.
- It must be something people threw away and a robot would like.

## Something left on the ground

`"props": {"sand_heap": {"life": 38, "behind": 0.95, "aside": 0.55, "parts": [...]}}`: `life` in seconds, then it sinks
away; `behind` and `aside` (toward Lumi) in metres from the robot. Origin on the ground. At most 2 / 5 / 8 / 8 lie about;
the oldest goes first. Nobody bumps into them. Boats leave nothing.

## Look at it

On flat ground, about a minute (one picture every quarter second, 12 frames a second):

```
xvfb-run -a -s "-screen 0 960x540x24" godot --path . --rendering-driver opengl3 --resolution 960x540 --fixed-fps 12 \
  res://tools/robot_character_preview.tscn -- --no-intro --quality=2 --robot-character=sand_sifter:heap --out=/abs/prefix
```

`--robot-character=MODEL` plays all its habits, `MODEL:ACT+ACT` those acts, `MODEL:things` shows every found thing on it, `all:things` one of each
model. `--rc-planet=`, `--rc-look=salvage|restored|modern|hover`, `--rc-every=1`: tools/robot_character_preview.gd.

In the game, with Lumi beside three robots of that model:

```
godot --path . -- --fresh --save-dir=rc --planet-start=ochre --orbit-planet=ochre --orbit --no-intro --rocket \
  --robot-character=sand_sifter:heap+follow [--rc-shots=/abs/dir]
```

It also runs with `--headless` and then only prints `[character]` lines. Without an act the robots' own habits come, without the
long waits. More: tools/robot_character_live.gd.

Then `tests/test_bot_character.gd`: it checks every act, habit, trait, found thing and prop of every planet for wrong names,
times out of order and poses that don't come back to rest.

## In code

- `BotCharacter.line(unit) -> String`: the trait's text, translated, for a card or a label. `unit` is a crew entry
  (`SphereCrew.units`), or any dictionary with `name` and `type`. A second argument names the planet (default: this one).
- `BotCharacter.card(crew, unit) -> String`: what its bubble says (`planet/orbit/orbit_crews.gd` `speak()`).
- `BotCharacterBook.trait_of(name, type, planet)`, `keepsake_of(...)`: the ids.
- On a near robot: `bot.get_node("Character")` is its BotCharacter: `play("look_up") -> bool`, `playing()`.
