extends GutTest
## [wildlife] Animals walk in to their spots as land is cleaned (fauna/fauna_arrival.gd): who walks
## in, where the walk starts, that the path never crosses junk or props, and the birds' soft landing.

class FakeWorld:
	extends Node
	var field: HexField
	var hub_index: int = 0


var _flags: Dictionary


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)


func after_each() -> void:
	GameState.flags = _flags


## A probe over a disc of clean ground (radius r round centre), with blocked rects (props) in it.
func _ground(r: float, centre := Vector3.ZERO, props: Array = []) -> Callable:
	return func(p: Vector3) -> int:
		if Vector2(p.x - centre.x, p.z - centre.z).length() > r:
			return FaunaArrival.Probe.EDGE
		for b: Rect2 in props:
			if b.has_point(Vector2(p.x, p.z)):
				return FaunaArrival.Probe.BLOCKED
		return FaunaArrival.Probe.OK


func test_who_walks_in() -> void:
	var age: float = FaunaArrival.SETTLE_S + 1.0
	for k: String in ["quad", "deer", "hopper", "cat"]:
		assert_true(FaunaArrival.wants(k, false, age, true, 25.0, false), "%s in view walks in" % k)
	assert_true(FaunaArrival.wants("quad", false, age, false, 12.0, false), "near Lumi, out of view")
	assert_false(FaunaArrival.wants("quad", false, age, false, 30.0, false), "far and out of view: just there")
	assert_true(FaunaArrival.wants("hopper", false, age, false, 30.0, true), "the first of a species near Lumi, even out of view")
	assert_false(FaunaArrival.wants("hopper", false, age, false, 50.0, true), "but not from far off")
	for k: String in ["bird", "rat", "swim", "school", "swarm", "soarer", "frog", "lizard", "seal"]:
		assert_false(FaunaArrival.wants(k, false, age, true, 5.0, true), "%s keeps its own arrival" % k)
	assert_false(FaunaArrival.wants("cat", true, age, true, 5.0, false), "the adopted cat lives at the base")
	assert_false(FaunaArrival.wants("deer", false, 1.0, true, 5.0, true), "animals there as the hub loads are just there")


func test_start_comes_from_the_edge_of_the_clean_ground() -> void:
	var spot := Vector3(8, 0, 0)
	var lumi := Vector3.ZERO
	var c: Array = FaunaArrival.starts(spot, lumi, _ground(24.0), 0.0)
	assert_gt(c.size(), 0)
	var best: Dictionary = c[0]
	assert_between(float(best["dist"]), FaunaArrival.MIN_D, FaunaArrival.MAX_D)
	assert_true(bool(best["edge"]), "starts where the clean ground ends")
	assert_gt((best["dir"] as Vector3).dot(Vector3(1, 0, 0)), 0.5, "comes from the far side, toward Lumi")
	var s: Vector3 = best["start"]
	assert_almost_eq(s.distance_to(spot), float(best["dist"]), 0.01)
	assert_lte(Vector2(s.x, s.z).length(), 24.001, "on the clean ground")
	assert_gt(Vector2(s.x, s.z).length(), 24.0 - FaunaArrival.RAY_M - 0.01, "right at its edge")


func test_path_never_crosses_a_prop() -> void:
	var spot := Vector3(0, 0, 0)
	var lumi := Vector3(-10, 0, 0)
	# A crate wall across the best way in (east), a thin lamp post that coarse rays can miss.
	var props: Array = [Rect2(Vector2(4.5, -3.0), Vector2(1.0, 6.0)), Rect2(Vector2(-0.2, 11.3), Vector2(0.4, 0.4))]
	var ground: Callable = _ground(30.0)  # the rays see the ground alone
	var full: Callable = _ground(30.0, Vector3.ZERO, props)  # the fine walk sees the props too
	var c: Array = FaunaArrival.starts(spot, lumi, ground, 0.0)
	assert_gt(c.size(), 0)
	var kept: int = 0
	for e: Dictionary in c:
		var dir: Vector3 = e["dir"]
		var good: float = FaunaArrival.clear_length(spot, dir, float(e["dist"]), full)
		assert_lte(good, float(e["dist"]) + 0.001)
		if absf(atan2(dir.z, dir.x)) < 0.6:
			assert_lt(good * cos(atan2(dir.z, dir.x)), 4.5, "the crates stop the way in from the east")
		if absf(atan2(dir.z, dir.x) - PI * 0.5) < 0.01:
			assert_lt(good, 11.3, "and the lamp post the one from the north, between two ray samples")
		if good < FaunaArrival.MIN_D:
			continue
		kept += 1
		for p: Vector3 in FaunaArrival.path_points(spot + dir * good, spot):
			assert_eq(int(full.call(p)), FaunaArrival.Probe.OK, "every step of the way is clear (%s)" % str(p))
	assert_gt(kept, 0, "and there is still a way in")


