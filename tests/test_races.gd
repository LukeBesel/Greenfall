extends GutTest

const GuideT := preload("res://planet/races/race_guide.gd")
## Races beside the story (planet/races/, data/races.json, data/race_courses/).

const Way = preload("res://planet/races/race_way.gd")
const Rival = preload("res://planet/races/race_rival.gd")

var _flags: Dictionary


func before_each() -> void:
	_flags = GameState.flags
	GameState.flags = {}


func after_each() -> void:
	GameState.flags = _flags


func _course(def: Dictionary) -> Dictionary:
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/race_courses/%s.json" % def["planet"]))
	return file["courses"].get(def["id"], {})


func _way(course: Dictionary) -> Way:
	var pts := PackedVector3Array()
	for p: Array in course["way"]:
		pts.append(Vector3(p[0], p[1], p[2]).normalized())
	return Way.new(pts, 115.0)


func test_two_or_three_races_on_every_planet() -> void:
	var count: Dictionary = {}
	for def: Dictionary in Races.all():
		count[def["planet"]] = int(count.get(def["planet"], 0)) + 1
	for planet: String in ["verdance", "ochre", "tidewell", "rime", "anvil"]:
		assert_between(int(count.get(planet, 0)), 2, 3, planet)


func test_every_race_has_its_course_laid_out() -> void:
	for def: Dictionary in Races.all():
		var c: Dictionary = _course(def)
		assert_false(c.is_empty(), "%s: run tools/race_bake.gd" % def["id"])
		if c.is_empty():
			continue
		assert_gt((c["gates"] as Array).size(), 5, def["id"])
		var hunt: bool = Races.is_hunt(def)
		assert_eq(hunt, str(def["rival"]) == "", "%s: a hunt has no robot, every other race has one" % def["id"])
		var from: float = 0.0
		for g: Dictionary in c["gates"]:
			assert_eq(g["look"] == "flag", hunt, def["id"])
			assert_gt(float(g["m"]), from + 8.0, "%s: gates one after the other" % def["id"])
			from = float(g["m"])


func test_the_courses_belong_to_the_planets_as_they_are() -> void:
	for planet: String in ["verdance", "ochre", "tidewell", "rime", "anvil"]:
		var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/race_courses/%s.json" % planet))
		assert_eq(int(file["seed"]), int(GlobeSpec.of(planet).get("seed", 4471)), planet)


func test_the_robot_needs_exactly_its_time() -> void:
	for def: Dictionary in Races.all():
		if Races.is_hunt(def):
			continue
		var way: Way = _way(_course(def))
		var r: Rival = autofree(Rival.new())
		r.setup(way, def["ride"], def, func(d: Vector3) -> Vector3: return d * 115.0)
		assert_almost_eq(r.metres_at(0.0), 0.0, 0.5, def["id"])
		assert_almost_eq(r.metres_at(float(def["rival_s"])), way.length_m(), 1.0, def["id"])
		assert_almost_eq(r.clock_at(r.metres_at(20.0)), 20.0, 0.3, def["id"])


func test_every_prize_is_there_to_be_won() -> void:
	for def: Dictionary in Races.all():
		var prize: Dictionary = def["prize"]
		assert_ne(Races.prize_name(def), "", def["id"])
		if prize.has("head"):
			var hat: Dictionary = LumiStyle.option("head", prize["head"])
			assert_false(hat.is_empty(), "%s: the hat is in the Locker" % def["id"])
			assert_true(preload("res://player/lumi_hats.gd").has(str(hat.get("build", ""))), "%s: and has a shape" % def["id"])
		elif prize.has("flag"):
			assert_eq(Tunes.song(prize["song"]).get("secret", ""), prize["flag"], def["id"])
			assert_true(prize["flag"] in preload("res://systems/locker_items.gd").SECRETS, "%s: goes with Lumi to the other planets" % def["id"])
			assert_ne(Tunes.secret_source(prize["song"]), "", def["id"])
			assert_gt(float(prize["owned_parts"]), 0.0, "%s: something else if he has the CD" % def["id"])
		else:
			assert_gt(float(prize.get("parts", 0.0)), 0.0, def["id"])


func test_an_old_save_knows_of_no_race() -> void:
	for def: Dictionary in Races.all():
		assert_false(Races.won(def["id"]), def["id"])


func test_the_achievement_fits_under_steams_limit() -> void:
	assert_lte(Achievements.defs().filter(Achievements.on_steam).size() - (Homeward.later_cfg()["achievements"] as Array).size(), 100)
	assert_eq(str(Achievements.def("races_planet")["cond"]["key"]), "races_all_here")


