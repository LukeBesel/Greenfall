class_name BotCharacterBook
extends RefCounted
## What robots can be like, read from data/robot_character.json with a planet's own
## data/planets/<id>/robots_character.json on top (docs/ROBOT_CHARACTER.md). Picks each robot's trait
## and found thing from its name and type alone: nothing is saved, and the same robot is the same one
## after a load, a trip or an upgrade. Adding a trait later only moves the robots that take the new one.

const FILE: String = "res://data/robot_character.json"
const PLANET_FILE: String = "robots_character.json"

## What an act can move, in the order BotCharacter keeps the values.
enum { TURN, TIP, LEAN, HOP, STEP, SIDE, LOOK, HEAD_TURN, HEAD_NOD, HEAD_TILT, TOOL, CHANNELS }
const CHANNEL: Dictionary = {"turn": TURN, "tip": TIP, "lean": LEAN, "hop": HOP, "step": STEP, "side": SIDE, "look": LOOK,
	"head_turn": HEAD_TURN, "head_nod": HEAD_NOD, "head_tilt": HEAD_TILT, "tool": TOOL}
## Written in degrees in the data, kept in radians.
const ANGLES: Array[int] = [TURN, TIP, LEAN, HEAD_TURN, HEAD_NOD, HEAD_TILT]
const LOOKS: Array[String] = ["", "lumi", "mate", "sky", "ground", "prop", "side"]
const WHEN: Array[String] = ["idle", "work", "road", "pass", "mate", "water", "find", "finish"]
const CUES: Array[String] = ["nod", "face", "prop", "sound", "reply"]
const TOOLS: Array[String] = ["none", "drum", "arm", "clamps", "blade", "saw", "net"]

static var _books: Dictionary = {}   # planet -> the merged data
static var _acts: Dictionary = {}    # "planet|act" -> compiled act
static var _habits: Dictionary = {}  # "planet|type|trait" -> its habits
static var _picks: Dictionary = {}   # "planet|type|name" -> [trait, keepsake]


## The data as `planet` has it. Read once; don't change the result.
static func of(planet: String) -> Dictionary:
	if not _books.has(planet):
		var d: Dictionary = Economy.read_json(FILE)
		var own: Variant = (d.get("planets", {}) as Dictionary).get(planet, {})
		d.erase("planets")
		if own is Dictionary:
			lay(d, own)
		lay(d, PlanetFiles.read(planet, PLANET_FILE))
		_books[planet] = d
	return _books[planet]


## Lays a planet's additions over the shared data: habit lists of "models" and "common" grow (or are
## replaced with "replace": true), everything else merges key by key.
static func lay(base: Dictionary, add: Dictionary) -> void:
	for key: String in add:
		if key.begins_with("_"):
			continue
		if key == "models":
			var models: Dictionary = base.get_or_add("models", {})
			for id: String in add[key]:
				_lay_habits(models.get_or_add(id, {}), add[key][id])
		elif key == "common":
			_lay_habits(base.get_or_add("common", {}), add[key])
		elif add[key] is Dictionary and base.get(key) is Dictionary:
			PlanetCfg.deep_merge(base[key], add[key])
		else:
			base[key] = add[key]


static func _lay_habits(base: Dictionary, add: Dictionary) -> void:
	var more: Dictionary = add.duplicate(true)
	var habits: Array = more.get("habits", [])
	if not bool(more.get("replace", false)):
		habits = (base.get("habits", []) as Array) + habits
	more.erase("replace")
	PlanetCfg.deep_merge(base, more)
	base["habits"] = habits


static func tune(planet: String, key: String) -> float:
	return float((of(planet)["tune"] as Dictionary)[key])


## A "tune" list with one value for each graphics preset, Low to Ultra.
static func by_quality(planet: String, key: String) -> float:
	return float(((of(planet)["tune"] as Dictionary)[key] as Array)[clampi(Settings.quality, 0, 3)])


static func trait_of(robot_name: String, type_id: String, planet: String) -> String:
	return str(_pick(robot_name, type_id, planet)[0])


## The found thing this robot wears ("" for most of them).
static func keepsake_of(robot_name: String, type_id: String, planet: String) -> String:
	return str(_pick(robot_name, type_id, planet)[1])


static func trait_def(id: String, planet: String) -> Dictionary:
	return (of(planet)["traits"] as Dictionary).get(id, {})


static func _pick(robot_name: String, type_id: String, planet: String) -> Array:
	var key: String = "%s|%s|%s" % [planet, type_id, robot_name]
	if not _picks.has(key):
		var book: Dictionary = of(planet)
		var keep: String = ""
		if (book["models"] as Dictionary).has(type_id) and chance("wears:" + robot_name + type_id) < tune(planet, "keep_share"):
			keep = _choose(book["keepsakes"], "thing:" + robot_name + type_id, type_id, planet)
		_picks[key] = [_choose(book["traits"], "trait:" + robot_name + type_id, type_id, planet), keep]
	return _picks[key]


