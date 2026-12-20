extends GutTest
## [O056] Command-view data queries on a Verdance-sized globe (level 7, 163,842 cells).
## Real production objects: SphereCommand.refresh_signal (F051/F056 mask), CommandOverlay._draw
## (timed through a subclass), SphereCrew zones. Only the camera is placed by hand.
## Env: O056_FIXED=1 loads systems/opus/o056 patched copies (see docs/opus/O056.md).
## Run: godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tools/opus/o056/bench.gd -gexit

const FRAMES := 25

class SignalWorld extends Node:
	var orbit: SliceOrbit

class TimedOverlay extends CommandOverlay:
	var samples: Array[int] = []
	func _draw() -> void:
		var t := Time.get_ticks_usec()
		super._draw()
		samples.append(Time.get_ticks_usec() - t)

class TimedCommand extends SphereCommand:
	var samples: Array[int] = []
	func _process(d: float) -> void:
		var t := Time.get_ticks_usec()
		super._process(d)
		samples.append(Time.get_ticks_usec() - t)

var _g: SphereGrid
var _t: SphereTerrain
var _out: Array[String] = []


func before_all() -> void:
	var t0 := Time.get_ticks_msec()
	_g = SphereGrid.new()
	_g.generate(7)
	_g.radius_m = SphereGrid.radius_for(7, 10.0)
	_t = SphereTerrain.new(_g, 7)
	_log("grid level 7: %d cells, radius %.0f m, built in %d ms" % [_g.cell_count(), _g.radius_m, Time.get_ticks_msec() - t0])


func after_all() -> void:
	var f := FileAccess.open(OS.get_environment("O056_OUT") if OS.has_environment("O056_OUT") else "user://o056_bench.txt", FileAccess.WRITE)
	if f:
		f.store_string("\n".join(_out) + "\n")


func _log(s: String) -> void:
	_out.append(s)
	print("[o056] ", s)


static func _stats(a: Array[int]) -> String:
	if a.is_empty():
		return "n=0"
	var s := a.duplicate()
	s.sort()
	return "n=%d med=%.2f p90=%.2f max=%.2f ms" % [s.size(), s[s.size() / 2] / 1000.0, s[int(s.size() * 0.9)] / 1000.0, s[-1] / 1000.0]


## Sites spread over the globe (Fibonacci), site 0 at Lumi's cell.
func _sites(home: int, n: int) -> Array:
	var out: Array = [{"cell": home}]
	var ga := PI * (3.0 - sqrt(5.0))
	for i: int in range(1, n):
		var y := 1.0 - 2.0 * (i + 0.5) / n
		var r := sqrt(1.0 - y * y)
		var d := Vector3(cos(ga * i) * r, y, sin(ga * i) * r)
		out.append({"cell": _g.cell_at(d)})
	return out


## Like SphereCam's command pose: up h*cos(0.35), back h*sin(0.35), looking just ahead of the focus.
func _place(camera: Camera3D, surface: SphereSurface, up: Vector3, h: float) -> void:
	var fwd := SphereMath.tangent(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT, up).normalized()
	var ground := surface.ground(up)
	camera.global_position = ground + up * h * cos(0.35) - fwd * h * sin(0.35)
	camera.look_at(ground + fwd * h * 0.12, up)


func _scene(sites: Array, built: int, level: int, tier: int) -> Dictionary:
	var cells := SphereCells.new(_g.cell_count())
	var surface := SphereSurface.new(_g.radius_m)
	surface.height_fn = _t.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return _g.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return _g.centers[c]
	var crew := SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(_g, cells, null, surface, SphereSwarm.new(surface))
	var home: int = int(sites[0]["cell"])
	crew.hub_cell = home
	crew.depot_cell = home
	var lumi := Node3D.new()
	add_child_autofree(lumi)
	lumi.global_position = surface.ground(_g.centers[home])
	crew.focus = lumi
	var world := SignalWorld.new()
	add_child_autofree(world)
	crew.world = world
	world.orbit = autofree(SliceOrbit.new())
	world.orbit.globe = autofree(OrbitPlanet.new())
	var sm: SiteManager = autofree(SiteManager.new())
	world.orbit.globe.site_manager = sm
	sm.grid = _g
	sm.sites.assign(sites)
	var b := PackedByteArray()
	var lv := PackedInt32Array()
	for i: int in sites.size():
		b.append(1 if i < built else 0)
		lv.append(level)
	sm.built = b
	sm.levels = lv
	GameState.flags["signal_tower"] = tier
	var cmd: TimedCommand = TimedCommand.new()
	cmd.grid = _g
	cmd.crew = crew
	cmd.surface = surface
	var cam := SphereCam.new()
	cam.surface = surface
	cam.view = "command"
	cam.command_height = 400.0
	var camera := Camera3D.new()
	camera.far = 20000.0
	add_child_autofree(camera)
	cam.camera = camera
	_place(camera, surface, _g.centers[home], 400.0)
	cam.command_focus = _g.centers[home]
	add_child_autofree(cam)
	cam.set_process(false)
	cam.set_physics_process(false)
	cmd.cam = cam
	add_child_autofree(cmd)
	var ov := TimedOverlay.new()
	ov.cmd = cmd
	cmd.overlay = ov
	add_child_autofree(ov)
	return {"crew": crew, "cmd": cmd, "ov": ov, "cells": cells, "home": home, "sm": sm, "camera": camera}


