extends GutTest
## The Mess Hall's soup (planet/planets/rime/jobs/soup_rules.gd) without the world.

const Rules := preload("res://planet/planets/rime/jobs/soup_rules.gd")
const SITE: int = 10


func _step() -> Dictionary:
	for s: Dictionary in HubPlan.chain("rime", SITE):
		if s["do"] == "job":
			return s
	return {}


func _rules(state: Dictionary = {}) -> Rules:
	return Rules.new(state, _step())


## Gets a thing the way a player does: works at its source, takes it.
func _fetch(r: Rules, id: String, jar: String = "dill") -> void:
	for k: int in 9:
		if not r.is_ready(id):
			r.toil(id)
	assert_true(r.take(id, jar if id == "jar" else ""), "%s comes along" % id)


func _light(r: Rules) -> void:
	assert_true(r.take(Rules.LOG))
	assert_eq(r.at_pot(), "log")
	r.feed_fire()


## One right step after another, by where the card leads. Returns how many steps it took.
func _play(r: Rules) -> int:
	for turn: int in 200:
		match r.goal():
			"board":
				r.s["asked"] = r.num("asked") + 1
				r.s["read"] = true
			"pile":
				r.take(Rules.LOG)
			"pot":
				match r.at_pot():
					"log": r.feed_fire()
					"stir": r.s["stir"] = r.num("stir") + 1
					"right": r.add()
					var other:
						fail_test("the card leads to the pot, but it says '%s'" % other)
						return -1
			"table":
				r.s["swept"] = r.num("swept") + 1
			"note":
				r.s["note"] = true
			"shelf":
				r.shelve()
				r.take("jar", "dill")
			"bench":
				if r.hand() != "":
					r.park()
				else:
					r.take(r.next())
			"bell":
				return turn
			var id:
				if r.is_ready(id):
					r.take(id)
				elif r.toil(id):
					r.take(id)
	return -1


func test_the_card_leads_to_the_end() -> void:
	var r := _rules()
	assert_between(_play(r), 20, 80)
	assert_eq(r.pot(), Array(Rules.ORDER))


func test_everything_can_be_fetched_first_and_the_bench_holds_it() -> void:
	var r := _rules({"read": true})
	for id: String in ["herring", "water", "onions", "potatoes", "jar", "carrots"]:
		_fetch(r, id)
		assert_false(r.take("onions"), "one thing at a time")
		r.park()
	assert_eq(r.bench().size(), 6)
	assert_between(_play(r), 10, 60)


func test_a_wrong_thing_comes_out_whole_and_two_bring_a_hint() -> void:
	var r := _rules({"read": true})
	_light(r)
	_fetch(r, "carrots")
	assert_eq(r.at_pot(), "right")
	r.add()
	assert_false(r.hint(), "after the first round the player thinks for himself")
	assert_eq(r.goal(), "board", "the marker gives nothing away")
	for k: int in 2:
		if k == 0:
			_fetch(r, "herring")
		else:
			assert_true(r.take("herring"), "it lies on the bench")
		assert_eq(r.at_pot(), "wrong")
		r.refuse()
		assert_true("herring" in r.bench())
		assert_eq(r.pot(), ["carrots"])
	assert_true(r.hint())
	assert_eq(r.goal(), "onions")


func test_cold_water_puts_the_fire_out_and_stirring_comes_before_it() -> void:
	var r := _rules({"read": true})
	_light(r)
	for id: String in ["carrots", "onions"]:
		_fetch(r, id)
		r.add()
	_fetch(r, "water")
	assert_eq(r.at_pot(), "stir first")
	r.park()
	for k: int in Rules.STIRS:
		assert_eq(r.at_pot(), "stir")
		r.s["stir"] = r.num("stir") + 1
	assert_true(r.take("water"))
	assert_eq(r.at_pot(), "right")
	r.add()
	assert_false(r.burning())
	_fetch(r, "potatoes")
	assert_eq(r.at_pot(), "cold", "nothing goes into a cold pot")


func test_only_one_jar_is_right_by_both_clues() -> void:
	var step: Dictionary = _step()
	var jars: Array = step["jars"]
	assert_eq(jars.size() % 2, 0, "half for baking, half for soup")
	var right: Array = jars.slice(jars.size() / 2).filter(func(j: Dictionary) -> bool: return j["id"] not in ["salt", "pepper"])
	assert_eq(right.size(), 1)
	assert_eq(right[0]["id"], step["right"])
	var r := _rules({"read": true, "fire": true, "stir": 3, "pot": Array(Rules.ORDER.slice(0, 5))})
	for j: Dictionary in jars:
		r.shelve()
		assert_true(r.take("jar", str(j["id"])))
		assert_eq(r.at_pot(), "right" if j["id"] == step["right"] else "wrong")


func test_a_loaded_save_goes_on() -> void:
	var r := _rules({"read": true})
	_light(r)
	for id: String in ["carrots", "onions"]:
		_fetch(r, id)
		r.add()
	r.toil("water", 3)
	r.s["stir"] = 2
	var again := _rules(JSON.parse_string(JSON.stringify(r.s)))
	assert_eq(again.next(), "water")
	assert_eq(again.work("water"), 3)
	assert_true(again.wants_stir())
	assert_between(_play(again), 5, 80)


func test_every_text_is_there_and_short() -> void:
	var step: Dictionary = _step()
	assert_eq(int(step["count"]), Rules.ORDER.size() + 1)
	assert_eq((step["food"] as Array).map(func(f: Dictionary) -> String: return f["id"]), Array(Rules.ORDER))
	assert_eq((step["lines"] as Array).size(), 5)
	var spoken: Array = []
	for f: Dictionary in step["food"]:
		for key: String in ["name", "text", "line", "desc", "hint"]:
			assert_ne(str(f.get(key, "")), "", "%s has its %s" % [f["id"], key])
		spoken.append_array([f["line"], f["desc"], f["hint"]])
	for j: Dictionary in step["jars"]:
		spoken.append(j["desc"])
		assert_true(j["desc"] != "" or j["id"] == step["right"])
	for k: String in ["first", "again", "sunday", "served"]:
		spoken.append(step["fire_lines"][k]["text"])
	for k: String in ["board", "pile", "stove", "stir", "shelf", "bell"]:
		assert_ne(str(step["cards"][k]["text"]), "")
	for line: String in spoken:
		assert_lt(line.length(), 90, line)


func test_the_stand_in_sounds_exist() -> void:
	for id: String in ["clunk", "crunch", "engine_cough", "groan", "ice_crack", "lake_lap", "pop", "steam", "sweep", "thud", "thunk", "tick", "tidewell_bell", "whoosh"]:
		assert_true(Audio.has_sound(id), id)
