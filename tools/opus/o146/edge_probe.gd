extends SceneTree
## O146 (docs/opus/O146.md): building-edge cells round every Verdance base. Builds each base as
## a walk-in does, lays the counted dirty cells that touch a building, and for every live piece
## asks where Lumi's real body (cylinder r 0.5 m, 0.95 m tall, 0.25 m hover) can stand, whether
## that spot leads out to open ground, and whether the scoop (origin 0.25 m ahead, reach 2.4 m,
## no line-of-sight test in the game) then takes the piece. Compares with TargetReach.
##
## godot --headless --path . -s res://tools/opus/o146/edge_probe.gd -- --fresh --orbit --no-intro \
##     --orbit-planet=verdance --save-dir=o146 [--o146-hubs=N] [--o146-r=200]
##
## Lines: [o146] ... ; final "[o146] RESULT planet=P ... fail=N" (exit 1 when N > 0).


var _so: Node = null
var _t0: int = 0
var _frames: int = 0
var _phase: int = 0


func _initialize() -> void:
	_t0 = Time.get_ticks_msec()
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	_frames += 1
	if Time.get_ticks_msec() - _t0 > int(_arg_f("o146-quit", 900.0) * 1000.0):
		print("[o146] TIMEOUT phase=%d" % _phase)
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
	var p: RefCounted = load("res://tools/opus/o146/edge_ledger.gd").new(g, _so)
	print("[o146] world up in %d ms, planet=%s hubs=%d order=%s" % [Time.get_ticks_msec() - _t0, g.get("planet_id"), g.get("sites").size(), "edge"])
	var fails: int = int(await p.call("run", self, int(_arg_f("o146-hubs", 99.0)), _arg_f("o146-r", 200.0), int(_arg_f("o146-from", 0.0))))
	print("[o146] RESULT planet=%s fail=%d (%d ms)" % [g.get("planet_id"), fails, Time.get_ticks_msec() - _t0])
	quit(1 if fails > 0 else 0)


static func _arg_s(k: String, d: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="):
			return a.split("=")[1]
	return d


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