## Paint `n` clean cells: nearest-first around Lumi (`near`), else a far band ~1.2 km away.
func _paint(sc: Dictionary, n: int, near: bool) -> int:
	var crew: SphereCrew = sc.crew
	var home: int = sc.home
	var centre: int = home if near else _g.cell_at(SphereMath.advance(_g.centers[home], SphereMath.tangent(Vector3.FORWARD, _g.centers[home]).normalized(), 1200.0 / _g.radius_m)[0])
	var r := 1
	var list := PackedInt32Array()
	while true:
		list = _g.cells_around(centre, r)
		if list.size() >= n:
			break
		r += 1
	var z := {}
	for i: int in n:
		z[list[i]] = true
	crew.zones["clean"] = z
	crew._zone_hub.clear()
	crew._patches.clear()
	return n


func _measure(label: String, sc: Dictionary) -> void:
	var cmd: TimedCommand = sc.cmd
	var ov: TimedOverlay = sc.ov
	var t := Time.get_ticks_usec()
	cmd.refresh_signal(1.0)
	var refresh := Time.get_ticks_usec() - t
	var incells: int = cmd.coverage.cell_total() if cmd.coverage else -1
	# a pure query pass, separately
	var fr: Array[int] = []
	var zl: Array[int] = []
	var zh: Array[int] = []
	var cl: Array[int] = []
	var reach := cmd.cam.command_height * 2.5 + 42.0
	var z: Dictionary = sc.crew.zones.get("clean", {})
	for i: int in 5:
		t = Time.get_ticks_usec()
		var nearby := cmd.coverage.frame(cmd.cam.command_focus, reach)
		fr.append(Time.get_ticks_usec() - t)
		t = Time.get_ticks_usec()
		var k := 0
		for c: int in z:
			if not cmd.in_signal(c):
				continue
			if sc.crew.zone_cell_done("clean", c):
				continue
			k += 1
		zl.append(Time.get_ticks_usec() - t)
		t = Time.get_ticks_usec()
		cmd.zone_here()
		zh.append(Time.get_ticks_usec() - t)
		t = Time.get_ticks_usec()
		CommandOverlay.card_lines(cmd, 900.0)
		cl.append(Time.get_ticks_usec() - t)
	ov.samples.clear()
	cmd.samples.clear()
	for i: int in FRAMES:
		await get_tree().process_frame
	_log("%s | signal %d cells, rebuild %.1f ms | draw %s | cmd._process %s | frame() %s | zone loop %s | zone_here %s | card %s" % [
		label, incells, refresh / 1000.0, _stats(ov.samples), _stats(cmd.samples), _stats(fr), _stats(zl), _stats(zh), _stats(cl)])


