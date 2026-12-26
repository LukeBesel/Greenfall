extends GutTest
## Lumi's lanes on Anvil (planet/planets/anvil/fun/bowling*.gd): how the balls, drums and pucks
## behave, and how a round is counted and kept. The lanes in the real game: --fun-play=bowling.

const Sim := preload("res://planet/planets/anvil/fun/bowling_sim.gd")
const Lane := preload("res://planet/planets/anvil/fun/bowling_lane.gd")
const SLOWEST_S: float = 10.0


func _cfg(site: String) -> Dictionary:
	return (AnvilFun.data("bowling")["lanes"] as Dictionary)[site]


## One ball at the full set. turn and pull as Lumi's place behind the rail gives them, -1..1 and 0..1.
func _bowl(turn: float, pull: float) -> Sim:
	var cfg: Dictionary = _cfg("10")
	var s := Sim.new(cfg["sim"])
	for at: Vector2 in Sim.triangle(float(cfg["first"]), float(cfg["gap"])):
		s.add("drum", at)
	var ball: Sim.Body = s.add("ball", Vector2(0, Lane.GO_Z))
	ball.vel = Vector2(0, lerpf(float(cfg["pull"]["slow"]), float(cfg["pull"]["fast"]), pull)).rotated(deg_to_rad(float(cfg["turn"]["aim_deg"])) * turn)
	s.start()
	s.finish()
	return s


func test_a_ball_down_the_middle_takes_most_drums_and_one_in_the_gutter_none() -> void:
	assert_gte(_bowl(0.0, 1.0).fallen(), 6)
	assert_eq(_bowl(1.0, 1.0).fallen(), 0)
	assert_eq(_bowl(-1.0, 0.4).fallen(), 0)


func test_every_throw_ends_soon_with_everything_at_rest_on_the_lane() -> void:
	var strikes: int = 0
	var most_by_pull: Array[int] = []
	for pull10: int in [0, 3, 6, 10]:
		var line: String = ""
		var most: int = 0
		for turn: int in range(-20, 21):
			var s: Sim = _bowl(turn / 20.0, pull10 / 10.0)
			assert_lt(s.time, SLOWEST_S)
			for b: Sim.Body in s.bodies:
				assert_true(b.vel == Vector2.ZERO and b.pos.is_finite() and absf(b.pos.x) < 2.3 and b.pos.y < 13.0, "%s at %s" % [b.kind, b.pos])
			strikes += 1 if s.fallen() == 10 and pull10 == 10 else 0
			most = maxi(most, s.fallen())
			line += " %d" % s.fallen()
		most_by_pull.append(most)
		gut.p("pull %.1f:%s" % [pull10 / 10.0, line])
	assert_between(strikes, 2, 14)  # of 41 aims at full pull: there to be found, not everywhere
	assert_gt(most_by_pull[3], most_by_pull[0], "a harder roll does more")


func test_a_light_touch_only_rocks_a_drum() -> void:
	var s := Sim.new(_cfg("10")["sim"])
	s.add("drum", Vector2(0, 5))
	var ball: Sim.Body = s.add("ball", Vector2(0, 4))
	ball.vel = Vector2(0, 0.9)
	s.start()
	s.finish()
	assert_eq(s.fallen(), 0)
	assert_true(s.bodies[0].moved)


func test_lumi_in_the_way_stops_the_ball_and_spoils_the_throw() -> void:
	var s := Sim.new(_cfg("10")["sim"])
	s.add("drum", Vector2(0, 9))
	var ball: Sim.Body = s.add("ball", Vector2(0, 0.6))
	ball.vel = Vector2(0, 6)
	s.guest = {"at": Vector2(0, 5), "vel": Vector2.ZERO, "r": 0.42}
	s.start()
	s.finish()
	assert_true(s.touched)
	assert_eq(s.fallen(), 0)


func test_a_puck_stops_where_the_pull_says_and_can_be_knocked_on() -> void:
	var cfg: Dictionary = _cfg("16")
	var drag: float = float(cfg["sim"]["puck"]["drag"])
	var s := Sim.new(cfg["sim"])
	var puck: Sim.Body = s.add("puck", Vector2(0, Lane.GO_Z))
	puck.vel = Vector2(0, sqrt(2.0 * drag * 9.0))
	s.start()
	s.finish()
	assert_almost_eq(puck.pos.y, Lane.GO_Z + 9.0, 0.1)
	assert_lt(s.time, SLOWEST_S)
	assert_eq(Sim.ring_points(puck.pos, Vector2(0, float(cfg["middle"])), cfg["rings"]), 5)
	var second: Sim.Body = s.add("puck", Vector2(0, Lane.GO_Z), 1)
	second.vel = Vector2(0, 4.4)
	s.start()
	s.finish()
	assert_gt(puck.pos.y, Lane.GO_Z + 9.1)
	assert_lt(second.pos.y, puck.pos.y)


func test_the_farthest_puck_falls_off_the_end_and_does_not_count() -> void:
	var cfg: Dictionary = _cfg("16")
	var s := Sim.new(cfg["sim"])
	var puck: Sim.Body = s.add("puck", Vector2(0, Lane.GO_Z))
	puck.vel = Vector2(0, sqrt(2.0 * float(cfg["sim"]["puck"]["drag"]) * float(cfg["pull"]["long"])))
	s.start()
	s.finish()
	assert_true(puck.out)


