extends Node
## [tw-sea] The node behind tools/tw_outskirts_preview.gd (see there for the flags): waits for the
## globe, calls planet/planets/tidewell/hooks.gd outskirts() and serves the --tw-* dev flags.

const Plan := preload("res://planet/planets/tidewell/outskirts_plan.gd")

var _so: Node
var _node: Node3D
var _wait: float = 0.0
var _went: bool = false
var _reported: bool = false
var _t: float = 0.0
var _eye: Camera3D
var _tour: PackedStringArray = []
var _tour_at: int = -1
var _tour_wait: float = 0.0
var _ab: int = -1
var _ab_t: int = 0
var _ab_hold: bool = false


func _find(n: Node, depth: int) -> Node:
	var o: Variant = n.get("orbit")
	if o is SliceOrbit:
		return o
	if depth > 0:
		for ch: Node in n.get_children():
			var r: Node = _find(ch, depth - 1)
			if r:
				return r
	return null


func _process(delta: float) -> void:
	_wait -= delta
	if _node == null:
		if _wait > 0.0:
			return
		_wait = 0.5
		_so = _find(get_tree().root, 3)
		var so: SliceOrbit = _so as SliceOrbit
		if so == null or so.globe == null or so.sites == null or so.sites.sm == null or so.w.get("patch") == null or so.globe.streamer == null:
			return
		_node = so.w.get_node_or_null("TideOutskirts")
		if _node == null:
			var hubs: Array[Vector3] = []
			for s: Dictionary in so.sites.sm.sites:
				hubs.append((s["dir"] as Vector3).normalized())
			var ctx := {"planet": so.globe.planet, "grid": so.globe.grid, "terrain": so.globe.terrain, "cells": so.globe.cells, "hubs": hubs,
				"seed": int(so.globe.seed_value), "keep_out": so.globe.yard_keep_out(), "focus": so.w.get("patch")}
			var hooks: GDScript = load("res://planet/planets/tidewell/hooks.gd")
			_node = hooks.call("outskirts", so.w, ctx)
			var fld: SphereField = so.globe.field
			if fld != null and not fld.pile_block.is_valid():
				fld.pile_block = Callable(_node, "is_track_cell")
				fld.before_lay = Callable(_node, "ensure_decided")
			if fld != null and not fld.keep_out.is_valid():  # no YardKeepOut on this planet: the node's own footprints
				fld.keep_out = Callable(_node, "blocks")
			print("[tw-outskirts] attached: %d hubs, %d routes, keep_out=%s" % [hubs.size(), (_node.get("plan") as Plan).routes.size(), ctx["keep_out"] != null])
		return
	_t += delta
	if _eye != null and not _eye.current:
		_eye.make_current()
	if Loader.active:  # the loading screen is still up
		_t = 0.0
		return
	if DevHooks.has("tw-tour"):  # a software-rendered frame takes seconds: do the frames' worth of deciding now
		for _i: int in 80:
			if bool(_node.call("is_settled")):
				break
			_node.call("_process", 0.0)
	if not bool(_node.call("is_settled")):
		return
	if DevHooks.has("tw-tour"):
		_tour_step(delta)
		return
	if not _went and DevHooks.has("tw-goto"):
		_went = true
		_goto()
		return
	if not _reported and DevHooks.has("tw-report") and _t > DevHooks.get_f("tw-report", 5.0):
		_reported = true
		_report()


func _goto(spec: String = "", clean_m: float = -1.0) -> void:
	var so: SliceOrbit = _so as SliceOrbit
	var plan: Plan = _node.get("plan")
	var a: PackedStringArray = (spec if spec != "" else DevHooks.get_s("tw-goto", "shack")).split(",")
	if clean_m < 0.0 and DevHooks.has("tw-clean"):
		clean_m = DevHooks.get_f("tw-clean", 80.0)
	var kind: int = Plan.NAMES.find(a[0])
	var lumi: Node3D = so.w.get("patch")
	var from: Vector3 = lumi.global_position
	var best: Array = []
	var bd: float = INF
	for reach: float in [450.0, 1100.0, 2400.0]:
		for c: int in so.globe.grid.cells_within(from.normalized(), reach):
			for e: Array in plan.decide(c):
				if int(e[0]) != kind:
					continue
				var d: float = (e[1] as Transform3D).origin.distance_to(from)
				if d < bd and d > 30.0:
					bd = d
					best = e
		if not best.is_empty():
			break
	if best.is_empty():
		print("[tw-outskirts] goto: no %s within 2.4 km" % a[0])
		return
	var xf: Transform3D = best[1]
	var up: Vector3 = xf.origin.normalized()
	var z: Vector3 = (xf.basis.z - up * xf.basis.z.dot(up)).normalized()
	var x: Vector3 = up.cross(z)
	var at: Vector3 = xf.origin + z * (float(a[1]) if a.size() > 1 else 12.0) + x * (float(a[2]) if a.size() > 2 else 0.0)
	var d2: Vector3 = at.normalized()
	var look: Vector3 = (xf.origin - at)
	look = (look - d2 * look.dot(d2)).normalized()
	(lumi as Patch).place_on_sphere(d2 * (so.globe.terrain.R + so.globe.terrain.height(d2) + 0.6 + (float(a[3]) if a.size() > 3 else 0.0)), look)
	so.cam.reset_frame(look)
	so.cam.snap()
	print("[tw-outskirts] goto %s: %.0f m away, on %s" % [a[0], bd, "water" if plan.is_water(so.globe.grid.cell_at(d2)) else "land"])
	if DevHooks.has("tw-eye") or _tour.size() > 0:
		# A free camera on the piece: back, side, up metres in its own frame (a[4..6], else --tw-eye).
		var ev: PackedStringArray = DevHooks.get_s("tw-eye", "16,6,5").split(",")
		var eb: float = float(a[4]) if a.size() > 4 else float(ev[0])
		var es: float = float(a[5]) if a.size() > 5 else (float(ev[1]) if ev.size() > 1 else 6.0)
		var eu: float = float(a[6]) if a.size() > 6 else (float(ev[2]) if ev.size() > 2 else 5.0)
		if _eye == null:
			_eye = Camera3D.new()
			_eye.fov = 55.0
			_eye.far = 3000.0
			so.w.add_child(_eye)
		_eye.global_position = xf.origin + z * eb + x * es + up * eu
		_eye.look_at(xf.origin + up * 1.2, up)
		_eye.make_current()
	if clean_m > 0.0:
		var n: int = 0
		var cells: SphereCells = so.globe.cells
		var land := PackedInt32Array()
		for c: int in so.globe.grid.cells_within(xf.origin.normalized(), clean_m):
			if cells.state[c] == Plan.WATER:
				cells.set_junk(c, 0.0)
			else:
				land.append(c)
			n += 1
		LifeDev.clean_cells(so, land, 2)
		print("[tw-outskirts] cleaned %d hexes round it" % n)


