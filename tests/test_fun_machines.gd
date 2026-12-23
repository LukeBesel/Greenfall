extends GutTest
## The yard's machines show some character (story/machine_moods.gd): once-only firsts, how rare the rest
## is, that they wait for a clear view, that nothing is left moved, and that pay is untouched.

var _saved: Dictionary
var _still: bool


class Watched extends MachineMoods:
	var clear: bool = true

	func in_view() -> bool:
		return clear

	func sees(_m: Node3D, _within: float = -1.0) -> bool:
		return clear


func before_each() -> void:
	_saved = GameState.to_dict()
	_still = Settings.reduced_motion
	Settings.reduced_motion = false
	GameState.new_game()


func after_each() -> void:
	Settings.reduced_motion = _still
	GameState.from_dict(_saved)


func _moods() -> Watched:
	var m := Watched.new()
	m.world = autofree(Node.new())
	add_child_autofree(m)
	m.set_process(false)
	m.rng.seed = 5
	m._pass_t = INF
	return m


func _depot() -> Depot:
	var d: Depot = add_child_autofree(Depot.new())
	d.set_physics_process(false)
	return d


## What a machine looks like: every drawn node's place.
func _pose(n: Node) -> Dictionary:
	var out: Dictionary = {}
	for c: Node in n.find_children("*", "Node3D", true, false):
		out[c] = (c as Node3D).transform
	return out


func _at_rest(n: Node3D, was: Dictionary, what: String) -> void:
	for c: Node in was:
		assert_true((c as Node3D).transform.is_equal_approx(was[c]), "%s: %s is back in its place" % [what, c.name])
	assert_eq(n.find_children("*", "Node3D", true, false).size(), was.size(), "%s leaves nothing behind" % what)


func test_the_data_is_valid() -> void:
	for k: String in ["loads_gap", "sales_gap", "visits_gap", "knock_gap_s", "pass_gap_s"]:
		var r: Array = MachineMoods.cfg()[k]
		assert_true(r.size() == 2 and float(r[0]) > 0.0 and float(r[0]) <= float(r[1]), k)
	assert_gte(int((MachineMoods.cfg()["loads_gap"] as Array)[0]), 12, "rare enough to stay funny")


func test_the_first_load_burps_once() -> void:
	var m := _moods()
	var d := _depot()
	MachineMoods.tell("load", d, {"full": 1.0})
	m.step(0.2)
	assert_eq(m.played, ["burp"] as Array[String])
	m._busy.clear()
	MachineMoods.tell("load", d, {"full": 0.5})
	m.step(0.2)
	assert_eq(m.played.size(), 1)


func test_it_waits_behind_a_screen_and_a_first_is_not_lost() -> void:
	var m := _moods()
	var d := _depot()
	m.clear = false
	MachineMoods.tell("load", d)
	for i: int in 300:
		m.step(0.2)
	assert_eq(m.played.size(), 0)
	assert_false(MachineMoods.is_done("burp"), "not seen, not done: a load after a reload may still play it")
	m.clear = true
	m.step(0.2)
	assert_eq(m.played, ["burp"] as Array[String])


func test_firsts_survive_a_save_and_do_not_replay() -> void:
	var m := _moods()
	m.react("burp", _depot())
	GameState.from_dict(JSON.parse_string(JSON.stringify(GameState.to_dict())))
	assert_true(MachineMoods.is_done("burp"))
	var again := _moods()
	again.step(0.2)
	assert_eq(again.played.size(), 0, "nothing plays because of a load")
	MachineMoods.tell("load", _depot())
	again.step(0.2)
	assert_eq(again.played.size(), 0)


func test_an_old_save_is_not_given_its_firsts_late() -> void:
	GameState.stats["junk_dumps"] = 9.0
	GameState.stats["cubes_cashed"] = 4.0
	GameState.stats["bench_repaired"] = 1.0
	_moods()
	for id: String in MachineMoods.FIRSTS:
		assert_true(MachineMoods.is_done(id), id)


func test_later_loads_are_rare_and_take_turns() -> void:
	var m := _moods()
	var d := _depot()
	(MachineMoods.st()["done"] as Array).append("burp")
	var at: Array = []
	for i: int in 90:
		MachineMoods.tell("load", d, {"full": 0.5})
		m._busy.clear()
		var n: int = m.played.size()
		m.step(0.2)
		if m.played.size() > n:
			at.append(i)
	assert_between(m.played.size(), 4, 7)
	assert_eq(m.played.slice(0, 3), ["spit", "lick", "hiccup"] as Array[String])
	for i: int in range(1, at.size()):
		assert_between(at[i] - at[i - 1], 12, 20)


func test_crew_bales_and_other_planets_do_not_count() -> void:
	var m := _moods()
	MachineMoods.tell("bale", _depot(), {"crew": true, "perfect": true})
	m.step(0.2)
	assert_eq(m.played.size(), 0)


