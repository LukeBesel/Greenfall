extends GutTest
## Ferry Cut's ice (planet/planets/rime/jobs/channel*.gd) without the world: the plates fill the basin,
## every one can be opened, thick ice waits for its neighbour, each plate splits cleanly wherever Lumi first
## lands, a save's floats load, and every text is there.

const Rules := preload("res://planet/planets/rime/jobs/channel_rules.gd")
const Plate := preload("res://planet/planets/rime/jobs/channel_plate.gd")
const Ferry := preload("res://planet/planets/rime/jobs/channel_ferry.gd")
const Job := preload("res://planet/planets/rime/jobs/channel.gd")
const SITE: int = 13


func _step() -> Dictionary:
	for s: Dictionary in HubPlan.chain("rime", SITE):
		if s["do"] == "job":
			return s
	return {}


func test_the_plates_fill_the_basin() -> void:
	var all: float = 0.0
	var plates: Array[PackedVector2Array] = Rules.plates()
	assert_eq(plates.size(), int(_step()["count"]), "as many plates as the card counts")
	for k: int in plates.size():
		var size: float = absf(Rules.area(plates[k]))
		all += size
		assert_between(size, 12.0, 34.0, "plate %d has room to jump on" % k)
		assert_true(Geometry2D.is_point_in_polygon(Rules.middle(plates[k]), plates[k]), "plate %d's middle lies on it" % k)
		for n: int in k:
			var common: float = 0.0
			for part: PackedVector2Array in Geometry2D.intersect_polygons(plates[k], plates[n]):
				common += absf(Rules.area(part))
			assert_lt(common, 0.05, "plates %d and %d do not overlap" % [k, n])
	assert_gt(all, absf(Rules.area(Rules.OUTLINE)) * 0.93, "hardly any gaps")


func test_any_order_opens_everything() -> void:
	var touch: Array = Rules.touching()
	var thick: int = 0
	for k: int in touch.size():
		thick += 1 if Rules.thick(k) else 0
		for n: int in touch[k]:
			assert_true(k in touch[n], "%d touches %d and back" % [k, n])
	assert_between(thick, 2, 4)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for game: int in 60:
		var open: Array = []
		while open.size() < touch.size():
			var may: Array = range(touch.size()).filter(func(k: int) -> bool: return k not in open and Rules.can_crack(k, open, touch))
			if may.is_empty():
				break
			open.append(may[rng.randi() % may.size()])
		assert_eq(open.size(), touch.size(), "never stuck: %s" % [open])


func test_thick_ice_waits_for_open_water() -> void:
	var touch: Array = Rules.touching()
	for k: int in touch.size():
		assert_eq(Rules.can_crack(k, [], touch), not Rules.thick(k))
		if Rules.thick(k):
			assert_true(Rules.can_crack(k, [touch[k][0]], touch))
			var far: Array = range(touch.size()).filter(func(n: int) -> bool: return n != k and n not in touch[k])
			assert_false(Rules.can_crack(k, far, touch), "water elsewhere does not help")


func test_a_plate_splits_wherever_he_lands() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	for outline: PackedVector2Array in Rules.plates():
		var poly: PackedVector2Array = Transform2D(0.0, -Rules.middle(outline)) * outline
		for turn: int in 25:
			var hit := Vector2(rng.randf_range(-4, 4), rng.randf_range(-4, 4))
			if not Geometry2D.is_point_in_polygon(hit, poly):
				continue
			var split: Dictionary = Rules.split(poly, hit, turn)
			var pieces: Array = split["pieces"]
			assert_between(pieces.size(), 5, Plate.MOST)
			var all: float = 0.0
			for p: PackedVector2Array in pieces:
				all += absf(Rules.area(p))
			assert_almost_eq(all / absf(Rules.area(poly)), 1.0, 0.06, "the floes are the whole plate")
			var first: Array = (split["lines"] as Array).filter(func(l: Array) -> bool: return l[0] == 1 and (l[1] as PackedVector2Array).size() > 1)
			assert_gt(first.size(), 1, "the first crack runs both ways")
			assert_true(first.any(func(l: Array) -> bool: return (l[1] as PackedVector2Array)[0].distance_to(hit) < 0.35), "from where he landed (%s)" % hit)


