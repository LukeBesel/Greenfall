extends SceneTree
## [F091] Where a long frame's time goes, without touching the game. Runs the game's own main
## scene and cuts every frame into parts by where the engine is in its loop:
##
##   physics:await   code resumed by `await physics_frame` (before any node's _physics_process)
##   physics:nodes   every node's _physics_process
##   physics:server  the physics step itself and what follows it
##   idle:await      code resumed by `await process_frame` (the loader's build slices land here)
##   idle:nodes      every node's _process
##   idle:after      deferred calls, timers, tweens, freed nodes, then the wait for the next frame
##
## Each part gets wall time and this thread's CPU time (Linux: /proc/thread-self/schedstat). Wall
## far above CPU means the main thread waited (another process, a lock, a worker); equal means it
## worked. Frames over --probe-ms (default 60) are printed with the latest build yield, the nodes
## that entered the tree in the frame (by script, with counts) and how many physics steps ran.
##
##   godot --headless --path . -s tools/fable/f091/frame_probe.gd -- --fresh --orbit --no-intro \
##       --load-report --quit-after=30 [--probe-ms=60] [--probe-json=/abs/out.json] [--probe-slice-ms=48]
##
## --probe-slice-ms=N holds the loader's work slice at N ms a frame (through BuildBudget's own
## play_slice_us field), as the Mac build caps it at 24 to 48 ms. Off a Mac the slice otherwise
## grows to 400 ms when frames are slow, and steps that could have yielded are run together.
## With the cap on, a long frame is one step that cannot be split as the code stands.
##
## Nothing in the project is changed; the two probe nodes do nothing but take the time.

const PARTS: Array[String] = ["physics:await", "physics:nodes", "physics:server", "idle:await", "idle:nodes", "idle:after"]


class Mark extends Node:
	var probe: SceneTree
	var first: bool = false

	func _physics_process(_d: float) -> void:
		probe.call("_cut", "physics:await" if first else "physics:nodes")

	func _process(_d: float) -> void:
		probe.call("_cut", "idle:await" if first else "idle:nodes")


var _t: int = 0
var _c: int = 0
var _wall: Dictionary = {}
var _cpu: Dictionary = {}
var _steps: int = 0
var _added: Dictionary = {}
var _frame: int = 0
var _limit_us: int = 60000
var _json: String = ""
var _slice_us: int = 0
var _rows: Array = []
var _totals_wall: Dictionary = {}
var _totals_cpu: Dictionary = {}
var _in_physics: bool = false
var _started: bool = false


static func _cpu_us() -> int:
	var f := FileAccess.open("/proc/thread-self/schedstat", FileAccess.READ)
	if f == null:
		return 0
	@warning_ignore("integer_division")
	return int(f.get_line().get_slice(" ", 0)) / 1000


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--probe-ms="):
			_limit_us = int(a.get_slice("=", 1)) * 1000
		elif a.begins_with("--probe-slice-ms="):
			_slice_us = int(a.get_slice("=", 1)) * 1000
		elif a.begins_with("--probe-json="):
			_json = a.get_slice("=", 1)
	for first: bool in [true, false]:
		var m := Mark.new()
		m.probe = self
		m.first = first
		m.name = "F091Mark%s" % ("First" if first else "Last")
		m.process_priority = -2147483648 if first else 2147483647
		m.process_physics_priority = m.process_priority
		m.process_mode = Node.PROCESS_MODE_ALWAYS
		root.add_child(m)
	node_added.connect(_on_node)
	_t = Time.get_ticks_usec()
	_c = _cpu_us()
	change_scene_to_file.call_deferred(str(ProjectSettings.get_setting("application/run/main_scene")))


func _on_node(n: Node) -> void:
	var s: Script = n.get_script()
	var key: String = s.resource_path.get_file() if s != null and s.resource_path != "" else n.get_class()
	_added[key] = int(_added.get(key, 0)) + 1


