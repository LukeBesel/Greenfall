extends GutTest
## Exercise the acts' own timing and placement without a world, audio or frame waits.

const BeamAct := preload("res://planet/sites/wake/act_beam.gd")
const BellAct := preload("res://planet/sites/wake/act_bell.gd")
const BirdAct := preload("res://planet/sites/wake/act_birds.gd")
const BuntingAct := preload("res://planet/sites/wake/act_bunting.gd")


func _act_options(planet: String, hub: String, kind: String) -> Dictionary:
	var data := Economy.read_json("res://data/wakes/%s.json" % planet)
	var entry: Dictionary = data.get(hub, {})
	for spec: Dictionary in entry.get("acts", []):
		if spec.get("do") == kind:
			return spec
	fail_test("Missing %s at %s" % [kind, hub])
	return {}


func test_beam_waits_for_its_mount_then_makes_one_complete_turn() -> void:
	var beam: BeamAct = autofree(BeamAct.new())
	beam.add_child(beam._turn)  # normally attached during the asynchronous search for a ledge
	beam.opts = _act_options("rime", "lantern_lake", "beam")
	beam._round_s = float(beam.opt("round_s", 6.0))
	beam.t = 30.0
	assert_false(beam.done(), "the mount is not ready")
	beam._ready_t = 30.0
	beam._lift = BeamAct.RISE_S
	assert_almost_eq(beam.seconds(), 37.3, 0.0001)
	beam._pose(3.2)
	assert_true(beam._turn.basis.z.is_equal_approx(Vector3.FORWARD))
	beam._pose(6.4)
	assert_true(beam._turn.basis.z.is_equal_approx(Vector3.BACK))
	beam.t = 37.29
	assert_false(beam.done())
	beam.t = 37.31
	assert_true(beam.done())
	assert_almost_eq(BeamAct._pole_for(9.4, Vector3(1, 7, 0)), 3.0, 0.0001)
	assert_eq(BeamAct._pole_for(25.0, Vector3.ZERO), 6.5)


func test_bench_cut_bell_reaches_the_stroke_and_stops_after_the_last_ripple() -> void:
	var bell: BellAct = autofree(BellAct.new())
	bell.opts = _act_options("ochre", "bench_cut", "bell")
	bell._plan()
	assert_eq(bell._rings.size(), 3)
	assert_almost_eq(bell._angle(0.575), 0.0, 0.0001)
	assert_gt(bell._angle(0.95), 0.3, "the swing started before the first stroke")
	assert_almost_eq(bell.seconds(), 7.4, 0.0001)
	bell._swing = Node3D.new()
	bell._tongue = Node3D.new()
	bell.add_child(bell._swing)
	bell._swing.add_child(bell._tongue)
	bell._swing.rotation.z = 0.3
	bell._tongue.rotation.z = -0.2
	bell.t = 7.39
	assert_false(bell.done())
	assert_gt(bell._swing.rotation.z, 0.0)
	bell.t = 7.41
	assert_true(bell.done())
	assert_eq(bell._swing.rotation, Vector3.ZERO)
	assert_eq(bell._tongue.rotation, Vector3.ZERO)


func test_late_bird_lands_on_its_seat_after_a_long_frame_and_only_neighbours_stir() -> void:
	var flock: BirdAct = autofree(BirdAct.new())
	flock._cfg = {"beat": 2.0, "call": ""}
	var bird := BirdAct.Bird.new()
	bird.at = Vector3(20, 8, 0)
	bird.v = Vector3(-6, -1, 0)
	bird.seat = Vector3(8, 4, 0)
	bird.late = true
	var neighbour := BirdAct.Bird.new()
	var other := BirdAct.Bird.new()
	neighbour.at = bird.seat + Vector3.LEFT * 3.9
	other.at = bird.seat + Vector3.RIGHT * 4.0
	flock._birds.append(bird)
	flock._birds.append(neighbour)
	flock._birds.append(other)
	flock._turn_in(bird)
	assert_eq(bird.do, BirdAct.Do.LAND)
	assert_true(bird.over.is_equal_approx(Vector3(9.7, 5, 0)))
	bird.t = bird.down_s + 0.3
	flock._come_down(bird, 0.3)
	assert_gt(bird.at.y, bird.seat.y)
	assert_eq(bird.do, BirdAct.Do.LAND)
	bird.t += 0.45
	flock._come_down(bird, 0.45)
	assert_eq(bird.do, BirdAct.Do.SIT)
	assert_eq(bird.at, bird.seat)
	assert_eq(bird.pitch, 0.0)
	assert_eq(neighbour.dip, 0.5)
	assert_eq(other.dip, 0.0, "the four-metre boundary is outside the group")


func test_weather_hut_waits_for_the_second_line_of_flags_to_settle() -> void:
	var flags: BuntingAct = autofree(BuntingAct.new())
	flags.opts = _act_options("rime", "weather_hut", "bunting")
	flags.t = 20.0
	assert_false(flags.done(), "still searching for anchors")
	flags._hung = true
	flags._run0 = flags.t
	for i: int in int(flags.opt("lines", 0)):
		flags._lines.append({"id": i})
	assert_eq(flags._lines.size(), 2)
	assert_eq(flags._wear(), "signal")
	# The first line settles after 2.7 + 2.6 s. The next one started 0.35 s later.
	flags.t = 25.4
	assert_false(flags.done())
	flags.t = 25.66
	assert_true(flags.done())
	assert_almost_eq(BuntingAct._between(Vector3(1, 8, 1), Vector3(1, 2, -1)), 90.0, 0.001)
