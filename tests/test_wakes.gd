extends GutTest
## The moment a base wakes (planet/sites/wake/wake_moment.gd): what the data says, that a planet without
## data wakes as it always did, and that a quit, a flight or a new level in the middle of a moment
## loses nothing. What the acts look like on every base is test_wakes_bases.gd's.

const Stage := preload("res://tests/support/wake_stage.gd")
const KEYS: Array[String] = ["line", "sound", "sting_s", "acts", "look", "chat", "_doc"]
const LOOK_KEYS: Array[String] = ["back", "up", "side", "aim", "hold"]

var _orbit: Dictionary
var _flags: Dictionary
var _stats: Dictionary
var _cur: Dictionary
var _upgrades: Dictionary
var _active: String
var _calm: bool


func before_each() -> void:
	_orbit = GameState.orbit
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	_cur = GameState.currencies.duplicate(true)
	_upgrades = GameState.upgrades.duplicate(true)
	_active = HubPlan.active_planet
	_calm = Settings.reduced_motion
	GameState.orbit = {"schema": 1}
	Settings.reduced_motion = false
	WakeMoment.forget_files()


func after_each() -> void:
	GameState.orbit = _orbit
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.currencies = _cur
	GameState.upgrades = _upgrades
	HubPlan.active_planet = _active
	Settings.reduced_motion = _calm
	Engine.time_scale = 1.0
	if BuildBudget.active():
		BuildBudget.end()
	WakeMoment.forget_files()
	HubPlan.reload()


func _site(planet: String, id: String) -> int:
	for e: Dictionary in HubPlan.entries(planet):
		if str(e.get("id", "")) == id:
			return int(e["site"])
	return -1


func _stage(planet: String, id: String, level: int = 1) -> Stage:
	var s := Stage.new()
	add_child_autofree(s)
	await s.setup(planet, _site(planet, id), level)
	return s


## Stands in for data/wakes/<planet>.json.
func _write(planet: String, id: String, block: Dictionary) -> void:
	WakeMoment._files[planet] = {id: block}


# --- The data -----------------------------------------------------------------------------------

func test_verdance_has_no_wake_file() -> void:
	assert_false(FileAccess.file_exists(WakeMoment.DIR + "verdance.json"), "its landmarks have moments of their own")
	for e: Dictionary in HubPlan.entries("verdance"):
		assert_eq(WakeMoment.plan_of("verdance", int(e["site"])), {})
		assert_eq(WakeMoment.line("verdance", int(e["site"])), "")


func test_a_base_takes_what_it_leaves_out_from_its_kind() -> void:
	WakeMoment._files["_kinds"] = {"crane": [{"acts": [{"do": "crate"}], "sting_s": 2.0}, {"acts": [{"do": "bell"}]}], "any": [{"acts": [{"do": "horn"}]}]}
	var cranes: Array[int] = []
	var other: int = -1
	for e: Dictionary in HubPlan.entries("rime"):
		if HubPlan.is_home("rime", int(e["site"])):
			continue
		if WakeMoment.kind_of(e) == "crane":
			cranes.append(int(e["site"]))
		elif other < 0:
			other = int(e["site"])
	WakeMoment._files["rime"] = {}
	assert_eq(WakeMoment.plan_of("rime", cranes[0]), {}, "a planet without a file takes nothing from the kinds either")
	WakeMoment._files["rime"] = {str(HubPlan.entry("rime", cranes[0])["id"]): {"line": "The {landmark} turns over {base}.", "sting_s": 0.5}}
	var first: Dictionary = WakeMoment.plan_of("rime", cranes[0])
	assert_eq(first["acts"], [{"do": "crate"}])
	assert_eq(first["sting_s"], 0.5, "its own word counts")
	assert_eq(WakeMoment.plan_of("rime", cranes[1])["acts"], [{"do": "bell"}], "the second crane is not like the first")
	assert_eq(WakeMoment.plan_of("rime", other)["acts"], [{"do": "horn"}])
	var said: String = WakeMoment.line("rime", cranes[0])
	assert_string_contains(said, HubPlan.landmark_name("rime", cranes[0]))
	assert_string_contains(said, HubPlan.hub_name("rime", cranes[0]))
	assert_eq(WakeMoment.plan_of("rime", 0), {}, "the home base never wakes")


