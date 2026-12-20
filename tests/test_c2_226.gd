extends GutTest
## Claude 2 C226-C230: restoration state replay. FORCED STATE on the production cell writers
## (systems/claude2/c226/restore_replay.gd): no scene, no input, never a playthrough.
## Tests named "characterises" pass on the pinned base while the defect is present and pass with
## a "patched" note once the report's diff is applied.

const H: Script = preload("res://systems/claude2/c226/restore_replay.gd")
const Lab: Script = preload("res://systems/claude2/c226/replay_lab.gd")

var L: RefCounted
var P: PackedInt32Array


func before_each() -> void:
	L = Lab.new(add_child_autofree(Node.new()))
	P = L.patch()


func _ids(vs: PackedStringArray) -> Dictionary:
	var out: Dictionary = {}
	for v: String in vs:
		out[v.get_slice("|", 1)] = int(out.get(v.get_slice("|", 1), 0)) + 1
	return out


# --- C226 --------------------------------------------------------------------------------------

func test_c226_log_is_canonical_and_repeats() -> void:
	for s: int in [1, 2, 3, 4]:
		var ops: Array = L.gen(40, s)
		for eager: bool in [false, true]:
			var a: Dictionary = L.run(ops, eager, s)
			var b: Dictionary = L.run(ops, eager, s)
			assert_eq(a["log"], b["log"], "seed %d: same log hash twice" % s)
			assert_eq(a["comp"], b["comp"], "seed %d: same component hashes twice" % s)
			assert_eq((a["lines"] as PackedStringArray).size(), ops.size(), "one line per op")
			for id: String in _ids(a["violations"]):
				assert_true(id in ["I1", "I5", "I10"], "seed %d: only the known rules break, got %s" % [s, id])


func test_c226_characterises_lake_cleaned_live_keeps_its_place_in_the_total() -> void:
	# The crew clears a lake's floaters: the live total still counts the lake, a reload does not.
	var r: Dictionary = L.run([H.op("crew_far", P[18], 31.0)], false, 1)
	var ids: Dictionary = _ids(r["violations"])
	if ids.has("I1"):
		assert_string_contains(r["violations"][0], "junk_hex_count live 2561 reload 2560")
	else:
		pass_test("patched: the live total follows the reload rule")


func test_c226_characterises_cell_finished_while_laid() -> void:
	# opus/O040 defect 1 in this harness: a crew finishes the cell the near ring is laying.
	var r: Dictionary = L.run([H.op("mat_begin", P[1]), H.op("crew_far", P[1], 63.0), H.op("mat", P[1])], false, 1)
	var ids: Dictionary = _ids(r["violations"])
	if ids.has("I10"):
		assert_string_contains(r["violations"][0], "clean with 200 live pieces")
	else:
		pass_test("patched: no live pieces on the finished cell")
	var saved: Dictionary = L.run([H.op("mat_begin", P[1]), H.op("split"), H.op("mat", P[1])], false, 1)
	assert_eq((saved["violations"] as PackedStringArray).size(), 0, "a save in the middle of a lay is harmless")


# --- C227 --------------------------------------------------------------------------------------

func test_c227_a_save_before_any_op_keeps_state_level_and_paid() -> void:
	var points: int = 0
	var worst: float = 0.0
	for s: int in [2, 3, 6]:
		var ops: Array = L.gen(30, s, false)
		var base: Dictionary = L.run(ops, false, s, false)
		for k: int in range(0, ops.size() + 1):
			var r: Dictionary = L.run(L.with_split(ops, k), false, s, false)
			points += 1
			for comp: String in ["state", "level", "paid", "garden"]:
				assert_eq(r["comp"][comp], base["comp"][comp], "seed %d split %d: %s" % [s, k, comp])
			assert_eq(int(r["cleaned"]), int(base["cleaned"]), "seed %d split %d: cleaned count" % [s, k])
			worst = maxf(worst, Lab.junk_delta(base, r))
	assert_eq(points, 93)
	# A made cell is remade from its fraction after a load: the junk left may move by a few pieces.
	assert_lt(worst, 0.03, "junk left differs by under 6 pieces of 200 (worst %.4f)" % worst)
	gut.p("split points %d, worst junk difference %.4f of a cell" % [points, worst])