## Stone Arch Run comes home at a right angle to the way it sets off: measured by the start, a straight
## run over the line did not count.
func test_the_finish_looks_the_way_lumi_comes() -> void:
	for def: Dictionary in Races.all():
		var way: Way = _way(_course(def))
		way = Way.new(way.pts, 115.0 * float(_course(def)["length_m"]) / way.length_m())  # as big as the planet is
		assert_gt(Races.home_on(way).dot(way.ahead(way.length_m() - 6.0)), 0.85, "%s: he goes straight through it" % def["id"])


func test_story_lines_wait_until_the_race_is_over() -> void:
	var was: Subtitles = Subtitles.current
	var subs := Subtitles.new()
	add_child_autofree(subs)
	await get_tree().process_frame
	Subtitles.current = subs
	Subtitles.race_hold(true)
	subs.queue_toast("Every letter is home.", "goal")
	assert_eq(subs._held_toasts.size(), 1, "kept, not shown")
	assert_false(subs.guide_ready(), "Juno waits too")
	Subtitles.race_hold(false)
	subs._flush_held_toasts()
	assert_eq(subs._held_toasts.size(), 0, "shown after the race")
	Subtitles.current = was


func test_the_boat_earns_nothing_in_a_race() -> void:
	var notes := Research.new()
	add_child_autofree(notes)
	var before: float = GameState.get_currency("cubes").to_float()
	Research.unpaid_hex = true
	EventBus.hex_cleaned.emit(0, Vector3.ZERO, BigNum.zero())
	Research.unpaid_hex = false
	assert_eq(GameState.get_currency("cubes").to_float(), before)


func test_a_race_may_bring_its_own_weather() -> void:
	for def: Dictionary in Races.all():
		if def.has("weather"):
			var ids: Array = PlanetWeather.load_cfg(def["planet"])["spells"].map(func(s: Dictionary) -> String: return s["id"])
			assert_has(ids, def["weather"], def["id"])
	var w := PlanetWeather.new()
	w._spells = {"a": {"id": "a"}, "storm": {"id": "storm"}}
	w.spell = "a"
	w.strength = 1.0
	w.lend("storm")
	assert_eq(w.spell, "storm")
	w._turn_lent(PlanetWeather.LENT_IN_S)
	assert_eq(w.strength, 1.0, "up within seconds")
	w.lend("")
	w._turn_lent(PlanetWeather.LENT_OUT_S * 0.5)
	assert_eq(w.spell, "storm", "it settles, it doesn't vanish")
	w._turn_lent(PlanetWeather.LENT_OUT_S)
	assert_eq(w.spell, "a", "and what was in the air goes on")
	w.free()


func test_the_result_counts_as_on_screen() -> void:
	var world: Node = autofree(Node.new())  # not in the tree: Races must not set itself up
	assert_false(Races.on_screen(world))
	var r := Races.new()
	r.name = "Races"
	world.add_child(r)
	r._result_t = 3.0
	assert_false(Races.running(world))
	assert_true(Races.on_screen(world), "base cards wait for the finishing time")
	r._result_t = 0.0
	assert_false(Races.on_screen(world))


## The arrows on the ground: ahead of Lumi, toward the goal, back when a flag lies behind him.
func test_the_arrows_lead_to_the_goal() -> void:
	var pts := PackedVector3Array()
	for i: int in 61:
		pts.append(Vector3(sin(i * 0.005), cos(i * 0.005), 0.0))
	var way := Way.new(pts, 1000.0)
	var g := GuideT.new()
	add_child_autofree(g)
	var frame := func(d: Vector3, on: Vector3) -> Transform3D: return Transform3D(SphereMath.basis_from_up_fwd(d, on), d * 1000.0)
	for ride: String in ["foot", "sled", "boat"]:
		assert_true(Races.guide_cfg(ride).has_all(["beam_m", "tall_m", "low_m", "tip_m", "arrow_m", "long_m", "mat_m", "every_m", "clear_m", "ahead_m", "lift_m"]), ride)
	g.setup(Races.guide_cfg("foot"), frame)
	g.trail(way, 100.0, 200.0, false, 0.1)
	assert_gt(g._slots.count(-1), 0, "none under his feet")
	assert_gt(g._slots.filter(func(i: int) -> bool: return i > 0).size(), 6, "a row of arrows on to the gate")
	g.trail(way, 100.0, 60.0, true, 0.1)
	assert_between(g._slots.filter(func(i: int) -> bool: return i < -1).size(), 3, 7, "and only as far back as the flag he has passed")
	g.clear_trail()
	assert_false(g._trail.visible)
