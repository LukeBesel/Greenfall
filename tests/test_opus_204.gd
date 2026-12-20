extends GutTest
## O204: a full crew (48 visible + 12 off-screen Scoopies, 4 Haul Bugs) on an
## all-dirty level-5 test globe, run for the same game time at 60, 20, 10 and
## 5 frames a second. Work done, junk collected, bales and sales should follow
## game time, not frames; the cost of one tick should not snowball (no backlog).
## docs/opus/O201.md.

var _g5: SphereGrid
var _t5: SphereTerrain
var _world_state: Dictionary


class FakeWorld extends Node3D:
	var _cubes_root: Node3D
	var depot: Node3D = null

	func add_cube(c: JunkCube) -> void:
		_cubes_root.add_child(c)


func before_all() -> void:
	_g5 = SphereGrid.new()
	_g5.generate(5)
	_g5.radius_m = SphereGrid.radius_for(5, 10.0)
	_t5 = SphereTerrain.new(_g5, 7)


func before_each() -> void:
	_world_state = GameState.world.duplicate(true)


func after_each() -> void:
	GameState.world = _world_state


func _run(hz: float, seconds: float, seed_: int) -> Dictionary:
	seed(seed_)
	var cells := SphereCells.new(_g5.cell_count())
	cells.refresh_all()
	var surface := SphereSurface.new(_g5.radius_m)
	surface.height_fn = _t5.height
	surface.cell_fn = func(q: Vector3, _h: int) -> int: return _g5.cell_at(q)
	surface.center_fn = func(k: int) -> Vector3: return _g5.centers[k]
	var w := FakeWorld.new()
	add_child(w)
	w._cubes_root = Node3D.new()
	w.add_child(w._cubes_root)
	var crew := SphereCrew.new()
	w.add_child(crew)
	crew.setup(_g5, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = 100
	crew.depot_cell = 100
	crew.world = w
	crew.add_cube_fn = Callable(w, "add_cube")
	crew.set_process(false)
	crew.bale_view.set_process(false)
	var lumi := Node3D.new()
	w.add_child(lumi)
	lumi.global_position = surface.ground(_g5.centers[100])
	crew.focus = lumi
	var ring: PackedInt32Array = _g5.cells_around(100, 3)
	for i: int in 60:
		crew.spawn("scoopie", i % 4, ring[i % ring.size()])
	for i: int in 4:
		crew.spawn("haulbug", 1, 100)
	var dt := 1.0 / hz
	var t := 0.0
	var worst_us := 0
	var tick_us: Array[int] = []
	var frames := 0
	while t < seconds:
		var t0 := Time.get_ticks_usec()
		for u: Dictionary in crew.robots():
			if u["bot"] != null:
				(u["bot"] as SphereBot).set_process(false)
				(u["bot"] as SphereBot).step(dt)
		crew.tick(dt)
		var us := Time.get_ticks_usec() - t0
		tick_us.append(us)
		worst_us = maxi(worst_us, us)
		t += dt
		frames += 1
	var junk := 0.0
	var cleaned := 0.0
	var near := 0
	for u: Dictionary in crew.robots():
		junk += float(u["log"]["junk"])
		cleaned += float(u["log"]["cells"])
		if u["bot"] != null:
			near += 1
	var units_left := 0.0
	for c: int in _g5.cell_count():
		if cells.is_dirty(c):
			units_left += cells.junk[c]
	# Tick cost in the first and last fifth of the run (a backlog grows it).
	var n5: int = maxi(1, tick_us.size() / 5)
	var first := 0.0
	var last := 0.0
	for i: int in n5:
		first += tick_us[i]
		last += tick_us[tick_us.size() - 1 - i]
	var out := {"hz": hz, "junk": junk, "cells": cleaned, "bales": crew.bales.size(), "cashed": crew.cashed, "near": near,
		"frames": frames, "worst_ms": worst_us / 1000.0, "first_ms": first / n5 / 1000.0, "last_ms": last / n5 / 1000.0,
		"ms_per_game_s": (first + last) / (2.0 * n5) / 1000.0 * hz}
	w.free()
	return out


func test_full_crew_work_follows_game_time() -> void:
	var secs := float(OS.get_environment("O204_SECONDS")) if OS.get_environment("O204_SECONDS") != "" else 240.0
	for s: int in [1, 2]:
		var rows: Array = []
		for hz: float in [60.0, 20.0, 10.0, 5.0]:
			var r := _run(hz, secs, s)
			rows.append(r)
			print("[o204] seed %d %s" % [s, JSON.stringify(r)])
		var ref: Dictionary = rows[0]
		for r: Dictionary in rows:
			# Junk collected within 10% of the 60 Hz run at 20 and 10 Hz.
			if float(r["hz"]) >= 10.0:
				assert_almost_eq(float(r["junk"]), float(ref["junk"]), float(ref["junk"]) * 0.10, "seed %d %d Hz junk" % [s, int(r["hz"])])
			assert_eq(int(r["near"]), 48, "the visible budget holds at %d Hz" % int(r["hz"]))
			assert_lt(float(r["last_ms"]), float(r["first_ms"]) * 3.0 + 2.0, "no growing backlog at %d Hz" % int(r["hz"]))
