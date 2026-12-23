extends Node
## What the scripts of a grown, green world cost a frame, and an early world beside it.
## The real game boots on Verdance. --lw-late grows the land round the home base in memory the way
## the speed test's late game does (LifeDev.clean_cells, every hex level 5). Then the _process of
## each script in WATCH is taken off the engine and called from here, once a frame with the
## engine's own delta, so its time is known without a line changed in it. Lumi stands still, or
## with --lw-walk is carried round a ring so land, animals and guides have to follow.
##
##   godot --headless --fixed-fps 60 --path . res://tools/late_world/bench.tscn -- --fresh --orbit \
##       --no-intro --no-steam --lw-late [--lw-walk] [--lw-s=20] [--lw-out=FILE]

const WATCH: Array[String] = ["res://fauna/fauna.gd", "res://robots/sphere/sphere_crew.gd", "res://planet/sphere/sphere_bot.gd",
	"res://planet/sphere/sphere_streamer.gd", "res://plants/town_green.gd", "res://story/objectives.gd", "res://story/waypoint.gd"]
const RINGS: int = 8

var _by: Dictionary = {}  # path -> Array[Node]
var _us: Dictionary = {}  # path -> Array of microseconds
var _frames: PackedInt64Array = []
var _on := false
var _record := false
var _last := 0
var _walk := false
var _ang := 0.0
var _so: SliceOrbit
var _home := Vector3.ZERO


static func arg(key: String, fallback: String = "") -> String:
	for a: String in OS.get_cmdline_user_args():
		if a == "--" + key:
			return "1"
		if a.begins_with("--" + key + "="):
			return a.split("=", true, 1)[1]
	return fallback


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _process(delta: float) -> void:
	var now := Time.get_ticks_usec()
	if _record and _last > 0:
		_frames.append(now - _last)
	_last = now
	if not _on:
		return
	if _walk:
		_carry(delta)
	for path: String in _by:
		var t0 := Time.get_ticks_usec()
		for n: Node in _by[path]:
			if is_instance_valid(n) and n.is_inside_tree() and n.can_process():
				n.call("_process", delta)
		if _record:
			(_us[path] as Array).append(Time.get_ticks_usec() - t0)


## Lumi round a 60 m ring at a quick walk, always on the ground.
func _carry(delta: float) -> void:
	var patch: Node3D = _so.w.get("patch")
	_ang += delta * 6.0 / 60.0
	var up := _home.normalized()
	var side := SphereMath.any_perpendicular(up)
	var at := _home + side.rotated(up, _ang) * 60.0
	patch.global_position = _so.globe.terrain.ground(at.normalized()) + at.normalized() * 0.1


static func stat(v: PackedInt64Array) -> Dictionary:
	if v.is_empty():
		return {}
	var s := v.duplicate()
	s.sort()
	var sum := 0
	for x: int in s:
		sum += x
	return {"mean": sum / s.size(), "median": s[s.size() >> 1], "p99": s[mini(s.size() - 1, int(s.size() * 0.99))], "max": s[-1]}


func _collect() -> void:
	_by.clear()
	for path: String in WATCH:
		_by[path] = []
		_us[path] = []
	for n: Node in get_tree().root.find_children("*", "", true, false):
		var s: Script = n.get_script()
		if s != null and _by.has(s.resource_path) and n.is_processing():
			(_by[s.resource_path] as Array).append(n)
			n.set_process(false)


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	while true:
		await get_tree().process_frame
		var w: Node = get_tree().current_scene
		_so = w.get("orbit") as SliceOrbit if w and w.get("orbit") != null else null
		if _so and _so.globe and not Loader.active and w.get("patch") != null:
			break
		if Time.get_ticks_msec() - t0 > 300000:
			print("[late-world] FAIL no world")
			get_tree().quit(2)
			return
	seed(int(arg("lw-seed", "11")))
	for i: int in 60:
		await get_tree().process_frame
	var grown := 0
	if arg("lw-late") != "":
		var core: Node = _so.w.find_child("CoreCharge", true, false)
		if core:
			core.process_mode = Node.PROCESS_MODE_DISABLED
		for n: Node in _so.w.get_children():
			if n is CellVerdure:
				(n as CellVerdure).instant = true
		grown = LifeDev.clean_cells(_so, _so.globe.grid.cells_around(_so.globe.start_cell(), RINGS), 5)
	var crew: SphereCrew = _so.crews.crew if _so.crews else null
	if crew:
		var around := _so.globe.grid.cells_around(_so.globe.start_cell(), 2)
		for i: int in int(arg("lw-robots", "6")):
			crew.spawn(["scoopie", "scoopie", "haulbug"][i % 3], 0, around[(i + 1) % around.size()], _so.globe.start_cell(), "LW-%d" % i)
	for i: int in int(arg("lw-settle", "1800")):  # animals walk in, plants fill, the land settles
		await get_tree().process_frame
	_home = (_so.w.get("patch") as Node3D).global_position
	_walk = arg("lw-walk") != ""
	_collect()
	_on = true
	for i: int in 120:
		await get_tree().process_frame
	_record = true
	for i: int in int(float(arg("lw-s", "20")) * 60.0):
		await get_tree().process_frame
	_record = false
	var out := {"late": arg("lw-late") != "", "walk": _walk, "hexes_grown": grown, "frame_us": stat(_frames), "scripts": {}}
	var total := 0
	for path: String in WATCH:
		var s := stat(PackedInt64Array(_us[path]))
		out.scripts[path] = s
		total += int(s.get("mean", 0))
		print("[late-world] %-44s n=%d %s" % [path, (_by[path] as Array).size(), str(s)])
	print("[late-world] frame %s, watched scripts %d us" % [str(out.frame_us), total])
	for f: Node in _by["res://fauna/fauna.gd"]:
		if is_instance_valid(f):
			var c: Dictionary = f.call("census")
			out["census"] = c
			print("[late-world] animals %d, %s, drawn %s" % [(f.get("animals") as Array).size(), str(c), str(f.get("_counts"))])
			if f.get("PROF") != null:
				print("[late-world] PROF ", f.get("PROF"))
	var to := arg("lw-out")
	if to != "":
		var fa := FileAccess.open(to, FileAccess.WRITE)
		fa.store_string(JSON.stringify(out, "  "))
		fa.close()
	get_tree().quit(0)
