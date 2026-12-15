extends GutTest
## F093: the candidate reduce_to (leftover rule asked once) ends in the same
## field state as the shipped one, and asks the rule far less often.

const FastReduce := preload("res://systems/fable/f093/fast_reduce.gd")

var _grid: SphereGrid
var _terrain: SphereTerrain


func before_all() -> void:
	_grid = SphereGrid.for_hex_size(7, 10.0)
	_terrain = SphereTerrain.new(_grid, 4471)


func _field() -> SphereField:
	var cells := SphereCells.new(_grid.cell_count())
	for c: int in _grid.cell_count():
		cells.set_junk(c, 1.0)
	return SphereField.new(_grid, _terrain, cells, 4471)


func _land(f: SphereField, n: int) -> Array[int]:
	var out: Array[int] = []
	var c := 0
	while out.size() < n and c < f.hex_count():
		if f.hex_water[c] == 0 and f.hex_hub[c] == 0:
			out.append(c)
		c += 37
	return out


## Everything about a cell that a save, the ledger or a listener could see.
func _state(f: SphereField, c: int, flips: Array, swept: Array) -> Dictionary:
	var alive := PackedInt32Array()
	for pid: int in f.pieces_in(c):
		alive.append(f.piece_alive[pid])
	return {"clean": f.hex_clean[c], "left": snappedf(f.hex_left[c], 0.000001), "alive": alive,
		"count": f.cleaned_count, "flips": flips.duplicate(), "swept_cells": swept.duplicate()}


func _run(fast: bool, c: int, steps: Array, hidden_every: int, calls: Array) -> Dictionary:
	var f := _field()
	f.materialize(c)
	f.leftover_from = 0.8
	f.leftover_check = func(pid: int) -> bool:
		calls[0] += 1
		return hidden_every == 0 or pid % hidden_every != 0
	var flips: Array = []
	var swept: Array = []
	f.hex_became_clean.connect(func(id: int) -> void: flips.append(id))
	f.hex_swept.connect(func(id: int, _p: PackedInt32Array) -> void: swept.append(id))
	for left: float in steps:
		if fast:
			FastReduce.reduce_to(f, c, left)
		else:
			f.reduce_to(c, left)
	return _state(f, c, flips, swept)


func test_same_end_state_as_the_shipped_loop() -> void:
	var probe := _field()
	var cells := _land(probe, 6)
	assert_eq(cells.size(), 6)
	var rng := RandomNumberGenerator.new()
	rng.seed = 93
	var cases := 0
	var differ := 0
	var flipped_early := 0
	for c: int in cells:
		for hidden_every: int in [0, 1, 2, 3, 7]:  # 0: all findable, 1: none findable
			for round: int in 4:
				var steps: Array = []
				var left := 1.0
				for i: int in rng.randi_range(1, 4):
					left = maxf(0.0, left - rng.randf_range(0.02, 0.6))
					steps.append(left)
				if round == 0:
					steps = [0.0]
				var a := _run(false, c, steps, hidden_every, [0])
				var b := _run(true, c, steps, hidden_every, [0])
				cases += 1
				if a != b:
					differ += 1
					gut.p("differs: cell %d hidden %d steps %s\n shipped %s\n fast %s" % [c, hidden_every, steps, a, b])
				if a["clean"] == 1 and float(steps[-1]) > 0.06:
					flipped_early += 1
	assert_eq(differ, 0, "%d cases" % cases)
	assert_gt(flipped_early, 0, "the cases include the leftover rule firing before 95%")


func test_asks_the_rule_once_not_once_a_piece() -> void:
	var f := _field()
	var c := _land(f, 1)[0]
	var shipped := [0]
	var fast := [0]
	_run(false, c, [0.0], 0, shipped)
	_run(true, c, [0.0], 0, fast)
	assert_gt(shipped[0], 10, "shipped loop asks on every piece past 80%% (%d)" % shipped[0])
	assert_eq(fast[0], 0, "a tile going all the way clean needs no leftover question")
	var part := [0]
	_run(true, c, [0.1], 0, part)
	assert_lte(part[0], 1, "stopping at 90% asks once")


func test_restores_the_rule_and_ignores_cells_not_laid_out() -> void:
	var f := _field()
	var cells := _land(f, 2)
	var rule := func(_pid: int) -> bool: return true
	f.leftover_check = rule
	assert_eq(FastReduce.reduce_to(f, cells[1], 0.0).size(), 0, "no pieces made: nothing to take")
	f.materialize(cells[0])
	FastReduce.reduce_to(f, cells[0], 0.5)
	assert_eq(f.leftover_check, rule)
	assert_eq(f.hex_clean[cells[0]], 0)
