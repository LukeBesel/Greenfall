extends Node3D
## Rime's side of things that are only for fun: what Lumi meets between the story's steps and after them
## (docs/planets/RIME_FUN.md). Each piece is a script of its own (piece.gd); a missing one is skipped.
## Dev: --rime-fun=ID shows one piece in front of Lumi some seconds after the start.

const DIR: String = "res://planet/planets/rime/fun/"
const PIECES: Array[String] = ["snow_bots", "geysers", "sky_ice", "lights", "ice_blocks", "iced_bot", "ice_song"]

var pieces: Dictionary = {}  # id -> its node


func _init() -> void:
	name = "RimeFun"
	add_to_group("planet_fun")


## ctx: what the planet's hook got (hooks.gd); land: rime_outskirts.gd.
func setup(ctx: Dictionary, land: Node3D) -> void:
	for id: String in PIECES:
		var path: String = DIR + id + ".gd"
		if not ResourceLoader.exists(path):
			continue
		var piece: Node3D = (load(path) as GDScript).new()
		piece.call("setup", id, ctx, land)
		add_child(piece)
		pieces[id] = piece
	if DevHooks.has("rime-fun"):
		_dev.call_deferred(DevHooks.get_s("rime-fun", ""))


## The passing pieces that could begin now.
func startable() -> Array[String]:
	var out: Array[String] = []
	for id: String in pieces:
		var p: Node3D = pieces[id]
		if bool(p.get("event")) and bool(p.get("ready_")) and not bool(p.call("quiet")) and bool(p.call("can_start")):
			out.append(id)
	return out


func start(id: String) -> bool:
	return pieces.has(id) and bool(pieces[id].call("start"))


func _dev(id: String) -> void:
	if not pieces.has(id):
		print("[rime-fun] no piece called '%s': %s" % [id, str(pieces.keys())])
		return
	var p: Node3D = pieces[id]
	while Loader.active or not bool(p.get("ready_")) or not bool(p.get("land").call("is_settled")):
		await get_tree().process_frame
	await get_tree().create_timer(3.0).timeout
	p.call("dev_show")
	print("[rime-fun] showing %s" % id)
