extends GutTest
## [F093] Asking the leftover rule once per cell write (systems/fable/f093/reduce_once.gd) leaves
## the field exactly as SphereField.reduce_to does, with a fraction of the checks. Twin fields
## from the same seed, the fixture of tests/test_hex_leftovers.gd. docs/fable/F093.md.

const ReduceOnce := preload("res://systems/fable/f093/reduce_once.gd")

var _grid: SphereGrid
var _terrain: SphereTerrain
var _calls: int = 0


func before_all() -> void:
	_grid = SphereGrid.for_hex_size(7, 10.0)
	_terrain = SphereTerrain.new(_grid, 4471)


func _field() -> SphereField:
	var cells := SphereCells.new(_grid.cell_count())
	for c: int in _grid.cell_count():
		cells.set_junk(c, 1.0)
	var f := SphereField.new(_grid, _terrain, cells, 4471)
	f.leftover_from = 0.8
	return f


func _cell(k: int) -> int:
	return _grid.cell_at(Vector3(0.4 + 0.07 * k, 0.6 - 0.05 * k, -0.7 + 0.11 * k).normalized())


## A cell's whole state as text: flags, what is left, every piece alive or not, the field's count.
func _state(f: SphereField, c: int) -> String:
	var alive: PackedByteArray = []
	for pid: int in f.pieces_in(c):
		alive.append(f.piece_alive[pid])
	return "%d|%s|%s|%d|%s" % [f.hex_clean[c], var_to_str(f.hex_left[c]), var_to_str(f.hex_total[c]), f.cleaned_count, alive.hex_encode()]


## Runs the same writes on twin fields, one through the game's reduce_to and one through
## reduce_once; `hide` says which pieces Lumi cannot find. Returns [differences, checks game, checks once].
func _twin(c: int, lefts: Array, hide: Callable) -> Array:
	var a := _field()
	var b := _field()
	a.materialize(c)
	b.materialize(c)
	var ca: Array[int] = [0]
	var cb: Array[int] = [0]
	a.leftover_check = func(pid: int) -> bool:
		ca[0] += 1
		return not bool(hide.call(a, pid))
	b.leftover_check = func(pid: int) -> bool:
		cb[0] += 1
		return not bool(hide.call(b, pid))
	var ea: Array = []
	var eb: Array = []
	a.hex_became_clean.connect(func(id: int) -> void: ea.append(id))
	b.hex_became_clean.connect(func(id: int) -> void: eb.append(id))
	var bad: int = 0
	for left: float in lefts:
		var ga: PackedInt32Array = a.reduce_to(c, left)
		var gb: PackedInt32Array = ReduceOnce.reduce_to(b, c, left)
		if _state(a, c) != _state(b, c) or ea != eb:
			bad += 1
		if a.hex_clean[c] == 0 and ga != gb:  # no flip: the walk itself must be the same
			bad += 1
	return [bad, ca[0], cb[0]]


func test_whole_cell_written_clean_is_the_same_with_one_check_at_most() -> void:
	var bad: int = 0
	var game: int = 0
	var once: int = 0
	for k: int in 12:
		var r: Array = _twin(_cell(k), [0.0], func(_f: SphereField, _pid: int) -> bool: return false)
		bad += int(r[0])
		game += int(r[1])
		once += int(r[2])
	gut.p("[f093] 12 cells written clean: the game asked the check %d times, once-per-write %d times" % [game, once])
	assert_eq(bad, 0, "12 cells: same flags, same ledger, same pieces, same events")
	assert_gt(game, 12 * 5, "the game asks again after every piece between 80% and 95%")
	assert_lte(once, 12, "one question a cell at most")


func test_partial_steps_like_a_robot_are_the_same() -> void:
	var bad: int = 0
	var game: int = 0
	var once: int = 0
	for k: int in 12:
		var r: Array = _twin(_cell(k), [0.9, 0.7, 0.5, 0.3, 0.18, 0.12, 0.08, 0.02, 0.0],
			func(_f: SphereField, _pid: int) -> bool: return false)
		bad += int(r[0])
		game += int(r[1])
		once += int(r[2])
	gut.p("[f093] 12 cells in 9 steps: checks %d (game) and %d (once per write)" % [game, once])
	assert_eq(bad, 0, "after every step the twin fields agree")
	assert_lt(once, game)


## The tail of a cell's piece list, by volume share: what is still there once `from` is cleared.
func _tail(c: int, from: float) -> Dictionary:
	var f := _field()
	f.materialize(c)
	var out: Dictionary = {}
	var gone: float = 0.0
	for pid: int in f.pieces_in(c):
		if gone / f.hex_total[c] >= from:
			out[pid] = true
		gone += f.piece_vol[pid]
	return out


func test_hidden_leftovers_flip_the_cell_at_the_same_write() -> void:
	# The last 14% of each cell is out of Lumi's reach: the walk takes pieces in list order, so
	# past 86% only hidden pieces are left and the rule fires in the middle of a write.
	var bad: int = 0
	var mid_flips: int = 0
	for k: int in 6:
		var c: int = _cell(k)
		var tail: Dictionary = _tail(c, 0.86)
		var hide := func(_f: SphereField, pid: int) -> bool: return tail.has(pid)
		for lefts: Array in [[0.5, 0.19, 0.15, 0.1, 0.07], [0.19, 0.13], [0.12], [0.3, 0.1], [0.1]]:
			bad += int(_twin(c, lefts, hide)[0])
		# and the rule does fire here, short of 95% (so the test would see a missed flip)
		var f := _field()
		f.materialize(c)
		f.leftover_check = func(pid: int) -> bool: return not tail.has(pid)
		f.reduce_to(c, 0.1)
		if f.hex_clean[c] == 1:
			mid_flips += 1
	assert_eq(bad, 0, "30 runs with hidden pieces: same state after every write")
	assert_eq(mid_flips, 6, "a write to 90% cleans every one of these cells through the leftover rule")


func test_nothing_findable_at_all() -> void:
	var hide := func(_f: SphereField, _pid: int) -> bool: return true
	var bad: int = 0
	for k: int in 6:
		bad += int(_twin(_cell(k), [0.6, 0.25, 0.19, 0.1], hide)[0])
		bad += int(_twin(_cell(k), [0.15], hide)[0])
	assert_eq(bad, 0, "the cell flips at the first write past 80% in both")


func test_the_field_gets_its_own_check_back() -> void:
	var f := _field()
	var c: int = _cell(3)
	f.materialize(c)
	var mine := func(_pid: int) -> bool: return true
	f.leftover_check = mine
	ReduceOnce.reduce_to(f, c, 0.5)
	assert_eq(f.leftover_check, mine)
	var g := _field()  # and a cell that is not laid out is left alone
	assert_eq(ReduceOnce.reduce_to(g, _cell(4), 0.0).size(), 0)