func test_every_wake_file_can_be_played() -> void:
	for planet: String in ["ochre", "tidewell", "rime", "anvil"]:
		var path: String = WakeMoment.DIR + planet + ".json"
		if not FileAccess.file_exists(path):
			continue
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		assert_true(d is Dictionary, "%s is JSON" % path)
		if not d is Dictionary:
			continue
		var before: Array = []
		for e: Dictionary in HubPlan.entries(planet):
			var id: String = str(e.get("id", ""))
			if HubPlan.is_home(planet, int(e["site"])):
				assert_false((d as Dictionary).has(id), "%s is home and never wakes" % id)
				continue
			assert_true((d as Dictionary).has(id), "%s: %s has a wake of its own" % [planet, id])
			var plan: Dictionary = WakeMoment.plan_of(planet, int(e["site"]))
			_check_plan("%s %s" % [planet, id], plan)
			if planet == "anvil":
				assert_eq(plan.get("acts", []), [], "%s: Anvil's landmarks have shows of their own (docs/WAKES.md)" % id)
				assert_false(plan.has("sound") or plan.get("look", false) is Dictionary, "%s: only words here" % id)
				continue
			var does: Array = (plan.get("acts", []) as Array).map(func(a: Dictionary) -> String: return str(a.get("do", a.get("script", ""))))
			assert_ne(does, before, "%s: %s does not do what the base before it did" % [planet, id])
			before = does
		for id: String in d:
			assert_true(id.begins_with("_") or _site(planet, id) > 0, "%s: no far base is called %s" % [planet, id])
	for kind: String in WakeMoment._file("_kinds"):
		if not kind.begins_with("_"):
			for plan: Dictionary in WakeMoment._file("_kinds")[kind]:
				_check_plan("_kinds " + kind, plan)


func _check_plan(who: String, plan: Dictionary) -> void:
	for k: String in plan:
		assert_has(KEYS, k, "%s: a key the game reads" % who)
	assert_lt((plan.get("acts", []) as Array).size(), 4, "%s: one or two acts, or nobody sees either" % who)
	for a: Dictionary in plan.get("acts", []):
		assert_not_null(WakeMoment._script_of(a), "%s: act %s" % [who, a.get("do", a.get("script", ""))])
	var look: Variant = plan.get("look", {})
	assert_true(look is Dictionary or (look is bool and not look), "%s: look is false or a view" % who)
	if look is Dictionary:
		for k: String in look:
			assert_has(LOOK_KEYS, k, "%s: look" % who)
	for beat: Dictionary in plan.get("chat", []):
		assert_true(beat.keys() == ["juno"] or beat.keys() == ["lumi"], "%s: one of them speaks" % who)
	var line: String = str(plan.get("line", ""))
	assert_eq(line.format({"landmark": "", "base": ""}).count("{"), 0, "%s: only {landmark} and {base} are filled in" % who)


# --- A planet without data -----------------------------------------------------------------------

func test_without_data_a_base_wakes_as_it_always_did() -> void:
	WakeMoment._files["rime"] = {}
	var s: Stage = await _stage("rime", "thaw_springs")
	var m: WakeMoment = s.purpose.moment
	watch_signals(m)
	assert_false(m.begin(s.hub), "the plain sound is asked for")
	assert_true(s.purpose.wake(s.hub, true))
	await s.settle()
	assert_false(m.playing())
	assert_signal_not_emitted(m, "began")
	assert_eq(m.get_child_count(), 0, "nothing is put up")
	assert_true(s.eye.current, "the view stays with Lumi")
	assert_false(WakeMoment.shows({"line": "Only another sentence."}), "a sentence alone moves no camera")


# --- A moment -----------------------------------------------------------------------------------

func test_a_moment_plays_ends_and_leaves_its_things() -> void:
	_write("rime", "thaw_springs", {"acts": [{"do": "bell", "when": 0.5}, {"do": "horn", "when": 1.0}], "chat": [{"juno": "Warm."}]})
	var s: Stage = await _stage("rime", "thaw_springs")
	var m: WakeMoment = s.purpose.moment
	watch_signals(m)
	assert_true(m.is_in_group(&"surprise"), "the other small surprises ask it (Surprises)")
	assert_false(m.surprise_on())
	assert_true(s.purpose.wake(s.hub, true))
	assert_true(m.playing())
	assert_true(m.surprise_on())
	await s.starts()
	assert_not_null(m.view)
	assert_false(s.eye.current, "the view looks at the landmark")
	var secs: float = await s.play()
	assert_lt(secs, 40.0, "it ends by itself")
	assert_signal_emitted_with_parameters(m, "over", [s.hub])
	assert_false(m.surprise_on())
	assert_null(m.view)
	assert_true(s.eye.current, "the view is Lumi's again")
	assert_eq(s.left().keys(), ["bell", "horn"])
	assert_eq(m.find_children("*", "CollisionObject3D", true, false).size(), 0, "nothing Lumi could bump into")
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(m.is_processing(), "with nobody to talk it does not wait for a chat")
	assert_false(s.purpose.wake(s.hub, true), "a base wakes once")