func test_c227_ladder_split_at_stages_ends_in_the_same_world() -> void:
	var lad: Array = L.ladder(P, 60)
	var base: Dictionary = L.run(lad, false, 1, true)
	assert_eq((base["violations"] as PackedStringArray).size(), 0, "the ladder breaks no rule")
	assert_gt(int(base["max_level"]), 2, "the ladder reaches the higher levels")
	var cubes: Dictionary = {}
	for k: int in [0, 100, 231, 232, 233, 240, 254, 255, 270, 275, 290, lad.size()]:
		var r: Dictionary = L.run(L.with_split(lad, k), false, 1, false)
		for comp: String in L.diff(base, r):  # mid-growth the garden may differ (see the garden test); nothing else
			assert_eq(comp, "garden", "split %d: only the garden may differ, got %s" % [k, comp])
		assert_eq(float(r["level_ups"]), float(base["level_ups"]), "split %d: same level ups" % k)
		cubes[str(r["cubes"])] = true
		assert_almost_eq(float(str(r["cubes"])), float(str(base["cubes"])), 3.0, "split %d: cubes within 3" % k)
	gut.p("ladder cubes seen over splits: %s, unsplit %s" % [str(cubes.keys()), str(base["cubes"])])


func test_c227_characterises_garden_differs_after_a_save() -> void:
	# The smallest log found whose garden differs across a save (plant species drawn after a load).
	var ops: Array = [H.op("catch_up", -1, 130.0), H.op("grow", -1, 60.0), H.op("catch_up", -1, 130.0), H.op("grow", -1, 2.0),
		H.op("grow", -1, 2.0), H.op("grow", -1, 20.0)]
	var a: Dictionary = L.run(ops, false, 1, false)
	var b: Dictionary = L.run(L.with_split(ops, 4), false, 1, false)
	if L.diff(a, b).has("garden"):
		assert_eq(a["comp"]["level"], b["comp"]["level"], "levels still agree")
		assert_eq(a["comp"]["state"], b["comp"]["state"], "states still agree")
	else:
		pass_test("patched: the garden grows the same after a save")


# --- C228 --------------------------------------------------------------------------------------

func test_c228_sparse_and_made_fields_agree_on_everything_but_junk_grain() -> void:
	for s: int in [1, 2, 3, 4, 5, 6]:
		var ops: Array = L.gen(60, s)
		var sp: Dictionary = L.run(ops, false, s, false, true)
		var ea: Dictionary = L.run(ops, true, s, false, true)
		for comp: String in ["clean", "state", "level", "garden", "paid"]:
			assert_eq(sp["comp"][comp], ea["comp"][comp], "seed %d: %s" % [s, comp])
		assert_lt(Lab.junk_delta(sp, ea), 0.08, "seed %d: junk left within 0.08 of a cell" % s)
		assert_eq((sp["end"] as PackedStringArray).size(), (ea["end"] as PackedStringArray).size(), "seed %d: same rules hold at the end" % s)


func test_c228_characterises_small_catch_up_steps_lose_credit_on_made_cells() -> void:
	# take_units credits the units asked for, a made cell gives up whole pieces: 0.3 units a call
	# is under one piece (63 / 200), so the cell empties faster than the crew is credited.
	var ops: Array = []
	for i: int in 4641:
		ops.append(H.op("catch_up", -1, 0.3))
	var sp: Dictionary = L.run(ops, false, 1, false, true)
	var ea: Dictionary = L.run(ops, true, 1, false, true)
	assert_eq(int(sp["cleaned"]), 17)
	assert_eq(int(ea["cleaned"]), 17)
	assert_almost_eq(float(sp["units"]), 928.5, 1.0, "unmade cells: 95% of 976.5 units credited")
	if float(ea["units"]) < 0.8 * float(sp["units"]):
		assert_almost_eq(float(ea["units"]), 606.9, 5.0, "made cells: about 35% of the junk leaves uncredited")
	else:
		pass_test("patched: made cells credit what they give up")
	var big: Array = []
	for i: int in 45:
		big.append(H.op("catch_up", -1, 31.0))
	assert_almost_eq(float(L.run(big, true, 1, false, true)["units"]), float(L.run(big, false, 1, false, true)["units"]), 0.5, "31 units a call: same credit")