## Equivalence of the O056 shortcuts with the original answers, on every cell / painted cell.
func _check(label: String, sc: Dictionary) -> void:
	var cmd: TimedCommand = sc.cmd
	cmd.refresh_signal(1.0)
	var m = cmd.coverage
	var bad := 0
	for c: int in _g.cell_count():
		if m.covers(c) != m.sees_cell(c):
			bad += 1
	assert_eq(bad, 0, "%s: covers == sees_cell on all %d cells" % [label, _g.cell_count()])
	for h: float in [30.0, 70.0, 400.0, 1600.0]:
		var reach := h * 2.5 + 42.0
		var ref := PackedInt32Array()
		var f: Vector3 = cmd.cam.command_focus.normalized()
		var lim: float = cos(reach / _g.radius_m)
		for c: int in m.cells():
			if _g.centers[c].dot(f) >= lim:
				ref.append(c)
		assert_eq(m.frame(cmd.cam.command_focus, reach), ref, "%s: frame() at %d m" % [label, h])
		assert_eq(m.frame(cmd.cam.command_focus, reach), ref, "%s: frame() memo at %d m" % [label, h])
	# The paint loop's reach shortcut: a painted hex past the survey reach never passes the
	# original on-screen test (checked on every painted cell plus a ring of probes, 5 heights).
	var ov: TimedOverlay = sc.ov
	var pad := Rect2(Vector2(-80, -80), ov.size + Vector2(160, 160))
	var cand: Array = (sc.crew.zones.get("clean", {}) as Dictionary).keys()
	for k: int in range(0, 6000, 3):
		var d: Vector3 = SphereMath.advance(_g.centers[sc.home], SphereMath.tangent(Vector3(sin(k), 0.3, cos(k)), _g.centers[sc.home]).normalized(), float(k % 3000) / _g.radius_m)[0]
		cand.append(_g.cell_at(d))
	var beyond := 0
	var shown := 0
	for h: float in [30.0, 70.0, 150.0, 400.0, 1600.0]:
		var far_shown := 0.0
		_place(sc.camera, sc.crew.surface, _g.centers[sc.home], h)
		var lim := cos((h * 2.5 + 42.0) / _g.radius_m)
		for c: Variant in cand:
			if _g.centers[int(c)].dot(_g.centers[sc.home]) >= lim:
				continue
			beyond += 1
			var poly: PackedVector2Array = ov._hex(sc.camera, sc.crew.surface, int(c))
			if poly.size() >= 3 and pad.has_point(poly[0]):
				shown += 1
				far_shown = maxf(far_shown, _g.great_circle_m(_g.centers[int(c)], _g.centers[sc.home]))
		_log("%s: height %d m, survey reach %d m, farthest painted hex on screen past it %d m" % [label, h, h * 2.5 + 42.0, far_shown])
	# The O056 view pyramid (patched tree only): a hex it rejects never passes the on-screen test.
	if ov.has_method("view_pyramid"):
		var rejected := 0
		var wrong := 0
		for h: float in [30.0, 70.0, 150.0, 400.0, 1600.0]:
			_place(sc.camera, sc.crew.surface, _g.centers[sc.home], h)
			var planes: Array[Plane] = ov.view_pyramid(sc.camera, pad)
			for c: Variant in cand:
				if ov.outside_view(planes, sc.crew.surface.ground(_g.centers[int(c)])):
					rejected += 1
					var poly2: PackedVector2Array = ov._hex(sc.camera, sc.crew.surface, int(c))
					if poly2.size() >= 3 and pad.has_point(poly2[0]):
						wrong += 1
		_log("%s: view pyramid rejected %d of %d cell-poses, %d of them would have been drawn" % [label, rejected, cand.size() * 5, wrong])
		assert_eq(wrong, 0, "%s: the view pyramid never hides a drawn hex" % label)
	_place(sc.camera, sc.crew.surface, _g.centers[sc.home], 400.0)
	_log("%s: %d cell-poses past the survey reach, %d of them pass the on-screen test" % [label, beyond, shown])
	# Not an assertion: the survey's reach is not a bound on what is on screen (see O056.md).


func test_bench() -> void:
	var prev: Dictionary = GameState.flags.duplicate()
	var home := _g.cell_at(Vector3(0.3, 0.8, 0.5).normalized())
	# 1) Lumi alone, tiers 0..4, no paint.
	for tier: int in 5:
		var sc := _scene(_sites(home, 1), 0, 1, tier)
		await _measure("lumi tier %d, paint 0" % tier, sc)
	# 2) Growing relay network (10 sites), all built, levels 1..5, tier 4.
	for level: int in [1, 3, 5]:
		var sc := _scene(_sites(home, 10), 10, level, 4)
		await _measure("10 bases L%d tier 4, paint 0" % level, sc)
	# 3) Painted regions under full signal.
	for n: int in [500, 2000, 8000, 30000]:
		var sc := _scene(_sites(home, 10), 10, 5, 4)
		_paint(sc, n, true)
		await _measure("10 bases L5 tier 4, paint %d near" % n, sc)
		if n == 8000:
			_check("paint 8000 near", sc)
	# 4) Painted then signal shrank (paint outside signal), Lumi tier 0, bases dark.
	for n: int in [2000, 30000]:
		var sc := _scene(_sites(home, 10), 1, 1, 0)
		_paint(sc, n, false)
		await _measure("home only tier 0, paint %d far (out of signal)" % n, sc)
	# 5) Zoomed in and out at full signal with 8000 painted (camera heights the view allows).
	for h: float in [70.0, 1600.0]:
		var sc := _scene(_sites(home, 10), 10, 5, 4)
		_paint(sc, 8000, true)
		sc.cmd.cam.command_height = h
		_place(sc.camera, sc.crew.surface, _g.centers[home], h)
		await _measure("10 bases L5 tier 4, paint 8000 near, height %d m" % h, sc)
	var sc3 := _scene(_sites(home, 10), 6, 3, 2)
	_check("6 of 10 bases L3 tier 2", sc3)
	GameState.flags = prev
