extends SceneTree
## O039 (docs/opus/O039.md): administrative sections (hub regions) on one world, from the real
## game's own load. Boots scenes/boot.tscn as a fresh game on the chosen planet (same pattern as
## tools/opus/o031/count_probe.gd on opus/O031-6762a034), waits for the globe, the sites and the
## start-area tidy, then runs tools/opus/o039/section_census.gd.
##
## godot --headless --path . -s res://tools/opus/o039/section_probe.gd -- --fresh --orbit --no-intro \
##     --orbit-planet=<id> --save-dir=o039 [--o039-towns] [--o039-claim] [--o039-away] [--o039-lay] [--o039-quit=S]
##
## --o039-towns: build every hub town first (as visiting each base does), then census.
## --o039-claim: wake every far yard in memory and ask the live crew which counted cells it claims.
## --o039-away:  one robot per hub, every far yard woken, then OrbitCrews.catch_up for a long absence.
## --o039-lay:   lay every dirty counted cell (SphereField.materialize + relocate_blocked) to find
##               cells with junk on the ledger but no piece to scoop, then ask who can finish them.
## Lines: [o039] ... ; final "[o039] RESULT planet=P fail=N" (exit 1 when N > 0).

var _so: Node = null
var _t0: int = 0
var _phase: int = 0


func _initialize() -> void:
	_t0 = Time.get_ticks_msec()
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() - _t0 > int(_arg_f("o039-quit", 900.0) * 1000.0):
		print("[o039] TIMEOUT phase=%d" % _phase)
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
	var g: Node = _so.get("globe")
	var sc: GDScript = load("res://tools/opus/o039/section_census.gd")
	if sc == null or not sc.can_instantiate():
		print("[o039] census script failed to load")
		quit(3)
		return
	var cen: RefCounted = sc.new(g, _so)
	print("[o039] world up in %d ms, planet=%s cells=%d sites=%d" % [Time.get_ticks_msec() - _t0, g.get("planet_id"), g.get("cells").n, g.get("sites").size()])
	var fails: int = 0
	if _has("o039-towns"):
		await cen.call("build_towns", self)
	fails += int(cen.call("census"))
	if _has("o039-claim"):
		fails += int(cen.call("claim_check"))
	if _has("o039-away"):
		fails += int(cen.call("away_check"))
	if _has("o039-lay"):
		fails += int(cen.call("finishers"))
	print("[o039] RESULT planet=%s fail=%d (%d ms)" % [g.get("planet_id"), fails, Time.get_ticks_msec() - _t0])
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
