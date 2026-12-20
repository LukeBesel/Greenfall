extends SceneTree
## O036 (docs/opus/O036.md): "Lift I clears all junk within 80 m of the start pad".
## Boots the shipped boot scene (fresh game on the chosen planet), waits for the globe, the sites
## and the start area's tidy, then hands over to tools/opus/o036/lift_driver.gd, which lists every
## junk piece, landmark and junk-looking prop within --o036-r (default 80) m of the start pad and
## checks it against the real pickup rules at Lift 0, Lift I and Lift II. A seed sweep then lays the
## same cells again from alternate field seeds and a heavy junk mix with the live world's callables.
##
## godot --headless --path . -s res://tools/opus/o036/probe.gd -- --fresh --orbit --no-intro \
##     --orbit-planet=verdance --save-dir=o036v [--o036-r=80] [--o036-seeds=40] [--o036-heavy] \
##     [--o036-quit=S]
##
## On a copy with the O036.md diff applied the sweep copies the live field's lift1_only ring too
## (printed as "+fix").
## Lines: [o036] ... ; final "[o036] RESULT planet=P ... fail=N" (exit 1 when N > 0).

var _so: Node = null
var _t0: int = 0
var _phase: int = 0


func _initialize() -> void:
	_t0 = Time.get_ticks_msec()
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() - _t0 > int(_arg_f("o036-quit", 900.0) * 1000.0):
		print("[o036] TIMEOUT phase=%d" % _phase)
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
	var d: RefCounted = load("res://tools/opus/o036/lift_driver.gd").new(g, _so)
	print("[o036] world up in %d ms, planet=%s" % [Time.get_ticks_msec() - _t0, g.get("planet_id")])
	var fails: int = int(await d.call("run", self))
	print("[o036] RESULT planet=%s fail=%d (%d ms)" % [g.get("planet_id"), fails, Time.get_ticks_msec() - _t0])
	quit(1 if fails > 0 else 0)


static func _arg_f(k: String, dv: float) -> float:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="):
			return float(a.split("=")[1])
	return dv