func test_three_landings_break_it_and_a_save_brings_it_back() -> void:
	var outline: PackedVector2Array = Rules.plates()[0]
	var plate := Plate.new()
	add_child_autofree(plate)
	plate.setup(outline, false, 0)
	assert_false(plate.crack(Vector2(0.4, 0.2)))
	assert_false(plate.crack(Vector2(-0.6, 0.1)))
	assert_false(plate.broken)
	assert_true(plate.crack(Vector2(0.1, -0.7)))
	plate.shatter()
	assert_true(plate.broken)
	for i: int in 900:
		plate.tick(1.0 / 60.0, Vector2(30, 0))
	var left: int = 0
	for i: int in plate._pos.size():
		if plate._size[i] > 0.05:
			left += 1
			assert_true(Geometry2D.is_point_in_polygon(plate._mid[i] + plate._pos[i], plate.poly), "floe %d stays where the plate was" % i)
			assert_almost_eq(plate._y[i], -0.05, 0.03, "and floats")
	assert_between(left, 1, Plate.KEPT)
	assert_false(plate._busy, "nothing moves for good")
	var saved: Array = JSON.parse_string(JSON.stringify([[0.4, 0.2], [-0.6, 0.1]]))
	var again := Plate.new()
	add_child_autofree(again)
	again.setup(outline, false, 0)
	again.restore(saved, false)
	assert_eq(again.hits, 2)
	assert_true(again.crack(Vector2.ZERO), "one more is enough")
	var open := Plate.new()
	add_child_autofree(open)
	open.setup(outline, false, 0)
	open.restore([], true)
	assert_true(open.broken, "an older save without landings shows it open")


func test_the_old_ice_goes_and_the_ferry_comes_loose() -> void:
	var into: Transform3D = Ferry.heeled().affine_inverse()
	var kind := func(p: Vector3, kit: bool) -> int: return Ferry.kind_of(p, into * p, kit)
	assert_eq(kind.call(Vector3(24.2, 2.0, 3.5), true), Ferry.FERRY, "her deck")
	assert_eq(kind.call(Vector3(26.6, 5.0, 3.4), true), Ferry.FERRY, "her mast")
	assert_eq(kind.call(Vector3(16.05, 0.1, 3.0), true), Ferry.KEEP, "the end of the slipway")
	assert_eq(kind.call(Vector3(15.75, 1.0, -0.6), true), Ferry.KEEP, "the chain's post")
	assert_eq(kind.call(Vector3(24.0, 0.3, -1.3), false), Ferry.DROP, "the north wall of blocks")
	assert_eq(kind.call(Vector3(24.0, 0.3, 7.3), false), Ferry.KEEP, "the south wall")
	assert_eq(kind.call(Vector3(33.0, 0.06, 3.0), false), Ferry.DROP, "the refrozen cut")
	assert_eq(kind.call(Vector3(37.4, 0.085, 6.7), false), Ferry.DROP, "and its far corners")
	assert_eq(kind.call(Vector3(37.6, 0.3, 3.0), false), Ferry.KEEP, "the stop at its end")


func test_every_text_is_there() -> void:
	var step: Dictionary = _step()
	assert_eq(step["id"], "channel")
	for key: String in ["text", "thick_text"]:
		assert_eq(str(step[key]).count("%d"), 2, key)
	for key: String in ["done", "hint", "prompt"]:
		assert_ne(str(step.get(key, "")), "", key)
	assert_string_contains(str(step["prompt"]), "{jump}")
	assert_eq((step["lines"] as Array).size(), Job.Line.size())
	for line: String in step["lines"]:
		assert_lt(line.length(), 90)
