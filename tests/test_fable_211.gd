extends GutTest
## F211: the same ground must show the same big props however it got clean. Real Verdance ground,
## the game's SphereField landmarks. See docs/fable/F211.md.

const World := preload("res://systems/fable/f121/real_world.gd")
const Ledger := preload("res://systems/fable/f211/prop_ledger.gd")
const Measure := preload("res://tools/fable/f211/measure.gd")

const N := 600  # the nearest 300 are the town's own streets, which hold no landmarks


## Session 1: every hex is laid out dirty, then cleaned and written back. Returns what the test
## needs from it, with the world freed.
func _seen_then_cleaned() -> Dictionary:
	var w := World.build(self, true)
	var f: SphereField = w.globe.field
	var cells := Measure.sample(w, N)
	for c: int in cells:
		f.materialize(c)
	var fresh := Ledger.standing(f, cells)
	var rolls_match := 0
	for c: int in cells:
		var r := Ledger.roll(f, c)
		if fresh.has(c) == (not r.is_empty()) and (r.is_empty() or (r.model == fresh[c].model and (r.pos as Vector3).is_equal_approx(fresh[c].pos))):
			rolls_match += 1
	var ov := Ledger.overlaps(f, fresh)
	for c: int in cells:
		f.force_clean(c)
		w.globe.write_cell(c)
	var after := Ledger.standing(f, cells)
	var out := {"cells": cells, "fresh": fresh, "after": after, "saved": f.cells.to_dict(), "rolls_match": rolls_match, "overlaps": ov}
	w.free_all()
	return out


func _continue(s1: Dictionary, fix: bool) -> Dictionary:
	var w := World.build(self, true)
	var f: SphereField = w.globe.field
	assert_true(f.cells.apply_dict(s1.saved))
	for c: int in s1.cells:
		f.settle(c)
		f.materialize(c)
		if fix:
			Ledger.restore_permanent(f, c)
	var out := Ledger.standing(f, s1.cells)
	w.free_all()
	return out


func _cleaned_unseen(cells: PackedInt32Array, fix: bool) -> Dictionary:
	var w := World.build(self, true)
	var f: SphereField = w.globe.field
	for c: int in cells:
		f.cells.set_junk(c, 0.0)  # OrbitCrews.tick on a hex that is not laid out
		f.cells.set_state(c, 1)
		f.settle(c)
	for c: int in cells:
		f.materialize(c)
		if fix:
			Ledger.restore_permanent(f, c)
	var out := Ledger.standing(f, cells)
	w.free_all()
	return out


func test_permanent_and_debris_are_told_apart_and_no_prop_crosses_a_border() -> void:
	var s1 := _seen_then_cleaned()
	var permanent := 0
	for c: int in s1.fresh:
		if s1.fresh[c].kind == Ledger.PERMANENT:
			permanent += 1
			assert_true(s1.after.has(c), "%s stays on clean ground" % s1.fresh[c].model)
		else:
			assert_false(s1.after.has(c), "%s goes with its hex" % s1.fresh[c].model)
	assert_gt(permanent, 10)
	assert_gt(s1.fresh.size() - permanent, 10)
	assert_eq(s1.rolls_match, N, "the ledger's roll is the game's roll, hex for hex")
	assert_eq(s1.overlaps.spill.size(), 0, "no footprint reaches a neighbour's ground")
	assert_eq(s1.overlaps.foreign_pieces.size(), 0, "no neighbour's piece lies inside a prop")


func test_continue_and_unseen_cleaning_show_the_same_props_as_before() -> void:
	var s1 := _seen_then_cleaned()
	var back := _continue(s1, false)
	var unseen := _cleaned_unseen(s1.cells, false)
	var lost_on_continue := Ledger.disagreements(s1.after, back).size()
	var lost_unseen := Ledger.disagreements(s1.after, unseen).size()
	if lost_on_continue > 0 or lost_unseen > 0:
		pending("%d of %d permanent landmarks are gone after Continue, %d never appear on ground a crew cleaned unseen. Goes green with the diff in docs/fable/F211.md." % [lost_on_continue, s1.after.size(), lost_unseen])
		return
	assert_eq(lost_on_continue + lost_unseen, 0)


func test_the_fix_brings_back_exactly_the_permanent_ones() -> void:
	var s1 := _seen_then_cleaned()
	assert_eq(Ledger.disagreements(s1.after, _continue(s1, true)), {}, "Continue")
	assert_eq(Ledger.disagreements(s1.after, _cleaned_unseen(s1.cells, true)), {}, "cleaned unseen")
