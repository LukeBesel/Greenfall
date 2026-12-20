extends SceneTree
## O031 (docs/opus/O031.md): every counted cell on one world, from the real game's own load.
## Runs the shipped boot scene (fresh game on the chosen planet), waits for the globe, the sites
## and the start area's tidy, then reconciles every ledger that says how much of the planet is
## clean and gives every counted cell a cleanup method. Read-only: it changes no game state until
## the optional --o031-towns phase (which builds every hub town, as visiting would).
##
## godot --headless --path . -s res://tools/opus/o031/count_probe.gd -- --fresh --orbit --no-intro \
##     --orbit-planet=verdance --save-dir=o031 [--o031-towns] [--o031-lumi] [--o031-quit=S]
##
## Lines: [o031] ... ; final "[o031] RESULT planet=P ... fail=N" (exit 1 when N > 0).


var _so: Node = null
var _t0: int = 0
var _frames: int = 0
var _phase: int = 0


func _initialize() -> void:
	_t0 = Time.get_ticks_msec()
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	_frames += 1
	if Time.get_ticks_msec() - _t0 > int(_arg_f("o031-quit", 900.0) * 1000.0):
		print("[o031] TIMEOUT phase=%d" % _phase)
		quit(2)
		return true
	if _phase == 0:
		_so = _find_slice(root)
		if _so != null and _ready_world(_so):
			_phase = 1
			_run.call_deferred()
	return false


func _ready_world(so: Node) -> bool:
	var g: Variant = so.get("globe")
	if g == null or not is_instance_valid(g) or g.get("site_manager") == null or g.get("field") == null:
		return false
	var sites: Variant = so.get("sites")
	if sites == null:
		return false
	var tidy: Node = so.get_node_or_null("StartJunkTidy")
	if tidy and tidy.has_method("done") and not bool(tidy.call("done")):
		return false
	return true


func _find_slice(n: Node) -> Node:
	var sc: Script = n.get_script()
	if sc and sc.get_global_name() == &"SliceOrbit":
		return n
	for c: Node in n.get_children():
		var r: Node = _find_slice(c)
		if r:
			return r
	return null


func _run() -> void:
	for k: int in 30:
		await process_frame
	var g: Node = _so.get("globe")
	var p: RefCounted = load("res://tools/opus/o031/count_ledger.gd").new(g, _so)
	print("[o031] world up in %d ms, planet=%s cells=%d hubs=%d" % [Time.get_ticks_msec() - _t0, g.get("planet_id"), g.get("cells").n, g.get("sites").size()])
	var fails: int = 0
	fails += int(p.call("report_ledgers", "load"))
	if _has("o031-towns-first"):
		fails += int(await p.call("build_towns", self))
	fails += int(p.call("report_classes", _has("o031-lumi")))
	if _has("o031-towns") and not _has("o031-towns-first"):
		fails += int(await p.call("build_towns", self))
		fails += int(p.call("report_ledgers", "towns"))
	print("[o031] RESULT planet=%s fail=%d (%d ms)" % [g.get("planet_id"), fails, Time.get_ticks_msec() - _t0])
	quit(1 if fails > 0 else 0)


static func _has(k: String) -> bool:
	for a: String in OS.get_cmdline_user_args():
		if a == "--" + k or a.begins_with("--" + k + "="):
			return true
	return false


static func _arg_f(k: String, d: float) -> float:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="):
			return float(a.split("=")[1])
	return d
