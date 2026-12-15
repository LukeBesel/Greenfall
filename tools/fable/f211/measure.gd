extends GutTest
## F211 numbers. godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tools/fable/f211/measure.gd -gexit

const World := preload("res://systems/fable/f121/real_world.gd")
const Ledger := preload("res://systems/fable/f211/prop_ledger.gd")


static func sample(w: World, n: int) -> PackedInt32Array:
	var f: SphereField = w.globe.field
	var pad: int = int(w.sm.sites[0]["cell"])
	var rows: Array = []
	for h: int in w.town.west_cells:
		if not f.is_water(h) and f.hex_hub[h] == 0 and not f.small_only.has(h):
			rows.append([f.grid.distance_m(h, pad), h])
	rows.sort()
	var out := PackedInt32Array()
	for r: Array in rows.slice(0, n):
		out.append(int(r[1]))
	return out


func test_measure() -> void:
	# Session 1: Lumi sees every hex dirty, then it is cleaned.
	var w1 := World.build(self, true)
	var f1: SphereField = w1.globe.field
	var cells := sample(w1, 600)
	for c: int in cells:
		f1.materialize(c)
	var fresh := Ledger.standing(f1, cells)
	var by_kind := {Ledger.PERMANENT: 0, Ledger.DEBRIS: 0}
	var models := {}
	for c: int in fresh:
		by_kind[fresh[c].kind] += 1
		models[fresh[c].model] = int(models.get(fresh[c].model, 0)) + 1
	print("[f211] %d hexes laid out dirty: %d landmarks (%d permanent, %d debris) %s; hex size %.2f m" % [cells.size(), fresh.size(), by_kind[Ledger.PERMANENT], by_kind[Ledger.DEBRIS], str(models), f1.hex_size])
	var ov := Ledger.overlaps(f1, fresh)
	var spill_lm := {}
	var worst := 0.0
	for s: Array in ov.spill:
		spill_lm[s[0]] = true
		worst = maxf(worst, float(s[2]))
	var owners := {}
	for fp: Array in ov.foreign_pieces:
		owners[fp[1]] = true
	print("[f211] footprints over a border: %d of %d landmarks (worst %.2f m over); %d loose pieces of a neighbour hex lie inside %d landmarks' footprints" % [spill_lm.size(), fresh.size(), worst, ov.foreign_pieces.size(), owners.size()])
	for c: int in cells:
		f1.force_clean(c)
		w1.globe.write_cell(c)  # the game's own ledger -> saved cell numbers
	var seen_then_clean := Ledger.standing(f1, cells)
	var want := Ledger.expected_after_clean(fresh)
	print("[f211] seen dirty, then cleaned: %d landmarks stand (expected %d), disagreements %d" % [seen_then_clean.size(), want.size(), Ledger.disagreements(want, seen_then_clean).size()])
	var saved: Dictionary = f1.cells.to_dict()
	w1.free_all()
	# Session 2: Continue. The cell numbers come back, the hexes are laid out again on the visit.
	var w2 := World.build(self, true)
	var f2: SphereField = w2.globe.field
	assert_true(f2.cells.apply_dict(saved))
	for c: int in cells:
		f2.settle(c)
		f2.materialize(c)
	var after_continue := Ledger.standing(f2, cells)
	print("[f211] after Continue and a return visit: %d landmarks stand, disagreements with before the save %d" % [after_continue.size(), Ledger.disagreements(seen_then_clean, after_continue).size()])
	w2.free_all()
	# Session 3: a crew cleans the hexes before Lumi ever comes near.
	var w3 := World.build(self, true)
	var f3: SphereField = w3.globe.field
	for c: int in cells:
		f3.cells.set_junk(c, 0.0)  # OrbitCrews.work_cell / tick on a hex that is not laid out
		f3.cells.set_state(c, 1)
		f3.settle(c)
	for c: int in cells:
		f3.materialize(c)
	var unseen := Ledger.standing(f3, cells)
	print("[f211] cleaned unseen by a crew, then visited: %d landmarks stand, disagreements with seen-then-cleaned %d" % [unseen.size(), Ledger.disagreements(seen_then_clean, unseen).size()])
	w3.free_all()
	pass_test("measured")
