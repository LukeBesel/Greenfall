extends Node3D
## Rime's side of things that are only for fun: what Lumi meets between the story's steps and after them
## (docs/planets/RIME_FUN.md). Each piece is a script of its own (piece.gd); a missing one is skipped.
## Dev: --rime-fun=ID shows one piece in front of Lumi some seconds after the start.

const DIR: String = "res://planet/planets/rime/fun/"
const PIECES: Array[String] = ["snow_bots", "geysers", "sky_ice", "lights", "ice_blocks", "iced_bot", "ice_song", "favours"]

## The passing pieces come one at a time, some minutes of play apart, the one that was longest ago first.
const FIRST_S: float = 240.0
const GAP_S: Vector2 = Vector2(300.0, 480.0)
const ASK_S: float = 4.0  # between two looks when none could begin

var pieces: Dictionary = {}  # id -> its node
var passing: String = ""     # the piece that is on now
var recent: Array[String] = []

var _next: float = FIRST_S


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
		piece.connect("ended", _on_ended.bind(id))
	if DevHooks.has("rime-fun"):
		_dev.call_deferred(DevHooks.get_s("rime-fun", ""))


func _process(delta: float) -> void:
	if passing != "" or Loader.active:
		return
	_next -= delta
	if _next > 0.0:
		return
	_next = ASK_S
	if _other_event():
		return
	var able: Array[String] = startable()
	able.sort_custom(func(a: String, b: String) -> bool: return recent.find(a) < recent.find(b))
	for id: String in able:
		if start(id):
			return


## The world's own events (systems/events.gd), the marks (systems/marks/) and ours don't come together.
func _other_event() -> bool:
	for p: Node3D in pieces.values():
		var world: Node = p.get("world")
		var events: Variant = world.get("events") if world != null else null
		return events is WorldEvents and not (events as WorldEvents).active.is_empty() or Surprises.holds(world)
	return false


func _on_ended(_handled: bool, id: String) -> void:
	if id == passing:
		passing = ""
		_next = randf_range(GAP_S.x, GAP_S.y)


## The passing pieces that could begin now.
func startable() -> Array[String]:
	var out: Array[String] = []
	for id: String in pieces:
		var p: Node3D = pieces[id]
		if bool(p.get("event")) and bool(p.get("ready_")) and not bool(p.call("quiet")) and bool(p.call("can_start")):
			out.append(id)
	return out


func start(id: String) -> bool:
	if not pieces.has(id):
		return false
	passing = id  # before start(): a piece may end at once
	if not bool(pieces[id].call("start")):
		passing = ""
		return false
	recent.erase(id)
	recent.append(id)
	print("[rime-fun] %s begins" % id)
	return true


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
