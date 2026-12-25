class_name PlanetHooks
extends RefCounted
## [planet-hooks] A planet's own scenes, plugged into the shared game without shared edits:
## planet/planets/<id>/hooks.gd (extends RefCounted, no class_name) with static functions. All are
## optional, and so is the file.
##
##   outskirts(host: Node3D, ctx: Dictionary) -> Node3D
##     The land between the bases, called once when the globe is ready (OrbitSites). Add the node to
##     host and return it. ctx: planet, grid (SphereGrid), terrain (SphereTerrain), cells
##     (SphereCells), hubs (Array[Vector3], unit directions), seed, keep_out (YardKeepOut), focus
##     (Lumi). Give each building's ground to keep_out.add_world() so no junk is laid inside it.
##     The node may have, as Hinterland does: signal keep_out_late(cells: PackedInt32Array),
##     is_track_cell(cell: int) -> bool, ensure_decided(cell: int) -> void.
##   finish(world: Node, ctx: Dictionary) -> Node
##     The planet's moment at 100%, called once when no screen is open (HomewardDirector). ctx:
##     planet, index (1 to 4), lumi, site (the nearest base). Return a node with a signal `finished`
##     and emit it once. The tree keeps running. The toast, relic and letter follow.
##   hub(frame: Node3D, ctx: Dictionary) -> Node
##     Something of the planet's own at a base, called when Lumi comes near it (HubFrame: site-local
##     metres, +Y up, freed when he is far). ctx: planet, hub (0: the home base), world. Add the node
##     to frame and return it, or return null.
##   rehearsal(host: Node, ctx: Dictionary) -> Node
##     The set of that moment, to be drawn unseen a little at a time from 95% on, so that the graphics
##     driver has nothing left to make when it plays. What the node brings: systems/finish_ahead.gd.
##   ahead() -> Array[Callable]
##     Work of its own that outskirts() needs, in small pieces: the loading picture moves between them.

## planet id -> its hooks script (null: none). Tests put their own here.
static var scripts: Dictionary = {}
## Scripts read before outskirts() asks for them; forgotten once its nodes hold them.
static var _held: Array[Resource] = []


static func script_of(id: String) -> GDScript:
	if not scripts.has(id):
		var path: String = "res://planet/planets/%s/hooks.gd" % id
		scripts[id] = load(path) as GDScript if id != "" and ResourceLoader.exists(path) else null
	return scripts[id]


static func has(id: String, hook: String) -> bool:
	var s: GDScript = script_of(id)
	return s != null and s.get_script_method_list().any(func(m: Dictionary) -> bool: return m["name"] == hook)


## The node the planet's hook returns, null when it has no such hook.
static func run(id: String, hook: String, on: Node, ctx: Dictionary) -> Node:
	return script_of(id).call(hook, on, ctx) as Node if has(id, hook) else null


## While the planet is built: its scripts one after the other, then its ahead() pieces. In one go they
## stopped the travel picture for one to three seconds.
static func make_ready(id: String) -> void:
	if script_of(id) == null or DevHooks.has("scripts-used"):
		return
	var dir: String = "res://planet/planets/%s/" % id
	for file: String in _list(id):
		_held.append(load(dir + file))
		await BuildBudget.check("planet scripts")
		if not BuildBudget.active():
			return
	if script_of(id).get_script_method_list().any(func(m: Dictionary) -> bool: return m["name"] == "ahead"):
		for piece: Callable in script_of(id).call("ahead"):
			piece.call()
			await BuildBudget.check("planet pieces")
			if not BuildBudget.active():
				return


static func forget() -> void:
	_held.clear()
	if DevHooks.has("scripts-used"):
		for path: String in _all_scripts("res://planet/planets/%s/" % PlanetCfg.current):
			if ResourceLoader.has_cached(path):
				print("[script-used] ", path)


## data/planets/<id>/preload.json "scripts": what outskirts() loads, below planet/planets/<id>/. A start on the
## planet with --scripts-used prints the list anew; a script that is missing in it only costs a longer frame.
static func _list(id: String) -> Array:
	var path: String = "res://data/planets/%s/preload.json" % id
	return (Economy.read_json(path) as Dictionary).get("scripts", []) if FileAccess.file_exists(path) else []


static func _all_scripts(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	for f: String in ResourceLoader.list_directory(dir):
		if f.ends_with("/"):
			out.append_array(_all_scripts(dir + f))
		elif f.ends_with(".gd") and f != "hooks.gd":
			out.append(dir + f)
	return out
