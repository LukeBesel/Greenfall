extends SceneTree
## O038 (docs/opus/O038.md): same-tick land and water reconciliation on the real game.
## Boots the shipped game fresh on a planet, waits for the globe, its sites and the start tidy, then
## runs tools/opus/o038/race_driver.gd, which finishes neighbouring (and identical) cells in one
## frame through Lumi's take, the crew's work and the unloaded catch-up, and checks independent
## ledgers after every frame and after a save and a semantic reload.
##
## godot --headless --path . -s res://tools/opus/o038/probe.gd -- --fresh --orbit --no-intro \
##     --orbit-planet=verdance --save-dir=o038x [--o038-seed=N] [--o038-trials=N] [--o038-quit=S]
##
## Lines: [o038] ...; final "[o038] RESULT ... fail=N" (exit 1 when N > 0).

var _so: Node = null
var _t0: int = 0
var _phase: int = 0


func _initialize() -> void:
	_t0 = Time.get_ticks_msec()
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() - _t0 > int(_arg_f("o038-quit", 900.0) * 1000.0):
		print("[o038] TIMEOUT phase=%d" % _phase)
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
	if so.get("sites") == null or so.get("crews") == null:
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
	print("[o038] world up in %d ms" % (Time.get_ticks_msec() - _t0))
	var d: RefCounted = load("res://tools/opus/o038/race_driver.gd").new(_so)
	d.set("robots_on", OS.get_cmdline_user_args().has("--o038-robots"))
	var fails: int = await d.call("run", self, int(_arg_f("o038-seed", 38.0)), int(_arg_f("o038-trials", 40.0)))
	print("[o038] RESULT planet=%s fail=%d (%d ms)" % [str(_so.get("globe").get("planet_id")), fails, Time.get_ticks_msec() - _t0])
	quit(1 if fails > 0 else 0)


static func _arg_f(k: String, d: float) -> float:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="):
			return float(a.split("=")[1])
	return d
