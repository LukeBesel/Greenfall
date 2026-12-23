extends GutTest
## The Codex listed wrecks of the old flat districts that no planet places, so its Landmarks could
## never be filled. What it lists is checked here against the wrecks the planets' own data places.

var _kept: Dictionary
var _dev: Dictionary


func before_each() -> void:
	_kept = GameState.flags
	_dev = DevHooks.args.duplicate(true)
	GameState.flags = {}
	DevHooks.args.erase("close-planets")
	DevHooks.args["open-planets"] = true


func after_each() -> void:
	GameState.flags = _kept
	DevHooks.args.clear()
	DevHooks.args.merge(_dev)


## The wreck models the planets roll (OrbitPlanet._planet_junk).
func _placed() -> Array[String]:
	var out: Array[String] = []
	for p: Dictionary in Homeward.planets():
		var own: Dictionary = PlanetLook.register_junk(str(p["id"]))
		for d: Dictionary in own.get("landmarks", Economy.landmarks):
			if not str(d["id"]) in out:
				out.append(str(d["id"]))
	out.sort()
	return out


func _listed() -> Array[String]:
	var out: Array[String] = []
	for e: Dictionary in Codex.shown():
		if str(e["cat"]) == "landmarks":
			out.append(str(e["id"]))
	out.sort()
	return out


func test_the_codex_lists_the_wrecks_that_lie_on_a_planet() -> void:
	var placed := _placed()
	assert_gt(placed.size(), 9, "more than the first planet's")
	assert_eq(_listed(), placed)
	assert_eq(Codex.total("landmarks"), placed.size())


func test_the_landmarks_can_be_filled() -> void:
	for id: String in _placed():
		assert_true(Codex.unlock("landmarks:" + id), id)
	assert_eq(Codex.count("landmarks"), Codex.total("landmarks"))


func test_a_save_that_holds_an_old_wreck_keeps_its_page() -> void:
	var before: int = Codex.total("landmarks")
	assert_false("tree_stump_01" in _listed())
	assert_true(Codex.unlock("landmarks:tree_stump_01"))
	assert_true("tree_stump_01" in _listed())
	assert_eq(Codex.count("landmarks"), 1)
	assert_eq(Codex.total("landmarks"), before + 1)
