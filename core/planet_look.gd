class_name PlanetLook
extends RefCounted
## [planet-looks] How a planet looks on the globe, from data: its junk and its palette. (The sky,
## light and weather are data/globe_skies/<id>.json, read by SkyDirector.) Every value has Verdance's as its default, so Verdance (and any planet that leaves a
## key out) looks exactly as before. docs/NEW_PLANET.md "Step 4b".
##
## Where a value comes from, last wins:
##   1. DEFAULTS below (Verdance's values, as they stood in code before this)
##   2. data/planet_looks.json "<planet id>" (the starting look of each later planet)
##   3. data/planets.json "<planet id>".look  (the planet's own thread tunes it here)
## Dictionaries merge key by key; lists and colours replace.
##
## Blocks:
##   junk   biome (Economy biome set id, "" = Verdance's), tint [r, g, b, amount], density (x)
##   palette  named colours a planet's builders and the towns kit read (PlanetLook.color)

const PATH := "res://data/planet_looks.json"

const JUNK_DEFAULTS: Dictionary = {
	"biome": "",  # Economy biome set ("" = Verdance's mixed junk)
	"tint": [1.0, 1.0, 1.0, 0.0],  # r, g, b, amount 0..1 (a coat of dust, frost, salt or rust)
	"density": 1.0,  # x the planet's junk pieces
}

static var _file: Dictionary = {}
static var _loaded: bool = false
static var _cache: Dictionary = {}


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	if FileAccess.file_exists(PATH):
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if v is Dictionary:
			_file = v


## Forget the cache (tests and the look tool after editing data).
static func reload() -> void:
	_loaded = false
	_file = {}
	_cache = {}


## The merged block `key` ("junk", "palette", ...) for planet `id`.
static func block(id: String, key: String) -> Dictionary:
	var ck: String = id + "/" + key
	if _cache.has(ck):
		return _cache[ck]
	_load()
	var out: Dictionary = {}
	match key:
		"junk":
			out = JUNK_DEFAULTS.duplicate(true)
	var f: Variant = _file.get(id, {})
	if f is Dictionary and (f as Dictionary).get(key) is Dictionary:
		PlanetCfg.deep_merge(out, (f as Dictionary)[key])
	var own: Variant = PlanetCfg.look(id).get(key)
	if own is Dictionary:
		PlanetCfg.deep_merge(out, own)
	_cache[ck] = out
	return out


static func junk(id: String) -> Dictionary:
	return block(id, "junk")


static func palette(id: String) -> Dictionary:
	return block(id, "palette")


## A colour from a block: [r, g, b] or [r, g, b, a] or "#rrggbb"; `def` when missing.
static func color(id: String, key: String, name: String, def: Color = Color.WHITE) -> Color:
	return to_color(block(id, key).get(name), def)


static func to_color(v: Variant, def: Color = Color.WHITE) -> Color:
	if v is Color:
		return v
	if v is String and (v as String).begins_with("#"):
		return Color.html(v)
	if v is Array:
		var a: Array = v
		if a.size() >= 3:
			return Color(float(a[0]), float(a[1]), float(a[2]), float(a[3]) if a.size() > 3 else 1.0)
	return def


## Whether a planet changes anything from Verdance's look in this block (skip work when not).
static func is_custom(id: String, key: String) -> bool:
	_load()
	var f: Variant = _file.get(id, {})
	if f is Dictionary and (f as Dictionary).has(key):
		return true
	return PlanetCfg.look(id).has(key)
