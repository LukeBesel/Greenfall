extends GutTest
## The duck convoy (story/duck_convoy.gd, data/ducks.json): the data, when it opens, that each sight
## counts once and pays once, that a save keeps it, and that a duck hops where it should.

var _saved: Dictionary


func before_each() -> void:
	_saved = GameState.to_dict()
	GameState.new_game()


func after_each() -> void:
	GameState.from_dict(_saved)


func _new() -> DuckConvoy:
	var d: DuckConvoy = autofree(DuckConvoy.new())
	return d


func test_the_sights_are_well_formed() -> void:
	var ids: Array = []
	for s: Dictionary in DuckConvoy.sights():
		assert_false(s["id"] in ids, "one %s" % s["id"])
		ids.append(s["id"])
		assert_between(str(s["toast"]).length(), 10, 80, s["id"])
		var b := DuckProps.build(str(s["kind"]))
		var ducks: Array = b["ducks"]
		assert_between(ducks.size(), 1, 8, "%s has ducks" % s["id"])
		for k: int in b["wears"]:
			assert_lt(k, ducks.size())
			(b["wears"][k] as Node3D).free()
		(b["node"] as Node3D).free()
	assert_between(ids.size(), 5, 7)
	assert_eq(ids[-1], "boot", "the sleeper is last: the convoy comes to fetch it")
	assert_eq(int(DuckConvoy.cfg()["convoy"]), 48, "Lumi counts right")
	assert_eq(DuckProps.tub_ducks().size(), 11, "and Juno is right about the ones that stay")
	for c: String in DuckConvoy.cfg()["chats"]:
		for b: Dictionary in DuckConvoy.cfg()["chats"][c]:
			assert_true(b.keys()[0] in ["lumi", "juno"] and str(b.values()[0]).length() <= 60, c)


func test_it_opens_late_and_only_on_verdance() -> void:
	assert_false(DuckConvoy.opens("verdance", false, 0.05))
	assert_true(DuckConvoy.opens("verdance", true, 0.05), "all bases awake")
	assert_true(DuckConvoy.opens("verdance", false, 0.09), "or enough of it clean")
	assert_true(DuckConvoy.opens("verdance", true, 0.9), "and for a save from after the ending")
	assert_false(DuckConvoy.opens("ochre", true, 1.0))


func test_a_new_base_brings_the_next_one_sooner() -> void:
	assert_eq(DuckConvoy.gap_s(3), float(DuckConvoy.cfg()["first_s"]))
	_new().found("queue")
	DuckConvoy.st()["hub"] = 3
	assert_gt(DuckConvoy.gap_s(3), 120.0, "never all in one minute")
	assert_lt(DuckConvoy.gap_s(1), DuckConvoy.gap_s(3))


func test_each_counts_once_and_only_the_last_pays() -> void:
	var d := _new()
	var had := GameState.get_currency("cubes").to_float()
	for i: int in DuckConvoy.sights().size():
		assert_false(DuckConvoy.done())
		assert_eq(GameState.get_currency("cubes").to_float(), had)
		var id := str(DuckConvoy.next_sight()["id"])
		d.found(id)
		d.found(id)
		assert_eq((DuckConvoy.st()["found"] as Array).size(), i + 1)
	assert_true(DuckConvoy.done())
	var paid := GameState.get_currency("cubes").to_float()
	assert_almost_eq(paid - had, float(DuckConvoy.cfg()["reward_cubes"]), 0.5)
	d.found("boot")
	assert_eq(GameState.get_currency("cubes").to_float(), paid)


func test_a_save_keeps_it() -> void:
	var d := _new()
	d.found("queue")
	d.found("foreman")
	DuckConvoy.st()["at"] = [0.0, 1.0, 0.0, 0.5]
	var saved: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	GameState.new_game()
	assert_eq((DuckConvoy.st()["found"] as Array).size(), 0, "an old save starts at the first one")
	GameState.from_dict(saved)
	assert_eq(DuckConvoy.next_sight()["id"], "gnomes")
	assert_eq(DuckConvoy.st()["at"], [0.0, 1.0, 0.0, 0.5], "the waiting sight stays where it stands")
	assert_eq(DuckConvoy.gap_s(int(DuckConvoy.st()["hub"])), float(DuckConvoy.cfg()["same_base_s"]))
	d.found("gnomes")
	assert_false(DuckConvoy.st().has("at"), "found: nothing waits there any more")


func test_a_duck_hops_along_the_ground_and_is_gone_at_the_end() -> void:
	var path := PackedVector3Array()
	for k: int in 30:
		path.append(Vector3(k * DuckConvoy.STEP_M, 500.0, 0))
	var full: float = 29 * DuckConvoy.STEP_M
	var from := path[0] - Vector3(1.0, 0, 0)
	assert_almost_eq(DuckConvoy._hopping(path, -1.0, 1.5, 0, 0.0, from, 1.0).origin.x, -1.0, 0.01, "it starts where it sat")
	for s: float in [0.5, 3.0, 7.7]:
		var t := DuckConvoy._hopping(path, s, 1.5, 1, 0.0)
		assert_almost_eq(t.origin.x, s, 0.05)
		assert_between(t.origin.y, 499.99, 500.3)
		assert_gt(t.basis.z.normalized().x, 0.95, "beak first")
		assert_gt(t.basis.determinant(), 0.0)
	assert_lt(DuckConvoy._hopping(path, full, 1.5, 0, 0.0).basis.y.length(), 0.01)
