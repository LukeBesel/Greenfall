extends GutTest
## [v7play] Release checks from the one-planet release. [planets] Since 8 Dec every planet is open and
## the way on is each planet's 25% clean gate: those rules are tested in tests/test_planets_gate.gd.
## The "closed" data stays (a planet can still be shut with "open": false), so its text is checked here.

var _profile: Dictionary
var _flags: Dictionary


func before_each() -> void:
	_profile = CradleMode.profile.duplicate(true)
	_flags = GameState.flags.duplicate(true)
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()


func after_each() -> void:
	CradleMode.profile = _profile
	GameState.flags = _flags


func test_closed_text_is_there_and_translated() -> void:
	var c: Dictionary = Homeward.closed_cfg()
	var texts: Array = [str(c["map_line"]), str(c["toast"])]
	texts.append_array(c["drive_lines"])
	assert_gt((c["drive_lines"] as Array).size(), 0)
	var was: String = TranslationServer.get_locale()
	for loc: String in ["de", "fr", "es", "pt_BR", "zh_CN", "ja"]:
		TranslationServer.set_locale(loc)
		for t: Variant in texts:
			assert_ne(TranslationServer.translate(str(t)), str(t), "%s has a %s translation" % [t, loc])
	TranslationServer.set_locale(was)


func test_robot_stuck_flag_is_recent_not_lifetime() -> void:
	var crew := SphereCrew.new()
	autofree(crew)
	var u: Dictionary = {"stall_t": 0.0, "log": {"unstuck": 5.0}}
	crew._t = 1000.0
	assert_false(crew.is_stuck(u), "old escapes don't keep a robot red in the Command view")
	u["unstuck_at"] = 990.0
	assert_true(crew.is_stuck(u), "just freed from a stall")
	u["unstuck_at"] = 900.0
	assert_false(crew.is_stuck(u))
	u["stall_t"] = SphereCrew.STALL_S
	assert_true(crew.is_stuck(u), "stalled right now")


func test_robot_arm_settles_on_long_frames() -> void:
	var v := RobotVisual.new()
	autofree(v)
	var arm := Node3D.new()
	v.add_child(arm)
	v.set("_arm", arm)
	for i: int in 200:
		v.animate(0.0, false, 0.7)
	assert_true(arm.transform.is_finite(), "a 0.7 s frame no longer drives the arm to NaN")


func test_station_wake_lines_are_each_their_own() -> void:
	var seen: Dictionary = {}
	for n: int in range(2, 7):
		var why: String = Objectives.goal_reason({"id": "hub_wake_%d" % n, "type": "stat", "key": "hubs_woken"})
		assert_ne(why, "", "hub_wake_%d has a reason" % n)
		if n >= 3:
			assert_false(seen.has(why), "hub_wake_%d says its own line, not the shared one" % n)
		seen[why] = true


func test_to_be_continued_card_text_is_data_and_translated() -> void:
	var t: Dictionary = ToBeContinued.texts()
	assert_ne(str(t["title"]), "")
	assert_ne(str(t["line"]), "")
	assert_string_contains(str(t["meter"]), "/10", "the home meter")
	var c: Dictionary = Homeward.closed_cfg()["card"]
	var was: String = TranslationServer.get_locale()
	for loc: String in ["de", "fr", "es", "pt_BR", "zh_CN", "ja"]:
		TranslationServer.set_locale(loc)
		for k: String in ["title", "line", "hint"]:
			assert_ne(TranslationServer.translate(str(c[k])), str(c[k]), "card %s has a %s translation" % [k, loc])
	TranslationServer.set_locale(was)
	assert_eq(ToBeContinued.seen_flag(), "tbc_seen_verdance")
