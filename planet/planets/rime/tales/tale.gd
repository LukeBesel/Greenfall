extends Node3D
## One story chapter of Rime with a play of its own (tales.gd): what all of them share. A chapter
## extends this and overrides the parts under "For the chapter".
##
## Its steps stand in route.json: {"trail": <trail>, "type": "stat", "key", "target", "from": <site>}.
## The chapter counts GameState.stats[key] with count(). Everything it must remember is in `state`,
## saved as GameState.flags["rime_" + trail] (plain numbers, strings, arrays; whole numbers come back
## from a save as floats, so read them with int()). Nothing of a chapter is seen before its first step.
## Nothing is timed, and nothing can be lost.

const Ice := preload("res://planet/planets/rime/tales/ice.gd")
const POLL_S: float = 0.3
const NEAR_BASE_M: float = 330.0  # nearer than this to a base, Lumi walks instead of flying
const SEE_M: float = 420.0        # an ice further off is put away

var trail: String = ""
var world: Node
var land: Node3D
var hubs: Array[Vector3] = []
var grid: SphereGrid
var terrain: SphereTerrain
var keep_out: YardKeepOut
var state: Dictionary = {}
var swept: Dictionary = {}  # ices whose ground is free of trash (ice.gd)

var _wait: float = 0.0
var _asleep: bool = true  # before the chapter's first step
var _ices: Dictionary = {}  # name -> Ice, standing now


func setup(p_trail: String, ctx: Dictionary, p_land: Node3D) -> void:
	trail = p_trail
	name = "Tale_" + trail
	land = p_land
	for h: Variant in ctx.get("hubs", []):
		hubs.append((h as Vector3).normalized())
	grid = ctx["grid"]
	terrain = ctx["terrain"]
	keep_out = ctx.get("keep_out") as YardKeepOut


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = POLL_S
		_poll()
	if not _asleep:
		_live(delta)


func _poll() -> void:
	if world == null:
		world = get_parent().get_parent()
	if world.get("objectives") == null or world.get("interactables") == null or lumi() == null or OrbitSites.of(world) == null:
		return
	if _asleep:
		if step().is_empty() and not GameState.flags.has(_flag()):
			return
		_asleep = false
		state = GameState.flags.get(_flag(), {})
		keep()
		_wake()
	_tend()


## For the picture stage (tools/rime_tale_stage.gd) and tests: opens the chapter in a bare world that has
## only patch, objectives and interactables.
func open_in(p_world: Node, p_state: Dictionary = {}) -> void:
	world = p_world
	_asleep = false
	state = p_state
	keep()
	_wake()


## The pictures the stage takes: [{"name", "ice": which one, "set": Callable run before it, "eye", "look":
## Vector3 on that ice, "day": true for daylight, "wait": seconds}].
func stage_shots() -> Array:
	return []


# --- For the chapter -------------------------------------------------------------------------------

## Once, when the chapter opens or a save that holds it is loaded: read `state`, fill what is missing.
func _wake() -> void:
	pass


## About three times a second: lay and dress what should stand near Lumi, take up what changed.
func _tend() -> void:
	pass


## Every frame.
func _live(_delta: float) -> void:
	pass


## An ice was laid (again): put the chapter's things on it as `state` says. They are its children.
func _dress(_ice: Ice, _name: String) -> void:
	pass


## An ice is about to go: forget its things.
func _undress(_name: String) -> void:
	pass


## Where the card's marker stands (Lumi is at the right base). It says where to be, never a puzzle's answer.
func _mark(_def: Dictionary) -> Variant:
	return null


## The next right move for the test player: {"pos": Vector3, "near": metres, "press": bool}; {} = wait.
func trail_bot(def: Dictionary) -> Dictionary:
	var to: Variant = trail_target(def)
	return {"pos": to, "press": true} if to is Vector3 else {}


## The kind of sheet this chapter lays (a subclass of ice.gd).
func _new_ice() -> Ice:
	return Ice.new()


# --- What a chapter uses ----------------------------------------------------------------------------

## Lumi in the game; a plain node on the picture stage and in tests.
func lumi() -> Node3D:
	return world.get("patch") as Node3D


func _flag() -> String:
	return "rime_" + trail


