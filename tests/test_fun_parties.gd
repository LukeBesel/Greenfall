extends GutTest
## Town evenings (story/town_evenings.gd, data/town_evenings.json): every Verdance town has its own,
## each is had once and paid once, what was reached stays reached, a save keeps all of it, and every
## model builds.

var _flags: Dictionary
var _stats: Dictionary
var _money: Dictionary


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	_money = GameState.currencies.duplicate()
	GameState.flags = {}


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.currencies = _money


func test_every_town_has_its_own_evening() -> void:
	var towns: Dictionary = TownEvenings.cfg()["towns"]
	var hubs: Array = HubPlan.entries("verdance")
	assert_eq(towns.size(), hubs.size())
	var said: Array = []
	for e: Dictionary in hubs:
		var d: Dictionary = TownEvenings.town(int(e["site"]))
		assert_false(d.is_empty(), "%s has an evening" % e["id"])
		assert_true(str(d["layout"]) in ["arc", "queue", "ring"], str(e["id"]))
		assert_true(str(d["prompt"]).begins_with("E   "), str(e["id"]))
		for k: String in ["juno", "half", "caption"]:
			var line: String = d[k]
			assert_between(line.length(), 8, 90, "%s %s" % [e["id"], k])
			assert_false(line in said, "%s is said once" % line)
			assert_false(line.contains("—") or line.contains(" - "), line)
			said.append(line)
	assert_lte(int(TownEvenings.cfg()["cubes"]), 700, "no more than a curiosity pays")
	assert_eq((TownEvenings.cfg()["robots"] as Array).size(), 4, "one number for each quality preset")
	assert_true(TownEvenings.town(99).is_empty())


func test_due_stays_due_and_comes_once() -> void:
	TownEvenings.note(9, 0.49)
	assert_true(TownEvenings.peek(9).is_empty(), "nothing is written before there is something to keep")
	TownEvenings.note(9, 0.5)
	assert_true(TownEvenings.peek(9)["half_due"])
	assert_false(TownEvenings.waiting(9))
	assert_false(TownEvenings.finish(9), "no party before the town is finished")
	TownEvenings.note(9, 1.0)
	TownEvenings.note(9, 0.98)
	assert_true(TownEvenings.waiting(9), "a piece that blows in later takes nothing back")
	assert_false(TownEvenings.waiting(7), "each town has its own")
	var before: float = GameState.get_currency("cubes").to_float()
	var eggs: int = int(GameState.stats.get("eggs_found", 0))
	assert_true(TownEvenings.finish(9))
	assert_almost_eq(GameState.get_currency("cubes").to_float() - before, float(TownEvenings.cfg()["cubes"]), 0.5)
	assert_false(TownEvenings.finish(9), "once")
	TownEvenings.note(9, 1.0)
	assert_false(TownEvenings.waiting(9))
	assert_eq(int(GameState.stats.get("eggs_found", 0)), eggs, "it is no curiosity: no stat counts it")


func test_a_save_keeps_it() -> void:
	TownEvenings.note(9, 1.0)
	TownEvenings.note(0, 0.6)
	TownEvenings.finish(9)
	TownEvenings.state(9)["spot"] = [12.5, 0.1, -40.25, 1.5]
	TownEvenings.note(7, 1.0)
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	assert_false(TownEvenings.waiting(9), "a party that was had does not come back")
	assert_true(TownEvenings.waiting(7), "one that was not still waits")
	assert_true(TownEvenings.peek(0)["half_due"])
	assert_almost_eq(float(TownEvenings.peek(9)["spot"][2]), -40.25, 0.001)
	GameState.flags = {}
	assert_false(TownEvenings.waiting(9), "a save from before this loads as it is")


## The waltz takes the place of the game's music: it goes with the Music slider, as at the jukebox.
func test_the_waltz_is_music_and_no_sound_effect() -> void:
	var te := TownEvenings.new()
	add_child_autofree(te)
	te.set_process(false)
	te.party = Node3D.new()
	te.add_child(te.party)
	te._start_music()
	assert_eq(str(te._music.bus), "Jukebox")
	te._end_music(false)


func test_models_build() -> void:
	var c: Dictionary = TownEvenings.cfg()
	for id: String in c["towns"]:
		var d: Dictionary = c["towns"][id]
		for n: Node3D in [TownEveningProps.trace(str(d["caption"]), c["flags"], 6), TownEveningProps.party(d), TownEveningProps.washing_line(str(d["line"]), c["flags"])]:
			var needs: String = {"Trace": "Photo", "Party": "Flash", "WashingLine": "Wash"}[str(n.name)]
			add_child_autofree(n)
			assert_gt(n.find_children("*", "MeshInstance3D", true, false).size(), 0, id)
			assert_not_null(n.get_node_or_null(needs), "%s %s" % [id, needs])
			assert_lt(n.find_children("*", "GeometryInstance3D", true, false).size(), 24, "%s: a handful of draws" % id)
			for l: Node in n.find_children("*", "Light3D", true, false):
				assert_false((l as Light3D).shadow_enabled, id)
		var hat := TownEveningProps.hat(str(d["hats"]), 1, c["flags"], 0.44)
		assert_eq(hat == null, str(d["hats"]) == "", id)
		if hat:
			hat.free()
