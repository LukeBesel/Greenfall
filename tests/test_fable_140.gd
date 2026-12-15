extends GutTest
## F140: duplicate protection for a late paint set with uneven rarity. The exact numbers
## (systems/fable/f140/paint_sets.gd `exact`) against play-outs of `roll`, and the bounds.

const Sets := preload("res://systems/fable/f140/paint_sets.gd")
const STEEP := [12, 12, 12, 12, 4, 4, 4, 1]

var names: Array[String] = []


func before_all() -> void:
	# Eight real paints that are not free from the start, as the set's members.
	for s: Dictionary in Economy.read_json("res://data/style_parts.json").get("swatches", []):
		if not (s.get("unlock", {}) as Dictionary).is_empty() and names.size() < 8:
			names.append(str(s["id"]))


## Plays one set to the end with roll(). Returns [finds, longest duplicate run, order].
func _play(w: PackedFloat32Array, seed_value: int, rule: String, floor_p: float = 0.35, cap: int = 4) -> Array:
	var owned := 0
	var state := {"streak": 0}
	var full := (1 << w.size()) - 1
	var finds := 0
	var run := 0
	var longest := 0
	var order: Array[String] = []
	while owned != full and finds < 5000:
		finds += 1
		var got := Sets.roll(w, owned, state, seed_value, finds, rule, floor_p, cap)
		if got < 0:
			run += 1
			longest = maxi(longest, run)
		else:
			assert_eq(owned & (1 << got), 0, "never a paint he owns")
			owned |= 1 << got
			order.append(names[got])
			run = 0
	return [finds, longest, order]


func test_the_set_is_eight_real_paints() -> void:
	assert_eq(names.size(), 8)
	gut.p("F140 set members (names only; rarities are an input): %s" % [names])


func test_play_outs_agree_with_the_exact_numbers() -> void:
	var w := PackedFloat32Array(STEEP)
	for rule: String in [Sets.NAIVE, Sets.FLOOR]:
		var e: Dictionary = Sets.exact(w, rule, 0.35, 4, 0.25, 2000)
		assert_almost_eq(float(e["covered"]), 1.0, 0.0001, "the exact sum covers the whole distribution")
		var total := 0
		var all: Array[int] = []
		for s: int in 3000:
			var r := _play(w, 140000 + s, rule)
			total += int(r[0])
			all.append(int(r[0]))
		all.sort()
		var mean := float(total) / 3000.0
		gut.p("F140 %s: exact mean %.2f, 3000 play-outs %.2f; exact median %d, play-outs %d" % [rule, e["mean"], mean, Sets.quantile(e["done"], 0.5), all[1500]])
		assert_almost_eq(mean, float(e["mean"]), float(e["mean"]) * 0.05, "%s mean within 5%%" % rule)
		assert_almost_eq(float(all[1500]), float(Sets.quantile(e["done"], 0.5)), 2.0)


func test_floor_rule_bounds_duplicates_and_the_worst_case() -> void:
	var w := PackedFloat32Array(STEEP)
	var worst := 0
	var longest := 0
	for s: int in 2000:
		var r := _play(w, 7000 + s, Sets.FLOOR, 0.35, 4)
		worst = maxi(worst, int(r[0]))
		longest = maxi(longest, int(r[1]))
	gut.p("F140 floor 0.35 cap 4, 2000 play-outs: longest duplicate run %d, slowest set %d finds (bound %d)" % [longest, worst, 8 * 5])
	assert_lte(longest, 4, "never more than `cap` duplicates in a row")
	assert_lte(worst, 8 * 5, "n paints take at most n * (cap + 1) finds")
	var e: Dictionary = Sets.exact(w, Sets.FLOOR, 0.35, 4, 0.25, 100)
	assert_almost_eq(float(e["covered"]), 1.0, 0.000001, "exactly: certain within the bound's reach")
	for k: int in range(41, 101):
		assert_eq(float(e["done"][k]), 0.0, "no chance at all of finishing later than find 40")


func test_it_cuts_the_tail_without_forcing_early_completion() -> void:
	var w := PackedFloat32Array(STEEP)
	var naive: Dictionary = Sets.exact(w, Sets.NAIVE, 0.0, 0, 0.25, 2000)
	var excl: Dictionary = Sets.exact(w, Sets.EXCLUDE, 0.0, 0, 0.25, 100)
	var floor_rule: Dictionary = Sets.exact(w, Sets.FLOOR, 0.35, 4, 0.25, 100)
	assert_eq(Sets.quantile(excl["done"], 0.01), 8, "plain exclusion: always done in exactly 8 finds")
	assert_almost_eq(float(excl["done"][8]), 1.0, 0.000001)
	assert_lt(float(floor_rule["done"][8]), 0.01, "floor rule: under 1% finish in the minimum 8 finds")
	assert_gt(Sets.quantile(floor_rule["done"], 0.5), 12, "its median is well past the minimum")
	assert_lt(Sets.quantile(floor_rule["done"], 0.99) * 10, Sets.quantile(naive["done"], 0.99), "and its 1-in-100 worst is over ten times shorter than with no protection")
	# Rarity still shows: the rare paint usually comes late, and later than under exclusion... 
	assert_gt(Sets.quantile(floor_rule["rare_by"], 0.5, true), 10, "the rare paint is usually among the last")
	# ...while the common ones come early: in play-outs the rare one is last more often than not.
	var rare_last := 0
	for s: int in 1000:
		var r := _play(w, 99000 + s, Sets.FLOOR)
		rare_last += int((r[2] as Array)[-1] == names[7])
	gut.p("F140 floor rule: the rare paint is the last one found in %d of 1000 sets" % rare_last)
	assert_gt(rare_last, 500)


func test_same_find_after_a_reload() -> void:
	var w := PackedFloat32Array(STEEP)
	var owned := 0b00010011
	for find_no: int in range(1, 60):
		var a := {"streak": 2}
		var b: Dictionary = JSON.parse_string(JSON.stringify({"streak": 2}))
		assert_eq(Sets.roll(w, owned, a, 4471, find_no), Sets.roll(w, owned, b, 4471, find_no))
		assert_eq(int(a["streak"]), int(b["streak"]))
	var s := {"streak": 4}
	assert_gte(Sets.roll(w, owned, s, 1, 1), 0, "after `cap` duplicates the next find is new")
	assert_eq(int(s["streak"]), 0)
	assert_eq(Sets.roll(w, 0b11111111, {"streak": 0}, 1, 1), -1, "a full set gives nothing new, whatever the streak")
