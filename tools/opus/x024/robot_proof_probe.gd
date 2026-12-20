extends SceneTree
## X024 (docs/opus/X024.md): Tidewell's counted land after the water is clean. For every counted
## land cell: which bases' crews can ever work it (production SphereCrew.haul_land: land joined to
## the base's scale, and the crew's region radius), whether that needs a sleeping main base, an
## optional remote base, or no base at all (Lumi only, who floats on Tidewell), and Lumi's reach.
## Read-only. Runs the shipped boot scene on a fresh Tidewell (same shape as tools/opus/o031).
##
## godot --headless --path . -s res://tools/opus/x024/island_probe.gd -- --fresh --orbit --no-intro \
##     --orbit-planet=tidewell --save-dir=x024 [--x024-lumi] [--x024-quit=S]
## Lines: [x024] ... ; final "[x024] RESULT ... fail=N" (exit 1 when N > 0).

var _so: Node = null
var _t0: int = 0
var _phase: int = 0
var _flown := false
var _fly: Script = null


func _initialize() -> void:
	_t0 = Time.get_ticks_msec()
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() - _t0 > int(_arg_f("x024-quit", 900.0) * 1000.0):
		print("[x024] TIMEOUT phase=%d" % _phase)
		quit(2)
		return true
	if _phase == 0:
		_so = _find_slice(root)
		if _so != null and _ready_world(_so):
			if _has("x024-campaign") and not _flown:
				_flown = true
				_fly = load("res://tools/opus/x024/fly.gd")
				root.add_child((_fly as GDScript).new())
				_so = null
				return false
			if _has("x024-campaign") and (not bool(_fly.call("on_tidewell")) or _so.is_queued_for_deletion() \
					or str((_so.get("globe") as Object).get("planet_id")) != "tidewell"):
				return false
			_phase = 1
			_run.call_deferred()
	return false


func _ready_world(so: Node) -> bool:
	var g: Variant = so.get("globe")
	if g == null or not is_instance_valid(g) or g.get("site_manager") == null or g.get("field") == null:
		return false
	if so.get("sites") == null:
		return false
	var w: Variant = so.get("w")
	if w == null or (w as Node).get("fleet") == null or ((w as Node).get("fleet") as Object).get("crew") == null:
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
	_so = _find_slice(root)
	var scr: GDScript = load("res://tools/opus/x024/robot_proof_ledger.gd")
	if scr == null or not scr.can_instantiate():
		print("[x024] ledger failed to load")
		quit(3)
		return
	var led: RefCounted = scr.new(_so)
	var fails: int = int(led.call("report", _has("x024-lumi")))
	print("[x024] RESULT planet=%s fail=%d (%d ms)" % [_so.get("globe").get("planet_id"), fails, Time.get_ticks_msec() - _t0])
	quit(1 if fails > 0 else 0)


func _has(k: String) -> bool:
	for a: String in OS.get_cmdline_user_args():
		if a == "--" + k or a.begins_with("--" + k + "="):
			return true
	return false


func _arg_f(k: String, d: float) -> float:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="):
			return float(a.get_slice("=", 1))
	return d
