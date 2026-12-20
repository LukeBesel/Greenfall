extends SceneTree
## Claude 2 C206-C210 (docs/claude2/C206.md): the reach oracle over one real world.
## Runs the shipped boot scene (a fresh game on the chosen planet, private save dir), waits for
## the globe, the sites and the start area's tidy (as tools/opus/o031/count_probe.gd on
## opus/O031-6762a034 does), then hands over to sweep_run.gd.
##
## godot --headless --path . -s res://tools/claude2/c206/sweep.gd -- --fresh --orbit --no-intro \
##     --orbit-planet=verdance --save-dir=c206_verdance [--c206-stands=5] [--c206-hubs=99] \
##     [--c206-hinter=6] [--c206-cold-s=900] [--c206-no-cold] [--c206-no-hot] [--c206-quit=3000]
## Lines: "[c206] ..."; the last is "[c206] RESULT planet=P ...".

var _so: Node = null
var _t0: int = 0
var _phase: int = 0


func _initialize() -> void:
	_t0 = Time.get_ticks_msec()
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() - _t0 > int(arg_f("c206-quit", 3000.0) * 1000.0):
		print("[c206] TIMEOUT phase=%d" % _phase)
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
	if so.get("sites") == null:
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
	var run: RefCounted = load("res://tools/claude2/c206/sweep_run.gd").new()
	print("[c206] world up in %d ms" % (Time.get_ticks_msec() - _t0))
	await run.call("run", self, _so)
	_phase = 2
	print("[c206] END %d ms" % (Time.get_ticks_msec() - _t0))
	quit(0)


static func has(k: String) -> bool:
	for a: String in OS.get_cmdline_user_args():
		if a == "--" + k or a.begins_with("--" + k + "="):
			return true
	return false


static func arg_f(k: String, d: float) -> float:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="):
			return float(a.split("=")[1])
	return d