func test_with_reduced_motion_the_view_stays() -> void:
	Settings.reduced_motion = true
	_write("rime", "thaw_springs", {"acts": [{"do": "bell"}]})
	var s: Stage = await _stage("rime", "thaw_springs")
	assert_true(s.purpose.wake(s.hub, true))
	await s.starts()
	assert_true(s.purpose.moment.playing())
	assert_null(s.purpose.moment.view)
	assert_true(s.eye.current)


func test_a_key_brings_the_view_home() -> void:
	_write("rime", "thaw_springs", {"acts": [{"do": "bell"}]})
	var s: Stage = await _stage("rime", "thaw_springs")
	s.purpose.wake(s.hub, true)
	await s.starts()
	var view: WakeView = s.purpose.moment.view
	view._t = 1.0
	var key := InputEventKey.new()
	key.keycode = KEY_W
	key.pressed = true
	key.echo = true
	view._input(key)
	assert_lt(view._home, 0.0, "the key that woke the base is still held")
	key.echo = false
	view._input(key)
	assert_gte(view._home, 0.0, "it turns home at the first press")
	assert_true(s.purpose.moment.playing(), "what the landmark does goes on")


## Anvil: its landmarks have shows of their own, its file only words.
func test_words_alone_move_no_view() -> void:
	_write("rime", "thaw_springs", {"line": "The {landmark} is up.", "chat": [{"juno": "Good morning."}]})
	var s: Stage = await _stage("rime", "thaw_springs")
	var m: WakeMoment = s.purpose.moment
	watch_signals(m)
	assert_true(s.purpose.wake(s.hub, true))
	for k: int in 30:
		await get_tree().process_frame
		assert_true(s.eye.current)
	await s.play()
	assert_signal_emitted(m, "over", "the others may go on")
	assert_eq(m.get_child_count(), 0)


## The map, photo mode and the films remember the camera they found and give the view back to that one.
func test_a_map_over_it_gets_the_view_and_gives_it_back() -> void:
	_write("rime", "thaw_springs", {"acts": [{"do": "bell"}]})
	var s: Stage = await _stage("rime", "thaw_springs")
	s.purpose.wake(s.hub, true)
	await s.starts()
	var found: Camera3D = get_viewport().get_camera_3d()
	assert_ne(found, s.eye, "in the middle of the look")
	var map := Camera3D.new()
	s.world.add_child(map)
	map.current = true
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(map.current, "nobody takes the view from the map")
	assert_true(s.purpose.moment.playing(), "what the landmark does goes on")
	await s.play()
	await get_tree().process_frame
	assert_true(map.current, "nor at the end")
	assert_true(is_instance_valid(found), "the map can still give the view back")
	if is_instance_valid(found):
		found.current = true
	map.free()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(s.eye.current, "and from there it goes to Lumi")
	assert_false(is_instance_valid(found), "nothing is left of it")


func test_the_view_stays_when_a_screen_is_open_already() -> void:
	_write("rime", "thaw_springs", {"acts": [{"do": "bell"}]})
	var s: Stage = await _stage("rime", "thaw_springs")
	s.world.screen = true
	s.purpose.wake(s.hub, true)
	await s.starts()
	assert_true(s.purpose.moment.playing())
	assert_null(s.purpose.moment.view)
	assert_true(s.eye.current)


# --- Cut short ----------------------------------------------------------------------------------

func test_a_film_ends_it() -> void:
	_write("rime", "thaw_springs", {"acts": [{"do": "bell", "when": 0.3}, {"do": "horn", "when": 9.0}]})
	var s: Stage = await _stage("rime", "thaw_springs")
	var m: WakeMoment = s.purpose.moment
	s.purpose.wake(s.hub, true)
	await s.play(1.0)
	var found: Camera3D = get_viewport().get_camera_3d()
	var film := Camera3D.new()
	film.add_to_group(StoryScene.FILMS)
	s.world.add_child(film)
	film.current = true
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(m.playing(), "nothing toots behind a film")
	assert_true(film.current)
	if is_instance_valid(found):
		found.current = true  # Cine._restore()
	film.free()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(s.eye.current, "after the film the view is Lumi's")
	await s.settle()
	assert_eq(s.left().keys(), ["bell", "horn"], "what it leaves stands all the same")