## The entry that wins for `who`: each draws its own number, so a new entry takes robots only for itself.
static func _choose(from: Dictionary, who: String, type_id: String, planet: String) -> String:
	var best: String = ""
	var least: float = INF
	for id: String in from:
		if not from[id] is Dictionary or not fits(from[id], type_id, planet):
			continue
		var draw: float = -log(chance(who + "/" + id)) / float((from[id] as Dictionary)["weight"])
		if draw < least:
			least = draw
			best = id
	return best


## May a robot of this type on this planet have the trait or found thing `def`?
static func fits(def: Dictionary, type_id: String, planet: String) -> bool:
	return float(def.get("weight", 0.0)) > 0.0 \
		and (not def.has("models") or type_id in (def["models"] as Array)) and not type_id in (def.get("not_models", []) as Array) \
		and (not def.has("planets") or planet in (def["planets"] as Array)) and not planet in (def.get("not_planets", []) as Array)


## A steady number between 0 and 1 (neither of them) from a text.
static func chance(text: String) -> float:
	var h: int = hash(text)
	h = ((h ^ (h >> 15)) * 0x2c1b3c6d) & 0xffffffff
	h = ((h ^ (h >> 12)) * 0x297a2d39) & 0xffffffff
	h = h ^ (h >> 15)
	return (float(h) + 0.5) / 4294967296.0


## Everything a robot of this type with this trait does: its trait's habits first, then its model's,
## then everybody's. [{act, when, every, near, still}]
static func habits_of(type_id: String, trait_id: String, planet: String) -> Array[Dictionary]:
	var key: String = "%s|%s|%s" % [planet, type_id, trait_id]
	if not _habits.has(key):
		var book: Dictionary = of(planet)
		var own: Dictionary = trait_def(trait_id, planet)
		var without: Array = own.get("without", [])
		var out: Array[Dictionary] = []
		for h: Dictionary in own.get("habits", []):
			out.append(h)
		for h: Dictionary in ((book["models"] as Dictionary).get(type_id, {}) as Dictionary).get("habits", []) + (book["common"] as Dictionary)["habits"]:
			if not h["act"] in without:
				out.append(h)
		_habits[key] = out
	return _habits[key]


## The act a robot answers a crewmate's nod with.
static func reply_of(trait_id: String, planet: String) -> String:
	return str(trait_def(trait_id, planet).get("reply", (of(planet)["common"] as Dictionary)["reply"]))


static func tool_of(type_id: String, planet: String) -> int:
	return maxi(TOOLS.find(str(((of(planet)["models"] as Dictionary).get(type_id, {}) as Dictionary).get("tool", "none"))), 0)


## An act ready to play: {id, s, look, hold, follow, root, channels: [int], keys: [PackedFloat32Array of
## t, value, t, value...], cues}. {} when there is none of that name.
static func act(id: String, planet: String) -> Dictionary:
	var key: String = planet + "|" + id
	if not _acts.has(key):
		var src: Dictionary = (of(planet)["acts"] as Dictionary).get(id, {})
		var out: Dictionary = {}
		if not src.is_empty():
			var channels: Array[int] = []
			var keys: Array[PackedFloat32Array] = []
			for name_: String in src.get("ch", {}):
				var ch: int = CHANNEL.get(name_, -1)
				if ch < 0:
					push_error("robot act %s: no channel %s" % [id, name_])
					continue
				var row := PackedFloat32Array()
				for k: Array in src["ch"][name_]:
					row.append(float(k[0]))
					row.append(deg_to_rad(float(k[1])) if ch in ANGLES else float(k[1]))
				channels.append(ch)
				keys.append(row)
			var hold: Array = src.get("hold", [0, 0])
			out = {"id": id, "s": float(src["s"]), "look": maxi(LOOKS.find(str(src.get("look", ""))), 0), "hold": Vector2(hold[0], hold[1]),
				"follow": bool(src.get("follow", false)), "channels": channels, "keys": keys, "cues": src.get("cues", [])}
		_acts[key] = out
	return _acts[key]


## A channel's value at time t: eased from key to key, held outside them.
static func sample(row: PackedFloat32Array, t: float) -> float:
	var n: int = row.size()
	if t <= row[0]:
		return row[1]
	for i: int in range(2, n, 2):
		if t < row[i]:
			return lerpf(row[i - 1], row[i + 1], smoothstep(row[i - 2], row[i], t))
	return row[n - 1]