## The card's step, {} when it is not one of this chapter's.
func step() -> Dictionary:
	var steps: Objectives = world.get("objectives") as Objectives
	if steps == null or steps.step >= steps.chain.size():
		return {}
	var def: Dictionary = steps.chain[steps.step]
	return def if str(def.get("trail")) == trail else {}


func keep() -> void:
	GameState.flags[_flag()] = state


func count(key: String, n: int) -> void:
	GameState.stats[key] = maxi(int(GameState.stats.get(key, 0)), n)
	keep()


func counted(key: String) -> int:
	return int(GameState.stats.get(key, 0))


## The ice called `id`, `radius` metres wide from its middle, near base `site`. Its place is looked for
## once and saved. null while Lumi is far off or the ground is not ready. Call it from _tend().
func ice(id: String, site: int, radius: float, see_m: float = SEE_M) -> Ice:
	var places: Dictionary = state.get_or_add("ice", {})
	if not places.has(id):
		if not land.call("is_settled"):
			return null
		var at: Vector3 = Ice.find_place(self, site, radius, _all_places())
		places[id] = [at.x, at.y, at.z, radius]
		keep()
	var p: Array = places[id]
	var dir := Vector3(p[0], p[1], p[2]).normalized()
	var far: bool = (dir * terrain.R).distance_to(lumi().global_position) > see_m
	if _ices.has(id):
		if far:
			_undress(id)
			(_ices[id] as Node).queue_free()
			_ices.erase(id)
			return null
		return _ices[id]
	if far:
		return null
	var it: Ice = _new_ice()
	it.name = "Ice_" + id
	add_child(it)
	it.lay(self, dir, float(p[3]))
	_ices[id] = it
	_dress(it, id)
	return it


## Every ice of all the chapters: two of them play at Lantern Lake, and one must not lie on the other's.
func _all_places() -> Dictionary:
	var out: Dictionary = {}
	for flag: String in GameState.flags:
		if flag.begins_with("rime_") and GameState.flags[flag] is Dictionary:
			var theirs: Variant = (GameState.flags[flag] as Dictionary).get("ice")
			for id: String in (theirs if theirs is Dictionary else {}):
				out["%s/%s" % [flag, id]] = theirs[id]
	return out


## The ice standing now under that name, or null.
func standing(id: String) -> Ice:
	return _ices.get(id)


## Where an ice is, also while it does not stand (null: not found yet).
func place_of(id: String) -> Variant:
	var p: Variant = (state.get("ice", {}) as Dictionary).get(id)
	return terrain.ground(Vector3(p[0], p[1], p[2]).normalized()) if p is Array else null


## Something to press E at. words: what E does ("turn the lens"), or a Callable that says it. It comes
## before a bale that lies in reach. enabled: may be left out.
func usable(node: Node3D, reach: float, words: Variant, on_use: Callable, enabled: Callable = Callable()) -> void:
	var use: Interactables = world.get("interactables") as Interactables
	var says: Variant = (func() -> String: return "%s   %s" % ["E", (words as Callable).call()]) if words is Callable else "%s   %s" % ["E", words]
	use.mark_build(use.register(node, reach, says, on_use, enabled), true)


func unusable(node: Node3D) -> void:
	(world.get("interactables") as Interactables).unregister(node)


## A card on the screen with one page to read (a note, a page of a log).
func read(header: String, title: String, body: String) -> void:
	var viewer: DocumentView = world.get("doc_view") as DocumentView
	if viewer == null:
		return
	world.get("orbit").call("set_input", false)
	viewer.show_doc({"kind": "letter", "header": header, "title": title, "body": body})


func reading() -> bool:
	var viewer: DocumentView = world.get("doc_view") as DocumentView
	return viewer != null and viewer.is_open


# --- For the card (tales.gd) -------------------------------------------------------------------------

func trail_site(def: Dictionary) -> int:
	var sites: OrbitSites = OrbitSites.of(world) if world != null else null
	if sites == null or not sites.rocket_unlocked() or lumi() == null:
		return -1
	var site: int = int(def.get("from", 0))
	return -1 if (hubs[site] * terrain.R).distance_to(lumi().global_position) < NEAR_BASE_M else site


func trail_target(def: Dictionary) -> Variant:
	if world == null or _asleep:
		return null
	if trail_site(def) >= 0:
		var sites: OrbitSites = OrbitSites.of(world)
		return sites.rocket_spot.global_position if sites.rocket_spot.visible else null
	return _mark(def)
