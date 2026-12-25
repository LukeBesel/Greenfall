extends GutTest
## Snowcat Depot's own job without the world: the way round is found, the groomed snow closes to one ring
## and survives a save, every text is there.

const Loop := preload("res://planet/planets/rime/jobs/snowcat_loop.gd")
const Track := preload("res://planet/planets/rime/jobs/snowcat_track.gd")
const Job := preload("res://planet/planets/rime/jobs/snowcat.gd")


func _step() -> Dictionary:
	for s: Dictionary in HubPlan.chain("rime", 7):
		if s["do"] == "job":
			return s
	return {}


func _open(wall: Callable) -> Array:
	var cost: Array = []
	var high: Array = []
	for s: int in Loop.SPOKES:
		var row := PackedFloat32Array()
		var flat := PackedFloat32Array()
		for r: int in Loop.RINGS:
			row.append(Loop.WALL if bool(wall.call(s, r)) else absf(r - 3.0))
			flat.append(1000.0)
		cost.append(row)
		high.append(flat)
	return [cost, high]


func _track() -> Track:
	var t := Track.new()
	t.frame = Transform3D(Basis(), Vector3(0, 1000, 0))
	t.floor_at = func(p: Vector3) -> Vector3: return p.normalized() * 1000.0
	add_child_autofree(t)
	return t


func test_the_ring_goes_round_what_stands_in_its_way() -> void:
	var blocked: Callable = func(s: int, r: int) -> bool: return s in [10, 11, 12] and r < 6
	var c: Array = _open(blocked)
	var way: PackedInt32Array = Loop.round_way(c[0], c[1])
	assert_eq(way.size(), Loop.SPOKES)
	for s: int in way.size():
		assert_false(bool(blocked.call(s, way[s])), "spoke %d is free" % s)
		assert_lte(absi(way[s] - way[s - 1]), 1, "no jump at spoke %d" % s)


func test_no_ring_where_a_lake_cuts_every_way() -> void:
	var c: Array = _open(func(s: int, _r: int) -> bool: return s == 7)
	assert_true(Loop.round_way(c[0], c[1]).is_empty())


func test_the_line_is_closed_and_even() -> void:
	var c: Array = _open(func(_s: int, _r: int) -> bool: return false)
	var pts: PackedVector2Array = Loop.line(Loop.soften(Loop.round_way(c[0], c[1])))
	assert_gt(pts.size(), 120)
	for i: int in pts.size():
		assert_almost_eq(pts[i].distance_to(pts[i - 1]), Loop.STEP_M, 0.4)


func test_a_drive_is_saved_and_the_ring_closes() -> void:
	var c: Array = _open(func(_s: int, _r: int) -> bool: return false)
	var pts: PackedVector2Array = Loop.line(Loop.soften(Loop.round_way(c[0], c[1])))
	var t: Track = _track()
	assert_eq(t.gaps(pts).size(), 1, "nothing combed: the whole ring is one gap")
	for i: int in range(0, 60):
		t.comb(t.frame * Vector3(pts[i].x, 0, pts[i].y))
	t.lift()
	for i: int in range(80, 110):
		t.comb(t.frame * Vector3(pts[i].x, 0, pts[i].y))
	t.lift()
	assert_eq(t.strips.size(), 2)
	assert_eq(t.gaps(pts).size(), 2, "between the two strips, and after the second")
	var saved: Variant = JSON.parse_string(JSON.stringify(t.to_save()))
	var again: Track = _track()
	await again.build(saved)
	assert_eq(again.strips.size(), 2)
	assert_eq(again.points(), t.points())
	assert_almost_eq((again.strips[1][3] as Vector2).distance_to(t.strips[1][3]), 0.0, 0.08)
	await again.close(pts, 0.0)
	assert_gt(again.get_children().size(), t.get_children().size() + 1, "the gaps have meshes of their own")


func test_driving_over_combed_snow_adds_nothing() -> void:
	var t: Track = _track()
	for lap: int in 3:
		for i: int in 40:
			t.comb(t.frame * Vector3(i * 0.9, 0, 5))
		t.lift()
	assert_eq(t.points(), 40)


func test_old_strips_go_before_the_save_grows() -> void:
	var t: Track = _track()
	for row: int in 16:
		for i: int in 100:
			t.comb(t.frame * Vector3(i * 0.9, 0, row * 4.0))
		t.lift()
	assert_lte(t.points(), Track.MOST)


func test_laps_without_a_stop_do_not_pile_up() -> void:
	var t: Track = _track()
	for i: int in 10:
		t.comb(t.frame * Vector3(i * 0.9, 0, 60))
	t.lift()
	for i: int in 160 * 8:  # eight times round, 138 m each
		var a: float = TAU * i / 160.0
		t.comb(t.frame * Vector3(cos(a) * 22.0, 0, sin(a) * 22.0))
	t.lift()
	assert_true(t.groomed(Vector2(4.5, 60), 1.0), "what was combed before is still there")
	assert_lt(t.points(), 200, "the second lap adds nothing to the first")


func test_every_step_has_its_words() -> void:
	var s: Dictionary = _step()
	assert_eq(str(s["id"]), "snowcat")
	assert_eq((s["hint"] as Array).size(), 5)
	assert_eq((s["prompt"] as Array).size(), 6)
	assert_eq((s["lines"] as Array).size(), 4)
	for line: String in s["lines"]:
		assert_lt(line.length(), 90)
	assert_eq(str(s["text"]).count("%d"), 2)
	for d: Variant in s["drifts"]:
		assert_between(float(d), 0.5, float(s["count"]) - 0.5)
		assert_almost_eq(fposmod(float(d), 1.0), 0.5, 0.2, "a drift lies between two pairs of flags")


func test_the_way_round_from_a_save_with_floats() -> void:
	var pts := PackedVector2Array([Vector2(12.3, -4.5), Vector2(-46.1, 8.0)])
	var back: PackedVector2Array = Job._unflat(JSON.parse_string(JSON.stringify(Job._flat(pts))))
	assert_eq(back.size(), 2)
	assert_almost_eq(back[1].x, -46.1, 0.01)