func _lane_of(site: String, keep: Dictionary) -> Lane:
	var one := Lane.new()
	one.setup(_cfg(site), keep, 1.0)
	one.set_process(false)
	add_child_autofree(one)
	await one.build()
	return one


## Lets the ball now on its way come to rest and counts it.
func _finish(one: Lane, turn: float, pull: float) -> void:
	one.phase = Lane.Phase.ROLLING
	var way := Vector2(0, 1).rotated(-deg_to_rad(float(one.cfg["turn"]["aim_deg"])) * turn)
	one._ball_body = one.sim.add("ball" if one.kind == "drums" else "puck", way * Lane.GO_Z, int(one.keep["throws"]))
	one._ball_body.vel = way * one.speed_of(pull)
	one.sim.start()
	one.sim.finish()
	one._count()


func test_a_round_is_three_balls_and_the_best_score_stays() -> void:
	var keep: Dictionary = {}
	var one: Lane = await _lane_of("10", keep)
	watch_signals(one)
	var sum: int = 0
	for k: int in 3:
		_finish(one, 0.05, 1.0)
		sum += int((keep["rolls"] as Array)[k])
		if one._move:
			one._move.kill()
		one.tidying = false
		one._set_up()
	assert_eq(keep["score"], sum)
	assert_eq(keep["best"], sum)
	assert_eq(keep["throws"], 0, "the next ball starts a new round")
	assert_eq(keep["left"], range(10))
	assert_signal_emit_count(one, "round_over", 1)
	assert_signal_emit_count(one, "rolled", 3)


func test_a_round_goes_on_after_a_load() -> void:
	var saved: Dictionary = JSON.parse_string(JSON.stringify({"throws": 1, "score": 7, "rolls": [7], "left": [6, 7, 9], "best": 12}))
	var one: Lane = await _lane_of("10", saved)
	assert_eq(one.sim.of_kind("drum").map(func(b: Sim.Body) -> int: return b.index), [6, 7, 9])
	assert_eq(one.balls_left(), 2)
	assert_string_contains(one._scores.text, "12")
	var pucks: Lane = await _lane_of("16", JSON.parse_string(JSON.stringify({"throws": 2, "score": 5, "rolls": [5, 0], "left": [[0.1, 9.5], []], "best": 5})))
	assert_eq(pucks.sim.bodies.size(), 1)
	assert_eq(pucks.balls_left(), 1)


func test_pucks_are_counted_from_where_they_lie_at_the_end() -> void:
	var keep: Dictionary = {}
	var one: Lane = await _lane_of("16", keep)
	var on_middle: float = inverse_lerp(float(one.cfg["pull"]["short"]), float(one.cfg["pull"]["long"]), float(one.cfg["middle"]) - Lane.GO_Z)
	_finish(one, 0.0, on_middle)
	assert_eq(keep["score"], 5)
	_finish(one, 0.0, 1.0)
	assert_eq((keep["rolls"] as Array)[0], 0, "the second one knocked it out of the rings")
	assert_eq(keep["throws"], 2)


func test_the_old_scores_can_be_beaten_in_order_and_the_words_are_there() -> void:
	for site: String in ["10", "16"]:
		var cfg: Dictionary = _cfg(site)
		var last: int = 0
		for old: Dictionary in cfg["old"]:
			assert_between(int(old["need"]), maxi(last, int(old["score"])), int(cfg["score_max"]))
			assert_string_contains(tr(str(old["line"])) % str(int(old["parts"])), str(int(old["parts"])))
			last = int(old["need"]) + 1
		for key: String in ["take", "set", "go"]:
			assert_false(str(cfg[key]["prompt"]).is_empty())


func test_a_ball_is_taken_with_free_hands_only_and_its_roll_is_a_surprise_of_its_own() -> void:
	var one: Lane = await _lane_of("10", {})
	var him: Patch = autofree(Patch.new())
	var bale: JunkCube = autofree(JunkCube.new())
	one.lumi = him
	him.carried.append(bale)
	assert_false(one.can_take(), "his arms are full")
	him.carried.clear()
	assert_true(one.can_take())
	var part: FunPart = autofree((load("res://planet/planets/anvil/fun/bowling.gd") as GDScript).new())
	part.set("lane", one)
	assert_false(part.showing(), "a lane at rest holds nothing up")
	one.phase = Lane.Phase.ROLLING
	assert_true(part.showing())
	one.phase = Lane.Phase.READY
	one.lumi = null


func test_the_lanes_are_in_the_game() -> void:
	assert_has(AnvilFun.PARTS, "bowling")
	assert_does_not_have(AnvilFun.PARKED, "bowling")


func test_the_prompt_says_how_to_aim_until_a_first_round_counts() -> void:
	var one: Lane = await _lane_of("10", {})
	var part: FunPart = autofree((load("res://planet/planets/anvil/fun/bowling.gd") as GDScript).new())
	assert_string_contains(str(part.call("_go_words", one)), tr("Move to aim, step back for power"))
	one.keep["best"] = 5
	assert_eq(str(part.call("_go_words", one)), tr(str(one.cfg["go"]["prompt"])), "he knows by now")
