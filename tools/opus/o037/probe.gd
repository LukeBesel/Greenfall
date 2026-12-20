extends SceneTree
## O037 (docs/opus/O037.md): one remaining dirty cell outside signal. Runs the shipped boot scene,
## waits for the globe, sites and the start tidy, then load()s tools/opus/o037/last_cell.gd at
## runtime (a -s script must not name autoloads at compile time).
##
## godot --headless --path . -s res://tools/opus/o037/probe.gd -- --fresh --orbit --no-intro \
##     --orbit-planet=verdance --save-dir=o037x --o037-class=main_far|side|home [--o037-quit=S]
##
## Lines: [o037] ... ; final "[o037] RESULT ..." (exit 1 when no legal locator was found).

var _so: Node = null
var _t0: int = 0
var _phase: int = 0


func _initialize() -> void:
	_t0 = Time.get_ticks_msec()
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() - _t0 > int(_arg_f("o037-quit", 900.0) * 1000.0):
		print("[o037] TIMEOUT phase=%d" % _phase)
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
	var d: RefCounted = load("res://tools/opus/o037/last_cell.gd").new(_so)
	var fails: int = int(await d.call("run", self, _arg_s("o037-class", "main_far")))
	print("[o037] RESULT class=%s fail=%d (%d ms)" % [_arg_s("o037-class", "main_far"), fails, Time.get_ticks_msec() - _t0])
	quit(1 if fails > 0 else 0)


static func _arg_s(k: String, d: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="):
			return a.split("=")[1]
	return d


static func _arg_f(k: String, d: float) -> float:
	return float(_arg_s(k, str(d)))
