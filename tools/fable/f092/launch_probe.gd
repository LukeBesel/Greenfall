extends SceneTree
## [F092] One launch of the game, measured for comparison with other launches of the same build.
##
## What it records, without changing any project file:
##   - time from process start to the loader's end, and to the first frames of play
##   - every blocking asset load the game's own tracer knows (AssetLib: models, parts, simplified
##     meshes, ground textures), each with its duration and the GDScript call chain that asked
##   - the main thread's CPU and wall time over the load
##
## The call chains come from a copy of art/asset_lib.gd held in memory for this run only: after
## each `traced.append(...)` and at the top of `_trace_time` one line calls back into this probe.
## The file on disk is not touched, and without this probe the game runs its own code.
##
##   XDG_DATA_HOME=/abs/profile godot --headless --path . -s tools/fable/f092/launch_probe.gd -- \
##       --orbit --no-intro --load-report [--fresh] --launch-json=/abs/out.json [--launch-play=8]
##
## Without --fresh the game continues the profile's save when there is one and writes saves.

var _t_proc: int = 0          # ticks at _initialize (process start is ~0 on this clock)
var _stage: int = 0
var _budget: Script
var _seen: bool = false
var _json: String = ""
var _play_s: float = 6.0
var _loads: Array = []        # {id, at_us, us, chain, frame, yield}
var _open: Dictionary = {}    # id -> index into _loads
var _frame: int = 0
var _ready_us: int = 0
var _cpu0: int = 0
var _cpu_ready: int = 0
var _frames_at_ready: int = 0
var _worst_us: int = 0
var _last_us: int = 0
var _patched: int = 0
var _spy: Spy
var _res: Array = []          # every resource the engine loaded: {path, at_us, main, chain, frame, yield, gap_us}
var _lock := Mutex.new()
var _last_main: int = -1      # index of the main thread's latest load in _res (for the gap)


## Sits in front of the engine's loaders, notes who asks for what, and declines, so the real
## loader does the work. Dependencies of a file arrive here too, with the same call chain.
class Spy extends ResourceFormatLoader:
	var probe: SceneTree

	func _recognize_path(_path: String, _type: StringName) -> bool:
		return true

	func _load(path: String, _original: String, _threads: bool, _cache: int) -> Variant:
		probe.call("_on_res", path, get_stack())
		return ERR_SKIP


static func _cpu_us() -> int:
	var f := FileAccess.open("/proc/thread-self/schedstat", FileAccess.READ)
	if f == null:
		return 0
	@warning_ignore("integer_division")
	return int(f.get_line().get_slice(" ", 0)) / 1000


func _initialize() -> void:
	_t_proc = Time.get_ticks_usec()
	_cpu0 = _cpu_us()
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--launch-json="):
			_json = a.get_slice("=", 1)
		elif a.begins_with("--launch-play="):
			_play_s = float(a.get_slice("=", 1))
	_spy = Spy.new()
	_spy.probe = self
	ResourceLoader.add_resource_format_loader(_spy, true)
	Engine.set_meta(&"f092_load", _on_load)
	Engine.set_meta(&"f092_time", _on_time)


## In-memory copy of the asset library with the two call-backs. Returns how many lines it added.
func _patch() -> int:
	var s: GDScript = load("res://art/asset_lib.gd")
	var out: PackedStringArray = []
	var n: int = 0
	for line: String in s.source_code.split("\n"):
		out.append(line)
		var body: String = line.strip_edges()
		var indent: String = line.left(line.length() - line.strip_edges(true, false).length())
		if body.begins_with("traced.append("):
			out.append(indent + "Engine.get_meta(&\"f092_load\").call(traced[-1])")
			n += 1
		elif body.begins_with("static func _trace_time("):
			out.append("\tEngine.get_meta(&\"f092_time\").call(id, Time.get_ticks_usec() - t0)")
			n += 1
	s.source_code = "\n".join(out)
	var err: Error = s.reload(true)
	if err != OK:
		push_error("[f092] the in-memory asset library did not compile: %d" % err)
		return -1
	return n


func _on_load(id: String) -> void:
	var chain: PackedStringArray = []
	for fr: Dictionary in get_stack().slice(1):  # 0 is this function
		chain.append("%s:%d %s" % [str(fr["source"]).trim_prefix("res://"), int(fr["line"]), fr["function"]])
	_open[id] = _loads.size()
	_loads.append({"id": id, "at_us": Time.get_ticks_usec() - _t_proc, "us": -1, "chain": chain, "frame": _frame,
		"yield": str(_budget.get("last_at")) if _budget else "", "main": OS.get_thread_caller_id() == OS.get_main_thread_id()})


func _on_res(path: String, stack: Array) -> void:
	var now: int = Time.get_ticks_usec()
	var chain: PackedStringArray = []
	for fr: Dictionary in stack.slice(1):
		chain.append("%s:%d %s" % [str(fr["source"]).trim_prefix("res://"), int(fr["line"]), fr["function"]])
	var main: bool = OS.get_thread_caller_id() == OS.get_main_thread_id()
	_lock.lock()
	if main:
		if _last_main >= 0 and int(_res[_last_main]["gap_us"]) < 0:
			_res[_last_main]["gap_us"] = now - _t_proc - int(_res[_last_main]["at_us"])
		_last_main = _res.size()
	_res.append({"path": path, "at_us": now - _t_proc, "main": main, "chain": chain, "frame": _frame,
		"yield": str(_budget.get("last_at")) if _budget else "", "gap_us": -1})
	_lock.unlock()


