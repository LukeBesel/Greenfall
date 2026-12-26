extends Node3D
## Rime's story chapters with a play of their own. Each is a node of its own (tale.gd) and has steps in
## route.json with "trail": its trail name. This node is the planet's one "planet_trail"
## (story/planet_steps.gd): it hands each step to the chapter it belongs to.
##   tracks The last tracks: reading old footprints (tracks.gd)
##   light  The long night: lenses of clear ice lead a lantern's light (long_night.gd)
##   lake   What a lake sounds like: skating on the ice, reading it (lake.gd)
##   hall   The midwinter hall: blocks that slide until something stops them (hall.gd)
##   wish   Things they wished for: the old crew's drawings, and a ride on one of them (wish.gd)
## Dev: --rime-tale=TRAIL walks one from its first step to its last (tools/rime_tale_preview.gd).

const CHAPTERS: Dictionary = {
	"tracks": "res://planet/planets/rime/tales/tracks.gd",
	"light": "res://planet/planets/rime/tales/long_night.gd",
	"lake": "res://planet/planets/rime/tales/lake.gd",
	"hall": "res://planet/planets/rime/tales/hall.gd",
	"wish": "res://planet/planets/rime/tales/wish.gd",
}

var tales: Dictionary = {}  # trail name -> its chapter


func _init() -> void:
	name = "RimeTales"
	add_to_group("planet_trail")


## ctx: what the planet's hook got (hooks.gd); land: rime_outskirts.gd.
func setup(ctx: Dictionary, land: Node3D) -> void:
	for trail: String in CHAPTERS:
		if ResourceLoader.exists(CHAPTERS[trail]):
			var tale: Node3D = (load(CHAPTERS[trail]) as GDScript).new()
			tale.call("setup", trail, ctx, land)
			add_child(tale)
			tales[trail] = tale
	if DevHooks.has("rime-tale"):
		add_child((load("res://tools/rime_tale_preview.gd") as GDScript).new())


func _of(def: Dictionary) -> Node3D:
	return tales.get(str(def.get("trail", "")))


func trail_site(def: Dictionary) -> int:
	var tale: Node3D = _of(def)
	return int(tale.call("trail_site", def)) if tale != null else -1


func trail_target(def: Dictionary) -> Variant:
	var tale: Node3D = _of(def)
	return tale.call("trail_target", def) if tale != null else null


func trail_hex(_def: Dictionary) -> int:
	return -1


func trail_press(def: Dictionary) -> bool:
	return bool(trail_bot(def).get("press", false))


## For the test player (tools/autoplay.gd): the next right move, which the card does not give away.
func trail_bot(def: Dictionary) -> Dictionary:
	var tale: Node3D = _of(def)
	return tale.call("trail_bot", def) if tale != null else {}