func _cut(part: String) -> void:
	var now: int = Time.get_ticks_usec()
	var cpu: int = _cpu_us()
	_wall[part] = int(_wall.get(part, 0)) + now - _t
	_cpu[part] = int(_cpu.get(part, 0)) + cpu - _c
	_t = now
	_c = cpu


func _physics_process(_d: float) -> bool:
	# Called at the start of each physics step: what ran since the last cut belongs to the step
	# before (its server part), or to the frame before (its tail).
	_cut("physics:server" if _in_physics else "idle:after")
	if not _in_physics:
		_close()
	_in_physics = true
	_steps += 1
	return false


func _process(_d: float) -> bool:
	_cut("physics:server" if _in_physics else "idle:after")
	if _slice_us > 0:
		if _budget == null:
			_budget = load("res://systems/build_budget.gd")
		var cur: Object = _budget.get("current")
		if cur != null and int(cur.get("play_slice_us")) != _slice_us:
			cur.set("play_slice_us", _slice_us)
			cur.set("_slice_us", _slice_us)
	if not _in_physics:
		_close()
	_in_physics = false
	return false


## The frame ends when the next one's first callback arrives.
func _close() -> void:
	if not _started:
		_started = true
		_wall.clear()
		_cpu.clear()
		_added.clear()
		_steps = 0
		return
	_frame += 1
	var wall: int = 0
	var cpu: int = 0
	for p: String in PARTS:
		wall += int(_wall.get(p, 0))
		cpu += int(_cpu.get(p, 0))
		_totals_wall[p] = int(_totals_wall.get(p, 0)) + int(_wall.get(p, 0))
		_totals_cpu[p] = int(_totals_cpu.get(p, 0)) + int(_cpu.get(p, 0))
	if wall >= _limit_us or cpu >= _limit_us:
		var parts: Dictionary = {}
		var text: String = ""
		for p: String in PARTS:
			if int(_wall.get(p, 0)) >= 2000:
				parts[p] = [int(_wall[p]), int(_cpu.get(p, 0))]
				text += " %s %.0f/%.0f" % [p, int(_wall[p]) / 1000.0, int(_cpu.get(p, 0)) / 1000.0]
		var top: Array = []
		for k: String in _added:
			top.append([int(_added[k]), k])
		top.sort()
		top.reverse()
		var names: String = ""
		for row: Array in top.slice(0, 8):
			names += " %s x%d" % [row[1], row[0]]
		var at: String = _last_yield()
		print("[f091] frame %d: %.0f ms wall, %.0f ms cpu, %d physics steps, last yield '%s' | wall/cpu ms:%s | entered:%s" % [
			_frame, wall / 1000.0, cpu / 1000.0, _steps, at, text, names if names != "" else " -"])
		_rows.append({"frame": _frame, "wall_us": wall, "cpu_us": cpu, "steps": _steps, "last_yield": at, "parts": parts, "entered": _added.duplicate()})
	_wall.clear()
	_cpu.clear()
	_added.clear()
	_steps = 0


## The loader's latest build yield. Looked up at run time: this script is compiled before the
## project's autoloads exist, so it cannot name a game class that uses one.
var _budget: Script


func _last_yield() -> String:
	if _budget == null:
		_budget = load("res://systems/build_budget.gd")
	return str(_budget.get("last_at")) if _budget != null else ""


func _finalize() -> void:
	var text: String = ""
	for p: String in PARTS:
		text += " %s %.0f/%.0f" % [p, int(_totals_wall.get(p, 0)) / 1000.0, int(_totals_cpu.get(p, 0)) / 1000.0]
	print("[f091] %d frames; totals wall/cpu ms:%s" % [_frame, text])
	if _json != "":
		var f := FileAccess.open(_json, FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify({"frames": _frame, "limit_us": _limit_us, "long": _rows, "totals_wall_us": _totals_wall, "totals_cpu_us": _totals_cpu}, "\t"))
