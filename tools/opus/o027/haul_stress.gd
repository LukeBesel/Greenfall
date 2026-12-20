extends SceneTree
## O027 (docs/opus/O027.md): Haul Bug stress on a real planet layout. Boots the shipped game
## (fresh, --orbit), waits for the globe and its crew, then for each config builds a fresh
## production SphereCrew on the real grid, a copy of the real cells, the real surface, hubs,
## scale points and blocked (building) cells, and drives it with haul_bench.gd. The live world is
## left untouched (its crew has no robots on a fresh game). One JSON line per config: "[o027] {...}".
##
## godot --headless --path . -s res://tools/opus/o027/haul_stress.gd -- --fresh --orbit --no-intro \
##     --orbit-planet=verdance --save-dir=o027 --o027-hub=1 --o027-set=ratios --o027-seconds=3600 \
##     [--o027-keep=1.0,0.1] [--o027-seeds=1] [--o027-haul-tier=0] [--o027-only=C:H,...]

var _so: Node = null
var _t0: int = 0
var _phase: int = 0


func _initialize() -> void:
	_t0 = Time.get_ticks_msec()
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() - _t0 > int(_arg_f("o027-quit", 3000.0) * 1000.0):
		print("[o027] TIMEOUT phase=%d" % _phase)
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
	if g == null or not is_instance_valid(g) or g.get("field") == null or so.get("sites") == null:
		return false
	var crews: Variant = so.get("crews")
	if crews == null or crews.get("crew") == null:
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
	for k: int in 20:
		await process_frame
	var real: Node = _so.get("crews").get("crew")
	var bench: RefCounted = load("res://tools/opus/o027/haul_bench.gd").new()
	bench.grid = real.get("grid")
	bench.src_cells = real.get("cells")
	bench.surface = real.get("surface")
	bench.planet = str(real.get("planet_id"))
	bench.hubs = real.get("hubs")
	bench.depots = real.get("depots")
	bench.depot_points = real.get("depot_points")
	bench.blocked = real.get("blocked")
	bench.rings = int(real.get("rings"))
	bench.home_hub = int(real.get("hub_cell"))
	bench.crossing = real.get("crossing")
	var age := _arg_s("o027-age", "")
	if age != "":  # experiment: tools/opus/o027/aging_crew.gd (age credit in the pickup score)
		bench.crew_script = load("res://tools/opus/o027/aging_crew.gd")
		bench.crew_props = {"age_pull_m_per_min": float(age.split(":")[0]), "age_cap_min": float(age.split(":")[1]) if ":" in age else 60.0}
	var hubs: PackedInt32Array = bench.hubs
	print("[o027] world up in %d ms planet=%s cells=%d hubs=%d rings=%d region_m=%.0f blocked=%d sha=%s" % [Time.get_ticks_msec() - _t0, bench.planet,
		bench.src_cells.n, hubs.size(), bench.rings, float(real.call("region_m")), bench.blocked.size(), _arg_s("o027-sha", "?")])
	if _arg_f("o027-geom", 0.0) > 0.0:
		var geom: Script = load("res://tools/opus/o027/hub_geom.gd")
		geom.call("report", real, bench.planet)
		if _arg_f("o027-claims", -1.0) >= 0.0:
			geom.call("claims", real, int(_arg_f("o027-claims", 0.0)), 6)
		quit(0)
		return
	# A ready rig: research for the Haul Bug and the cleaner, like a mid-game save.
	if _arg_f("o027-bridge", 0.0) > 0.0:  # Bellford's bridge repaired (home hub's east bank opens)
		root.get_node("GameState").get("flags")["bellford_bridge_fixed"] = true
	var ri := int(_arg_f("o027-hub", 0.0))
	var hub: int = hubs[clampi(ri, 0, hubs.size() - 1)]
	var pairs: Array = []
	var only := _arg_s("o027-only", "")
	if only != "":
		for p: String in only.split(","):
			var ab := p.split(":")
			pairs.append([int(ab[0]), int(ab[1])])
	else:
		pairs = [[1, 0], [1, 1], [2, 1], [3, 1], [4, 1], [6, 1], [8, 1], [12, 1], [6, 2], [12, 2], [12, 3], [4, 4]]
	var keeps: Array = []
	for k: String in _arg_s("o027-keep", "1.0,0.1").split(","):
		keeps.append(float(k))
	var seeds := int(_arg_f("o027-seeds", 1.0))
	for keep: float in keeps:
		for p: Array in pairs:
			for s: int in seeds:
				var res: Dictionary = bench.call("run", {"hub": hub, "cleaners": p[0], "haulers": p[1], "keep": keep, "seed": 1 + s,
					"clean_type": _arg_s("o027-clean-type", "scoopie"), "clean_tier": int(_arg_f("o027-clean-tier", 0.0)),
					"haul_tier": int(_arg_f("o027-haul-tier", 0.0)), "strip_out_m": _arg_f("o027-strip", 0.0), "trace_s": _arg_f("o027-trace", 0.0), "trace_until": _arg_f("o027-trace-until", 600.0), "seconds": _arg_f("o027-seconds", 3600.0), "step": _arg_f("o027-step", 1.0)})
				res["hub_index"] = ri
				res["age"] = age
				print("[o027] " + JSON.stringify(res))
	print("[o027] DONE %d ms" % (Time.get_ticks_msec() - _t0))
	quit(0)


static func _arg_f(k: String, d: float) -> float:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="):
			return float(a.split("=")[1])
	return d


static func _arg_s(k: String, d: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="):
			return a.split("=")[1]
	return d