func test_no_start_when_the_clean_ground_is_small() -> void:
	assert_eq(FaunaArrival.starts(Vector3.ZERO, Vector3(3, 0, 0), _ground(8.0), 0.0).size(), 0, "a small clean patch: it fades in on its spot")
	var blocked := func(_p: Vector3) -> int: return FaunaArrival.Probe.BLOCKED
	assert_eq(FaunaArrival.starts(Vector3.ZERO, Vector3(3, 0, 0), blocked, 0.0).size(), 0)


func test_path_keeps_clear_of_lumi() -> void:
	var spot := Vector3(0, 0, 0)
	var lumi := Vector3(6, 0, 0)  # Lumi stands beside the spot
	var c: Array = FaunaArrival.starts(spot, lumi, _ground(40.0), 0.0, 10.0, 20.0, 0.8, 16, 4.5)
	assert_gt(c.size(), 0)
	for e: Dictionary in c:
		assert_gte(FaunaArrival.seg_dist_xz(lumi, e["start"], spot), 4.5, "no walk past Lumi's feet")
	assert_lt((c[0]["dir"] as Vector3).dot(Vector3(1, 0, 0)), 0.0, "it comes from the side away from him")
	assert_almost_eq(float(c[0]["dist"]), 13.6, 0.01, "open ground all round: a stroll of about pref_d (14 m), not the whole 20 m")
	assert_false(bool(c[0]["edge"]))


func test_path_points() -> void:
	var pts: PackedVector3Array = FaunaArrival.path_points(Vector3(0, 0, 0), Vector3(4, 0, 0), 0.8)
	assert_eq(pts.size(), 5)
	assert_almost_eq(pts[0].x, 0.0, 0.001)
	assert_almost_eq(pts[4].x, 3.2, 0.001)
	assert_almost_eq(FaunaArrival.seg_dist_xz(Vector3(2, 0, 3), Vector3.ZERO, Vector3(4, 0, 0)), 3.0, 0.001)
	assert_almost_eq(FaunaArrival.seg_dist_xz(Vector3(-3, 0, 4), Vector3.ZERO, Vector3(4, 0, 0)), 5.0, 0.001)


func test_birds_ease_off_before_touchdown() -> void:
	assert_almost_eq(FaunaArrival.landing_speed(10.0, 5.0), 5.0, 0.001, "full speed far out")
	assert_almost_eq(FaunaArrival.landing_speed(2.0, 5.0), 2.5, 0.001, "slows in proportion over the last 4 m")
	assert_lt(FaunaArrival.landing_speed(0.3, 5.0), 0.4, "slow at touchdown")
	assert_false(FaunaArrival.touched_down(0.3, 0.0), "no snap from 0.3 m any more")
	assert_false(FaunaArrival.touched_down(0.05, 0.3), "still above its spot")
	assert_true(FaunaArrival.touched_down(0.05, 0.05))
	# A bird coming in from 6 m out and 3 m up, flown the way Fauna._update_bird flies it: it gets
	# down, never overshoots, and is slow at the end, at 60 fps and in 0.25 s steps (far birds).
	for dt: float in [1.0 / 60.0, 0.25]:
		var pos := Vector3(6, 3, 0)
		var vel := Vector3(-4, 0, 0)
		var down: bool = false
		var t: float = 0.0
		var min_x: float = INF
		while t < 20.0 and not down:
			var to: Vector3 = -pos
			var hd: float = Vector2(to.x, to.z).length()
			var want := Vector3(to.x, 0, to.z).normalized() * FaunaArrival.landing_speed(hd, 5.0)
			want.y = clampf(hd * 0.35 - pos.y, -3.0, 1.0)
			vel = vel.lerp(want, minf(dt * FaunaArrival.landing_turn(hd), 1.0))
			pos += vel * dt
			min_x = minf(min_x, pos.x)
			down = FaunaArrival.touched_down(Vector2(pos.x, pos.z).length(), pos.y)
			t += dt
		assert_true(down, "it lands (dt %.3f, %.1f s)" % [dt, t])
		assert_lt(t, 8.0, "in good time")
		assert_gt(min_x, -0.15, "without flying past its spot")
		assert_lt(vel.length(), 0.6, "and gently (%.2f m/s)" % vel.length())


func test_first_return_of_a_species() -> void:
	GameState.flags.erase("fauna_seen")
	var w := FakeWorld.new()
	w.field = HexField.new(1, 10.0, 3)
	add_child_autofree(w)
	var fa := Fauna.new()
	fa.world = w
	w.add_child(fa)
	fa.set_process(false)
	var a := Fauna.Animal.new()
	a.sp = "rabbit"
	a.kind = "hopper"
	assert_true(FaunaArrival.is_first(fa, a), "no rabbit seen or about yet")
	var b := Fauna.Animal.new()
	b.sp = "rabbit"
	b.kind = "hopper"
	fa.animals.append(b)
	assert_false(FaunaArrival.is_first(fa, a), "another rabbit is about")
	b.state = Fauna.St.LEAVE
	assert_true(FaunaArrival.is_first(fa, a), "one that is leaving does not count")
	fa.mark_seen("rabbit")
	assert_false(FaunaArrival.is_first(fa, a), "seen before: not its first return")
