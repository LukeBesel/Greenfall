class_name PlanetFiles
extends RefCounted
## [planet-split] One folder of data per planet, so the planets can be worked on side by side:
##
##   data/planets/<id>/planet.json    the planet's block of data/planets.json
##   data/planets/<id>/homeward.json  its entry in data/homeward.json "planets"
##   data/planets/<id>/story.json     its block of data/story_arc.json "planets"
##   data/planets/<id>/chapters.json  {"chapters": [...]}, its list in data/chapters.json
##   data/planets/<id>/route.json     its own card chain (story/planet_steps.gd)
##   data/planets/<id>/life.json      its block of data/life.json "planets" (core/life_cfg.gd)
##   data/planets/<id>/visions.json   its old TVs and what they show (story/vision_tvs.gd)
##   data/planets/<id>/treasures.json what people left at its later bases (story/treasures.gd others)
##   data/planets/<id>/finds.json     what the robots turn up while they clean (story/crew_finds.gd)
##   data/planets/<id>/odd_finds.json the odd things in its trash (story/odd_finds.gd)
##   data/planets/<id>/base_lines.json  what Juno says at each base (systems/glim/base_lines.gd)
##   data/planets/<id>/evenings.json  the evenings its bases celebrate (story/town_evenings.gd, docs/EVENINGS.md)
##   data/planets/<id>/fauna.json     its own animals (fauna/fauna_rules.gd)
##   data/planets/<id>/road_folk.json two old things that want a lift (planet/sites/road_folk_lifts.gd)
##   data/planets/<id>/preload.json   {"models": [...], "shaders": [...], "materials": [...]}: what only
##                                    this planet's first load needs (planet/orbit_preload.gd,
##                                    systems/shader_preheat.gd), as in the shared lists.
##                                    "film_shaders": what its film at 100% draws, made shortly before
##
## The shared file still names every planet, which sets their order, and may keep a planet's whole
## block (Verdance's does). A planet's own file goes on top: dictionaries merge key by key, lists and
## values replace. Every file is optional. Read the shared files through here, never directly.

const DIR: String = "res://data/planets/"
const PLANETS: String = "res://data/planets.json"
const HOMEWARD: String = "res://data/homeward.json"
const STORY: String = "res://data/story_arc.json"
const CHAPTERS: String = "res://data/chapters.json"

static var _planets: Dictionary = {}


## The path of a planet's own file ("" when it has none).
static func path_of(id: String, file: String) -> String:
	var p: String = DIR + id + "/" + file
	return p if id != "" and FileAccess.file_exists(p) else ""


## A planet's own file, {} when it has none.
static func read(id: String, file: String) -> Dictionary:
	var p: String = path_of(id, file)
	return Economy.read_json(p) if p != "" else {}


## data/planets.json with every planet's planet.json on top. Read once; don't change the result.
static func planets() -> Dictionary:
	if _planets.is_empty():
		var d: Dictionary = Economy.read_json(PLANETS)
		_merge_blocks(d, "planet.json")
		_planets = d
	return _planets


## data/homeward.json with every planet's homeward.json on top of its entry in the ordered list.
static func homeward() -> Dictionary:
	var d: Dictionary = Economy.read_json(HOMEWARD)
	for e: Variant in d.get("planets", []):
		if e is Dictionary:
			PlanetCfg.deep_merge(e as Dictionary, read(str((e as Dictionary).get("id", "")), "homeward.json"))
	return d


## data/story_arc.json with every planet's story.json on top of its block.
static func story() -> Dictionary:
	var d: Dictionary = Economy.read_json(STORY)
	if d.get("planets") is Dictionary:
		_merge_blocks(d["planets"] as Dictionary, "story.json")
	return d


## data/chapters.json with the list of every planet that has its own chapters.json.
static func chapters() -> Dictionary:
	var d: Dictionary = Economy.read_json(CHAPTERS)
	for id: String in PlanetCfg.ids(true):
		var own: Variant = read(id, "chapters.json").get("chapters")
		if own is Array:
			d[id] = own
	return d


static func _merge_blocks(blocks: Dictionary, file: String) -> void:
	for k: Variant in blocks:
		if not str(k).begins_with("_") and blocks[k] is Dictionary:
			PlanetCfg.deep_merge(blocks[k] as Dictionary, read(str(k), file))