# --- C229 --------------------------------------------------------------------------------------

func test_c229_weather_commutes_with_cleanup_but_not_with_growth() -> void:
	var rain: Dictionary = H.op("rain", -1, 1.0)
	var green: Array = [H.op("crew_far", P[1], 63.0), H.op("crew_far", P[4], 63.0), H.op("grow", -1, 20.0), H.op("grow", -1, 20.0)]
	for prefix: Array in [[], green]:
		for o: Dictionary in [H.op("lumi_take", P[1]), H.op("crew_far", P[2], 63.0), H.op("crew_piece", P[1]), H.op("catch_up", -1, 40.0), H.op("mat", P[1])]:
			assert_eq(L.commute(prefix, o, rain).size(), 0, "rain <> %s" % H.op_text(o, P))
	assert_true(L.commute(green, H.op("grow", -1, 20.0), rain).has("garden"), "rain before or after a growth tick is a different garden")


func test_c229_cleanup_and_growth_do_not_commute_in_level_and_garden() -> void:
	var d: PackedStringArray = L.commute([], H.op("crew_far", P[1], 63.0), H.op("grow", -1, 20.0))
	assert_true(d.has("level") and d.has("garden"), "clean then grow levels the cell, grow then clean does not: %s" % str(d))


func test_c229_characterises_who_finishes_a_cell_decides_level_and_paid() -> void:
	# A nearly clean cell: finished by the live crew it is level 0 and paid; finished by the
	# away catch-up it is level 1 and never enters hexes_paid.
	var near: Array = [H.op("mat", P[1]), H.op("crew_far", P[1], 58.0)]
	var d: PackedStringArray = L.commute(near, H.op("crew_far", P[1], 9.0), H.op("catch_up", -1, 40.0))
	assert_true(d.has("level") and d.has("paid"), "got %s" % str(d))
	var live: Dictionary = L.run(near + [H.op("crew_far", P[1], 9.0)], false, 1)
	var away: Dictionary = L.run(near + [H.op("catch_up", -1, 40.0)], false, 1)
	assert_eq(int((live["first_events"] as Dictionary).get(P[1], 0)), 1, "live crew: one first-clean event")
	assert_eq(int((away["first_events"] as Dictionary).get(P[1], 0)), 0, "catch-up: no first-clean event")


# --- C230 --------------------------------------------------------------------------------------

func test_c230_ddmin_reduces_a_39_op_failure_to_one_op() -> void:
	var ops: Array = L.gen(60, 1).slice(0, 39)
	if not L.breaks(ops, "I1"):
		pass_test("patched: the seed 1 log breaks no reload rule")
		return
	var small: Array = L.ddmin(ops, func(c: Array) -> bool: return L.breaks(c, "I1"))
	assert_eq(small.size(), 1)
	assert_eq(L.text(small, P), "crew_far(k18,31.0)")


func test_c230_hash_breakdown_names_the_differing_component() -> void:
	var ref: Array = L.gen(60, 3)
	var a: Dictionary = L.run(ref, false, 3)
	var b: Dictionary = L.run(ref, false, 3)
	var e: Dictionary = L.run(ref, true, 3)
	assert_eq(a["log"], b["log"])
	assert_eq(a["comp"], b["comp"])
	assert_ne(a["log"], e["log"], "made cells log piece counts: a different transition log")
	var differ: Array = []
	for k: String in a["comp"]:
		if a["comp"][k] != e["comp"][k]:
			differ.append(k)
	differ.sort()
	assert_eq(differ, ["junk", "pieces"], "sparse and made differ in junk grain and pieces only")
