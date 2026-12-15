extends GutTest
## F117: a child who only walks where the detector reads stronger (systems/fable/f117/climber.gd)
## on the real Verdance ground, the places where that climb ends short of a part, and the escape
## cue that removes them. The full run is tools/fable/f117/effort.tscn.

const Effort := preload("res://tools/fable/f117/effort.gd")
const Climber := preload("res://systems/fable/f117/climber.gd")
const ReachClue := preload("res://systems/fable/f116/reach_clue.gd")

var e: Effort


func before_all() -> void:
	e = Effort.new()
	e.build()


func after_all() -> void:
	e.free_all()
	e = null


## Measured bound: with the parts the game rolls, climbing alone always ends at a part, and the
## walk is at most 1.5 times the straight line (eight compass directions, 1 m steps).
func test_with_every_part_in_the_ground_the_climb_always_digs() -> void:
	for level: int in [0, 4]:
		var r := e.run(level, 6, false)
		gut.p(Effort.line(r, "all parts, no cue,"))
		assert_gt(int(r.walks), 300)
		assert_eq(int(r.dig), int(r.walks), "coil %d" % level)
		assert_eq(int(r.stuck) + int(r.long) + int(r.silent), 0)
		assert_lt(float(r.worst_ratio), 1.5)
		assert_lt(float(r.steps) / float(r.straight), 1.2, "metres walked per straight metre, on average")


## The real local maxima: at the longest range, with the parts in reach already dug, the climb
## follows a part over water to the water's edge and stops there with a reading.
func test_a_dug_out_bank_leaves_real_local_maxima_and_the_cue_removes_them() -> void:
	var bare := e.run(4, 1, false, true)
	gut.p(Effort.line(bare, "near side dug out, no cue,"))
	assert_gt(int(bare.walks), 20)
	assert_gt(int(bare.stuck), 0, "the counterexample exists on the real ground")
	assert_true(bool(bare.stuck_example.water_next_to_lumi), "the child stands at the water")
	assert_gte(float(bare.stuck_reading_max), 0.5, "and the HUD still calls the reading out")
	var cued := e.run(4, 1, true, true)
	gut.p(Effort.line(cued, "near side dug out, with the cue,"))
	assert_eq(int(cued.walks), int(bare.walks))
	assert_eq(int(cued.stuck) + int(cued.long), 0, "every walk ends at a part or with the lamp dark")
	assert_gte(int(cued.dig), int(bare.dig), "the cue never costs a find")
	assert_eq(int(cued.dig) + int(cued.off) + int(cued.silent), int(cued.walks))


func test_the_cue_changes_nothing_where_the_climb_already_works() -> void:
	var bare := e.run(2, 6, false)
	var cued := e.run(2, 6, true)
	assert_eq(int(cued.dig), int(bare.dig))
	assert_eq(int(cued.stuck) + int(cued.long) + int(cued.off), 0)
	assert_lt(float(cued.cued_steps), 0.02 * float(cued.steps), "the cue shows on under 2% of steps")


## By construction: an island of two blocks, a channel one block wide, a strong part over the
## channel and a weaker one behind Lumi. The climb ends at the water; the cue leads to the part
## behind; with that one dug the lamp goes dark instead of pointing over the water.
func test_a_channel_traps_the_climb_and_the_cue_leads_out() -> void:
	var g := e.c.g
	var grid := g.globe.grid
	var cells := SphereCells.new(grid.cell_count())
	var field := SphereField.new(grid, g.globe.terrain, cells, 7)
	var clue := ReachClue.new(grid, cells, field)
	var a := g.home
	var m := grid.neighbors(a)[0]
	var b := _across(grid, a, m)
	var back := _across(grid, m, a)
	for n: int in grid.cells_around(a, 6):
		if n != a and n != b and n != back:
			cells.set_state(n, ReachClue.WATER)
	_plant(field, b, _at(g, a, m, 1.6), 4)
	var behind := _at(g, a, m, -0.9)
	assert_eq(grid.cell_at_exact(behind), back, "the second part lies on the island's other block")
	_plant(field, back, behind, 0)
	var climber := Climber.new(clue, g.globe.terrain)
	climber.range_m = e.c.range_at(4)
	var start := _at(g, a, m, 0.40)
	assert_eq(int(clue.direct(start, climber.range_m).part), 0, "the detector follows the part over the water")
	var bare := climber.walk(start, false)
	assert_eq(str(bare.end), "stuck")
	assert_gte(float(bare.reading), 0.5, "stuck at %.2f" % float(bare.reading))
	assert_gt(int(bare.steps), 0)
	var cued := climber.walk(start, true)
	assert_eq(str(cued.end), "dig")
	assert_eq(int(cued.part), 1, "the part Lumi can walk to")
	assert_gt(int(cued.cued_steps), 0)
	assert_lt(int(cued.steps), 40)
	# Same place, same inputs: the same walk.
	var again := climber.walk(start, true)
	assert_eq(int(again.steps), int(cued.steps))
	assert_eq(int(again.cued_steps), int(cued.cued_steps))
	# Nothing left on foot: the lamp goes dark at the water instead of staying lit.
	field.part_found[1] = 1
	var dark := climber.walk(start, true)
	assert_eq(str(dark.end), "off")
	# A repaired crossing puts the far part back in reach, and the cue walks the child over.
	clue.bridge[m] = true
	var over := climber.walk(start, true)
	assert_eq(str(over.end), "dig")
	assert_eq(int(over.part), 0)


func _across(grid: SphereGrid, from: int, mid: int) -> int:
	var out := -1
	var best := -INF
	var want := (grid.centers[mid] * 2.0 - grid.centers[from]).normalized()
	for n: int in grid.neighbors(mid):
		var d := grid.centers[n].dot(want)
		if n != from and d > best:
			best = d
			out = n
	return out


## The point t of the way from block a's centre to block m's (t may run past either end).
func _at(g: Variant, a: int, m: int, t: float) -> Vector3:
	var grid: SphereGrid = g.globe.grid
	return g.globe.terrain.ground((grid.centers[a] + (grid.centers[m] - grid.centers[a]) * t).normalized())


func _plant(field: SphereField, cell: int, pos: Vector3, rarity: int) -> void:
	var ids: PackedInt32Array = field._cell_parts.get(cell, PackedInt32Array())
	ids.append(field.part_pos.size())
	field.part_pos.append(pos)
	field.part_type.append(0)
	field.part_rarity.append(rarity)
	field.part_found.append(0)
	field._part_key.append(cell * 4 + ids.size() - 1)
	field._cell_parts[cell] = ids