func test_every_bin_and_scale_reaction_comes_back_to_rest() -> void:
	var m := _moods()
	var d := _depot()
	for id: String in ["burp", "hiccup", "spit", "lick", "too_far", "bow", "receipt"]:
		var was := _pose(d)
		m.react(id, d)
		assert_gt(float(m._busy.get(d, 0.0)), 0.0, id)
		await wait_seconds(float(m._busy.get(d, 0.0)) + 0.5)
		_at_rest(d, was, id)
		m._busy.clear()
	assert_false(d._needle_held)


func test_a_field_scale_only_swings_its_hand() -> void:
	var m := _moods()
	var d := Depot.new()
	d.bare = true
	add_child_autofree(d)
	for id: String in ["burp", "spit", "lick", "bow", "receipt"]:
		m.react(id, d)
		assert_false(m._busy.has(d), id)
	assert_eq(d.get_child_count(), 0)


func test_reduced_motion_keeps_everything_still() -> void:
	Settings.reduced_motion = true
	var m := _moods()
	var d := _depot()
	var was := _pose(d)
	for id: String in ["burp", "hiccup", "spit", "lick", "too_far", "bow", "receipt"]:
		m.react(id, d)
	await wait_seconds(0.4)
	_at_rest(d, was, "reduced motion")


func test_the_drawer_shows_somebody_and_closes() -> void:
	var m := _moods()
	var bench: Node3D = add_child_autofree(Node3D.new())
	bench.add_child(MeshInstance3D.new())
	await YardArt.dress_bench(bench)
	YardArt.bench_state(bench, true, false)
	var was := _pose(bench)
	for id: String in ["drawer", "duck", "spanner"]:
		m.react(id, bench)
		await wait_seconds(1.6)
		assert_gt((bench.get_child(0).get_node("Drawer") as Node3D).position.z, 0.2, "%s: it is open" % id)
		await wait_seconds(3.6)
		_at_rest(bench, was, id)


func test_the_bay_knocks_only_while_it_builds_and_the_robots_end_straight() -> void:
	var bay: BotBay = autofree(BotBay.new())
	assert_false(bay.is_building())
	for n: int in range(1, 5):
		assert_eq(BotBay.leave_pose(n, BotBay.LEAVE_S), Transform3D.IDENTITY)
		assert_almost_eq(BotBay.leave_pose(n, BotBay.LEAVE_S - 0.001).basis.get_euler().length(), 0.0, 0.03, "robot %d does not snap round" % n)
	assert_almost_eq(absf(BotBay.leave_pose(2, 0.1).basis.get_euler().y), PI, 0.01, "the second comes out backwards")
	assert_eq(BotBay.leave_pose(4, 0.5), Transform3D.IDENTITY, "the fourth just goes to work")


func test_pay_does_not_change() -> void:
	var with_moods: float = _paid(true)
	assert_eq(_paid(false), with_moods)


func _paid(on: bool) -> float:
	GameState.new_game()
	var m := _moods() if on else null
	var d := _depot()
	var bale: JunkCube = JunkCube.create(BigNum.from_float(50.0), {"fill": 1.0, "perfect": true})
	add_child_autofree(bale)
	d._cash(bale)
	d._finish_intake(bale)
	if m:
		m.step(0.2)
		assert_eq(m.played, ["too_far"] as Array[String])
		m.free()
	return GameState.get_currency("cubes").to_float()


# --- The thought beside the lesson -----------------------------------------------------------------

func _banter() -> Banter:
	var b := preload("res://tests/test_banter.gd").Free.new()
	add_child_autofree(b)
	b.set_process(false)
	return b


func _bar() -> Subtitles:
	var bar := Subtitles.new()
	add_child_autofree(bar)
	bar.set_process(false)
	return bar


func test_the_aside_holds_nothing_back_and_leaves_the_clock_alone() -> void:
	var bar := _bar()
	var b := _banter()
	var next: float = float(Banter.st()["next"])
	b.playing = Banter._by_id("bin_burp")
	b._aside = true
	Subtitles.chat_up = false
	bar.queue_toast("Your robot cleaned a hex.", "info")
	bar._process(0.1)
	assert_eq(bar.current_text(), "Your robot cleaned a hex.", "it holds nothing back")
	b._play(0.1)
	assert_true(b.playing.is_empty(), "and gives way to the smallest notice")
	assert_eq(float(Banter.st()["next"]), next)
	assert_eq(int(Banter.st()["heard"]), 0)
	b.at_once("bin_burp")
	assert_true(b.playing.is_empty(), "something is up: not now")


func test_the_aside_is_never_drawn() -> void:
	var b := _banter()
	for i: int in 200:
		assert_ne(str(b.pick(true).get("id", "")), "bin_burp")