func test_one_that_wakes_during_a_film_has_its_things_but_no_moment() -> void:
	_write("rime", "thaw_springs", {"acts": [{"do": "bell"}]})
	var s: Stage = await _stage("rime", "thaw_springs")
	var film := Node.new()
	film.add_to_group(StoryScene.FILMS)
	s.world.add_child(film)
	assert_true(s.purpose.wake(s.hub, true))
	assert_false(s.purpose.moment.playing())
	await s.settle()
	assert_eq(s.left().keys(), ["bell"])


func test_an_act_that_never_ends_does_not_hold_up_the_base() -> void:
	_write("rime", "thaw_springs", {"acts": [{"do": "bell", "when": 0.1}]})
	var s: Stage = await _stage("rime", "thaw_springs")
	s.purpose.wake(s.hub, true)
	await s.play(1.0)
	s.purpose.moment.t = WakeMoment.MOST_S + 1.0
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(s.purpose.moment.playing())
	assert_true(s.eye.current)


func test_a_second_base_wakes_in_the_middle_of_the_first_ones_moment() -> void:
	var block: Dictionary = {"acts": [{"do": "bell", "when": 0.2}]}
	WakeMoment._files["rime"] = {"thaw_springs": block, "lantern_lake": block}
	var s: Stage = await _stage("rime", "thaw_springs")
	var m: WakeMoment = s.purpose.moment
	var one: int = s.hub
	var two: int = _site("rime", "lantern_lake")
	s.hub = two
	await s.raise(1)
	assert_true(s.purpose.wake(one, true))
	await s.starts()
	s.purpose.site = two
	assert_true(s.purpose.wake(two, true))
	assert_eq(m.site, two, "the new one plays")
	await s.play()
	await s.settle()
	assert_true(s.eye.current)
	assert_eq(s.left().keys(), ["bell"])
	s.hub = one
	assert_eq(s.left().keys(), ["bell"], "and the first has its bell")


func test_a_quit_in_the_middle_keeps_the_wake_and_what_it_leaves() -> void:
	_write("rime", "thaw_springs", {"acts": [{"do": "bell", "when": 0.3}, {"do": "horn", "when": 9.0}]})
	var s: Stage = await _stage("rime", "thaw_springs")
	assert_true(s.purpose.wake(s.hub, true))
	await s.play(2.0)
	assert_true(s.purpose.moment.playing(), "in the middle of it")
	var saved: String = JSON.stringify(GameState.orbit)
	s.free()  # the quit
	GameState.orbit = JSON.parse_string(saved)
	assert_true(HubPlan.woken(_site("rime", "thaw_springs")), "the wake was in the save from its first moment")
	var again: Stage = await _stage("rime", "thaw_springs", 2)
	await again.settle()
	assert_false(again.purpose.moment.playing(), "it does not play a second time")
	assert_true(again.eye.current)
	assert_eq(again.left().keys(), ["bell", "horn"], "also the one that had not had its turn")
	assert_false(again.purpose.wake(again.hub, true), "nor is it paid twice")


func test_flying_off_ends_it() -> void:
	_write("rime", "thaw_springs", {"acts": [{"do": "bell", "when": 0.3}]})
	var s: Stage = await _stage("rime", "thaw_springs")
	s.purpose.wake(s.hub, true)
	await s.play(1.0)
	s.purpose.site = 0
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(s.purpose.moment.playing())
	assert_true(s.eye.current)
	await s.settle()
	assert_eq(s.left().keys(), ["bell"], "its bell hangs there all the same")


func test_a_base_that_goes_and_comes_back_has_its_things() -> void:
	_write("rime", "thaw_springs", {"acts": [{"do": "bell"}]})
	var s: Stage = await _stage("rime", "thaw_springs")
	HubPlan.state(s.hub)["woken"] = true
	s.sm.site_built.emit(s.hub, s.sm.prefab(s.hub))
	await s.settle()
	assert_eq(s.left().keys(), ["bell"])
	(s.sm.prefabs[s.hub] as Node).queue_free()  # SiteManager.free_hub
	s.sm.prefabs[s.hub] = null
	await s.settle()
	assert_eq(s.purpose.moment.get_child_count(), 0, "they go with the base")
	await s.raise(3)
	await s.settle()
	assert_eq(s.left().keys(), ["bell"])