func _report() -> void:
	var so: SliceOrbit = _so as SliceOrbit
	var plan: Plan = _node.get("plan")
	var lumi: Node3D = so.w.get("patch")
	var counts: Dictionary = {}
	var wrong: int = 0
	var in_yard: int = 0
	var water: int = 0
	var view: PackedInt32Array = so.globe.grid.cells_within(lumi.global_position.normalized(), 440.0)
	for c: int in view:
		if plan.is_water(c):
			water += 1
		for e: Array in plan.decide(c):
			var k: int = e[0]
			counts[Plan.NAMES[k]] = int(counts.get(Plan.NAMES[k], 0)) + 1
			var at: Vector3 = (e[1] as Transform3D).origin.normalized()
			var wet: bool = plan.is_water(so.globe.grid.cell_at(at))
			if (Plan.WHERE[k] == 0 and wet) or (Plan.WHERE[k] == 1 and not wet):
				wrong += 1
			if plan.hub_edge_m(at) < 0.0:
				in_yard += 1
	print("[tw-outskirts] in 440 m: %d hexes (%d water) %s" % [view.size(), water, str(counts)])
	var tris: int = 0
	var draws: int = 0
	for ch: Node in _node.get_children():
		var mi: MultiMeshInstance3D = ch as MultiMeshInstance3D
		if mi == null or mi.multimesh.instance_count == 0:
			continue
		var mt: int = 0
		for sf: int in mi.multimesh.mesh.get_surface_count():
			var arr: Array = mi.multimesh.mesh.surface_get_arrays(sf)
			mt += ((arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() if arr[Mesh.ARRAY_INDEX] != null else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
			draws += 1
		print("[tw-outskirts]   %-22s x%-4d %6d tris each" % [mi.name, mi.multimesh.instance_count, mt])
		tris += mt * mi.multimesh.instance_count
	print("[tw-outskirts] drawn: %d triangles in %d draw calls" % [tris, draws])
	print("[tw-outskirts] stats %s wrong_cell=%d in_yard=%d %s" % [str(_node.get("stats")), wrong, in_yard, "PASS" if wrong == 0 and in_yard == 0 else "FAIL"])


## --tw-tour="KIND,back,side,up,eye_back,eye_side,eye_up[,clean_m];..." --tw-tour-dir=/abs/dir
## [--tw-tour-frames=N]: goes to each piece in turn, waits N frames for the world to stream in, saves
## DIR/<n>_<kind>.png and quits after the last (rendered runs: one start, many pictures).
func _tour_step(delta: float) -> void:
	if _tour.is_empty():
		_tour = DevHooks.get_s("tw-tour", "shack").split(";", false)
		_tour_at = -1
		_tour_wait = 12.0
	_tour_wait -= 1.0
	if delta < 0.0 or _tour_wait > 0.0:
		return
	if _tour_at >= 0 and not _ab_hold:
		var img: Image = get_viewport().get_texture().get_image()
		var path: String = "%s/%d_%s.png" % [DevHooks.get_s("tw-tour-dir", "/tmp"), _tour_at, _tour[_tour_at].split(",")[0]]
		print("[tw-outskirts] shot %s %s stats %s" % [path, "ok" if img != null and img.save_png(path) == OK else "FAILED", str(_node.get("stats"))])
	if _ab >= 0 or (_tour_at == _tour.size() - 1 and DevHooks.has("tw-ab")):
		# --tw-ab: at the last stop, the same view with the outskirts drawn and hidden.
		_ab += 1
		if _ab > 0:
			print("[tw-outskirts] ab %s: draw_calls=%d prims=%d frame_ms=%.0f" % ["shown" if _ab == 1 else "hidden",
				int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)),
				int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)),
				(Time.get_ticks_msec() - _ab_t) / 6.0])
		if _ab < 2:
			_node.visible = _ab == 0
			_ab_t = Time.get_ticks_msec()
			_tour_wait = 6.0
			_tour_at = -2 if _tour_at < 0 else _tour_at
			_ab_hold = true
			return
		_node.visible = true
	_tour_at += 1
	if _tour_at >= _tour.size():
		_report()
		get_tree().quit()
		set_process(false)
		return
	var a: PackedStringArray = _tour[_tour_at].split(",")
	_goto(_tour[_tour_at], float(a[7]) if a.size() > 7 else 0.0)
	_tour_wait = DevHooks.get_f("tw-tour-frames", 9.0)
