extends SceneTree
## O166 (docs/opus/O166.md): deterministic junk identities across opposite chunk load orders.
## Boots the shipped boot scene (fresh game on the chosen planet), waits for the globe, the sites
## and the start area's tidy, then hands over to tools/opus/o166/order_driver.gd, which lays the same
## cells into fresh SphereFields (the live world's callables, masks and junk set) in opposite orders
## and compares every piece's identity (cell, slot, model, place, size, volume), Parts and wrecks.
##
## godot --headless --path . -s res://tools/opus/o166/probe.gd -- --fresh --orbit --no-intro \
##     --orbit-planet=verdance --save-dir=o166v [--o166-r=300] [--o166-far] [--o166-quit=S]
##
## Lines: [o166] ... ; final "[o166] RESULT planet=P ... fail=N" (exit 1 when N > 0).

var _so: Node = null
var _t0: int = 0
var _phase: int = 0


func _initialize() -> void:
	_t0 = Time.get_ticks_msec()
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() - _t0 > int(_arg_f("o166-quit", 900.0) * 1000.0):
		print("[o166] TIMEOUT phase=%d" % _phase)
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
	for k: int in 60:  # the start site's prefab and colliders settle
		await physics_frame
	var g: Node = _so.get("globe")
	var d: RefCounted = load("res://tools/opus/o166/order_driver.gd").new(g, _so)
	print("[o166] world up in %d ms, planet=%s" % [Time.get_ticks_msec() - _t0, g.get("planet_id")])
	var fails: int = int(await d.call("run", self))
	print("[o166] RESULT planet=%s fail=%d (%d ms)" % [g.get("planet_id"), fails, Time.get_ticks_msec() - _t0])
	quit(1 if fails > 0 else 0)


static func _arg_f(k: String, dv: float) -> float:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="):
			return float(a.split("=")[1])
	return dv