func _on_time(id: String, us: int) -> void:
	# _trace_time names a texture by file name and a part by its cache key; match the open load.
	for k: String in _open:
		if k == id or k.ends_with("/" + id.trim_prefix("tex:")) or k == "part:" + id.trim_prefix("part:"):
			_loads[_open[k]]["us"] = us
			_open.erase(k)
			return


func _process(_d: float) -> bool:
	_frame += 1
	var now: int = Time.get_ticks_usec()
	_lock.lock()
	if _last_main >= 0 and int(_res[_last_main]["gap_us"]) < 0:  # the frame ended: the load and what its caller did with it are over
		_res[_last_main]["gap_us"] = now - _t_proc - int(_res[_last_main]["at_us"])
	_lock.unlock()
	if _stage == 0:  # first frame: the autoloads exist now
		_budget = load("res://systems/build_budget.gd")
		_patched = _patch()
		change_scene_to_file.call_deferred(str(ProjectSettings.get_setting("application/run/main_scene")))
		_stage = 1
		return false
	if _stage == 1:
		if _budget.get("current") != null:
			_seen = true
		elif _seen:
			_ready_us = now - _t_proc
			_cpu_ready = _cpu_us() - _cpu0
			_frames_at_ready = _frame
			_stage = 2
			_last_us = now
		return false
	if _stage == 2:
		_worst_us = maxi(_worst_us, now - _last_us)
		_last_us = now
		if now - _t_proc - _ready_us < int(_play_s * 1e6):
			return false
		_stage = 3
		_report()
		return true
	return true


func _report() -> void:
	var total: int = 0
	var timed: int = 0
	var by_chain: Dictionary = {}
	for l: Dictionary in _loads:
		var us: int = maxi(int(l["us"]), 0)
		total += us
		if int(l["us"]) >= 0:
			timed += 1
		# The chain's game-side caller: the first frame outside the asset library itself.
		var who: String = "?"
		for c: String in l["chain"]:
			if not c.begins_with("art/asset_lib.gd"):
				who = c
				break
		var row: Array = by_chain.get(who, [0, 0])
		row[0] += 1
		row[1] += us
		by_chain[who] = row
	print("[f092] loader done %.2f s after start (%d frames), main-thread CPU %.2f s; worst frame in the first %.0f s of play %.0f ms" % [
		_ready_us / 1e6, _frames_at_ready, _cpu_ready / 1e6, _play_s, _worst_us / 1000.0])
	print("[f092] %d blocking asset loads traced (%d timed, %.0f ms), %d patch lines" % [_loads.size(), timed, total / 1000.0, _patched])
	var rows: Array = []
	for k: String in by_chain:
		rows.append([by_chain[k][1], by_chain[k][0], k])
	rows.sort()
	rows.reverse()
	for r: Array in rows.slice(0, 15):
		print("[f092]   %6.1f ms  %3d loads  %s" % [r[0] / 1000.0, r[1], r[2]])
	_report_res()
	if _json != "":
		var fa := FileAccess.open(_json, FileAccess.WRITE)
		if fa != null:
			fa.store_string(JSON.stringify({"ready_us": _ready_us, "cpu_ready_us": _cpu_ready, "frames": _frames_at_ready,
				"worst_play_frame_us": _worst_us, "loads": _loads, "res": _res}, "\t"))


## Every resource load, grouped by the game-side call chain that asked for it. A chain's time is
## the sum, over its main-thread loads, of the time to the next main-thread load or the end of
## the frame: an upper bound that takes in what the caller did with the file (instancing, merging).
func _report_res() -> void:
	ResourceLoader.remove_resource_format_loader(_spy)
	var main_n: int = 0
	var by: Dictionary = {}
	for r: Dictionary in _res:
		if int(r["at_us"]) > _ready_us:
			continue
		var who: String = "(engine or a worker, no script frame)"
		for c: String in r["chain"]:
			if not c.begins_with("art/asset_lib.gd") and not c.begins_with("tools/fable/"):
				who = c
				break
		if not bool(r["main"]):
			who = "worker: " + who
		else:
			main_n += 1
		var row: Array = by.get(who, [0, 0])
		row[0] += 1
		row[1] += maxi(int(r["gap_us"]), 0)
		by[who] = row
	print("[f092] %d resource loads up to the loader's end, %d on the main thread, from %d call sites" % [_res.size(), main_n, by.size()])
	var rows: Array = []
	for k: String in by:
		rows.append([by[k][1], by[k][0], k])
	rows.sort()
	rows.reverse()
	for r: Array in rows.slice(0, 25):
		print("[f092]   %7.1f ms  %4d files  %s" % [r[0] / 1000.0, r[1], r[2]])