## An act looks for its place with rays: they meet a new base's walls and decks a few steps after it stands.
func test_things_stand_after_a_load_where_the_wake_left_them() -> void:
	for at: Array in [["tidewell", "ore_barge"], ["ochre", "bench_cut"], ["rime", "thaw_springs"]]:
		GameState.orbit = {"schema": 1}  # woken bases are kept by number, whatever the planet
		_write(at[0], at[1], {"acts": [{"do": "bell"}, {"do": "radio", "when": 0.2, "tune": ""}]})
		var s: Stage = await _stage(at[0], at[1])
		assert_true(s.purpose.wake(s.hub, true))
		await s.play()
		await get_tree().process_frame
		var was: PackedVector3Array = s.places()
		s.free()
		var again: Stage = await _stage(at[0], at[1], 2)
		await again.settle()
		var now: PackedVector3Array = again.places()
		assert_gt(was.size(), 2, str(at))
		assert_gt(now.size(), 2, str(at))
		var off: float = 0.0
		for p: Vector3 in now:
			var near: float = INF
			for q: Vector3 in was:
				near = minf(near, p.distance_to(q))
			off = maxf(off, near)
		assert_lt(off, 0.3, "%s: metres moved" % str(at))
		again.free()


## Ochre: a base goes up over many frames when Lumi comes back to it (OchreSites.build_async).
func test_a_base_that_goes_up_slowly_has_its_things_when_it_stands() -> void:
	_write("ochre", "bench_cut", {"acts": [{"do": "bell"}]})
	var hub: int = _site("ochre", "bench_cut")
	HubPlan.active_planet = "ochre"
	HubPlan.state(hub)["woken"] = true
	var s := Stage.new()
	add_child_autofree(s)
	var up: Array[bool] = [false]
	BuildBudget.begin_play(get_tree(), 1)
	(func() -> void:
		await s.setup("ochre", hub, 2)
		up[0] = true).call()
	assert_false(up[0], "it goes up a piece at a time")
	s.purpose.moment.grown(hub)  # somebody asks for its things too early
	for k: int in 5:
		await get_tree().physics_frame
	assert_false(s.purpose.moment.playing())
	for k: int in 3000:
		if up[0]:
			break
		await get_tree().process_frame
	BuildBudget.end()
	assert_true(up[0])
	await s.settle()
	assert_eq(s.left().keys(), ["bell"])
	assert_eq(s.purpose.moment.get_child_count(), 1, "one of it")
	assert_false(s.purpose.moment.playing(), "a base that is awake does not wake again")


## Ochre, Tidewell and Anvil build the whole base anew for a level.
func test_a_new_level_in_the_middle_stops_it_and_stands_its_things_again() -> void:
	for at: Array in [["ochre", "bench_cut"], ["rime", "thaw_springs"]]:
		_write(at[0], at[1], {"acts": [{"do": "bell", "when": 0.2}, {"do": "lamps", "when": 0.0}, {"do": "beam", "when": 0.4}]})
		var s: Stage = await _stage(at[0], at[1])
		var m: WakeMoment = s.purpose.moment
		assert_true(s.purpose.wake(s.hub, true))
		await s.play(1.5)
		assert_true(m.playing(), str(at))
		var content: int = m._content_of(s.hub)
		s.sm.set_level(s.hub, 3)
		m.grown(s.hub)
		await get_tree().process_frame
		await get_tree().process_frame
		if m._content_of(s.hub) != content:
			assert_false(m.playing(), "%s: it does not go on in a base that is gone" % at[0])
			assert_true(s.eye.current)
		await s.play()
		await s.settle()
		var once: Dictionary = s.left()
		assert_has(once, "bell", str(at))
		var things: int = m.get_child_count()
		for level: int in [4, 5]:  # twice: the second must not find the first's
			s.sm.set_level(s.hub, level)
			m.grown(s.hub)
			await s.settle()
			assert_eq(s.left().keys(), once.keys(), "%s level %d" % [at[0], level])
			assert_eq(m.get_child_count(), things, "%s level %d: one set of them" % [at[0], level])
		s.free()


func test_a_base_still_going_up_has_its_moment_once_it_stands() -> void:
	_write("rime", "thaw_springs", {"acts": [{"do": "bell"}]})
	var s: Stage = await _stage("rime", "thaw_springs")
	var p: SitePrefab = s.sm.prefab(s.hub)
	p.is_built = false
	assert_true(s.purpose.wake(s.hub, true))
	assert_false(s.purpose.moment.playing(), "there is nothing to see yet")
	p.is_built = true
	p.rebuilt.emit()
	assert_true(s.purpose.moment.playing())
	await s.play()
	assert_eq(s.left().keys(), ["bell"])
