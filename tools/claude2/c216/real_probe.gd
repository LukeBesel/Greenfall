extends SceneTree
## C216-C220 (docs/claude2/C216.md): the block's cases on a real planet layout. Boots the shipped
## game (fresh, --orbit) exactly as tools/opus/o027/haul_stress.gd does (opus/O027-6762a034,
## 48cafe938: reused boot pattern, not its code), waits for the globe and its crew, then hands the
## real grid, a copy of the real cells, the real surface, hubs, scale points and blocked cells to
## logi_cases.gd. The live world is left untouched (its crew has no robots on a fresh game).
## Simulated results on real geometry: production SphereCrew far records, no earned play.
##
## godot --headless --path . -s res://tools/claude2/c216/real_probe.gd -- --fresh --orbit --no-intro \
##     --orbit-planet=verdance --save-dir=c216 --c2-hub=1 --c2-cases=216,217,218,219,220 [--c2-seeds=3]

var _so: Node = null
var _t0: int = 0
var _phase: int = 0


func _initialize() -> void:
	_t0 = Time.get_ticks_msec()
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() - _t0 > int(_arg_f("c2-quit", 3000.0) * 1000.0):
		print("[c2] TIMEOUT phase=%d" % _phase)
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


func _p(d: Variant) -> void:
	print("[c2] " + JSON.stringify(d))


func _run() -> void:
	for k: int in 20:
		await process_frame
	var real: Node = _so.get("crews").get("crew")
	var cases: Script = load("res://tools/claude2/c216/logi_cases.gd")
	var hubs: PackedInt32Array = real.get("hubs")
	var ri := clampi(int(_arg_f("c2-hub", 1.0)), 0, hubs.size() - 1)
	var world := {"hubs": hubs, "home": int(real.get("hub_cell")), "rings": int(real.get("rings")), "depots": real.get("depots"),
		"depot_points": real.get("depot_points"), "blocked": real.get("blocked"), "planet": str(real.get("planet_id")),
		"crossing": real.get("crossing"), "use_crossing": true}
	var ctx := {"grid": real.get("grid"), "cells": real.get("cells"), "surface": real.get("surface"), "world": world, "hub": hubs[ri],
		"clean_type": _arg_s("c2-clean-type", "scoopie")}
	_p({"case": "world", "ms": Time.get_ticks_msec() - _t0, "planet": world["planet"], "cells": (ctx["cells"] as SphereCells).n, "hubs": hubs.size(),
		"hub_index": ri, "hub": hubs[ri], "rings": world["rings"], "region_m": float(real.call("region_m")), "blocked": (world["blocked"] as Dictionary).size(),
		"sha": _arg_s("c2-sha", "?")})
	var which := _arg_s("c2-cases", "216,217,218,219,220").split(",")
	var seeds := int(_arg_f("c2-seeds", 3.0))
	var age := _arg_f("c2-age", 30.0)
	var policies: Array = [["live", {}], ["age", {"age_m_per_min": age}], ["oldest", {}], ["assign", {}], ["minimax", {"age_m_per_min": age}]]
	if "overlap" in which or "219" in which:
		_p(cases.call("overlap", ctx))
	if "216" in which:
		for s: int in seeds:
			_p(cases.call("c216", ctx, 3, 2, 600.0, 216 + s, 5.0))
	if "217" in which:
		for s: int in seeds:
			var live: Dictionary = cases.call("live_run", ctx, 6, 1, 900.0, 217 + s)
			(live["crew"] as Node).free()
			for h: int in [1, 2]:
				var r: Dictionary = cases.call("c217", ctx, live["feed"], h, int(_arg_f("c2-n", 8.0)), int(_arg_f("c2-windows", 10.0)), 217 + s)
				var sm: Dictionary = cases.call("c217_summary", r)
				sm["seed"] = 217 + s
				_p(sm)
	if "218" in which:
		for s: int in seeds:
			for ch: Array in [[4, 1], [4, 2], [4, 3]]:
				for p: Array in policies:
					var w := Time.get_ticks_msec()
					var r: Dictionary = cases.call("c218", ctx, ch[0], ch[1], _arg_f("c2-seconds", 3600.0), 218 + s, p[0], p[1], _arg_f("c2-out", 220.0), int(_arg_f("c2-patch", 24.0)))
					r["wall_ms"] = Time.get_ticks_msec() - w
					_p(r)
	if "219" in which:
		var bases: PackedInt32Array = cases.call("close_bases", ctx, int(_arg_f("c2-bases", 2.0)))
		if bases.size() < 2:
			_p({"case": "c219", "skipped": "no two bases share haul ground"})
		else:
			for cfg: Array in [["live", true, false], ["live", false, true], ["assign", true, false]]:
				_p(cases.call("c219", ctx, bases, int(_arg_f("c2-trials", 60.0)), 219, cfg[0], {"cross_base": true}, 1, cfg[1], cfg[2]))
	if "220" in which:
		for s: int in seeds:
			for ch: Array in [[6, 2], [4, 1]]:
				var live: Dictionary = cases.call("live_run", ctx, ch[0], ch[1], _arg_f("c2-seconds", 3600.0), 220 + s)
				(live["crew"] as Node).free()
				for r: Dictionary in cases.call("c220", ctx, live["feed"], ch[1], _arg_f("c2-seconds", 3600.0), 220 + s, policies):
					r["seed"] = 220 + s
					r["c"] = ch[0]
					_p(r)
				if s == 0:
					for r: Dictionary in cases.call("c220_exact", ctx, live["feed"], ch[1], int(_arg_f("c2-n", 8.0)), int(_arg_f("c2-windows", 10.0)), 220 + s, policies):
						_p(r)
	_p({"case": "done", "ms": Time.get_ticks_msec() - _t0})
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
