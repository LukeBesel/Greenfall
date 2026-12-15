extends Node
## F137 probe: in the real game (a fresh throwaway profile), are the paint finds of F136
## on ground Lumi can stand on, with nothing overhead, and on the landing side of the river?
##
##   godot --headless --path . res://tools/fable/f137/reach.tscn -- --fresh --orbit \
##       --no-intro --no-steam --save-dir=f137 [--f137-seeds=40] [--f137-out=FILE]
##
## For each of N sampler seeds it takes the three host tiles, puts Lumi on each so the
## tile's buildings, machines and colliders load, and asks the game's own tests about the
## tile's centre and about the spot systems/fable/f137/paint_spot.gd resolves.
## It never reads a player's save. It moves Lumi about, so use it on a scratch profile only.

const Sampler := preload("res://systems/fable/f136/paint_sampler.gd")
const Spot := preload("res://systems/fable/f137/paint_spot.gd")

var lines: PackedStringArray = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _say(text: String) -> void:
	print("[f137] " + text)
	lines.append(text)


func _orbit() -> Node:
	for n: Node in get_tree().root.find_children("*", "SliceOrbit", true, false):
		return n
	return null


func _run() -> void:
	var so: Node = null
	var waited := 0.0
	while true:
		so = _orbit()
		if so != null and so.get("globe") != null and so.get("hub_frame") != null and so.w != null and not bool(so.w.get("building")):
			break
		await get_tree().create_timer(1.0).timeout
		waited += 1.0
		if waited > 600.0:
			_say("no game after 600 s")
			get_tree().quit(1)
			return
	for i: int in 120:
		await get_tree().process_frame
	var globe: OrbitPlanet = so.globe
	var field: SphereField = globe.field
	var grid: SphereGrid = globe.grid
	var start: int = globe.start_cell()
	var state: PackedByteArray = globe.cells.state.duplicate()  # a fresh profile: the new-game states
	var keep := {}
	for c: int in grid.cell_count():
		if field.hex_hub[c] == 1:
			keep[c] = true
	for c: int in grid.cells_around(start, 1):
		keep[c] = true
	_say("game ready after %.0f s, landing tile %d, %d yard tiles kept clear" % [waited, start, keep.size()])
	# Hosts over many sampler seeds.
	var n_seeds := int(DevHooks.get_f("f137-seeds", 40.0))
	var hosts := {}  # cell -> [slot, ring, how many seeds chose it]
	for s: int in n_seeds:
		for f: Dictionary in Sampler.place(grid, state, start, 4471 + s, keep):
			var c := int(f["cell"])
			if not hosts.has(c):
				hosts[c] = [int(f["slot"]), int(f["ring"]), 0]
			hosts[c][2] += 1
	# The landing side: dry land joined to the landing without the bridge.
	var west: Dictionary = Sampler.walk_rings(grid, state, start, 100000)
	_say("%d seeds give %d different host tiles; landing side is %d tiles" % [n_seeds, hosts.size(), west.size()])
	var patch: Node3D = so.w.get("patch")
	var home: Vector3 = patch.global_position
	var cells: Array = hosts.keys()
	cells.sort()
	var centre_why := {}
	var bad: Array = []
	var moved: Array[float] = []
	var off_tile := 0
	var no_colliders := 0
	for c: int in cells:
		var up: Vector3 = field.hex_center(c).normalized()
		patch.global_position = globe.terrain.ground(up) + up * 0.3
		var t0 := Time.get_ticks_msec()
		while not globe.streamer.is_near(c) and Time.get_ticks_msec() - t0 < 30000:
			await get_tree().process_frame
		globe.refresh_junk_now()
		for k: int in 20:
			await get_tree().process_frame
		for k: int in 3:
			await get_tree().physics_frame
		if not globe.streamer.is_near(c):
			no_colliders += 1
		var reach: TargetReach = TargetReach.for_world(so.w, true, patch)
		var roofs: HexLeftovers = HexLeftovers.for_world(so.w)
		var roofed := func(p: Vector3) -> bool: return roofs != null and roofs.covered(p)
		var r: Dictionary = Spot.resolve(reach, field, c, roofed)
		var why := str(r["centre"])
		centre_why[why] = int(centre_why.get(why, 0)) + 1
		if not west.has(c):
			bad.append([c, "across the river"])
		elif not bool(r["ok"]):
			bad.append([c, "no open ground within %d m (centre: %s)" % [int(Spot.MAX_MOVE_M), why]])
		else:
			moved.append(float(r["moved_m"]))
			if not bool(r["in_tile"]):
				off_tile += 1
			# Independent re-check of the resolved spot.
			var again := reach.reach(r["spot"])
			if again != "" or roofed.call(r["spot"]):
				bad.append([c, "resolved spot fails: %s" % (again if again != "" else "roof")])
	patch.global_position = home
	moved.sort()
	_say("tile centres: %s (\"\" = free)" % [centre_why])
	_say("resolved spots: %d of %d ok, %d moved off their tile, move median %.1f m, worst %.1f m; %d tiles checked without loaded colliders" % [
		moved.size(), cells.size(), off_tile, moved[moved.size() / 2] if not moved.is_empty() else 0.0, moved[-1] if not moved.is_empty() else 0.0, no_colliders])
	_say("unusable host tiles: %s" % [bad])
	var out := DevHooks.get_s("f137-out", "")
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f:
			f.store_string("\n".join(lines) + "\n")
	get_tree().quit(0 if bad.is_empty() else 2)
