extends GutTest
## [tw-sea] The far shacks of Tidewell: none floats, none is buried, their steps come down to the ground,
## and no piece of the outskirts is gone while the mesh of its other build or its other state is made
## (planet/planets/tidewell/outskirts_field.gd _stand_in).

const Plan := preload("res://planet/planets/tidewell/outskirts_plan.gd")
const Meshes := preload("res://planet/planets/tidewell/outskirts_meshes.gd")
const Field := preload("res://planet/planets/tidewell/outskirts_field.gd")


func _world(freq: int) -> Dictionary:
	var grid := SphereGrid.for_freq(freq, GlobeSpec.HEX_M)
	var terrain := SphereTerrain.new(grid, 4471)
	var cells := SphereCells.new(grid.cell_count())
	var noise := FastNoiseLite.new()
	noise.seed = 4471
	noise.frequency = 2.2
	for c: int in grid.cell_count():
		cells.state[c] = 5 if noise.get_noise_3dv(grid.centers[c]) < 0.04 else 0
	var hubs: Array[Vector3] = [Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0.2, 0).normalized()]
	return {"planet": null, "grid": grid, "terrain": terrain, "cells": cells, "hubs": hubs, "seed": 4471, "keep_out": null, "focus": null}


## Metres the ground at (x, z) of a piece lies over the piece's own zero.
func _ground_at(p: Plan, xf: Transform3D, x: float, z: float) -> float:
	var at: Vector3 = xf * Vector3(x, 0, z)
	return p.terrain.R + p.terrain.height(at.normalized()) - at.length()


func test_no_shack_floats_or_sinks() -> void:
	var w: Dictionary = _world(60)
	(w["terrain"] as SphereTerrain).set_noise(14.0, 1.0 / 420.0, 1.2, 1.0 / 48.0)  # steeper than the planet's own noise
	var p := Plan.new()
	p.setup(w["grid"], w["terrain"], w["cells"], w["hubs"], 4471)
	# Where the steps end, read off the mesh: beyond the porch and its roof, within their width.
	var end := Vector2(0, INF)
	var mesh: ArrayMesh = Meshes.build(Plan.K_SHACK, 0, true)
	for s: int in mesh.get_surface_count():
		for v: Vector3 in mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
			if absf(v.x) < 0.7 and v.z > 2.9 and v.y < 0.3:
				end = Vector2(maxf(end.x, v.z), minf(end.y, v.y))
	assert_lt(end.y, 0.0, "the steps were found")
	var n: int = 0
	var hung: int = 0
	var buried: int = 0
	var short: int = 0
	var steepest: float = 0.0
	for c: int in p.grid.cell_count():
		for e: Array in p.decide(c):
			if int(e[0]) != Plan.K_SHACK:
				continue
			n += 1
			var xf: Transform3D = e[1]
			for foot: Vector2 in [Vector2(-2, -1.7), Vector2(2, -1.7), Vector2(2, 1.7), Vector2(-2, 1.7)]:
				var g: float = _ground_at(p, xf, foot.x, foot.y)
				steepest = maxf(steepest, -g)
				if g < -2.55:  # outskirts_meshes.gd _stilts(): 2.6 m down
					hung += 1
				if g > 0.7:  # the deck stands at 0.9
					buried += 1
			if _ground_at(p, xf, 0.0, end.x) < end.y - 0.03:
				short += 1
	gut.p("%d shacks, the ground falls %.2f m under one at most, %d with steps that end in the air" % [n, steepest, short])
	assert_gt(n, 20, "shacks to look at")
	assert_eq(hung, 0, "every stilt stands in the ground")
	assert_eq(buried, 0, "no porch under the ground")
	assert_eq(short, 0, "every shack's steps come down to the ground")


func _drawn(field: Node3D) -> int:
	var n: int = 0
	for ch: Node in field.get_children():
		if ch is MultiMeshInstance3D:
			n += (ch as MultiMeshInstance3D).multimesh.instance_count
	return n


## The most pieces that were missing in any frame until the field has settled again.
func _missing(field: Node3D, frames: int) -> int:
	var worst: int = 0
	for _i: int in frames:
		field.call("_process", 0.02)
		worst = maxi(worst, int((field.get("stats") as Dictionary)["items"]) - _drawn(field))
	return worst


func test_nothing_is_gone_while_its_new_mesh_is_made() -> void:
	var w: Dictionary = _world(40)
	var grid: SphereGrid = w["grid"]
	var cells: SphereCells = w["cells"]
	var focus := Node3D.new()
	add_child_autofree(focus)
	w["focus"] = focus
	var dir: Vector3 = (Vector3(0, 1, 0) + Vector3(0.55, 0, 0.1)).normalized()
	focus.global_position = (w["terrain"] as SphereTerrain).ground(dir)
	var field: Node3D = Field.new()
	add_child_autofree(field)
	field.call("setup", w)
	_missing(field, 400)
	assert_true(bool(field.call("is_settled")))
	var before: Dictionary = (field.get("stats") as Dictionary).duplicate()
	assert_eq(_drawn(field), int(before["items"]))
	# The land and the sea round him come clean: every piece changes its look, few of the new meshes are there.
	for c: int in grid.cells_within(dir, 420.0):
		if cells.state[c] == 5:
			cells.set_junk(c, 0.0)
		else:
			cells.set_state(c, 1)
	assert_eq(_missing(field, 400), 0, "all there while the clean looks are made")
	var after: Dictionary = field.get("stats")
	assert_gt(int(after["restored"]), 0)
	assert_gt(int(after["meshes"]), int(before["meshes"]), "new meshes were made meanwhile")
	assert_eq(_drawn(field), int(after["items"]))
